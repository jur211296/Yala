/** La navegación de la web, con los ejemplos de `2026-12-29-paridad-navegacion-y-ojo` (YAL-882): PANEL-38 a PANEL-41 y PANEL-47. */
import { readdirSync, readFileSync } from "node:fs";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { LANGS, loadLang } from "../../src/client/i18n";
import { TEXTOS as LISTA } from "../../src/client/i18n/areas/grupos-lista";
import { TEXTOS as MAS } from "../../src/client/i18n/areas/mas";
import { TEXTOS as PANEL } from "../../src/client/i18n/areas/panel";
import { barraCon, tabOf, type Sec } from "../../src/client/app/navegacion";

vi.setConfig({ testTimeout: 30_000 });
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const fuente = (f: string) => readFileSync(new URL(`../../../${f}`, import.meta.url), "utf8");
/** Un texto de la app en un idioma, de cualquiera de sus tablas. */
const deLaApp = (idioma: string, clave: string): string => {
  const dir = `Yala/Resources/${idioma}.lproj/`;
  for (const f of readdirSync(new URL(`../../../${dir}`, import.meta.url)).filter((x) => x.endsWith(".strings"))) {
    const m = new RegExp(`^"${clave.replaceAll(".", "\\.")}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)"`, "m").exec(fuente(dir + f));
    if (m) return m[1]!;
  }
  throw new Error(`falta ${clave} en ${idioma}`);
};

interface Disposicion {
  pestanas: readonly Sec[];
  arriba: readonly string[];
  secciones: readonly string[];
}
const D = (await cargar("disposicion.ts")) as {
  ACCESOS: readonly string[];
  DE_FABRICA: Disposicion;
  accesosDe: (soloGastos: boolean) => readonly string[];
  alternarPestana: (s: Sec, a: readonly Sec[]) => readonly Sec[];
  armarMas: (d: Disposicion, soloGastos: boolean) => { arriba: readonly string[]; secciones: { id: string; accesos: readonly string[] }[] };
  destinoDe: (a: string, home: Sec) => { sec: Sec; url: string } | null;
  disposicion: () => Disposicion;
  elegirArriba: (a: string, x: readonly string[]) => readonly string[];
  guardarDisposicion: (c: Partial<Disposicion>) => void;
  leerDisposicion: (v: unknown) => Disposicion;
};
const permisos = (await cargar("yala-ia/permisos.ts")) as { fijarQuienEs: (q: { persona: string; soloGrupos: boolean; equipoCompartido: boolean }) => void };

/** Un navegador con su almacén. */
function navegador() {
  const m = new Map<string, string>();
  const almacen = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k), key: () => null, get length() { return m.size; } };
  vi.stubGlobal("window", { localStorage: almacen, sessionStorage: almacen });
  return m;
}
const entra = (persona: string) => permisos.fijarQuienEs({ persona, soloGrupos: false, equipoCompartido: false });

describe("PANEL-39 · las pestañas y «Más» se personalizan", () => {
  beforeEach(() => void navegador());

  it("quien usa mucho Reportes lo pone abajo: sale en la barra y se marca él, no «Más»", () => {
    entra("ana-1");
    expect(tabOf("reportes", false, barraCon(D.disposicion().pestanas))).toBe("mas");
    const sinGrupos = D.alternarPestana("grupos", D.disposicion().pestanas);
    D.guardarDisposicion({ pestanas: D.alternarPestana("reportes", sinGrupos) });
    const barra = barraCon(D.disposicion().pestanas);
    expect(barra).toEqual(["panel", "registros", "planificacion", "reportes", "mas"]);
    expect(tabOf("reportes", false, barra)).toBe("reportes");
    expect(tabOf("grupos", false, barra)).toBe("mas");
  });

  it("se guarda en este navegador y por persona: al volver sigue, y otra persona ve la de fábrica", () => {
    const m = navegador();
    entra("ana-2");
    D.guardarDisposicion({ pestanas: ["estadisticas"], arriba: ["metas", "flujo"], secciones: ["reportes"] });
    entra("luis");
    expect(D.disposicion()).toEqual(D.DE_FABRICA);
    entra("ana-2");
    expect(D.disposicion()).toEqual({ pestanas: ["estadisticas"], arriba: ["metas", "flujo"], secciones: ["reportes", "estadisticas", "planificacion", "herramientas"] });
    expect([...m.keys()]).toEqual(["yala.mas.ana-2"]);
  });

  it("caben tres entre Panel y «Más»; ninguna también vale; lo que no se entiende es lo de fábrica", () => {
    expect(D.alternarPestana("reportes", D.DE_FABRICA.pestanas)).toEqual(D.DE_FABRICA.pestanas);
    expect(D.leerDisposicion({ pestanas: [] }).pestanas).toEqual([]);
    expect(D.leerDisposicion({ pestanas: ["reportes", "panel", "reportes", "x", "grupos", "registros", "estadisticas"] }).pestanas).toEqual(["reportes", "grupos", "registros"]);
    for (const v of [null, "x", { pestanas: 3, arriba: ["x"], secciones: {} }]) expect(D.leerDisposicion(v)).toEqual(D.DE_FABRICA);
  });

  it("«Arriba, en grande» son siempre dos: entra el que se toca y sale el que llevaba más tiempo", () => {
    expect(D.elegirArriba("metas", ["panel", "registros"])).toEqual(["registros", "metas"]);
    expect(D.elegirArriba("registros", ["panel", "registros"])).toEqual(["panel", "registros"]);
    expect(D.leerDisposicion({ arriba: ["metas"] }).arriba).toEqual(["metas", "panel"]);
  });
});

describe("PANEL-40 · «Más» lleva directo a cada pantalla", () => {
  it("a Metas, de un toque", () => {
    const { secciones } = D.armarMas(D.DE_FABRICA, false);
    expect(secciones.find((s) => s.id === "planificacion")!.accesos).toEqual(["presupuestos", "pagos", "cuotas", "metas"]);
    expect(D.destinoDe("metas", "panel")).toMatchObject({ sec: "metas", url: "/metas" });
  });

  it("cada acceso abre lo suyo; Buscar se abre encima", () => {
    const url = (a: string) => D.destinoDe(a, "panel")?.url;
    expect(["resumen", "tendencias", "distribucion"].map(url)).toEqual(["/estadisticas", "/estadisticas?pestana=tendencias", "/estadisticas?pestana=distribucion"]);
    expect(["comparativa", "flujo", "pagos", "cuotas", "bandeja", "ia", "ajustes", "panel"].map(url)).toEqual(["/reportes", "/reportes?vista=flujo", "/pagos", "/cuotas", "/bandeja", "/ia", "/configurar", "/"]);
    expect(D.destinoDe("buscar", "panel")).toBeNull();
  });

  it("los accesos, las secciones y su orden son los de la app, más los tres que solo tiene la web", () => {
    const swift = fuente("Yala/App/Logic/VistaMas24/VistaMasArmado.swift");
    const NOMBRE: Record<string, string> = { panel: "panel", records: "registros", insights: "resumen", trends: "tendencias", categories: "distribucion", budgets: "presupuestos", scheduledPayments: "pagos", installments: "cuotas", goals: "metas", comparativa: "comparativa", flujoDeCaja: "flujo", groups: "grupos", profile: "ajustes" };
    const casos = [...swift.slice(0, swift.indexOf("var id")).matchAll(/^    case (\w+)$/gm)].map((m) => NOMBRE[m[1]!]);
    const soloWeb = ["bandeja", "ia", "buscar"];
    expect(D.ACCESOS.filter((a) => !soloWeb.includes(a))).toEqual(casos);
    const todas = D.armarMas({ ...D.DE_FABRICA, arriba: ["panel", "registros"] }, false);
    expect(todas.arriba).toEqual(["panel", "registros"]);
    expect(todas.secciones.map((s) => s.id)).toEqual(["estadisticas", "planificacion", "reportes", "herramientas"]);
    // Nada se pierde ni sale dos veces.
    expect([...todas.arriba, ...todas.secciones.flatMap((s) => s.accesos)].sort()).toEqual([...D.ACCESOS].sort());
  });

  it("en «Solo gastos» no hay Flujo de caja, ni arriba", () => {
    const d = { ...D.DE_FABRICA, arriba: ["flujo", "metas"] };
    expect(D.accesosDe(true)).not.toContain("flujo");
    expect(D.armarMas(d, true).arriba).toEqual(["metas", "panel"]);
    expect(D.armarMas(d, false).arriba).toEqual(["flujo", "metas"]);
  });

  it("las secciones salen en el orden elegido y una sin filas no sale", () => {
    const d = { ...D.DE_FABRICA, arriba: ["comparativa", "flujo"], secciones: ["herramientas", "reportes", "estadisticas", "planificacion"] };
    expect(D.armarMas(d, false).secciones.map((s) => s.id)).toEqual(["herramientas", "estadisticas", "planificacion"]);
  });
});

describe("PANEL-41 · el «+» del celular ofrece voz, imagen y Yala IA de entrada", () => {
  it("las cuatro de la app, en su orden", async () => {
    const { opcionesDelMas } = (await cargar("BotonMas.tsx")) as { opcionesDelMas: (g: boolean) => { id: string; texto: string }[] };
    expect(opcionesDelMas(false).map((o) => [o.id, o.texto])).toEqual([["manual", "Manual"], ["voz", "Voz"], ["foto", "Imagen"], ["ia", "Yala IA"]]);
    const swift = fuente("Yala/App/Views/Shared/FABStackView.swift");
    expect([...swift.matchAll(/BotonMasOpcion\(id: "fab_(\w+)"/g)].map((m) => m[1])).toEqual(["manual", "voice", "image", "chat"]);
  });

  it("la capa dice el modo y la hoja nace en él; otro valor es la hoja de siempre", async () => {
    const { modoDeCaptura } = (await cargar("apuntar/CapturaIA.tsx")) as { modoDeCaptura: (v?: string) => string | null };
    expect([modoDeCaptura("voz"), modoDeCaptura("foto"), modoDeCaptura("x"), modoDeCaptura(undefined)]).toEqual(["voz", "foto", null, null]);
    expect(fuente("webapp/src/client/app/Shell.tsx")).toContain("modoInicial={modoDeCaptura(hojaNuevo?.modo)}");
    expect(fuente("webapp/src/client/app/Apuntar.tsx")).toContain("useState<ModoCaptura | null>(modoInicial)");
  });
});

describe("PANEL-47 · los nombres de la app, en los 16 idiomas", () => {
  it.each(LANGS.map((l) => l.code))("%s", async (l) => {
    const t = await loadLang(l);
    expect(t.app.planificacion).toBe(deLaApp(l, "tab.planning"));
    expect(LISTA[l].compartido).toBe(deLaApp(l, "tab.groups"));
    expect(PANEL[l].pagos).toBe(deLaApp(l, "widgetType.scheduledPayments"));
    expect(MAS[l].pagos).toBe(deLaApp(l, "planning.scheduledPayments"));
    expect(MAS[l].personalizar).toBe(deLaApp(l, "more.editor.title"));
  });

  it("la barra enseña el nombre de la sección, sin uno propio, y el Panel ya no dice «Lo que viene»", () => {
    expect(fuente("webapp/src/client/app/Shell.tsx")).toContain('{s === "mas" ? t.app.mas : nombreDe(s)}');
    expect(fuente("webapp/src/client/i18n/areas/panel.ts")).not.toMatch(/Lo que viene/);
    expect(fuente("webapp/src/client/i18n/areas/navegacion.ts")).not.toMatch(/Planes/);
  });
});

describe("PANEL-38 · el ojo tapa todos los montos en los dos lados", () => {
  it("en la app, la preferencia tapa en el formato de los montos y en la raíz, no pantalla por pantalla", () => {
    expect(fuente("Yala/App/Services/AppPreferences+Formatting.swift")).toContain("tapaMontos");
    expect(fuente("Yala/App/YalaApp.swift")).toContain(".tapaMontosConElOjo()");
  });
});
