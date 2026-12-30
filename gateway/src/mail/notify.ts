/**
 * El aviso al iPhone cuando un movimiento leído de un correo del banco entra en la cola (2.3, aviso-banco-push).
 *
 * Visible, no silencioso: Grupos ya midió (decisión del 2026-09-03, `groups/routes.ts`) que un push silencioso no llega
 * con la app cerrada a la fuerza ni con el presupuesto de iOS agotado, y aquí la persona tiene la app cerrada casi
 * siempre. Lleva además `content-available`: si iOS despierta a la app, trae el borrador en ese momento.
 *
 * El texto lo traduce iOS con `loc-key` contra el `Localizable.strings` de la app (idioma del teléfono). El importe va ya
 * formateado y el comercio tal cual: los dos viajan SOLO en el payload de APNs, no se guardan aparte ni se loguean (el
 * movimiento ya estaba en la cola, igual que antes). Molde: `groups/notice.ts`.
 *
 * Tocar el aviso abre la Bandeja en ese borrador: `deepLink` lleva el id del borrador del servidor, que la app reconoce
 * cuando lo crea (`BankEmailDraftLocator`).
 */
import type { Env } from "../env";
import { serverCanary } from "../serverCanary";
import { sendPush, type ApnsPushRequest, type ApnsPushResult } from "../push/apns";
import { clasificarRespuesta } from "./liveactivity";
import { merchantTokens } from "./match";
import { forgetMailPushToken, listMailPushTokens, type DraftPayload } from "./store";

/** Las `loc-key` que emite este módulo y cuántos `loc-args` lleva cada una: contrato con los `.lproj` de la app. */
export const BANK_MAIL_LOC_KEYS: Record<string, number> = {
  "notifications.bankMail.title": 0,
  "notifications.bankMail.expense": 2,
  "notifications.bankMail.expenseNoMerchant": 1,
  "notifications.bankMail.income": 2,
  "notifications.bankMail.incomeNoMerchant": 1,
};

/** Agrupa los avisos del banco en una sola pila del Centro de Notificaciones. */
export const BANK_MAIL_THREAD_ID = "bank-mail";
export const BANK_MAIL_PUSH_KIND = "bank-mail";
/**
 * La categoría del aviso de un GASTO (2.4, YAL-560): al mantenerlo pulsado, la app deja aprobarlo ahí mismo. Un build que no
 * la conoce enseña el aviso como siempre. Los ingresos van sin ella.
 */
export const BANK_MAIL_EXPENSE_CATEGORY = "yala.avisos24.correoBanco";
/** La confianza mínima de la lectura para enseñar su cuenta o su categoría: `AvisoBancoIALogica.confianzaMinima` de la app. */
export const BANK_MAIL_SUGGESTION_MIN_CONFIDENCE = 0.5;

const MERCHANT_MAX = 40;

/** Símbolos que la app enseña igual; el resto, con su código ISO delante. */
const SYMBOLS: Record<string, string> = { PEN: "S/", USD: "US$", EUR: "€", GBP: "£", MXN: "MX$", BRL: "R$", JPY: "¥" };

/**
 * «S/ 1,250.50». Sin divisa, solo la cifra. El gateway no formatea dinero en ningún otro sitio: esto es solo el aviso.
 * `locale` (BCP 47) lo pone la tarjeta del correo con la región del iPhone (YAL-600); el aviso de siempre va en en-US.
 */
export function formatNoticeAmount(amount: number, currency: string | null, locale = "en-US"): string {
  const number = new Intl.NumberFormat(locale, { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(Math.abs(amount));
  if (!currency) return number;
  return `${SYMBOLS[currency] ?? currency} ${number}`;
}

export interface BankMailAlert {
  "title-loc-key": string;
  "loc-key": string;
  "loc-args": string[];
}

/** El comercio que se enseña: el nombre limpio si la lectura lo dio (2.3.1), «Apple» en vez de «APPLE.COM/BILL». */
export function noticeMerchant(payload: Pick<DraftPayload, "merchant" | "merchant_name">): string {
  const shown = payload.merchant_name?.trim() ? payload.merchant_name : payload.merchant;
  return shown?.replace(/\s+/g, " ").trim().slice(0, MERCHANT_MAX) ?? "";
}

/** ¿Es un gasto? Sin `kind`, sí: lo mismo que entiende la app (`BankEmailDraftLogic`) y que ya decía el texto del aviso. */
export function isBankMailExpense(payload: Pick<DraftPayload, "kind">): boolean {
  return payload.kind !== "income";
}

/** La cuenta y la categoría que propuso la lectura, solo si se fía lo bastante. */
export function bankMailSuggestion(payload: DraftPayload): { cuenta: string | null; categoria: string | null } {
  const fiable = (nombre: string | null | undefined, confianza: number | undefined) =>
    nombre?.trim() && (confianza ?? 0) >= BANK_MAIL_SUGGESTION_MIN_CONFIDENCE ? nombre.trim() : null;
  return {
    cuenta: fiable(payload.suggested_account, payload.suggested_account_confidence),
    categoria: fiable(payload.suggested_subcategory, payload.suggested_subcategory_confidence),
  };
}

export function composeBankMailAlert(
  payload: Pick<DraftPayload, "kind" | "amount" | "currency" | "merchant" | "merchant_name">,
): BankMailAlert {
  const amount = formatNoticeAmount(payload.amount, payload.currency);
  const merchant = noticeMerchant(payload);
  const income = payload.kind === "income";
  const base = income ? "notifications.bankMail.income" : "notifications.bankMail.expense";
  return merchant.length > 0
    ? { "title-loc-key": "notifications.bankMail.title", "loc-key": base, "loc-args": [amount, merchant] }
    : { "title-loc-key": "notifications.bankMail.title", "loc-key": `${base}NoMerchant`, "loc-args": [amount] };
}

export function bankMailDeepLink(draftId: string): string {
  return `inbox/mail/${draftId}`;
}

/**
 * Lo que la extensión de notificaciones del iPhone (`YalaNotificacionSinDuplicar`, 2.3) necesita para saber si este gasto
 * ya está en la Bandeja por Apple Pay o por el aviso del banco: importe, tipo, moneda, comercio, últimos 4 y fecha, tal
 * como los leyó la cola. Viaja SOLO en el payload de APNs, igual que el texto del aviso: no se guarda aparte ni se loguea.
 */
export interface BankMailMatch {
  amount: number;
  kind: "expense" | "income" | null;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  date: string | null;
}

export function bankMailMatch(payload: DraftPayload): BankMailMatch {
  const merchant = payload.merchant?.replace(/\s+/g, " ").trim().slice(0, MERCHANT_MAX) ?? "";
  return {
    amount: Math.abs(payload.amount),
    kind: payload.kind,
    currency: payload.currency,
    merchant: merchant.length > 0 ? merchant : null,
    last4: payload.account_last4,
    date: payload.date,
  };
}

/**
 * La notificación única de un gasto que llegó por Apple Pay y por el correo del banco (2.4, decisión 3B de Jürgen del
 * 21-dic-2026, YAL-649). La manda el servidor a los 5 minutos del pago, en lugar de la de respaldo que el teléfono dejó
 * programada al abrir la tarjeta de Apple Pay, y lleva SU MISMO identificador (`NotificacionesQueSeLimpian.identificador`
 * de la app: `draft-` + la referencia del pago), como `apns-collapse-id`. La extensión del iPhone
 * (`YalaNotificacionSinDuplicar`) borra la del teléfono si aún no salió y, si ya salió, la reemplaza sin volver a sonar.
 */
export interface AvisoUnico {
  /** La referencia del pago de Apple Pay, la de `applepay_pendiente.id` (`applepay:<uuid>`). */
  referencia: string;
}

/**
 * Cómo sale el aviso. `callado` (YAL-654): el teléfono está en sus horas de silencio, así que va sin sonido y en nivel
 * pasivo; queda en el Centro de Notificaciones, como el push de Grupos que la extensión calla de noche (un push no se
 * puede aplazar). `unico` (YAL-649): es la notificación única de Apple Pay + correo, con su propio cuerpo.
 */
export interface BankMailNoticeOptions {
  callado?: boolean;
  unico?: AvisoUnico;
  /**
   * Solo a estos teléfonos, o a todos menos a estos (YAL-819, Live Activities apagadas en uno de ellos), por su token de
   * notificaciones. Filtran los que la cuenta ya registró: un token que no esté entre ellos no recibe nada.
   */
  solo?: string[];
  excepto?: string[];
}

/** El identificador de la notificación de respaldo del teléfono para esa referencia (`identificador(referencia:)`). */
export function avisoUnicoIdentificador(referencia: string): string {
  return `draft-${referencia.toLowerCase()}`;
}

/** La clave con que la app marca la notificación de un pago para limpiarla (`NotificacionesQueSeLimpian.clavePendiente`). */
export const AVISO_UNICO_CLAVE_PENDIENTE = "yala.pendingId";

/** «Cuenta · Categoría» de fiar, o null. Son nombres de la persona: van tal cual, sin traducir. */
export function avisoUnicoSubtitulo(payload: DraftPayload): string | null {
  const { cuenta, categoria } = bankMailSuggestion(payload);
  const partes = [cuenta, categoria].filter((p): p is string => !!p);
  return partes.length > 0 ? partes.join(" · ") : null;
}

export function bankMailPushPayload(draftId: string, payload: DraftPayload, opciones: BankMailNoticeOptions = {}): Record<string, unknown> {
  if (opciones.unico) return avisoUnicoPayload(draftId, payload, opciones.unico, opciones.callado);
  const gasto = isBankMailExpense(payload);
  return {
    aps: {
      alert: composeBankMailAlert(payload),
      ...(opciones.callado ? { "interruption-level": "passive" } : { sound: "default" }),
      "thread-id": BANK_MAIL_THREAD_ID,
      "content-available": 1,
      // La extensión del iPhone puede cambiar el texto antes de enseñarlo: «ya está unido» si el gasto ya llegó por otra
      // fuente. Sin la extensión (o si falla), iOS enseña el aviso tal cual.
      "mutable-content": 1,
      ...(gasto ? { category: BANK_MAIL_EXPENSE_CATEGORY } : {}),
    },
    yala: {
      kind: BANK_MAIL_PUSH_KIND,
      mailDraftId: draftId,
      match: bankMailMatch(payload),
      // Lo que la ficha del aviso marca elegido al mantenerlo pulsado (YAL-561). Solo en gastos, como la categoría.
      ...(gasto ? { sugerencia: bankMailSuggestion(payload) } : {}),
    },
    deepLink: bankMailDeepLink(draftId),
  };
}

/**
 * El cuerpo de la notificación única. El texto es el del aviso del banco (monto y nombre limpio) con la cuenta y la
 * categoría debajo. Sin `match`: con él la extensión la cambiaría a «ya está unido». Sin la categoría que deja aprobar al
 * mantenerla pulsada (decisión 1B: el gasto unido se aprueba en Yala).
 */
function avisoUnicoPayload(draftId: string, payload: DraftPayload, unico: AvisoUnico, callado = false): Record<string, unknown> {
  const subtitulo = avisoUnicoSubtitulo(payload);
  return {
    aps: {
      alert: { ...composeBankMailAlert(payload), ...(subtitulo ? { subtitle: subtitulo } : {}) },
      ...(callado ? { "interruption-level": "passive" } : { sound: "default" }),
      "thread-id": BANK_MAIL_THREAD_ID,
      "content-available": 1,
      "mutable-content": 1,
    },
    yala: {
      kind: BANK_MAIL_PUSH_KIND,
      mailDraftId: draftId,
      reemplaza: avisoUnicoIdentificador(unico.referencia),
    },
    [AVISO_UNICO_CLAVE_PENDIENTE]: unico.referencia.toLowerCase(),
    deepLink: bankMailDeepLink(draftId),
  };
}

export type PushSender = (env: Env, req: ApnsPushRequest) => Promise<ApnsPushResult>;

/**
 * Lo que identifica a un movimiento para juntar avisos (2.4, apple-pay-banco-sin-doble-aviso): tipo, importe, moneda,
 * comercio normalizado (las palabras de `match.ts`) y día. Dos correos del mismo pago dan la misma huella.
 */
export function bankMailMovementKey(payload: Pick<DraftPayload, "kind" | "amount" | "currency" | "merchant" | "date">): string {
  return [
    payload.kind ?? "",
    Math.abs(payload.amount).toFixed(2),
    payload.currency?.toUpperCase() ?? "",
    merchantTokens(payload.merchant).join(" "),
    payload.date ?? "",
  ].join("|");
}

/**
 * `apns-collapse-id` del aviso: `bm-` + 32 hex del SHA-256 de la huella (35 bytes, por debajo de los 64 de APNs). Sin
 * datos legibles: el importe y el comercio no viajan en la cabecera.
 */
export async function bankMailCollapseId(
  payload: Pick<DraftPayload, "kind" | "amount" | "currency" | "merchant" | "date"> & { content_hash?: unknown },
): Promise<string> {
  // Con la huella del correo, dos compras reales iguales no se pisan en el centro de notificaciones (YAL-653); el mismo
  // aviso a dos tokens del mismo teléfono sigue dando el mismo id. Sin ella (lo encolado antes), como siempre.
  const huella = draftContentHash(payload);
  const basis = huella ? `${bankMailMovementKey(payload)}|${huella}` : bankMailMovementKey(payload);
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(basis));
  const hex = [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `bm-${hex.slice(0, 32)}`;
}

/** Ventana en que un segundo correo del mismo movimiento ya no avisa: los bancos mandan el duplicado en segundos. */
export const BANK_MAIL_TWIN_WINDOW_MS = 10 * 60 * 1000;

/** La huella del contenido del correo que guardó `processIncomingMail` (YAL-653), o null en lo encolado antes. */
export function draftContentHash(payload: { content_hash?: unknown }): string | null {
  return typeof payload.content_hash === "string" && payload.content_hash ? payload.content_hash : null;
}

/**
 * ¿Hay otro borrador de la cuenta, de los últimos 10 min, con la misma huella de movimiento y el mismo contenido de
 * correo? Entonces este correo es el mismo aviso otra vez (el banco o el reenvío lo mandó dos veces con otro Message-ID;
 * el mismo Message-ID ya lo frena el «visto») y no vuelve a avisar, tanto si el primero avisó como si se calló por
 * Apple Pay. El borrador sí queda en la cola. Dos correos DISTINTOS del mismo importe y comercio son dos compras reales
 * y avisan los dos (YAL-653): hasta el 21-dic-2026 el segundo se callaba. Si alguno de los dos no trae la huella del
 * contenido (lo encolado antes del cambio), se mantiene lo de antes: gemelo. Nunca lanza: ante un error, avisa.
 */
export async function hasRecentTwinDraft(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload & { content_hash?: unknown },
  now = Date.now(),
): Promise<boolean> {
  try {
    const key = bankMailMovementKey(payload);
    const huella = draftContentHash(payload);
    const res = await env.DB.prepare(
      "SELECT id, payload FROM mail_drafts WHERE user_id = ? AND id != ? AND created_at >= ? ORDER BY created_at DESC LIMIT 20",
    )
      .bind(userId, draftId, now - BANK_MAIL_TWIN_WINDOW_MS)
      .all<{ id: string; payload: string }>();
    for (const row of res.results ?? []) {
      let other: DraftPayload;
      try {
        other = JSON.parse(row.payload) as DraftPayload;
      } catch {
        continue;
      }
      // Lo de Yala web y lo de la IA viajan por la misma cola: solo cuenta otro correo del banco.
      if ((other as { source?: string }).source) continue;
      if (typeof other.amount !== "number") continue;
      if (bankMailMovementKey(other) !== key) continue;
      const otra = draftContentHash(other as { content_hash?: unknown });
      // Los dos con huella y distinta: otra compra real, no un repetido.
      if (huella && otra && huella !== otra) continue;
      return true;
    }
    return false;
  } catch {
    return false;
  }
}

/** Cuántos avisos salieron y si alguno falló por algo pasajero (la red, APNs saturado), que reintentar puede arreglar. */
export interface BankMailNoticeResult {
  delivered: number;
  transient: boolean;
}

/** Manda el aviso a los dispositivos de la cuenta y devuelve cuántos salieron. Nunca lanza (`sendBankMailNotice`). */
export async function notifyBankMailDraft(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  send: PushSender = sendPush,
): Promise<number> {
  return (await sendBankMailNotice(env, userId, draftId, payload, send)).delivered;
}

/**
 * Manda el aviso a los dispositivos de la cuenta. Nunca lanza: un aviso que no sale no puede tumbar la lectura, que ya
 * dejó el movimiento en la cola (la app lo trae al abrir, como antes).
 */
export async function sendBankMailNotice(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  send: PushSender = sendPush,
  opciones: BankMailNoticeOptions = {},
): Promise<BankMailNoticeResult> {
  if (!env.APNS_AUTH_KEY || !env.APNS_KEY_ID) {
    serverCanary(env, "bankMailApnsNotConfigured");
    return { delivered: 0, transient: false };
  }
  let tokens: { deviceToken: string; platform: string }[];
  try {
    tokens = await listMailPushTokens(env, userId);
  } catch {
    serverCanary(env, "bankMailTokensUnreadable");
    return { delivered: 0, transient: true };
  }
  if (tokens.length === 0) {
    serverCanary(env, "bankMailNoTokens");
    return { delivered: 0, transient: false };
  }
  // El mismo token dos veces daría dos avisos en el mismo teléfono. En el KV la clave ya es el token en minúsculas, así
  // que no debería pasar; se desduplica igual por valor, por si alguna vez llega por otra vía.
  const seen = new Set<string>();
  tokens = tokens.filter((t) => {
    const k = t.deviceToken.toLowerCase();
    if (seen.has(k)) return false;
    seen.add(k);
    return (!opciones.solo || opciones.solo.includes(k)) && !opciones.excepto?.includes(k);
  });
  // El filtro no dejó a nadie: no es una cuenta sin teléfonos.
  if (tokens.length === 0) return { delivered: 0, transient: false };
  const body = bankMailPushPayload(draftId, payload, opciones);
  const collapseId = opciones.unico ? avisoUnicoIdentificador(opciones.unico.referencia) : await bankMailCollapseId(payload);
  let delivered = 0;
  let transient = false;
  for (const t of tokens) {
    let result: ApnsPushResult;
    try {
      result = await send(env, {
        deviceToken: t.deviceToken,
        sandbox: t.platform === "ios-sandbox",
        pushType: "alert",
        payload: body,
        collapseId,
      });
    } catch {
      transient = true;
      continue;
    }
    if (result.delivered) {
      delivered++;
      continue;
    }
    if (clasificarRespuesta(result) === "reintentar") transient = true;
    const reason = apnsReason(result.body);
    if (reason === "BadDeviceToken" || reason === "Unregistered") {
      await forgetMailPushToken(env, userId, t.deviceToken).catch(() => undefined);
      serverCanary(env, "bankMailPushTokenPruned", reason);
    } else {
      // Sin el token entero ni nada del movimiento: el prefijo basta para cruzarlo con otro log.
      console.log(`[mail-push] apns status=${result.status ?? "-"} reason=${reason ?? "?"} token=${t.deviceToken.slice(0, 8)}`);
      serverCanary(env, "bankMailApnsSendFailed", `${result.status ?? "-"}/${reason ?? (result.transportError ? "transport" : "?")}`);
    }
  }
  serverCanary(env, "bankMailPushDelivered", "", delivered);
  return { delivered, transient };
}

function apnsReason(body: string | undefined): string | undefined {
  if (!body) return undefined;
  try {
    return (JSON.parse(body) as { reason?: string }).reason;
  } catch {
    return undefined;
  }
}
