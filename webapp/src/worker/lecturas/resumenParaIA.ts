/**
 * Las cifras de Estadísticas ya calculadas, para el chat de Yala IA (BAN-46, YAL-861). El iPhone manda un resumen parecido
 * (`FullFinancialContext`): sin él, el modelo tenía que deducir el día más caro de una lista de movimientos.
 *
 * Lo que trae, siempre en la divisa principal y con la regla de Estadísticas (`filasDe`: tu parte de un gasto de grupo, sin patas de
 * préstamo, y solo lo que tus ajustes de Compartido dejan contar):
 *   · este mes, y el mes pasado hasta el mismo día;
 *   · los 12 meses cerrados anteriores, con sus categorías más altas, y cuál fue el más caro y el más barato;
 *   · el gasto por día de la semana de los últimos 30 días, como `weekday_pattern_30_days`;
 *   · los gastos raros de los últimos 30 días: más del doble de lo que sueles gastar en esa categoría (`AnomalyDetectionCalculator`);
 *   · lo que falta del mes: días, lo que queda de los presupuestos mensuales, pagos e ingresos por venir;
 *   · la tasa de hoy de cada moneda de tus cuentas.
 *
 * Con «Solo gastos» no viajan ingresos ni saldos. Cada bloque que no se pueda leer se queda fuera: el chat responde igual, con sus
 * herramientas. `resumenDeFilas` es pura: la usan las pruebas.
 */
import { addDays, addMonths, daysInclusive, monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, type RateBook } from "../../../../shared-core/src/logic/fx";
import { eligibleForStats } from "../../../../shared-core/src/logic/summary";
import { round2 } from "../../../../shared-core/src/logic/types";
import { loadPrefs, loadRates, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { pagos } from "../data";
import { paraEstadisticas } from "./compartido";
import { filasDe } from "./estadisticas";
import { listaDePresupuestos } from "./presupuestos";
import { calendarioDe } from "./registros";
import { gastoPorDia, preparar } from "./tendencias";

/** Un movimiento que cuenta, ya convertido. */
export interface FilaParaIA {
  dia: Day;
  ingreso: boolean;
  /** En la divisa principal: un gasto es positivo, y su devolución, negativa. */
  valor: number;
  /** `Fila.tamano` de Estadísticas: lo que suma donde se cuenta sin signo. */
  tamano?: number;
  categoria: string | null;
  subcategoria: string | null;
  nota: string | null;
}

const MESES_DE_HISTORIA = 12;
const DIAS_DEL_PATRON = 30;
/** Lo anterior a esos 30 días con lo que se compara un gasto raro. */
const DIAS_DE_BASE = 90;
const VECES_LO_NORMAL = 2;
const RAROS_MAX = 5;
const DIAS_EN = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

const entre = (filas: readonly FilaParaIA[], desde: Day, hasta: Day) => filas.filter((f) => f.dia >= desde && f.dia <= hasta);

function totales(filas: readonly FilaParaIA[], soloGastos: boolean): Record<string, number> {
  const suma = (ingreso: boolean) => filas.reduce((s, f) => (f.ingreso === ingreso ? s + f.valor : s), 0);
  const gasto = round2(suma(false));
  return soloGastos ? { expense: gasto } : { expense: gasto, income: round2(suma(true)), net: round2(suma(true) - suma(false)) };
}

function masAltas(filas: readonly FilaParaIA[], nombre: (f: FilaParaIA) => string | null, n: number): { name: string; total: number }[] {
  const m = new Map<string, number>();
  for (const f of filas) if (!f.ingreso) m.set(nombre(f) ?? "Uncategorized", (m.get(nombre(f) ?? "Uncategorized") ?? 0) + f.valor);
  return [...m].filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1]).slice(0, n).map(([name, total]) => ({ name, total: round2(total) }));
}

/** `AnomalyDetectionCalculator.detect`: más del doble del promedio por gasto de su categoría en los 90 días de antes. */
export function gastosRaros(filas: readonly FilaParaIA[], desde: Day, hasta: Day): Record<string, unknown>[] {
  const base = new Map<string, { total: number; n: number }>();
  for (const f of entre(filas, addDays(desde, -DIAS_DE_BASE), addDays(desde, -1))) {
    if (f.ingreso || f.valor <= 0) continue;
    const k = f.categoria ?? "";
    const b = base.get(k) ?? { total: 0, n: 0 };
    base.set(k, { total: b.total + f.valor, n: b.n + 1 });
  }
  return entre(filas, desde, hasta)
    .flatMap((f) => {
      const b = base.get(f.categoria ?? "");
      const media = b ? b.total / b.n : 0;
      return !f.ingreso && media > 0 && f.valor > media * VECES_LO_NORMAL ? [{ f, media }] : [];
    })
    .sort((a, b) => b.f.valor / b.media - a.f.valor / a.media)
    .slice(0, RAROS_MAX)
    .map(({ f, media }) => ({ date: f.dia, amount: round2(f.valor), description: f.nota?.slice(0, 60) ?? null, category: f.categoria ?? "Uncategorized", usual_amount_in_category: round2(media), times_usual: Math.round((f.valor / media) * 10) / 10 }));
}

/** Lo que sale solo de los movimientos. Sin ninguno, vacío. */
export function resumenDeFilas(filas: readonly FilaParaIA[], hoy: Day, soloGastos: boolean): Record<string, unknown> {
  if (filas.length === 0) return {};
  const mes = monthStart(hoy);
  const esteMes = entre(filas, mes, hoy);
  const antes = addMonths(mes, -1);
  // El mismo día del mes pasado; si aquel fue más corto, su último día.
  const mismoDia = [addDays(antes, daysInclusive(mes, hoy) - 1), monthEnd(antes)].sort()[0]!;
  const desde30 = addDays(hoy, 1 - DIAS_DEL_PATRON);
  const historia = Array.from({ length: MESES_DE_HISTORIA }, (_, i) => addMonths(mes, -1 - i)).flatMap((m) => {
    const f = entre(filas, m, monthEnd(m));
    return f.length ? [{ month: m.slice(0, 7), ...totales(f, soloGastos), top_categories: masAltas(f, (x) => x.categoria, 3) } as Record<string, unknown> & { month: string }] : [];
  });
  const semana = gastoPorDia(filas.map((f) => ({ dia: f.dia, ingreso: f.ingreso, valor: f.valor, tamano: f.tamano, aprox: 0 })), { desde: desde30, hasta: hoy });
  const conGasto = semana.filter((d) => d.total > 0).sort((a, b) => b.promedio - a.promedio);
  const raros = gastosRaros(filas, desde30, hoy);
  const out: Record<string, unknown> = {
    this_month: {
      month: mes.slice(0, 7),
      through: hoy,
      ...totales(esteMes, soloGastos),
      average_expense_per_day: round2(totales(esteMes, true).expense! / daysInclusive(mes, hoy)),
      top_categories: masAltas(esteMes, (f) => f.categoria, 6),
      top_subcategories: masAltas(esteMes, (f) => f.subcategoria, 6),
    },
    last_month_to_same_day: { month: antes.slice(0, 7), through: mismoDia, ...totales(entre(filas, antes, mismoDia), soloGastos) },
  };
  if (historia.length) {
    out.monthly_history = historia;
    const porGasto = [...historia].sort((a, b) => Number(b.expense) - Number(a.expense));
    const [alto, bajo] = [porGasto[0]!, porGasto[porGasto.length - 1]!];
    out.monthly_history_summary = {
      highest_expense_month: alto.month,
      highest_expense: alto.expense,
      lowest_expense_month: bajo.month,
      lowest_expense: bajo.expense,
      average_expense: round2(historia.reduce((s, m) => s + Number(m.expense), 0) / historia.length),
    };
  }
  if (conGasto.length) {
    out.weekday_pattern_last_30_days = {
      most_expensive_weekday: DIAS_EN[conGasto[0]!.dia],
      // `days` dice cuántas veces salió ese día: con pocas compras, un solo gasto grande lo explica.
      weekdays: conGasto.map((d) => ({ weekday: DIAS_EN[d.dia], average_per_day: round2(d.promedio), total: d.total, expenses: d.movimientos, days: d.veces })),
    };
  }
  if (raros.length) out.unusual_expenses_last_30_days = raros;
  return out;
}

async function sinTumbar<T>(que: string, f: () => Promise<T>): Promise<T | null> {
  try {
    return await f();
  } catch (err) {
    console.log(JSON.stringify({ evento: "web_ia_resumen_incompleto", bloque: que, motivo: err instanceof Error ? err.name : "desconocido" }));
    return null;
  }
}

/** Lo que falta del mes (`MonthOutlook`), en la divisa principal. */
async function loQueFalta(ctx: ToolContext, hoy: Day, divisa: string, soloGastos: boolean): Promise<Record<string, unknown>> {
  const fin = monthEnd(hoy);
  const [pres, pg] = await Promise.all([sinTumbar("presupuestos", () => listaDePresupuestos(ctx)), sinTumbar("pagos", () => pagos(ctx))]);
  const out: Record<string, unknown> = { days_left_including_today: daysInclusive(hoy, fin) };
  const mensuales = pres?.presupuestos.filter((p) => p.activo && p.limite > 0 && p.divisa === divisa && p.periodo.tipo === "mensual") ?? [];
  if (mensuales.length) out.monthly_budgets_remaining = round2(mensuales.reduce((s, p) => s + Math.max(0, p.restante), 0));
  if (pg) {
    const quedan = pg.proximos.filter((c) => !c.pagado && c.dia <= fin);
    const suma = (que: string) => round2(quedan.filter((c) => c.movimiento === que).reduce((s, c) => s + (c.importe_en_divisa_preferida ?? 0), 0));
    out.pending_payments = suma("gasto");
    if (!soloGastos) out.pending_income = suma("ingreso");
  }
  return out;
}

async function tasas(ctx: ToolContext, divisas: readonly string[], divisa: string): Promise<{ currency: string; rate_to_main_currency: number }[]> {
  const hoy = todayUtcKey(ctx);
  const book: RateBook = await loadRates(ctx, hoy);
  return divisas.flatMap((c) => {
    const v = convertOn(1, c, divisa, hoy, book);
    return v ? [{ currency: c, rate_to_main_currency: Number(v.value.toPrecision(6)) }] : [];
  });
}

/** El resumen entero, o `null` si no hay nada que contar. */
export async function resumenParaIA(ctx: ToolContext): Promise<Record<string, unknown> | null> {
  const cal = await calendarioDe(ctx);
  const desde = addMonths(monthStart(cal.hoy), -MESES_DE_HISTORIA);
  const [{ lookup, txs, sctx }, prefs] = await Promise.all([preparar(paraEstadisticas(ctx), { desde, hasta: cal.hoy }, cal), loadPrefs(ctx, ["expensesOnlyMode"])]);
  const soloGastos = prefs.get("expensesOnlyMode") === "true";
  const divisa = sctx.preferredCurrency;
  const filas: FilaParaIA[] = filasDe(txs.rows, lookup, { desde, hasta: cal.hoy }, sctx).map((f) => ({
    dia: eligibleForStats(f.tx, lookup, sctx.today, sctx.tz)!,
    ingreso: f.ingreso,
    valor: f.valor,
    tamano: f.tamano,
    categoria: f.cat?.name ?? null,
    subcategoria: f.sub?.name ?? null,
    nota: f.tx.note ?? null,
  }));
  const deCuentas = [...new Set([...lookup.accounts.values()].filter((a) => a.is_archived !== true).map((a) => (a.currency_code ?? "").toUpperCase()))].filter((c) => c && c !== divisa).sort();
  const [falta, fx] = await Promise.all([loQueFalta(ctx, cal.hoy, divisa, soloGastos), deCuentas.length ? sinTumbar("tasas", () => tasas(ctx, deCuentas, divisa)) : null]);
  const out = { currency: divisa, ...(soloGastos ? { expenses_only: true } : {}), ...resumenDeFilas(filas, cal.hoy, soloGastos), rest_of_month: falta, ...(fx?.length ? { exchange_rates_today: fx } : {}) };
  return filas.length > 0 || Object.keys(falta).length > 1 ? out : null;
}
