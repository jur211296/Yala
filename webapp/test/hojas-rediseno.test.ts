/**
 * Pieza 14 del rediseño (28-dic-2026): Nuevo registro, la búsqueda, Importar y los formularios. Sin degradados, seis tamaños
 * de letra, el índigo relleno solo en la acción y las hojas pintadas en `<body>`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const leer = (ruta: string) => readFileSync(new URL(`../src/client/${ruta}`, import.meta.url), "utf8");
const limpio = (ruta: string) => leer(ruta).replace(/\/\*[\s\S]*?\*\//g, "");
const HOJAS = ["app/apuntar/apuntar.css", "app/formulario.css", "app/importar.css"];

describe("las hojas de la pieza 14", () => {
  it.each(HOJAS)("%s: sin degradados, rosa de adorno ni mayúsculas forzadas", (h) => {
    expect(limpio(h)).not.toMatch(/gradient\(|var\(--(pink|rosa|round)\)|uppercase/);
  });

  it.each(HOJAS)("%s: seis tamaños de letra", (h) => {
    const px = [...limpio(h).matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)].map((m) => Number(m[1]));
    expect(px.filter((n) => ![13, 15, 17, 22, 28, 44].includes(n))).toEqual([]);
  });

  it.each(HOJAS)("%s: lo elegido no lleva el índigo relleno", (h) => {
    for (const [, sel, cuerpo] of limpio(h).matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
      if (/background: var\(--(fill|acc)\)/.test(cuerpo!)) expect(sel).not.toMatch(/aria-(current|selected|pressed|checked)|\.on\b/);
    }
  });

  it.each(HOJAS)("%s: `inherit` no va dentro del atajo `font` (el navegador tira la línea)", (h) => {
    expect(limpio(h)).not.toMatch(/font:[^;]*\dpx[^;]*inherit/);
  });
});

describe("la hoja común", () => {
  const hoja = leer("app/Hoja.tsx");
  it("se pinta en <body> y se lleva el ojo que tapa los montos", () => {
    expect(hoja).toMatch(/createPortal\(hoja, pagina\)/);
    expect(hoja).toMatch(/querySelector\("\.app\.hideamt"\)/);
  });
});

describe("la búsqueda", () => {
  const busqueda = leer("app/Busqueda.tsx");
  it("se puede cerrar sin teclado y, sin resultados, lo dice la Gota", () => {
    expect(busqueda).toMatch(/className="ib" type="button" onClick=\{onClose\}/);
    expect(busqueda).toContain('<Gota estado="ayuda" lado={64} mov="gesto" sitio="vacios" />');
  });
});
