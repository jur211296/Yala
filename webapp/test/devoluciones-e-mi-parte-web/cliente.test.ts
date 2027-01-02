/** YAL-931 en la página: la fila, el detalle, el menú, la pregunta al eliminar y el archivo. */
import { createElement, type ReactElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import type { Movimiento } from "../../src/client/app/api";
import { cabeceras, columnasQueSeOfrecen } from "../../src/client/app/csv";
import { sugerirColumnas } from "../../src/client/app/importarArchivo";
import { gastadoDelDia, lineasDeFila, muestraNecesidad, tonoDeFila } from "../../src/client/app/registro";
import { accionesDe } from "../../src/client/app/registros/acciones";

/** Los `.tsx` se importan por dirección: las pruebas compilan con los tipos del Worker, sin JSX. */
const cargar = async (f: string) => (await import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href)) as Record<string, any>;
const { DetalleRegistro, FilaRegistro } = await cargar("FilaRegistro.tsx");
const { CuerpoDeBorrado, mensajeDeSueltas, parteDeLaBarra, TarjetaDelGasto, TarjetaMiParte } = await cargar("registros/MiParteGasto.tsx");
const h = createElement as (tipo: any, props: object) => ReactElement;

const base = {
  fecha: "2027-01-10", divisa: "PEN", tipo: "gasto", categoria: "Comida", subcategoria: "Restaurantes", cuenta: "BCP", cuenta_id: "bcp", etiquetas: [], gasto_de_grupo: false, icono: null, color: null, necesidad: "esencial",
};
const m = (o: object) => ({ ...base, ...o }) as unknown as Movimiento;
const CENA = m({ id: "cena", importe: -100, importe_en_divisa_preferida: -100, nota: "Cena con amigos", mi_parte: { importe: 15, aprox: false } });
const ANA = m({ id: "ana", importe: 30, importe_en_divisa_preferida: 30, nota: "Ana", devolucion: { gasto: "cena", nombre: "Cena con amigos" } });
const CAFE = m({ id: "cafe", importe: -12, importe_en_divisa_preferida: -12, nota: "Café" });
const plano = (x: ReactElement) => renderToStaticMarkup(x).replace(/<[^>]+>/g, " ").replace(/\s+/g, " ");
const nada = () => undefined;

describe("la fila", () => {
  it("la devolución dice su gasto, entra en verde y no lleva necesidad", () => {
    expect(lineasDeFila(ANA)).toMatchObject({ debajo: "Devolución de gasto • Cena con amigos" });
    expect([tonoDeFila(ANA), tonoDeFila(CENA), muestraNecesidad(ANA)]).toEqual([" in", "", false]);
  });
  it.each([true, false])("el gasto enseña «Mi parte» en lugar de la necesidad (ancha: %s)", (ancha) => {
    const html = plano(h(FilaRegistro, { m: CENA, ancha, onOpen: nada }));
    expect(html).toContain("Mi parte S/ 15.00");
    expect(html).not.toContain("Esencial");
    expect(plano(h(FilaRegistro, { m: CAFE, ancha, onOpen: nada }))).not.toContain("Mi parte");
  });
  it("el total del día no cuenta la devolución ni inventa la parte", () => {
    expect(gastadoDelDia([ANA, CAFE])).toBe(gastadoDelDia([CAFE]));
    expect(gastadoDelDia([CENA, CAFE])).toBeNull();
  });
  it("el ojo tapa la cifra de la píldora", () => {
    expect(renderToStaticMarkup(h(FilaRegistro, { m: CENA, onOpen: nada }))).toMatch(/class="amt-s">S\/\s15\.00/);
  });
});

describe("el detalle", () => {
  const u = { total: 100, devuelto: 85, devuelto_aprox: false, mi_parte: 15, mi_parte_aprox: false, de_mas: 0, de_mas_aprox: false, devoluciones: [1, 2, 3].map((n) => ({ id: `${n}`, nombre: "x", fecha: null, cuenta: null, importe: 1, aprox: false, original: null })) };
  it("total, devuelto y lo que te queda", () => {
    const html = plano(h(TarjetaMiParte, { m: CENA, u, onVer: nada }));
    for (const x of ["S/ 15.00", "S/ 100.00", "S/ 85.00", "3 devoluciones", "Restaurantes (enero de 2027)"]) expect(html).toContain(x);
    expect(parteDeLaBarra(u)).toBe(0.15);
    expect(parteDeLaBarra({ total: 50, mi_parte: -10 })).toBe(0);
  });
  it("lo devuelto de más se avisa", () => {
    expect(plano(h(TarjetaMiParte, { m: CENA, u: { ...u, mi_parte: -10, de_mas: 10 }, onVer: nada }))).toContain("S/ 10.00");
  });
  it("la devolución: su tipo, su gasto y quitarla; sin permiso de escribir, no se ofrece", () => {
    expect(plano(h(DetalleRegistro, { m: ANA }))).toMatch(/Tipo\s+Devolución.*Devolución de gasto/);
    expect(plano(h(TarjetaDelGasto, { m: ANA, fecha: "2027-01-10", onAbrir: nada, onQuitada: nada }))).toMatch(/Cena con amigos.*Quitar de este gasto/);
    expect(plano(h(TarjetaDelGasto, { m: ANA, fecha: null }))).not.toContain("Quitar");
  });
});

const extra = { edicion: { clase: "todo", receta: false }, pago_planificado: null } as unknown as Parameters<typeof accionesDe>[1];
it("una devolución no se repite ni cambia de categoría desde el menú", () => {
  expect(accionesDe(ANA, extra)).toMatchObject({ editar: true, recurrente: false, categoria: false, eliminar: "si" });
  expect(accionesDe(CENA, extra)).toMatchObject({ recurrente: true, categoria: true });
});

describe("al eliminar", () => {
  const s = { ids: ["a", "b", "c"], reembolsos: "Reembolsos" };
  const pregunta = (sueltas: object | string | null, enLote = false) => plano(h(CuerpoDeBorrado, { mensaje: "x", sueltas, enLote, onBorrar: nada, onCerrar: nada }));
  it("con devoluciones sueltas se elige qué hacer; sin ellas, un solo botón", () => {
    expect(pregunta(s)).toMatch(/Tiene 3 devoluciones.*«Reembolsos».*Eliminar solo el gasto.*Eliminar también las devoluciones/);
    expect(pregunta(s, true)).toContain("Eliminar solo lo elegido");
    expect(pregunta(null)).not.toContain("devoluciones");
  });
  it("si no se pudo comprobar, no deja eliminar a ciegas", () => {
    expect(pregunta("fallo")).not.toContain("Eliminar");
  });
  it("sin la subcategoría «Reembolsos», no la nombra", () => {
    expect(mensajeDeSueltas({ ...s, reembolsos: null }, false)).not.toContain("Reembolsos");
  });
});

it("el archivo lleva refund_id al final", () => {
  expect(columnasQueSeOfrecen(true).at(-1)).toBe("refund_id");
});

it("al importar ese archivo, `refund_id` no se toma por otra columna", () => {
  const sin = sugerirColumnas(cabeceras(columnasQueSeOfrecen(true).filter((c) => c !== "refund_id")));
  expect(sugerirColumnas(cabeceras(columnasQueSeOfrecen(true)))).toEqual(sin);
});
