/**
 * Un presupuesto con devoluciones en la web (YAL-915): la tarjeta, el detalle, el historial, la gráfica y las propuestas restan lo
 * devuelto. El cálculo de base está en `mcp/test/devoluciones-e-presupuesto/`; el de la app, en `YalaTests/DevolucionesEPresupuesto/`.
 */
import { describe, expect, it, vi } from "vitest";
import { calcularDetalle, repartirCentimos, type Contexto, type DetalleDePresupuesto, type Extras } from "../../src/worker/lecturas/presupuestos";
import { gastadoPorMes } from "../../src/worker/lecturas/sugerenciaDeLimite";
import { mejoraDelPresupuesto } from "../../src/worker/lecturas/saludMejoras";
import { cierreDelPresupuesto } from "../../src/worker/lecturas/presupuestosCierre";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../../shared-core/src/logic/types";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
(globalThis as { React?: unknown }).React = (await import("react")).default;
const { renderToStaticMarkup } = await import("react-dom/server");
const { createElement } = await import("react");
const hoja = (await import(/* @vite-ignore */ new URL("../../src/client/app/PresupuestoDetalle.tsx", import.meta.url).href)) as {
  corta: (v: number) => string;
  tramosDeBarra: (porcentaje: number | null) => { hasta: number; extra: number };
  LineaAcumulada: (p: { d: DetalleDePresupuesto }) => never;
};

const HOY = "2027-01-15";
const [CUENTA, COMIDA, CENAS, MERCADO] = ["a", "b", "c", "d"].map((x) => `${x.repeat(8)}-0000-4000-8000-000000000001`) as [string, string, string, string];
const LOOKUP = buildLookup({
  accounts: [{ sync_id: CUENTA, name: "BCP", currency_code: "PEN" }] as never,
  categories: [{ sync_id: COMIDA, name: "Comida", is_income: false }] as never,
  subcategories: [{ sync_id: CENAS, name: "Cenas", category_ref: COMIDA }, { sync_id: MERCADO, name: "Mercado", category_ref: COMIDA }] as never,
});
const CTX: Contexto = { hoy: HOY, hoyUtc: HOY, tz: "America/Lima", fw: 2, tasas: buildRateBook([{ date_key: HOY, base: "USD", rates: { PEN: 3.75 }, timestamp: `${HOY}T00:00:00Z` }]) };
const EXTRAS: Extras = { favorito: false, orden_favorito: 0, regla: null, alertas: [] };
const B = {
  sync_id: "eeeeeeee-0000-4000-8000-000000000001", name: "Salidas", currency_code: "PEN", limit_amount: 1000, period_type: "monthly", start_date: null, end_date: null,
  natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses: true,
} as unknown as BudgetRow;

let n = 0;
const tx = (dia: string, amount: number, sub = CENAS, o: Partial<TxRow> = {}) =>
  ({
    sync_id: `ffffffff-0000-4000-8000-${String(++n).padStart(12, "0")}`, date: `${dia}T17:00:00Z`, local_day: null, amount, currency_code: "PEN", note: null, category_ref: COMIDA, subcategory_ref: sub,
    account_ref: CUENTA, tag_refs: [], amount_in_preferred_currency: null, preferred_currency_code: null, is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null,
    balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...o,
  }) as TxRow;
const detalle = (txs: TxRow[]) => calcularDetalle(B, txs, LOOKUP, EXTRAS, CTX, 0);
const suma = (l: { importe: number }[]) => Math.round(l.reduce((s, x) => s + x.importe, 0) * 100) / 100;

const ENCARGO = () => [tx("2027-01-03", -276, MERCADO), tx("2027-01-05", -100), tx("2027-01-08", 85)];

describe("el detalle de un presupuesto con una devolución", () => {
  it("dice 291, y el desglose, los registros, la línea y el historial cuadran con la tarjeta", () => {
    const d = detalle(ENCARGO());
    expect([d.gastado, d.restante, d.porcentaje]).toEqual([291, 709, 29.1]);
    expect(d.desglose.map((g) => [g.nombre, g.importe])).toEqual([["Mercado", 276], ["Cenas", 15]]);
    expect(d.registros.map((r) => [r.importe, r.original])).toEqual([[-85, 85], [100, -100], [276, -276]]);
    expect([suma(d.desglose), suma(d.registros)]).toEqual([291, 291]);
    expect([3, 5, 8, 15].map((dia) => d.acumulado[dia - 1]!.importe)).toEqual([276, 376, 291, 291]);
    expect(d.historial.at(-1)?.gastado).toBe(291);
  });

  it("en otra divisa resta lo convertido", () => {
    const d = detalle([tx("2027-01-05", -100), tx("2027-01-08", 20, CENAS, { currency_code: "USD" })]);
    expect([d.gastado, d.registros[0]!.importe]).toEqual([25, -75]);
  });

  it("con más devuelto que gastado sale negativo en todas partes, y nada se pinta hacia atrás", () => {
    const d = detalle([tx("2027-01-05", -100), tx("2027-01-08", 130.55)]);
    expect([d.gastado, suma(d.desglose), d.acumulado.at(-1)!.importe, d.historial.at(-1)!.gastado]).toEqual([-30.55, -30.55, -30.55, -30.55]);
    expect(hoja.tramosDeBarra(d.porcentaje)).toEqual({ hasta: 0, extra: 0 });
    expect([-30.55, -1500, -0.2, 850].map(hoja.corta)).toEqual(["-31", "-1.5K", "0", "850"]);
    const svg = renderToStaticMarkup(createElement(hoja.LineaAcumulada as never, { d }));
    const alturas = [...svg.matchAll(/[ML ](?:\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)/g)].map((m) => Number(m[1]));
    expect(alturas.length).toBeGreaterThan(5);
    expect(alturas.every((y) => y >= 0 && y <= 200)).toBe(true);
  });

  it("una categoría a favor resta de las demás en el desglose", () => {
    const d = detalle([tx("2027-01-03", -200, MERCADO), tx("2027-01-05", -20), tx("2027-01-08", 60)]);
    expect(d.desglose.map((g) => [g.nombre, g.importe])).toEqual([["Mercado", 200], ["Cenas", -40]]);
    expect(d.gastado).toBe(160);
  });
});

describe("repartir los céntimos con partes negativas", () => {
  it.each([
    [[-30.555], -30.56],
    [[-0.004, -0.004], -0.01],
    [[100.335, -40.335], 60],
    [[33.333, 33.333, 33.334], 100],
    [[-10.001, 5.006], -5],
    [[-0.5], -0.52],
    [[0, 0], -0.01],
  ])("%j → suman %d y termina", (partes, total) => {
    const r = repartirCentimos(partes, total);
    expect(r).toHaveLength(partes.length);
    if (partes.some((p) => p !== 0)) expect(Math.round(r.reduce((a, b) => a + b, 0) * 100)).toBe(Math.round(total * 100));
  });
});

describe("lo que se propone sale de lo que de verdad se gastó", () => {
  const meses = ["2026-10", "2026-11", "2026-12"];
  const historia = meses.flatMap((m) => [tx(`${m}-03`, -500, MERCADO), tx(`${m}-10`, -400), tx(`${m}-12`, 300)]);

  it("la historia de la propuesta de límite", () => {
    expect(gastadoPorMes(B, historia, meses.map((m) => `${m}-01`), LOOKUP, { todayUtc: HOY, tz: CTX.tz, rates: CTX.tasas }).totales).toEqual([600, 600, 600]);
  });

  it("dónde recortar: la subcategoría que devolvieron entera no sale", () => {
    const m = mejoraDelPresupuesto(B, { creado: null, limite: 1000, txs: [tx("2027-01-03", -50, MERCADO), tx("2027-01-05", -100), tx("2027-01-08", 100)], hoy: HOY, primerDia: 2, lookup: LOOKUP, ctx: { todayUtc: HOY, tz: CTX.tz, rates: CTX.tasas } });
    expect(m.recortes.map((r) => [r.nombre, r.importe])).toEqual([["Mercado", 50]]);
  });

  it("cómo cierra el mes: con devoluciones después del 15, espera menos", () => {
    const c = { todayUtc: HOY, tz: CTX.tz, rates: CTX.tasas };
    const gastos = meses.map((m) => tx(`${m}-20`, -400));
    const vueltas = meses.map((m) => tx(`${m}-22`, 300));
    const cierre = (txs: TxRow[]) => (cierreDelPresupuesto(B, 100, txs, "2026-10-01", HOY, LOOKUP, c) as { cierre: number }).cierre;
    expect(cierre(gastos)).toBeGreaterThan(400);
    expect(cierre([...gastos, ...vueltas])).toBeLessThan(cierre(gastos) - 200);
  });
});
