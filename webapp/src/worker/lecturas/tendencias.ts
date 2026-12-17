/**
 * Estadísticas › Tendencias (lote 12 de la auditoría del 16-dic-2026): entradas, salidas y saldo en el tiempo, agrupados
 * según el período, con el período anterior al lado; total, por cuenta y por divisa; y el gasto por día de la semana.
 *
 * Ports de la app:
 * - La agrupación: `StatisticsChartGranularityLogic.cashFlowGrouping` (día en los períodos cortos, mes en los largos y año
 *   con más de tres años de datos).
 * - Los tramos con los huecos rellenos y el saldo acumulado: `BalanceTrendCalculator.calculateTrend`.
 * - El gasto por día de la semana: `WeekdaySpendingCalculator` y `WeekdayDataSufficiency` (espera de cuatro semanas,
 *   período corto y el día más caro).
 * - El orden de los días: `WeekdayBarChart.weekdayOrder` (`Calendar.orderedWeekdays`).
 *
 * Lo que entra y cómo se suma es lo de Resumen (`filasDe`, la regla de `summarize`), así que las barras de un período
 * suman su Resumen. Dos diferencias a propósito con `BalanceTrendCalculator`, que la app ya no pinta en Tendencias: un
 * movimiento sin categoría cuenta por su signo (como en el resto de Estadísticas) y una devolución resta de su lado (allí
 * sumaba su magnitud). El período anterior es el de Resumen (`anteriorA`): hasta el día equivalente a hoy.
 *
 * Los casos de `BalanceTrendCalculatorTests` y `WeekdaySpendingCalculatorTests` están en `test/tendencias.test.ts`.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, addMonths, daysInclusive, InvalidInputError, monthStart, txDay, weekStart, yearStart, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { onScreen, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { eligibleForStats, preferredAmount, storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { round2, type AccountRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, type ToolContext } from "../../../../shared-core/src/toolCore";
import { anteriorA, filasDe, filtroDe } from "./estadisticas";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Limites, type TipoPeriodo } from "./periodos";
import { calendarioDe } from "./registros";

// ─── Los tipos de la respuesta ─────────────────────────────────────────────────────────────────────────────────

export type Agrupacion = "dia" | "semana" | "mes" | "anio";

/** Un tramo de la gráfica: un día, una semana, un mes o un año, recortado al período. */
export interface Tramo {
  desde: Day;
  hasta: Day;
  ingresos: number;
  /** Lo que salió, en positivo; una devolución lo baja. */
  gastos: number;
  neto: number;
  /** Lo que entró menos lo que salió desde el principio del período hasta el final de este tramo. */
  saldo: number;
}

export interface Totales {
  ingresos: number;
  gastos: number;
  neto: number;
}

export interface Serie extends Totales {
  tramos: Tramo[];
  aproximado: boolean;
}

/** Una cuenta o una divisa. Sus importes, en `divisa`. */
export interface SerieDe extends Serie {
  id: string;
  nombre: string;
  divisa: string;
  /** Sus totales en el período anterior, o `null` si no se compara. */
  anterior: Totales | null;
}

/** Un día de la semana: 1 = domingo … 7 = sábado, como `Calendar`. */
export interface DiaSemana {
  dia: number;
  total: number;
  movimientos: number;
  /** Cuántas veces sale ese día en el período. */
  veces: number;
  /** Por cada vez que sale el día, no por movimiento. */
  promedio: number;
  /** Lo que se convirtió con una tasa dudosa, en magnitud. */
  dudoso: number;
}

export type MasCaro =
  | { tipo: "habitual"; dia: number }
  | { tipo: "una"; dia: number; importe: number }
  | { tipo: "pocas"; dia: number; promedio: number; veces: number };

export interface GastoPorDia {
  /** En el orden de la semana de la app (empieza en `primerDia`). */
  dias: DiaSemana[];
  /** La tarjeta espera sus cuatro semanas de historia: cuándo estará y cuántas lleva. */
  espera: { listo: Day; semanas: number } | null;
  /** Los días del período si son menos de cuatro semanas: la cifra es lo gastado en ellos. */
  dias_cortos: number | null;
  /** Una semana tipo (la suma del promedio de cada día) o, en un período corto, lo gastado. */
  cifra: number;
  cifra_aproximada: boolean;
  mas_caro: MasCaro | null;
}

export interface Tendencias {
  periodo: string;
  calendario: Calendario;
  divisa: string;
  agrupacion: Agrupacion;
  limites: Limites;
  anterior: Limites | null;
  total: Serie;
  total_anterior: Serie | null;
  por_cuenta: SerieDe[];
  por_divisa: SerieDe[];
  semana: GastoPorDia;
  /** Los de una divisa que la app no reconoce: no suman. */
  sin_convertir: number;
  incompleto: boolean;
}

// ─── La agrupación ─────────────────────────────────────────────────────────────────────────────────────────────

/** Tres años de datos: desde ahí, una barra por año (`SmartAxisHelper.yearsOnlyAxisMinDays`). */
export const DIAS_PARA_ANIOS = 3 * 365;

/** `cashFlowGrouping`: `dias` es cuánto cubren los datos dentro del período, o `null` sin datos. */
export function agrupacionDe(tipo: TipoPeriodo, dias: number | null): Agrupacion {
  switch (tipo) {
    case "semana":
    case "7dias":
    case "mes":
    case "pasado":
    case "30dias":
      return "dia";
    case "anio":
    case "anio_pasado":
    case "todo":
    case "rango":
      return dias !== null && dias > DIAS_PARA_ANIOS ? "anio" : "mes";
  }
}

/** `dataSpanDays`: del registro más antiguo del período a su final, sin pasar de hoy. */
export function diasDeDatos(primero: Day | null, { desde, hasta }: Limites, hoy: Day): number | null {
  if (!primero) return null;
  const inicio = primero > desde ? primero : desde;
  const fin = hasta < hoy ? hasta : hoy;
  return fin > inicio ? daysInclusive(inicio, fin) - 1 : 0;
}

/** El primer día del tramo al que pertenece un día (`TrendGrouping.dateKey`). */
export function inicioDeTramo(dia: Day, a: Agrupacion, primerDia: 1 | 2): Day {
  switch (a) {
    case "dia":
      return dia;
    case "semana":
      return weekStart(dia, primerDia);
    case "mes":
      return monthStart(dia);
    case "anio":
      return yearStart(dia);
  }
}

function siguiente(dia: Day, a: Agrupacion): Day {
  switch (a) {
    case "dia":
      return addDays(dia, 1);
    case "semana":
      return addDays(dia, 7);
    case "mes":
      return addMonths(dia, 1);
    case "anio":
      return addMonths(dia, 12);
  }
}

// ─── Los tramos ────────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que suma un movimiento: su día, su lado y su importe hacia ese lado (un gasto, positivo; su devolución, negativa). */
export interface Punto {
  dia: Day;
  ingreso: boolean;
  valor: number;
  aprox: number;
}

/**
 * `BalanceTrendCalculator.calculateTrend`: un tramo por cada día, semana, mes o año del período, también los vacíos, y el
 * saldo acumulado al final de cada uno. Lo de fuera del período no entra.
 */
export function serie(puntos: readonly Punto[], a: Agrupacion, lim: Limites, primerDia: 1 | 2): Serie {
  const por = new Map<Day, { ingresos: number; gastos: number }>();
  let [ingresos, gastos, aprox] = [0, 0, 0];
  for (const p of puntos) {
    if (p.dia < lim.desde || p.dia > lim.hasta) continue;
    const k = inicioDeTramo(p.dia, a, primerDia);
    const v = por.get(k) ?? { ingresos: 0, gastos: 0 };
    if (p.ingreso) v.ingresos += p.valor;
    else v.gastos += p.valor;
    por.set(k, v);
    if (p.ingreso) ingresos += p.valor;
    else gastos += p.valor;
    aprox += p.aprox;
  }
  const tramos: Tramo[] = [];
  let saldo = 0;
  for (let k = inicioDeTramo(lim.desde, a, primerDia); k <= lim.hasta; k = siguiente(k, a)) {
    const v = por.get(k) ?? { ingresos: 0, gastos: 0 };
    saldo += v.ingresos - v.gastos;
    const fin = addDays(siguiente(k, a), -1);
    tramos.push({
      desde: k < lim.desde ? lim.desde : k,
      hasta: fin > lim.hasta ? lim.hasta : fin,
      ingresos: round2(v.ingresos),
      gastos: round2(v.gastos),
      neto: round2(v.ingresos - v.gastos),
      saldo: round2(saldo),
    });
  }
  return { tramos, ingresos: round2(ingresos), gastos: round2(gastos), neto: round2(ingresos - gastos), aproximado: marksApproximate(aprox, Math.abs(ingresos) + Math.abs(gastos)) };
}

// ─── El gasto por día de la semana ─────────────────────────────────────────────────────────────────────────────

/** 1 = domingo … 7 = sábado. */
export const diaDeLaSemana = (dia: Day): number => new Date(`${dia}T12:00:00Z`).getUTCDay() + 1;

/** `Calendar.orderedWeekdays`: los siete, empezando por el primer día de la semana; uno fuera de 1…7 empieza en domingo. */
export function ordenSemana(primerDia: number): number[] {
  const p = Number.isInteger(primerDia) && primerDia >= 1 && primerDia <= 7 ? primerDia : 1;
  return Array.from({ length: 7 }, (_, i) => ((p - 1 + i) % 7) + 1);
}

/** `weekdayOccurrences`: cuántas veces sale cada día entre esos dos días, los dos incluidos. */
export function vecesPorDia({ desde, hasta }: Limites): Map<number, number> {
  const total = hasta < desde ? 0 : daysInclusive(desde, hasta);
  const out = new Map<number, number>();
  for (let d = 1; d <= 7; d++) out.set(d, Math.floor(total / 7));
  let dia = desde;
  for (let i = 0; i < total % 7; i++, dia = addDays(dia, 1)) out.set(diaDeLaSemana(dia), out.get(diaDeLaSemana(dia))! + 1);
  return out;
}

/** `WeekdaySpendingCalculator.calculate`: los gastos de cada día, en magnitud, y su promedio por cada vez que sale el día. */
export function gastoPorDia(puntos: readonly Punto[], lim: Limites): DiaSemana[] {
  const veces = vecesPorDia(lim);
  const dias = new Map<number, { total: number; movimientos: number; dudoso: number }>();
  for (const p of puntos) {
    if (p.ingreso || p.dia < lim.desde || p.dia > lim.hasta) continue;
    const d = diaDeLaSemana(p.dia);
    const v = dias.get(d) ?? { total: 0, movimientos: 0, dudoso: 0 };
    v.total += Math.abs(p.valor);
    v.movimientos += 1;
    v.dudoso += p.aprox;
    dias.set(d, v);
  }
  return Array.from({ length: 7 }, (_, i) => {
    const dia = i + 1;
    const v = dias.get(dia) ?? { total: 0, movimientos: 0, dudoso: 0 };
    const n = veces.get(dia) ?? 0;
    return { dia, total: round2(v.total), movimientos: v.movimientos, veces: n, promedio: n > 0 ? v.total / n : 0, dudoso: v.dudoso };
  });
}

/** `WeekdayDataSufficiency.requiredDays`: cuatro semanas. */
export const DIAS_NECESARIOS = 28;

/** `WeekdayDataSufficiency.waiting`: `null` si la tarjeta ya puede salir o si no hay registros. */
export function espera(primerRegistro: Day | null, hoy: Day): GastoPorDia["espera"] {
  if (!primerRegistro) return null;
  const llevo = Math.max(0, primerRegistro > hoy ? 0 : daysInclusive(primerRegistro, hoy));
  if (llevo >= DIAS_NECESARIOS) return null;
  const listo = addDays(primerRegistro, DIAS_NECESARIOS - 1);
  return { listo: listo > hoy ? listo : hoy, semanas: Math.min(3, Math.floor(llevo / 7)) };
}

/** `WeekdayDataSufficiency.priciest`: el día de mayor promedio y cómo se nombra según cuántas veces salió. */
export function masCaro(dias: readonly DiaSemana[]): MasCaro | null {
  let top: DiaSemana | null = null;
  for (const d of [...dias].sort((a, b) => a.dia - b.dia)) if (d.promedio > 0 && (top === null || d.promedio > top.promedio)) top = d;
  if (!top || top.veces < 1) return null;
  if (top.veces === 1) return { tipo: "una", dia: top.dia, importe: top.total };
  if (top.veces < 4) return { tipo: "pocas", dia: top.dia, promedio: round2(top.promedio), veces: top.veces };
  return { tipo: "habitual", dia: top.dia };
}

/** La tarjeta entera: los siete días en el orden de la semana de la app, su cifra y su frase. */
export function tarjetaSemana(dias: readonly DiaSemana[], primerDia: number, primerRegistro: Day | null, hoy: Day): GastoPorDia {
  const suma = dias.reduce((s, d) => s + d.veces, 0);
  const cortos = suma > 0 && suma < DIAS_NECESARIOS ? suma : null;
  const semanaTipo = dias.reduce((s, d) => s + d.promedio, 0);
  const total = dias.reduce((s, d) => s + d.total, 0);
  const dudosoSemana = dias.reduce((s, d) => s + (d.veces > 0 ? d.dudoso / d.veces : 0), 0);
  const dudosoTotal = dias.reduce((s, d) => s + d.dudoso, 0);
  const orden = ordenSemana(primerDia);
  return {
    dias: orden.map((n) => dias.find((d) => d.dia === n)!).map((d) => ({ ...d, promedio: round2(d.promedio), dudoso: round2(d.dudoso) })),
    espera: espera(primerRegistro, hoy),
    dias_cortos: cortos,
    cifra: round2(cortos === null ? semanaTipo : total),
    cifra_aproximada: cortos === null ? marksApproximate(dudosoSemana, semanaTipo) : marksApproximate(dudosoTotal, Math.abs(total)),
    mas_caro: masCaro(dias),
  };
}

// ─── Por cuenta y por divisa ───────────────────────────────────────────────────────────────────────────────────

const minus = (s: string) => s.toLowerCase();

/** Una tarjeta con varias divisas es una sola cuenta: cada línea, a su principal. */
function principales(cuentas: Iterable<AccountRow>): (id: string) => AccountRow | undefined {
  const lista = [...cuentas];
  const porId = new Map(lista.map((a) => [minus(a.sync_id), a]));
  const deLinea = new Map<string, string>();
  for (const [cabeza, lineas] of linesByHead(lista)) for (const l of lineas) deLinea.set(l, cabeza);
  return (id) => porId.get(deLinea.get(minus(id)) ?? minus(id));
}

const totalesDe = (s: Serie): Totales => ({ ingresos: s.ingresos, gastos: s.gastos, neto: s.neto });

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Los movimientos de esos días con lo que hace falta para sumarlos. Es la lectura de `estadisticas.ts` (`preparar`), que
 * no se exporta: si cambia allí, cámbiala aquí.
 */
async function preparar(ctx: ToolContext, lim: Limites, cal: Awaited<ReturnType<typeof calendarioDe>>) {
  const [lookup, txs] = await Promise.all([loadLookup(ctx), loadTxInRange(ctx, lim.desde, lim.hasta, cal.tz)]);
  const { code } = resolvePreferredCurrency(cal.prefs, txs.rows.map((t) => t.preferred_currency_code));
  const dias = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? cal.hoy)
    .sort();
  const rates = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  return { lookup, txs, sctx: { today: cal.hoy, tz: cal.tz, preferredCurrency: code, rates, groups } };
}

/** El primer registro de la persona, sin filtros: la tarjeta del día espera cuatro semanas desde él. Si falla, no espera. */
async function primerRegistro(ctx: ToolContext, tz: string): Promise<Day | null> {
  try {
    const r = await ctx.reader.one<Pick<TxRow, "date" | "local_day">>("tx_items", [["select", "date,local_day"], NOT_DELETED, ["order", "date.asc"]], 1);
    return r[0] ? txDay(r[0], tz) : null;
  } catch {
    return null;
  }
}

/** Los nombres de período de antes del lote 4, como en `estadisticas.ts`. */
const DE_ANTES: Record<string, string> = { mes_actual: "mes", mes_pasado: "pasado", anio_actual: "anio" };

export async function tendencias(ctx: ToolContext, q: URLSearchParams): Promise<Tendencias> {
  const raw = q.get("periodo") || "mes";
  const periodo = leerPeriodo(DE_ANTES[raw] ?? raw);
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const cal = await calendarioDe(ctx);
  const lim = limites(periodo, cal);
  const anterior = anteriorA(periodo, cal);
  const [{ lookup, txs, sctx }, primero] = await Promise.all([preparar(ctx, { desde: anterior?.desde ?? lim.desde, hasta: lim.hasta }, cal), primerRegistro(ctx, cal.tz)]);
  const filtradas = onScreen(txs.rows, lookup).filter(filtroDe(q, lookup));
  // Un rango propio que pasa de hoy suma también lo fechado después, como Resumen.
  const pctx: StatsContext = { ...sctx, today: lim.hasta > cal.hoy ? lim.hasta : cal.hoy };

  // «Todo el tiempo» empieza en el primer registro, no hace diez años; los datos que cubre el período, sin filtros.
  const enPeriodo = txs.rows.map((t) => txDay(t, cal.tz)).filter((d): d is Day => d !== null && d >= lim.desde && d <= lim.hasta).sort();
  const efectivo: Limites = periodo.tipo === "todo" && enPeriodo[0] ? { desde: enPeriodo[0], hasta: lim.hasta } : lim;
  const agrupacion = agrupacionDe(periodo.tipo, diasDeDatos(enPeriodo[0] ?? null, lim, cal.hoy));

  const filas = filasDe(filtradas, lookup, lim, pctx);
  const previas = anterior && filasDe(filtradas, lookup, anterior, pctx);
  const punto = (f: (typeof filas)[number], valor = f.valor, aprox = f.aprox): Punto => ({ dia: eligibleForStats(f.tx, lookup, pctx.today, cal.tz)!, ingreso: f.ingreso, valor, aprox });
  const puntos = filas.map((f) => punto(f));
  const puntosAntes = previas?.map((f) => punto(f)) ?? null;
  const de = (p: readonly Punto[], l: Limites) => serie(p, agrupacion, l, cal.primerDia);

  // Por cuenta: convertido a la divisa principal, cada tarjeta entera.
  const cabeza = principales(lookup.accounts.values());
  const agrupar = (lista: readonly (typeof filas)[number][], clave: (f: (typeof filas)[number]) => string | null, valor: (f: (typeof filas)[number]) => Punto) => {
    const out = new Map<string, Punto[]>();
    for (const f of lista) {
      const k = clave(f);
      if (k === null) continue;
      out.set(k, [...(out.get(k) ?? []), valor(f)]);
    }
    return out;
  };
  const deCuenta = (f: (typeof filas)[number]) => (f.tx.account_ref ? (cabeza(f.tx.account_ref)?.sync_id ?? null) : null);
  const cuentasAhora = agrupar(filas, deCuenta, (f) => punto(f));
  const cuentasAntes = previas && agrupar(previas, deCuenta, (f) => punto(f));
  const por_cuenta: SerieDe[] = [...cuentasAhora]
    .map(([id, p]) => ({ id, nombre: lookup.accounts.get(id)?.name ?? "(sin nombre)", divisa: sctx.preferredCurrency, ...de(p, efectivo), anterior: cuentasAntes && anterior ? totalesDe(de(cuentasAntes.get(id) ?? [], anterior)) : null }))
    .sort((a, b) => a.nombre.localeCompare(b.nombre, "es"));

  // Por divisa: cada una con su importe nativo (de un gasto de grupo, tu parte).
  const nativo = (f: (typeof filas)[number]): Punto => {
    const n = sctx.groups.amount(f.tx) ?? Number(f.tx.amount ?? 0);
    return punto(f, f.ingreso ? n : 0 - n, 0);
  };
  const divisaDe = (f: (typeof filas)[number]) => (f.tx.currency_code ?? "USD").toUpperCase();
  const divisasAhora = agrupar(filas, divisaDe, nativo);
  const divisasAntes = previas && agrupar(previas, divisaDe, nativo);
  const por_divisa: SerieDe[] = [...divisasAhora]
    .map(([id, p]) => ({ id, nombre: id, divisa: id, ...de(p, efectivo), anterior: divisasAntes && anterior ? totalesDe(de(divisasAntes.get(id) ?? [], anterior)) : null }))
    .sort((a, b) => Number(b.id === sctx.preferredCurrency) - Number(a.id === sctx.preferredCurrency) || a.id.localeCompare(b.id));

  return {
    periodo: escribirPeriodo(periodo),
    calendario: { hoy: cal.hoy, primerDia: cal.primerDia },
    divisa: sctx.preferredCurrency,
    agrupacion,
    limites: efectivo,
    anterior,
    total: de(puntos, efectivo),
    total_anterior: puntosAntes && anterior ? de(puntosAntes, anterior) : null,
    por_cuenta,
    por_divisa,
    semana: tarjetaSemana(gastoPorDia(puntos, efectivo), cal.primerDia, primero, cal.hoy),
    sin_convertir: filtradas.filter((t) => {
      const dia = eligibleForStats(t, lookup, pctx.today, cal.tz);
      return dia !== null && dia >= lim.desde && dia <= lim.hasta && !sctx.groups.isSuppressed(t) && preferredAmount(t, sctx.preferredCurrency, sctx.rates, sctx.groups) === null;
    }).length,
    incompleto: txs.truncated,
  };
}
