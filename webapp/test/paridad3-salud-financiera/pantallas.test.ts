/** Lo que se toca en la hoja de salud y a dónde lleva (PANEL-27), y el aviso de los registros sin cuenta (YAL-893). */
import { createElement, type ComponentType } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import type { RegistrosSinCuenta } from "../../src/client/app/api";
import type { PresupuestoDeLaHoja, SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import type { Mejoras } from "../../src/worker/lecturas/saludMejorasTipos";

vi.setConfig({ testTimeout: 30_000 });
// La navegación lee `window` al usarse; aquí solo se pinta.
vi.stubGlobal("location", { pathname: "/", search: "" });
vi.stubGlobal("history", { state: null, pushState: () => undefined, replaceState: () => undefined, back: () => undefined });
vi.stubGlobal("addEventListener", () => undefined);

const cargar = <T>(f: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href) as Promise<T>;
const pintar = <P extends object>(c: ComponentType<P>, p: P) => renderToStaticMarkup(createElement(c, p)).replace(/\u00a0/g, " ");
const enlaces = (html: string) => [...html.matchAll(/href="([^"]+)"/g)].map((m) => m[1]!.replace(/&amp;/g, "&"));
const sinEtiquetas = (html: string) => html.replace(/<[^>]+>/g, "");

interface Hoja {
  Compromisos: ComponentType<{ s: SaludFinanciera }>;
  MejorasDePresupuesto: ComponentType<{ m: Mejoras["presupuesto"]; hoy: string; onAjustar: () => void }>;
  ConMontos: ComponentType<{ texto: string; montos: readonly string[] }>;
  consultaDeMejoras: (s: Pick<SaludFinanciera, "hoja">) => string | null;
  periodoDelPresupuesto: (p: { desde: string; hasta: string }, hoy: string) => unknown;
}
const HOY = "2026-12-15";
const pago = (id: string, nombre: string, dia: string, importe: number) => ({ id, nombre, dia, importe, divisa: "PEN" });
const pres = (id: string, gastado: number, limite: number): PresupuestoDeLaHoja => ({ id, nombre: id, gastado, limite, divisa: "PEN", hasta: "2026-12-31", dias_restantes: 17, aproximado: false });
const salud = (compromisos: object = {}, presupuestos: PresupuestoDeLaHoja[] = []) =>
  ({
    hoy: HOY, divisa: "PEN", solo_gastos: false,
    hoja: { presupuestos, compromisos: { hay_pagos: true, pendiente: 0, fechas_pendientes: 0, fin_de_mes: "2026-12-31", saldo: 1000, diferencia_futura: 0, vencidos: [], proximo: null, pagos: [], despues: null, ingresos: [], en_negativo: [], ...compromisos } },
  }) as unknown as SaludFinanciera;

describe("PANEL-27 · te pasaste en Comida", () => {
  const m: NonNullable<Mejoras["presupuesto"]> = { id: "p1", nombre: "Comida", divisa: "PEN", desde: "2026-12-01", hasta: "2026-12-31", propuesta: { veces: 3, periodos: 4, promedio: 520, limite: 550 }, recortes: [{ nombre: "Cenas", importe: 450, id: "cenas" }, { nombre: null, importe: 90, id: null }] };
  it("ofrece «Ajustar límite» y «Ver en Registros», con lo que más pesa puesto", async () => {
    const { MejorasDePresupuesto } = await cargar<Hoja>("SaludFinanciera.tsx");
    const html = pintar(MejorasDePresupuesto, { m, hoy: HOY, onAjustar: () => undefined });
    expect(sinEtiquetas(html)).toContain("Comida se pasó en 3 de los últimos 4 períodos, en promedio S/ 520.00. Si ese es tu gasto normal, un límite de S/ 550.00 te avisa a tiempo.Ajustar límite");
    expect(sinEtiquetas(html)).toContain("Este período, dentro de Comida: Cenas S/ 450.00 y Sin categoría S/ 90.00.Ver en Registros");
    expect(enlaces(html)).toEqual(["/registros?categoria=cenas"]);
  });
  it("sin propuesta, solo recortar; y sin categoría no se filtra", async () => {
    const { MejorasDePresupuesto } = await cargar<Hoja>("SaludFinanciera.tsx");
    const html = pintar(MejorasDePresupuesto, { m: { ...m, propuesta: null, recortes: [m.recortes[1]!] }, hoy: HOY, onAjustar: () => undefined });
    expect(html).not.toContain("Ajustar límite");
    expect(enlaces(html)).toEqual(["/registros"]);
  });
  it("Registros abre en el período del presupuesto", async () => {
    const { periodoDelPresupuesto: p } = await cargar<Hoja>("SaludFinanciera.tsx");
    expect(p({ desde: "2026-12-01", hasta: "2026-12-31" }, HOY)).toEqual({ tipo: "mes" });
    expect(p({ desde: "2026-01-01", hasta: "2026-12-31" }, HOY)).toEqual({ tipo: "anio" });
    expect(p({ desde: "2026-12-14", hasta: "2026-12-20" }, HOY)).toEqual({ tipo: "rango", desde: "2026-12-14", hasta: "2026-12-20" });
  });
  it("pide solo las sugerencias que aplican: las del que peor va", async () => {
    const { consultaDeMejoras: q } = await cargar<Hoja>("SaludFinanciera.tsx");
    expect(q(salud({}, [pres("a", 700, 500), pres("b", 510, 500)]))).toBe("/api/salud-financiera/mejoras?presupuesto=a");
    expect(q(salud({}, [pres("a", 100, 500)]))).toBeNull();
    expect(q(salud({ hay_pagos: false }))).toBe("/api/salud-financiera/mejoras?empezar=1&repetidos=1");
  });
});

describe("PANEL-27 y PANEL-28 · compromisos", () => {
  const pagos = [pago("i", "Internet", "2026-12-14", 129), pago("g", "Gimnasio", "2026-12-16", 1500)];
  it("cada pago abre el suyo; el vencido, primero; y la cuenta en negativo, su ficha", async () => {
    const { Compromisos } = await cargar<Hoja>("SaludFinanciera.tsx");
    const html = pintar(Compromisos, { s: salud({ pendiente: 1629, fechas_pendientes: 2, pagos, vencidos: [pagos[0]], ingresos: [pago("s", "Sueldo", "2026-12-30", 3000), pago("x", "Renta", "2026-12-31", 10)], en_negativo: [{ id: "yape", nombre: "Yape" }] }) });
    expect(enlaces(html)).toEqual(["/pagos/i", "/cuentas/yape", "/pagos/i", "/pagos/g", "/pagos"]);
    const texto = sinEtiquetas(html);
    expect(texto).toContain("Internet venció ayer.");
    expect(texto).toContain("Podrías mover algún pago a enero");
    expect(texto).toContain("Te faltarían S/ 629.00 para cubrirlo todo.");
    expect(texto).toContain("Además esperas S/ 3,000.00 de Sueldo el 30 dic, y un ingreso más.");
    expect(texto).toMatch(/GimnasioMañana/);
    expect(texto).toContain("Revisar o mover pagos");
  });
  it("todo pagado: lo dice, con el siguiente, y no hay nada que mover", async () => {
    const { Compromisos } = await cargar<Hoja>("SaludFinanciera.tsx");
    const texto = sinEtiquetas(pintar(Compromisos, { s: salud({ despues: { nombre: "Luz", dia: "2027-01-08" } }) }));
    expect(texto).toBe("Ya pagaste todo lo planificado de diciembre.Tu próximo pago es Luz, el 8 ene.Ver tus pagos planificados");
  });
  it("el ojo tapa también los montos que van dentro de una frase", async () => {
    const { ConMontos } = await cargar<Hoja>("SaludFinanciera.tsx");
    expect(pintar(ConMontos, { texto: "Entró S/ 10 y salió S/ 100.", montos: ["S/ 10", "S/ 100"] })).toBe('Entró <span class="amt-s">S/ 10</span> y salió <span class="amt-s">S/ 100</span>.');
    expect(pintar(ConMontos, { texto: "Sin montos.", montos: [""] })).toBe("Sin montos.");
  });
});

describe("PANEL-34 · el aviso", () => {
  interface SinCuenta {
    Aviso: ComponentType<{ n: number }>;
    notasDe: (d: RegistrosSinCuenta["destinos"][number]) => string[];
  }
  it("sale con cuántos son y sin forma de cerrarlo", async () => {
    const { Aviso } = await cargar<SinCuenta>("SinCuenta.tsx");
    const html = pintar(Aviso, { n: 3 });
    expect(sinEtiquetas(html)).toBe("Registros sin cuenta 3Quedaron así al eliminar una cuenta y no suman en tu saldo ni en tus gastos.Elegir a qué cuenta pasan");
    expect(html.match(/<button/g)).toHaveLength(1);
  });
  it("antes de mover dice qué se convierte, qué pasa tal cual y qué se quita", async () => {
    const { notasDe } = await cargar<SinCuenta>("SinCuenta.tsx");
    const d = { id: "b", nombre: "BCP", divisa: "PEN", quedan: 3, convierte: 0, tal_cual: 0, quitadas: 0, faltan_tasas: false };
    expect(notasDe(d)).toEqual([]);
    expect(notasDe({ ...d, convierte: 1, tal_cual: 1, quitadas: 2 }).map((n) => n.slice(0, 31))).toEqual(["Los que estén en otra moneda pa", "Las transferencias en otra mone", "Las transferencias que quedaría"]);
  });
});
