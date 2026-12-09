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

const MERCHANT_MAX = 40;

/** Símbolos que la app enseña igual; el resto, con su código ISO delante. */
const SYMBOLS: Record<string, string> = { PEN: "S/", USD: "US$", EUR: "€", GBP: "£", MXN: "MX$", BRL: "R$", JPY: "¥" };

/** «S/ 1,250.50». Sin divisa, solo la cifra. El gateway no formatea dinero en ningún otro sitio: esto es solo el aviso. */
export function formatNoticeAmount(amount: number, currency: string | null): string {
  const number = new Intl.NumberFormat("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(Math.abs(amount));
  if (!currency) return number;
  return `${SYMBOLS[currency] ?? currency} ${number}`;
}

export interface BankMailAlert {
  "title-loc-key": string;
  "loc-key": string;
  "loc-args": string[];
}

export function composeBankMailAlert(
  payload: Pick<DraftPayload, "kind" | "amount" | "currency" | "merchant" | "merchant_name">,
): BankMailAlert {
  const amount = formatNoticeAmount(payload.amount, payload.currency);
  // El nombre limpio si la lectura lo dio (2.3.1): «Apple» en vez de «APPLE.COM/BILL».
  const shown = payload.merchant_name?.trim() ? payload.merchant_name : payload.merchant;
  const merchant = shown?.replace(/\s+/g, " ").trim().slice(0, MERCHANT_MAX) ?? "";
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

export function bankMailPushPayload(draftId: string, payload: DraftPayload): Record<string, unknown> {
  return {
    aps: {
      alert: composeBankMailAlert(payload),
      sound: "default",
      "thread-id": BANK_MAIL_THREAD_ID,
      "content-available": 1,
      // La extensión del iPhone puede cambiar el texto antes de enseñarlo: «ya está unido» si el gasto ya llegó por otra
      // fuente. Sin la extensión (o si falla), iOS enseña el aviso tal cual.
      "mutable-content": 1,
    },
    yala: { kind: BANK_MAIL_PUSH_KIND, mailDraftId: draftId, match: bankMailMatch(payload) },
    deepLink: bankMailDeepLink(draftId),
  };
}

export type PushSender = (env: Env, req: ApnsPushRequest) => Promise<ApnsPushResult>;

/**
 * Manda el aviso a los dispositivos de la cuenta. Nunca lanza: un aviso que no sale no puede tumbar la lectura, que ya
 * dejó el movimiento en la cola (la app lo trae al abrir, como antes). Devuelve cuántos salieron.
 */
export async function notifyBankMailDraft(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  send: PushSender = sendPush,
): Promise<number> {
  if (!env.APNS_AUTH_KEY || !env.APNS_KEY_ID) {
    serverCanary(env, "bankMailApnsNotConfigured");
    return 0;
  }
  let tokens: { deviceToken: string; platform: string }[];
  try {
    tokens = await listMailPushTokens(env, userId);
  } catch {
    serverCanary(env, "bankMailTokensUnreadable");
    return 0;
  }
  if (tokens.length === 0) {
    serverCanary(env, "bankMailNoTokens");
    return 0;
  }
  const body = bankMailPushPayload(draftId, payload);
  let delivered = 0;
  for (const t of tokens) {
    let result: ApnsPushResult;
    try {
      result = await send(env, { deviceToken: t.deviceToken, sandbox: t.platform === "ios-sandbox", pushType: "alert", payload: body });
    } catch {
      continue;
    }
    if (result.delivered) {
      delivered++;
      continue;
    }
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
  return delivered;
}

function apnsReason(body: string | undefined): string | undefined {
  if (!body) return undefined;
  try {
    return (JSON.parse(body) as { reason?: string }).reason;
  } catch {
    return undefined;
  }
}
