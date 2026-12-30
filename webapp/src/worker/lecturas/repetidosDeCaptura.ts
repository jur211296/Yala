/**
 * Lo leído dos veces (paridad, NUEVO-43) y la categoría habitual de un comercio (NUEVO-44). Puro.
 *
 * Los repetidos son la regla de `DraftDeduplicationService` de la app: mismo monto (un céntimo de margen), mismo día y texto
 * parecido. Además, y a diferencia de ella, un gasto y un ingreso no se repiten, ni dos montos iguales en monedas
 * distintas: la web lee juntos movimientos en varias.
 */
import { canonico } from "../../client/app/conciliadorMotor";
import { distancia } from "../nombresDeBoleta";

export interface Comparable {
  tipo: "gasto" | "ingreso";
  importe: number | null;
  divisa: string | null;
  /** «AAAA-MM-DD». */
  fecha: string | null;
  descripcion: string;
}

const normal = (s: string) =>
  s
    .toLowerCase()
    .replace(/[^\p{L}\p{M}\p{N}\s]/gu, "")
    .replace(/\s+/g, " ")
    .trim();

export function notasParecidas(a: string, b: string): boolean {
  const x = normal(a);
  const y = normal(b);
  if (!x || !y) return x === y;
  if (x.includes(y) || y.includes(x)) return true;
  const largo = Math.max([...x].length, [...y].length);
  return distancia(x, y) <= (largo <= 15 ? 3 : largo * 0.2);
}

export function esRepetido(a: Comparable, b: Comparable): boolean {
  if (a.tipo !== b.tipo || a.importe === null || b.importe === null || !a.fecha || a.fecha !== b.fecha) return false;
  if (Math.round(Math.abs(a.importe - b.importe) * 10_000) > 100) return false;
  if (a.divisa && b.divisa && a.divisa !== b.divisa) return false;
  return notasParecidas(a.descripcion, b.descripcion);
}

/** Quita lo que ya espera en la Bandeja y lo que sale dos veces en la misma lectura, y dice cuántos de cada uno. */
export function sinRepetidos<P extends Comparable>(leidos: readonly P[], enBandeja: readonly Comparable[]): { unicos: P[]; repetidos: { lectura: number; bandeja: number } } {
  const unicos: P[] = [];
  const repetidos = { lectura: 0, bandeja: 0 };
  for (const p of leidos) {
    if (enBandeja.some((b) => esRepetido(p, b))) repetidos.bandeja += 1;
    else if (unicos.some((u) => esRepetido(p, u))) repetidos.lectura += 1;
    else unicos.push(p);
  }
  return { unicos, repetidos };
}

/**
 * La subcategoría que más se usa con cada comercio, a partir de los registros (del más reciente al más antiguo). Con
 * empate, la última usada. Clave: `claveDeComercio`.
 */
export function habitualesDe(registros: readonly { note: string | null; subcategory_ref: string | null }[], esIngreso: (subcategoria: string) => boolean | null): Map<string, string> {
  const veces = new Map<string, Map<string, number>>();
  for (const r of registros) {
    const ingreso = r.subcategory_ref ? esIngreso(r.subcategory_ref) : null;
    if (ingreso === null || !canonico(r.note ?? "")) continue;
    const clave = claveDeComercio(r.note!, ingreso);
    const suyas = veces.get(clave) ?? new Map<string, number>();
    suyas.set(r.subcategory_ref!, (suyas.get(r.subcategory_ref!) ?? 0) + 1);
    veces.set(clave, suyas);
  }
  // `sort` es estable y el mapa conserva la llegada: con empate queda primero el más reciente.
  return new Map([...veces].map(([clave, suyas]) => [clave, [...suyas].sort((a, b) => b[1] - a[1])[0]![0]]));
}

export const claveDeComercio = (comercio: string, esIngreso: boolean): string => `${esIngreso ? "+" : "-"}${canonico(comercio)}`;
