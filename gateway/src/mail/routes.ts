import type { Context } from "hono";
import type { Env } from "../env";
import { jsonError } from "../errors";
import { requireUserAndAttest } from "../groups/routes";
import { formatAddress, mailConfig } from "./address";
import {
  ackDrafts,
  getOrCreateAddress,
  GMAIL_CODE_TTL_MS,
  listDrafts,
  parseMailContext,
  saveMailContext,
  type MailAddressRow,
} from "./store";

/**
 * Rutas de la app para el correo del banco. Guard: `requireUserAndAttest` (datos financieros personales, como
 * `/sync/*`); el `user_id` sale SIEMPRE del JWT, nunca del cuerpo.
 *
 *   POST /mail/address        → crea (si hace falta) y devuelve la dirección y la confirmación de Gmail.
 *   GET  /mail/drafts         → los movimientos leídos que esperan a la app.
 *   POST /mail/drafts/ack     → {ids:[…]} la app ya los creó en su Bandeja: se borran del servidor.
 *   POST /mail/context        → los nombres de subcategorías y cuentas para que la lectura proponga (2.3). Solo nombres,
 *                               clase y divisa; caduca a los 90 días si la app no lo renueva.
 *
 * Las de la tarjeta del gasto (`POST /mail/liveactivity/*`, 2.4) están en `liveactivityCorreo/rutas.ts`.
 */
type Ctx = Context<{ Bindings: Env }>;

/**
 * El correo del banco es gratis y sin cupo desde el 2026-11-29. Las builds de 2.3 ya repartidas por TestFlight decodifican
 * `pro`, `trial_limit`, `trial_used` y `skipped_quota` como OBLIGATORIOS (sin ellos no pintan la dirección), así que se
 * siguen mandando con los valores que en esas builds no enseñan cupo agotado, «sin leerse» ni «Ver Yala Pro»: con
 * `pro: true` su `BankEmailCopy.quotaLine` sale por la primera rama y el botón del paywall exige `!pro`. El límite va
 * además fuera de alcance por si una build mirara el cupo sin `pro`. La app nueva no lee ninguno de los cuatro.
 */
export const LEGACY_COMPAT_QUOTA = { pro: true, trial_limit: 2_147_483_647, trial_used: 0, skipped_quota: 0 } as const;

/** El tercer parámetro (el Pro de la cuenta) ya no decide nada; se conserva para no cambiar a quien lo llama. */
export function addressBody(row: MailAddressRow, env: Env, _pro = true, now = Date.now()): Record<string, unknown> {
  const gmailFresh = row.gmail_code_at !== null && now - row.gmail_code_at < GMAIL_CODE_TTL_MS;
  return {
    address: formatAddress(row.code, mailConfig(env)),
    ...LEGACY_COMPAT_QUOTA,
    last_received_at_ms: row.last_received_at,
    // Solo con código: la build 8 decodifica `code` como obligatorio, y un `null` le tumbaría la dirección entera.
    gmail_confirmation: gmailFresh && row.gmail_code !== null ? { code: row.gmail_code, received_at_ms: row.gmail_code_at } : null,
    // El enlace va aparte (2026-11-24): Gmail puede mandar solo el enlace, sin código.
    gmail_link: gmailFresh && row.gmail_link ? { url: row.gmail_link, received_at_ms: row.gmail_code_at } : null,
  };
}

export async function handleMailAddress(c: Ctx): Promise<Response> {
  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;
  const row = await getOrCreateAddress(c.env, auth.sub);
  return c.json(addressBody(row, c.env));
}

export async function handleMailDrafts(c: Ctx): Promise<Response> {
  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;
  const drafts = await listDrafts(c.env, auth.sub);
  return c.json({
    drafts: drafts.map((d) => ({ id: d.id, received_at_ms: d.created_at, ...d.payload })),
  });
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function handleMailDraftsAck(c: Ctx): Promise<Response> {
  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;
  let body: { ids?: unknown };
  try {
    body = await c.req.json();
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  const ids = Array.isArray(body.ids) ? body.ids.filter((x): x is string => typeof x === "string" && UUID_RE.test(x)) : [];
  if (ids.length === 0 || ids.length > 100) return jsonError("yala_bad_request", "ids inválidos (1-100 UUID)", 400);
  const deleted = await ackDrafts(c.env, auth.sub, ids);
  return c.json({ deleted });
}

/** Tope del cuerpo de `/mail/context`: 200 subcategorías y 40 cuentas de 60 caracteres caben de sobra en 32 KB. */
const MAIL_CONTEXT_MAX_BYTES = 32 * 1024;

export async function handleMailContext(c: Ctx): Promise<Response> {
  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;
  const text = await c.req.text();
  if (text.length > MAIL_CONTEXT_MAX_BYTES) return jsonError("yala_bad_request", "lista demasiado grande", 413);
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  const ctx = parseMailContext(raw);
  if (!ctx) return jsonError("yala_bad_request", "lista inválida", 400);
  await saveMailContext(c.env, auth.sub, ctx);
  return c.json({ saved: true, subcategories: ctx.expenseSubcategories.length + ctx.incomeSubcategories.length, accounts: ctx.accounts.length });
}
