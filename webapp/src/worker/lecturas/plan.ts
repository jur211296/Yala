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

// ─── La oferta de hoy (YAL-860) ────────────────────────────────────────────────────────────────────────────────

/** Una campaña de Yala Pro para esta persona. La página la enseña solo entre sus dos días, en su calendario. */
export interface OfertaPro {
  /** Por idioma; `es` y `en` vienen siempre. */
  titulo: Record<string, string>;
  desde: string;
  hasta: string;
}

const DIA = /^\d{4}-\d{2}-\d{2}$/;

function leerOferta(c: unknown): OfertaPro | null {
  if (!c || typeof c !== "object") return null;
  const { title, audience, moments, startsOn, endsOn } = c as Record<string, unknown>;
  const lista = (v: unknown, x: string) => Array.isArray(v) && v.includes(x);
  if (!title || typeof title !== "object" || typeof startsOn !== "string" || typeof endsOn !== "string" || !DIA.test(startsOn) || !DIA.test(endsOn)) return null;
  return lista(audience, "hadPro") && lista(moments, "proPage") ? { titulo: title as Record<string, string>, desde: startsOn, hasta: endsOn } : null;
}

/**
 * Las ofertas que le tocan a quien ya tuvo Pro y hoy no, como la app (`ProCampaignLogic.publico`): a quien nunca lo tuvo le
 * toca el mes gratis de siempre, y a quien se lo devolvieron, ninguna. Los precios no viajan: los pone la App Store en el
 * iPhone, que es donde se compra. Si algo no se puede leer, no hay oferta que enseñar.
 */
export async function ofertaVigente(l: {
  env: { DRAFTS_DB: LectorD1; GATEWAY_WEB_AI?: { proCampaigns?(): Promise<unknown> } };
  sub: string;
  nowMs: number;
}): Promise<{ ofertas: OfertaPro[] }> {
  try {
    const fila = await l.env.DRAFTS_DB.prepare("SELECT entitlement_product, entitlement_expires_at FROM account_entitlements WHERE user_id = ?")
      .bind(l.sub.toLowerCase())
      .first<Fila>();
    const vencio = Number(fila?.entitlement_expires_at ?? 0);
    if (!l.env.GATEWAY_WEB_AI?.proCampaigns || vencio === 0 || vencio > l.nowMs) return { ofertas: [] };
    const lista = await l.env.GATEWAY_WEB_AI.proCampaigns();
    return { ofertas: Array.isArray(lista) ? lista.map(leerOferta).filter((o) => o !== null) : [] };
  } catch (err) {
    console.log(JSON.stringify({ evento: "web_oferta_pro", error: err instanceof Error ? err.name : "desconocido" }));
    return { ofertas: [] };
  }
}
