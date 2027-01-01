/** YAL-930: lo que los formularios mandan y recuerdan de la devolución, y lo que se ve de ella. */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import type { Categoria } from "../../src/client/app/api";
import { previaDe } from "../../src/client/app/apuntar/gastosParaElegir";
import type { Borrador } from "../../src/worker/lecturas/bandeja";
import type { GastoParaElegir } from "../../src/worker/lecturas/elegirGasto";

// Lo que usa el navegador se carga aparte: estas pruebas se tipan sin DOM.
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const { guardarAMedias, leerAMedias, tieneContenido } = await cargar("apuntar/borradorLocal.ts");
const { BotonDevolucion, subDeReembolsos, TarjetaDevolucion } = await cargar("apuntar/ElegirGasto.tsx");
const { devolucionDe } = await cargar("BandejaDetalle.tsx");

const HOY = "2027-01-15";
const GASTO = "dddddddd-0000-4000-8929-000000000001";
const YAPE = { sync_id: "y", amount: 25, account_ref: "BCP-1", subcategory_ref: null, dia: "2027-01-14", note: "YAPE Beto", tag_refs: [] } as unknown as Borrador;

describe("aprobar un pendiente como devolución", () => {
  it("manda el gasto en vez de la categoría", () => {
    expect(devolucionDe(YAPE, undefined, GASTO, HOY)).toEqual({ tipo: "ingreso", importe: 25, cuenta: "bcp-1", devolucion_de: GASTO, idioma: "es", fecha: "2027-01-14" });
    expect(devolucionDe(YAPE, { importe: "30", nota: "Beto" }, GASTO, HOY)).toMatchObject({ importe: 30, nota: "Beto" });
  });
  it("sin cuenta, sin monto o como gasto no se puede", () => {
    for (const ed of [{ cuenta: "" }, { importe: "" }, { tipo: "gasto" as const }]) expect(devolucionDe(YAPE, ed, GASTO, HOY)).toBeNull();
  });
});

describe("el registro a medias", () => {
  const r = { tipo: "ingreso", importe: "", descripcion: "", subcategoria: "", cuenta: "", destino: "", fecha: HOY, divisa: null, etiquetas: [], necesidad: null, parte: null };
  const almacen = () => {
    const m = new Map<string, string>();
    return { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  };
  it("recuerda el gasto elegido, y uno de antes sigue valiendo", () => {
    expect([tieneContenido(r), tieneContenido({ ...r, devolucion: GASTO })]).toEqual([false, true]);
    const a = almacen();
    guardarAMedias(a, "ana", { ...r, devolucion: GASTO });
    expect(leerAMedias(a, "ana")?.devolucion).toBe(GASTO);
    guardarAMedias(a, "ana", { ...r, importe: "30" });
    expect(leerAMedias(a, "ana")).toMatchObject({ importe: "30" });
  });
});

describe("lo que se ve", () => {
  const gasto = { id: GASTO, nota: "Cena con amigos", fecha: "2026-10-17", cuenta: "Visa", importe: -100, divisa: "PEN", icono: null, color: null } as GastoParaElegir;
  const tarjeta = (esta: number | null) => renderToStaticMarkup(createElement(TarjetaDevolucion, { gasto, previa: esta === null ? null : previaDe(70, 0, esta), onCambiar: () => undefined, onQuitar: () => undefined })).replace(/\u00a0/g, " ");
  it("el botón", () => {
    expect(renderToStaticMarkup(createElement(BotonDevolucion, { onClick: () => undefined }))).toContain("Devolución de un gasto registrado");
  });
  it("el gasto elegido, cómo queda tu parte y el aviso solo si es de más", () => {
    expect(tarjeta(30)).toContain("Devolución de gasto • Cena con amigos");
    expect(tarjeta(30)).toContain("Tu parte pasa de S/ 70.00 a S/ 40.00");
    expect(tarjeta(30)).not.toContain("dev-demas");
    expect(tarjeta(90)).toContain("Son S/ 20.00 más de lo que pagaste");
    expect(tarjeta(null)).not.toContain("Tu parte");
  });
  it("al quitar el gasto de una guardada vuelve a «Reembolsos», si la tiene", () => {
    const cat = (es_ingreso: boolean, nombre: string) => [{ es_ingreso, subcategorias: [{ id: "s", nombre, oculta: false }] }] as unknown as Categoria[];
    expect([subDeReembolsos(cat(true, "Refunds")), subDeReembolsos(cat(false, "Refunds")), subDeReembolsos(cat(true, "Otros"))]).toEqual(["s", null, null]);
  });
});
