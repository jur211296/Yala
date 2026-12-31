/**
 * Paridad de «Configurar Panel» entre el iPhone y la web (YAL-828): el ejemplo de cada diferencia (PANEL-01, 15, 17 y 46).
 *
 * El iPhone se representa con su propia regla de lectura (`buildOrderedRawWidgets` y `isWidgetHidden` de `PanelViewModel`): un
 * nombre que no es de la sección se ignora y las tarjetas que faltan van detrás. Los nombres y los predeterminados se leen del
 * código Swift, para que un cambio allí se note aquí. El SQL se prueba de verdad en `sql/correr.sh`.
 */
import { readFileSync } from "node:fs";
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import type { ReactElement } from "react";
import { cambiosDelPanel, edicionDelPanel, fijarPreferencias, guardarYRecargar, mover, prefs, restablecerOrden, seccionesDelPanel, textosDelPanel, type EdicionPanel, type WidgetTendencias } from "../../src/client/app/preferencias";
import { columnasDelPanel } from "../../src/client/app/panel/columnas";
import { TEXTOS } from "../../src/client/i18n/areas/panel";
import { LANGS } from "../../src/client/i18n";
import { ApiError } from "../../src/client/app/api";
import { CLAVES_ESCRIBIBLES, guardarPreferencias, leerPreferencias, PANEL_DE_FABRICA, preferenciaValida, TARJETAS_PLANIFICACION, TARJETAS_TENDENCIAS } from "../../src/worker/lecturas/preferencias";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));

const raiz = (ruta: string) => readFileSync(new URL(`../../../${ruta}`, import.meta.url), "utf8");
const SWIFT = raiz("Yala/App/Models/WidgetModels.swift");
const FABRICA = raiz("Yala/App/Models/PanelDefaults.swift");
/** `WidgetType`: el caso de Swift y el nombre con que se guarda, en su orden de declaración. */
const WIDGETS = [...SWIFT.slice(0, SWIFT.indexOf("var id: String")).matchAll(/case (\w+) = "(\w+)"/g)].map((m) => [m[1]!, m[2]!] as const);
const nombre = (caso: string) => WIDGETS.find(([c]) => c === caso)![1];

/** La cuenta: las filas de `user_preferences`, que leen y escriben los dos. */
type Cuenta = Record<string, string>;
const lista = (v: string | undefined) => (v ?? "").split(",").filter(Boolean);
/** Lo que enseña el iPhone de una sección. */
function iPhone(c: Cuenta, seccion: "Tendencias" | "Planificacion"): string[] {
  const suyos = WIDGETS.map(([, v]) => v).filter((v) => ((seccion === "Tendencias" ? TARJETAS_TENDENCIAS : TARJETAS_PLANIFICACION) as readonly string[]).includes(v));
  const orden = lista(c[`panel${seccion}Order`]).filter((v) => suyos.includes(v));
  return [...new Set([...orden, ...suyos])].filter((v) => !lista(c[`panel${seccion}Hidden`]).includes(v));
}
const leer = (c: Cuenta) => leerPreferencias(Object.entries(c).map(([key, value]) => ({ key, value })) as never);
const web = (c: Cuenta) => seccionesDelPanel(leer(c));

/** Una base que aplica lo que le llega; `vieja`, sin web9_02. */
function base(c: Cuenta, vieja = false) {
  const llamadas: string[] = [];
  let n = 0;
  const guardar = (cambios: Cuenta) =>
    guardarPreferencias<"invalid" | "unavailable">({
      cuerpo: { prefs: cambios },
      reloj: { siguiente: () => String(++n) },
      rpc: async (_fn, a) => {
        const [k, v] = [String(a.p_key), String(a.p_value)];
        llamadas.push(k);
        if (vieja && (k.startsWith("panelTendencias") || /pagos_planificados|presupuestos/.test(v))) return { ok: false, error: "invalid" };
        c[k] = v;
        return { ok: true, value: { applied: true } };
      },
    });
  return { guardar, llamadas };
}
/** Abrir «Configurar Panel», tocar algo y guardar. */
async function configurar(c: Cuenta, tocar: (e: EdicionPanel) => EdicionPanel, vieja = false) {
  const p = leer(c);
  const cambios = cambiosDelPanel(tocar(edicionDelPanel(p)), p);
  for (const [k, v] of Object.entries(cambios)) expect(preferenciaValida(k, v), k).toBe(true);
  const b = base(c, vieja);
  const r = Object.keys(cambios).length > 0 ? await b.guardar(cambios) : null;
  return { cambios, r, llamadas: b.llamadas };
}
const apagar = <T extends { id: string; visible: boolean }>(l: T[], id: string, visible = false) => l.map((x) => (x.id === id ? { ...x, visible } : x));

/** Lo que siembra el iPhone la primera vez (`setupDefaultsForNewUser`), sin que nadie toque nada. */
const SIN_TOCAR_NADA: Cuenta = {
  panelTendenciasOrder: "tendencia_saldo,gasto_por_dia,flujo_efectivo",
  panelTendenciasHidden: "gasto_por_dia,flujo_efectivo",
  panelPlanificacionOrder: "pagos_planificados,presupuestos",
  panelPlanificacionHidden: "",
  panelSectionsHidden: "distribucion,tools",
  panelSectionsOrder: "",
};

describe("los nombres son los del iPhone", () => {
  it("cada tarjeta de la web es un widget de la app, en su orden de declaración", () => {
    const de = (l: readonly string[]) => WIDGETS.map(([, v]) => v).filter((v) => l.includes(v));
    expect(de(TARJETAS_TENDENCIAS).sort()).toEqual([...TARJETAS_TENDENCIAS].sort());
    expect(de(TARJETAS_TENDENCIAS)).toEqual([...TARJETAS_TENDENCIAS]);
    expect(de(TARJETAS_PLANIFICACION)).toEqual([...TARJETAS_PLANIFICACION]);
  });
  it("lo de fábrica es lo de `PanelDefaults`", () => {
    const seccion = (k: string) => FABRICA.slice(FABRICA.indexOf(`.${k}:`)).slice(0, 700);
    const casos = (s: string, campo: string) => [...(new RegExp(`${campo}: \\[([^\\]]*)\\]`).exec(s)?.[1] ?? "").matchAll(/\.(\w+)/g)].map((m) => nombre(m[1]!));
    for (const k of ["tendencias", "planificacion"] as const) {
      expect(casos(seccion(k), "order"), k).toEqual([...PANEL_DE_FABRICA[k].orden]);
      expect(casos(seccion(k), "hidden"), k).toEqual([...PANEL_DE_FABRICA[k].ocultos]);
    }
  });
});

describe("PANEL-01 · Presupuestos y Pagos planificados", () => {
  it("el ejemplo: ocultas Presupuestos en el iPhone y Pagos planificados en la web, y los dos lados enseñan lo mismo", async () => {
    const c: Cuenta = { ...SIN_TOCAR_NADA, panelPlanificacionHidden: "presupuestos" };
    expect(web(c).planificacion).toEqual(["pagos_planificados"]);
    expect(iPhone(c, "Planificacion")).toEqual(["pagos_planificados"]);
    const { cambios } = await configurar(c, (e) => ({ ...e, planificacion: apagar(e.planificacion, "pagos_planificados") }));
    expect(cambios).toEqual({ panelPlanificacionHidden: "pagos_planificados,presupuestos" });
    expect(iPhone(c, "Planificacion")).toEqual([]);
    expect(web(c).planificacion).toEqual([]);
    expect(web(c).orden).not.toContain("planificacion");
  });
  it("ordenar en la web ordena en el iPhone", async () => {
    const c = { ...SIN_TOCAR_NADA };
    await configurar(c, (e) => ({ ...e, planificacion: mover(e.planificacion, 1, -1) }));
    expect(iPhone(c, "Planificacion")).toEqual(["presupuestos", "pagos_planificados"]);
    expect(web(c).planificacion).toEqual(iPhone(c, "Planificacion"));
  });
  it("lo que la web guardó con los nombres viejos se entiende, y el siguiente guardado lo corrige aunque se toque otra cosa", async () => {
    const c: Cuenta = { ...SIN_TOCAR_NADA, panelPlanificacionOrder: "budgets,scheduledPayments", panelPlanificacionHidden: "scheduledPayments" };
    expect(web(c).planificacion).toEqual(["presupuestos"]);
    const { cambios } = await configurar(c, (e) => ({ ...e, salud: false }));
    expect(cambios).toEqual({ panelSectionsHidden: "health,distribucion,tools", panelPlanificacionOrder: "presupuestos,pagos_planificados", panelPlanificacionHidden: "pagos_planificados" });
    expect(iPhone(c, "Planificacion")).toEqual(["presupuestos"]);
  });
  it("el Worker ya no admite los nombres viejos", () => {
    expect(preferenciaValida("panelPlanificacionHidden", "budgets")).toBe(false);
    expect(preferenciaValida("panelPlanificacionHidden", "tendencia_saldo")).toBe(false);
    expect(preferenciaValida("panelTendenciasHidden", "presupuestos")).toBe(false);
  });
  it("solo viaja lo que cambió, y sin cambios no viaja nada", async () => {
    const c = { ...SIN_TOCAR_NADA };
    expect((await configurar(c, (e) => e)).cambios).toEqual({});
    expect((await configurar(c, (e) => ({ ...e, cuentas: false }))).cambios).toEqual({ panelSectionsHidden: "accounts,distribucion,tools" });
  });
});

describe("PANEL-15 · las tarjetas de Tendencias", () => {
  it("el ejemplo: sin tocar nada, una tarjeta en los dos lados; también sin ninguna preferencia guardada", () => {
    expect(iPhone(SIN_TOCAR_NADA, "Tendencias")).toEqual(["tendencia_saldo"]);
    expect(web(SIN_TOCAR_NADA).tendencias).toEqual(["tendencia_saldo"]);
    expect(web({}).tendencias).toEqual(["tendencia_saldo"]);
  });
  it("lo que enciendes y ordenas en el iPhone sale igual en la web, y con las tres ocultas la sección no sale", () => {
    const c = { ...SIN_TOCAR_NADA, panelTendenciasOrder: "gasto_por_dia,tendencia_saldo", panelTendenciasHidden: "" };
    expect(web(c).tendencias).toEqual(["gasto_por_dia", "tendencia_saldo", "flujo_efectivo"]);
    expect(web(c).tendencias).toEqual(iPhone(c, "Tendencias"));
    expect(web({ ...c, panelTendenciasHidden: "gasto_por_dia,tendencia_saldo,flujo_efectivo" }).orden).not.toContain("tendencias");
  });
  it("una lista vacía ya guardada es «nada oculto», como en la app", () => {
    const c = { panelTendenciasOrder: "", panelTendenciasHidden: "" };
    expect(web(c).tendencias).toEqual(["tendencia_saldo", "flujo_efectivo", "gasto_por_dia"]);
    expect(web(c).tendencias).toEqual(iPhone(c, "Tendencias"));
  });
  it("quien solo usa la web: al guardar algo por primera vez va todo, y el iPhone no enseña de más", async () => {
    const c: Cuenta = {};
    const antes = web(c);
    await configurar(c, (e) => ({ ...e, cuentas: false }));
    expect(iPhone(c, "Tendencias")).toEqual(["tendencia_saldo"]);
    expect(web(c)).toMatchObject({ cuentas: false, tendencias: antes.tendencias, planificacion: antes.planificacion });
    expect([...web(c).orden].sort()).toEqual([...antes.orden].sort());
  });
});

describe("PANEL-17 · «Tipo de cambio» está en Herramientas", () => {
  it("el ejemplo: sin tocar nada no sale; encendida en cualquiera de los dos lados, sale en su puesto", async () => {
    expect(web(SIN_TOCAR_NADA).orden).not.toContain("tools");
    expect(web({}).orden).not.toContain("tools");
    const c = { ...SIN_TOCAR_NADA };
    const { cambios } = await configurar(c, (e) => ({ ...e, secciones: apagar(mover(e.secciones, 4, -1), "tools", true) }));
    expect(cambios).toEqual({ panelSectionsOrder: "tendencias,distribucion,planificacion,tools,latestRecords", panelSectionsHidden: "distribucion" });
    expect(web(c).orden).toEqual(["tendencias", "planificacion", "tools", "latestRecords"]);
    expect(columnasDelPanel(web(c).orden).derecha).toEqual(["planificacion", "tools"]);
  });
});

describe("PANEL-46 · restablecer el orden", () => {
  it("vuelve al orden de fábrica, deja lo encendido y lo apagado como está y no toca lo guardado", () => {
    const c = { ...SIN_TOCAR_NADA, panelSectionsOrder: "tools,latestRecords,tendencias", panelSectionsHidden: "latestRecords", panelTendenciasOrder: "flujo_efectivo,tendencia_saldo", panelTendenciasHidden: "tendencia_saldo", panelPlanificacionOrder: "presupuestos" };
    const e = edicionDelPanel(leer(c));
    const r = textosDelPanel(restablecerOrden(e));
    expect(r).toEqual({
      panelSectionsOrder: "tendencias,distribucion,planificacion,latestRecords,tools",
      panelSectionsHidden: "latestRecords",
      panelTendenciasOrder: "tendencia_saldo,gasto_por_dia,flujo_efectivo",
      panelTendenciasHidden: "tendencia_saldo",
      panelPlanificacionOrder: "pagos_planificados,presupuestos",
      panelPlanificacionHidden: "",
    });
    expect(textosDelPanel(e).panelSectionsOrder).toBe("tools,latestRecords,tendencias,distribucion,planificacion");
  });
});

describe("la base todavía sin web9_02", () => {
  it("lo demás se guarda, dice qué no y no vuelve a escribir los nombres viejos", async () => {
    const c: Cuenta = { ...SIN_TOCAR_NADA };
    const { r } = await configurar(c, (e) => ({ ...e, salud: false, tendencias: apagar(e.tendencias, "gasto_por_dia", true), planificacion: apagar(e.planificacion, "presupuestos") }), true);
    expect(r).toEqual({ ok: true, body: { guardadas: ["panelSectionsHidden"], aplicadas: ["panelSectionsHidden"], sin_guardar: ["panelTendenciasHidden", "panelPlanificacionHidden"] } });
    expect(c).toEqual({ ...SIN_TOCAR_NADA, panelSectionsHidden: "health,distribucion,tools" });
  });
  it("cambiar solo las secciones no se entera", async () => {
    const { r, llamadas } = await configurar({ ...SIN_TOCAR_NADA }, (e) => ({ ...e, salud: false }), true);
    expect(llamadas).toEqual(["panelSectionsHidden"]);
    expect(r).toMatchObject({ ok: true, body: { guardadas: ["panelSectionsHidden"] } });
  });
  it("una base que falla de verdad sigue siendo un error", async () => {
    const r = await guardarPreferencias<"invalid" | "unavailable">({ cuerpo: { prefs: { panelTendenciasHidden: "" } }, reloj: { siguiente: () => "1" }, rpc: async () => ({ ok: false, error: "unavailable" }) });
    expect(r).toEqual({ ok: false, error: "unavailable" });
  });
  it("la página relee lo guardado y lo dice; sin cambios no llama", async () => {
    const pedidos: string[] = [];
    vi.stubGlobal("fetch", async (u: string) => {
      pedidos.push(String(u));
      return Response.json(String(u).includes("guardar") ? { guardadas: ["panelSectionsHidden"], aplicadas: [], sin_guardar: ["panelTendenciasHidden"] } : leer({ panelSectionsHidden: "health" }));
    });
    try {
      await guardarYRecargar({});
      expect(pedidos).toEqual([]);
      const e = await guardarYRecargar({ panelSectionsHidden: "health", panelTendenciasHidden: "" }).catch((x: unknown) => x);
      expect(e).toBeInstanceOf(ApiError);
      expect((e as ApiError).body).toEqual({ error: "escritura_apagada" });
      expect(prefs().panel?.ocultas).toEqual(["health"]);
    } finally {
      vi.unstubAllGlobals();
      fijarPreferencias(null);
    }
  });
});

describe("la sección, pintada", () => {
  type Props = { tarjetas: readonly WidgetTendencias[]; periodo: object; filtros: object; filtrosEst: object; cal: object; entre?: unknown };
  let Seccion: (p: Props) => ReactElement;
  let anchas: (t: readonly WidgetTendencias[], corte?: number) => Set<WidgetTendencias>;
  let html: (p: Partial<Props>) => string;
  beforeAll(async () => {
    const React = (await import("react")).default;
    (globalThis as { React?: unknown }).React = React;
    const m = (await import(/* @vite-ignore */ new URL("../../src/client/app/panel/Tarjetas.tsx", import.meta.url).href)) as { SeccionTendencias: typeof Seccion; anchasDeTendencias: typeof anchas };
    Seccion = m.SeccionTendencias;
    anchas = m.anchasDeTendencias;
    const { renderToStaticMarkup } = (await import("react-dom/server")) as { renderToStaticMarkup: (e: ReactElement) => string };
    html = (p) => renderToStaticMarkup(React.createElement(Seccion, { tarjetas: ["tendencia_saldo"], periodo: { tipo: "mes" }, filtros: {}, filtrosEst: {}, cal: { hoy: "2026-12-29", primerDia: 2 }, ...p }));
  });
  beforeEach(() => fijarPreferencias(null));
  const cuantas = (h: string) => h.match(/<section class="cd pt-card/g)?.length ?? 0;

  it("sin tocar nada, una tarjeta con las tres gráficas, que abre en el gasto; en «Solo gastos», sin selector", () => {
    const h = html({});
    expect(cuantas(h)).toBe(1);
    expect(h.match(/aria-pressed="(true|false)"/g)).toEqual(['aria-pressed="true"', 'aria-pressed="false"', 'aria-pressed="false"']);
    fijarPreferencias(leer({ expensesOnlyMode: "true" }));
    expect(html({})).not.toContain("aria-pressed");
  });
  it("las encendidas, en su orden, con lo pendiente detrás de la primera", () => {
    const h = html({ tarjetas: ["gasto_por_dia", "tendencia_saldo", "flujo_efectivo"], entre: "·AQUÍ·" });
    expect(cuantas(h)).toBe(3);
    const partes = h.split("·AQUÍ·");
    expect(partes.map(cuantas)).toEqual([1, 2]);
    expect(partes[0]).not.toContain("aria-pressed");
  });
  it("ninguna se queda sola en media fila", () => {
    const [g, f, s] = ["tendencia_saldo", "flujo_efectivo", "gasto_por_dia"] as const;
    expect([...anchas([g, f, s])]).toEqual([g]);
    expect([...anchas([f, s])]).toEqual([]);
    expect([...anchas([f])]).toEqual([f]);
    expect([...anchas([f, g, s])]).toEqual([f, g, s]);
    expect([...anchas([f, s, g])]).toEqual([g]);
    // Con la salud detrás de la primera, a todo el ancho.
    expect([...anchas([f, s], 1)]).toEqual([f, s]);
    expect([...anchas([g, f, s], 1)]).toEqual([g]);
  });
});

describe("web9_02 · el SQL (lectura estática; el comportamiento, en sql/correr.sh)", () => {
  const sql = raiz("webapp/supabase/web9_02_paridad_panel.sql").replace(/--[^\n]*/g, "");
  it("la lista blanca es la del Worker, sin los tres de Compartido que añade web9_06 ni los de «Mi mes» de web9_15, y las listas del Panel admiten sus mismos nombres", () => {
    const claves = [...(/select array\[([\s\S]*?)\]::text\[\]/.exec(sql)?.[1] ?? "").matchAll(/'(\w+)'/g)].map((m) => m[1]);
    expect(claves).toEqual(CLAVES_ESCRIBIBLES.filter((k) => !k.startsWith("includeGroup") && !k.startsWith("cicloDeCobro")));
    const nombres = (v: string) => new RegExp(`${v} constant text := '\\(([^)]*)\\)'`).exec(sql)?.[1]?.split("|");
    expect(nombres("c_trends")).toEqual([...TARJETAS_TENDENCIAS]);
    expect(nombres("c_planning")).toEqual(expect.arrayContaining([...TARJETAS_PLANIFICACION]));
  });
  it("no toca la función que llama la web, ni filas, ni da permisos", () => {
    expect([...sql.matchAll(/create or replace function public\.(\w+)/g)].map((m) => m[1])).toEqual(["web_pref_keys", "web_pref_value_ok"]);
    expect(sql).not.toMatch(/\bgrant\b|insert into|delete from|\bupdate\b|security definer/i);
  });
});

describe("los textos de Herramientas", () => {
  it("los 16 idiomas llevan el nombre y la descripción de la app", () => {
    expect(LANGS).toHaveLength(16);
    for (const { code } of LANGS) {
      const app = raiz(`Yala/Resources/${code}.lproj/Localizable.strings`);
      expect(app, code).toContain(`"panel.section.tools" = "${TEXTOS[code].herramientas}";`);
      expect(app, code).toContain(`"panel.sectionsConfig.desc.tools" = "${TEXTOS[code].desc.tools}";`);
    }
  });
});
