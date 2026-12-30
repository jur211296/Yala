/** EST-61 a EST-64, EST-70 y EST-71 · lo que manda el servidor de cada línea y de su detalle. */
import { describe, expect, it } from "vitest";
import goldenJson from "../../../mcp/test/golden/flujo-parity.json";
import { flujoDeCaja, type Fila, type FilaLinea, type MesDelFlujo } from "../../src/worker/lecturas/flujo";
import { lineaDelFlujo } from "../../src/worker/lecturas/flujoLinea";
import { rutaDeLectura } from "../../src/worker/rutas";
import { contexto, filas, LINEA, PAGO, SUB, type Filas } from "./nube";

const leer = (rows: Filas = filas()) => flujoDeCaja(contexto(rows));
const mesDe = async (mes: string, rows?: Filas) => (await leer(rows)).meses.find((m) => m.mes === `${mes}-01`)!;
const detalle = (linea: string, mes = "2026-12", ctx = contexto(filas())) => lineaDelFlujo(ctx, new URLSearchParams({ linea, mes }));
const fila = (m: MesDelFlujo, nombre: string) => [...m.ingresos, ...m.gastos].find((f) => f.nombre === nombre)!;
const linea = (m: MesDelFlujo, nombre: string) => [...m.ingresos, ...m.gastos].flatMap((f) => f.lineas ?? []).find((l) => l.nombre === nombre)!;
const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);

describe("los ejemplos de los tickets", () => {
  it("EST-63: Sueldo 3,000 recibido y Freelance 800 pendiente, cada uno con su nombre", async () => {
    const m = await mesDe("2026-12");
    expect([m.entro, m.falta_entrar]).toEqual([3000, 800]);
    expect(fila(m, "Trabajo").lineas!.map((l) => [l.nombre, l.real, l.falta, l.plan])).toEqual([
      ["Sueldo", 3000, 0, 3000],
      ["Freelance", 0, 800, 800],
    ]);
  });
  it("EST-64: Hogar 1,620 se abre en Alquiler 1,500 y Luz 120", async () => {
    const hogar = fila(await mesDe("2026-12"), "Hogar");
    expect(hogar.real).toBe(1620);
    expect(hogar.lineas!.map((l) => [l.nombre, l.real])).toEqual([["Alquiler", 1500], ["Luz", 120]]);
  });
  it("EST-64: lo anotado sin subcategoría sale aparte, y todo suma la categoría", async () => {
    const comida = fila(await mesDe("2026-12"), "Comida");
    expect(comida.sin_sub).toBe(45);
    expect(suma(comida.lineas!.map((l) => l.real)) + comida.sin_sub!).toBe(comida.real);
  });
  it("EST-72: diciembre cierra en su cifra, aunque el plan llegue hasta junio", async () => {
    const d = await leer();
    expect(d.meses.at(-1)!.mes).toBe("2027-06-01");
    expect(d.meses.find((m) => m.tipo === "hoy")).toMatchObject({ mes: "2026-12-01", cierra: 11476.12 });
  });
});

describe("lo que explica cada línea", () => {
  it("una línea por categoría enseña sus subcategorías, solo en meses con registros", async () => {
    expect(linea(await mesDe("2026-12"), "Transporte").partes).toEqual([{ nombre: "Taxi", real: 24 }, { nombre: "Gasolina", real: 48 }]);
    expect(linea(await mesDe("2027-01"), "Transporte").partes).toEqual([]);
  });
  it("EST-61: cuántos pagos suma y si lleva un extra", async () => {
    const m = await mesDe("2026-12");
    expect(linea(m, "Suscripciones").pagos).toEqual({ cuantos: 4, extra: true });
    expect(linea(m, "Alquiler").pagos).toBeNull();
  });
  it("EST-71: el límite en dólares lleva su original, y el mes dice cuántos hay y a qué tasa", async () => {
    const [dic, ene] = [await mesDe("2026-12"), await mesDe("2027-01")];
    expect(linea(dic, "Seguro médico").original).toEqual({ importe: 40, divisa: "USD" });
    expect(linea(dic, "Suscripciones").original).toBeNull();
    expect(dic.convertidos).toMatchObject({ cuantos: 2, divisa: "USD", aproximada: false });
    expect(linea(dic, "Seguro médico").plan).toBeCloseTo(40 * dic.convertidos!.tasa!, 2);
    expect(ene.convertidos).toMatchObject({ cuantos: 2, aproximada: true });
    expect(linea(ene, "Seguro médico").plan_aproximado).toBe(true);
  });
  it("un mes sin nada en otra moneda no lleva la nota", async () => {
    const rows = filas();
    rows.cashflow_lines = rows.cashflow_lines!.filter((l) => l.sync_id !== LINEA.seguro && l.sync_id !== LINEA.suscripciones);
    expect((await mesDe("2026-12", rows)).convertidos).toBeNull();
  });
  it("EST-70: solo los gastos del mes en curso dicen cómo cierran; los pagos planificados, por lo que suman", async () => {
    const dic = await mesDe("2026-12");
    const sus = linea(dic, "Suscripciones");
    expect(sus.cierre).toEqual({ tipo: "pagos", cierre: suma([sus.real, sus.falta]) });
    expect(linea(dic, "Restaurantes").cierre).toMatchObject({ tipo: "ritmo", meses: 12, poca_certeza: false });
    expect(linea(dic, "Freelance").cierre).toBeNull();
    for (const mes of ["2026-11", "2027-01"]) expect(linea(await mesDe(mes), "Restaurantes").cierre).toBeNull();
  });
  it("EST-70: sin un mes completo de registros, se dice desde cuándo", async () => {
    expect((await leer()).prediccion_desde).toBeNull();
    const nueva = await leer(filas("2026-12"));
    expect(nueva.prediccion_desde).toBe("2027-01-01");
    expect(linea(nueva.meses.find((m) => m.tipo === "hoy")!, "Restaurantes").cierre).toBeNull();
  });
});

describe("las líneas suman lo mismo que ya daba el iPhone", () => {
  // Los escenarios que calcula la app (`WebFlujoParityGoldenTests.swift`): la fila de cada categoría es la suma de sus líneas.
  const { scenarios } = goldenJson as unknown as { scenarios: { id: string; now: string; preferredCurrency: string; rows: Filas }[] };
  it.each(scenarios.map((s) => [s.id, s] as const))("%s", async (_, s) => {
    const ctx = { ...contexto({ ...s.rows, user_preferences: [{ key: "defaultCurrencyCode", value: s.preferredCurrency }, { key: "timeZoneIdentifier", value: "UTC" }] }), now: new Date(s.now) };
    const total = (f: Fila | FilaLinea) => f.real + f.falta;
    const d = await flujoDeCaja(ctx);
    for (const m of d.meses) {
      for (const f of [...m.ingresos, ...m.gastos]) {
        expect(Math.abs(suma(f.lineas!.map(total)) + (f.sin_sub ?? 0) - total(f)), `${m.mes} ${f.id}`).toBeLessThan(0.06);
        expect(Math.abs(suma(f.lineas!.map((l) => l.plan)) - f.plan!), `${m.mes} ${f.id} plan`).toBeLessThan(0.06);
      }
    }
    // Y el detalle de una línea dice la misma cifra que su fila.
    const m = d.meses.find((x) => x.tipo === "hoy")!;
    for (const l of [...m.ingresos, ...m.gastos].flatMap((f) => f.lineas!)) {
      const x = await lineaDelFlujo(ctx, new URLSearchParams({ linea: l.id.slice(2), mes: m.mes.slice(0, 7) }));
      expect([x.real, x.limite, x.programado + x.falta]).toEqual([l.real, l.plan, expect.closeTo(l.falta, 1)]);
      expect(suma(x.registros.filter((r) => !r.programado).map((r) => r.importe))).toBeCloseTo(l.real, 1);
      expect(x.historia).toHaveLength(6);
      expect(x.historia.at(-1)).toMatchObject({ mes: m.mes, real: l.real, limite: l.plan });
    }
  });
});

describe("el detalle de una línea", () => {
  it("EST-62: cuánto lleva, cómo sale el límite y sus registros del mes, que suman lo que dice", async () => {
    const d = await detalle(LINEA.restaurantes);
    expect(d).toMatchObject({ nombre: "Restaurantes", categoria: "Comida", tipo: "hoy", ingreso: false, real: 316, en_la_categoria: 45, filtro: SUB.restaurantes, exceso: null });
    expect(d.registros.map((r) => r.dia)).toEqual(["2026-12-16", "2026-12-13", "2026-12-09", "2026-12-06", "2026-12-02"]);
    expect(suma(d.registros.map((r) => r.importe))).toBe(316);
    expect(d.registros[0]).toMatchObject({ nombre: "Café Bisetti", cuenta: "BCP Soles", programado: false });
    // Octubre tuvo una cena de S/ 3,000: ni en el promedio ni en la predicción.
    expect(d.como).toMatchObject({ metodo: "average6m", ajuste: false, desde: null, aislados: ["2026-10-01"] });
    expect(d.cierre).toMatchObject({ aislados: [{ dia: "2026-10-17", importe: 3000 }] });
  });
  it("EST-62: seis meses aunque el plan enseñe tres, con el límite de cada uno", async () => {
    const { historia } = await detalle(LINEA.restaurantes);
    expect(historia.map((h) => h.mes.slice(0, 7))).toEqual(["2026-07", "2026-08", "2026-09", "2026-10", "2026-11", "2026-12"]);
    expect(historia.filter((h) => h.aislado).map((h) => h.mes)).toEqual(["2026-10-01"]);
    const [enElPlan, enSeis] = [linea(await mesDe("2026-10"), "Restaurantes"), historia[3]!];
    expect([enSeis.real, enSeis.limite]).toEqual([enElPlan.real, enElPlan.plan]);
  });
  it("EST-61: sus pagos, con lo que suma cada uno y por qué alguno no", async () => {
    const d = await detalle(LINEA.suscripciones);
    expect(d.pagos.map((p) => [p.id, p.nombre, p.estado, p.variable])).toEqual([
      [PAGO.netflix, "Netflix", "suma", false],
      [PAGO.spotify, "Spotify", "suma", true],
      [PAGO.icloud, "iCloud+", "suma", false],
      [PAGO.revista, "Revista", "pausado", false],
      [PAGO.borrado, null, "no_esta", false],
    ]);
    expect(d.extra).toBe(30);
    expect(suma(d.pagos.map((p) => p.convertido)) + d.extra!).toBeCloseTo(d.limite, 1);
    expect(d.pagos[2]).toMatchObject({ importe: 9.99, divisa: "USD", frecuencia: "mensual", proximo: "2026-12-28" });
    expect(d.cierre).toEqual({ pagos: d.limite });
  });
  it("si la nube no deja leer cuáles son variables, salen sin la marca", async () => {
    const d = await detalle(LINEA.suscripciones, "2026-12", contexto(filas(), { columna: "is_variable_amount" }));
    expect(d.pagos).toHaveLength(5);
    expect(d.pagos.some((p) => p.variable)).toBe(false);
  });
  it("EST-71: cómo se convierte, mes a mes, y lo que se pasó solo por el tipo de cambio", async () => {
    const d = await detalle(LINEA.seguro);
    expect(d.conversion).toMatchObject({ original: { importe: 40, divisa: "USD" }, tasa: { estado: "en_curso", aproximada: false } });
    expect(d.conversion!.meses.map((m) => [m.mes.slice(0, 7), m.estado, m.aproximada])).toEqual([
      ["2026-09", "cerrado", false],
      ["2026-10", "cerrado", false],
      ["2026-11", "cerrado", false],
      ["2026-12", "en_curso", false],
      ["2027-01", "estimado", true],
      ["2027-02", "estimado", true],
    ]);
    expect(d.exceso).toBeCloseTo(152 - d.limite, 2);
    expect(d.por_cambio).toEqual({ pagado: { importe: 40, divisa: "USD" }, justo: true });
  });
  it("un ajuste solo de ese mes manda sobre el método", async () => {
    const d = await detalle(LINEA.restaurantes, "2027-02");
    expect(d).toMatchObject({ tipo: "estimado", limite: 400, cierre: null, registros: [], como: { ajuste: true, usados: null, aislados: [] } });
  });
  it("una línea o un mes que no están en el plan, y sin permiso, se rechazan", async () => {
    await expect(detalle("no-existe")).rejects.toThrow("la línea o el mes");
    await expect(detalle(LINEA.luz, "2030-01")).rejects.toThrow("la línea o el mes");
    await expect(detalle(LINEA.luz, "diciembre")).rejects.toThrow("mes no es válido");
    await expect(detalle(LINEA.luz, "2026-12", contexto(filas(), { tabla: "cashflow_" }))).rejects.toThrow("la línea o el mes");
  });
  it("su ruta existe y es solo para la nube completa", () => expect(rutaDeLectura("/api/flujo-de-caja/linea")?.alcance).toBe("completa"));
});
