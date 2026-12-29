/**
 * El límite por regla, con los mismos números que `YalaTests/PresupuestosIALimite/LimiteDelPresupuestoTests.swift`: la cuenta
 * pura (`limitePresupuesto.ts`) y la lectura de los movimientos (`limitePorRegla.ts`). Si allí cambia un caso, aquí también.
 */
import { describe, expect, it } from "vitest";
import { gastoTipico, limiteSegunGasto, limiteSegunIngresos, type FijoDelMes, type IngresosDelMes, type MesDeGasto } from "../../../shared-core/src/logic/limitePresupuesto";
import { calculadorDeLimites, reglaDe, type ReglaDelLimite } from "../../src/worker/lecturas/limitePorRegla";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../../shared-core/src/logic/types";

const sueldo = (o: Partial<FijoDelMes> = {}): FijoDelMes => ({ nombre: "Sueldo", monto: 4800, dia: 28, unaVezAlMes: true, recibido: 0, ...o });
const ingresos = (cobrado: number, fijos: FijoDelMes[], momento: IngresosDelMes["momento"], cobradoAproximado = 0): IngresosDelMes => ({ cobrado, fijos, momento, cobradoAproximado });
const dia = (n: number) => ({ tipo: "en_curso", dia: n }) as const;
const cerrado = { tipo: "cerrado" } as const;

describe("según lo que ganas", () => {
  it("el porcentaje de lo cobrado más lo que se espera: 20 % de S/ 5,250 = S/ 1,050", () => {
    expect(limiteSegunIngresos(ingresos(450, [sueldo()], dia(14)), 20, 900)).toEqual({ limite: 1050, siguio: true, notas: [], ingresos: 5250, aproximado: 0 });
  });
  it("un ingreso que no llega baja el límite al día siguiente, y se dice cuánto", () => {
    expect(limiteSegunIngresos(ingresos(450, [sueldo()], dia(28)), 20, 900)).toMatchObject({ limite: 1050, notas: [] });
    expect(limiteSegunIngresos(ingresos(450, [sueldo()], dia(29)), 20, 900)).toMatchObject({ limite: 90, notas: [{ tipo: "ingreso_no_llego", nombre: "Sueldo", monto: 4800, dia: 28, bajada: 960 }] });
  });
  it("uno que ya llegó no se cuenta dos veces, tampoco si llegó algo menos", () => {
    expect(limiteSegunIngresos(ingresos(5250, [sueldo({ recibido: 4800 })], dia(29)), 20, 900)).toMatchObject({ limite: 1050, notas: [] });
    expect(limiteSegunIngresos(ingresos(4000, [sueldo({ recibido: 3700 })], dia(10)), 10, 900).limite).toBe(400);
  });
  it("una quincena se espera hasta que cierra el mes", () => {
    expect(limiteSegunIngresos(ingresos(1000, [sueldo({ monto: 2000, dia: 15, recibido: 1000, unaVezAlMes: false })], dia(20)), 50, 900)).toMatchObject({ limite: 1000, notas: [] });
  });
  it("mes cerrado, mes que viene, porcentajes extremos y una devolución", () => {
    expect(limiteSegunIngresos(ingresos(450, [sueldo()], cerrado), 20, 900)).toMatchObject({ limite: 90, notas: [] });
    expect(limiteSegunIngresos(ingresos(0, [sueldo()], { tipo: "futuro" }), 20, 900).limite).toBe(960);
    expect([0, 100, 150, -5, Number.NaN].map((p) => limiteSegunIngresos(ingresos(3000, [], dia(10)), p, 900).limite)).toEqual([0, 3000, 3000, 0, 0]);
    expect(limiteSegunIngresos(ingresos(-200, [sueldo()], dia(2)), 10, 900).limite).toBe(480);
  });
  it("sin ingresos, el monto escrito; con tasa aproximada, cuánto del límite es dudoso", () => {
    expect(limiteSegunIngresos(ingresos(0, [], dia(3)), 20, 900)).toMatchObject({ limite: 900, siguio: false, notas: [{ tipo: "sin_ingresos" }] });
    expect(limiteSegunIngresos(ingresos(3000, [], dia(10), 1000), 20, 900)).toMatchObject({ limite: 600, aproximado: 200 });
  });
});

describe("según lo que gastas", () => {
  const mes = (n: number, ...g: [number, string, number?][]): MesDeGasto => ({
    mes: `2026-${String(n).padStart(2, "0")}-01`,
    total: g.reduce((s, x) => s + x[0], 0),
    gastos: g.map(([importe, grupo, aproximado = 0]) => ({ importe, grupo, aproximado })),
  });
  it("la mediana de tres meses, sin aislados y con lo que se repite", () => {
    expect(gastoTipico([mes(11, [1000, "c"]), mes(10, [800, "c"]), mes(9, [900, "c"])])).toEqual({ valor: 900, meses: 3, aproximado: 0 });
    expect(gastoTipico([mes(11, [1000, "c"]), mes(10, [900, "c"], [5000, "viaje"]), mes(9, [800, "c"])])?.valor).toBe(900);
    const alquiler = (n: number) => mes(n, [3000, "alquiler"], [100, "c"]);
    expect(gastoTipico([alquiler(11), alquiler(10), alquiler(9)])?.valor).toBe(3100);
  });
  it("con menos de tres meses es provisional y no quita nada; sin historia, el monto escrito", () => {
    expect(limiteSegunGasto([mes(11, [1000, "c"], [5000, "viaje"]), mes(10, [1000, "c"])], 500)).toMatchObject({ limite: 3500, notas: [{ tipo: "provisional", meses: 2 }] });
    expect(limiteSegunGasto([], 500)).toMatchObject({ limite: 500, siguio: false, notas: [{ tipo: "sin_historia" }] });
  });
  it("lleva la parte que salió de una tasa aproximada", () => {
    expect(limiteSegunGasto([mes(11, [1000, "c", 500]), mes(10, [800, "c", 400]), mes(9, [900, "c", 450])], 500)).toMatchObject({ limite: 900, aproximado: 450 });
  });
});

it("la regla guardada: lo que no se entiende es fijo, y solo un mensual sigue una", () => {
  expect(reglaDe("incomePercent", "150.0000", null)).toEqual({ tipo: "segun_ingresos", porcentaje: 100 });
  expect(reglaDe("typicalSpending", null, "monthly")).toEqual({ tipo: "segun_gasto", porcentaje: null });
  for (const raw of ["fixed", "", null, "otra"]) expect(reglaDe(raw, 20, "monthly")).toBeNull();
  for (const p of ["weekly", "yearly", "unique"]) expect(reglaDe("incomePercent", 20, p)).toBeNull();
});

/**
 * El teléfono de `LimiteDelPresupuestoAlmacenTests`: sueldo de S/ 4,000 el 28 de junio a noviembre; restaurantes de 800, 900 y
 * 1,000 en septiembre, octubre y noviembre, y un viaje aislado de 5,000 en octubre.
 */
const ID = (n: number) => `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [CUENTA, SUELDO, COMIDA, REST, VIAJES] = [ID(1), ID(2), ID(3), ID(4), ID(5)] as const;
const LOOKUP = buildLookup({
  accounts: [{ sync_id: CUENTA, name: "Cuenta", currency_code: "PEN" }] as never,
  categories: [{ sync_id: SUELDO, name: "Sueldo", is_income: true }, { sync_id: COMIDA, name: "Comida", is_income: false }] as never,
  subcategories: [{ sync_id: REST, name: "Restaurantes", category_ref: COMIDA }, { sync_id: VIAJES, name: "Viajes", category_ref: COMIDA }] as never,
  tags: [],
});
let n = 100;
const tx = (fecha: string, amount: number, cat: string, sub: string | null, o: Partial<TxRow> = {}): TxRow =>
  ({
    sync_id: ID(++n), date: `${fecha}T17:00:00Z`, local_day: fecha, amount, currency_code: "PEN", note: sub ? null : "Empresa", category_ref: cat, subcategory_ref: sub, account_ref: CUENTA,
    tag_refs: [], amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null,
    balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...o,
  }) as TxRow;
const telefono = () => [
  ...[6, 7, 8, 9, 10, 11].map((m) => tx(`2026-${String(m).padStart(2, "0")}-28`, 4000, SUELDO, null)),
  tx("2026-09-10", -800, COMIDA, REST), tx("2026-10-10", -900, COMIDA, REST), tx("2026-11-10", -1000, COMIDA, REST),
  tx("2026-10-20", -5000, COMIDA, VIAJES),
];
const presupuesto = (o: Partial<BudgetRow> = {}): BudgetRow => ({
  sync_id: ID(9), name: "Comida fuera", currency_code: "PEN", limit_amount: "700.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [],
  is_active: true, include_shared_expenses: true, ...o,
});
const calcula = (hoy: string, regla: ReglaDelLimite, o: { txs?: TxRow[]; b?: BudgetRow; mes?: string; excluidos?: string[] } = {}) =>
  calculadorDeLimites({
    hoy, hoyUtc: hoy, tz: "America/Lima", txs: o.txs ?? telefono(), lookup: LOOKUP, tasas: buildRateBook([]), primerMes: "2026-06-01", excluidos: new Set(o.excluidos ?? []),
  })(o.b ?? presupuesto(), regla, o.mes ?? "2026-12-01");
const GANAS: ReglaDelLimite = { tipo: "segun_ingresos", porcentaje: 20 };
const GASTAS: ReglaDelLimite = { tipo: "segun_gasto", porcentaje: null };

describe("contra los movimientos", () => {
  it("espera el sueldo que se repite; si pasa su día sin llegar, el límite baja y dice cuál fue", () => {
    expect(calcula("2026-12-14", GANAS)).toMatchObject({ limite: 800, ingresos: 4000, notas: [] });
    // No queda ningún ingreso, pero sí un fijo que no llegó: el límite es 0, no el monto escrito.
    expect(calcula("2026-12-29", GANAS)).toMatchObject({ limite: 0, siguio: true, notas: [{ tipo: "ingreso_no_llego", nombre: "Sueldo", dia: 28, bajada: 800 }] });
  });
  it("cobrado, cuenta una vez; lo fechado mañana aún no llegó", () => {
    const txs = [...telefono(), tx("2026-12-28", 4000, SUELDO, null)];
    expect(calcula("2026-12-29", GANAS, { txs })).toMatchObject({ limite: 800, notas: [] });
    expect(calcula("2026-12-14", GANAS, { txs })).toMatchObject({ limite: 800, notas: [] });
  });
  it("un sueldo de primeros de mes adelantado al 30 no se espera otra vez", () => {
    const txs = [...["2026-07-01", "2026-08-01", "2026-09-01", "2026-10-01", "2026-11-01", "2026-11-30"].map((d) => tx(d, 4000, SUELDO, null))];
    // Noviembre suma dos sueldos; diciembre no espera el suyo.
    expect(calcula("2026-12-10", GANAS, { txs })).toMatchObject({ limite: 0, notas: [] });
  });
  it("un ingreso apagado en «Considerar a futuro» no se espera", () => {
    expect(calcula("2026-12-14", GANAS, { excluidos: [`in|c:${SUELDO.toUpperCase()}`] })).toMatchObject({ limite: 700, siguio: false, notas: [{ tipo: "sin_ingresos" }] });
  });
  it("cada mes lleva el suyo: uno cerrado, con lo que se cobró", () => {
    expect(calcula("2026-12-14", GANAS, { mes: "2026-11-01" })).toMatchObject({ limite: 800, notas: [] });
  });
  it("según lo que gastas: lo típico con el filtro del presupuesto, sin el viaje aislado", () => {
    expect(calcula("2026-12-14", GASTAS).limite).toBe(900);
    expect(calcula("2026-12-14", GASTAS, { b: presupuesto({ subcategory_ids: [REST] }) }).limite).toBe(900);
    expect(calcula("2026-12-14", GASTAS, { mes: "2026-06-01" })).toMatchObject({ limite: 700, siguio: false });
    expect(calcula("2026-12-14", GASTAS, { mes: "2026-08-01" })).toMatchObject({ notas: [{ tipo: "provisional", meses: 2 }] });
  });
});
