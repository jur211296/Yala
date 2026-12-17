/**
 * Yala Pro en Ajustes (lote 17 de la auditoría del 16-dic-2026): si la cuenta es Pro y hasta cuándo.
 *
 * Se lee de `account_entitlements` (migración `0002` del gateway), en la base D1 que el Worker ya tiene enlazada como
 * `DRAFTS_DB`: es la misma que la del gateway (`wrangler.toml`, mismo `database_id` en staging y en producción). Solo
 * lectura: el plan se compra, se cambia y se cancela en el iPhone.
 *
 * Lo que sale de aquí son tres datos: Pro sí o no, mensual o anual, y la fecha en que vence. Nunca la compra:
 * `original_transaction_id`, `bound_via` y el resto de columnas ni se piden (`SELECT` con nombre, no `*`).
 *
 * La regla es la del gateway (`isProActive` en `gateway/src/db.ts`): Pro mientras `entitlement_expires_at` sea mayor que
 * ahora. Una suscripción vencida, o una fila sin fecha, sale como gratis.
 */
/**
 * Lo que se usa de la D1. A mano y no `Env`: la página importa los tipos de este archivo y se compila sin los de Cloudflare.
 */
export interface LectorD1 {
  prepare(sql: string): { bind(...valores: unknown[]): { first<T>(): Promise<T | null> } };
}

export type TipoDePlan = "mensual" | "anual";

export interface Plan {
  pro: boolean;
  /** Mensual o anual, por el producto de la App Store; `null` si no es Pro o el producto no se reconoce. */
  tipo: TipoDePlan | null;
  /** Hasta cuándo, en milisegundos desde 1970; `null` si no es Pro. */
  hasta: number | null;
}

export const PLAN_GRATIS: Plan = { pro: false, tipo: null, hasta: null };

interface Fila {
  entitlement_product: string | null;
  entitlement_expires_at: number | null;
}

/** El tipo de plan por el producto (`com.yala.pro.monthly`, `com.yala.pro.yearly` en `StoreKitManager`). */
export function tipoDePlan(producto: string | null | undefined): TipoDePlan | null {
  if (!producto) return null;
  if (/yearly|annual/i.test(producto)) return "anual";
  if (/monthly/i.test(producto)) return "mensual";
  return null;
}

/** Lo que dice una fila a esta hora. Sin fila, gratis. */
export function leerPlan(fila: Fila | null | undefined, nowMs: number): Plan {
  if (!fila || fila.entitlement_expires_at == null) return PLAN_GRATIS;
  const vence = Number(fila.entitlement_expires_at);
  if (!Number.isFinite(vence) || vence <= nowMs) return PLAN_GRATIS;
  return { pro: true, tipo: tipoDePlan(fila.entitlement_product), hasta: vence };
}

/** El plan de la persona de la sesión. */
export async function plan(db: LectorD1, sub: string, nowMs: number): Promise<Plan> {
  const fila = await db.prepare("SELECT entitlement_product, entitlement_expires_at FROM account_entitlements WHERE user_id = ?")
    .bind(sub.toLowerCase())
    .first<Fila>();
  return leerPlan(fila, nowMs);
}
