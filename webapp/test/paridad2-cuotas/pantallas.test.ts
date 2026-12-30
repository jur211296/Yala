/** Lo que se ve de una venta: su fila, su detalle, el recordatorio y los textos (PAGO-09, 71, 72 y 73). */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { resumenDeVentas, type Venta, type VentaLeida } from "../../src/worker/lecturas/ventasCuotas";
import { TEXTOS_VENDER } from "../../src/client/i18n/areas/cuotas";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const HOY = "2027-01-15";
const diego = { grupo: "g-diego", nombre: "Diego", miNombre: "Ana" };
const compradores = new Map([[diego.grupo, diego]]);
const venta = (o: Partial<VentaLeida> = {}): Venta => {
  const v: VentaLeida = { id: "v", titulo: "iPhone 13", divisa: "PEN", total: 1800, cuotas: 6, primera: "2026-12-20", cobrado: 300, modo: "ingreso", persona: diego.grupo, cuenta: "BCP", cuenta_id: "c", subcategoria: null, vendida: "2026-12-15", ...o };
  const { por_cobrar, cobradas } = resumenDeVentas([v], HOY);
  return [...por_cobrar, ...cobradas][0]!;
};
const texto = (html: string) => html.replace(/<[^>]+>/g, "|").replace(/\|+/g, "|").replace(/[\u00a0\u202f]/g, " ");
const acciones = { cobrar: () => undefined, editar: () => undefined, borrar: () => undefined };

async function fila(v: Venta, c: typeof compradores | null = compradores): Promise<string> {
  const { FilaVenta } = await cargar("Ventas.tsx");
  return texto(renderToStaticMarkup(createElement(FilaVenta, { v, compradores: c, abierta: false, onOpen: () => undefined })));
}
async function detalle(v: Venta, c: typeof compradores | null = compradores): Promise<string> {
  const { DetalleVenta } = await cargar("Ventas.tsx");
  return texto(renderToStaticMarkup(createElement(DetalleVenta, { v, compradores: c, acciones })));
}

describe("la fila de una venta", () => {
  it("«iPhone 13 · Diego», «2 de 6» y «20 ene · faltan S/ 1,500.00», con lo de este mes", async () => {
    const f = await fila(venta());
    expect(f).toContain("iPhone 13 · Diego");
    expect(f).toContain("|2 de 6|");
    expect(f).toMatch(/20 ene\.? · faltan S\/ 1,500\.00/);
    expect(f).toContain("este mes");
  });

  it("si no te pagan este mes, no hay monto", async () => {
    const f = await fila(venta({ cobrado: 0, primera: "2027-03-01" }));
    expect(f).not.toContain("este mes");
    expect(f).not.toContain("+300");
    expect(f).toContain("|1 de 6|");
  });

  it("atrasada dice cuántos días y cuál; cobrada, el total", async () => {
    expect(await fila(venta({ cobrado: 0 }))).toMatch(/Atrasada · 26 días\|cuota 1 de 6/);
    expect(await fila(venta({ cobrado: 1800 }))).toMatch(/Cobrada\|S\/ 1,800\.00/);
  });
});

describe("el detalle", () => {
  it("da el nombre del comprador y ofrece cobrar, recordar, editar y borrar", async () => {
    const d = await detalle(venta());
    expect(d).toContain("Comprador|Diego");
    expect(d).not.toContain("Sin persona");
    for (const b of ["Cobré", "Una parte", "Recordarle", "Editar", "Borrar venta"]) expect(d).toContain(b);
  });

  it("una cuota a medias dice «150.00 de 300.00»", async () => {
    expect(await detalle(venta({ cobrado: 450 }))).toContain("150.00 de 300.00");
  });

  it("sin comprador ofrece enlazarlo y no recordarle; si los nombres no llegaron, no dice que no lo tiene", async () => {
    const sin = await detalle(venta({ persona: null }));
    expect(sin).toMatch(/Sin persona ·.*Enlazar/);
    expect(sin).not.toContain("Recordarle");
    const d = await detalle(venta(), null);
    expect(d).toContain("Comprador|—");
    expect(d).not.toContain("Sin persona");
  });

  it("cobrada entera ya no se cobra", async () => {
    const d = await detalle(venta({ cobrado: 1800 }));
    expect(d).toContain("Cobraste todo");
    expect(d).not.toContain("Cobré");
    expect(d).toContain("Borrar venta");
  });
});

describe("recordarle", () => {
  it("dice quién vendió, la cuota que toca y lo que falta", async () => {
    const { textoRecordatorio } = await cargar("Ventas.tsx");
    const dice = (v: Venta, c?: typeof diego) => textoRecordatorio(v, c)?.replace(/[\u00a0\u202f]/g, " ") ?? null;
    expect(dice(venta({ cobrado: 450 }), diego)).toBe("Ana te vendió iPhone 13 · Cuota 2 de 6: S/ 150.00 · faltan S/ 1,350.00");
    expect([dice(venta()), dice(venta(), { ...diego, miNombre: "" }), dice(venta({ cobrado: 1800 }), diego)]).toEqual([null, null, null]);
  });
});

describe("los textos", () => {
  it("los 16 idiomas llevan todos los datos del recordatorio y del resumen", () => {
    for (const [idioma, x] of Object.entries(TEXTOS_VENDER)) {
      const r = x.recordatorio("YO", "COSA", 2, 6, "MONTO", "FALTA");
      for (const dato of ["YO", "COSA", "2", "6", "MONTO", "FALTA"]) expect(r, idioma).toContain(dato);
      const s = x.resumen(6, "MONTO", "FECHA");
      for (const dato of ["6", "MONTO", "FECHA"]) expect(s, idioma).toContain(dato);
      expect(JSON.stringify(x), idioma).not.toMatch(/%\d?\$?[@d]/);
    }
  });
});
