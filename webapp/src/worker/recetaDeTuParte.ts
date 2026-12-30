/**
 * La receta de tu parte de un gasto de grupo partida en líneas (YAL-850): cómo se guarda, cómo se lee, si cuadra y qué línea está
 * mal. Port de `GroupSplitLinesRecipe` y `GroupSplitLinesEditorLogic` de la app. La usan la hoja y el Worker (`partirTuParte.ts`).
 */
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const LINEAS_MAX = 20;

export interface Linea {
  /** UUID en mayúsculas, como `uuidString`. */
  id: string;
  tipo: "gasto" | "recarga";
  importe: number;
  subcategoria: string | null;
  cuenta: string | null;
}

/** Lo que hace falta para la tarjeta «Tu parte». */
export interface ParaPartir {
  /** La pata que lleva la receta. */
  id: string;
  nombre: string;
  total: number;
  parte: number;
  divisa: string;
  pagasteTu: boolean;
  /** De dónde sale una recarga: la cuenta con que pagaste o «Grupos». */
  origen: string;
  /** Las cuentas que pueden recibir una recarga: tuyas, sin archivar y en la moneda del gasto. */
  destinos: { id: string; nombre: string }[];
  lineas: Linea[];
  grupo: string | null;
  gasto: string;
}

/** Los decimales de una divisa (`AccountCurrencyPlanLogic.fractionDigits`). */
export function decimalesDe(divisa: string): number {
  try {
    return new Intl.NumberFormat("en", { style: "currency", currency: divisa }).resolvedOptions().maximumFractionDigits ?? 2;
  } catch {
    return 2;
  }
}
/** El importe en la unidad más pequeña de su divisa: en enteros, 500 + 10 da 510 exacto. */
export const unidades = (n: number, divisa: string) => Math.round((n + Number.EPSILON * Math.sign(n)) * 10 ** decimalesDe(divisa));
export const deUnidades = (u: number, divisa: string) => u / 10 ** decimalesDe(divisa);

/** Lo que falta para llegar a tu parte; negativo si sobra; 0 si cuadra. */
export function falta(lineas: readonly Pick<Linea, "importe">[], parte: number, divisa: string): number {
  return deUnidades(unidades(parte, divisa) - lineas.reduce((s, l) => s + unidades(l.importe, divisa), 0), divisa);
}

/** ¿Se puede guardar esta línea? Un gasto pide su categoría; una recarga, una cuenta que sirva. */
export function lineaCompleta(l: Linea, divisa: string, destinos: readonly { id: string }[]): boolean {
  if (!(l.importe > 0) || Math.abs(deUnidades(unidades(l.importe, divisa), divisa) - l.importe) > 1e-9) return false;
  return l.tipo === "gasto" ? !!l.subcategoria : destinos.some((d) => d.id === l.cuenta);
}

export function sePuedeGuardar(lineas: readonly Linea[], p: Pick<ParaPartir, "parte" | "divisa" | "destinos">): boolean {
  return (
    lineas.length > 0 && lineas.length <= LINEAS_MAX && new Set(lineas.map((l) => l.id)).size === lineas.length &&
    lineas.every((l) => lineaCompleta(l, p.divisa, p.destinos)) && falta(lineas, p.parte, p.divisa) === 0
  );
}

/** Una sola línea de gasto es lo de siempre: sin receta. */
const esUnSoloGasto = (lineas: readonly Linea[]) => lineas.length === 1 && lineas[0]!.tipo === "gasto";

/** La línea que representa la pata conservada: la primera de gasto; sin ninguna, la primera si pagó otro y ninguna si pagaste tú. */
export function ancla(lineas: readonly Linea[], pagasteTu: boolean): Linea | null {
  return lineas.find((l) => l.tipo === "gasto") ?? (pagasteTu ? null : (lineas[0] ?? null));
}

/** El texto de la receta, igual que `JSONEncoder` con las claves ordenadas. `null`: nada que guardar. */
export function escribirReceta(lineas: readonly Linea[]): string | null {
  if (lineas.length === 0 || esUnSoloGasto(lineas)) return null;
  return JSON.stringify({
    l: lineas.map((l) => ({
      a: String(l.importe),
      ...(l.tipo === "recarga" ? { d: l.cuenta!.toUpperCase() } : {}),
      i: l.id.toUpperCase(),
      k: l.tipo === "recarga" ? "t" : "e",
      ...(l.tipo === "gasto" ? { s: l.subcategoria!.toUpperCase() } : {}),
    })),
    v: 1,
  });
}
/** La marca de una pata que sale de la línea `id`. El puente la busca por su texto exacto. */
export const marcaDe = (id: string) => `{"of":"${id.toUpperCase()}","v":1}`;

type Guardado = { tipo: "nada" } | { tipo: "receta"; lineas: Linea[] } | { tipo: "marca"; de: string } | { tipo: "posterior" } | { tipo: "ilegible" };

/** `GroupSplitLinesRecipe.parse`. Una versión posterior no se pisa. */
export function leerReceta(raw: string | null | undefined): Guardado {
  if (!raw) return { tipo: "nada" };
  try {
    const o = JSON.parse(raw) as { v?: unknown; of?: unknown; l?: unknown; k?: unknown };
    if (typeof o?.v !== "number" || !Number.isInteger(o.v) || o.v < 1) return { tipo: "ilegible" };
    if (o.v > 1) return { tipo: "posterior" };
    if (typeof o.of === "string" && o.l == null) return !UUID_RE.test(o.of) ? { tipo: "ilegible" } : o.k == null ? { tipo: "marca", de: o.of.toUpperCase() } : { tipo: "posterior" };
    if (!Array.isArray(o.l) || o.of != null || o.l.length === 0) return { tipo: "ilegible" };
    const lineas: Linea[] = [];
    for (const x of o.l as { i?: unknown; k?: unknown; a?: unknown; s?: unknown; d?: unknown }[]) {
      const importe = typeof x.a === "string" && /^-?\d+(\.\d+)?$/.test(x.a) ? Number(x.a) : Number.NaN;
      const ref = (v: unknown) => (v == null ? null : typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : undefined);
      const [s, d] = [ref(x.s), ref(x.d)];
      if (typeof x.i !== "string" || !UUID_RE.test(x.i) || (x.k !== "e" && x.k !== "t") || !Number.isFinite(importe) || s === undefined || d === undefined) return { tipo: "ilegible" };
      lineas.push({ id: x.i.toUpperCase(), tipo: x.k === "t" ? "recarga" : "gasto", importe, subcategoria: s, cuenta: d });
    }
    return { tipo: "receta", lineas };
  } catch {
    return { tipo: "ilegible" };
  }
}
