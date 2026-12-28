/**
 * Firma de una oferta promocional de StoreKit 2 en formato JWS compacto, el que recibe
 * `Product.PurchaseOption.promotionalOffer(_:compactJWS:)`. Formato: Apple, «Generating JWS to sign App Store requests»
 * (leído el 27-dic-2026). Sin `exp` a propósito: Apple rechaza la petición si lo lleva y calcula la caducidad desde `iat`.
 */
import { importPKCS8, SignJWT } from "jose";
import { acceptedBundleIDs, type Env } from "../env";

export interface LlaveDeCompras {
  pem: string;
  keyId: string;
  issuerId: string;
  bundleId: string;
}

/** La llave de compras dentro de la app, o `null` si falta alguna de sus tres piezas. */
export function llaveDeCompras(env: Env): LlaveDeCompras | null {
  const bundleId = acceptedBundleIDs(env)[0];
  if (!env.IAP_AUTH_KEY || !env.IAP_KEY_ID || !env.IAP_ISSUER_ID || !bundleId) return null;
  return { pem: env.IAP_AUTH_KEY, keyId: env.IAP_KEY_ID, issuerId: env.IAP_ISSUER_ID, bundleId };
}

export async function firmarOferta(
  llave: LlaveDeCompras,
  oferta: { productId: string; offerId: string; transactionId: string },
): Promise<string> {
  // Un secret pegado puede llegar con `\n` literales (igual que en push/apns.ts y sync/siwa.ts).
  const key = await importPKCS8(llave.pem.replace(/\\n/g, "\n").trim(), "ES256");
  return new SignJWT({
    bid: llave.bundleId,
    nonce: crypto.randomUUID(),
    productId: oferta.productId,
    offerIdentifier: oferta.offerId,
    transactionId: oferta.transactionId,
  })
    .setProtectedHeader({ alg: "ES256", kid: llave.keyId, typ: "JWT" })
    .setIssuer(llave.issuerId)
    .setAudience("promotional-offer")
    .setIssuedAt()
    .sign(key);
}
