/** La primera vez en la web, con lo de `2026-12-29-paridad-bienvenida` (YAL-882): AJU-24, AJU-25 y PANEL-48. */
import { readFileSync } from "node:fs";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { LANGS } from "../../src/client/i18n";
import { TEXTOS as PASOS_TXT } from "../../src/client/i18n/areas/primeros-pasos";
import { COMPLETAR_ALTA, leerAlta, paqueteDelAlta } from "../../src/worker/onboarding";
import { cuentaDeGastos, cuentaDelAlta, PASOS_DEL_ALTA } from "../../src/client/app/alta";

vi.setConfig({ testTimeout: 30_000 });
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const fuente = (f: string) => readFileSync(new URL(`../../../${f}`, import.meta.url), "utf8");

const AHORA = Date.parse("2026-12-30T15:00:00Z");
const DATOS = { divisa: "PEN", cuentas: [{ nombre: "Visa", tipo: "Tarjeta de crédito", saldo: -350.5 }], categorias: true, idioma: "es", zona: "America/Lima" };

/** Termina el alta con una nube que apunta lo que se le pide. */
async function completar(cuerpo: unknown, falla?: string) {
  const llamadas: { fn: string; args: Record<string, unknown> }[] = [];
  let n = 0;
  const rpc = async (fn: string, args: Record<string, unknown>) => {
    llamadas.push({ fn, args });
    if (falla && args.p_key === falla) return { ok: false as const, error: "upstream" as const };
    return { ok: true as const, value: fn === "web_onboarding_seed" ? { state: "creada" } : { applied: true } };
  };
  const r = await COMPLETAR_ALTA.escribir({ alta: { dispositivo: "web:abcdef", proveedor: "google" }, cuerpo, nowMs: AHORA, rpc, reloj: { siguiente: () => `hlc-${++n}` } } as never);
  return { r, llamadas, prefs: llamadas.filter((l) => l.fn === "web_apply_pref").map((l) => [l.args.p_key, l.args.p_value]) };
}

describe("AJU-24 · el alta pregunta lo que la app", () => {
  it("nombre, para qué, moneda, cuentas y categorías, en el orden de la app", () => {
    expect([...PASOS_DEL_ALTA]).toEqual(["nombre", "para_que", "divisa", "cuentas", "categorias"]);
    const swift = fuente("Yala/App/Logic/OnboardingStepPlan.swift");
    const casos = [...swift.matchAll(/^    case (\w+) = \d/gm)].map((m) => m[1]);
    expect(casos.filter((c) => ["name", "purpose", "currencyName", "categories"].includes(c!))).toEqual(["name", "purpose", "currencyName", "categories"]);
  });

  it("guarda el nombre y «Solo gastos» en la cuenta, después de la moneda", async () => {
    const { r, prefs } = await completar({ ...DATOS, nombre: "  Ana  María ", solo_gastos: false });
    expect(r).toMatchObject({ ok: true, status: 201 });
    expect(prefs).toEqual([["defaultCurrencyCode", "PEN"], ["userName", "Ana María"], ["expensesOnlyMode", "false"]]);
  });

  it("«Solo anotar mis gastos»: el modo encendido y la cuenta sin saldo inicial, aunque llegue uno", async () => {
    const { llamadas, prefs } = await completar({ ...DATOS, cuentas: [{ nombre: "Gastos", tipo: "General", saldo: 900 }], nombre: "", solo_gastos: true });
    // Sin nombre no se escribe ninguno: queda el de la cuenta con la que entró.
    expect(prefs).toEqual([["defaultCurrencyCode", "PEN"], ["expensesOnlyMode", "true"]]);
    const filas = llamadas.at(-1)!.args.p_rows as { accounts: unknown[]; opening: unknown[] };
    expect([filas.accounts.length, filas.opening.length]).toEqual([1, 0]);
    expect(cuentaDeGastos("PEN")).toMatch(/^Gastos · Sol/);
  });

  it("una página de antes, sin nombre ni modo, sigue terminando el alta igual", async () => {
    const { r, prefs } = await completar(DATOS);
    expect(r.ok).toBe(true);
    expect(prefs).toEqual([["defaultCurrencyCode", "PEN"]]);
  });

  it("si una preferencia no se guarda, no se crea ninguna cuenta: al repetir vale lo último que se eligió", async () => {
    const { r, llamadas } = await completar({ ...DATOS, nombre: "Ana", solo_gastos: true }, "expensesOnlyMode");
    expect(r.ok).toBe(false);
    expect(llamadas.map((l) => l.fn)).not.toContain("web_onboarding_seed");
    // La semilla va la última: es lo que cierra el alta.
    expect((await completar(DATOS)).llamadas.at(-1)!.fn).toBe("web_onboarding_seed");
  });

  it("un nombre que la nube no admite no entra", () => {
    expect(leerAlta({ ...DATOS, nombre: "a".repeat(61) })).toMatchObject({ ok: false, campo: "nombre_persona" });
    expect(leerAlta({ ...DATOS, nombre: 7 })).toMatchObject({ ok: false, campo: "nombre_persona" });
    expect(leerAlta({ ...DATOS, solo_gastos: "si" })).toMatchObject({ ok: false, campo: "solo_gastos" });
  });

  it("la tarjeta de crédito: se escribe lo que se debe y el saldo inicial va en negativo", () => {
    expect(cuentaDelAlta({ nombre: " Visa ", tipo: "Tarjeta de crédito", saldo: "350,50" })).toEqual({ nombre: "Visa", tipo: "Tarjeta de crédito", saldo: -350.5 });
    expect(cuentaDelAlta({ nombre: "Visa", tipo: "Tarjeta de crédito", saldo: "-350.50" }).saldo).toBe(-350.5);
    expect(Object.is(cuentaDelAlta({ nombre: "Visa", tipo: "Tarjeta de crédito", saldo: "" }).saldo, 0)).toBe(true);
    expect(cuentaDelAlta({ nombre: "BCP", tipo: "Cuenta corriente", saldo: "350.50" }).saldo).toBe(350.5);
    const v = leerAlta(DATOS);
    if (!v.ok) throw new Error(v.campo);
    const p = paqueteDelAlta(v.v, AHORA);
    expect(p.accounts[0]!.fields).toMatchObject({ type: { type: "Tarjeta de crédito" }, icon_name: { icon_name: "creditcard" } });
    expect(JSON.stringify(p.accounts[0]!.fields)).toMatch(/"credit_card_payment_day":1/);
    expect(p.opening[0]!.fields.money).toMatchObject({ amount: "-350.5000" });
  });
});

interface Estado {
  empezo: boolean;
  cerrada: boolean;
  dinero: boolean;
}
const P = (await cargar("pasos.ts")) as {
  PASOS: readonly string[];
  anotarPasos: (c: Partial<Estado>) => Estado;
  avance: (h: Record<string, boolean>) => { actual: string | null; numero: number };
  estadoDePasos: () => Estado;
  vePasos: (e: Estado, sin: boolean) => boolean;
};
const permisos = (await cargar("yala-ia/permisos.ts")) as { fijarQuienEs: (q: object) => void };
const entra = (persona: string) => permisos.fijarQuienEs({ persona, soloGrupos: false, equipoCompartido: false });

describe("AJU-25 · primeros pasos y tutoriales", () => {
  beforeEach(() => {
    const m = new Map<string, string>();
    const almacen = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v) };
    vi.stubGlobal("window", { localStorage: almacen, sessionStorage: almacen });
  });

  it("los de la app, en su orden, menos el de la pantalla de inicio", () => {
    const swift = fuente("Yala/App/Models/SetupStep.swift");
    const NOMBRE: Record<string, string> = { firstAccount: "cuenta", firstExpense: "registro", firstBudget: "presupuesto", scheduledPayment: "pagos", groups: "grupo", whereMoneyGoes: "dinero", homeScreen: "" };
    const mazo = /static let deck: \[SetupStepID\] = \[([^\]]*)\]/.exec(swift)![1]!;
    expect([...mazo.matchAll(/\.(\w+)/g)].map((m) => NOMBRE[m[1]!]).filter(Boolean)).toEqual([...P.PASOS]);
  });

  it("los ve quien empieza sin registros, le siguen tras el primero y se van al cerrarlos; quien ya usaba la web, no", () => {
    entra("veterana");
    expect(P.vePasos(P.estadoDePasos(), false)).toBe(false);
    entra("nueva");
    expect(P.vePasos(P.estadoDePasos(), true)).toBe(true);
    P.anotarPasos({ empezo: true });
    expect(P.vePasos(P.estadoDePasos(), false)).toBe(true);
    P.anotarPasos({ cerrada: true });
    expect(P.vePasos(P.estadoDePasos(), false)).toBe(false);
    expect(P.vePasos(P.estadoDePasos(), true)).toBe(false);
  });

  it("el de ahora es el primero que falta, aunque se hagan salteados", () => {
    const h = (si: string[]) => Object.fromEntries(P.PASOS.map((p) => [p, si.includes(p)]));
    expect(P.avance(h([]))).toEqual({ actual: "cuenta", numero: 1 });
    expect(P.avance(h(["cuenta", "presupuesto"]))).toEqual({ actual: "registro", numero: 2 });
    expect(P.avance(h([...P.PASOS])).actual).toBeNull();
  });

  it("Ayuda abre las guías de la web de Yala; fuera del español avisa de que están en español", async () => {
    const { Ayuda } = (await cargar("ajustes/Listas.tsx")) as { Ayuda: () => null };
    const html = renderToStaticMarkup(createElement(Ayuda));
    expect(html).toMatch(/href="https:\/\/yala-app\.pe\/guias\/"[^>]*target="_blank"/);
    expect(html).toContain("Tutoriales");
    const enEspanol: Partial<Record<string, RegExp>> = { en: /Spanish/, "en-GB": /Spanish/, de: /Spanisch/, fr: /espagnol/, it: /spagnolo/, ja: /スペイン語/, nl: /Spaans/, pl: /hiszpańsku/, pt: /espanhol/, "pt-BR": /espanhol/, "pt-PT": /espanhol/, "zh-Hans": /西班牙语/ };
    for (const { code } of LANGS) if (!code.startsWith("es")) expect(PASOS_TXT[code].aprendeNota, code).toMatch(enEspanol[code]!);
  });
});

describe("PANEL-48 · sin cuentas, se crea aquí", () => {
  it("con registros y sin ninguna cuenta, el Panel ofrece «Crear cuenta»", async () => {
    const { SinCuentas } = (await cargar("PrimerosPasos.tsx")) as { SinCuentas: (p: { divisa: string; onCuenta: () => void }) => null };
    const html = renderToStaticMarkup(createElement(SinCuentas, { divisa: "PEN", onCuenta: () => undefined }));
    expect(html).toMatch(/<button[^>]*>Crear cuenta<\/button>/);
    expect(html).not.toMatch(/iPhone/);
    expect(fuente("webapp/src/client/app/Panel.tsx")).toContain("<SinCuentas divisa={total.divisa}");
  });

  it("ningún idioma manda ya a crearlas en el iPhone", () => {
    for (const f of ["es", "es-AR", "en", "de", "fr", "it", "ja", "nl", "pl", "pt-BR", "pt-PT", "zh-Hans"]) expect(fuente(`webapp/src/client/i18n/${f}.ts`), f).not.toMatch(/sinCuentas:/);
  });
});
