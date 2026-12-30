/**
 * AJU-05: elegir la moneda principal y las secundarias desde la web, con la confirmación del iPhone. Lo que fija: qué se escribe,
 * que el total pasa a la moneda nueva con los mismos registros, que la nueva sale de las secundarias, y qué pasa sin web9_18.
 */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { abrir } from "./nube";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const CAMBIAR = "/api/divisas/guardar";

describe("la moneda principal", () => {
  it("de soles a dólares: el total cambia de moneda y ningún registro se reescribe", async () => {
    const n = await abrir();
    const antes = (await n.leer("/api/cuentas"))[1];
    expect(antes.divisa).toBe("PEN");
    expect(await n.pedir(CAMBIAR, { principal: "USD" })).toEqual([200, { principal: "USD" }]);
    expect(n.llamadas).toEqual([{ fn: "web_apply_pref", args: { p_key: "defaultCurrencyCode", p_value: "USD", p_hlc: expect.stringMatching(/^2027-01-15T/) } }]);
    const despues = (await n.leer("/api/cuentas"))[1];
    expect(despues.divisa).toBe("USD");
    expect((await n.leer("/api/panel"))[1].divisa_preferida ?? despues.divisa).toBe("USD");
  });

  it("la vista previa es el saldo al cambio de hoy: 1 USD = 4 PEN", async () => {
    const n = await abrir();
    const { saldoEn } = await cargar("ElegirMoneda.tsx");
    const saldo = (await n.leer("/api/cuentas"))[1].saldo.importe as number;
    const d = (await n.leer("/api/divisas"))[1];
    expect(saldoEn(saldo, d.tasas, "USD")).toBeCloseTo(saldo / 4, 6);
    // Sin tasa no se inventa una cifra.
    expect(saldoEn(saldo, [], "USD")).toBeNull();
  });

  it("si era secundaria, sale de ahí; y si ese paso falla, el cambio queda hecho", async () => {
    const n = await abrir({ secundarias: "USD,EUR" });
    await n.pedir(CAMBIAR, { principal: "USD" });
    expect([n.pref("defaultCurrencyCode"), n.pref("secondaryCurrencies")]).toEqual(["USD", "EUR"]);
    const viejo = await abrir({ secundarias: "USD,EUR", sin9_18: true });
    expect((await viejo.pedir(CAMBIAR, { principal: "USD" }))[0]).toBe(200);
    expect((await viejo.leer("/api/divisas"))[1]).toMatchObject({ principal: "USD", secundarias: ["EUR"] });
  });

  it("una que no existe no se guarda; una cuenta solo de Grupos, tampoco", async () => {
    const n = await abrir();
    for (const principal of ["XXX", "usd", "", 7, null, "constructor"]) expect(await n.pedir(CAMBIAR, { principal }), String(principal)).toEqual([400, { error: "entrada", campo: "divisa" }]);
    expect(await n.pedir(CAMBIAR, { principal: "USD", secundarias: ["EUR"] })).toEqual([400, { error: "entrada", campo: "divisa" }]);
    expect(n.llamadas).toEqual([]);
    expect(await (await abrir({ kind: "groups_only" })).pedir(CAMBIAR, { principal: "USD" })).toEqual([409, { error: "solo_grupos" }]);
  });

  it("si la base la rechaza porque la cuenta vuelve a iCloud, se dice y no se toca nada", async () => {
    const n = await abrir({ secundarias: "USD" });
    n.forzar("web_apply_pref", () => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }));
    expect(await n.pedir(CAMBIAR, { principal: "USD" })).toEqual([409, { error: "cuenta_en_reversa" }]);
    expect([n.pref("defaultCurrencyCode"), n.pref("secondaryCurrencies")]).toEqual(["PEN", "USD"]);
  });
});

describe("las secundarias", () => {
  it("hasta dos, en su orden; y ninguna", async () => {
    const n = await abrir();
    expect(await n.pedir(CAMBIAR, { secundarias: ["USD", "EUR"] })).toEqual([200, { secundarias: ["USD", "EUR"] }]);
    expect(n.pref("secondaryCurrencies")).toBe("USD,EUR");
    expect((await n.leer("/api/divisas"))[1].secundarias).toEqual(["USD", "EUR"]);
    await n.pedir(CAMBIAR, { secundarias: [] });
    expect(n.pref("secondaryCurrencies")).toBe("");
  });

  it("ni tres, ni repetidas, ni la principal, ni una que no existe", async () => {
    const n = await abrir();
    for (const secundarias of [["USD", "EUR", "GBP"], ["USD", "USD"], ["PEN"], ["XXX"], "USD", undefined]) {
      expect(await n.pedir(CAMBIAR, { secundarias }), JSON.stringify(secundarias)).toEqual([400, { error: "entrada", campo: "secundarias" }]);
    }
    expect(n.llamadas).toEqual([]);
  });

  it("sin web9_18 se siguen leyendo y no se guarda nada", async () => {
    const n = await abrir({ sin9_18: true, secundarias: "USD" });
    expect(await n.pedir(CAMBIAR, { secundarias: ["EUR"] })).toEqual([409, { error: "escritura_apagada" }]);
    expect((await n.leer("/api/divisas"))[1].secundarias).toEqual(["USD"]);
  });
});

describe("lo que se ve", () => {
  it("los cuatro efectos del iPhone, con las dos monedas", async () => {
    const { EfectosDelCambio } = await cargar("ElegirMoneda.tsx");
    const html = renderToStaticMarkup(createElement(EfectosDelCambio, { de: "PEN", a: "EUR" })).replace(/<[^>]+>/g, "|").replace(/\|+/g, "|");
    for (const x of ["se verán en EUR", "tipo de cambio de su día", "conserva la moneda", "volver a PEN"]) expect(html).toContain(x);
  });

  it("recomienda la de tu región y dólares, euros y libras, sin repetir", async () => {
    const { recomendadas } = await cargar("ElegirMoneda.tsx");
    expect([recomendadas("PEN"), recomendadas("EUR")]).toEqual([["PEN", "USD", "EUR", "GBP"], ["EUR", "USD", "GBP"]]);
  });
});
