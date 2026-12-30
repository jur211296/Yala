/**
 * Lo que necesitan el asistente de un presupuesto nuevo y «Presupuestos para ti» (YAL-870).
 *
 * - `GET /api/presupuestos/gastado?periodo=<tipo>&desplazamiento=<n>&divisa=PEN[&mensual=cobro]`: lo gastado en un período, en total y por
 *   subcategoría, con las reglas de un presupuesto sin filtros (`budgetExpenses`). El asistente suma las que se eligen: así enseña
 *   «Llevas S/ X» en cada categoría y «El mes pasado gastaste S/ X» sin volver a preguntar.
 * - `GET /api/presupuestos/para-ti`: lo que se propone crear o ajustar, con la cifra ya calculada. No usa la IA ni gasta cupo; solo con
 *   Yala Pro, como en la app (`PresupuestosParaTiEntrada`). El porqué escrito por la IA se pide aparte (`/api/ia/presupuestos-sugeridos`).
 */
import { budgetEligible, budgetExpenses, budgetPeriod } from "../../../../shared-core/src/logic/budgets";
import { dayInZone, InvalidInputError, type Day } from "../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { round2, type BudgetRow } from "../../../../shared-core/src/logic/types";
import { firstWeekday, loadGroupAdjustment, loadLookup, loadPrefs, loadRates, loadTxInRange, todayUtcKey, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import { candidatasDePresupuesto, type Candidata } from "../ia";
import type { Lectura } from "../rutas";
import { plan } from "./plan";
import { cobroDe, diaDelPeriodo, leerDesplazamiento, PERIODOS_DE_LA_FILA, tipoPedido } from "./presupuestos";

export interface GastadoDelPeriodo {
  periodo: { desde: Day; hasta: Day };
  divisa: string;
  total: number;
  /** Por id de subcategoría. Lo que no tiene solo está en `total`. */
  por_subcategoria: Record<string, number>;
  aproximado: boolean;
  incompleto: boolean;
}

export async function gastadoDelPeriodo(ctx: ToolContext, q: URLSearchParams): Promise<GastadoDelPeriodo> {
  const tipo = tipoPedido(q);
  if (!tipo || tipo === "unico") throw new InvalidInputError("periodo no es válido");
  const divisa = q.get("divisa") ?? "";
  if (!Object.hasOwn(STATIC_RATES_PER_USD, divisa)) throw new InvalidInputError("divisa no es válida");
  const periodType = PERIODOS_DE_LA_FILA[tipo];
  const n = leerDesplazamiento(q.get("desplazamiento"), periodType);
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const { tz } = await zoneOf(ctx, {}, prefsP);
  const hoy = dayInZone(ctx.now, tz);
  const todayUtc = todayUtcKey(ctx);
  const [prefs, lookup, rates] = await Promise.all([prefsP, loadLookup(ctx), loadRates(ctx, todayUtc)]);
  const cobro = cobroDe(q, prefs);
  const b = { sync_id: "", name: null, currency_code: divisa, period_type: periodType } as unknown as BudgetRow;
  const { desde, hasta } = budgetPeriod(b, diaDelPeriodo(periodType, hoy, n, cobro), tz, firstWeekday(prefs, {}), cobro);
  const txs = await loadTxInRange(ctx, desde, hasta, tz);
  const c = { todayUtc, tz, rates, groups: await loadGroupAdjustment(ctx, txs.rows, lookup, rates) };
  const { expenses } = budgetExpenses(b, budgetEligible(txs.rows, c), { desde, hasta }, lookup, c);
  let total = 0;
  let aproximado = 0;
  const por: Record<string, number> = {};
  for (const e of expenses) {
    total += e.value;
    aproximado += e.approximate;
    const s = e.tx.subcategory_ref;
    if (s) por[s] = (por[s] ?? 0) + e.value;
  }
  return {
    periodo: { desde, hasta },
    divisa,
    total: round2(total),
    por_subcategoria: Object.fromEntries(Object.entries(por).map(([k, v]) => [k, round2(v)])),
    aproximado: marksApproximate(aproximado, total),
    incompleto: txs.truncated,
  };
}

export interface PropuestasDePresupuesto {
  pro: boolean;
  propuestas: Candidata[];
}

export async function propuestasDePresupuesto(l: Pick<Lectura, "env" | "sub" | "nowMs" | "lector">): Promise<PropuestasDePresupuesto> {
  if (!(await plan(l.env.DRAFTS_DB, l.sub, l.nowMs)).pro) return { pro: false, propuestas: [] };
  return { pro: true, propuestas: (await candidatasDePresupuesto(l.lector)).candidatas };
}
