/** AJU-09 y AJU-10: «Qué incluye Yala Pro» y la oferta con su último día, antes del camino al iPhone; y que las cifras son las de la app. */
import { readFileSync } from "node:fs";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, describe, expect, it } from "vitest";
import { LIMITE_CUENTAS, LIMITE_PRESUPUESTOS, PRUEBA_FOTOS, PRUEBA_VOZ } from "../../src/client/app/planGratis";
import { ofertaDeHoy, tituloDeOferta } from "../../src/client/app/PlanGratis/oferta";
import { abrir } from "./nube";

const RAIZ = new URL("../../../", import.meta.url);
const fuente = (f: string) => readFileSync(new URL(f, RAIZ), "utf8");
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);

beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
});

describe("las cifras son las de la app y las del gateway", () => {
  it("cuentas, presupuestos y pruebas", () => {
    const app = fuente("Yala/App/Services/FeatureGateService.swift");
    expect(/case \.accounts: return (\d+)/.exec(app)![1]).toBe(String(LIMITE_CUENTAS));
    expect(/case \.budgets: return (\d+)/.exec(app)![1]).toBe(String(LIMITE_PRESUPUESTOS));
    const free = /\n {2}free: \{[\s\S]*?\n {2}\}/.exec(fuente("gateway/src/policy.ts"))![0];
    expect(/voice: \{ trial: (\d+)/.exec(free)![1]).toBe(String(PRUEBA_VOZ));
    expect(/vision: \{ trial: (\d+)/.exec(free)![1]).toBe(String(PRUEBA_FOTOS));
  });

  it("temas e iconos", async () => {
    const { TEMAS, ICONOS } = await cargar("PlanGratis/TablaPro.tsx");
    const casos = (enumerado: string, f: string) => {
      const s = fuente(f);
      const cuerpo = s.slice(s.indexOf(`enum ${enumerado}`));
      return { todos: (cuerpo.slice(0, cuerpo.indexOf("var id")).match(/^ {4}case /gm) ?? []).length, cuerpo };
    };
    const temas = casos("AppTheme:", "Yala/App/Views/Shared/UIHelpers.swift");
    expect(TEMAS).toEqual({ todos: temas.todos, gratis: /case ([^:]+): return false/.exec(temas.cuerpo.slice(temas.cuerpo.indexOf("var isPro")))![1]!.split(",").length });
    const iconos = casos("AppIconOption:", "Yala/App/Views/Settings/AppIconSettingsView.swift");
    expect(ICONOS).toEqual({ todos: iconos.todos, gratis: /case ([^:]+): return false/.exec(iconos.cuerpo.slice(iconos.cuerpo.indexOf("var isPremium")))![1]!.split(",").length });
  });

  it("las filas son las de la app, en su orden", async () => {
    const { gruposDePro } = await cargar("PlanGratis/TablaPro.tsx");
    const nombres = new Map(fuente("Yala/Resources/es.lproj/OfertaProBeneficios.strings").match(/^"ofertaProBeneficios\.row\..*$/gm)!.map((l) => [/row\.(\w+)/.exec(l)![1], /= "(.*)";/.exec(l)![1]]));
    const logica = fuente("Yala/App/Views/Subscription/OfertaProBeneficios/OfertaProBeneficiosLogic.swift");
    const enLaApp = [...logica.matchAll(/Row\(id: "(\w+)"/g)].map((m) => nombres.get(m[1]));
    expect(enLaApp.length).toBeGreaterThan(0);
    expect(gruposDePro().flatMap((g: { filas: { titulo: string }[] }) => g.filas.map((f) => f.titulo))).toEqual(enLaApp);
  });
});

describe("el candado enseña primero lo que se compra", () => {
  it("la tabla va antes del código para el iPhone, y no hay compra en la web", async () => {
    const { CandadoProIPhone } = await cargar("CandadoProIPhone/CandadoProIPhone.tsx");
    const html = renderToStaticMarkup(createElement(CandadoProIPhone, {}));
    const orden = ["Qué incluye Yala Pro", "5 de prueba", "Sin límite", "cpi-qr", "https://yala-app.pe/pro"].map((x) => html.indexOf(x));
    expect(orden.every((x) => x >= 0)).toBe(true);
    expect([...orden].sort((a, b) => a - b)).toEqual(orden);
  });

  it("cada fila se lee entera con un lector de pantalla", async () => {
    const { TablaPro } = await cargar("PlanGratis/TablaPro.tsx");
    const html = renderToStaticMarkup(createElement(TablaPro));
    expect(html).toContain("Cuentas: gratis 4, Pro Sin límite");
    expect(html).toContain("Pregúntale cómo vas: gratis no, Pro sí");
  });

  it("el límite dice cuántas tienes y cuántas incluye", async () => {
    const { LimiteDelPlan, textoDeLimite } = await cargar("PlanGratis/LimiteDelPlan.tsx");
    const html = renderToStaticMarkup(createElement(LimiteDelPlan, { que: "cuentas", hay: 6 }));
    expect(html).toContain("Ya tienes 6 cuentas");
    expect(html).toContain("El plan gratis incluye 4.");
    expect(textoDeLimite("presupuestos")).toBe("Ya tienes 3 presupuestos. El plan gratis incluye 3. Los que ya tienes siguen funcionando igual.");
  });
});

describe("la oferta de hoy", () => {
  const campana = (over: object = {}) => ({ id: "vuelve", title: { es: "Vuelve a Pro", en: "Come back" }, audience: ["hadPro"], moments: ["proPage"], startsOn: "2027-01-10", endsOn: "2027-01-31", ...over });
  const gateway = (r: () => unknown) => ({ env: { GATEWAY_WEB_AI: { proCampaigns: async () => r() } } as never });

  it("sale con su título y sus días a quien tuvo Pro y hoy no", async () => {
    const n = await abrir({ pro: -3, ...gateway(() => [campana()]) });
    expect(await n.leer("/api/plan/oferta")).toEqual([200, { ofertas: [{ titulo: { es: "Vuelve a Pro", en: "Come back" }, desde: "2027-01-10", hasta: "2027-01-31" }] }]);
  });

  it("a quien paga, a quien nunca lo tuvo y a quien se lo devolvieron, no; ni la de otro público, ni si el gateway falla o es viejo", async () => {
    const nada = [200, { ofertas: [] }];
    for (const pro of [30, undefined, -Infinity]) expect(await (await abrir({ pro, ...gateway(() => [campana()]) })).leer("/api/plan/oferta"), String(pro)).toEqual(nada);
    for (const r of [() => [campana({ audience: ["hasPro"] }), campana({ moments: ["panelNotice"] }), campana({ endsOn: "pronto" }), null], () => ({}), () => { throw new Error("red"); }]) {
      expect(await (await abrir({ pro: -3, ...gateway(r) })).leer("/api/plan/oferta")).toEqual(nada);
    }
    expect(await (await abrir({ pro: -3, env: { GATEWAY_WEB_AI: {} } as never })).leer("/api/plan/oferta")).toEqual(nada);
  });

  it("se enseña solo entre sus dos días, los dos incluidos, y en tu idioma", () => {
    const o = { titulo: { es: "Hola", en: "Hi", "pt-BR": "Oi" }, desde: "2027-01-10", hasta: "2027-01-31" };
    expect(["2027-01-09", "2027-01-10", "2027-01-31", "2027-02-01"].map((d) => ofertaDeHoy([o], d) !== null)).toEqual([false, true, true, false]);
    expect(["es-AR", "pt-BR", "de", "en-GB"].map((l) => tituloDeOferta(o, l))).toEqual(["Hola", "Oi", "Hi", "Hi"]);
  });
});
