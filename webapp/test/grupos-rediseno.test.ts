/**
 * Rediseño de Grupos y Personas (28-dic-2026, pieza 9): de qué habla la Gota, el orden de las deudas, el color de cada
 * persona y las hojas de estilo dentro de la base.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { fraseDeSaldos, repartirDeudas, tonoDe, totales, type Deuda } from "../src/client/app/saldosDeGrupo";
import { cuentaDe, personas } from "../src/worker/lecturas/personas";

const deuda = (de: string, a: string, importe: number, divisa = "PEN"): Deuda => ({ de, a, deClave: de, aClave: a, deTi: de === "yo", aTi: a === "yo", importe, divisa });

describe("lo que dice la Gota de los saldos", () => {
  it("sin deudas, cuentas claras; si solo deben los demás, tú estás a mano", () => {
    expect(fraseDeSaldos([])).toEqual({ caso: "claras" });
    expect(fraseDeSaldos([deuda("Luis", "Sofía", 10)])).toEqual({ caso: "aMano", faltan: 1 });
  });

  it("nombra hasta dos personas que te deben, la que más primero, y suma", () => {
    const dos = [deuda("Luis", "yo", 446.1), deuda("Sofía", "yo", 590.2)];
    expect(fraseDeSaldos(dos)).toEqual({ caso: "teDeben", quienes: ["Sofía", "Luis"], total: { importe: 1036.3, divisa: "PEN" }, faltan: 2 });
    expect(fraseDeSaldos([...dos, deuda("Marta", "yo", 1)])).toEqual({ caso: "varias", teDeben: [{ importe: 1037.3, divisa: "PEN" }], debes: [], faltan: 3 });
  });

  it("si debes a una sola persona, la nombra", () => {
    expect(fraseDeSaldos([deuda("yo", "Marta", 126.5), deuda("Luis", "Sofía", 5)])).toEqual({ caso: "leDebes", quien: "Marta", total: { importe: 126.5, divisa: "PEN" } });
  });

  it("no suma divisas distintas ni mezcla los dos lados", () => {
    expect(fraseDeSaldos([deuda("Luis", "yo", 10), deuda("Luis", "yo", 5, "USD"), deuda("yo", "Marta", 3)])).toEqual({
      caso: "varias",
      teDeben: [{ importe: 10, divisa: "PEN" }, { importe: 5, divisa: "USD" }],
      debes: [{ importe: 3, divisa: "PEN" }],
      faltan: 3,
    });
    expect(totales([deuda("a", "yo", 0.1), deuda("b", "yo", 0.2)])).toEqual([{ importe: 0.3, divisa: "PEN" }]);
  });

  it("separa lo tuyo de lo de los demás", () => {
    const r = repartirDeudas([deuda("Luis", "Sofía", 5), deuda("Luis", "yo", 1), deuda("yo", "Marta", 2), deuda("Sofía", "yo", 9)]);
    expect([r.debo.length, r.meDeben.map((d) => d.de), r.otros.length]).toEqual([1, ["Sofía", "Luis"], 1]);
  });
});

it("el color de una persona es el de la clave con que el servidor la junta en Personas", () => {
  const bytes = (x: string) => new TextEncoder().encode(x).reduce((n, b) => (n + b) & 0xffff, 0);
  const yala = "22222222-0000-4000-8000-000000000002";
  const icloud = `_${"a".repeat(32)}`;
  for (const [id, cuenta] of [[yala, cuentaDe(yala, null, "Luis")], [icloud, cuentaDe(null, icloud, "Luis")]] as const) {
    const g = { id: "g", nombre: "Viaje", esPersona: false, mios: new Set(["yo"]), miembros: [{ id, nombre: "Luis", cuenta }], deudas: [{ from: id, to: "yo", amount: 5, currency: "PEN" }], tratados: new Set([id]) };
    expect(tonoDe(id)).toBe(bytes(personas([g])!.activas[0]!.clave));
  }
});

describe("las hojas de estilo", () => {
  it.each(["grupos-detalle", "personas", "grupo-estadisticas"])("%s.css usa los tamaños y colores de la base", (n) => {
    const css = readFileSync(new URL(`../src/client/app/${n}.css`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    for (const m of css.matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)) expect([13, 15, 17, 22, 28, 44]).toContain(Number(m[1]));
    expect(css).not.toMatch(/gradient\(|--owe|--round|#[0-9a-f]{6}/i);
    for (const m of css.matchAll(/([^{}]+)\{([^{}]*)\}/g)) if (/background: var\(--fill\)/.test(m[2]!)) expect(m[1]).not.toMatch(/aria-|:checked/);
  });
});
