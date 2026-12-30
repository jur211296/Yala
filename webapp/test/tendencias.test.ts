/**
 * Estadísticas › Tendencias (lote 12 de la auditoría del 16-dic-2026).
 *
 * Los primeros bloques son los casos de `BalanceTrendCalculatorTests`, `WeekdaySpendingCalculatorTests` y de la tarjeta
 * con pocos datos de `EstadisticasPocosDatosTests` (`WeekdayDataSufficiency`), con sus números. El resto va contra el
 * PostgREST falso: las barras de un período suman su Resumen y el saldo acaba en «Tu saldo hoy». Al final, las pestañas.
 */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import type { StatsContext } from "../../shared-core/src/logic/stats";
import type { AccountRow, CategoryRow, TxRow } from "../../shared-core/src/logic/types";
import type { Estadisticas } from "../src/client/app/estadisticas/tipos";
import { filasDe } from "../src/worker/lecturas/estadisticas";
import {
  agrupacionDe,
  diasDeDatos,
  espera,
  gastoPorDia,
  masCaro,
  ordenSemana,
  saldoPorTramo,
  serie,
  tarjetaSemana,
  vecesPorDia,
  type DiaSemana,
  type Punto,
  type Tendencias,
} from "../src/worker/lecturas/tendencias";
import { world, type World } from "./fakes";

// ─── Las piezas de los tests de Swift ──────────────────────────────────────────────────────────────────────────

const cat = (sync_id: string, is_income = false) => ({ sync_id, name: sync_id, is_income, is_visible: true, sort_order: 1 }) as CategoryRow;
const lookup = buildLookup({ accounts: [{ sync_id: "c", name: "c" } as never], categories: [cat("Food"), cat("Salary", true)] });
let n = 0;
function tx(amount: number, dia: string, o: Partial<TxRow> = {}): TxRow {
  return {
    sync_id: `t${++n}`, date: `${dia}T12:00:00Z`, local_day: dia, amount, currency_code: "USD", note: "", category_ref: "Food", subcategory_ref: null, account_ref: "c", tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "USD", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...o,
  };
}
const ingreso = (amount: number, dia: string) => tx(amount, dia, { category_ref: "Salary" });
const ctx = (rates = buildRateBook([])): StatsContext => ({ today: "2027-01-01", tz: "UTC", preferredCurrency: "USD", rates });
/** Los movimientos como los suma la pantalla: la regla de Resumen (`filasDe`). */
const puntos = (txs: TxRow[], c = ctx()): Punto[] =>
  filasDe(txs, lookup, { desde: "2000-01-01", hasta: "2027-01-01" }, c).map((f) => ({ dia: f.tx.local_day!, ingreso: f.ingreso, valor: f.valor, aprox: f.aprox }));
/** `makeInterval(from:days:)` de los tests de Swift: N días desde el primero, con los dos extremos incluidos aquí. */
const dias = (desde: string, n: number) => ({ desde, hasta: new Date(Date.parse(`${desde}T00:00:00Z`) + (n - 1) * 86_400_000).toISOString().slice(0, 10) });
const eur = () => buildRateBook([{ sync_id: "r", date_key: "2026-03-01", base: "USD", rates: { EUR: 0.5 }, timestamp: null } as never]);

describe("el neto acumulado (`BalanceTrendCalculatorTests`)", () => {
  const de = (txs: TxRow[], lim: { desde: string; hasta: string }, a: "dia" | "mes" = "dia", c = ctx()) => serie(puntos(txs, c), a, lim, 2).tramos;

  it("sin movimientos: un tramo por día, todo a cero", () => {
    const r = de([], dias("2026-01-01", 7));
    expect(r).toHaveLength(7);
    for (const p of r) expect([p.ingresos, p.gastos, p.neto_acumulado]).toEqual([0, 0, 0]);
  });
  it("un gasto: el saldo queda en negativo", () => {
    expect(de([tx(-100, "2026-01-03")], dias("2026-01-01", 5)).find((p) => p.desde === "2026-01-03")).toMatchObject({ gastos: 100, ingresos: 0, neto_acumulado: -100 });
  });
  it("un ingreso: el saldo queda en positivo", () => {
    expect(de([ingreso(500, "2026-01-02")], dias("2026-01-01", 4)).find((p) => p.desde === "2026-01-02")).toMatchObject({ ingresos: 500, gastos: 0, neto_acumulado: 500 });
  });
  it("el saldo se acumula: 1000, 700, 500", () => {
    const r = de([ingreso(1000, "2026-02-01"), tx(-300, "2026-02-02"), tx(-200, "2026-02-03")], dias("2026-02-01", 4));
    expect(r.slice(0, 3).map((p) => p.neto_acumulado)).toEqual([1000, 700, 500]);
  });
  it("en otra divisa, convertido con la tasa de su día: 50 € × 2 = 100", () => {
    const p = de([tx(-50, "2026-03-01", { currency_code: "EUR", preferred_currency_code: "EUR" })], dias("2026-03-01", 2), "dia", ctx(eur()))[0]!;
    expect([p.gastos, p.neto_acumulado]).toEqual([100, -100]);
  });
  it("sin categoría cuenta por su signo, como en el resto de Estadísticas (la app lo dejaba fuera en esta pieza)", () => {
    // `calculateTrend_transactionWithoutCategory_isExcluded` daba todo a cero. Aquí suma, para que las barras sumen Resumen.
    expect(de([tx(-100, "2026-01-01", { category_ref: null })], dias("2026-01-01", 2))[0]).toMatchObject({ gastos: 100, neto_acumulado: -100 });
  });
  it("los días sin movimientos arrastran el saldo", () => {
    const r = de([tx(-100, "2026-01-01"), tx(-50, "2026-01-04")], dias("2026-01-01", 5));
    expect(r).toHaveLength(5);
    expect(r.map((p) => p.neto_acumulado).slice(0, 4)).toEqual([-100, -100, -100, -150]);
    expect([r[1]!.ingresos, r[1]!.gastos]).toEqual([0, 0]);
  });
  it("por mes: enero 500 − 300 = 200; febrero −50, y el saldo sigue en 150", () => {
    const r = de([tx(-100, "2026-01-05"), tx(-200, "2026-01-20"), ingreso(500, "2026-01-15"), tx(-50, "2026-02-10")], { desde: "2026-01-01", hasta: "2026-02-28" }, "mes");
    expect(r.map((p) => [p.desde, p.hasta, p.ingresos, p.gastos, p.neto_acumulado])).toEqual([
      ["2026-01-01", "2026-01-31", 500, 300, 200],
      ["2026-02-01", "2026-02-28", 0, 50, 150],
    ]);
  });
  it("una devolución resta de su lado (la app sumaba su magnitud en esta pieza)", () => {
    expect(de([tx(-100, "2026-01-01"), tx(30, "2026-01-01")], dias("2026-01-01", 1))[0]).toMatchObject({ gastos: 70, neto_acumulado: -70 });
  });
  it("por semana, con lunes de primer día: el primer tramo se recorta al período", () => {
    const r = serie([], "semana", { desde: "2026-01-01", hasta: "2026-01-14" }, 2).tramos;
    expect(r.map((p) => [p.desde, p.hasta])).toEqual([["2026-01-01", "2026-01-04"], ["2026-01-05", "2026-01-11"], ["2026-01-12", "2026-01-14"]]);
  });
});

describe("el saldo (`TrendDataProcessor.fillBalanceBuckets`, `BalanceValuation`)", () => {
  const cta = (sync_id: string, o: Partial<AccountRow> = {}) => ({ sync_id, name: sync_id, currency_code: "USD", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...o }) as AccountRow;
  const tasa = (date_key: string, EUR: number) => ({ sync_id: date_key, date_key, base: "USD", rates: { USD: 1, EUR }, timestamp: null }) as never;
  const tramo = (dia: string) => ({ desde: dia, hasta: dia });
  const de = (txs: TxRow[], tramos: { desde: string; hasta: string }[], cuentas = [cta("c")], rates = buildRateBook([]), hoy = "2026-01-05") => saldoPorTramo(tramos, cuentas, txs, { hoy, hoyUtc: hoy, tz: "UTC", divisa: "USD", rates });
  const inicial = (amount: number, dia: string, o: Partial<TxRow> = {}) => tx(amount, dia, { balance_adjustment_type: "initial_balance", category_ref: null, ...o });

  it("trae el historial de antes del período, con saldo inicial y transferencias", () => {
    const r = de([inicial(1000, "2025-06-01"), tx(-200, "2025-12-20"), tx(-50, "2026-01-02", { balance_adjustment_type: "transfer" })], [tramo("2026-01-01"), tramo("2026-01-02")]);
    expect(r).toEqual({ valores: [800, 750], final: 750, aproximado: false, sin_convertir: 0 });
  });
  it("cada cierre, con la tasa de su día; el de hoy, con la de hoy", () => {
    const r = de([inicial(100, "2025-06-01", { currency_code: "EUR" })], [tramo("2026-01-03"), tramo("2026-01-04"), tramo("2026-01-05")], undefined, buildRateBook([tasa("2026-01-03", 0.5), tasa("2026-01-04", 0.8), tasa("2026-01-05", 1)]));
    expect(r.valores).toEqual([200, 125, 100]);
    expect(r.aproximado).toBe(false);
  });
  it("sin la tasa exacta del cierre lleva su «≈»", () => {
    expect(de([inicial(100, "2025-06-01", { currency_code: "EUR" })], [tramo("2026-01-04")], undefined, buildRateBook([tasa("2026-01-03", 0.5)]))).toMatchObject({ final: 200, aproximado: true });
  });
  it("lo fechado después de hoy no está, aunque el período lo pase", () => {
    const r = de([inicial(1000, "2025-06-01"), tx(-300, "2026-01-08")], [tramo("2026-01-04"), { desde: "2026-01-05", hasta: "2026-01-07" }, tramo("2026-01-08")]);
    expect(r).toMatchObject({ valores: [1000, 1000, null], final: 1000 });
  });
  it("la curva empieza en el primer movimiento", () => {
    expect(de([inicial(40, "2026-01-02")], [tramo("2026-01-01"), tramo("2026-01-02"), tramo("2026-01-03")]).valores).toEqual([null, 40, 40]);
    expect(de([], [tramo("2026-01-01")])).toEqual({ valores: [null], final: 0, aproximado: false, sin_convertir: 0 });
  });
  it("una cuenta excluida o archivada no suma", () => {
    const txs = [inicial(10, "2025-06-01"), inicial(500, "2025-06-01", { account_ref: "x" }), inicial(700, "2025-06-01", { account_ref: "a" })];
    const cuentas = [cta("c"), cta("x", { exclude_from_statistics: true }), cta("a", { is_archived: true })];
    expect(de(txs, [tramo("2026-01-01"), tramo("2026-01-05")], cuentas).valores).toEqual([10, 10]);
  });
  it("una divisa que la app no reconoce no suma y se dice", () => {
    expect(de([inicial(10, "2025-06-01"), inicial(5, "2025-06-01", { currency_code: "ZZZ" })], [tramo("2026-01-05")])).toMatchObject({ final: 10, sin_convertir: 1 });
  });
});

describe("la agrupación (`StatisticsChartGranularityLogic.cashFlowGrouping`)", () => {
  it.each([["semana"], ["7dias"], ["mes"], ["pasado"], ["30dias"]] as const)("%s: por día", (tipo) => expect(agrupacionDe(tipo, 5000)).toBe("dia"));
  it.each([["anio"], ["anio_pasado"], ["todo"], ["rango"]] as const)("%s: por mes, y por año con más de tres años de datos", (tipo) => {
    expect(agrupacionDe(tipo, null)).toBe("mes");
    expect(agrupacionDe(tipo, 3 * 365)).toBe("mes");
    expect(agrupacionDe(tipo, 3 * 365 + 1)).toBe("anio");
  });
  it("los días de datos van del primer registro del período a su final, sin pasar de hoy", () => {
    expect(diasDeDatos("2021-03-05", { desde: "2017-01-15", hasta: "2027-01-15" }, "2027-01-15")).toBe(2142);
    expect(diasDeDatos("2010-01-01", { desde: "2026-01-01", hasta: "2026-12-31" }, "2026-03-01")).toBe(59);
    expect(diasDeDatos(null, { desde: "2026-01-01", hasta: "2026-12-31" }, "2026-03-01")).toBeNull();
  });
});

describe("el gasto por día de la semana (`WeekdaySpendingCalculatorTests`)", () => {
  // Del domingo 1 al sábado 7 de marzo de 2026, y cuatro semanas desde el 1.
  const semana = { desde: "2026-03-01", hasta: "2026-03-07" };
  const mes = { desde: "2026-03-01", hasta: "2026-03-28" };
  const por = (txs: TxRow[], lim = semana, c = ctx()) => gastoPorDia(puntos(txs, c), lim);
  const de = (r: DiaSemana[], dia: number) => r.find((d) => d.dia === dia)!;

  it("orden con domingo de primer día", () => expect(ordenSemana(1)).toEqual([1, 2, 3, 4, 5, 6, 7]));
  it("orden con lunes de primer día", () => expect(ordenSemana(2)).toEqual([2, 3, 4, 5, 6, 7, 1]));
  it("un primer día fuera de rango sigue dando los siete", () => {
    expect(ordenSemana(0)).toHaveLength(7);
    expect(ordenSemana(8)).toHaveLength(7);
  });
  it("sin movimientos: siete días a cero", () => {
    const r = por([]);
    expect(r).toHaveLength(7);
    for (const d of r) expect([d.total, d.movimientos, d.promedio]).toEqual([0, 0, 0]);
  });
  it("un gasto el lunes: 50, una vez, promedio 50", () => {
    const r = por([tx(-50, "2026-03-02")]);
    expect(de(r, 2)).toMatchObject({ total: 50, movimientos: 1, promedio: 50 });
    for (const d of r.filter((x) => x.dia !== 2)) expect([d.total, d.movimientos]).toEqual([0, 0]);
  });
  it("los ingresos no entran", () => {
    for (const d of por([ingreso(5000, "2026-03-02")])) expect([d.total, d.movimientos]).toEqual([0, 0]);
  });
  it("los ajustes de saldo no entran", () => {
    for (const d of por([tx(-100, "2026-03-02", { balance_adjustment_type: "manual" })])) expect(d.total).toBe(0);
  });
  it("sin categoría cuenta por su signo: el gasto entra y el positivo no", () => {
    const r = por([tx(-100, "2026-03-02", { category_ref: null }), tx(60, "2026-03-02", { category_ref: null })]);
    expect(r.reduce((s, d) => s + d.total, 0)).toBe(100);
    expect(de(r, 2).total).toBe(100);
  });
  it("dos el mismo miércoles: 100, promedio 100", () => expect(de(por([tx(-30, "2026-03-04"), tx(-70, "2026-03-04")]), 4)).toMatchObject({ total: 100, movimientos: 2, promedio: 100 }));
  it("en otra divisa, convertido: 50 × 2 = 100", () => {
    expect(de(por([tx(-50, "2026-03-02", { currency_code: "EUR", preferred_currency_code: "EUR" })], semana, ctx(eur())), 2).total).toBe(100);
  });
  it("los siete, del 1 al 7", () => expect(por([]).map((d) => d.dia)).toEqual([1, 2, 3, 4, 5, 6, 7]));
  it("en 7 días cada día sale una vez", () => expect([...vecesPorDia(semana).values()]).toEqual([1, 1, 1, 1, 1, 1, 1]));
  it("en 28 días cada día sale cuatro veces", () => expect([...vecesPorDia(mes).values()]).toEqual([4, 4, 4, 4, 4, 4, 4]));
  it("el promedio es por día del calendario: 100 en dos lunes de cuatro = 25", () => {
    expect(de(por([tx(-40, "2026-03-02"), tx(-60, "2026-03-09")], mes), 2)).toMatchObject({ total: 100, movimientos: 2, promedio: 25 });
  });
  it("un mes cerrado cuenta su último día: enero de 2026 tiene cinco sábados", () => {
    const v = vecesPorDia({ desde: "2026-01-01", hasta: "2026-01-31" });
    expect([...v.values()].reduce((s, x) => s + x, 0)).toBe(31);
    expect([v.get(7), v.get(5), v.get(2)]).toEqual([5, 5, 4]);
  });
});

describe("con pocos datos (`WeekdayDataSufficiency`, `EstadisticasPocosDatosTests`)", () => {
  /** `spending(_:occurrences:)` de los tests de Swift. */
  const gasto = (totales: Record<number, number>, veces: Record<number, number>): DiaSemana[] =>
    [1, 2, 3, 4, 5, 6, 7].map((dia) => ({ dia, total: totales[dia] ?? 0, movimientos: 0, veces: veces[dia] ?? 0, promedio: (veces[dia] ?? 0) > 0 ? (totales[dia] ?? 0) / veces[dia]! : 0, dudoso: 0 }));
  const unaSemana = (t: Record<number, number>) => gasto(t, { 1: 1, 2: 1, 3: 1, 4: 1, 5: 1, 6: 1, 7: 1 });
  const cuatro = { 1: 4, 2: 4, 3: 4, 4: 4, 5: 4, 6: 4, 7: 4 };

  it("el primer día espera y dice el día 27 días después", () => expect(espera("2026-11-01", "2026-11-01")).toEqual({ listo: "2026-11-28", semanas: 0 }));
  it("a los siete días lleva una semana; a los seis, ninguna", () => {
    expect(espera("2026-11-01", "2026-11-07")?.semanas).toBe(1);
    expect(espera("2026-11-01", "2026-11-06")?.semanas).toBe(0);
  });
  it("el día 27 aún espera (tres semanas); el 28 ya sale", () => {
    expect(espera("2026-11-01", "2026-11-27")?.semanas).toBe(3);
    expect(espera("2026-11-01", "2026-11-28")).toBeNull();
  });
  it("con historia larga no espera nunca", () => expect(espera("2024-11-03", "2026-11-03")).toBeNull());
  it("sin registros no espera", () => expect(espera(null, "2026-11-03")).toBeNull());
  it("una semana es un período corto y la cifra es lo gastado", () => {
    const t = tarjetaSemana(unaSemana({ 5: 2200, 2: 300, 6: 500 }), 2, null, "2026-11-03");
    expect([t.dias_cortos, t.cifra]).toEqual([7, 3000]);
  });
  it("cuatro semanas no son un período corto: la cifra es la semana tipo", () => {
    const t = tarjetaSemana(gasto({ 5: 800 }, cuatro), 2, null, "2026-11-03");
    expect([t.dias_cortos, t.cifra]).toEqual([null, 200]);
  });
  it("el más caro en un solo jueves: fue un solo día", () => expect(masCaro(unaSemana({ 5: 2314, 2: 100 }))).toEqual({ tipo: "una", dia: 5, importe: 2314 }));
  it("en tres jueves dice cuántos", () => {
    expect(masCaro(gasto({ 5: 900, 2: 100 }, { 1: 2, 2: 2, 3: 2, 4: 2, 5: 3, 6: 2, 7: 2 }))).toEqual({ tipo: "pocas", dia: 5, promedio: 300, veces: 3 });
  });
  it("con cuatro o más, la frase de siempre", () => expect(masCaro(gasto({ 5: 4000 }, cuatro))).toEqual({ tipo: "habitual", dia: 5 }));
  it("los días van en el orden de la semana de la app", () => expect(tarjetaSemana(unaSemana({}), 2, null, "2026-11-03").dias.map((d) => d.dia)).toEqual([2, 3, 4, 5, 6, 7, 1]));
});

// ─── Contra la nube falsa ──────────────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`). Los mismos datos que `estadisticas-categorias.test.ts`.
function sembrar(w: World, quien: Parameters<World["supabase"]["seed"]>[1]) {
  const look = { icon_name: null, color_hex: null };
  const cuenta = (s: string, over: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
  w.supabase.seed("accounts", quien, [cuenta("BCP"), cuenta("Visa"), cuenta("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }), cuenta("Oculta", { exclude_from_statistics: true })]);
  const categoria = (s: string, is_income = false) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1, ...look });
  w.supabase.seed("categories", quien, [categoria("Comida"), categoria("Transporte"), categoria("Ingresos", true)]);
  w.supabase.seed("user_preferences", quien, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const mov = (nota: string, dia: string, amount: number, cta: string | null, c: string | null, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: c && id(c), subcategory_ref: null, account_ref: cta && id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", quien, [
    mov("Almuerzo", "2027-01-14", -60, "BCP", "Comida"),
    mov("Plaza Vea", "2027-01-12", -120, "Visa", "Comida"),
    mov("Devolución", "2027-01-06", 20, "BCP", "Comida"),
    mov("Uber", "2027-01-13", -10, "Visa dólares", "Transporte", { currency_code: "USD", amount_in_preferred_currency: -38 }),
    mov("Sin categoría", "2027-01-02", -22, "BCP", null),
    mov("Sueldo", "2027-01-01", 5000, "BCP", "Ingresos"),
    mov("Ahorro", "2027-01-05", -300, "BCP", null, { balance_adjustment_type: "transfer" }),
    mov("No cuenta", "2027-01-05", -999, "Oculta", "Comida"),
    mov("Sin cuenta", "2027-01-05", -7, null, "Comida"),
    mov("Cena", "2026-12-10", -80, "BCP", "Comida"),
    mov("Navidad", "2026-12-20", -500, "BCP", "Comida"),
    mov("Viejo", "2021-03-05", -11, "BCP", "Transporte"),
  ]);
}

describe("la lectura", () => {
  let w: World;
  const pedir = async <T>(ruta: string, q: Record<string, string>) => {
    const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as T;
  };
  const leer = (q: Record<string, string> = {}) => pedir<Tendencias>("/api/estadisticas/tendencias", q);
  const resumen = async (q: Record<string, string>) => (await pedir<Estadisticas>("/api/estadisticas", q)).resumen;
  const suma = (t: Tendencias["total"], k: "ingresos" | "gastos") => Math.round(t.tramos.reduce((s, p) => s + p[k], 0) * 100) / 100;
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
  });

  it("este mes: un tramo por día hasta hoy, el neto acumulado y diciembre al lado", async () => {
    const r = await leer({ periodo: "mes" });
    expect(r).toMatchObject({ periodo: "mes", divisa: "PEN", agrupacion: "dia", limites: { desde: "2027-01-01", hasta: "2027-01-15" }, anterior: { desde: "2026-12-01", hasta: "2026-12-15" } });
    expect(r.total).toMatchObject({ ingresos: 5000, gastos: 220, neto: 4780 });
    expect(r.total.tramos).toHaveLength(15);
    expect(r.total.tramos.at(-1)!.neto_acumulado).toBe(4780);
    expect(r.total.tramos[0]).toMatchObject({ desde: "2027-01-01", ingresos: 5000, neto_acumulado: 5000 });
    expect(r.total_anterior).toMatchObject({ gastos: 80, ingresos: 0 });
    expect(r.total_anterior!.tramos).toHaveLength(15);
  });

  it.each(["semana", "7dias", "30dias", "mes", "pasado", "anio", "anio_pasado", "todo", "2026-12-20_2026-12-20"])("%s: las barras suman lo mismo que Resumen", async (periodo) => {
    const [t, r] = await Promise.all([leer({ periodo }), resumen({ periodo })]);
    expect([suma(t.total, "ingresos"), suma(t.total, "gastos")]).toEqual([r.ingresos, r.gastos]);
    expect([t.total.ingresos, t.total.gastos, t.total.neto]).toEqual([r.ingresos, r.gastos, r.neto]);
  });

  it("con filtros, también", async () => {
    const q = { periodo: "mes", cuenta: id("Visa") };
    const [t, r] = await Promise.all([leer(q), resumen(q)]);
    expect(t.total.gastos).toBe(158);
    expect(suma(t.total, "gastos")).toBe(r.gastos);
  });

  describe("el saldo", () => {
    const hoy = async () => (await pedir<{ cuentas: { total: { importe: number } } }>("/api/panel", {})).cuentas.total.importe;
    it.each(["semana", "7dias", "30dias", "mes", "anio", "todo", "2027-01-10_2027-01-31"])("%s: el último punto es «Tu saldo hoy»", async (periodo) => {
      const [{ saldo, curva }, saldoHoy] = await Promise.all([leer({ periodo }), hoy()]);
      expect(saldo.final).toBe(saldoHoy);
      // La curva va por día hasta 92 días de datos, aunque las barras vayan por mes (YAL-874).
      expect(saldo.valores).toHaveLength(curva.tramos.length);
      expect(saldo.valores.filter((v) => v !== null).at(-1)).toBe(saldoHoy);
    });
    it("un mes cerrado acaba en lo que había al cerrarlo, con la transferencia de enero fuera", async () => {
      const r = await leer({ periodo: "pasado" });
      expect(r.saldo.final).toBe(-11 - 80 - 500);
      expect(r.saldo.valores[0]).toBe(-11);
      expect(r.saldo_anterior!.final).toBe(-11);
    });
    it("el filtro de cuentas cuenta, con la tarjeta entera; los demás, no", async () => {
      const bcp = await leer({ periodo: "mes", cuenta: id("BCP") });
      expect(bcp.saldo.final).toBe(-60 + 20 - 22 + 5000 - 300 - 80 - 500 - 11);
      const [todo, visa, comida] = await Promise.all([leer({ periodo: "mes" }), leer({ periodo: "mes", cuenta: id("Visa") }), leer({ periodo: "mes", categoria: id("Comida") })]);
      expect(Math.round((bcp.saldo.final + visa.saldo.final) * 100) / 100).toBe(todo.saldo.final);
      expect(comida.saldo).toEqual(todo.saldo);
      expect((await leer({ periodo: "mes", cuenta: id("Oculta") })).saldo.final).toBe(0);
    });
  });

  it("todo el tiempo: desde el primer registro y por año (más de tres años de datos)", async () => {
    const r = await leer({ periodo: "todo" });
    expect(r).toMatchObject({ agrupacion: "anio", anterior: null, total_anterior: null, limites: { desde: "2021-03-05", hasta: "2027-01-15" } });
    expect(r.total.tramos.map((p) => p.desde)).toEqual(["2021-03-05", "2022-01-01", "2023-01-01", "2024-01-01", "2025-01-01", "2026-01-01", "2027-01-01"]);
  });

  it("este año: por mes", async () => {
    const r = await leer({ periodo: "anio" });
    expect(r.agrupacion).toBe("mes");
    expect(r.total.tramos.map((p) => [p.desde, p.hasta])).toEqual([["2027-01-01", "2027-01-15"]]);
  });

  it("por cuenta: la tarjeta con su línea en dólares es una sola, en la divisa principal", async () => {
    const r = await leer({ periodo: "mes" });
    expect(r.por_cuenta.map((c) => [c.nombre, c.divisa, c.ingresos, c.gastos])).toEqual([["BCP", "PEN", 5000, 62], ["Visa", "PEN", 0, 158]]);
    expect(r.por_cuenta.find((c) => c.nombre === "BCP")!.anterior).toEqual({ ingresos: 0, gastos: 80, neto: -80 });
    expect(r.por_cuenta.reduce((s, c) => s + c.gastos, 0)).toBe(r.total.gastos);
  });

  it("por divisa: cada una en la suya, la principal primero", async () => {
    const r = await leer({ periodo: "mes" });
    expect(r.por_divisa.map((c) => [c.id, c.ingresos, c.gastos])).toEqual([["PEN", 5000, 182], ["USD", 0, 10]]);
  });

  it("el gasto por día de la semana: período corto, en el orden de la semana de la app", async () => {
    const { semana } = await leer({ periodo: "mes" });
    expect(semana.espera).toBeNull(); // el primer registro es de 2021
    expect(semana.dias_cortos).toBe(15);
    expect(semana.dias.map((d) => d.dia)).toEqual([2, 3, 4, 5, 6, 7, 1]);
    // Cada movimiento en magnitud, como la app: la devolución de 20 también.
    expect(semana.cifra).toBe(260);
    expect(semana.mas_caro).toEqual({ tipo: "pocas", dia: 3, promedio: 60, veces: 2 });
  });

  it("uno mal escrito es un 400", async () => {
    for (const q of ["periodo=ayer", "cuenta=BCP"]) expect((await w.browser.request(`/api/estadisticas/tendencias?${q}`)).status, q).toBe(400);
  });
});

describe("la escala de la línea (`TrendProcessingHelper.calculateYDomain`)", () => {
  const grafica = async () => (await import(/* @vite-ignore */ new URL("../src/client/app/estadisticas/Grafica.tsx", import.meta.url).href)) as { dominio: (v: number[], ajustada?: boolean) => { min: number; max: number } };
  it("el saldo se ajusta a su mínimo y su máximo: si partiera de cero, saldría plano", async () => {
    const { dominio } = await grafica();
    expect(dominio([64_000, 68_000], true)).toEqual({ min: 63_600, max: 68_400 });
    expect(dominio([500, 500], true)).toEqual({ min: 400, max: 600 });
  });
  it("entradas y salidas siguen partiendo de cero", async () => {
    const { dominio } = await grafica();
    expect(dominio([200, 800])).toEqual({ min: 0, max: 800 });
    expect(dominio([], true)).toEqual({ min: 0, max: 0 });
  });
});

// ─── Las pestañas de Estadísticas en el celular ────────────────────────────────────────────────────────────────

describe("las pestañas de Estadísticas en el celular", () => {
  const css = (f: string) => readFileSync(new URL(`../src/client/${f}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
  const reglas = (f: string) => [...css(f).matchAll(/([^{}]+)\{([^{}]*)\}/g)].flatMap((m) => m[1]!.split(",\n").map((sel) => ({ sel: sel.trim(), cuerpo: m[2]! })));

  it("las no elegidas solo enseñan su ícono", () => {
    expect(reglas("app.css").some((r) => r.sel === '.est-bar .pseg:not([aria-selected="true"]) .pseg-l' && /display:\s*none/.test(r.cuerpo))).toBe(true);
  });
  it("así que quitar íconos o apretar chips se queda en Planificación, la única con más de dos enlaces", () => {
    const deChips = ["app/cuotas.css", "app/metas.css"].flatMap(reglas).filter((r) => r.sel.includes(".psegs"));
    expect(deChips.length).toBeGreaterThan(0);
    for (const r of deChips) expect(r.sel, r.sel).toMatch(/> a\.pseg:nth-child\(|:is\(\.gtabs, \.gest-per, \.gest-div\)/);
    const sinIcono = deChips.filter((r) => /display:\s*none/.test(r.cuerpo));
    expect(sinIcono.map((r) => r.sel)).toEqual([".psegs:has(> a.pseg:nth-child(3)) .pseg svg"]);
    // Las de Estadísticas son botones: si pasaran a ser enlaces, volverían a quedarse en blanco.
    expect(readFileSync(new URL("../src/client/app/Estadisticas.tsx", import.meta.url), "utf8")).toMatch(/role="tab"[^>]*className="pseg"|className="pseg"[^>]*role="tab"/);
  });
});
