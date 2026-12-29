/**
 * El límite de un presupuesto que sigue una regla («Según lo que ganas» / «Según lo que gastas»), mes a mes. Lo usan la
 * lista, el detalle con su historial, el Panel y la nota de salud financiera: la misma cifra en todos, y la del iPhone.
 *
 * Es `LimiteDelPresupuestoResolver` + `LimiteDelPresupuestoEntrada` de la app: la regla lee SUS movimientos (el mes y los 6
 * anteriores, lo que mira la detección de fijos del Flujo de caja), no los de la pantalla que la pide. Los ingresos fijos los
 * detecta el port del Flujo de caja (`flujoCalculo.detectar`) y lo gastado, el núcleo (`budgetExpenses`). La cuenta final,
 * `shared-core/src/logic/limitePresupuesto.ts`.
 *
 * Un presupuesto con monto fijo no lee nada de esto.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { budgetEligible, budgetExpenses, budgetPeriod } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, monthEnd, monthStart, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import type { RateBook } from "../../../../shared-core/src/logic/fx";
import type { GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import {
  limiteSegunGasto,
  limiteSegunIngresos,
  MESES_DE_GASTO_TIPICO,
  porcentajeAcotado,
  type FijoDelMes,
  type IngresosDelMes,
  type LimiteCalculado,
  type MesDeGasto,
  type Momento,
  type TipoDeRegla,
} from "../../../../shared-core/src/logic/limitePresupuesto";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { isIncomeOf, preferredAmount } from "../../../../shared-core/src/logic/summary";
import { num, type BudgetRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadRates, loadTxInRange, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { apagados } from "./flujo";
import { baseDe, comercioDe, detectar, estaApagado, type Fijo, type Movimiento } from "./flujoCalculo";

/** «Según lo que ganas» (un porcentaje de los ingresos del mes) o «Según lo que gastas». `null`: un monto fijo. */
export interface ReglaDelLimite {
  tipo: TipoDeRegla;
  /** El porcentaje de «según lo que ganas»; `null` en la otra. */
  porcentaje: number | null;
}

/**
 * La regla como la lee la app (`LimiteDelPresupuesto.Regla(guardada:)`): lo que no entiende es «fijo». Solo un mensual
 * sigue una regla (`admiteRegla`): semanal, anual y único se quedan en el monto escrito.
 */
export function reglaDe(raw: string | null | undefined, porcentaje: number | string | null | undefined, periodType: string | null): ReglaDelLimite | null {
  if ((periodType ?? "monthly") !== "monthly") return null;
  if (raw === "incomePercent") return { tipo: "segun_ingresos", porcentaje: porcentajeAcotado(num(porcentaje ?? null) ?? 0) };
  if (raw === "typicalSpending") return { tipo: "segun_gasto", porcentaje: null };
  return null;
}

/** Los meses anteriores que lee la regla (`Umbrales.mesesVentana`). */
const MESES_ATRAS = 6;
const PREF_APAGADOS = "cashFlowFutureExcludedFixed";

export interface DatosDeReglas {
  hoy: Day;
  hoyUtc: string;
  tz: string;
  txs: readonly TxRow[];
  lookup: Lookup;
  tasas: RateBook;
  grupos?: GroupAdjustment;
  /** El mes del primer movimiento de toda la historia: un mes antes de empezar a usar Yala no es un mes sin ingresos. */
  primerMes: Day | null;
  /** Los ingresos fijos que la persona apagó en «Considerar a futuro» del Flujo de caja. */
  excluidos: ReadonlySet<string>;
}

/** El comercio como lo escribió la persona (`MerchantCanonicalizer.displayName`). */
function nombreDelComercio(nota: string): string {
  let texto = nota.trim();
  for (const p of ["DP*", "IZI*", "SQ *", "PAYPAL *", "MPOS*", "TSP*", "PAY*", "POS ", "PAGO*"]) {
    if (texto.toUpperCase().startsWith(p)) texto = texto.slice(p.length).trim();
  }
  texto = texto.replace(/\s+/gu, " ");
  const letras = texto.replace(/[^\p{L}]/gu, "");
  const mayus = letras === letras.toUpperCase() && letras !== letras.toLowerCase();
  const minus = letras === letras.toLowerCase() && letras !== letras.toUpperCase();
  if (letras === "" || !(mayus || minus) || (mayus && !texto.includes(" ") && letras.length <= 4)) return texto;
  return texto
    .split(" ")
    .map((w) => w.slice(0, 1).toUpperCase() + w.slice(1).toLowerCase())
    .join(" ");
}

/** Quien calcula: los movimientos se preparan una vez, y los ingresos, una vez por divisa. */
export function calculadorDeLimites(d: DatosDeReglas): (b: BudgetRow, regla: ReglaDelLimite, mes: Day) => LimiteCalculado {
  const elegibles = budgetEligible(d.txs, { tz: d.tz, groups: d.grupos });
  const porDivisa = new Map<string, { movs: Movimiento[]; aprox: Map<Day, number> }>();
  const hechos = new Map<string, LimiteCalculado>();

  /** Los movimientos en la divisa del presupuesto (`FlujoMotorMesEntrada.movimientos`) y lo aproximado de los ingresos de cada mes. */
  const movimientosEn = (divisa: string) => {
    const hecho = porDivisa.get(divisa);
    if (hecho) return hecho;
    const movs: Movimiento[] = [];
    const aprox = new Map<Day, number>();
    for (const tx of d.txs) {
      const dia = txDay(tx, d.tz);
      if (!dia || tx.balance_adjustment_type || d.grupos?.isSuppressed(tx)) continue;
      const importe = preferredAmount(tx, divisa, d.tasas, d.grupos);
      if (!importe) continue;
      const categoria = categoryOf(d.lookup, tx);
      const esIngreso = isIncomeOf(categoria, tx);
      const mes = monthStart(dia);
      const fechado = dia > d.hoy;
      movs.push({
        mes,
        dia: Number(dia.slice(8, 10)),
        importe: esIngreso ? importe.value : -importe.value,
        esIngreso,
        categoria: categoria?.sync_id ?? null,
        subcategoria: tx.subcategory_ref && d.lookup.subcategories.has(tx.subcategory_ref) ? tx.subcategory_ref : null,
        pago: tx.scheduled_payment_ref?.trim().toLowerCase() || null,
        fechado,
        nota: tx.note,
      });
      if (esIngreso && !fechado) aprox.set(mes, (aprox.get(mes) ?? 0) + importe.approximate);
    }
    const r = { movs, aprox };
    porDivisa.set(divisa, r);
    return r;
  };

  const nombreDe = (f: Fijo, movs: readonly Movimiento[]): string | null => {
    if (f.comercio !== null) {
      const nota = movs.find((m) => m.esIngreso && baseDe(m) === f.base && comercioDe(m) === f.comercio)?.nota;
      if (nota) return nombreDelComercio(nota);
    }
    const sub = f.base.startsWith("s:") ? d.lookup.subcategories.get(f.base.slice(2))?.name : null;
    return sub ?? (f.categoria ? d.lookup.categories.get(f.categoria)?.name : null) ?? null;
  };

  /** `LimiteDelPresupuestoEntrada.ingresosDelMes`. */
  const ingresosDelMes = (divisa: string, mes: Day): IngresosDelMes => {
    const { movs, aprox } = movimientosEn(divisa);
    const fin = monthEnd(mes);
    const momento: Momento = d.hoy < mes ? { tipo: "futuro" } : d.hoy > fin ? { tipo: "cerrado" } : { tipo: "en_curso", dia: Number(d.hoy.slice(8, 10)) };
    const suma = (l: readonly Movimiento[]) => l.reduce((s, m) => s + m.importe, 0);
    const delMes = movs.filter((m) => m.esIngreso && m.mes === mes && !m.fechado);
    const delAnterior = movs.filter((m) => m.esIngreso && m.mes === addMonths(mes, -1));
    const lado = detectar(true, movs, d.primerMes, mes);
    const es = (m: Movimiento, f: Fijo) => {
      const r = lado.reconoce(m);
      return r !== null && r.base === f.base && r.comercio === f.comercio;
    };
    const fijos = lado.fijos
      .filter((f) => !estaApagado(f, d.excluidos))
      .map((f): FijoDelMes => {
        // El sueldo que suele llegar los primeros días y llegó en los últimos del mes anterior ya está cobrado.
        const antes = f.unaVezAlMes && f.dia <= 5 ? suma(delAnterior.filter((m) => m.dia >= 24 && es(m, f))) : 0;
        return {
          nombre: nombreDe(f, movs),
          monto: f.monto,
          dia: Math.min(Math.max(f.dia, 1), Number(fin.slice(8, 10))),
          unaVezAlMes: f.unaVezAlMes,
          recibido: suma(delMes.filter((m) => es(m, f))) + (antes > 0 ? Math.min(antes, f.monto) : 0),
        };
      });
    return { cobrado: Math.round(suma(delMes) * 100) / 100, fijos, momento, cobradoAproximado: aprox.get(mes) ?? 0 };
  };

  /** `LimiteDelPresupuestoEntrada.mesesDeGasto`: los meses completos anteriores, como mucho 3 y ninguno antes de empezar. */
  const mesesDeGasto = (b: BudgetRow, mes: Day): MesDeGasto[] => {
    const out: MesDeGasto[] = [];
    for (let i = 1; i <= MESES_DE_GASTO_TIPICO; i++) {
      const inicio = addMonths(mes, -i);
      if (d.primerMes === null || inicio < d.primerMes) break;
      const { expenses } = budgetExpenses(b, elegibles, budgetPeriod(b, inicio, d.tz, 2), d.lookup, { todayUtc: d.hoyUtc, tz: d.tz, rates: d.tasas, groups: d.grupos });
      out.push({
        mes: inicio,
        total: expenses.reduce((s, e) => s + e.value, 0),
        gastos: expenses.map((e) => ({
          importe: e.value,
          grupo: baseDe({ categoria: categoryOf(d.lookup, e.tx)?.sync_id ?? null, subcategoria: e.tx.subcategory_ref }),
          aproximado: e.approximate,
        })),
      });
    }
    return out;
  };

  return (b, regla, dia) => {
    const mes = monthStart(dia);
    const clave = `${b.sync_id}|${mes}`;
    const hecho = hechos.get(clave);
    if (hecho) return hecho;
    const escrito = num(b.limit_amount) ?? 0;
    const r =
      regla.tipo === "segun_ingresos"
        ? limiteSegunIngresos(ingresosDelMes((b.currency_code ?? "USD").toUpperCase(), mes), regla.porcentaje ?? 0, escrito)
        : limiteSegunGasto(mesesDeGasto(b, mes), escrito);
    hechos.set(clave, r);
    return r;
  };
}

/** Lee lo que la regla necesita para los meses que van de `desde` a `hasta` y devuelve quien calcula. */
export async function leerLimites(
  ctx: ToolContext,
  p: { hoy: Day; tz: string; desde: Day; hasta: Day; lookup: Lookup; divisas: readonly (string | null)[] },
): Promise<ReturnType<typeof calculadorDeLimites>> {
  const hoyUtc = todayUtcKey(ctx);
  const desde = addMonths(monthStart(p.desde), -MESES_ATRAS);
  const hasta = monthEnd(p.hasta);
  const [txs, primero, prefs] = await Promise.all([
    loadTxInRange(ctx, desde, hasta, p.tz),
    ctx.reader.one<Pick<TxRow, "date" | "local_day">>("tx_items", [["select", "date,local_day"], NOT_DELETED, ["date", "not.is.null"], ["order", "date.asc,sync_id.asc"]], 1),
    ctx.reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", `eq.${PREF_APAGADOS}`]], 1),
  ]);
  // Los ingresos van a la tasa de su día; lo gastado, a la de hoy. Con una sola divisa no hace falta ninguna.
  const divisas = new Set([...p.divisas.map((x) => x ?? "USD"), ...txs.rows.flatMap((t) => [t.currency_code ?? "USD", t.preferred_currency_code ?? "PEN"])].map((x) => x.toUpperCase()));
  const fin = addDays(hasta, 2);
  const tasas = divisas.size > 1 ? await loadRates(ctx, addDays(desde, -2), fin > hoyUtc ? fin : hoyUtc) : await loadRates(ctx, hoyUtc);
  const grupos = await loadGroupAdjustment(ctx, txs.rows, p.lookup, tasas);
  const dia = primero[0] ? txDay(primero[0], p.tz) : null;
  return calculadorDeLimites({ hoy: p.hoy, hoyUtc, tz: p.tz, txs: txs.rows, lookup: p.lookup, tasas, grupos, primerMes: dia ? monthStart(dia) : null, excluidos: apagados(prefs[0]?.value) });
}
