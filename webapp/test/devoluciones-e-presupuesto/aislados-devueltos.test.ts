/**
 * Una compra que se sale de lo normal y se devuelve no mueve ni el límite «según lo que gastas» ni la predicción del cierre
 * (YAL-915). Los mismos casos que `PresupuestoRestaDevolucionesTests` de la app: si allí cambia uno, aquí también.
 */
import { describe, expect, it } from "vitest";
import { addDays, addMonths, daysInclusive, monthEnd } from "../../../shared-core/src/logic/dates";
import { gastoTipico, type MesDeGasto } from "../../../shared-core/src/logic/limitePresupuesto";
import type { Movimiento } from "../../src/worker/lecturas/flujoCalculo";
import { haySuficiente, predecir } from "../../src/worker/lecturas/flujoPrediccion";

const mes = (n: number, ...g: [number, string, number?][]): MesDeGasto => ({
  mes: `2026-${String(n).padStart(2, "0")}-01`,
  total: g.reduce((s, x) => s + x[0], 0),
  gastos: g.map(([importe, grupo, aproximado = 0]) => ({ importe, grupo, aproximado })),
});

describe("el límite según lo que gastas", () => {
  it("quita la compra aislada con su devolución: 400, 600 y 600 dan 600", () => {
    expect(gastoTipico([mes(11, [600, "c"], [3000, "tv"], [-3000, "tv"]), mes(10, [600, "c"]), mes(9, [400, "c"])])?.valor).toBe(600);
  });
  it("la devolución de otro grupo se queda", () => {
    expect(gastoTipico([mes(11, [600, "c"], [3000, "tv"], [-500, "c"]), mes(10, [600, "c"]), mes(9, [400, "c"])])?.valor).toBe(400);
  });
  it("si lo devuelto supera lo gastado y todo es dudoso, el límite es dudoso", () => {
    expect(gastoTipico([mes(11, [100, "c", 100]), mes(10, [100, "c", 100]), mes(9, [-500, "c", 500])])).toEqual({ valor: 100, meses: 3, aproximado: 100 });
  });
});

describe("la predicción del cierre", () => {
  const HOY = "2026-12-14";
  const mov = (dia: string, importe: number): Movimiento => ({
    mes: `${dia.slice(0, 7)}-01`, dia: Number(dia.slice(8, 10)), importe, esIngreso: false, categoria: null, subcategoria: null, pago: null, fechado: false, nota: null,
  });
  const cierre = (extra: Movimiento[]) => {
    const historia: Movimiento[] = [];
    for (let atras = 4; atras >= 1; atras--) {
      const m = addMonths("2026-12-01", -atras);
      for (let i = 0; i < daysInclusive(m, monthEnd(m)); i++) historia.push(mov(addDays(m, i), 30));
    }
    const r = predecir(400, [...historia, ...extra], "2026-08-01", HOY);
    if (!haySuficiente(r)) throw new Error("sin historia");
    return r.cierre;
  };
  it("una compra aislada y su devolución a fin de mes no cambian el cierre", () => {
    expect(cierre([mov("2026-10-05", 6000), mov("2026-10-28", -6000)])).toBeCloseTo(cierre([]), 6);
  });
});
