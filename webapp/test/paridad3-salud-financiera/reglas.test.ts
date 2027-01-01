/** Las reglas de YAL-893 con los casos que comparte el iPhone (`casos.json`): el límite propuesto, el redondeo, la «X» y el anillo. */
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import { alVolver, cerrar, guardarCierre, leerCierre, oculta } from "../../src/client/app/cierreDeCambio";
import { dondeMasPesa, periodosAnteriores, propuestaDeLimite, redondearHaciaArriba } from "../../src/worker/lecturas/saludMejoras";
import type { BudgetRow } from "../../../shared-core/src/logic/types";
import { monedaDeSiempre, queCambia, type SinCuenta } from "../../src/worker/escrituraSinCuenta";
import casos from "./casos.json";

vi.setConfig({ testTimeout: 30_000 });
const cargar = (f: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href);

describe("PANEL-28 · un límite más real", () => {
  it.each(casos.limite)("$que", ({ historial, limite, propuesta }) => {
    expect(propuestaDeLimite(historial, limite)).toEqual(propuesta);
  });
  it("redondea de 10 en 10, de 50 en 50 y de 100 en 100", () => {
    for (const [de, a] of casos.redondeo as [number, number][]) expect(redondearHaciaArriba(de), String(de)).toBe(a);
  });
  it("mira los 4 períodos completos de antes, y ninguno anterior a su creación", () => {
    const b = (period_type: string) => ({ period_type }) as BudgetRow;
    expect(periodosAnteriores(b("monthly"), null, "2026-03-17", "UTC", 2).map((p) => p.desde)).toEqual(["2026-02-01", "2026-01-01", "2025-12-01", "2025-11-01"]);
    // El de la creación cuenta, aunque se creara a mitad.
    expect(periodosAnteriores(b("monthly"), "2026-01-20", "2026-03-17", "UTC", 2).map((p) => p.desde)).toEqual(["2026-02-01", "2026-01-01"]);
    expect(periodosAnteriores(b("weekly"), null, "2026-03-17", "UTC", 2).map((p) => p.desde)).toEqual(["2026-03-09", "2026-03-02", "2026-02-23", "2026-02-16"]);
    expect(periodosAnteriores(b("unique"), null, "2026-03-17", "UTC", 2)).toEqual([]);
  });
  it("lo que más pesa: tres, de más a menos, sin las que quedaron en nada", () => {
    const r = (nombre: string, importe: number) => ({ nombre, importe, id: nombre });
    expect(dondeMasPesa([r("Café", 20), r("Cenas", 300), r("Nada", 0), r("Super", 80), r("Pan", 80)]).map((x) => x.nombre)).toEqual(["Cenas", "Pan", "Super"]);
  });
});

describe("PANEL-29 · la «X» de la tarjeta de tipo de cambio", () => {
  const resumen = (usd: number, eur = 4) => ({ divisa: "PEN", dominante: "USD", filas: [{ divisa: "USD", tasa_hoy: usd }, { divisa: "EUR", tasa_hoy: eur }] });
  it.each(casos.cambio)("$que", ({ cerrada, ahora, oculta: si }) => {
    expect(oculta(cerrar(resumen(cerrada), null), resumen(ahora))).toBe(si);
  });
  it("sin cerrarla se ve; con otra moneda principal, también", () => {
    expect(oculta(null, resumen(3.5))).toBe(false);
    expect(oculta(cerrar(resumen(3.5), null), { ...resumen(3.5), divisa: "MXN" })).toBe(false);
  });
  it("cerrar los euros no devuelve los dólares que ya se cerraron", () => {
    const c = cerrar({ divisa: "PEN", dominante: "EUR", filas: [{ divisa: "EUR", tasa_hoy: 4 }] }, cerrar({ divisa: "PEN", dominante: "USD", filas: [{ divisa: "USD", tasa_hoy: 3.5 }] }, null));
    expect(c.tasas).toEqual({ USD: 3.5, EUR: 4 });
  });
  it("al volver se olvida la divisa que la trajo: ya no entra y sale sola", () => {
    const c = cerrar(resumen(3.5), null);
    const queda = alVolver(c, resumen(3.6));
    expect(queda).toEqual({ divisa: "PEN", tasas: { EUR: 4 } });
    expect(oculta(queda, resumen(3.5))).toBe(false);
  });
  it("se guarda por persona, y un guardado roto es no haberla cerrado", () => {
    const m = new Map<string, string>();
    const a = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
    const c = cerrar(resumen(3.5), null);
    guardarCierre(a, "ana", c);
    expect([leerCierre(a, "ana"), leerCierre(a, "luis")]).toEqual([c, null]);
    guardarCierre(a, "ana", null);
    expect(leerCierre(a, "ana")).toBeNull();
    m.set("yala.panel.cambio.ana", "{roto");
    expect(leerCierre(a, "ana")).toBeNull();
    m.set("yala.panel.cambio.ana", '{"divisa":"PEN","tasas":{"USD":"3.5"}}');
    expect(leerCierre(a, "ana")).toEqual({ divisa: "PEN", tasas: {} });
  });
});

describe("PANEL-49 · el anillo", () => {
  it("de índigo a rosa: una nota de 70 lleva un 60 % de rosa", async () => {
    const { tinteDe } = (await cargar("SaludFinanciera.tsx")) as { tinteDe: (n: number) => string };
    for (const [nota, rosa] of casos.anillo as [number, number][]) expect(tinteDe(nota)).toBe(`color-mix(in oklab, var(--nota-alta), var(--nota-baja) ${rosa}%)`);
  });
  it("sus dos extremos están en los cuatro temas gratis y en lo común de los de Pro", () => {
    const css = readFileSync(new URL("../../src/client/styles.css", import.meta.url), "utf8");
    expect([...css.matchAll(/--nota-alta: (#\w+);\s+--nota-baja: (#\w+);/g)].map((m) => m[1])).toEqual(["#6155f5", "#6d7cff", "#6d7cff", "#6d7cff", "#6d7cff"]);
  });
});

describe("PANEL-34 · qué pasa al moverlos a una cuenta (`moveOutcome`)", () => {
  const t = (currency: string, o: Partial<SinCuenta> = {}) => ({ currency, blocked: null, partner_account: null, inside: false, ...o }) as SinCuenta;
  it("lo de otra moneda se convierte; una transferencia pasa tal cual; la que quedaría dentro se quita", () => {
    const tx = [t("PEN"), t("USD"), t("USD", { blocked: "transfer", partner_account: "wise" }), t("PEN", { blocked: "transfer", partner_account: "bcp" }), t("PEN", { blocked: "transfer", inside: true }), t("PEN", { blocked: "transfer", inside: true })];
    expect(queCambia(tx, { id: "bcp", divisa: "PEN" })).toEqual({ quedan: 3, convierte: 1, tal_cual: 1, quitadas: 3 });
  });
  it("propone antes las cuentas de la moneda que más se repite", () => {
    expect([monedaDeSiempre([t("USD"), t("PEN"), t("PEN")]), monedaDeSiempre([t("USD"), t("PEN")]), monedaDeSiempre([])]).toEqual(["PEN", "PEN", null]);
  });
});
