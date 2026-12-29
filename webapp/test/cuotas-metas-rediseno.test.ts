/**
 * Rediseño de Cuotas y Metas (28-dic-2026, pieza 8): un tramo por cuota, de quién habla la Gota y las hojas de estilo
 * dentro de la base (seis tamaños de letra, sin índigo relleno en lo elegido, sin rojo en lo atrasado).
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { laQueCasiLlega, laQueTerminaAntes, tramosDeCompra, tramosDeVenta } from "../src/client/app/planes";
import type { Compra } from "../src/worker/lecturas/cuotasCalculo";
import type { MetaLeida } from "../src/worker/lecturas/metas";

const compra = (o: object) => ({ cuotas: 6, estado: { tipo: "en_curso", numero: 2 }, calendario: [], termina: "2027-06-05", ...o }) as unknown as Compra;

describe("un tramo por cuota", () => {
  it("una compra llena hasta la cuota que toca; sin empezar, ninguno; terminada, todos", () => {
    expect(tramosDeCompra(compra({}))).toEqual([1, 1, 0, 0, 0, 0]);
    expect(tramosDeCompra(compra({ estado: { tipo: "por_empezar" } }))).toEqual([0, 0, 0, 0, 0, 0]);
    expect(tramosDeCompra(compra({ estado: { tipo: "terminada" } }))).toEqual([1, 1, 1, 1, 1, 1]);
  });

  it("las adelantadas, que son las últimas, también se llenan", () => {
    const calendario = [1, 2, 3, 4, 5, 6].map((numero) => ({ numero, estado: numero > 4 ? "adelantada" : "por_venir" }));
    expect(tramosDeCompra(compra({ calendario }))).toEqual([1, 1, 0, 0, 1, 1]);
  });

  it("una venta llena la parte cobrada de cada cuota", () => {
    const calendario = [{ estado: "cobrada", monto: 300, cobrado: 300 }, { estado: "atrasada", monto: 300, cobrado: 150 }, { estado: "por_cobrar", monto: 300, cobrado: 0 }];
    expect(tramosDeVenta({ calendario } as never)).toEqual([1, 0.5, 0]);
  });
});

describe("de quién habla la Gota", () => {
  it("en Cuotas, de la compra en curso que termina antes", () => {
    const a = compra({ id: "a", termina: "2027-11-05" });
    const b = compra({ id: "b", termina: "2027-06-05" });
    const sinEmpezar = compra({ id: "c", termina: "2027-03-05", estado: { tipo: "por_empezar" } });
    expect(laQueTerminaAntes({ grupos: [{ compras: [a, sinEmpezar] }, { compras: [b] }] } as never)?.id).toBe("b");
    expect(laQueTerminaAntes({ grupos: [{ compras: [sinEmpezar] }] } as never)).toBeNull();
    expect(laQueTerminaAntes(null)).toBeNull();
  });

  it("en Metas, de la más adelantada desde el 80 %, nunca de una cumplida", () => {
    const meta = (id: string, actual: number, cumplida = false) => ({ id, actual, objetivo: 100, cumplida }) as MetaLeida;
    expect(laQueCasiLlega([meta("a", 79), meta("b", 80), meta("c", 90), meta("d", 100, true)])?.id).toBe("c");
    expect(laQueCasiLlega([meta("a", 79), meta("d", 100, true)])).toBeNull();
  });
});

describe("las hojas de estilo", () => {
  it.each(["cuotas", "metas"])("%s.css usa los tamaños y colores de la base", (n) => {
    const css = readFileSync(new URL(`../src/client/app/${n}.css`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    for (const m of css.matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)) expect([13, 15, 17, 22, 28, 44]).toContain(Number(m[1]));
    expect(css).not.toMatch(/gradient\(|--owe|--round|#[0-9a-f]{6}/i);
    for (const m of css.matchAll(/([^{}]+)\{([^{}]*)\}/g)) if (/background: var\(--fill\)/.test(m[2]!)) expect(m[1]).not.toMatch(/aria-(current|pressed)/);
  });
});
