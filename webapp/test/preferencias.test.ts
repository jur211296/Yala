/**
 * Lote 11 de la auditoría del 16-dic-2026: la web respeta cómo está configurada la app.
 *
 * 1. `/api/preferencias` lee `user_preferences` con el texto de `PrefValueCodec`; lo que no entiende cae al valor de
 *    fábrica, y si la lectura falla contesta igual (`incompleto`).
 * 2. Los importes siguen los decimales y el formato elegidos, con miles desde cuatro cifras en todos los idiomas; el CSV
 *    sigue con dos decimales.
 * 3. Sin preferencias, todo como antes: Panel en su orden, dos decimales, el símbolo.
 * 4. El Panel: secciones ocultas y orden de la app. El perfil: avatar con sus caídas y tarjeta con texto legible.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { LANGS, loadTexts } from "../src/client/i18n";
import { buildCsv } from "../src/client/app/csv";
import { money } from "../src/client/app/format";
import {
  aspectoTarjeta,
  PLANTILLAS,
  contenidoAvatar,
  estiloDePreferencias,
  fijarPreferencias,
  iniciales,
  mesEnFrase,
  periodoInicial,
  prefs,
  seccionesDelPanel,
  textoSobre,
} from "../src/client/app/preferencias";
import { leerPreferencias, preferencias, PREFERENCIAS_DE_FABRICA, PERFIL_DE_FABRICA } from "../src/worker/lecturas/preferencias";
import type { ToolContext } from "../../shared-core/src/toolCore";

const g = globalThis as { localStorage?: unknown };

async function idioma(code: string) {
  const m = new Map<string, string>([["yala-web-idioma", code]]);
  g.localStorage = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  await loadTexts();
}

/** Con espacios normales: `Intl` pone uno duro entre el símbolo y la cifra en algunos idiomas. */
const plano = (x: string) => x.replace(/\s/g, " ");

const filas = (o: Record<string, string>) => Object.entries(o).map(([key, value]) => ({ key, value }));

afterEach(() => {
  fijarPreferencias(null);
  delete g.localStorage;
});

describe("leer las preferencias de la app", () => {
  it("sin filas: los valores de fábrica, sin nada guardado", () => {
    expect(leerPreferencias([])).toEqual(PREFERENCIAS_DE_FABRICA);
    expect(PREFERENCIAS_DE_FABRICA).toMatchObject({ decimales: 2, formato: "simbolo", variaciones: true, soloGastos: false, panel: null, guardadas: false });
  });

  it("entiende el texto de cada clave", () => {
    const p = leerPreferencias(
      filas({
        decimalPlaces: "0",
        currencyDisplayFormat: "code",
        showVariations: "false",
        defaultPeriod: "lastMonth",
        firstWeekday: "1",
        expensesOnlyMode: "true",
        colorfulIcons: "false",
        panelSectionsHidden: "distribucion,tools",
        panelSectionsOrder: "latestRecords,planificacion",
        panelTendenciasHidden: "gasto_por_dia",
        panelPlanificacionOrder: "presupuestos,pagos_planificados",
        panelPlanificacionHidden: "",
        secondaryCurrencies: "usd, EUR,xx",
        userProfileIcon: "pawprint.fill",
        userProfileStyle: '{"a":"#f59e0b","k":"initials","t":"sunset"}',
        userName: "Jürgen Schmidt",
      }),
    );
    expect(p).toMatchObject({ decimales: 0, formato: "codigo", variaciones: false, periodo: "pasado", primerDia: 1, soloGastos: true, iconosDeColor: false, guardadas: true });
    expect(p.panel).toEqual({
      ocultas: ["distribucion", "tools"],
      orden: ["latestRecords", "planificacion"],
      tendencias: { orden: [], ocultos: ["gasto_por_dia"] },
      planificacion: { orden: ["presupuestos", "pagos_planificados"], ocultos: [] },
      nombresViejos: false,
      distribucion: { orden: [], ocultos: [] },
    });
    expect(p.divisasSecundarias).toEqual(["USD", "EUR"]);
    expect(p.perfil).toEqual({ simbolo: "pawprint.fill", tipo: "iniciales", emoji: null, color: "#F59E0B", tarjeta: "sunset", nombre: "Jürgen Schmidt" });
  });

  it("lo que no entiende cae al valor de fábrica", () => {
    const p = leerPreferencias(filas({ decimalPlaces: "7", currencyDisplayFormat: "otro", showVariations: "quizá", defaultPeriod: "custom", firstWeekday: "5", userProfileStyle: "{roto" }));
    expect(p).toMatchObject({ decimales: 2, formato: "simbolo", variaciones: true, periodo: null, primerDia: 2, panel: null });
    expect(p.perfil).toEqual(PERFIL_DE_FABRICA);
    // Una plantilla de otra versión es «Tu color»; un emoji que no lo es, ninguno.
    expect(leerPreferencias(filas({ userProfileStyle: '{"k":"emoji","e":"A","t":"nueva"}' })).perfil).toMatchObject({ tipo: "emoji", emoji: null, tarjeta: null });
    expect(leerPreferencias(filas({ userProfileStyle: '{"k":"emoji","e":"🦊x"}' })).perfil.emoji).toBe("🦊");
  });

  it("la ruta lee las claves del alcance y, si la lectura falla, contesta con los de fábrica", async () => {
    let pedido: [string, string][] = [];
    const bien = { reader: { all: async (_t: string, q: [string, string][]) => ((pedido = q), { rows: filas({ decimalPlaces: "1" }) }) } } as unknown as ToolContext;
    expect((await preferencias(bien)).decimales).toBe(1);
    expect(pedido.find(([k]) => k === "key")?.[1]).toContain("expensesOnlyMode");
    const mal = { reader: { all: async () => Promise.reject(new Error("42P01")) } } as unknown as ToolContext;
    expect(await preferencias(mal)).toEqual({ ...PREFERENCIAS_DE_FABRICA, incompleto: true });
  });
});

describe("los importes", () => {
  it("sin preferencias, dos decimales y el símbolo, como antes", async () => {
    await idioma("es");
    expect(plano(money(-1420.3, "PEN"))).toBe("S/ -1,420.30");
    expect(plano(money(26183, "USD"))).toBe("$ 26,183.00");
  });

  it("con decimales = 0 ninguna cifra lleva decimales, en ningún idioma; el CSV sigue con dos", async () => {
    fijarPreferencias({ ...PREFERENCIAS_DE_FABRICA, decimales: 0 });
    for (const { code } of LANGS) {
      await idioma(code);
      for (const imp of [12.9, -1420.3, 55997.65, 0.4]) {
        for (const div of ["PEN", "USD", "EUR", null]) {
          expect(money(imp, div), `${code} ${imp} ${div}`).not.toMatch(/[.,]\d{1,2}(\D*)$/);
        }
      }
    }
    await idioma("es");
    expect(plano(money(55997.65, "PEN"))).toBe("S/ 55,998");
    expect(buildCsv([{ fecha: "2026-11-16", importe: -38.5, divisa: "PEN", cuenta: null, categoria: null, subcategoria: null, etiquetas: [], nota: null }])).toContain("-38.50");
  });

  it("un decimal y el código de la divisa", async () => {
    fijarPreferencias({ ...PREFERENCIAS_DE_FABRICA, decimales: 1, formato: "codigo" });
    await idioma("en");
    expect(money(1234.56, "PEN").replace(/\s/g, " ")).toBe("PEN 1,234.6");
    expect(money(1234.56, "PEN")).not.toContain("S/");
  });

  it("miles desde cuatro cifras también con región de España y de Polonia", () => {
    vi.stubGlobal("navigator", { languages: ["es-ES"] });
    expect(plano(money(1000, "EUR"))).toBe("€ 1.000,00");
    vi.stubGlobal("navigator", { languages: ["pl-PL"] });
    expect(plano(money(1000, "PLN"))).toBe("zł 1 000,00");
    vi.unstubAllGlobals();
  });

  it("lo que se pinta como cero no lleva signo", async () => {
    fijarPreferencias({ ...PREFERENCIAS_DE_FABRICA, decimales: 0 });
    await idioma("es");
    expect(plano(money(-0.4, "PEN"))).toBe("S/ 0");
    expect(plano(money(0.4, "PEN", { sign: true }))).toBe("S/ 0");
  });
});

describe("el Panel", () => {
  it("sin preferencias, el orden de la maqueta, con Tendencias y Herramientas como nacen en la app", () => {
    expect(seccionesDelPanel()).toEqual({ cuentas: true, orden: ["tendencias", "latestRecords", "distribucion", "planificacion"], tendencias: ["tendencia_saldo"], planificacion: ["pagos_planificados", "presupuestos"], ordenada: false });
  });

  it("sin las ocultas y en el orden de la app; lo que falta del orden va detrás, en el de fábrica", () => {
    const p = leerPreferencias(filas({ panelSectionsHidden: "distribucion,accounts,tools,tendencias", panelSectionsOrder: "planificacion" }));
    expect(seccionesDelPanel(p)).toEqual({ cuentas: false, orden: ["planificacion", "latestRecords"], tendencias: ["tendencia_saldo", "flujo_efectivo", "gasto_por_dia"], planificacion: ["presupuestos", "pagos_planificados"], ordenada: true });
    // Con el orden vacío y nada oculto, todo a la vista en el orden de la app.
    expect(seccionesDelPanel(leerPreferencias(filas({ panelSectionsHidden: "" }))).orden).toEqual(["tendencias", "distribucion", "planificacion", "latestRecords", "tools"]);
  });

  it("Planificación sin tarjetas visibles no sale; sus tarjetas van en su orden", () => {
    expect(seccionesDelPanel(leerPreferencias(filas({ panelPlanificacionHidden: "pagos_planificados,presupuestos" }))).orden).not.toContain("planificacion");
    expect(seccionesDelPanel(leerPreferencias(filas({ panelPlanificacionOrder: "pagos_planificados" }))).planificacion).toEqual(["pagos_planificados", "presupuestos"]);
  });
});

describe("el período, Solo gastos y las variaciones", () => {
  it("el período por defecto de la app; sin él, el mes", () => {
    expect(periodoInicial()).toEqual({ tipo: "mes" });
    fijarPreferencias(leerPreferencias(filas({ defaultPeriod: "thisYear" })));
    expect(periodoInicial()).toEqual({ tipo: "anio" });
  });

  it("las reglas de estilo: el selector de lado en Solo gastos y las variaciones apagadas", () => {
    expect(estiloDePreferencias(PREFERENCIAS_DE_FABRICA)).not.toMatch(/est-lados|\.var\{/);
    const p = leerPreferencias(filas({ expensesOnlyMode: "true", showVariations: "false" }));
    expect(estiloDePreferencias(p)).toContain(".est-lados{display:none}");
    expect(estiloDePreferencias(p)).toContain(".var{display:none}");
  });

  it("fijar algo sin forma deja los de fábrica", () => {
    fijarPreferencias({ decimales: 9 as 2, formato: "raro" as "simbolo" });
    expect(prefs()).toMatchObject({ decimales: 2, formato: "simbolo" });
  });
});

describe("«Gastos de <mes>» del Panel en Solo gastos", () => {
  it("el mes en minúscula donde se escribe así, y como viene en los demás", async () => {
    const dic = new Date(2026, 11, 17);
    await idioma("es");
    expect(mesEnFrase(dic)).toBe("diciembre");
    await idioma("de");
    expect(mesEnFrase(dic)).toBe("Dezember");
    await idioma("ja");
    expect(mesEnFrase(dic)).toBe("12月");
  });
});

describe("el perfil", () => {
  it("iniciales: primera y última palabra; con el nombre de serie, ninguna", () => {
    expect(iniciales("Jürgen Schmidt")).toBe("JS");
    expect(iniciales("ana maría de la-cruz")).toBe("AC");
    expect(iniciales("Maia")).toBe("M");
    expect(iniciales("Usuario")).toBe("");
    expect(iniciales("  ")).toBe("");
  });

  it("el avatar cae al símbolo sin emoji o sin iniciales", () => {
    expect(contenidoAvatar({ ...PERFIL_DE_FABRICA, tipo: "emoji", emoji: "🦊" }, "X")).toEqual({ tipo: "emoji", emoji: "🦊" });
    expect(contenidoAvatar({ ...PERFIL_DE_FABRICA, tipo: "emoji", emoji: null, simbolo: "star.fill" }, "X")).toEqual({ tipo: "simbolo", simbolo: "star.fill" });
    expect(contenidoAvatar({ ...PERFIL_DE_FABRICA, tipo: "iniciales" }, "Jürgen")).toEqual({ tipo: "iniciales", letras: "J" });
    expect(contenidoAvatar({ ...PERFIL_DE_FABRICA, tipo: "iniciales", nombre: "Usuario" }, null)).toEqual({ tipo: "simbolo", simbolo: "person.fill" });
  });

  it("la tarjeta: su plantilla o «Tu color», con el texto que se lee", () => {
    expect(aspectoTarjeta({ ...PERFIL_DE_FABRICA, tarjeta: "snow" })).toEqual({ fondo: "#FFFFFF", texto: "#1C1C1E" });
    expect(aspectoTarjeta(PERFIL_DE_FABRICA).fondo).toBe("#6366F1");
    expect(aspectoTarjeta({ ...PERFIL_DE_FABRICA, color: "#F59E0B" }).fondo).toBe("#F59E0B");
    // Sin degradado: toda plantilla da un solo color.
    for (const id of Object.keys(PLANTILLAS)) expect(aspectoTarjeta({ ...PERFIL_DE_FABRICA, tarjeta: id }).fondo, id).toMatch(/^#[0-9A-F]{6}$/i);
    expect(textoSobre("#0B1026")).toBe("#FFFFFF");
    expect(textoSobre("#FDE68A")).toBe("#1C1C1E");
  });
});
