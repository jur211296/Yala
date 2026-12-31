/**
 * Lo gastado de un presupuesto resta las devoluciones (YAL-915). Es lo que contesta el conector y lo que enseña Yala web: los dos
 * leen `budgetStatuses`. Gemelo de `YalaTests/DevolucionesEPresupuesto/`.
 */
import { describe, expect, it } from "vitest";
import { budgetEligible, budgetExpenses, budgetPeriod, budgetStatuses } from "../../src/logic/budgets";
import { buildRateBook } from "../../src/logic/fx";
import { NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "../../src/logic/groups";
import { buildLookup } from "../../src/logic/lookup";
import { account, budget, category, subcategory, tx, uuid } from "../fixtures";

const RATES = buildRateBook([
  { date_key: "2026-09-01", base: "USD", rates: { USD: "1", PEN: "3.50", EUR: "0.90" } },
  { date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "3.40" } },
]);
const [cuenta, comida, sueldo, cenas] = [uuid(9001), uuid(9101), uuid(9102), uuid(9201)];
const lookup = buildLookup({
  accounts: [account({ sync_id: cuenta })],
  categories: [category({ sync_id: comida }), category({ sync_id: sueldo, is_income: true })],
  subcategories: [subcategory({ sync_id: cenas, category_ref: comida })],
  tags: [],
});
const ctx = { today: "2026-09-26", todayUtc: "2026-09-09", tz: "America/Lima", rates: RATES, firstWeekday: 2 as const, soloActivos: true };
const mov = (amount: number, o: Parameters<typeof tx>[0] = {}) => tx({ amount, account_ref: cuenta, category_ref: comida, subcategory_ref: cenas, ...o });
const estado = (txs: ReturnType<typeof tx>[], groups: GroupAdjustment = NO_GROUP_ADJUSTMENT, limite = 1000) =>
  budgetStatuses([budget({ sync_id: uuid(9301), currency_code: "PEN", limit_amount: limite })], txs, lookup, { ...ctx, groups }).presupuestos[0]!;

describe("lo gastado de un presupuesto resta las devoluciones", () => {
  it("276 de otros gastos, 100 gastados y 85 devueltos: 291, no 461", () => {
    expect(estado([mov(-276), mov(-100), mov(85)])).toMatchObject({ gastado: 291, restante: 709, porcentaje: 29.1, movimientos: 3, estado: "en_camino" });
  });

  it("100 gastados y 85 devueltos cuentan 15", () => {
    expect(estado([mov(-100), mov(85)]).gastado).toBe(15);
  });

  it("si devolvieron más de lo gastado, sale negativo: no vuelve a sumar", () => {
    expect(estado([mov(-100), mov(130)])).toMatchObject({ gastado: -30, restante: 1030, porcentaje: -3, estado: "en_camino" });
    expect(Object.is(estado([mov(-100), mov(100)]).gastado, 0)).toBe(true);
  });

  it("la devolución quita el aviso: 1.100 de 1.000 con 200 devueltos ya no está excedido", () => {
    expect(estado([mov(-1100)]).estado).toBe("excedido");
    expect(estado([mov(-1100), mov(200)])).toMatchObject({ gastado: 900, estado: "en_riesgo" });
  });

  it("en otra divisa, resta lo convertido a la tasa de hoy", () => {
    expect(estado([mov(-100), mov(10, { currency_code: "USD" })]).gastado).toBeCloseTo(66);
  });

  it("de un gasto de grupo cuenta tu parte, y su devolución resta de ella", () => {
    const deGrupo = mov(-300, { split_expense_id: "g1" });
    const groups: GroupAdjustment = { ...NO_GROUP_ADJUSTMENT, amount: (t) => (t.sync_id === deGrupo.sync_id ? -100 : NO_GROUP_ADJUSTMENT.amount(t)) };
    expect(estado([deGrupo], groups).gastado).toBe(100);
    expect(estado([deGrupo, mov(85)], groups).gastado).toBe(15);
  });

  it("lo dudoso se suma en magnitud: una devolución dudosa no tapa la duda", () => {
    const b = budget({ sync_id: uuid(9302), currency_code: "PEN" });
    const txs = [mov(-9, { currency_code: "EUR" }), mov(9, { currency_code: "EUR" })];
    const { expenses } = budgetExpenses(b, budgetEligible(txs, ctx), budgetPeriod(b, ctx.today, ctx.tz, 2), lookup, ctx);
    expect(expenses.map((e) => e.value)).toEqual([expenses[0]!.approximate, -expenses[1]!.approximate]);
    expect(expenses.every((e) => e.approximate > 0)).toBe(true);
  });

  it("un ingreso de verdad sigue fuera, y sin devoluciones la cifra es la suma de siempre", () => {
    expect(estado([mov(-276), mov(-100), mov(5000, { category_ref: sueldo, subcategory_ref: null })]).gastado).toBe(376);
  });
});
