/**
 * Cómo cierra el mes un presupuesto (PRE-10, YAL-870): `PrediccionPresupuestoMemoria` de la app, con el mismo motor que el Flujo de
 * caja (`flujoPrediccion.ts`). Solo un mensual de calendario, activo y en su mes en curso: la curva es por día del mes, así que con
 * «Mi mes» puesto no hay predicción. Mira los 12 meses anteriores con los filtros y la conversión de lo gastado (`budgetExpenses`).
 *
 * Los movimientos se leen aparte de los del período: si esta lectura falla, la pantalla sale igual, sin la predicción.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { budgetEligible, budgetExpenses, type BudgetContext } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, monthStart, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadTxInRange, type ToolContext } from "../../../../shared-core/src/toolCore";
import type { Movimiento } from "./flujoCalculo";
import { predecir, type Prediccion, type SinHistoria } from "./flujoPrediccion";

const MESES = 12;

/** La predicción de `b` con lo que lleva gastado este mes. `historia`: los movimientos de los 12 meses anteriores. */
export function cierreDelPresupuesto(b: BudgetRow, gastado: number, historia: readonly TxRow[], primerMes: Day | null, hoy: Day, lookup: Lookup, c: BudgetContext): Prediccion | SinHistoria {
  const mes = monthStart(hoy);
  const { expenses } = budgetExpenses(b, budgetEligible(historia, c), { desde: addMonths(mes, -MESES), hasta: addDays(mes, -1) }, lookup, c);
  const movimientos = expenses.map(
    (e): Movimiento => ({ mes: monthStart(e.day), dia: Number(e.day.slice(8, 10)), importe: e.value, esIngreso: false, categoria: null, subcategoria: e.tx.subcategory_ref ?? null, pago: null, fechado: false, nota: e.tx.note ?? null }),
  );
  return predecir(gastado, movimientos, primerMes, hoy);
}

/** Lee lo que hace falta para predecir y devuelve quien predice. `null` si la lectura falla o llega cortada. */
export async function leerCierres(ctx: ToolContext, p: { hoy: Day; lookup: Lookup } & BudgetContext): Promise<((b: BudgetRow, gastado: number) => Prediccion | SinHistoria) | null> {
  try {
    const mes = monthStart(p.hoy);
    const [txs, primero] = await Promise.all([
      loadTxInRange(ctx, addMonths(mes, -MESES), addDays(mes, -1), p.tz),
      ctx.reader.one<Pick<TxRow, "date" | "local_day">>("tx_items", [["select", "date,local_day"], NOT_DELETED, ["date", "not.is.null"], ["order", "date.asc,sync_id.asc"]], 1),
    ]);
    if (txs.truncated) return null;
    const groups = await loadGroupAdjustment(ctx, txs.rows, p.lookup, p.rates);
    const dia = primero[0] ? txDay(primero[0], p.tz) : null;
    return (b, gastado) => cierreDelPresupuesto(b, gastado, txs.rows, dia ? monthStart(dia) : null, p.hoy, p.lookup, { ...p, groups });
  } catch (err) {
    console.log(JSON.stringify({ evento: "web_presupuestos_sin_cierre", error: err instanceof Error ? err.name : "desconocido" }));
    return null;
  }
}
