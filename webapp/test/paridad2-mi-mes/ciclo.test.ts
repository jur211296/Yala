/**
 * «Mi mes» (EST-05): el ciclo, las flechas y la comparación. Los casos y los números son los de
 * `YalaTests/CicloDeCobro/CicloDeCobroTests.swift`, y el del ticket, el de `YalaTests/Paridad2MiMes/`.
 */
import { describe, expect, it } from "vitest";
import { addDays } from "../../../shared-core/src/logic/dates";
import { dayInPreviousPayCycle, isPayCycle, payCycle, payDay } from "../../../shared-core/src/logic/payCycle";
import { anteriorA } from "../../src/worker/lecturas/estadisticas";
import { conQueSeCompara } from "../../src/worker/lecturas/comparativa";
import { cicloEntero, escribirPeriodo, leerPeriodo, limites, mover, sigueElCobro, type Calendario, type Periodo } from "../../src/worker/lecturas/periodos";
import { diasPlanificados } from "../../src/worker/lecturas/sankey";
import { intervaloDeCompromisos } from "../../src/worker/lecturas/saludCalculo";
import { agrupacionDe } from "../../src/worker/lecturas/tendencias";

const cal = (hoy: string, diaDeCobro: number | null = 25): Calendario => ({ hoy, primerDia: 2, diaDeCobro });
const tramo = (desde: string, hasta: string) => ({ desde, hasta });
const COBRO: Periodo = { tipo: "cobro" };
const PASADO: Periodo = { tipo: "cobro_pasado" };

describe("el ciclo", () => {
  it("el ejemplo: te pagan el 25 y hoy es 29 de diciembre", () => {
    expect(cicloEntero(COBRO, cal("2026-12-29"))).toEqual(tramo("2026-12-25", "2027-01-24"));
    expect(limites(COBRO, cal("2026-12-29"))).toEqual(tramo("2026-12-25", "2026-12-29"));
    expect(limites({ tipo: "mes" }, cal("2026-12-29"))).toEqual(tramo("2026-12-01", "2026-12-29"));
  });

  it("con cobro el 25, del 25 al 24; el día del cobro ya es el nuevo", () => {
    expect(payCycle("2026-12-03", 25)).toEqual(tramo("2026-11-25", "2026-12-24"));
    expect(payCycle("2026-11-25", 25).desde).toBe("2026-11-25");
    expect(payCycle("2026-11-24", 25).desde).toBe("2026-10-25");
  });

  it("en los meses cortos empieza el último día", () => {
    expect(payCycle("2027-02-10", 31)).toEqual(tramo("2027-01-31", "2027-02-27"));
    expect(payCycle("2027-02-28", 31)).toEqual(tramo("2027-02-28", "2027-03-30"));
    expect(payCycle("2028-03-01", 30)).toEqual(tramo("2028-02-29", "2028-03-29"));
  });

  it.each(Array.from({ length: 31 }, (_, i) => i + 1))("con cobro el %i, dos años sin huecos ni solapes", (dia) => {
    for (let n = -12; n < 12; n++) {
      const c = payCycle("2027-01-15", dia, n);
      expect(addDays(c.hasta, 1)).toBe(payCycle("2027-01-15", dia, n + 1).desde);
      expect(payCycle(c.desde, dia)).toEqual(c);
      expect(payCycle(c.hasta, dia)).toEqual(c);
      expect(isPayCycle(c, dia)).toBe(true);
    }
  });

  it("con cobro el 1, o sin día elegido, es el mes de calendario", () => {
    expect(payCycle("2026-12-27", 1)).toEqual(tramo("2026-12-01", "2026-12-31"));
    expect(limites(COBRO, cal("2026-12-29", null))).toEqual(tramo("2026-12-01", "2026-12-29"));
    expect(isPayCycle(tramo("2026-12-01", "2026-12-31"), null)).toBe(false);
  });

  it("el día guardado va de 1 a 31; lo que no se entiende es «sin elegir»", () => {
    expect(["1", "25", "31"].map(payDay)).toEqual([1, 25, 31]);
    expect(["", "0", "32", "05", "2.5", "x", null, undefined].map(payDay)).toEqual(Array(8).fill(null));
  });
});

describe("las flechas", () => {
  const c = cal("2026-12-03");
  it("van de ciclo en ciclo y vuelven a los que tienen nombre", () => {
    expect(mover(COBRO, 1, c)).toBeNull();
    expect(mover(COBRO, -1, c)).toEqual(PASADO);
    const antes = mover(PASADO, -1, c)!;
    expect(antes).toEqual({ tipo: "rango", desde: "2026-09-25", hasta: "2026-10-24" });
    expect(sigueElCobro(antes, c)).toBe(true);
    expect(mover(antes, 1, c)).toEqual(PASADO);
    expect(mover(PASADO, 1, c)).toEqual(COBRO);
  });
  it("sin día elegido, esos mismos días son un rango cualquiera", () => {
    expect(sigueElCobro({ tipo: "rango", desde: "2026-09-25", hasta: "2026-10-24" }, cal("2026-12-03", null))).toBe(false);
  });
  it("viajan en la dirección", () => {
    for (const p of [COBRO, PASADO]) expect(leerPeriodo(escribirPeriodo(p))).toEqual(p);
  });
});

describe("con qué se compara", () => {
  it("con el ciclo anterior cortado en el mismo día", () => {
    expect(anteriorA(COBRO, cal("2026-12-29"))).toEqual(tramo("2026-11-25", "2026-11-29"));
    expect(anteriorA(COBRO, cal("2026-12-03"))).toEqual(tramo("2026-10-25", "2026-11-03"));
  });
  it("el pasado y los de antes, enteros", () => {
    expect(anteriorA(PASADO, cal("2026-12-03"))).toEqual(tramo("2026-09-25", "2026-10-24"));
    expect(anteriorA({ tipo: "rango", desde: "2026-09-25", hasta: "2026-10-24" }, cal("2026-12-03"))).toEqual(tramo("2026-08-25", "2026-09-24"));
  });
  it("un ciclo es un ciclo aunque también sea un mes de calendario o venga de las flechas de 30 días", () => {
    expect(anteriorA({ tipo: "rango", desde: "2026-10-01", hasta: "2026-10-31" }, cal("2026-12-29", 1))).toEqual(tramo("2026-09-01", "2026-09-30"));
    expect(anteriorA({ tipo: "rango", desde: "2026-11-25", hasta: "2026-12-24", paso: 30 }, cal("2027-01-23"))).toEqual(tramo("2026-10-25", "2026-11-24"));
  });
  it("con meses cortos no se sale del ciclo", () => {
    expect(dayInPreviousPayCycle("2027-03-31", 31)).toBe("2027-02-28");
    expect(anteriorA(COBRO, cal("2027-02-28", 31))).toEqual(tramo("2027-01-31", "2027-01-31"));
  });
  it("con el año anterior, los mismos días un año antes", () => {
    expect(conQueSeCompara(COBRO, "anio", cal("2026-12-29"))).toEqual(tramo("2025-12-25", "2025-12-29"));
  });
});

describe("lo que falta y cómo se agrupa", () => {
  it("lo planificado y los compromisos llegan al último día del ciclo, no al fin de mes", () => {
    expect(diasPlanificados(COBRO, cal("2026-12-29"))).toEqual(tramo("2026-12-25", "2027-01-24"));
    expect(diasPlanificados(PASADO, cal("2026-12-29"))).toBeNull();
    expect(intervaloDeCompromisos("cobro", tramo("2026-12-25", "2026-12-29"), "2026-12-29", 25)).toEqual(tramo("2026-12-25", "2027-01-24"));
  });
  it("por días, como un mes", () => expect([agrupacionDe("cobro", 5), agrupacionDe("cobro_pasado", 31)]).toEqual(["dia", "dia"]));
});
