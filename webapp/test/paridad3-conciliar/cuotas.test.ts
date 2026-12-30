/**
 * CTA-03: una compra en cuotas que Yala tiene como un solo gasto, o que no tiene, y el interés que el banco lista aparte
 * (`tickets/done/2026-12-29-paridad-conciliar-cuotas-y-cierre-1.md`). Mismos casos que `ConciliadorCuotasTests` en la app.
 */
import { describe, expect, it } from "vitest";
import { corregirCompra, filasDeLaLectura, montoEnYala, type ContextoDeCuotas, type CuotaTabla, type MovimientoLeido } from "../../src/client/app/conciliadorCuotas";
import { conciliar, cuadra, resultadoVisto, saldoDelBanco, saldoFinal, type FilaBanco, type RegistroYala, type Resultado } from "../../src/client/app/conciliadorMotor";
import { teaDesdeCuota } from "../../src/worker/lecturas/cuotasCalculo";

const PERIODO = { desde: "2026-11-01", hasta: "2026-11-30" };
const fila = (id: number, dia: string, monto: number, crudo: string, mas: Partial<FilaBanco> = {}): FilaBanco => ({ id, dia, monto, nombre: crudo, crudo, moneda: null, ...mas });
const reg = (id: string, dia: string, monto: number, nombre: string, mas: Partial<RegistroYala> = {}): RegistroYala => ({ id, dia, monto, nombre, ...mas });
const ctx = (mas: Partial<ContextoDeCuotas> = {}): ContextoDeCuotas => ({ historial: [], cuentaDesde: "2026-01-01", ultimoAjuste: null, propone: true, ...mas });
const comparar = (banco: FilaBanco[], yala: RegistroYala[], mas: Partial<Parameters<typeof conciliar>[0]> = {}) => conciliar({ banco, yala, periodo: PERIODO, monedaCuenta: "PEN", saldoInicial: 0, contexto: ctx(), ...mas });
const NADA = new Set<number>();
const todo = (r: Resultado, mas = {}) => ({ faltan: new Set(r.faltan.map((f) => f.id)), corregidos: NADA, completas: NADA, convertidos: NADA, ...mas });

describe("el gasto que ya está en Yala pasa a cuotas", () => {
  it("Saga por S/ 1,200 el 9-nov y «CUOTA 01/06» de S/ 200 el 10-nov: se ofrece pasarla a 6 cuotas, no «Monto distinto»", () => {
    const r = comparar([fila(1, "2026-11-10", -200, "SAGA FALABELLA CUOTA 01/06")], [reg("saga", "2026-11-09", -1200, "Saga")]);
    expect(r.montoDistinto).toEqual([]);
    expect([r.faltan, r.soloEnYala]).toEqual([[], []]);
    expect(r.convertibles).toMatchObject([{ yala: { id: "saga" }, segura: false, yaContada: false, compra: { monto: 1200, fecha: "2026-11-09", numero: 1, cuotas: 6, tea: 0, primerPago: "2026-11-10" } }]);
    // Convertirla deja la compra entera en los dos lados: cuadra.
    const e = todo(r, { convertidos: new Set([1]) });
    expect([saldoFinal(r, e), saldoDelBanco(r, e)]).toEqual([-1200, -1200]);
  });

  it("si la tabla del banco dice el total, es segura; con dos gastos iguales, se pregunta", () => {
    const b = fila(1, "2026-11-30", -200, "Saga", { cuota: { numero: 1, de: 6, fechaCompra: "2026-11-09", montoOriginal: 1200, delMes: 200 } });
    expect(comparar([b], [reg("a", "2026-11-09", -1200, "Saga")]).convertibles[0]!.segura).toBe(true);
    expect(comparar([b], [reg("a", "2026-11-09", -1200, "Saga"), reg("b", "2026-11-10", -1200, "Saga")]).convertibles[0]!.segura).toBe(false);
  });

  it("con interés, la tasa sale de la cuota y el saldo cuenta el interés ya cobrado en los dos lados", () => {
    const r = comparar([fila(1, "2026-11-10", -215, "SAGA CUOTA 01/06")], [reg("a", "2026-11-09", -1200, "Saga")]);
    const { compra } = r.convertibles[0]!;
    expect(compra.tea).toBeGreaterThan(0.2);
    expect(montoEnYala(compra)).toBeLessThan(-1200);
    const e = todo(r, { convertidos: new Set([1]) });
    expect(cuadra(saldoFinal(r, e), saldoDelBanco(r, e))).toBe(true);
  });

  it("la compra de un mes anterior sale del historial y ya cuenta en el saldo", () => {
    const r = comparar([fila(1, "2026-11-10", -200, "SAGA CUOTA 02/06")], [], { contexto: ctx({ historial: [reg("a", "2026-10-09", -1200, "Saga")] }), saldoInicial: -1200 });
    expect(r.convertibles).toMatchObject([{ yaContada: true, compra: { numero: 2 } }]);
    expect([r.saldoBanco, r.saldoYala]).toEqual([-1200, -1200]);
  });

  it("«No es esta»: la cuota vuelve a faltar con su compra y el gasto a «solo en Yala»", () => {
    const r = comparar([fila(1, "2026-11-10", -200, "SAGA CUOTA 01/06")], [reg("a", "2026-11-09", -1200, "Saga")]);
    const v = resultadoVisto(r, { separadas: new Set([1]), respuestas: new Map(), completas: NADA });
    expect([v.convertibles.length, v.faltan.map((f) => f.id), v.soloEnYala.map((y) => y.id)]).toEqual([0, [1], ["a"]]);
    expect([v.saldoBanco, v.propuestas[1]!.monto]).toEqual([-200, 1200]);
  });

  it("un gasto de grupo no pasa a cuotas, y fuera de una tarjeta no se propone nada", () => {
    const filas = [fila(1, "2026-11-10", -200, "SAGA CUOTA 01/06")];
    const grupo = comparar(filas, [reg("a", "2026-11-09", -1200, "Saga", { fijo: true })]);
    expect(grupo.convertibles).toEqual([]);
    const cuenta = comparar(filas, [reg("a", "2026-11-09", -1200, "Saga")], { contexto: undefined });
    expect([cuenta.convertibles, cuenta.propuestas, cuenta.montoDistinto.length]).toEqual([[], {}, 1]);
  });
});

describe("la compra que falta entera", () => {
  it("con el total y la fecha del banco: se propone completa y el saldo del banco cuenta la compra", () => {
    const b = fila(1, "2026-11-30", -200, "Oechsle", { cuota: { numero: 3, de: 6, fechaCompra: "2026-09-09", montoOriginal: 1200, delMes: 200 } });
    const r = comparar([b], []);
    expect(r.propuestas[1]).toMatchObject({ monto: 1200, fecha: "2026-09-09", numero: 3, cuotas: 6, montoAproximado: false, fechaAproximada: false, primerPago: "2026-09-30" });
    expect(r.propuestas[1]!.aviso).toBeUndefined();
    const e = todo(r, { completas: new Set([1]) });
    expect([saldoFinal(r, e), saldoDelBanco(r, e)]).toEqual([-1200, -1200]);
    expect(saldoFinal(r, todo(r))).toBe(-200);
  });

  it("sin el total, sale de la cuota; corregir el total recalcula la tasa", () => {
    const p = comparar([fila(1, "2026-11-10", -215, "OECHSLE CUOTA 02/06")], []).propuestas[1]!;
    expect(p).toMatchObject({ monto: 1290, montoAproximado: true, fecha: "2026-10-10", tea: 0 });
    const c = corregirCompra(p, 1200, "2026-10-05");
    expect(c).toMatchObject({ monto: 1200, fecha: "2026-10-05", montoAproximado: false, fechaAproximada: false });
    expect(c.tea).toBeGreaterThan(0.2);
  });

  it("avisa si ya hay cuotas sueltas, si es de antes del saldo o si se parece a otra", () => {
    const b = fila(1, "2026-11-10", -200, "OECHSLE CUOTA 03/06");
    expect(comparar([b], [], { contexto: ctx({ historial: [reg("x", "2026-10-10", -200, "Oechsle")] }) }).propuestas[1]!.aviso).toEqual({ tipo: "sueltas", cuantas: 1 });
    expect(comparar([b], [], { contexto: ctx({ ultimoAjuste: "2026-10-31" }) }).propuestas[1]!.aviso).toEqual({ tipo: "antes_del_saldo" });
    const otra = reg("y", "2026-09-10", -1500, "Oechsle", { cuotas: { monto: 1500, tea: 0, cuotas: 6, primerPago: "2026-09-10" } });
    expect(comparar([b], [], { cuotasAnteriores: [otra] }).propuestas[1]!.aviso).toEqual({ tipo: "parecido" });
  });
});

describe("el interés", () => {
  const compra = (tea: number) => reg("c", "2026-10-09", -1200, "Saga", { cuotas: { monto: 1200, tea, cuotas: 6, primerPago: "2026-10-10" } });

  it("la cuota con un interés distinto del de Yala es la de esa compra, y se lleva el interés que apuntó el iPhone", () => {
    const interes = reg("i", "2026-11-10", -12, "Interés Saga", { interes: { compra: "c", numero: 2 } });
    const r = comparar([fila(1, "2026-11-10", -215, "SAGA CUOTA 02/06")], [interes], { cuotasAnteriores: [compra(0)] });
    expect(r.cuotasRegistradas).toMatchObject([{ numero: 2, interes: { id: "i" } }]);
    expect([r.soloEnYala, r.saldoBanco, r.saldoYala]).toEqual([[], -12, -12]);
  });

  it("si el banco cobra el interés en otra fila, no se registra dos veces con la compra completa", () => {
    const b = fila(1, "2026-11-30", -190, "Oechsle", { cuota: { numero: 1, de: 6, fechaCompra: "2026-11-09", montoOriginal: 1200, capital: 190, interes: 25, delMes: 215 } });
    const r = comparar([b, fila(2, "2026-11-30", -25, "INTERESES FINANCIAMIENTO"), fila(3, "2026-11-30", -25, "CAFE TOSTADO")], []);
    const con = resultadoVisto(r, { separadas: NADA, respuestas: new Map(), completas: new Set([1]) });
    expect(con.faltan.map((f) => f.id)).toEqual([1, 3]);
    expect(resultadoVisto(r, { separadas: NADA, respuestas: new Map(), completas: NADA }).faltan.map((f) => f.id)).toEqual([1, 2, 3]);
  });

  it("la tasa desde la cuota, con sus bordes", () => {
    expect(teaDesdeCuota(1200, 200, 6)).toEqual({ tipo: "sin_intereses" });
    expect(teaDesdeCuota(100, 33.33, 3)).toEqual({ tipo: "sin_intereses" });
    expect(teaDesdeCuota(1200, 150, 6)).toEqual({ tipo: "no_alcanza" });
    expect(teaDesdeCuota(0, 150, 6)).toEqual({ tipo: "faltan_datos" });
  });
});

describe("la tabla de cuotas de una lectura con IA", () => {
  const cuota = (mas: Partial<CuotaTabla> = {}): CuotaTabla => ({ fechaCompra: "2026-09-09", comercio: "Saga", original: 1200, numero: 3, de: 6, capital: null, interes: null, delMes: 200, moneda: "PEN", ...mas });
  const mov = (dia: string | null, monto: number, crudo: string): MovimientoLeido => ({ dia, monto, nombre: crudo, crudo, moneda: "PEN" });

  it("la misma cuota en los movimientos y en la tabla entra una vez, con lo que dice la tabla", () => {
    const filas = filasDeLaLectura([mov("2026-11-06", -55, "WONG"), mov("2026-11-10", -200, "SAGA CUOTA 03/06")], [cuota()], PERIODO, true);
    expect(filas.map((f) => [f.id, f.dia, f.monto, f.cuota?.numero ?? null])).toEqual([[0, "2026-11-06", -55, null], [1, "2026-11-30", -200, 3]]);
  });

  it("si la columna es solo el capital, suma el interés; un movimiento por el capital entra por el capital", () => {
    const c = cuota({ capital: 190, interes: 25, delMes: 190 });
    expect(filasDeLaLectura([], [c], PERIODO, true)[0]).toMatchObject({ monto: -215, cuota: { delMes: 215 } });
    expect(filasDeLaLectura([mov("2026-11-10", -190, "SAGA CUOTA 03/06")], [c], PERIODO, true)).toMatchObject([{ monto: -190 }]);
  });

  it("«CUOTA 03/06» fechada el día de la compra es de este período", () => {
    const filas = [mov("2026-11-06", -55, "WONG"), mov("2026-09-09", -200, "SAGA CUOTA 03/06")];
    expect(filasDeLaLectura(filas, [], PERIODO, true)[1]).toMatchObject({ dia: "2026-11-30", cuota: { numero: 3, fechaCompra: "2026-09-09" } });
    expect(filasDeLaLectura(filas, [], PERIODO, false)[1]).toMatchObject({ dia: "2026-09-09" });
  });
});

describe("el ajuste del cierre (CTA-08)", () => {
  it("banco S/ 945 y Yala S/ 950: ofrece −S/ 5.00; con el monto del banco no hay nada que ajustar", () => {
    const r = comparar([fila(1, "2026-11-06", -55, "WONG")], [reg("w", "2026-11-06", -50, "Wong")], { saldoInicial: 1000 });
    expect([saldoDelBanco(r, todo(r)), saldoFinal(r, todo(r))]).toEqual([945, 950]);
    expect(saldoDelBanco(r, todo(r)) - saldoFinal(r, todo(r))).toBe(-5);
    expect(saldoFinal(r, todo(r, { corregidos: new Set([1]) }))).toBe(945);
  });
});
