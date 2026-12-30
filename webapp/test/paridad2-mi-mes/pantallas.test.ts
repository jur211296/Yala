/** Lo que las pantallas dicen y mandan de «Mi mes» (EST-05). */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { fijarPreferencias, periodoInicial, periodosPorDefecto, textoDePreferencia, urlDePresupuestos } from "../../src/client/app/preferencias";
import { leerDireccion } from "../../src/client/app/navegacion";
import type { Calendario, Periodo } from "../../src/worker/lecturas/periodos";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const cal = (diaDeCobro: number | null): Calendario => ({ hoy: "2026-12-29", primerDia: 2, diaDeCobro });
/** Los espacios finos que `Intl` pone alrededor del guion, como espacios. */
const llano = (s: string) => s.replace(/[\u2009\u202f\u00a0]/g, " ");

beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
});
beforeEach(() => fijarPreferencias({ diaDeCobro: 25 }));
afterEach(() => fijarPreferencias(null));

describe("cómo se nombra", () => {
  it("con las fechas del ciclo entero, sin año aunque cruce de uno a otro", async () => {
    const { fechasDelCiclo } = await cargar("MiMes.tsx");
    const { nombrePeriodo } = await cargar("RegistrosFiltros.tsx");
    expect(llano(fechasDelCiclo({ desde: "2026-12-25", hasta: "2027-01-24" }))).toBe("25 dic – 24 ene");
    expect(llano(nombrePeriodo({ tipo: "cobro" }, cal(25)))).toBe("Mi mes · 25 dic – 24 ene");
    expect(llano(nombrePeriodo({ tipo: "cobro_pasado" }, cal(25)))).toBe("Mi mes pasado · 25 nov – 24 dic");
    expect(nombrePeriodo({ tipo: "cobro" }, cal(null))).toBe("Mi mes");
  });

  it("el selector ofrece los dos y el día; sin día, dice qué es y no ofrece el pasado", async () => {
    const { SelectorPeriodo } = await cargar("RegistrosFiltros.tsx");
    const pintar = (periodo: Periodo) => llano(renderToStaticMarkup(createElement(SelectorPeriodo, { periodo, cal: cal(null), onChange: () => undefined })));
    const con = pintar({ tipo: "mes" });
    expect(con).toContain("Mi mes · 25 dic – 24 ene");
    expect(con).toContain("Mi mes pasado");
    expect(con).toContain("Día en que te pagan: 25");
    // Elegido, el nombre a secas en el menú y sus fechas al lado.
    const puesto = pintar({ tipo: "cobro" });
    expect(puesto).toContain('selected="">Mi mes</option>');
    expect(puesto).toContain('<span class="per-dias">25 dic – 24 ene</span>');
    fijarPreferencias(null);
    const sin = pintar({ tipo: "mes" });
    expect(sin).toContain("Mi mes · Empieza el día que te pagan");
    expect(sin).not.toContain("Mi mes pasado");
    expect(sin).not.toContain("Día en que te pagan");
  });

  it("un presupuesto por «Mi mes»: sus fechas, con el año si está lejos", async () => {
    const { nombreDelCiclo } = await cargar("PresupuestoDetalle.tsx");
    expect(llano(nombreDelCiclo({ desde: "2026-12-25", hasta: "2027-01-24" }, 0, "2026-12-29"))).toBe("25 dic – 24 ene");
    expect(llano(nombreDelCiclo({ desde: "2025-12-25", hasta: "2026-01-24" }, -12, "2026-12-29"))).toMatch(/^25 dic\.? 2025 – 24 ene\.? 2026$/);
  });
});

describe("lo que se manda al guardar", () => {
  it("«Mi mes» predeterminado escribe también el parecido que lee una versión vieja", () => {
    expect(textoDePreferencia("periodo", "cobro")).toEqual({ "cicloDeCobro.periodoPredeterminado": "payCycle", defaultPeriod: "thisMonth" });
    expect(textoDePreferencia("periodo", "cobro_pasado")).toEqual({ "cicloDeCobro.periodoPredeterminado": "lastPayCycle", defaultPeriod: "lastMonth" });
  });
  it("al elegir otro se quita el ciclo guardado, y sin ninguno no se toca su clave", () => {
    expect(textoDePreferencia("periodo", "mes")).toEqual({ defaultPeriod: "thisMonth" });
    fijarPreferencias({ diaDeCobro: 25, periodo: "cobro", cicloGuardado: true });
    expect(textoDePreferencia("periodo", "mes")).toEqual({ defaultPeriod: "thisMonth", "cicloDeCobro.periodoPredeterminado": "" });
  });
  it("el día y Presupuestos", () => {
    expect(textoDePreferencia("diaDeCobro", 25)).toEqual({ "cicloDeCobro.dia": "25" });
    expect([0, 32, 2.5, "25"].map((v) => textoDePreferencia("diaDeCobro", v))).toEqual([null, null, null, null]);
    expect(textoDePreferencia("presupuestosPorCobro", true)).toEqual({ "cicloDeCobro.presupuestos": "true" });
  });
  it("la web abre en «Mi mes» si es el predeterminado, y Ajustes lo ofrece detrás de «Mes pasado»", () => {
    fijarPreferencias({ diaDeCobro: 25, periodo: "cobro" });
    expect(periodoInicial()).toEqual({ tipo: "cobro" });
    expect(periodosPorDefecto()).toEqual(["semana", "7dias", "30dias", "mes", "pasado", "cobro", "cobro_pasado", "anio", "anio_pasado", "todo"]);
    fijarPreferencias(null);
    expect(periodosPorDefecto()).not.toContain("cobro_pasado");
  });
});

describe("Presupuestos se abre en el mes de la cifra que lleva a él", () => {
  it("la dirección solo lo dice si no es lo elegido ahí", () => {
    expect([urlDePresupuestos(), urlDePresupuestos({ id: "a", porCobro: true })]).toEqual(["/presupuestos", "/presupuestos/a?mensual=cobro"]);
    fijarPreferencias({ diaDeCobro: 25, presupuestosPorCobro: true });
    expect([urlDePresupuestos(), urlDePresupuestos({ id: "a", porCobro: true })]).toEqual(["/presupuestos?mensual=calendario", "/presupuestos/a"]);
    expect(leerDireccion("/presupuestos?mensual=calendario", "panel").q).toEqual({ mensual: "calendario" });
    fijarPreferencias(null);
    expect(urlDePresupuestos({ porCobro: true })).toBe("/presupuestos");
  });
});
