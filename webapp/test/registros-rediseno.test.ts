/**
 * Registros en el rediseño (pieza 5, 28-dic-2026): el selector Todos, Gastos e Ingresos lee el filtro de tipo de siempre, y
 * sus dos hojas de estilo siguen la base visual (seis tamaños de letra, sin colores sueltos, sin degradados y sin lo
 * elegido en índigo relleno).
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { tipoALaVista } from "../src/client/app/registro";

describe("Todos, Gastos e Ingresos", () => {
  it("enseña el tipo elegido y no inventa uno si en «Filtros» se eligió otra cosa", () => {
    expect(tipoALaVista({})).toBe("");
    expect(tipoALaVista({ cuenta: "x" } as { tipo?: string })).toBe("");
    expect(tipoALaVista({ tipo: "gasto" })).toBe("gasto");
    expect(tipoALaVista({ tipo: "ingreso" })).toBe("ingreso");
    expect(tipoALaVista({ tipo: "transferencia" })).toBeNull();
    expect(tipoALaVista({ tipo: "gasto,ingreso" })).toBeNull();
  });
});

describe.each(["registros-filtros.css", "calendario.css"])("%s", (hoja) => {
  const css = readFileSync(new URL(`../src/client/app/${hoja}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");

  it("no trae degradados ni colores sueltos (las sombras aparte)", () => {
    expect(css.replace(/box-shadow:[^;]+;/g, "")).not.toMatch(/gradient\(|#[0-9a-f]{3,8}\b|rgba?\(/i);
  });

  it("usa los seis tamaños de letra; los 16 px, solo en los campos táctiles", () => {
    const tactil = css.match(/@media \(hover: none\) and \(pointer: coarse\)\s*\{[\s\S]*?\n\}/)?.[0] ?? "";
    for (const m of css.replace(tactil, "").matchAll(/font-size: ([\d.]+)px/g)) expect([13, 15, 17, 22, 28, 44]).toContain(Number(m[1]));
  });

  it("lo elegido no va en índigo relleno", () => {
    for (const m of css.matchAll(/([^{}]+)\{([^{}]*)\}/g)) if (/background: var\(--fill\)/.test(m[2]!)) expect(m[1]).not.toMatch(/aria-(current|pressed)|\.on\s*$/);
  });
});
