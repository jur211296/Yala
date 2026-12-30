/**
 * EST-70 · «Cierras en ~S/ 640» es la predicción del iPhone. Los casos y sus cifras son los de
 * `YalaTests/PresupuestosIAPrediccion/PrediccionGastoTests.swift`, con el mismo escenario (`PrediccionGastoEscenario`): lo
 * que cambie allí, cambia aquí.
 */
import { describe, expect, it } from "vitest";
import { addDays, addMonths, daysInclusive, monthEnd, type Day } from "../../../shared-core/src/logic/dates";
import type { Movimiento } from "../../src/worker/lecturas/flujoCalculo";
import { haySuficiente, pesosPorDia, predecir, type Prediccion } from "../../src/worker/lecturas/flujoPrediccion";

const HOY = "2026-12-14";
const gasto = (dia: Day, importe: number, mas: Partial<Movimiento> = {}): Movimiento => ({
  mes: `${dia.slice(0, 7)}-01`, dia: Number(dia.slice(8, 10)), importe, esIngreso: false, categoria: null, subcategoria: null, pago: null, fechado: false, nota: null, ...mas,
});
const semana = (dia: Day) => new Date(`${dia}T00:00:00Z`).getUTCDay();
const ESCALAS = [1.0, 0.96, 1.04, 0.98, 1.02, 0.97, 1.03, 1.0, 0.99, 1.01, 0.95, 1.05];
const dias = (mes: Day, hasta: number, escala: number) =>
  Array.from({ length: hasta }, (_, i) => {
    const dia = addDays(mes, i);
    return gasto(dia, Math.round((semana(dia) >= 5 ? 66.4 : 16.08) * escala * 100) / 100);
  });
/** Los viernes y sábados pesan más; con tres meses o más, el antepenúltimo trae una cena de S/ 3,000 que no se repite. */
function escenario(meses: number, hoy: Day = HOY, sinAislado = false) {
  const este = `${hoy.slice(0, 7)}-01`;
  const historia: Movimiento[] = [];
  for (let atras = meses; atras >= 1; atras--) {
    const mes = addMonths(este, -atras);
    historia.push(...dias(mes, daysInclusive(mes, monthEnd(mes)), ESCALAS[(atras - 1) % 12]!));
    if (meses >= 3 && atras === 3 && !sinAislado) historia.push(gasto(addDays(mes, 11), 3000));
  }
  const deEste = dias(este, Number(hoy.slice(8, 10)), 1);
  if (Number(hoy.slice(8, 10)) >= 6) deEste.push(gasto(addDays(este, 5), 186));
  const gastado = deEste.reduce((a, m) => a + m.importe, 0);
  const todo = [...historia, ...deEste];
  const primero = todo.map((m) => m.mes).sort()[0]!;
  return { gastado, todo, r: predecir(gastado, todo, primero, hoy) };
}
const de = (r: ReturnType<typeof predecir>): Prediccion => {
  if (!haySuficiente(r)) throw new Error(`sin historia hasta ${r.desde}`);
  return r;
};
const falta = (p: Prediccion) => p.cierre - p.gastado;

describe("según la historia", () => {
  it("el escenario lleva lo de las maquetas", () => expect(escenario(12).gastado).toBeCloseTo(612.4, 2));

  it("con menos de un mes completo no hay predicción, y se dice desde cuándo", () => {
    expect(escenario(0).r).toEqual({ desde: "2027-01-01" });
    expect(predecir(0, [], null, HOY)).toEqual({ desde: "2027-01-01" });
    // El primer registro está fechado más adelante: al cerrar ese mes.
    expect(predecir(0, [], "2027-02-01", HOY)).toEqual({ desde: "2027-03-01" });
  });

  it("con uno, el rango y poca certeza; con tres y doce, se estrecha", () => {
    const [uno, tres, doce] = [1, 3, 12].map((n) => de(escenario(n).r)) as [Prediccion, Prediccion, Prediccion];
    expect(uno).toMatchObject({ meses: 1, poca_certeza: true });
    expect((uno.maximo - uno.cierre) / falta(uno)).toBeCloseTo(0.45, 3);
    const ancho = (p: Prediccion) => (p.maximo - p.minimo) / falta(p);
    expect(ancho(uno)).toBeGreaterThan(ancho(tres));
    expect(ancho(tres)).toBeGreaterThan(ancho(doce));
    expect(tres.poca_certeza).toBe(false);
    expect(doce.meses).toBe(12);
  });

  it("no pasa de doce meses", () => {
    const { gastado, todo, r } = escenario(12);
    const mas = de(predecir(gastado, [...todo, gasto("2025-06-10", 9999)], "2025-06-01", HOY));
    expect(mas.meses).toBe(12);
    expect(mas.cierre).toBeCloseTo(de(r).cierre, 2);
  });
});

describe("lo que no se repite", () => {
  it("un gasto aislado no cambia la predicción, y se dice cuál", () => {
    const [con, sin] = [de(escenario(3).r), de(escenario(3, HOY, true).r)];
    expect(con.cierre).toBeCloseTo(sin.cierre, 2);
    expect(con.maximo).toBeCloseTo(sin.maximo, 2);
    expect(con.aislados).toEqual([{ dia: "2026-09-12", importe: 3000 }]);
    expect(sin.aislados).toEqual([]);
  });
  it("tampoco uno de hace nueve meses", () => {
    const { gastado, todo, r } = escenario(12, HOY, true);
    const p = de(predecir(gastado, [...todo, gasto("2026-03-25", 4000)], "2025-12-01", HOY));
    expect(p.aislados.map((a) => a.importe)).toEqual([4000]);
    expect(p.cierre).toBeCloseTo(de(r).cierre, 2);
  });
  it("un gasto de este mes sí cuenta, entero", () => {
    const { gastado, todo, r } = escenario(3);
    expect(de(predecir(gastado + 1500, [...todo, gasto("2026-12-13", 1500)], "2026-09-01", HOY)).cierre).toBeCloseTo(de(r).cierre + 1500, 2);
  });
  it("los ingresos de la historia no entran", () => {
    expect(de(predecir(50, [gasto("2026-11-20", 5000, { esIngreso: true })], "2026-11-01", HOY)).cierre).toBeCloseTo(50, 2);
  });
});

describe("los días", () => {
  it.each([1, 3, 12])("con %i meses queda más cerca del cierre real que la línea recta", (n) => {
    const p = de(escenario(n).r);
    const real = dias("2026-12-01", 31, 1).reduce((a, m) => a + m.importe, 186);
    expect(p.linea_recta).toBeCloseTo((612.4 / 14) * 31, 2);
    expect(Math.abs(p.cierre - real)).toBeLessThan(Math.abs(p.linea_recta - real));
    expect(p.minimo).toBeLessThanOrEqual(real);
    expect(p.maximo).toBeGreaterThanOrEqual(real);
  });
  it("los viernes y sábados pesan más", () => {
    const { todo, r } = escenario(3);
    const pesados = de(r).dias_pesados!;
    expect(pesados.dias).toEqual([6, 7]);
    expect(pesados.porcentaje).toBeGreaterThanOrEqual(55);
    expect(pesados.porcentaje).toBeLessThanOrEqual(62);
    const pesos = pesosPorDia(todo.filter((m) => m.mes < "2026-12-01" && m.importe < 1000), ["2026-09-01", "2026-10-01", "2026-11-01"]);
    expect(pesos[6]).toBeGreaterThan(1.5);
    expect(pesos[7]).toBeGreaterThan(1.5);
    expect(pesos[3]).toBeLessThan(1);
  });
  it("los que quedan por delante mueven lo que falta", () => {
    const sabados = ["2026-09-01", "2026-10-01", "2026-11-01"].flatMap((mes) => Array.from({ length: 30 }, (_, i) => addDays(mes, i)).filter((d) => semana(d) === 6).map((d) => gasto(d, 100)));
    const [viernes, sabado] = ["2026-12-25", "2026-12-26"].map((hoy) => de(predecir(0, sabados, "2026-09-01", hoy)));
    expect(falta(viernes!)).toBeGreaterThan(falta(sabado!) * 2);
  });
  it("el día 1 queda casi todo por gastar y el último ya nada", () => {
    const uno = de(escenario(3, "2026-12-01").r);
    expect([uno.dia_desde, uno.dia_hasta]).toEqual([2, 31]);
    expect(falta(uno)).toBeGreaterThan(800);
    const fin = de(escenario(3, "2026-12-31").r);
    expect([fin.cierre, fin.minimo, fin.maximo]).toEqual([fin.gastado, fin.gastado, fin.gastado]);
  });
  it("febrero bisiesto y meses de distinto largo se comparan a escala", () => {
    const enero = Array.from({ length: 31 }, (_, i) => gasto(addDays("2028-01-01", i), 10));
    const febrero = Array.from({ length: 29 }, (_, i) => gasto(addDays("2028-02-01", i), 10));
    expect(de(predecir(100, enero, "2028-01-01", "2028-02-10")).dia_hasta).toBe(29);
    const marzo = falta(de(predecir(300, febrero, "2028-02-01", "2028-03-30")));
    expect(marzo).toBeGreaterThan(5);
    expect(marzo).toBeLessThan(15);
    expect(de(predecir(0, febrero, "2028-02-01", "2028-04-15"))).toMatchObject({ dia_hasta: 30, meses: 2 });
  });
});
