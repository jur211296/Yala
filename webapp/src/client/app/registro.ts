/**
 * Lo que la fila de un registro decide sin pintar nada (lote 4 de «Yala web como la app»): qué título lleva, si enseña la
 * píldora de necesidad y lo gastado en un día. Aparte de `FilaRegistro.tsx` para probarlo sin navegador, como `csv.ts`.
 */
import { localeNumeros, texts } from "../i18n";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import { tLista as tl } from "../i18n/areas/registros-lista";
import { tDevolucion } from "../i18n/areas/devoluciones-e";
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
  /** La venta de un grupo que aún no te pagan, o ya pagada. */
  cobro?: "por_cobrar" | "cobrado" | null;
  /** La cuenta es la de Grupos, que la app lleva por dentro: la fila nombra el grupo en su lugar. */
  cuenta_de_sistema?: boolean;
  /** Un gasto con devoluciones: lo que te queda. Y una devolución: su gasto (YAL-931). */
  mi_parte?: { importe: number; aprox: boolean };
  devolucion?: { gasto: string; nombre: string | null };
}

/** Lo que dice la fila en grande: la nota y, sin nota, la subcategoría, la categoría o el tipo. */
export function tituloDe(m: RegistroBase): string {
  return m.nota || (m.devolucion && tDevolucion.nombre) || m.subcategoria || m.categoria || t.app.tipos[m.tipo] || "";
}

/** La categoría como la dice la fila (`RecordRowPresentationLogic.categoryCaption`): «Venta • Por cobrar», «Devolución de gasto • Cena». */
export function categoriaDeFila(m: RegistroBase): string {
  if (m.devolucion) return `${tDevolucion.nombre} • ${m.devolucion.nombre ?? t.app.tipos.gasto}`;
  const nombre = m.subcategoria ?? m.categoria ?? t.app.sinCategoria;
  return m.cobro ? `${nombre} • ${m.cobro === "por_cobrar" ? tl.porCobrar : tl.cobrado}` : nombre;
}

/** La cuenta de la fila; en la de Grupos, el nombre del grupo si se sabe (`RecordRowView.displayedAccountName`). */
export function cuentaDeFila(m: RegistroBase, grupo?: string | null): string {
  return (m.cuenta_de_sistema && grupo) || (m.cuenta ?? t.app.sinCuenta);
}

/**
 * Las dos líneas de la fila: «Uber / Taxi • BCP» y, sin nota, «Taxi / BCP», sin repetir la categoría. Una devolución dice su gasto en
 * el sitio de la cuenta, como en el iPhone.
 */
export function lineasDeFila(m: RegistroBase, grupo?: string | null): { titulo: string; debajo: string } {
  const cuenta = cuentaDeFila(m, grupo);
  return m.nota ? { titulo: m.nota, debajo: m.devolucion ? categoriaDeFila(m) : `${categoriaDeFila(m)} • ${cuenta}` } : { titulo: categoriaDeFila(m), debajo: cuenta };
}

/** El tono del importe (`RecordRowPresentationLogic.amountStyle`): lo que no es gasto ni ingreso va en gris; una devolución es dinero que entró. */
export function tonoDeFila(m: RegistroBase): "" | " in" | " neutro" {
  return m.tipo === "ingreso" || m.devolucion ? " in" : m.tipo === "gasto" ? "" : " neutro";
}

/** La píldora de necesidad solo en los gastos con subcategoría (`RecordRowPresentationLogic.showsNeedPill`). */
export function muestraNecesidad(m: RegistroBase): boolean {
  return m.tipo === "gasto" && !m.devolucion && !!m.subcategoria && !!m.necesidad;
}

/**
 * Lo gastado en un día, como la cabecera de día de la app (`DailySpendingCalculator.dayTotals(...).expense`): los gastos
 * con signo (una devolución resta), en la divisa preferida, sin ingresos, transferencias ni ajustes de saldo. `null` si no
 * hay nada que enseñar: ningún gasto, un total de 0 o algún gasto sin importe convertido (no se inventa una conversión).
 *
 * Es el respaldo de cuando no llegó el resumen del servidor, que es quien sabe tu parte de un gasto de grupo. La fila de
 * ese gasto trae el importe entero: con uno en el día, tampoco hay total (no se inventa la parte). Una devolución no cuenta en su día
 * y «Mi parte» de un gasto viene en su moneda, no en la preferida: con uno en el día, tampoco.
 */
export function gastadoDelDia(rows: RegistroBase[]): number | null {
  let gastado = 0;
  let hay = false;
  for (const m of rows) {
    if (m.tipo !== "gasto" || m.devolucion) continue;
    if (m.mi_parte || m.importe_en_divisa_preferida == null || m.gasto_de_grupo) return null;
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

/** Un mes de la lista: cuántos registros se ven y lo gastado, con signo (una devolución resta). */
export interface MesDeLista {
  mes: string;
  registros: number;
  gastado: number;
}

/** Los meses de la lista, del más reciente al más antiguo (`RecordsMonthSectionsLogic.months`). */
export function mesesDeLaLista(cuantos: Readonly<Record<string, number>>, gastos: Readonly<Record<string, number>>): MesDeLista[] {
  const out = new Map<string, MesDeLista>();
  for (const [dia, n] of Object.entries(cuantos)) {
    const mes = dia.slice(0, 7);
    const m = out.get(mes) ?? { mes, registros: 0, gastado: 0 };
    m.registros += n;
    m.gastado += gastos[dia] ?? 0;
    out.set(mes, m);
  }
  return [...out.values()].map((m) => ({ ...m, gastado: Math.round(m.gastado * 100) / 100 })).sort((a, b) => (a.mes < b.mes ? 1 : -1));
}

/** Los meses por los que se mueve el calendario: del primer registro al último, dentro del período. Sin registros, uno solo. */
export function mesesConDatos(desde: string, hasta: string, hoy: string, cuantos: Readonly<Record<string, number>>): string[] {
  const dias = Object.keys(cuantos)
    .filter((d) => d >= desde && d <= hasta)
    .sort();
  if (dias.length === 0) return [(hoy < desde || hoy > hasta ? hasta : hoy).slice(0, 7)];
  return mesesDe(dias[0]!, dias[dias.length - 1]!);
}

/** El día de más gasto de todo el período, que es la barra llena del calendario (`DailySpendingCalculator.maxSpending`). */
export function maximoDelPeriodo(gastos: Readonly<Record<string, number>>, desde: string, hasta: string): number {
  return Object.entries(gastos).reduce((max, [d, v]) => (d >= desde && d <= hasta ? Math.max(max, v) : max), 0);
}

/** El largo de la barra de un día, en %: su parte del máximo, sin mínimo (`DailySpendingBar`). */
export function largoDeBarra(gasto: number, maximo: number): number {
  return maximo > 0 && gasto > 0 ? Math.min(100, Math.round((gasto / maximo) * 1000) / 10) : 0;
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

