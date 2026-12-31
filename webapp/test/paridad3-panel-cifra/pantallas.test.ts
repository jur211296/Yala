/** Lo que se ve de la cifra grande y de las tarjetas del Panel (YAL-881): lo que decide la página, con los ejemplos de los tickets. */
import { readFileSync } from "node:fs";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { lineaChica, nombreDeCifra, pintada, quedaDe, rotuloDeCifra } from "../../src/client/app/cifraLogica";
import type { Reparto, Trozo } from "../../src/client/app/estadisticas/tipos";
import { destinoCompartido } from "../../src/client/app/filtrosCompartidos";
import { cambiosDelPanel, distribucionDe, distribucionDelIPhone, edicionDelPanel, fijarPreferencias, prefs, tarjetasDeDistribucion, type EdicionPanel } from "../../src/client/app/preferencias";
import { CIFRAS, leerPreferencias, preferenciaValida, WIDGETS_DISTRIBUCION, type Preferencias } from "../../src/worker/lecturas/preferencias";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const fuente = (f: string) => readFileSync(new URL(`../../../${f}`, import.meta.url), "utf8");
vi.setConfig({ testTimeout: 30_000 });
const leidas = (o: Record<string, string>): Preferencias => leerPreferencias(Object.entries(o).map(([key, value]) => ({ key, value })));
afterEach(() => fijarPreferencias(null));

describe("PANEL-14 · cómo se llama y qué se pinta", () => {
  it("las tres de la app, con su nombre guardado", () => {
    const swift = fuente("Yala/App/Logic/CifraGrande/CifraGrandeLogic.swift");
    expect([...swift.slice(0, swift.indexOf("deFabrica")).matchAll(/^    case (\w+)$/gm)].map((m) => m[1])).toEqual([...CIFRAS]);
  });
  it("«Te queda» nombra su período; el saldo y el dinero dicen «al cierre» si terminó, salvo en el Panel", () => {
    const de = (periodo: "mes" | "pasado" | "rango" | "semana" | "anio" | "anio_pasado", cerrado = false) => nombreDeCifra("queda", { periodo, cerrado });
    expect([de("semana"), de("mes"), de("anio"), de("pasado", true), de("anio_pasado", true)]).toEqual(["Te queda esta semana", "Te queda este mes", "Te queda este año", "Te quedó el mes pasado", "Te quedó el año pasado"]);
    expect([de("rango"), de("rango", true)]).toEqual(["Te queda", "Te quedó"]);
    expect([nombreDeCifra("saldo", { cerrado: false }), nombreDeCifra("saldo", { cerrado: true }), nombreDeCifra("saldo", { cerrado: true, enElPanel: true })]).toEqual(["Tu saldo hoy", "Tu saldo al cierre", "Tu saldo hoy"]);
    expect(nombreDeCifra("dinero", { cerrado: true })).toBe("Tu dinero al cierre");
  });
  it("si gastaste más de lo que entró, «Te pasaste por» y la cifra sin signo; medio céntimo es cero", () => {
    const f = quedaDe(-250, true);
    expect(rotuloDeCifra("queda", f.importe, { periodo: "mes", cerrado: false })).toBe("Te pasaste por");
    expect(pintada("queda", f)).toEqual({ importe: 250, aproximado: true });
    expect(quedaDe(100.3 - (50.1 + 50.2), false).importe).toBe(0);
    // Un saldo negativo sí lleva su signo.
    expect(pintada("saldo", { importe: -40, aproximado: false }).importe).toBe(-40);
  });
  it("debajo va la otra cifra de hoy, y el saldo nunca desaparece", () => {
    const [saldo, dinero] = [{ importe: 1700, aproximado: false }, { importe: 2200, aproximado: false }];
    expect(lineaChica("saldo", saldo, dinero)).toEqual({ nombre: "Tu dinero hoy", figura: dinero });
    expect(lineaChica("saldo", saldo, null)).toBeNull();
    expect(lineaChica("dinero", saldo, dinero)).toEqual({ nombre: "Tu saldo hoy", figura: saldo });
    expect(lineaChica("dinero", saldo, null)).toBeNull();
    expect(lineaChica("queda", saldo, null)).toEqual({ nombre: "Tu saldo hoy", figura: saldo });
  });
  it("elegirla se ve al momento; si no se guardó, vuelve la de antes y se dice", async () => {
    const { elegirCifra } = (await cargar("CifraGrande.tsx")) as { elegirCifra: (c: string) => Promise<string | null> };
    const guardado: unknown[] = [];
    let falla = false;
    vi.stubGlobal("fetch", async (u: string, i?: RequestInit) => {
      if (!String(u).includes("guardar")) return Response.json(leidas({ "cifraGrande.elegida": "queda" }));
      guardado.push(JSON.parse(String(i?.body)));
      return falla ? Response.json({ guardadas: [], aplicadas: [], sin_guardar: ["cifraGrande.elegida"] }) : Response.json({ guardadas: ["cifraGrande.elegida"], aplicadas: [] });
    });
    try {
      const espera = elegirCifra("queda");
      expect(prefs().cifra).toBe("queda");
      expect(await espera).toBeNull();
      expect(guardado).toEqual([{ prefs: { "cifraGrande.elegida": "queda" } }]);
      falla = true;
      expect(await elegirCifra("dinero")).toContain("todavía no está activado");
      expect(prefs().cifra).toBe("queda");
      await elegirCifra("queda");
      expect(guardado).toHaveLength(2);
    } finally {
      vi.unstubAllGlobals();
    }
  });
});

describe("PANEL-19 · las tarjetas de Distribución en «Configurar Panel»", () => {
  const con = (e: EdicionPanel, id: string, visible: boolean): EdicionPanel => ({ ...e, distribucion: e.distribucion.map((x) => (x.id === id ? { ...x, visible } : x)) });
  /** Como nace la app: las listas y las etiquetas, apagadas. */
  const DE_FABRICA = { panelSectionsHidden: "tools", panelDistribucionOrder: WIDGETS_DISTRIBUCION.join(","), panelDistribucionHidden: "categorias_principales,subcategorias_principales" };

  it("los nombres son los del iPhone, en su orden de fábrica", () => {
    const swift = fuente("Yala/App/Models/PanelDefaults.swift");
    const orden = [...swift.slice(swift.indexOf("case .distribucion:")).match(/order: \[([^\]]+)\]/)![1]!.matchAll(/\.(\w+)/g)].map((m) => m[1]!);
    expect(leidas({ panelDistribucionOrder: orden.join(",") }).panel!.distribucion.orden).toEqual([...WIDGETS_DISTRIBUCION]);
  });
  it("quitar «Etiquetas» en la web la quita en el iPhone, y no toca nada más", () => {
    const p = leidas(DE_FABRICA);
    const cambios = cambiosDelPanel(con(edicionDelPanel(p), "etiquetas", false), p);
    expect(cambios).toEqual({ panelDistribucionHidden: "categorias_principales,subcategorias_principales,distribucion_por_etiquetas" });
    expect(tarjetasDeDistribucion(leidas({ ...DE_FABRICA, ...cambios }).panel!.distribucion)).not.toContain("etiquetas");
  });
  it("sin tocar nada, o al dejarlo como estaba, no se guarda nada", () => {
    const p = leidas(DE_FABRICA);
    const e = edicionDelPanel(p);
    expect(cambiosDelPanel(e, p)).toEqual({});
    expect(cambiosDelPanel(con(con(e, "categorias", false), "categorias", true), p)).toEqual({});
  });
  it("apagar una quita la torta y la lista; encenderla las pone", () => {
    const antes = { orden: [...WIDGETS_DISTRIBUCION], ocultos: ["categorias_torta", "categorias_principales"] };
    const e = distribucionDe(antes);
    expect(e.find((x) => x.id === "categorias")!.visible).toBe(false);
    expect(distribucionDelIPhone(e.map((x) => ({ ...x, visible: x.id !== "gasto" })), antes).ocultos).toEqual(["gasto_del_mes"]);
  });
  it("mover una lleva juntas su torta y su lista", () => {
    const e = distribucionDe({ orden: [...WIDGETS_DISTRIBUCION], ocultos: [] });
    const { orden } = distribucionDelIPhone([e[3]!, ...e.filter((_, i) => i !== 3)], { orden: [...WIDGETS_DISTRIBUCION], ocultos: [] });
    expect(orden).toEqual(["gasto_del_mes", "categorias_torta", "categorias_principales", "subcategorias_torta", "subcategorias_principales", "gastos_por_naturaleza", "distribucion_por_etiquetas"]);
  });
  it("sin nada guardado del Panel va todo: a medias, el iPhone enseñaría también lo que aquí está apagado", () => {
    const p = leidas({ decimalPlaces: "2" });
    const cambios = cambiosDelPanel(con(edicionDelPanel(p), "etiquetas", false), p);
    expect(cambios).toMatchObject({ panelSectionsHidden: "tools", panelDistribucionHidden: "distribucion_por_etiquetas" });
    for (const [k, v] of Object.entries(cambios)) expect(preferenciaValida(k, v), k).toBe(true);
  });
  it("la cifra principal se cambia en la misma hoja", () => {
    const p = leidas(DE_FABRICA);
    expect(cambiosDelPanel({ ...edicionDelPanel(p), cifra: "dinero" }, p)).toEqual({ "cifraGrande.elegida": "dinero" });
  });
});

describe("PANEL-21 y PANEL-52 · los filtros te siguen y la cifra lleva a Estadísticas", () => {
  it("«Comida», elegida en el Panel, está puesta en Estadísticas y en Registros", () => {
    const c = { periodo: { tipo: "mes" as const }, filtros: { categoria: "comida", monto: "mayor:10", nota: "wong" } };
    expect(JSON.parse(destinoCompartido("estadisticas", "panel", c).texto).filtros).toEqual(c.filtros);
    expect(JSON.parse(destinoCompartido("panel", "panel", c).texto).filtros).toEqual(c.filtros);
  });
  it("la cifra abre Estadísticas con el período y los filtros del Panel", async () => {
    const { aEstadisticas } = (await cargar("panel/Tarjetas.tsx")) as { aEstadisticas: (e: object) => { href: string } };
    expect(aEstadisticas({ periodo: { tipo: "pasado" }, filtros: { categoria: "comida" } }).href).toBe("/estadisticas?periodo=pasado&categoria=comida");
    const panel = fuente("webapp/src/client/app/Panel.tsx");
    expect(panel).toContain("const irAEstadisticas = aEstadisticas({ periodo: estado.periodo, filtros: estado.filtros });");
    expect(panel.match(/ir=\{irAEstadisticas\}/g)).toHaveLength(3);
  });
});

describe("PANEL-23 · la torta", () => {
  const trozo = (id: string, importe: number, porcentaje: number, over: Partial<Trozo> = {}): Trozo => ({ id, nombre: id, categoria: id, categoria_id: id, importe, porcentaje, movimientos: 1, aproximado: false, anterior: null, variacion: null, icono: null, color: "#0EA5E9", ...over });
  const reparto = (over: Partial<Reparto>): Reparto => ({ total: 0, variacion: null, aproximado: false, categorias: [], subcategorias: [], comercios: [], cuentas: [], etiquetas: [], necesidades: [], ...over });
  it("los cinco primeros y el resto junto; lo devuelto de más no es un trozo", async () => {
    const { trozosDeLaTorta } = (await cargar("panel/Tarjetas.tsx")) as { trozosDeLaTorta: (l: Trozo[], d: string) => { porcentaje: number }[] };
    const lista = [40, 20, 10, 10, 8, 7, 5].map((p, i) => trozo(`c${i}`, p, p));
    expect(trozosDeLaTorta(lista, "categorias").map((x) => x.porcentaje)).toEqual([40, 20, 10, 10, 8, 12]);
    expect(trozosDeLaTorta([trozo("a", 100, 100), trozo("b", -20, 0)], "categorias")).toHaveLength(1);
  });
  it("el total es el gasto del período; en las etiquetas, lo que suman ellas", async () => {
    const { totalDe } = (await cargar("panel/Tarjetas.tsx")) as { totalDe: (r: Reparto, d: string) => object };
    const r = reparto({ total: 2400, variacion: -12, etiquetas: [trozo("viaje", 100, 100)], total_etiquetas: { importe: 100, variacion: 5 } });
    expect(totalDe(r, "categorias")).toEqual({ importe: 2400, variacion: -12, aproximado: false });
    expect(totalDe(r, "etiquetas")).toEqual({ importe: 100, variacion: 5, aproximado: false });
    // Con un servidor anterior, sin variación.
    expect(totalDe({ ...r, total_etiquetas: undefined }, "etiquetas")).toEqual({ importe: 100, variacion: null, aproximado: false });
  });
});

describe("PANEL-26 y PANEL-37 · el menú de una cuenta y las ayudas", () => {
  it("«Filtrar por esta cuenta» y «Editar»; la de tus grupos no se edita y, si junta varias, tampoco se filtra", async () => {
    const { accionesDeCuenta } = (await cargar("MenuDeCuenta.tsx")) as { accionesDeCuenta: (c: object) => string[] };
    const de = (sistema: boolean, lineas: number, archivada = false) => accionesDeCuenta({ sistema, archivada, lineas: Array.from({ length: lineas }) });
    expect([de(false, 0), de(false, 2), de(true, 0), de(true, 2), de(false, 0, true)]).toEqual([["filtrar", "editar"], ["filtrar", "editar"], ["filtrar"], [], ["editar"]]);
  });
  it("todas las tarjetas del Panel llevan su «?»; la única sin él, «Por revisar», no está en la app", () => {
    const sin = (f: string) => [...fuente(f).matchAll(/<Tarjeta (?![^>]*explica=)[^\n]*/g)].map((m) => m[0]);
    expect(sin("webapp/src/client/app/Panel.tsx")).toEqual([]);
    expect(sin("webapp/src/client/app/panel/Tarjetas.tsx")).toEqual([expect.stringContaining("tp.porRevisar")]);
  });
  it("«Necesidades» se explica, plegado hasta que se toca", async () => {
    const { Tarjeta } = await cargar("panel/Tarjetas.tsx");
    const html = renderToStaticMarkup(createElement(Tarjeta, { titulo: "Necesidades", explica: ["Esenciales, prioritarios y opcionales."], a: "Distribución", href: "/", ir: () => undefined, children: null }));
    expect(html).toContain('aria-label="Necesidades. ¿Qué estás viendo?"');
    expect(html).not.toContain("Esenciales, prioritarios");
  });
});
