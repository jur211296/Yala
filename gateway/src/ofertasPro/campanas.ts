/**
 * Campañas de ofertas de Yala Pro (YAL-786). Viven en la var `PRO_OFFER_CAMPAIGNS` (JSON) y salen por `GET /config` en
 * `pro.campaigns`; `POST /v1/pro/offer-signature` solo firma la oferta de una que esté vigente. El contrato con la app está en
 * `docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md`.
 *
 * Fail-closed por campaña: la que tenga un campo mal se descarta entera, con una línea en el log, y las demás siguen.
 */
import { PRO_PRODUCT_IDS } from "../storekit/verifyStoreKitJWS";

/**
 * A quién le toca. `hadPro`: estuvo suscrito y ya no. `hasPro`: lo está hoy. No existe un valor para quien nunca tuvo Pro, a
 * propósito: Apple no aplica una oferta promocional a esa persona y Jürgen decidió (27-dic-2026) que solo vea el mes gratis.
 */
export const AUDIENCES = ["hadPro", "hasPro"] as const;
/** Dónde se enseña: la banda de la página de Yala Pro y el aviso de Pro del Panel. */
export const MOMENTS = ["proPage", "panelNotice"] as const;

export type Audience = (typeof AUDIENCES)[number];
export type Moment = (typeof MOMENTS)[number];

export interface ProCampaign {
  id: string;
  /** Título por idioma (los códigos de `Yala/Resources/*.lproj`). `es` y `en` son obligatorios: son el respaldo. */
  title: Record<string, string>;
  productId: string;
  /** Identificador de la oferta promocional en App Store Connect. */
  offerId: string;
  audience: Audience[];
  moments: Moment[];
  /** Primer y último día, AAAA-MM-DD, los dos incluidos y en el calendario de cada persona. */
  startsOn: string;
  endsOn: string;
  /** Como mucho `maxTimes` veces cada `perDays` días. Lo cuenta la app. */
  frequencyCap: { maxTimes: number; perDays: number };
}

const HORA_MS = 3_600_000;
const ID = /^[A-Za-z0-9._-]{1,64}$/;
const IDIOMA = /^[a-z]{2}(-[A-Za-z0-9]{2,4})?$/;

/** Medianoche UTC de un día AAAA-MM-DD, o `null` si no existe (2027-02-30). */
function diaUTC(dia: unknown): number | null {
  if (typeof dia !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(dia)) return null;
  const ms = Date.parse(`${dia}T00:00:00Z`);
  return !Number.isNaN(ms) && new Date(ms).toISOString().slice(0, 10) === dia ? ms : null;
}

function subconjunto<T extends string>(valor: unknown, permitidos: readonly T[]): valor is T[] {
  return Array.isArray(valor) && valor.length > 0 && valor.every((v) => permitidos.includes(v));
}

function enteroPositivo(valor: unknown): valor is number {
  return Number.isInteger(valor) && (valor as number) >= 1;
}

function titulosValidos(valor: unknown): valor is Record<string, string> {
  if (typeof valor !== "object" || valor === null || Array.isArray(valor)) return false;
  const t = valor as Record<string, unknown>;
  return (
    "es" in t && "en" in t &&
    Object.entries(t).every(([k, v]) => IDIOMA.test(k) && typeof v === "string" && v.trim().length > 0)
  );
}

/** El campo que está mal, o la campaña limpia (solo los campos del contrato). */
function leerCampana(valor: unknown): ProCampaign | string {
  if (typeof valor !== "object" || valor === null) return "no es un objeto";
  const c = valor as Record<string, unknown>;
  if (typeof c.id !== "string" || !ID.test(c.id)) return "id";
  if (!titulosValidos(c.title)) return "title";
  if (typeof c.productId !== "string" || !PRO_PRODUCT_IDS.includes(c.productId)) return "productId";
  if (typeof c.offerId !== "string" || !ID.test(c.offerId)) return "offerId";
  if (!subconjunto(c.audience, AUDIENCES)) return "audience";
  if (!subconjunto(c.moments, MOMENTS)) return "moments";
  const inicio = diaUTC(c.startsOn);
  if (inicio === null) return "startsOn";
  const fin = diaUTC(c.endsOn);
  if (fin === null || fin < inicio) return "endsOn";
  const tope = c.frequencyCap as Record<string, unknown> | null | undefined;
  if (!enteroPositivo(tope?.maxTimes) || !enteroPositivo(tope?.perDays)) return "frequencyCap";
  return {
    id: c.id,
    title: c.title,
    productId: c.productId,
    offerId: c.offerId,
    audience: c.audience,
    moments: c.moments,
    startsOn: c.startsOn as string,
    endsOn: c.endsOn as string,
    frequencyCap: { maxTimes: tope.maxTimes, perDays: tope.perDays },
  };
}

/** Lee la var. `descartadas` dice qué se quitó y por qué: lo mira el test que vigila `wrangler.toml`. */
export function leerCampanas(raw: string | undefined): { campanas: ProCampaign[]; descartadas: string[] } {
  if (!raw || raw.trim() === "") return { campanas: [], descartadas: [] };
  let lista: unknown;
  try {
    lista = JSON.parse(raw);
  } catch {
    return { campanas: [], descartadas: ["PRO_OFFER_CAMPAIGNS no es JSON"] };
  }
  if (!Array.isArray(lista)) return { campanas: [], descartadas: ["PRO_OFFER_CAMPAIGNS no es una lista"] };
  const campanas: ProCampaign[] = [];
  const descartadas: string[] = [];
  lista.forEach((valor, i) => {
    const leida = leerCampana(valor);
    if (typeof leida === "string") descartadas.push(`campaña ${i}: ${leida}`);
    else if (campanas.some((c) => c.id === leida.id)) descartadas.push(`campaña ${i}: id repetido`);
    else campanas.push(leida);
  });
  return { campanas, descartadas };
}

function campanasConAviso(raw: string | undefined): ProCampaign[] {
  const { campanas, descartadas } = leerCampanas(raw);
  if (descartadas.length > 0) console.log(`[pro-offers] descartadas: ${descartadas.join("; ")}`);
  return campanas;
}

/** Cuánto antes de empezar sale una campaña en `/config`. Cubre su caché HTTP (300 s) y la relectura de la app (6 h). */
const ANTELACION_MS = 24 * HORA_MS;

/** El primer instante en que es `startsOn` en algún sitio del mundo: el primero en llegar es UTC+14. */
function empieza(c: ProCampaign): number {
  return diaUTC(c.startsOn)! - 14 * HORA_MS;
}

function haEmpezado(c: ProCampaign, now: number): boolean {
  return now >= empieza(c);
}

/** ¿Pasó ya `endsOn` en todo el mundo? El último en acabar es UTC-12. */
function haTerminado(c: ProCampaign, now: number): boolean {
  return now >= diaUTC(c.endsOn)! + (24 + 12) * HORA_MS;
}

/**
 * Lo que publica `/config`: las vigentes y las que empiezan en las próximas 24 h (`ANTELACION_MS`). La antelación va a
 * propósito: la app relee `/config` como mucho cada 6 h y solo al abrirse, así que sin ella la campaña empezaría tarde. Más
 * allá no se publica nada: `/config` lo lee cualquiera. Publicada no es usable: la firma sigue pidiendo `campanaVigente`.
 */
export function campanasPublicadas(raw: string | undefined, now: number): ProCampaign[] {
  return campanasConAviso(raw).filter((c) => now >= empieza(c) - ANTELACION_MS && !haTerminado(c, now));
}

/** La campaña con ese id, solo si hoy está dentro de sus fechas en algún huso. */
export function campanaVigente(raw: string | undefined, id: string, now: number): ProCampaign | null {
  return campanasConAviso(raw).find((c) => c.id === id && haEmpezado(c, now) && !haTerminado(c, now)) ?? null;
}
