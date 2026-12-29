/**
 * Pieza 13 del rediseño (28-dic-2026): Yala IA, la entrada, Cuentas y Ajustes. Sin degradados, seis tamaños de letra, el
 * índigo relleno solo en la acción y el interruptor de la Gota en su sitio. La entrada tiene su prueba en `lote6.test.ts`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const leer = (ruta: string) => readFileSync(new URL(`../src/client/${ruta}`, import.meta.url), "utf8");
const HOJAS = ["app/chat-ia.css", "app/cuentas.css", "app/ajustes/ajustes.css"];
const limpio = (ruta: string) => leer(ruta).replace(/\/\*[\s\S]*?\*\//g, "");

describe("las hojas de la pieza 13", () => {
  it.each(HOJAS)("%s: sin degradados ni rosa de adorno", (h) => {
    expect(limpio(h)).not.toMatch(/gradient\(|var\(--(pink|rosa|round)\)/);
  });

  it.each(HOJAS)("%s: seis tamaños de letra", (h) => {
    const px = [...limpio(h).matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)].map((m) => Number(m[1]));
    expect(px.filter((n) => ![13, 15, 17, 22, 28, 44].includes(n))).toEqual([]);
  });

  it.each(HOJAS)("%s: lo elegido no lleva el índigo relleno", (h) => {
    for (const [, sel, cuerpo] of limpio(h).matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
      if (/background: var\(--fill\)/.test(cuerpo!)) expect(sel).not.toMatch(/aria-(current|selected|pressed)/);
    }
  });
});

describe("Yala IA", () => {
  const chat = leer("app/ChatIA.tsx");
  it("la Gota saluda, acompaña cada respuesta quieta, piensa y avisa si no pudo", () => {
    for (const g of ['lado={96} mov="saluda" amplia', 'lado={36} mov="quieta"', 'estado="pensando" lado={44} mov="gesto"', 'estado="iaNoPudo" lado={44} mov="gesto"']) expect(chat).toContain(`<Gota ${g} />`);
  });
});

describe("Ajustes", () => {
  const ajustes = leer("app/Configurar.tsx");
  it("conserva el interruptor de la Gota", () => {
    expect(ajustes).toMatch(/role="switch" checked=\{conGota\} onChange=\{\(e\) => guardarGotaVisible\(e\.target\.checked\)\}/);
  });
});
