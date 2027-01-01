/**
 * Exportar (lote 2b; columnas y Excel en el lote 15). El archivo es el del iPhone (`TransactionsExportService`), para
 * que se lea igual y vuelva a entrar en Yala por «Importar»: cabeceras fijas en inglés y en el orden de la app
 * (`ExportColumn.allCases`), fechas `AAAA-MM-DD`, importes con punto y dos decimales sin separador de miles, etiquetas
 * unidas por «;». En CSV: coma como separador, BOM UTF-8 delante (Excel lee bien las tildes), saltos `\n` y las comillas
 * como `csvEscaped`. El Excel (`xlsx.ts`) usa las mismas celdas.
 *
 * Las columnas son las de la app; «Tarjeta» solo se ofrece con una tarjeta de varias divisas (`offeredOrder`). La tarjeta, la
 * hora, la tasa, el reparto, la necesidad cambiada a mano, el tipo, la pareja de una transferencia y la unión de un gasto con sus devoluciones los manda el servidor con
 * `exportar=1` (`columnasDelArchivo`, en `worker/lecturas/registros.ts`).
 *
 * El archivo va del registro más antiguo al más reciente y sin tope, como el de la app (YAL-865): `leerParaExportar` pide de
 * 200 en 200, del más reciente al más antiguo, y les da la vuelta.
 */
import type { ColumnasDelArchivo } from "../../worker/lecturas/registros";

/** Lo que el archivo necesita de un registro (`Movimiento` de `api.ts` lo cumple). */
export interface CsvRow {
  fecha: string | null;
  importe: number | null;
  divisa: string | null;
  cuenta: string | null;
  categoria: string | null;
  subcategoria: string | null;
  etiquetas: string[];
  nota: string | null;
  /** Lo que solo sabe el servidor; sin ello, esas celdas van vacías. */
  columnas?: ColumnasDelArchivo;
}

export const CSV_HEADERS = ["date", "amount", "currency", "account", "category", "subcategory", "tags", "note"] as const;

/** `TransactionsExportService.csvEscaped`: entre comillas si lleva coma, comillas o salto de línea; comillas dobladas. */
export function csvEscaped(value: string): string {
  if (!value) return "";
  const escaped = value.replace(/"/g, '""');
  return /[",\n\r]/.test(value) ? `"${escaped}"` : escaped;
}

function amount(v: number | null): string {
  if (v === null || !Number.isFinite(v)) return "0.00";
  const s = v.toFixed(2);
  return s === "-0.00" ? "0.00" : s;
}

/** Las columnas de la app, en su orden (`ExportColumn.allCases`). `exchange_rate` escribe dos. */
export const COLUMNAS = [
  "date",
  "amount",
  "currency",
  "account",
  "card",
  "category",
  "subcategory",
  "tags",
  "note",
  "split_total",
  "split_portion",
  "time",
  "exchange_rate",
  "need",
  "kind",
  "transfer_id",
  "refund_id",
] as const;
export type Columna = (typeof COLUMNAS)[number];

/** Las que se ofrecen: «Tarjeta», solo si hay una tarjeta con varias monedas. */
export const columnasQueSeOfrecen = (conTarjetas: boolean): Columna[] => COLUMNAS.filter((c) => c !== "card" || conTarjetas);

/** Las cabeceras del archivo: la tasa va con la moneda a la que es (`fileHeaderTitles`). */
export function cabeceras(cols: readonly Columna[]): string[] {
  const elegidas = new Set(cols);
  return COLUMNAS.filter((c) => elegidas.has(c)).flatMap((c) => (c === "exchange_rate" ? ["exchange_rate", "rate_currency"] : [c]));
}

function celda(m: CsvRow, c: string): string {
  const x = m.columnas;
  switch (c) {
    case "date":
      return m.fecha ?? "";
    case "amount":
      return amount(m.importe);
    case "currency":
      return (m.divisa ?? "").toUpperCase();
    case "account":
      return m.cuenta ?? "";
    case "category":
      return m.categoria ?? "";
    case "subcategory":
      return m.subcategoria ?? "";
    case "tags":
      return m.etiquetas.join(";");
    case "note":
      return m.nota ?? "";
    default:
      return x ? (x[c as keyof ColumnasDelArchivo] ?? "") : "";
  }
}

/** Las filas del archivo, sin escapar: cada celda en el orden de `cabeceras`. */
export function celdas(rows: readonly CsvRow[], cols: readonly Columna[]): string[][] {
  const heads = cabeceras(cols);
  return rows.map((m) => heads.map((h) => celda(m, h)));
}

/** El CSV. Sin columnas elegidas, las ocho de siempre. */
export function buildCsv(rows: CsvRow[], cols: readonly Columna[] = CSV_HEADERS): string {
  const heads = cabeceras(cols);
  const lines = [heads.join(","), ...celdas(rows, cols).map((r) => r.map(csvEscaped).join(","))];
  return `\uFEFF${lines.join("\n")}`;
}

/** Una página de `/api/registros?exportar=1`. */
interface PaginaDelArchivo<T> {
  movimientos: T[];
  siguiente_cursor: string | null;
  columnas?: Record<string, ColumnasDelArchivo>;
}

/**
 * Todos los registros del archivo, del más antiguo al más reciente. `pedir` recibe el cursor de cada página; cuando la nube dice
 * que son muchas peticiones (`esperar` devuelve los milisegundos), espera y repite esa página, hasta cinco veces seguidas.
 */
export async function leerParaExportar<T extends { id: string }>(
  pedir: (cursor: string | null) => Promise<PaginaDelArchivo<T>>,
  o: { alAvanzar?: (n: number) => void; esperar?: (err: unknown) => number | null; dormir?: (ms: number) => Promise<void> } = {},
): Promise<(T & { columnas?: ColumnasDelArchivo })[]> {
  const dormir = o.dormir ?? ((ms: number) => new Promise<void>((r) => setTimeout(r, ms)));
  const filas: (T & { columnas?: ColumnasDelArchivo })[] = [];
  let cursor: string | null = null;
  let fallos = 0;
  for (;;) {
    let p: PaginaDelArchivo<T>;
    try {
      p = await pedir(cursor);
    } catch (err) {
      const ms = fallos < 5 ? (o.esperar?.(err) ?? null) : null;
      if (ms === null) throw err;
      fallos += 1;
      await dormir(ms);
      continue;
    }
    fallos = 0;
    for (const m of p.movimientos) filas.push({ ...m, columnas: p.columnas?.[m.id] });
    o.alAvanzar?.(filas.length);
    cursor = p.siguiente_cursor;
    if (!cursor) return filas.reverse();
  }
}
