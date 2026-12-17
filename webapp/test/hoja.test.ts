/**
 * La hoja común (`Hoja.tsx`): el tabulador da la vuelta dentro, y ninguna pantalla vuelve a hacerse la suya. El recorrido en
 * navegador (20 tabuladores, Esc, foco de vuelta, teclado del teléfono) va en el PR del lote 2 de la auditoría.
 */
import { readdirSync, readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const CARPETA = new URL("../src/client/app/", import.meta.url);

/** `Hoja.tsx` tiene JSX y esta suite se compila sin él: se carga por su dirección (como `Shell.tsx` en `arreglos.test.ts`). */
async function hoja() {
  return (await import(/* @vite-ignore */ new URL("Hoja.tsx", CARPETA).href)) as { siguienteFoco: (total: number, actual: number, haciaAtras: boolean) => number };
}

describe("el tabulador no sale de la hoja", () => {
  it("pasa por todos los controles y da la vuelta en los extremos", async () => {
    const { siguienteFoco } = await hoja();
    expect([0, 1, 2, 3].map((i) => siguienteFoco(4, i, false))).toEqual([1, 2, 3, 0]);
    expect([0, 1, 2, 3].map((i) => siguienteFoco(4, i, true))).toEqual([3, 0, 1, 2]);
    expect(siguienteFoco(1, 0, false)).toBe(0);
  });

  it("con el foco en la propia hoja entra por el primero o por el último", async () => {
    const { siguienteFoco } = await hoja();
    expect(siguienteFoco(4, -1, false)).toBe(0);
    expect(siguienteFoco(4, -1, true)).toBe(3);
  });
});

describe("todas las hojas son la misma", () => {
  const pantallas = readdirSync(CARPETA).filter((f) => f.endsWith(".tsx") && f !== "Hoja.tsx");

  it.each(pantallas)("%s no pinta su propio fondo ni escucha Esc por su cuenta", (f) => {
    const src = readFileSync(new URL(f, CARPETA), "utf8");
    expect(src).not.toMatch(/className="modal|role="dialog"|aria-modal/);
    expect(src).not.toMatch(/"Escape"/);
  });

  it("las cinco pantallas con hojas usan la común", () => {
    for (const f of ["Apuntar", "Bandeja", "Busqueda", "Grupos", "Registros"]) {
      expect(readFileSync(new URL(`${f}.tsx`, CARPETA), "utf8"), f).toMatch(/<Hoja\b/);
    }
  });
});
