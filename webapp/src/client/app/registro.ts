/**
 * Lo que la fila de un registro decide sin pintar nada (lote 4 de «Yala web como la app»): qué título lleva, si enseña la
 * píldora de necesidad y lo gastado en un día. Aparte de `FilaRegistro.tsx` para probarlo sin navegador, como `csv.ts`.
 */
import { localeNumeros, texts } from "../i18n";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import { money } from "./format";

const t = texts();

/** Lo que estas reglas leen de un registro (`Movimiento` de `api.ts` lo cumple). */
export interface RegistroBase {
  nota: string | null;
  tipo: "gasto" | "ingreso" | "transferencia" | "ajuste_de_saldo";
  categoria: string | null;
  subcategoria: string | null;
  cuenta: string | null;
  importe_en_divisa_preferida: number | null;
  necesidad?: string | null;
  /** Un gasto de grupo: su fila trae el importe entero, no tu parte. */
  gasto_de_grupo?: boolean;
}

/** Lo que dice la fila en grande: la nota y, sin nota, la subcategoría, la categoría o el tipo. */
export function tituloDe(m: RegistroBase): string {
  return m.nota || m.subcategoria || m.categoria || t.app.tipos[m.tipo] || "";
}

/** La línea de debajo: «subcategoría · cuenta». */
export function subtituloDe(m: RegistroBase): string {
  return [m.subcategoria ?? m.categoria ?? t.app.sinCategoria, m.cuenta ?? t.app.sinCuenta].join(" · ");
}

/** La píldora de necesidad solo en los gastos con subcategoría (`RecordRowPresentationLogic.showsNeedPill`). */
export function muestraNecesidad(m: RegistroBase): boolean {
  return m.tipo === "gasto" && !!m.subcategoria && !!m.necesidad;
}

/**
 * Lo gastado en un día, como la cabecera de día de la app (`DailySpendingCalculator.dayTotals(...).expense`): los gastos
 * con signo (una devolución resta), en la divisa preferida, sin ingresos, transferencias ni ajustes de saldo. `null` si no
 * hay nada que enseñar: ningún gasto, un total de 0 o algún gasto sin importe convertido (no se inventa una conversión).
 *
 * Es el respaldo de cuando no llegó el resumen del servidor, que es quien sabe tu parte de un gasto de grupo. La fila de
 * ese gasto trae el importe entero: con uno en el día, tampoco hay total (no se inventa la parte).
 */
export function gastadoDelDia(rows: RegistroBase[]): number | null {
  let gastado = 0;
  let hay = false;
  for (const m of rows) {
    if (m.tipo !== "gasto") continue;
    if (m.importe_en_divisa_preferida == null || m.gasto_de_grupo) return null;
    gastado -= m.importe_en_divisa_preferida;
    hay = true;
  }
  // `shownSpent` de la app: por debajo de medio céntimo no se enseña.
  return hay && gastado >= 0.005 ? Math.round(gastado * 100) / 100 : null;
}

/** Las etiquetas de una fila: hasta tres, y cuántas quedan para el «+N» (`RecordRowView.tagsRow`). */
export function etiquetasVisibles(etiquetas: readonly string[]): { vistas: string[]; mas: number } {
  return { vistas: etiquetas.slice(0, 3), mas: Math.max(0, etiquetas.length - 3) };
}

/**
 * Una tasa como la escribe la app (`ExchangeRateDisplayFormatter`): desde 1, entre 2 y 4 decimales («3,80», «3,7512»);
 * por debajo, las cifras que hagan falta para ver 4 significativas («0,2667», «0,00004082»). Separadores de `idioma`.
 */
export function formatoTasa(tasa: number, idioma: string): string {
  if (!Number.isFinite(tasa) || tasa <= 0) return "";
  if (tasa >= 1) return new Intl.NumberFormat(idioma, { minimumFractionDigits: 2, maximumFractionDigits: 4 }).format(tasa);
  const decimales = Math.min(12, Math.max(4, 3 - Math.floor(Math.log10(tasa))));
  return new Intl.NumberFormat(idioma, { minimumFractionDigits: decimales, maximumFractionDigits: decimales }).format(tasa);
}

/** El tipo que enseña `SelectorTipo`; `null` si lo elegido en «Filtros» no es ninguno de los tres (transferencias o varios). */
export function tipoALaVista(f: { tipo?: string }): "" | "gasto" | "ingreso" | null {
  const v = f.tipo ?? "";
  return v === "" || v === "gasto" || v === "ingreso" ? v : null;
}

// ─── El calendario (`RegistrosCalendario.tsx`) ─────────────────────────────────────────────────────────────────

/** Por debajo de medio céntimo un día no tiene gasto ni ingreso (`RecordsCalendarDaySummaryLogic.minimumAmount`). */
export const MINIMO = 0.005;

/** La cifra corta de la celda (`CompactAmountFormatter`): «850», «1,2k», «3M», con el separador decimal de la región. */
export function cifraCorta(valor: number, idioma = localeNumeros()): string {
  const v = Math.abs(valor);
  if (v < 1_000) return String(Math.round(v));
  const [escala, sufijo] = v < 1_000_000 ? [v / 1_000, "k"] : [v / 1_000_000, "M"];
  const decimas = Math.round(escala * 10);
  const entero = Math.trunc(decimas / 10);
  const resto = decimas % 10;
  if (resto === 0) return `${entero}${sufijo}`;
  const sep = new Intl.NumberFormat(idioma).formatToParts(1.5).find((p) => p.type === "decimal")?.value ?? ".";
  return `${entero}${sep}${resto}${sufijo}`;
}

/** Los meses («AAAA-MM») que toca un rango de días, en orden. */
export function mesesDe(desde: string, hasta: string): string[] {
  const out: string[] = [];
  let [y, m] = desde.slice(0, 7).split("-").map(Number) as [number, number];
  const fin = hasta.slice(0, 7);
  for (let i = 0; i < 240; i++) {
    const k = `${y}-${String(m).padStart(2, "0")}`;
    out.push(k);
    if (k >= fin) break;
    m += 1;
    if (m > 12) {
      m = 1;
      y += 1;
    }
  }
  return out;
}

/** «Gastaste S/ 30,00 · Entró S/ 1.200,00», lo que dice el día elegido y lo que oye el lector de pantalla. */
export function resumenDelDia(gasto: number, entro: number, divisa: string): string {
  const partes: string[] = [];
  if (gasto >= MINIMO) partes.push(td.diaGastaste(money(gasto, divisa)));
  if (entro >= MINIMO) partes.push(td.diaEntro(money(entro, divisa)));
  return partes.join(" · ");
}

