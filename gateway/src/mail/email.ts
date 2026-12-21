import type { Env } from "../env";
import { recordUsage, usageRecord, usageSink, type AIUsageSink } from "../ai/usage";
import { codeFromRecipient, mailConfig } from "./address";
import { gmailConfirmationParts, gmailTemplateShape, isGmailForwardingConfirmation } from "./gmail";
import { parseMail, textForModel, type ParsedMail } from "./mime";
import { confirmarPagoApplePay } from "./applepay-pendiente";
import { actualizarTarjetaApplePay, cerrarTarjetaConfirmada, type DatosDelCorreo, type TarjetaCompletada } from "./liveactivity";
import { enlaceCorreo, llenar, LOCALE_NUMEROS_POR_DEFECTO, montoCompacto } from "./liveactivityCorreo/contrato";
import { listarTokensInicio } from "./liveactivityCorreo/guardado";
import { abrirTarjetaCorreo } from "./liveactivityCorreo/tarjeta";
import type { MovimientoCorreo } from "./match";
import { bankMailSuggestion, formatNoticeAmount, hasRecentTwinDraft, noticeMerchant, notifyBankMailDraft } from "./notify";
import { isUsableReading, MAIL_READ_ROUTE, readBankEmail, type MailContext, type ReadOutcome } from "./read";
import {
  countReceived,
  getAddressByCode,
  insertDraftOnce,
  isSeen,
  markSeen,
  readMailContext,
  saveGmailConfirmation,
  type DraftPayload,
} from "./store";

/**
 * Entrada de Email Routing: `auto+<code>@yalainbox.com` → este Worker (el `email` del export de `index.ts`).
 *
 * El orden importa, y cada paso corta antes de gastar en el siguiente:
 *   1. ¿Es nuestra la dirección? Si no, se rechaza (rebota a quien la mandó).
 *   2. Tamaño: un aviso de banco pesa unos KB; más de 256 KB se rechaza sin leerlo.
 *   3. Techo diario por dirección (50).
 *   4. La confirmación de Gmail (código y/o enlace): se guarda y termina. No pasa por la IA.
 *   5. El mismo aviso dos veces (Message-ID) se lee una vez. Aquí solo se COMPRUEBA: el «visto» se escribe al final.
 *   6. La IA lee el aviso. Un fallo del proveedor no deja «visto»: un reenvío lo reintenta.
 *   7. Si es un movimiento con importe, queda en la cola de la cuenta hasta que la app lo recoja, y se avisa al iPhone
 *      (2.3, `notify.ts`). Con la lista de la persona (`/mail/context`), la lectura del paso 6 propone además categoría
 *      y cuenta en la misma llamada. El borrador y su «visto» se guardan en una sola transacción (`insertDraftOnce`):
 *      con D1 saturada nunca queda un aviso visto sin borrador, y la reentrega lo crea. Lo que no es un movimiento
 *      deja su «visto» solo, para no volver a leerlo.
 *   8. Sin doble aviso (2.4): si el movimiento es el mismo pago que el teléfono ya registró por Apple Pay
 *      (`applepay-pendiente.ts`, regla fuerte de `match.ts`), o el mismo correo del banco otra vez en 10 min, con otro
 *      Message-ID pero el mismo contenido (`hasRecentTwinDraft`; dos correos distintos son dos compras y avisan los dos,
 *      YAL-653), el borrador queda en la cola igual pero el aviso no sale. Cualquier error: avisa.
 *      Si la tarjeta de Apple Pay de ese pago sigue dentro de sus 5 minutos y la app registró su token, el correo la
 *      COMPLETA con sus datos y un solo «Aprobar en Yala» (`completarTarjetaApplePay`, decisiones 1B y 2A del 21-dic-2026);
 *      si ya se fue, no se abre nada y la Bandeja une el gasto en silencio (5A). En ningún caso se abre la tarjeta del correo.
 *   9. Un gasto que sí avisa abre primero su tarjeta (Live Activity) si la persona tiene un teléfono que la admite
 *      (2.4, `liveactivityCorreo/tarjeta.ts`): entonces el aviso espera 5 minutos. Si no se abre, el aviso va ahora.
 *
 * Gratis y sin cupo para todos desde el 2026-11-29 (decisión de Jürgen): ni Pro ni cupo de prueba deciden si se lee.
 * Los frenos que quedan son los de arriba: dirección, tamaño, techo diario y duplicado. Hasta ese día había un cupo de
 * 5 correos sin Pro, y el Pro se miraba solo por CUENTA (`account_entitlements`): el de TestFlight, que es Sandbox, nunca
 * llega ahí en producción (`sync/entitlement.ts`), así que un tester Pro se quedaba sin leer.
 *
 * Nunca se loguea ni se guarda el correo: los logs llevan el desenlace y, como mucho, los tokens.
 */
export const MAX_RAW_BYTES = 256 * 1024;

export type MailOutcome =
  | "rejected_unknown"
  | "rejected_size"
  | "daily_cap"
  | "gmail_code"
  | "duplicate"
  | "provider_failed"
  | "unreadable"
  | "not_transaction"
  | "draft";

export interface IncomingMail {
  to: string;
  rawSize: number;
  raw(): Promise<ArrayBuffer>;
  setReject(reason: string): void;
}

export interface MailDeps {
  read?: (text: string, env: Env, today: string, context: MailContext | null) => Promise<ReadOutcome>;
  /** La lista de la persona para la IA (`POST /mail/context`); por defecto la del KV. */
  context?: (env: Env, userId: string) => Promise<MailContext | null>;
  /** El aviso al iPhone (2.3); por defecto el de `notify.ts`. Nunca lanza. */
  notify?: (env: Env, userId: string, draftId: string, payload: DraftPayload) => Promise<number>;
  /** ¿Es el mismo pago que uno de Apple Pay ya registrado? Devuelve su id (y lo confirma) o null. Nunca lanza. */
  applePay?: (env: Env, userId: string, mov: MovimientoCorreo, now: number) => Promise<string | null>;
  /** ¿Es el segundo correo del mismo movimiento? Nunca lanza. */
  twin?: (env: Env, userId: string, draftId: string, payload: DraftPayload, now: number) => Promise<boolean>;
  /**
   * La tarjeta de Apple Pay del pago confirmado se completa con los datos del correo si sigue viva (YAL-647). Devuelve
   * `"enviado"` si salió el `update`. Nunca lanza.
   */
  completarApplePay?: (env: Env, userId: string, pagoId: string, draftId: string, payload: DraftPayload, now: number) => Promise<TarjetaCompletada>;
  /** La tarjeta de Apple Pay del pago confirmado pasa a «el banco lo confirmó» (2.4, pieza 2b). Nunca lanza. */
  liveActivity?: (env: Env, userId: string, pagoId: string, now: number) => Promise<unknown>;
  /** La tarjeta (Live Activity) del gasto (2.4). `true` si se abrió: el aviso lo manda el cron si nadie la usa. Nunca lanza. */
  tarjeta?: (env: Env, userId: string, draftId: string, payload: DraftPayload, now: number) => Promise<boolean>;
  now?: () => number;
  /** Registro de uso de S1 (`ai/usage.ts`); por defecto el de `env`. */
  usage?: AIUsageSink;
}

/** Tarea y cubo con que la lectura del correo aparece en `yala_ai_usage`. */
export const MAIL_USAGE_TASK = "mail.read";
export const MAIL_USAGE_CATEGORY = "mail";

const defaultRead = (text: string, env: Env, today: string, context: MailContext | null) =>
  readBankEmail(text, { keys: { openai: env.OPENAI_API_KEY } }, today, context);

export async function processIncomingMail(msg: IncomingMail, env: Env, deps: MailDeps = {}): Promise<MailOutcome> {
  const now = deps.now?.() ?? Date.now();
  const read = deps.read ?? defaultRead;

  const code = codeFromRecipient(msg.to, mailConfig(env));
  const address = code ? await getAddressByCode(env, code) : null;
  if (!address) {
    msg.setReject("Esta dirección de Yala no existe.");
    return "rejected_unknown";
  }
  if (msg.rawSize > MAX_RAW_BYTES) {
    msg.setReject("El correo es demasiado grande para leerlo.");
    return "rejected_size";
  }
  if (!(await countReceived(env, address.user_id, now))) return "daily_cap";

  const mail = await parseMail(await msg.raw());

  if (isGmailForwardingConfirmation(mail)) {
    const parts = gmailConfirmationParts(mail);
    if (parts.code || parts.link) await saveGmailConfirmation(env, address.user_id, parts, now);
    const found = parts.code && parts.link ? "both" : parts.code ? "code" : parts.link ? "link" : "none";
    // Sin código, la forma del correo (sin cifras, correos ni enlaces): así se ve en el log si Google cambió la plantilla.
    console.log(`[mail] gmail found=${found}${parts.code ? "" : ` shape=${gmailTemplateShape(mail)}`}`);
    return "gmail_code";
  }

  const hash = await messageHash(mail);
  if (await isSeen(env, address.user_id, hash)) return "duplicate";

  // Para todos: con la lista de la persona, la MISMA lectura propone categoría y cuenta (2.3).
  const context = await (deps.context ?? readMailContext)(env, address.user_id);
  const startedAt = Date.now();
  const outcome = await read(textForModel(mail), env, new Date(now).toISOString().slice(0, 10), context);
  if (outcome.call) {
    recordUsage(
      deps.usage ?? usageSink(env),
      usageRecord({
        task: MAIL_USAGE_TASK,
        category: MAIL_USAGE_CATEGORY,
        provider: MAIL_READ_ROUTE.provider,
        model: outcome.call.model,
        status: outcome.call.status,
        finishReason: outcome.call.finishReason,
        usage: outcome.call.usage,
        ms: Date.now() - startedAt,
        attempts: outcome.call.attempts,
      }),
    );
  }
  if (!outcome.ok) {
    if (outcome.providerFailed) {
      console.log(`[mail] provider_failed status=${outcome.status}`);
      return "provider_failed";
    }
    await markSeen(env, address.user_id, hash, now);
    console.log(`[mail] unreadable status=${outcome.status}`);
    return "unreadable";
  }
  const r = outcome.reading;
  if (!isUsableReading(r) || r.amount === null) {
    await markSeen(env, address.user_id, hash, now);
    return "not_transaction";
  }

  const payload: DraftPayload & { content_hash: string } = {
    kind: r.kind,
    amount: r.amount,
    currency: r.currency,
    merchant: r.merchant,
    merchant_name: r.merchantName,
    date: r.date,
    bank: r.bank,
    account_last4: r.accountLast4,
    account_kind: r.accountKind,
    suggested_subcategory: r.subcategory,
    suggested_subcategory_confidence: r.subcategoryConfidence,
    suggested_account: r.account,
    suggested_account_confidence: r.accountConfidence,
    // La huella del contenido (remitente, asunto y cuerpo), nunca el texto: separa el mismo correo reenviado con otro
    // Message-ID de una segunda compra real del mismo importe y comercio (`hasRecentTwinDraft`, YAL-653).
    content_hash: await contentHash(mail),
  };
  const draftId = await insertDraftOnce(env, address.user_id, hash, payload, now);
  // Otro reparto del mismo aviso guardó el suyo mientras este se leía: no hay segundo borrador ni segundo aviso.
  if (draftId === null) return "duplicate";
  // Sin doble aviso (2.4): el borrador ya está en la cola —la Bandeja lo une al de Apple Pay al abrir—, pero si Yala ya
  // avisó de este pago por Apple Pay, o este es el segundo correo del mismo movimiento, el aviso no sale. Sin datos en
  // el log: solo por qué se calló.
  const mov: MovimientoCorreo = {
    kind: payload.kind,
    amount: payload.amount,
    currency: payload.currency,
    merchant: payload.merchant,
    last4: payload.account_last4,
    date: payload.date,
    receivedAt: now,
  };
  const pagoApplePay = await (deps.applePay ?? confirmarPagoApplePay)(env, address.user_id, mov, now);
  if (pagoApplePay) {
    console.log("[mail] aviso=callado motivo=applepay");
    // Si la tarjeta de ese pago sigue en sus 5 minutos y la app registró su token, el correo la completa (YAL-647). La hora
    // se toma de nuevo: leer el correo tarda segundos y los 5 minutos cuentan desde el pago.
    const hora = deps.now?.() ?? Date.now();
    const completada = await (deps.completarApplePay ?? completarTarjetaApplePay)(env, address.user_id, pagoApplePay, draftId, payload, hora);
    // Si no se completó, como antes: con `LIVEACTIVITY_PUSH` encendido, la misma tarjeta pasa a «el banco lo confirmó».
    if (completada !== "enviado") await (deps.liveActivity ?? cerrarTarjetaConfirmada)(env, address.user_id, pagoApplePay, now);
    return "draft";
  }
  if (await (deps.twin ?? hasRecentTwinDraft)(env, address.user_id, draftId, payload, now)) {
    console.log("[mail] aviso=callado motivo=gemelo");
    return "draft";
  }
  // La hora se toma de nuevo: leer el correo tarda segundos y los 5 minutos cuentan desde que la tarjeta sale.
  if (await (deps.tarjeta ?? abrirTarjetaCorreo)(env, address.user_id, draftId, payload, deps.now?.() ?? Date.now())) {
    console.log("[mail] aviso=aplazado motivo=tarjeta");
    return "draft";
  }
  // El aviso va DESPUÉS de dejar el movimiento en la cola: si la app abre por él, ya lo encuentra.
  await (deps.notify ?? notifyBankMailDraft)(env, address.user_id, draftId, payload);
  return "draft";
}

/**
 * Los datos del correo para la tarjeta de Apple Pay, con los textos de la plantilla que guarda el teléfono (la de la tarjeta
 * del correo, `POST /mail/liveactivity/inicio-token`). El servidor no traduce: sin plantilla, `null` y no se cambia nada.
 */
export async function datosDelCorreo(env: Env, userId: string, draftId: string, payload: DraftPayload): Promise<DatosDelCorreo | null> {
  const [t] = await listarTokensInicio(env, userId);
  if (!t) return null;
  const p = t.plantilla;
  const locale = p.localeNumeros ?? LOCALE_NUMEROS_POR_DEFECTO;
  const monto = formatNoticeAmount(payload.amount, payload.currency, locale);
  const comercio = noticeMerchant(payload);
  const { cuenta, categoria } = bankMailSuggestion(payload);
  return {
    cifra: monto,
    detalle: comercio,
    compacto: montoCompacto(payload.amount, payload.currency, p.monedaPrincipal, locale),
    enlace: enlaceCorreo(draftId),
    cuenta,
    categoria,
    aprobarEnYala: p.aprobarEnYala,
    elegirEnYala: p.elegirEnYala,
    resumenAccesible: llenar(p.resumenAccesible, monto, comercio),
  };
}

/** El correo completa la tarjeta de Apple Pay del pago `pagoId` (YAL-647). Nunca lanza. */
export function completarTarjetaApplePay(
  env: Env,
  userId: string,
  pagoId: string,
  draftId: string,
  payload: DraftPayload,
  now = Date.now(),
  send?: Parameters<typeof actualizarTarjetaApplePay>[5],
): Promise<TarjetaCompletada> {
  return actualizarTarjetaApplePay(env, userId, pagoId, () => datosDelCorreo(env, userId, draftId, payload), now, send);
}

/** Huella de un aviso: su Message-ID; sin él, el asunto y el cuerpo. SHA-256 en hex: nunca se guarda el texto. */
export async function messageHash(mail: Pick<ParsedMail, "messageId" | "subject" | "text" | "from">): Promise<string> {
  return sha256Hex(mail.messageId?.trim() || contentBasis(mail));
}

/**
 * Huella del CONTENIDO del aviso, sin el Message-ID: remitente, asunto y cuerpo tal cual (YAL-653). El mismo correo que
 * llega dos veces con otro Message-ID da la misma; dos compras reales dan otra, porque el banco escribe en cada aviso la
 * hora o el número de operación. SHA-256 en hex: nunca se guarda el texto.
 */
export async function contentHash(mail: Pick<ParsedMail, "subject" | "text" | "from">): Promise<string> {
  return sha256Hex(contentBasis(mail));
}

function contentBasis(mail: Pick<ParsedMail, "subject" | "text" | "from">): string {
  return `${mail.from}\n${mail.subject}\n${mail.text}`;
}

async function sha256Hex(basis: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(basis));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Adaptador del `ForwardableEmailMessage` de Cloudflare a lo que usa `processIncomingMail`. */
export async function handleEmail(message: ForwardableEmailMessage, env: Env): Promise<void> {
  const outcome = await processIncomingMail(
    {
      to: message.to,
      rawSize: message.rawSize,
      raw: () => new Response(message.raw).arrayBuffer(),
      setReject: (reason) => message.setReject(reason),
    },
    env,
  );
  console.log(`[mail] outcome=${outcome}`);
}
