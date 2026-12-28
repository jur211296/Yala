/**
 * `POST /v1/pro/offer-signature` (YAL-786): firma la oferta promocional de una campaña vigente.
 *
 * Auth: la sesión de App Attest (`requireSession`), como la IA y los tipos de cambio. No pide cuenta de Yala: quien compra Pro
 * puede tener sus datos solo en su iCloud. Se exige también en `observe`.
 *
 * La app manda la campaña y una transacción suya; el producto y la oferta salen de la campaña, así que nadie puede pedir la
 * firma de otra oferta. Que la persona tenga o haya tenido suscripción lo comprueba Apple al comprar.
 */
import * as Sentry from "@sentry/cloudflare";
import type { Context } from "hono";
import type { Env } from "../env";
import { requireSession } from "../auth";
import { errorBody, jsonError, type YalaErrorType } from "../errors";
import type { CheckRequest, RateLimitResult } from "../rate_limiter";
import { campanaVigente } from "./campanas";
import { firmarOferta, llaveDeCompras } from "./firma";

/** Por dispositivo. Una compra gasta una firma; el resto es margen para reintentos. Se aplica también en `observe`. */
export const LIMITE_FIRMAS: CheckRequest = { category: "pro_offer_signature", daily: 30, burstPerMin: 6 };

const TRANSACTION_ID = /^\d{1,32}$/;

/** `code` distingue el motivo dentro del mismo `type`; la app decide con él. */
function rechazo(type: YalaErrorType, code: string, message: string, status: number): Response {
  console.log(`[gw-err] ${status} ${type}/${code}: ${message}`);
  return Response.json(errorBody(type, message, code), { status });
}

const sinConfigurar = () =>
  rechazo("yala_unavailable", "pro_offers_not_configured", "Las ofertas de Pro no están disponibles.", 503);

export async function handleFirmaDeOferta(c: Context<{ Bindings: Env }>): Promise<Response> {
  const claims = await requireSession(c);
  if (claims instanceof Response) return claims;

  const limitador = c.env.RATE_LIMITER.get(c.env.RATE_LIMITER.idFromName(claims.keyId));
  const res = await limitador.fetch("https://ratelimiter/check", { method: "POST", body: JSON.stringify(LIMITE_FIRMAS) });
  const { allowed, reason } = (await res.json()) as RateLimitResult;
  if (!allowed) {
    const type = reason === "burst" ? "yala_quota_burst" : "yala_quota_daily";
    return jsonError(type, "Límite de uso alcanzado. Intenta más tarde.", 429, { "X-Yala-Limit": reason ?? "daily" });
  }

  const llave = llaveDeCompras(c.env);
  if (!llave) return sinConfigurar();

  let body: { campaignId?: unknown; transactionId?: unknown } | null;
  try {
    body = await c.req.json();
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  const campaignId = body?.campaignId;
  const transactionId = body?.transactionId;
  if (typeof campaignId !== "string" || typeof transactionId !== "string" || !TRANSACTION_ID.test(transactionId)) {
    return jsonError("yala_bad_request", "Faltan campaignId o transactionId, o no son válidos.", 400);
  }

  const campana = campanaVigente(c.env.PRO_OFFER_CAMPAIGNS, campaignId, Date.now());
  if (!campana) return rechazo("yala_feature_off", "pro_campaign_not_active", "Esa campaña no está vigente.", 403);

  let jws: string;
  try {
    jws = await firmarOferta(llave, { productId: campana.productId, offerId: campana.offerId, transactionId });
  } catch (err) {
    // Llave mal pegada: para la app es lo mismo que no tenerla, pero hay que enterarse.
    Sentry.captureException(err);
    return sinConfigurar();
  }
  return Response.json(
    { campaignId: campana.id, productId: campana.productId, offerId: campana.offerId, jws },
    { headers: { "cache-control": "no-store" } },
  );
}
