/**
 * GRU-05 (YAL-853) · los cuatro repartos de un gasto de grupo con las reglas del iPhone (`groupSplitModes.ts`): el importe de cada
 * persona, lo que falta por repartir y pasar de un modo a otro sin perder lo escrito.
 */
import { describe, expect, it } from "vitest";
import {
  cambiarDeModo, esModoDeReparto, importesDe, loQueFalta, MODOS_DE_REPARTO, numeroEscrito, pistaDe, quienesParticipan, repartir, valoresGuardados,
} from "../../../shared-core/src/logic/groupSplitModes";

const ANA = "ana";
const BRUNO = "bruno";
const CARLA = "carla";
const dos = [ANA, BRUNO];
const tres = [ANA, BRUNO, CARLA];
const importes = (p: { amount: number }[] | null) => p?.map((x) => x.amount) ?? null;
const v = (...x: string[]) => Object.fromEntries(x.map((t, i) => [tres[i]!, t]));

describe("la parte de cada uno", () => {
  it("cena de S/ 100 al 70 y 30 %: 70 y 30; al pasar a S/ 120, 84 y 36", () => {
    expect(importes(repartir("percentage", 100, dos, v("70", "30")))).toEqual([70, 30]);
    expect(importes(repartir("percentage", 120, dos, v("70", "30")))).toEqual([84, 36]);
  });

  it("iguales, montos y proporciones", () => {
    expect(importes(repartir("equal", 100, tres, {}))).toEqual([33.34, 33.33, 33.33]);
    expect(importes(repartir("exact", 100, dos, v("12,50", "87.50")))).toEqual([12.5, 87.5]);
    expect(importes(repartir("shares", 100, dos, v("3", "2")))).toEqual([60, 40]);
  });

  it("siempre suman el total: la diferencia del redondeo es del último", () => {
    expect(importes(repartir("shares", 100, tres, v("1", "1", "1")))).toEqual([33.33, 33.33, 33.34]);
    for (const total of [0.05, 10, 99.99, 1234.56]) {
      for (const modo of ["percentage", "shares"] as const) {
        const p = repartir(modo, total, tres, v("33.3", "33.3", "33.4"))!;
        expect(p.reduce((n, x) => n + Math.round(x.amount * 100), 0)).toBe(Math.round(total * 100));
      }
    }
  });

  it("lo que no cuadra no se guarda", () => {
    expect(repartir("percentage", 100, dos, v("70", "20"))).toBeNull();
    expect(repartir("exact", 100, dos, v("70", "31"))).toBeNull();
    expect(repartir("shares", 100, dos, v("1", "0"))).toBeNull();
    expect(repartir("exact", 100, dos, v("110", "-10"))).toBeNull();
    expect(repartir("percentage", 100, dos, v("70", "abc"))).toBeNull();
    expect(repartir("equal", 0, dos, {})).toBeNull();
    expect(repartir("equal", 100, [], {})).toBeNull();
    expect(repartir("percentage", 0.01, tres, v("50", "50", "0"))).toBeNull();
  });

  it("uno solo se lleva todo", () => {
    expect(repartir("percentage", 40, [BRUNO], { bruno: "30" })).toEqual([{ member: BRUNO, amount: 40 }]);
  });
});

describe("mientras se escribe", () => {
  it("lee coma o punto, y sabe qué no es un número", () => {
    expect(["12,5", "12.5", "1,234.5", " 7 ", ".5", ""].map(numeroEscrito)).toEqual([12.5, 12.5, 1234.5, 7, 0.5, null]);
    expect(["1.2.3", "-4", "x"].every((t) => Number.isNaN(numeroEscrito(t)))).toBe(true);
  });

  it("participa quien tiene valor; en iguales, quien está marcado", () => {
    expect(quienesParticipan("percentage", tres, v("70", "", "30"))).toEqual([ANA, CARLA]);
    expect(quienesParticipan("equal", dos, {})).toEqual(dos);
  });

  it("dice lo que falta o sobra, y lo propone en el primer campo vacío", () => {
    expect(loQueFalta("percentage", 100, dos, v("70", ""))).toBe(30);
    expect(loQueFalta("exact", 100, dos, v("70", "40"))).toBe(-10);
    expect(loQueFalta("exact", 100, dos, v("70", "30"))).toBe(0);
    expect(loQueFalta("shares", 100, dos, v("1", ""))).toBeNull();
    expect([ANA, BRUNO, CARLA].map((k) => pistaDe("exact", k, tres, v("70"), 100))).toEqual(["0", "30.00", "0"]);
    expect(pistaDe("percentage", BRUNO, dos, v("66.5"), 100)).toBe("33.5");
    expect(pistaDe("shares", BRUNO, dos, {}, 100)).toBe("1");
  });

  it("enseña el importe de cada uno aunque todavía no cuadre", () => {
    expect(importes(importesDe("percentage", 200, dos, v("70", "10")))).toEqual([140, 20]);
    expect(importes(importesDe("shares", 90, tres, v("1", "2")))).toEqual([30, 60, 0]);
  });
});

describe("cambiar de modo y reabrir", () => {
  it("60 y 40 % de 100 pasan a 60 y 40, y a 3 y 2 partes", () => {
    expect(cambiarDeModo("percentage", "exact", 100, dos, v("60", "40"), ANA)).toEqual({ ana: "60.00", bruno: "40.00" });
    expect(cambiarDeModo("percentage", "shares", 100, dos, v("60", "40"), ANA)).toEqual({ ana: "3", bruno: "2" });
    expect(cambiarDeModo("shares", "percentage", 0, dos, v("3", "2"), ANA)).toEqual({ ana: "60", bruno: "40" });
    expect(cambiarDeModo("percentage", "exact", 0, dos, v("60", "40"), ANA)).toEqual({});
    expect(cambiarDeModo("percentage", "equal", 100, dos, v("60", "40"), ANA)).toEqual({});
  });

  it("de iguales entre tres, el resto es de quien pagó y vuelve a cuadrar", () => {
    const p = cambiarDeModo("equal", "percentage", 100, tres, {}, BRUNO);
    expect(p).toEqual({ ana: "33.3", bruno: "33.4", carla: "33.3" });
    expect(repartir("percentage", 100, tres, p)).not.toBeNull();
    const e = cambiarDeModo("equal", "exact", 100, tres, {}, BRUNO);
    expect(e).toEqual({ ana: "33.33", bruno: "33.34", carla: "33.33" });
    expect(repartir("exact", 100, tres, e)).not.toBeNull();
  });

  it("un gasto guardado vuelve con sus porcentajes o sus partes", () => {
    const partes = [{ member: ANA, amount: 84 }, { member: BRUNO, amount: 36 }];
    expect(valoresGuardados("percentage", partes, 120, ANA)).toEqual({ ana: "70", bruno: "30" });
    expect(valoresGuardados("shares", partes, 120, ANA)).toEqual({ ana: "7", bruno: "3" });
    expect(valoresGuardados("exact", partes, 120, ANA)).toEqual({ ana: "84.00", bruno: "36.00" });
    expect(valoresGuardados("equal", partes, 120, ANA)).toEqual({});
  });

  it("reconoce los cuatro tipos de la app y ninguno más", () => {
    expect(MODOS_DE_REPARTO.every(esModoDeReparto)).toBe(true);
    expect([undefined, "", "itemized", "toString"].some(esModoDeReparto)).toBe(false);
  });
});
