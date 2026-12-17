import { conReintentoD1, esD1Saturada } from "../d1-reintento";
import type { Env } from "../env";
import { generateCode } from "./address";
import { borrarPagosApplePay } from "./applepay-pendiente";
import type { GmailConfirmationParts } from "./gmail";
import { borrarTarjetasCorreo } from "./liveactivityCorreo/guardado";
import type { MailContext } from "./read";

/** D1 del correo del banco (`migrations/0003_mail_forwarding.sql`). */

/**
 * **Cada sentencia (o batch) del correo va con reintento ante D1 saturada** (lote «Cuenta y gateway 2.3»; el 25-nov
 * `/mail/drafts` cayó en la misma traza que `/account/entitlement`). Hasta ese lote las rutas del correo respondían el
 * 503 de `app.onError` pero no reintentaban: la app esperaba a su siguiente vuelta. Se envuelve una sola sentencia o un
 * batch (atómico en D1) a la vez, y por eso repetirla es seguro: la saturación significa que NO llegó a ejecutarse
 * (`d1-reintento.ts`). Un error que no es de saturación sube a la primera, como antes. Agotados los intentos sube el
 * último y `app.onError` lo convierte en 503 con `Retry-After`.
 */
function d1<T>(etiqueta: string, fn: () => Promise<T>): Promise<T> {
  return conReintentoD1(fn, { etiqueta: `mail-${etiqueta}` });
}

export const DAILY_CAP = 50;
export const DRAFT_TTL_MS = 30 * 24 * 3600 * 1000;
/** Un código de Gmail es útil unas horas: pasado un día ya no se enseña. */
export const GMAIL_CODE_TTL_MS = 24 * 3600 * 1000;

export interface MailAddressRow {
  user_id: string;
  code: string;
  created_at: number;
  /** Del cupo de prueba retirado el 2026-11-29 (`0008_correo_banco_gratis.sql`). Ya no se escriben ni se leen. */
  trial_used: number;
  skipped_quota: number;
  gmail_code: string | null;
  gmail_code_at: number | null;
  /** El enlace de confirmación de Gmail (`migrations/0006_mail_gmail_link.sql`). Comparte `gmail_code_at`. */
  gmail_link: string | null;
  last_received_at: number | null;
  day_key: string | null;
  day_count: number;
}

export async function getAddressByUser(env: Env, userId: string): Promise<MailAddressRow | null> {
  return d1("address-by-user", () =>
    env.DB.prepare("SELECT * FROM mail_addresses WHERE user_id = ?").bind(userId).first<MailAddressRow>(),
  );
}

export async function getAddressByCode(env: Env, code: string): Promise<MailAddressRow | null> {
  return d1("address-by-code", () =>
    env.DB.prepare("SELECT * FROM mail_addresses WHERE code = ?").bind(code).first<MailAddressRow>(),
  );
}

/** La dirección de la cuenta, creándola si no existe. Idempotente: dos llamadas a la vez dejan una sola fila. */
export async function getOrCreateAddress(env: Env, userId: string, now = Date.now()): Promise<MailAddressRow> {
  const existing = await getAddressByUser(env, userId);
  if (existing) return existing;
  for (let attempt = 0; attempt < 3; attempt++) {
    const code = generateCode();
    try {
      await d1("address-create", () =>
        env.DB.prepare("INSERT OR IGNORE INTO mail_addresses (user_id, code, created_at) VALUES (?, ?, ?)")
          .bind(userId, code, now)
          .run(),
      );
    } catch (e) {
      // La saturación que agotó sus intentos sube (503 con Retry-After): no es un choque de código.
      if (esD1Saturada(e)) throw e;
      continue; // choque del UNIQUE de `code` (≈0): otro código
    }
    const row = await getAddressByUser(env, userId);
    if (row) return row;
  }
  throw new Error("mail: no se pudo crear la dirección");
}

/** Cuenta un correo recibido contra el techo diario. `false` si ya se pasó (no se lee). */
export async function countReceived(env: Env, userId: string, now = Date.now()): Promise<boolean> {
  const day = new Date(now).toISOString().slice(0, 10);
  const res = await d1("count-received", () =>
    env.DB.prepare(
      `UPDATE mail_addresses
          SET day_count = CASE WHEN day_key = ?1 THEN day_count + 1 ELSE 1 END,
              day_key = ?1,
              last_received_at = ?2
        WHERE user_id = ?3 AND (day_key IS NOT ?1 OR day_count < ?4)`,
    )
      .bind(day, now, userId, DAILY_CAP)
      .run(),
  );
  return (res.meta?.changes ?? 0) > 0;
}

/** ¿Ya se vio este aviso? Solo lee: el «visto» de un movimiento se escribe con su borrador (`insertDraftOnce`). */
export async function isSeen(env: Env, userId: string, messageHash: string): Promise<boolean> {
  const row = await d1("is-seen", () =>
    env.DB.prepare("SELECT 1 AS seen FROM mail_seen WHERE user_id = ? AND message_hash = ?").bind(userId, messageHash).first(),
  );
  return row !== null;
}

/**
 * `true` la primera vez que se ve este aviso; `false` si es repetido. Solo para los avisos que NO dejan borrador (no es
 * un movimiento, no se pudo leer): así un reenvío no se vuelve a leer. El de un movimiento va con `insertDraftOnce`.
 */
export async function markSeen(env: Env, userId: string, messageHash: string, now = Date.now()): Promise<boolean> {
  const res = await d1("mark-seen", () =>
    env.DB.prepare("INSERT OR IGNORE INTO mail_seen (user_id, message_hash, seen_at) VALUES (?, ?, ?)")
      .bind(userId, messageHash, now)
      .run(),
  );
  return (res.meta?.changes ?? 0) > 0;
}

export async function forgetSeen(env: Env, userId: string, messageHash: string): Promise<void> {
  await d1("forget-seen", () =>
    env.DB.prepare("DELETE FROM mail_seen WHERE user_id = ? AND message_hash = ?").bind(userId, messageHash).run(),
  );
}

/**
 * Lo que trajo el ÚLTIMO correo de Gmail: código y enlace juntos, con su hora. Uno que falte se guarda como `null`: el
 * correo nuevo es de la petición más reciente, y un código de una petición vieja ya no confirma esta.
 */
export async function saveGmailConfirmation(env: Env, userId: string, parts: GmailConfirmationParts, now = Date.now()): Promise<void> {
  await d1("gmail-confirmation", () =>
    env.DB.prepare("UPDATE mail_addresses SET gmail_code = ?, gmail_link = ?, gmail_code_at = ? WHERE user_id = ?")
      .bind(parts.code, parts.link, now, userId)
      .run(),
  );
}

export interface DraftPayload {
  kind: "expense" | "income" | null;
  amount: number;
  currency: string | null;
  merchant: string | null;
  /** El nombre comercial limpio (capa de IA liviana, 2.3.1). Ausente en lo encolado antes: la app usa `merchant`. */
  merchant_name?: string | null;
  date: string | null;
  bank: string | null;
  account_last4: string | null;
  /** Con qué se hizo, si el aviso lo dice (2.3). Ausente en lo encolado antes: la app lo trata como no dicho. */
  account_kind?: "credit_card" | "debit_card" | "account" | "wallet" | null;
  /** Lo que propuso la IA de la lista de la persona (para todos desde el 2026-11-29). Ausente o null: no propuso. */
  suggested_subcategory?: string | null;
  suggested_subcategory_confidence?: number;
  suggested_account?: string | null;
  suggested_account_confidence?: number;
}

export async function insertDraft(env: Env, userId: string, payload: DraftPayload, now = Date.now()): Promise<string> {
  const id = crypto.randomUUID();
  await d1("insert-draft", () =>
    env.DB.prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
      .bind(id, userId, now, JSON.stringify(payload))
      .run(),
  );
  return id;
}

/**
 * El borrador de un aviso y su «visto», en UNA transacción (robustez de avisos y correo, 29-nov-2026). Antes el «visto»
 * se escribía al llegar y el borrador después de leerlo: si D1 se saturaba entre los dos y agotaba sus reintentos, el
 * aviso quedaba visto y sin borrador, y la reentrega se descartaba como repetida. Así no existe un «visto» sin su
 * borrador. El borrador solo entra si el aviso no estaba visto: si otro reparto del mismo aviso se adelantó, devuelve
 * `null` y no crea nada. El batch es atómico en D1, así que repetirlo ante la saturación es seguro.
 */
export async function insertDraftOnce(
  env: Env,
  userId: string,
  messageHash: string,
  payload: DraftPayload,
  now = Date.now(),
): Promise<string | null> {
  const id = crypto.randomUUID();
  const [draft] = await d1("insert-draft-once", () =>
    env.DB.batch([
      env.DB.prepare(
        `INSERT INTO mail_drafts (id, user_id, created_at, payload)
         SELECT ?1, ?2, ?3, ?4
          WHERE NOT EXISTS (SELECT 1 FROM mail_seen WHERE user_id = ?2 AND message_hash = ?5)`,
      ).bind(id, userId, now, JSON.stringify(payload), messageHash),
      env.DB.prepare("INSERT OR IGNORE INTO mail_seen (user_id, message_hash, seen_at) VALUES (?, ?, ?)").bind(userId, messageHash, now),
    ]),
  );
  return (draft?.meta?.changes ?? 0) > 0 ? id : null;
}

export interface StoredDraft {
  id: string;
  created_at: number;
  payload: DraftPayload;
}

/** Los borradores de la cuenta, del más viejo al más nuevo. Los de más de 30 días se borran antes de leer. */
export async function listDrafts(env: Env, userId: string, now = Date.now()): Promise<StoredDraft[]> {
  await d1("drafts-expire", () =>
    env.DB.prepare("DELETE FROM mail_drafts WHERE user_id = ? AND created_at < ?").bind(userId, now - DRAFT_TTL_MS).run(),
  );
  const res = await d1("drafts-list", () =>
    env.DB.prepare("SELECT id, created_at, payload FROM mail_drafts WHERE user_id = ? ORDER BY created_at LIMIT 100")
      .bind(userId)
      .all<{ id: string; created_at: number; payload: string }>(),
  );
  const out: StoredDraft[] = [];
  for (const row of res.results ?? []) {
    try {
      out.push({ id: row.id, created_at: row.created_at, payload: JSON.parse(row.payload) as DraftPayload });
    } catch {
      // Una fila ilegible no tumba la lista; se va con el TTL.
    }
  }
  return out;
}

/** Borra los borradores que la app ya creó. Solo los de ESTA cuenta: un id ajeno no hace nada. */
export async function ackDrafts(env: Env, userId: string, ids: string[]): Promise<number> {
  if (ids.length === 0) return 0;
  const results = await d1("drafts-ack", () =>
    env.DB.batch(ids.map((id) => env.DB.prepare("DELETE FROM mail_drafts WHERE id = ? AND user_id = ?").bind(id, userId))),
  );
  return results.reduce((n, r) => n + (r.meta?.changes ?? 0), 0);
}

/** Borrado de cuenta: dirección, cola, vistos, pagos de Apple Pay, tarjetas, la lista para la IA y los tokens de aviso. Lo llama `/account/delete`. */
export async function deleteMailData(env: Env, userId: string): Promise<void> {
  await d1("delete-account", () =>
    env.DB.batch([
      env.DB.prepare("DELETE FROM mail_drafts WHERE user_id = ?").bind(userId),
      env.DB.prepare("DELETE FROM mail_seen WHERE user_id = ?").bind(userId),
      env.DB.prepare("DELETE FROM mail_addresses WHERE user_id = ?").bind(userId),
    ]),
  );
  // Los pagos de Apple Pay que esperan al correo (2.4). Aparte y sin lanzar: con la migración 0009 sin aplicar, el
  // batch de arriba no puede caer por esa tabla.
  await borrarPagosApplePay(env, userId);
  // Las tarjetas del correo y sus tokens (2.4, migración 0010), con la misma precaución.
  await borrarTarjetasCorreo(env, userId);
  // Sin binding de KV (algunos tests) no hay nada que borrar; en los dos entornos desplegados siempre está. Lo que
  // quedara caduca solo (90 y 60 días).
  if (!env.KV) return;
  await env.KV.delete(mailContextKey(userId));
  for (const t of await listMailPushTokens(env, userId)) await forgetMailPushToken(env, userId, t.deviceToken);
}

// --- La lista de la persona para la IA (2.3, aviso-banco-push) ---

/** Caduca si la app no la renueva: una lista de hace tres meses ya no es la de la persona. */
export const MAIL_CONTEXT_TTL_SECONDS = 90 * 24 * 3600;

export function mailContextKey(userId: string): string {
  return `mailctx:${userId}`;
}

export async function saveMailContext(env: Env, userId: string, ctx: MailContext): Promise<void> {
  await env.KV.put(mailContextKey(userId), JSON.stringify(ctx), { expirationTtl: MAIL_CONTEXT_TTL_SECONDS });
}

/** La lista guardada, o null si no hay o no se deja leer (la lectura sigue, sin proponer). */
export async function readMailContext(env: Env, userId: string): Promise<MailContext | null> {
  try {
    const raw = await env.KV.get(mailContextKey(userId));
    return raw ? parseMailContext(JSON.parse(raw)) : null;
  } catch {
    return null;
  }
}

export const MAIL_CONTEXT_MAX_SUBCATEGORIES = 200;
export const MAIL_CONTEXT_MAX_ACCOUNTS = 40;
const MAIL_CONTEXT_NAME_MAX = 60;
const ACCOUNT_KINDS = new Set(["cash", "credit card", "bank account", "other"]);

/** Valida y recorta lo que manda la app. `null` si no tiene la forma. Nombres en una línea, sin vacíos. */
export function parseMailContext(raw: unknown): MailContext | null {
  if (typeof raw !== "object" || raw === null) return null;
  const r = raw as Record<string, unknown>;
  const names = (v: unknown): string[] | null => {
    if (!Array.isArray(v)) return null;
    const out: string[] = [];
    for (const x of v) {
      if (typeof x !== "string") continue;
      const t = x.replace(/[\r\n]+/g, " ").trim().slice(0, MAIL_CONTEXT_NAME_MAX);
      if (t.length > 0 && !out.includes(t)) out.push(t);
    }
    return out.slice(0, MAIL_CONTEXT_MAX_SUBCATEGORIES);
  };
  const expense = names(r.expenseSubcategories);
  const income = names(r.incomeSubcategories);
  if (!expense || !income || !Array.isArray(r.accounts)) return null;
  const accounts: MailContext["accounts"] = [];
  for (const a of r.accounts) {
    if (typeof a !== "object" || a === null) continue;
    const { name, kind, currency } = a as Record<string, unknown>;
    if (typeof name !== "string" || typeof kind !== "string" || typeof currency !== "string") continue;
    const n = name.replace(/[\r\n]+/g, " ").trim().slice(0, MAIL_CONTEXT_NAME_MAX);
    const c = currency.trim().toUpperCase();
    if (n.length === 0 || !ACCOUNT_KINDS.has(kind) || !/^[A-Z]{3}$/.test(c)) continue;
    accounts.push({ name: n, kind, currency: c });
  }
  return { expenseSubcategories: expense, incomeSubcategories: income, accounts: accounts.slice(0, MAIL_CONTEXT_MAX_ACCOUNTS) };
}

// --- Tokens de aviso de la cuenta (2.3, aviso-banco-push) ---
//
// El Worker del correo no tiene la sesión de la persona, y la única RPC de máquina de tokens es por grupo (g8_03 rechazó
// a propósito «dame los tokens de este usuario»). `/push/register` refleja aquí cada token; caduca si no se re-registra.

export const MAIL_PUSH_TOKEN_TTL_SECONDS = 60 * 24 * 3600;
/** Más dispositivos de una persona no tienen sentido; acota el fan-out de un aviso. */
export const MAIL_PUSH_MAX_TOKENS = 10;

function mailPushPrefix(userId: string): string {
  return `pushtok:${userId}:`;
}

export async function rememberMailPushToken(env: Env, userId: string, deviceToken: string, platform: string): Promise<void> {
  // La plataforma va en los metadatos: así `list` la trae sin una lectura por token.
  await env.KV.put(`${mailPushPrefix(userId)}${deviceToken.toLowerCase()}`, platform, {
    expirationTtl: MAIL_PUSH_TOKEN_TTL_SECONDS,
    metadata: { platform },
  });
}

export async function forgetMailPushToken(env: Env, userId: string, deviceToken: string): Promise<void> {
  await env.KV.delete(`${mailPushPrefix(userId)}${deviceToken.toLowerCase()}`);
}

export async function listMailPushTokens(env: Env, userId: string): Promise<{ deviceToken: string; platform: string }[]> {
  const prefix = mailPushPrefix(userId);
  const listed = await env.KV.list<{ platform?: string }>({ prefix, limit: MAIL_PUSH_MAX_TOKENS });
  return listed.keys.map((key) => ({
    deviceToken: key.name.slice(prefix.length),
    platform: key.metadata?.platform === "ios-sandbox" ? "ios-sandbox" : "ios-prod",
  }));
}
