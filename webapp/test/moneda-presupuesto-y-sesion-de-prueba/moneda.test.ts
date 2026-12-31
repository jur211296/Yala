/**
 * La moneda del presupuesto (YAL-918, PRE-22): al crear se propone la principal de la persona, o la de la cuenta si es una sola; la que
 * se elige a mano se queda; y al cambiarla, los gastos y el límite pasan a ella al cambio de hoy.
 */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import type { DetalleDePresupuesto, ListaDePresupuestos } from "../../src/worker/lecturas/presupuestos";
import { BASE, world } from "../fakes";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
vi.mock("../../src/client/app/Hoja", () => ({ Hoja: ({ children }: { children: unknown }) => children }));
vi.mock("../../src/client/app/PlanGratis/LimiteDelPlan", () => ({ useLimite: () => "cabe", limiteAlGuardar: () => null, LimiteDelPlan: () => null }));

/* eslint-disable @typescript-eslint/no-explicit-any */
const de = async (f: string) => (await import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href)) as any;
let hoja: any, asistente: any, moneda: any, prefs: any, inicial: any;
beforeAll(async () => {
  [hoja, asistente, moneda, prefs, inicial] = await Promise.all(["PresupuestoDetalle.tsx", "presupuestos/Asistente.tsx", "presupuestos/moneda.ts", "preferencias.ts", "yala-ia/inicial.ts"].map(de));
});
beforeEach(() => prefs.anotarPreferencia({ divisa: "EUR" }));

const nada = () => undefined;
const elegida = (html: string) => /<option[^>]*selected=""[^>]*value="(\w+)"|<option[^>]*value="(\w+)"[^>]*selected=""/.exec(html)?.slice(1).find(Boolean);
const formulario = (o: object) => elegida(renderToStaticMarkup(createElement(hoja.HojaFormPresupuesto, { id: null, onCerrar: nada, onGuardado: nada, ...o })));

describe("la que se propone", () => {
  it("principal en euros y sin presupuestos: euros, en el formulario y en el asistente", () => {
    const divisa = hoja.divisaDeUnoNuevo(undefined);
    expect(divisa).toBe("EUR");
    expect(formulario({ divisa, inicial: {} })).toBe("EUR");
    expect(asistente.respuestasIniciales("2026-12-31", divisa, "monthly").divisa).toBe("EUR");
  });
  it("con una sola cuenta en dólares, dólares; con dos o ninguna, vuelve la principal", () => {
    const con = (...deLasCuentas: string[]) => moneda.divisaConCuentas({ actual: "EUR", elegida: false, propuesta: "EUR", deLasCuentas });
    expect([con("USD"), con("USD", "PEN"), con()]).toEqual(["USD", "EUR", "EUR"]);
  });
  it("la elegida a mano no la pisa ninguna cuenta", () => {
    expect(moneda.divisaConCuentas({ actual: "PEN", elegida: true, propuesta: "EUR", deLasCuentas: ["USD"] })).toBe("PEN");
  });
  it("desde Yala IA: la dicha en la frase, o la principal si no dijo ninguna", () => {
    expect(formulario({ divisa: "EUR", inicial: inicial.presupuestoInicial({ monto: 500, divisa: "PEN" }) })).toBe("PEN");
    expect(formulario({ divisa: "EUR", inicial: inicial.presupuestoInicial({ monto: 500 }) })).toBe("EUR");
  });
});

describe("al cambiarla, el límite se convierte", () => {
  const tasas: Record<string, number> = { "PEN>USD": 0.25, "PEN>EUR": 0.2 };
  const tasaDe = async (a: string, b: string) => tasas[`${a}>${b}`] ?? null;
  const de500 = { texto: "500", divisa: "PEN" };
  it("500 soles recién escritos pasan a 125 dólares o 100 euros, y de vuelta a 500", async () => {
    expect(await moneda.limiteEn("USD", de500, tasaDe)).toBe("125");
    expect(await moneda.limiteEn("EUR", de500, tasaDe)).toBe("100");
    expect(await moneda.limiteEn("PEN", de500, tasaDe)).toBe("500");
    expect(moneda.limiteConvertido(500, 0.27027)).toBe("135.14");
  });
  it("sin límite escrito no pide nada; sin tasa falla y no deja el número en otra moneda", async () => {
    expect(await moneda.limiteEn("USD", { texto: "", divisa: "PEN" }, () => Promise.reject(new Error("no")))).toBe("");
    await expect(moneda.limiteEn("JPY", de500, tasaDe)).rejects.toThrow();
  });
});

describe("lo guardado", () => {
  const ID = (p: string) => `${p.repeat(8)}-0000-4000-8000-000000000001`;
  const [SOLES, DOLARES, CAT, SUB, PRE] = ["a", "b", "c", "d", "e"].map(ID) as [string, string, string, string, string];
  it("un presupuesto en dólares enseña lo mismo en la lista, el detalle y el asistente, con la tasa que convierte el límite", async () => {
    const w = await world();
    const s = w.supabase;
    const ana = s.addUser({ email: "ana@yala.test" });
    s.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    s.seed("exchange_rates", ana, [{ sync_id: ID("f"), date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2027-01-15T06:00:00Z" }]);
    s.seed("accounts", ana, [[SOLES, "PEN"], [DOLARES, "USD"]].map(([sync_id, currency_code]) => ({ sync_id, name: currency_code, currency_code, type: "General", is_archived: false })));
    s.seed("categories", ana, [{ sync_id: CAT, name: "Comida", is_income: false, icon_name: "fork.knife", color_hex: "#F59E0B", is_visible: true }]);
    s.seed("subcategories", ana, [{ sync_id: SUB, name: "Súper", category_ref: CAT, icon_name: "cart", color_hex: null, is_visible: true }]);
    s.seed("budgets", ana, [{
      sync_id: PRE, name: "Comida", currency_code: "USD", limit_amount: "125.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true,
      include_shared_expenses: true, is_favorite: false, favorite_order: 0, limit_rule: null, limit_rule_percent: null, alert_enabled: false, alert_thresholds: null, created_at: "2026-05-01T12:00:00Z",
    }]);
    s.seed("tx_items", ana, [[SOLES, "PEN", -200], [DOLARES, "USD", -30]].map(([account_ref, currency_code, amount], i) => ({
      sync_id: ID(String(i + 1)), date: "2027-01-10T17:00:00Z", amount, currency_code, account_ref, subcategory_ref: SUB, category_ref: CAT, tag_refs: [], note: null, merchant: null, transaction_type: "expense",
      amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null,
    })));
    await w.socialLogin(ana);
    const leer = async <T>(ruta: string) => (await (await w.browser.request(ruta, { headers: { Origin: BASE } })).json()) as T;
    // S/ 200 a 4 son $ 50, más $ 30: $ 80 de $ 125.
    const fila = (await leer<ListaDePresupuestos>("/api/presupuestos")).presupuestos[0]!;
    expect(fila).toMatchObject({ divisa: "USD", gastado: 80, limite: 125, restante: 45 });
    const { presupuesto } = await leer<{ presupuesto: DetalleDePresupuesto }>(`/api/presupuestos/detalle?id=${PRE}`);
    expect(presupuesto).toMatchObject({ divisa: "USD", gastado: 80, limite: 125 });
    expect((await leer<{ total: number }>("/api/presupuestos/gastado?periodo=mensual&desplazamiento=0&divisa=USD")).total).toBe(80);
    const { tasa } = await leer<{ tasa: number }>("/api/tasa?de=PEN&a=USD&dia=2027-01-15");
    expect(moneda.limiteConvertido(500, tasa)).toBe("125");
  });
  it("al editar solo la moneda, se manda con su límite convertido", () => {
    const b = { nombre: "Comida", limite: "500", divisa: "PEN", periodo: "monthly", desde: "", hasta: "", cuentas: [], subcategorias: [], etiquetas: [], naturalezas: [], regla: "fijo", porcentaje: "20", activo: true, conGrupos: true, alertas: [] };
    expect(hoja.datosDePresupuesto({ ...b, divisa: "USD", limite: "125" }, b)).toEqual({ divisa: "USD", limite: 125 });
  });
});
