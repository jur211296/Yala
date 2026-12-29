/**
 * La propuesta de límite de un presupuesto mensual, con las reglas de la app (`HistoriaDelPresupuesto`,
 * `PresupuestosIACandidatas.ajuste` y `SugerenciaDeLimite`): lo típico es la media de hasta 6 meses completos, sin los que
 * suman 3 veces la mediana o más, y solo se propone si se sale del límite en más del 10 %. La usan el detalle del presupuesto
 * y «Presupuestos para ti» (`ia.ts`): la misma cifra en los dos.
 */
import { budgetEligible, budgetExpenses, budgetPeriod, type BudgetContext } from "../../../../shared-core/src/logic/budgets";
import { addMonths, monthEnd, monthStart, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../../../shared-core/src/logic/types";
import { mesesAislados } from "./flujoCalculo";

/** Meses completos que se miran como mucho (`HistoriaDelPresupuesto.mesesMaximos`). */
export const MESES_DE_HISTORIA = 6;
/** Un ajuste se propone si lo típico se sale del límite en más de este margen. */
export const MARGEN_AJUSTE = 0.1;

/** Hacia arriba, al múltiplo de 50 (de 10 por debajo de 200): «S/ 1,160» → «S/ 1,200». */
export function redondearLimite(cifra: number): number {
  if (!Number.isFinite(cifra) || cifra <= 0) return 0;
  const paso = cifra < 200 ? 10 : 50;
  return Math.ceil(cifra / paso - 1e-9) * paso;
}

/** Lo típico de un mes: la media sin los meses aislados del Flujo de caja (3 veces la mediana, desde 3 meses con gasto). */
export function tipicoDelMes(totales: readonly number[]): number | null {
  const fuera = mesesAislados(new Map(totales.map((t, i) => [String(i), t])));
  const utiles = totales.filter((_, i) => !fuera.has(String(i)));
  return utiles.length === 0 ? null : utiles.reduce((s, t) => s + t, 0) / utiles.length;
}

/** El límite que se propone, o `null` si no toca: 2 meses completos y más del 10 % de diferencia. */
export function ajusteDelLimite(limite: number, totales: readonly number[]): number | null {
  if (totales.length < 2 || limite <= 0) return null;
  const tipico = tipicoDelMes(totales);
  if (tipico === null || tipico <= 0 || Math.abs(tipico - limite) <= MARGEN_AJUSTE * limite) return null;
  const monto = redondearLimite(tipico);
  return monto > 0 && monto !== limite ? monto : null;
}

/** El primer día que lee la historia: el 1 del mes de hace 6. */
export const inicioDeLaHistoria = (hoy: Day): Day => addMonths(monthStart(hoy), -MESES_DE_HISTORIA);

/**
 * Los meses completos con registros, del más viejo al más reciente (`PresupuestosIACandidatas.mesesCompletos`): el del primer
 * registro de la ventana solo cuenta si empezó el día 1.
 */
export function mesesConHistoria(txs: readonly TxRow[], hoy: Day, tz: string): Day[] {
  const desde = inicioDeLaHistoria(hoy);
  let primero: Day | null = null;
  for (const tx of txs) {
    const d = txDay(tx, tz);
    if (d && d >= desde && (!primero || d < primero)) primero = d;
  }
  if (!primero) return [];
  const completo = primero === monthStart(primero) ? primero : addMonths(monthStart(primero), 1);
  return Array.from({ length: MESES_DE_HISTORIA }, (_, i) => addMonths(desde, i)).filter((m) => m >= completo);
}

export interface PropuestaDeLimite {
  monto: number;
  /** Lo que gastaste al mes, de media, en los meses mirados. */
  gasto_al_mes: number;
  aproximado: boolean;
}

/** Lo gastado en `b` en cada uno de esos meses, y lo que de eso salió de una tasa aproximada. */
export function gastadoPorMes(b: BudgetRow, txs: readonly TxRow[], meses: readonly Day[], lookup: Lookup, ctx: BudgetContext): { totales: number[]; aproximado: number } {
  const elegibles = budgetEligible(txs, ctx);
  let aproximado = 0;
  const totales = meses.map((mes) => {
    const { expenses } = budgetExpenses(b, elegibles, budgetPeriod(b, mes, ctx.tz, 2), lookup, ctx);
    aproximado += expenses.reduce((s, e) => s + e.approximate, 0);
    return expenses.reduce((s, e) => s + e.value, 0);
  });
  return { totales, aproximado };
}

/** La propuesta para un presupuesto mensual de monto fijo. */
export function propuestaDeLimite(b: BudgetRow, limite: number, txs: readonly TxRow[], hoy: Day, lookup: Lookup, ctx: BudgetContext): PropuestaDeLimite | null {
  const { totales, aproximado } = gastadoPorMes(b, txs, mesesConHistoria(txs, hoy, ctx.tz), lookup, ctx);
  const monto = ajusteDelLimite(limite, totales);
  if (monto === null) return null;
  const suma = totales.reduce((s, t) => s + t, 0);
  return { monto, gasto_al_mes: Math.round((suma / totales.length) * 100) / 100, aproximado: marksApproximate(aproximado, suma) };
}

/** Hasta dónde leer la historia: el último día del mes pasado. */
export const finDeLaHistoria = (hoy: Day): Day => monthEnd(addMonths(monthStart(hoy), -1));
