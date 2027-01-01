/**
 * Estado de los presupuestos en su periodo actual. Cuadra con la pantalla de Presupuestos, que es con la que el
 * usuario va a comparar lo que le diga Claude.
 *
 * - Periodo: port de `InsightsCalculator.currentBudgetInterval`
 *   (Yala/App/Logic/Calculators/InsightsCalculator.swift:565). Semana con el primer día que el usuario eligió
 *   (`firstWeekday`, lunes por defecto), mes, año, o las fechas del presupuesto si es «único».
 * - Gasto: port de `BudgetsViewModel.filterTransactions` + `calculateSpending`
 *   (Yala/App/ViewModels/BudgetsViewModel.swift:540, 615). Igual que esa pantalla, NO quita movimientos futuros
 *   ni de cuentas excluidas (el chat de la app sí; la pantalla no). Filtros: cuentas (con las líneas de una tarjeta
 *   con varias divisas: `Budget.spendingAccountIDs`, ver accountLines.ts), subcategorías,
 *   etiquetas (basta una en común), naturaleza y gastos compartidos. Solo movimientos con categoría que no sea de
 *   ingreso. Suma con signo en la divisa del presupuesto, con la tasa de HOY (`convertWithLatestRate`) si hace falta: una
 *   devolución (un importe positivo en una categoría de gasto) resta, y si devolvieron más de lo gastado sale negativo. Un gasto de grupo cuenta por «tu parte» y su pata de préstamo no cuenta (ver groups.ts). Un gasto pagado
 *   con «Usar» de una meta (metas 2.4, `meta_ref` = «uso:<id>») no cuenta: ese dinero ya estaba apartado
 *   (`BudgetsViewModel.swift:787`). Solo aquí: Estadísticas y el resumen del mes sí lo cuentan, como en la app.
 * - Estado: port de `BudgetStatusCounter.classify` (Yala/App/Logic/BudgetStatusCounter.swift): sin límite / excedido por
 *   encima del límite / al límite justo en el 100 % / en riesgo desde el 80 % / en camino. «Justo» y «excedido» los decide
 *   lo que queda, con medio céntimo de holgura (`BudgetRemainingLogic.remaining`).
 * - Días que quedan: contando HOY (`BudgetPeriodInterval.summaryDaysRemaining`): 1 el último día; 0 si el período ya acabó
 *   o aún no empieza.
 * - «≈»: solo si lo convertido con una tasa aproximada pesa el 5 % de lo gastado (`ApproximateMarkThreshold`).
 *
 * Un campo nulo vale lo que vale por defecto en el modelo de la app (`Budget.swift`: `isActive = true`,
 * `currencyCode = "USD"`), porque la app aplica el null del wire como «no tocar».
 *
 * Diferencia deliberada: el periodo es por días inclusivos. La app termina en el INICIO del periodo siguiente y
 * `DateInterval.contains` lo incluye (ticket `budget-interval-counts-next-period-midnight`). Aquí no.
 */
import { linesByHead, spendingAccountIds } from "./accountLines";
import { marksApproximate } from "./approx";
import { categoryOf, type Lookup } from "./lookup";
import { isIncomeOf } from "./summary";
import { convertOn, type RateBook } from "./fx";
import { payCycle } from "./payCycle";
import { NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "./groups";
import { addDays, dayInZone, daysInclusive, monthEnd, monthStart, txDay, weekStart, yearEnd, yearStart, type Day } from "./dates";
import { num, round2, type BudgetRow, type TxRow } from "./types";

/** Valores crudos de `SubcategoryNeed` (Yala/App/Models/SharedModels.swift:50). Lo que no sea uno de estos no existe para la app. */
const NEED_RAW = new Set(["esencial", "prioritaria", "opcional", "sin_clasificacion"]);

/** `SubcategoryNeed(rawValue:)`: exacto, sin normalizar. */
function strictNeed(raw: string | null | undefined): string | null {
  return raw !== null && raw !== undefined && NEED_RAW.has(raw) ? raw : null;
}

/**
 * `TransactionItem.effectiveNeed` (Yala/Models/TransactionItem.swift:106): si hay override, manda él y, si no se
 * reconoce, es «sin clasificación» (no se mira la subcategoría). Si no hay, la de la subcategoría.
 */
function effectiveNeed(tx: TxRow, lookup: Lookup): string {
  if (tx.need_override !== null) return strictNeed(tx.need_override) ?? "sin_clasificacion";
  const sub = tx.subcategory_ref ? lookup.subcategories.get(tx.subcategory_ref) : undefined;
  return strictNeed(sub?.nature_raw_value) ?? "sin_clasificacion";
}

/** `MetaRef.esUso` (Yala/App/Logic/Metas24/MetaRef.swift): el registro salió de una meta con «Usar». Exacto, sin normalizar. */
export function isGoalUse(tx: Pick<TxRow, "meta_ref">): boolean {
  return typeof tx.meta_ref === "string" && tx.meta_ref.startsWith("uso:");
}

export interface BudgetStatus {
  id: string;
  nombre: string;
  divisa: string;
  limite: number;
  gastado: number;
  porcentaje: number | null;
  restante: number;
  periodo: { tipo: string; desde: Day; hasta: Day };
  dias_restantes: number;
  estado: "sin_limite" | "excedido" | "al_limite" | "en_riesgo" | "en_camino" | "inactivo";
  activo: boolean;
  filtros: { cuentas: number; subcategorias: number; etiquetas: number; naturalezas: string[]; incluye_compartidos: boolean };
  movimientos: number;
  aproximado: boolean;
}

export function isBudgetActive(b: BudgetRow): boolean {
  return b.is_active !== false;
}

/** Desde qué porcentaje gastado un presupuesto está «en el límite» (`BudgetStatusCounter.atLimitPercent`). */
export const AT_LIMIT_PERCENT = 80;

/** Lo que queda del límite; negativo, lo que te pasaste. Medio céntimo de holgura (`BudgetRemainingLogic.remaining`). */
export function remainingOf(limit: number, spent: number): number {
  const value = limit - spent;
  return Math.abs(value) < 0.005 ? 0 : value;
}

/** Lo que se dice de lo gastado contra un límite. Quien use otro límite que el escrito (la regla) lo pide con el suyo. */
export function limitFigures(limit: number, spent: number, active: boolean): Pick<BudgetStatus, "limite" | "porcentaje" | "restante" | "estado"> {
  const pct = limit > 0 ? (spent / limit) * 100 : null;
  const left = remainingOf(limit, spent);
  let estado: BudgetStatus["estado"];
  if (!active) estado = "inactivo";
  else if (pct === null) estado = "sin_limite";
  else if (left < 0) estado = "excedido";
  else if (left === 0) estado = "al_limite";
  else if (pct >= AT_LIMIT_PERCENT) estado = "en_riesgo";
  else estado = "en_camino";
  return { limite: round2(limit), porcentaje: pct === null ? null : round2(pct), restante: round2(left), estado };
}

/** Los días que le quedan a un período contando hoy: 1 el último día; 0 si ya acabó o aún no empieza. */
export function daysLeftIn(period: { desde: Day; hasta: Day }, today: Day): number {
  return period.desde <= today && today <= period.hasta ? daysInclusive(today, period.hasta) : 0;
}

/**
 * `payday`: los mensuales van por «Mi mes», del día en que te pagan al anterior del siguiente cobro
 * (`BudgetPeriodInterval.monthly(payCycle:)`). Solo lo pide la pantalla de Presupuestos con «Mi mes» puesto.
 */
export function budgetPeriod(b: BudgetRow, today: Day, tz: string, firstWeekday: 1 | 2, payday?: number | null): { tipo: string; desde: Day; hasta: Day } {
  const type = b.period_type ?? "monthly";
  switch (type) {
    case "weekly": {
      const start = weekStart(today, firstWeekday);
      return { tipo: "semanal", desde: start, hasta: addDays(start, 6) };
    }
    case "yearly":
      return { tipo: "anual", desde: yearStart(today), hasta: yearEnd(today) };
    case "unique":
      if (b.start_date && b.end_date) {
        return { tipo: "unico", desde: dayInZone(b.start_date, tz), hasta: dayInZone(b.end_date, tz) };
      }
      return { tipo: "unico", desde: monthStart(today), hasta: monthEnd(today) };
    case "monthly":
    default:
      if (payday) return { tipo: "mensual", ...payCycle(today, payday) };
      return { tipo: "mensual", desde: monthStart(today), hasta: monthEnd(today) };
  }
}

export interface BudgetContext {
  /** Día UTC de ahora: la clave con la que la app busca «la tasa de hoy». */
  todayUtc: string;
  tz: string;
  rates: RateBook;
  groups?: GroupAdjustment;
}

/** Un gasto que cuenta en un presupuesto: cuánto suma en su divisa (una devolución, en negativo) y cuánto de eso salió de una tasa aproximada. */
export interface BudgetExpense {
  tx: TxRow;
  day: Day;
  value: number;
  approximate: number;
}

/** Los movimientos que pueden contar en un presupuesto, con su día: todo menos los ajustes de saldo y lo que no se puede situar. */
export function budgetEligible(txs: readonly TxRow[], ctx: Pick<BudgetContext, "tz" | "groups">): { tx: TxRow; day: Day }[] {
  const groups = ctx.groups ?? NO_GROUP_ADJUSTMENT;
  const out: { tx: TxRow; day: Day }[] = [];
  for (const tx of txs) {
    if (tx.balance_adjustment_type) continue;
    if (num(tx.amount) === null) continue;
    // Pata de préstamo de un gasto de grupo: la parte de los demás no es gasto tuyo.
    if (groups.isSuppressed(tx)) continue;
    // Gasto pagado con «Usar» de una meta: ya estaba apartado.
    if (isGoalUse(tx)) continue;
    const day = txDay(tx, ctx.tz);
    if (day) out.push({ tx, day });
  }
  return out;
}

/** Los gastos que cuentan en `b` entre dos días, con sus filtros (`BudgetsViewModel.filterTransactions` + `budgetAmountChecked`). */
export function budgetExpenses(
  b: BudgetRow,
  eligible: readonly { tx: TxRow; day: Day }[],
  period: { desde: Day; hasta: Day },
  lookup: Lookup,
  ctx: BudgetContext,
  // Una tarjeta con varias divisas: el presupuesto que la guarda cuenta también el gasto de sus líneas.
  cardLines = linesByHead(lookup.accounts.values()),
): { expenses: BudgetExpense[]; unconvertible: number; filters: { subs: number; tags: number; natures: string[]; unknownNatures: boolean } } {
  const groups = ctx.groups ?? NO_GROUP_ADJUSTMENT;
  const currency = (b.currency_code ?? "USD").toUpperCase();
  const accounts = spendingAccountIds(b.account_ids ?? [], cardLines);
  const subs = new Set(b.subcategory_ids ?? []);
  const tags = new Set(b.tag_refs ?? []);
  const rawNatures = (b.natures ?? []).map((n) => n.trim()).filter((n) => n.length > 0);
  // Como `compactMap { SubcategoryNeed(rawValue:) }`: lo que no se reconoce se cae. Si se caen TODAS, el filtro
  // sigue puesto y no deja pasar nada — la app enseña 0 y aquí también.
  const natures = rawNatures.map(strictNeed).filter((n): n is string => n !== null);
  const includeShared = b.include_shared_expenses !== false;

  const expenses: BudgetExpense[] = [];
  let unconvertible = 0;
  for (const { tx, day } of eligible) {
    if (day < period.desde || day > period.hasta) continue;
    // Solo gastos, con la regla de la app: un gasto sin categoría cuenta (`BudgetsViewModel.filterTransactions`).
    if (isIncomeOf(categoryOf(lookup, tx), tx)) continue;
    if (accounts.size > 0 && !(tx.account_ref && accounts.has(tx.account_ref.trim().toLowerCase()))) continue;
    if (subs.size > 0 && !(tx.subcategory_ref && subs.has(tx.subcategory_ref))) continue;
    if (tags.size > 0 && !(tx.tag_refs ?? []).some((t) => tags.has(t))) continue;
    if (rawNatures.length > 0 && !natures.includes(effectiveNeed(tx, lookup))) continue;
    if (!includeShared && tx.split_expense_id) continue;

    // Nativo ya proyectado a «tu parte» si es la pata real de un gasto de grupo.
    const native = groups.amount(tx) ?? 0;
    const from = (tx.currency_code ?? "USD").toUpperCase();
    // Lo que se le restó por una devolución en otra moneda, si la tasa de aquel día era aproximada.
    const nativeDoubt = groups.approximateNativeMagnitude(tx);
    if (from === currency) {
      expenses.push({ tx, day, value: 0 - native, approximate: nativeDoubt });
      continue;
    }
    const out = convertOn(native, from, currency, ctx.todayUtc, ctx.rates);
    if (!out) {
      unconvertible += 1;
      continue;
    }
    const inherited = nativeDoubt > 0 ? Math.abs(convertOn(nativeDoubt, from, currency, ctx.todayUtc, ctx.rates)?.value ?? 0) : 0;
    // Lo dudoso va en magnitud: una devolución dudosa no compensa la duda de un gasto (`ApproximateMarkThreshold`).
    expenses.push({ tx, day, value: 0 - out.value, approximate: (out.quality === "exact" ? 0 : Math.abs(out.value)) + inherited });
  }
  return { expenses, unconvertible, filters: { subs: subs.size, tags: tags.size, natures, unknownNatures: rawNatures.length > natures.length } };
}

export function budgetStatuses(
  budgets: BudgetRow[],
  txs: TxRow[],
  lookup: Lookup,
  ctx: BudgetContext & { today: Day; firstWeekday: 1 | 2; soloActivos: boolean; payday?: number | null },
): { presupuestos: BudgetStatus[]; avisos: string[] } {
  const avisos: string[] = [];
  let unconvertible = 0;
  let unknownNatures = 0;
  const eligible = budgetEligible(txs, ctx);
  const cardLines = linesByHead(lookup.accounts.values());

  const out: BudgetStatus[] = [];
  for (const b of budgets) {
    const active = isBudgetActive(b);
    if (ctx.soloActivos && !active) continue;
    const period = budgetPeriod(b, ctx.today, ctx.tz, ctx.firstWeekday, ctx.payday);
    const r = budgetExpenses(b, eligible, period, lookup, ctx, cardLines);
    unconvertible += r.unconvertible;
    if (r.filters.unknownNatures) unknownNatures += 1;
    const spent = r.expenses.reduce((sum, e) => sum + e.value, 0);
    const approximate = r.expenses.reduce((sum, e) => sum + e.approximate, 0);
    const { limite, porcentaje, restante, estado } = limitFigures(num(b.limit_amount) ?? 0, spent, active);

    out.push({
      id: b.sync_id,
      nombre: b.name ?? "(sin nombre)",
      divisa: (b.currency_code ?? "USD").toUpperCase(),
      limite,
      gastado: round2(spent),
      porcentaje,
      restante,
      periodo: period,
      dias_restantes: daysLeftIn(period, ctx.today),
      estado,
      activo: active,
      filtros: {
        // Las que guarda el presupuesto, como en su editor: las líneas que se cuentan solas no son otra cuenta elegida.
        cuentas: new Set(b.account_ids ?? []).size,
        subcategorias: r.filters.subs,
        etiquetas: r.filters.tags,
        naturalezas: r.filters.natures,
        incluye_compartidos: b.include_shared_expenses !== false,
      },
      movimientos: r.expenses.length,
      aproximado: marksApproximate(approximate, spent),
    });
  }

  if (unconvertible > 0) avisos.push(`${unconvertible} movimiento(s) en una divisa que la app no reconoce no están sumados.`);
  if (unknownNatures > 0) {
    avisos.push(`${unknownNatures} presupuesto(s) filtran por una naturaleza que la app no reconoce; esa parte del filtro no deja pasar nada, igual que en la app.`);
  }
  out.sort((a, b) => (b.porcentaje ?? -1) - (a.porcentaje ?? -1));
  return { presupuestos: out, avisos };
}
