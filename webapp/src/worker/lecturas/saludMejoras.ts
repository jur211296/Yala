/**
 * Cómo subir la nota de salud (PANEL-28): lo que la hoja propone y no hace falta para pintarla. Se pide aparte, al abrirla, porque
 * mira meses hacia atrás. Port de `SaludFinancieraDetalleCargador` y de las propuestas de `SaludFinancieraDetalleLogica`:
 *
 * - **Un límite más real.** Si el presupuesto que peor va se pasó en 3 de sus últimos 4 períodos completos, el promedio de esos 4,
 *   redondeado hacia arriba. No es la propuesta del detalle del presupuesto (`sugerenciaDeLimite.ts`), que mira hasta 6 meses.
 * - **Dónde recortar.** Lo que más pesa dentro de ese presupuesto en el período en curso.
 * - **Por dónde empezar.** Sin presupuestos, la categoría con más gasto medio de los últimos 3 meses completos.
 * - **Cobros que se repiten.** Sin pagos planificados, los que Yala encuentra (`repetidos.ts`).
 *
 * La página dice qué necesita (`presupuesto=<id>`, `empezar=1`, `repetidos=1`), que ya lo sabe por la nota. Con «Mi mes» puesto los
 * presupuestos siguen por mes de calendario, como en la hoja.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { budgetEligible, budgetExpenses, budgetPeriod, type BudgetContext } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, dayInZone, InvalidInputError, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { onScreen } from "../../../../shared-core/src/logic/stats";
import { storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { num, round2, type BudgetRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { paraEstadisticas } from "./compartido";
import { filasDe, type Fila } from "./estadisticas";
import { leerLimites } from "./limitePorRegla";
import { extrasDe, leerExtras } from "./presupuestos";
import { calendarioDe } from "./registros";
import { pagosRepetidos } from "./repetidos";
import type { Mejoras, PropuestaDeLimite, Recorte } from "./saludMejorasTipos";

/** Las de la app: `periodosDeHistorial`, `vecesPasadoParaProponer`, `maximoRecortes`, `mesesSugerencia`. */
export const PERIODOS_DE_HISTORIAL = 4;
export const VECES_PARA_PROPONER = 3;
export const RECORTES = 3;
export const MESES_PARA_EMPEZAR = 3;

// ─── Reglas ──────────────────────────────────────────────────────────────────────────────────────────────────────

/** Un monto «redondo»: de 10 en 10 hasta 500, de 50 en 50 hasta 5.000 y de 100 en 100 por encima. */
export function redondearHaciaArriba(monto: number): number {
  if (!(monto > 0)) return 0;
  const paso = monto < 500 ? 10 : monto < 5000 ? 50 : 100;
  // El céntimo de coma flotante no sube un escalón: 460,0000001 es 460.
  return Math.ceil(monto / paso - 1e-9) * paso;
}

/** Con menos de 4 períodos de historia no propone nada: no hay base. */
export function propuestaDeLimite(historial: readonly number[], limite: number): PropuestaDeLimite | null {
  const periodos = historial.slice(0, PERIODOS_DE_HISTORIAL);
  if (!(limite > 0) || periodos.length < PERIODOS_DE_HISTORIAL) return null;
  // Pasarse por menos de medio céntimo se enseña como 0: no es pasarse.
  const veces = periodos.filter((x) => Math.round((x - limite) * 100) > 0).length;
  if (veces < VECES_PARA_PROPONER) return null;
  const promedio = periodos.reduce((s, x) => s + x, 0) / periodos.length;
  const propuesto = redondearHaciaArriba(promedio);
  return propuesto > limite ? { veces, periodos: periodos.length, promedio: round2(promedio), limite: propuesto } : null;
}

const suben = (a: Recorte, b: Recorte) => b.importe - a.importe || (a.nombre ?? "").localeCompare(b.nombre ?? "", "es", { numeric: true });
export const dondeMasPesa = (l: readonly Recorte[]): Recorte[] => l.filter((x) => x.importe > 0).sort(suben).slice(0, RECORTES);

/** Los períodos completos anteriores al de hoy, del más reciente al más antiguo; ninguno de antes de crearse. Uno de fechas no tiene. */
export function periodosAnteriores(b: BudgetRow, creado: Day | null, hoy: Day, tz: string, primerDia: 1 | 2): { desde: Day; hasta: Day }[] {
  if (b.period_type === "unique") return [];
  const out: { desde: Day; hasta: Day }[] = [];
  let desde = budgetPeriod(b, hoy, tz, primerDia).desde;
  while (out.length < PERIODOS_DE_HISTORIAL) {
    const p = budgetPeriod(b, addDays(desde, -1), tz, primerDia);
    if (creado && p.hasta < creado) break;
    out.push({ desde: p.desde, hasta: p.hasta });
    desde = p.desde;
  }
  return out;
}

/** La categoría de gasto con más gasto medio. Con signo: una devolución resta de la suya. */
export function porDondeEmpezar(filas: readonly Fila[]): { nombre: string; al_mes: number } | null {
  const sumas = new Map<string, { nombre: string; importe: number }>();
  for (const f of filas) {
    if (f.ingreso || !f.cat) continue;
    const s = sumas.get(f.cat.sync_id) ?? { nombre: f.cat.name?.trim() || "—", importe: 0 };
    s.importe += f.valor;
    sumas.set(f.cat.sync_id, s);
  }
  const mayor = [...sumas.values()].filter((s) => s.importe > 0).sort((a, b) => b.importe - a.importe || a.nombre.localeCompare(b.nombre, "es"))[0];
  return mayor ? { nombre: mayor.nombre, al_mes: round2(mayor.importe / MESES_PARA_EMPEZAR) } : null;
}

/** El presupuesto con sus movimientos ya leídos. Pura: se prueba sin nube. */
export function mejoraDelPresupuesto(
  b: BudgetRow,
  { creado, limite, txs, hoy, primerDia, lookup, ctx }: { creado: Day | null; limite: number; txs: readonly TxRow[]; hoy: Day; primerDia: 1 | 2; lookup: Lookup; ctx: BudgetContext },
): NonNullable<Mejoras["presupuesto"]> {
  const elegibles = budgetEligible(txs, ctx);
  const gastos = (p: { desde: Day; hasta: Day }) => budgetExpenses(b, elegibles, p, lookup, ctx).expenses;
  const historial = periodosAnteriores(b, creado, hoy, ctx.tz, primerDia).map((p) => gastos(p).reduce((s, e) => s + e.value, 0));
  const { desde, hasta } = budgetPeriod(b, hoy, ctx.tz, primerDia);
  const sumas = new Map<string | null, Recorte>();
  for (const { tx, value } of gastos({ desde, hasta })) {
    const cat = categoryOf(lookup, tx);
    const sub = cat && tx.subcategory_ref ? lookup.subcategories.get(tx.subcategory_ref) : null;
    const de = sub ?? cat;
    const id = de?.sync_id ?? null;
    const r = sumas.get(id) ?? { nombre: de ? de.name?.trim() || "—" : null, importe: 0, id };
    r.importe += value;
    sumas.set(id, r);
  }
  return {
    id: b.sync_id,
    nombre: b.name?.trim() || "—",
    divisa: (b.currency_code ?? "USD").toUpperCase(),
    desde,
    hasta,
    propuesta: propuestaDeLimite(historial, limite),
    recortes: dondeMasPesa([...sumas.values()]).map((r) => ({ ...r, importe: round2(r.importe) })),
  };
}

// ─── La lectura ──────────────────────────────────────────────────────────────────────────────────────────────────

type Cal = Awaited<ReturnType<typeof calendarioDe>>;

async function delPresupuesto(ctx: ToolContext, id: string, { hoy, tz, primerDia }: Cal): Promise<Mejoras["presupuesto"]> {
  const [[b], [alta], extras, lookup] = await Promise.all([
    ctx.reader.one<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED, ["sync_id", `eq.${id}`]], 1),
    // Sin permiso para leer la fecha, cuentan todos los períodos, como en la nota.
    ctx.reader.one<{ created_at: string | null }>("budgets", [["select", "created_at"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1).catch(() => []),
    leerExtras(ctx),
    loadLookup(ctx),
  ]);
  if (!b) return null;
  const creado = alta?.created_at ? dayInZone(alta.created_at, tz) : null;
  const { desde, hasta } = budgetPeriod(b, hoy, tz, primerDia);
  const primero = periodosAnteriores(b, creado, hoy, tz, primerDia).at(-1)?.desde ?? desde;
  const { regla } = extrasDe(b.sync_id, b.period_type, extras);
  const hoyUtc = todayUtcKey(ctx);
  const [txs, rates, segunRegla] = await Promise.all([
    loadTxInRange(ctx, primero, hasta, tz),
    loadRates(ctx, hoyUtc),
    regla ? leerLimites(ctx, { hoy, tz, desde: hoy, hasta: hoy, lookup, divisas: [b.currency_code] }) : null,
  ]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const limite = (regla && segunRegla ? segunRegla(b, regla, hoy).limite : null) ?? num(b.limit_amount ?? null) ?? 0;
  const m = mejoraDelPresupuesto(b, { creado, limite, txs: txs.rows, hoy, primerDia, lookup, ctx: { todayUtc: hoyUtc, tz, rates, groups } });
  // Con el historial cortado, el promedio sería de otros meses.
  return txs.truncated ? { ...m, propuesta: null } : m;
}

async function empezar(todo: ToolContext, { hoy, tz, prefs }: Cal): Promise<Mejoras["empezar"]> {
  const ctx = paraEstadisticas(todo);
  const tramo = { desde: addMonths(monthStart(hoy), -MESES_PARA_EMPEZAR), hasta: addDays(monthStart(hoy), -1) };
  const [lookup, txs] = await Promise.all([loadLookup(ctx), loadTxInRange(ctx, tramo.desde, tramo.hasta, tz)]);
  const divisa = resolvePreferredCurrency(prefs, txs.rows.map((t) => t.preferred_currency_code)).code;
  const claves = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== divisa)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day)
    .filter((d): d is string => !!d)
    .sort();
  const rates = claves.length > 0 ? await loadRates(ctx, addDays(claves[0]!, -2), addDays(claves[claves.length - 1]!, 2)) : buildRateBook([]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const mayor = porDondeEmpezar(filasDe(onScreen(txs.rows, lookup), lookup, tramo, { today: hoy, tz, preferredCurrency: divisa, rates, groups }));
  return mayor && { ...mayor, divisa };
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** `GET /api/salud-financiera/mejoras?presupuesto=<id>&empezar=1&repetidos=1`. */
export async function mejorasDeSalud(ctx: ToolContext, q: URLSearchParams): Promise<Mejoras> {
  const id = q.get("presupuesto");
  if (id !== null && !UUID_RE.test(id)) throw new InvalidInputError("presupuesto no es válido");
  const cal = await calendarioDe(ctx);
  const [presupuesto, primero, repetidos] = await Promise.all([
    id ? delPresupuesto(ctx, id, cal) : null,
    q.get("empezar") === "1" ? empezar(ctx, cal) : null,
    q.get("repetidos") === "1" ? pagosRepetidos(ctx).then((r) => r.propuestas.map((p) => p.nombre)) : [],
  ]);
  return { presupuesto, empezar: primero, repetidos };
}
