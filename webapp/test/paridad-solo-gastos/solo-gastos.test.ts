/**
 * «Solo gastos» en Cuentas, pagos y lo que se escribe (YAL-831). Cada `describe` es una diferencia de la auditoría de paridad
 * del 29-dic-2026, con su ejemplo. PANEL-30 se arregló en el iPhone: su prueba es
 * `YalaTests/ParidadSoloGastos/TarjetaDeCambioSoloGastosTests.swift`.
 */
import { afterEach, beforeAll, describe, expect, it } from "vitest";
import type { Favorito } from "../../src/client/app/api";
import { cambiosDeOrden, moverFavorito } from "../../src/client/app/api";
import { TEXTOS } from "../../src/client/i18n/areas/preferencias";
import { cifraDeCuenta } from "../../src/client/app/panel/cuentas";
import { favoritosALaVista, importeALaVista, ordenConOcultos, propuestaALaVista } from "../../src/client/app/soloGastos";
import type { Cuentas, DetalleDeCuenta } from "../../src/worker/lecturas/cuentas";
import type { MesDePagos } from "../../src/worker/lecturas/pagos";
import { world } from "../fakes";

const HOY = "2026-12-29";
const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};
const look = { icon_name: null, color_hex: null };
const cuenta = (s: string, o: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...o });
let n = 0;
const mov = (nota: string, dia: string, amount: number, cta: string, o: object = {}) => ({
  sync_id: id(`tx ${++n}`), date: `${dia}T17:00:00Z`, created_at: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id(amount > 0 ? "Sueldo" : "Comida"), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...o,
});
const INICIAL = { balance_adjustment_type: "initial_balance", category_ref: null };
const pago = (name: string, amount: number, dia: number, o: object = {}) => ({
  sync_id: id(`pago ${name}`), name, amount, currency_code: "PEN", transaction_type: "expense", account_ref: id("BCP"), subcategory_ref: null, payment_category: "recurring", is_recurring: true, is_active: true, recurrence_type: "monthly", recurrence_interval: 1,
  day_of_month: dia, selected_weekdays: null, yearly_month: null, yearly_day: null, end_date: null, last_paid_date: null, skipped_dates_raw: [], next_due_date: `2026-12-${dia}T05:00:00Z`, created_at: "2025-01-01T05:00:00Z", group_zone_id: null, ...o,
});

type Pedir = <T>(ruta: string, q?: Record<string, string>) => Promise<T>;
async function mundo(soloGastos: boolean, pagos: object[]): Promise<Pedir> {
  const w = await world();
  const ana = w.supabase.addUser({ email: `ana-${++n}@yala.test` });
  w.supabase.seed("accounts", ana, [
    cuenta("BCP"),
    cuenta("Visa", { type: "Tarjeta de crédito", credit_card_statement_day: 20, credit_card_payment_day: 5, credit_limit: 5000 }),
    cuenta("Visa dólares", { type: "Tarjeta de crédito", currency_code: "USD", parent_account_id: id("Visa") }),
    cuenta("Ahorro"),
  ]);
  w.supabase.seed("categories", ana, [
    { sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 1, ...look },
    { sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 2, ...look },
  ]);
  w.supabase.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: HOY, base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: `${HOY}T06:00:00Z` }]);
  w.supabase.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", expensesOnlyMode: String(soloGastos) }).map(([key, value]) => ({ key, value })));
  w.supabase.seed("tx_items", ana, [
    mov("Saldo inicial", "2026-11-01", 800, "BCP", INICIAL),
    mov("Noviembre", "2026-11-10", -100, "BCP"),
    mov("Sueldo", "2026-12-01", 1700, "BCP"),
    mov("Mercado", "2026-12-05", -220, "BCP"),
    mov("Cena", "2026-12-20", -100, "BCP"),
    // Una devolución resta de lo gastado; un traspaso no es gasto.
    mov("Devolución", "2026-12-21", 20, "BCP", { category_ref: id("Comida") }),
    mov("Traspaso", "2026-12-22", -100, "BCP", { balance_adjustment_type: "transfer", category_ref: null }),
    mov("Zapatillas", "2026-12-08", -240, "Visa"),
    mov("Curso", "2026-12-09", -10, "Visa dólares", { currency_code: "USD" }),
  ]);
  w.supabase.seed("scheduled_payments", ana, pagos as Record<string, unknown>[]);
  await w.socialLogin(ana);
  w.clock.now = Date.parse(`${HOY}T17:00:00Z`) / 1000;
  return async <T>(ruta: string, q: Record<string, string> = {}) => {
    const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as T;
  };
}

const PAGOS = [pago("Luz", 120, 30), pago("Sueldo", 5000, 30, { transaction_type: "income" }), pago("Viejo", 900, 15, { transaction_type: "income", is_active: false })];
let con: Pedir;
let sin: Pedir;
beforeAll(async () => {
  [con, sin] = [await mundo(true, PAGOS), await mundo(false, PAGOS)];
});

describe("cuenta con S/ 2,000 de saldo y S/ 300 gastados en el mes (CTA-24)", () => {
  const detalle = (pedir: Pedir, cta: string, q: Record<string, string> = {}) => pedir<DetalleDeCuenta>("/api/cuentas/detalle", { id: id(cta), ...q });

  it("en la lista, «Gastado» S/ 300 y no el saldo", async () => {
    const d = await con<Cuentas>("/api/cuentas", { gastado: "mes" });
    const bcp = d.cuentas.find((c) => c.nombre === "BCP")!;
    expect(bcp.saldo).toBe(2000);
    expect(cifraDeCuenta(bcp, true)).toEqual({ importe: 300, total: false });
  });
  it("en el detalle, S/ 300, la misma cifra que la lista, y la línea es lo gastado hasta cada día", async () => {
    const d = await detalle(con, "BCP");
    expect(d.solo_gastos).toBe(true);
    expect(cifraDeCuenta(d.cuenta!, true)).toEqual({ importe: 300, total: false });
    const [m] = d.miembros;
    expect(m!.serie[0]).toEqual({ dia: "2026-12-05", saldo: 220 });
    expect(m!.serie.find((p) => p.dia === "2026-12-20")?.saldo).toBe(320);
    expect(m!.serie.at(-1)).toEqual({ dia: HOY, saldo: 300 });
  });
  it("los últimos registros son solo gastos: ni el sueldo ni el traspaso", async () => {
    const notas = async (p: Pedir) => (await detalle(p, "BCP")).miembros[0]!.ultimos.map((m) => m.nota);
    expect(await notas(con)).toEqual(["Devolución", "Cena", "Mercado"]);
    expect(await notas(sin)).toEqual(["Traspaso", "Devolución", "Cena", "Mercado", "Sueldo"]);
  });
  it("otro período enseña lo suyo, y una cuenta sin gastos S/ 0 y ninguna línea", async () => {
    expect((await detalle(con, "BCP", { periodo: "pasado" })).cuenta!.gastado).toBe(100);
    const d = await detalle(con, "Ahorro");
    expect([d.cuenta!.gastado, d.miembros[0]!.serie]).toEqual([0, []]);
  });
  it("una tarjeta no trae estado de cuenta, y con dos monedas suma lo gastado en la principal", async () => {
    const d = await detalle(con, "Visa");
    expect(d.tarjeta).toBeNull();
    expect([d.cuenta!.gastado, d.cuenta!.lineas[0]!.gastado]).toEqual([240, 10]);
    expect(cifraDeCuenta(d.cuenta!, true)).toEqual({ importe: 280, total: true });
  });
  it("con el modo apagado, todo sigue igual: saldo, su línea y el estado de cuenta", async () => {
    const d = await detalle(sin, "BCP");
    expect(d.solo_gastos).toBe(false);
    expect(d.cuenta).toMatchObject({ saldo: 2000 });
    expect(d.cuenta!.gastado).toBeUndefined();
    expect(d.miembros[0]!.serie.at(-1)).toEqual({ dia: HOY, saldo: 2000 });
    expect((await detalle(sin, "Visa")).tarjeta?.tipo).toBe("estado");
  });
});

describe("sueldo planificado de S/ 5,000 (PAGO-40)", () => {
  it("con el modo no está en la lista, en «Por cobrar», en los pausados ni en el filtro", async () => {
    const d = await con<MesDePagos>("/api/pagos/mes");
    expect(d.solo_gastos).toBe(true);
    expect(d.fechas.map((f) => f.nombre)).toEqual(["Luz"]);
    expect(d.pausados).toEqual([]);
    expect(d.totales.todos).toMatchObject({ por_pagar: 120, por_cobrar: 0 });
    expect(d.totales.ingresos.por_cobrar).toBe(0);
  });
  it("sin el modo, sí", async () => {
    const d = await sin<MesDePagos>("/api/pagos/mes");
    expect(d.solo_gastos).toBe(false);
    expect(d.fechas.map((f) => f.nombre).sort()).toEqual(["Luz", "Sueldo"]);
    expect(d.pausados.map((p) => p.nombre)).toEqual(["Viejo"]);
    expect(d.totales.todos).toMatchObject({ por_pagar: 120, por_cobrar: 5000 });
  });
  it("si solo hay ingresos planificados, la pantalla enseña su vacío", async () => {
    const pedir = await mundo(true, [pago("Sueldo", 5000, 30, { transaction_type: "income" })]);
    expect((await pedir<MesDePagos>("/api/pagos/mes")).hay_pagos).toBe(false);
  });
});

describe("registrar con «Solo gastos» (NUEVO-23)", () => {
  const fav = (nombre: string, tipo: Favorito["tipo"], orden: number): Favorito => ({ id: nombre, nombre, tipo, importe: 10, nota: null, cuenta: null, destino: null, subcategoria: null, etiquetas: [], naturaleza: null, divisa: null, orden });
  const TODOS = [fav("Café", "gasto", 0), fav("Sueldo", "ingreso", 1), fav("Ahorro", "transferencia", 2), fav("Taxi", "gasto", 3)];

  it("los favoritos de ingreso y transferencia no aparecen", () => {
    expect(favoritosALaVista(TODOS, true).map((f) => f.nombre)).toEqual(["Café", "Taxi"]);
    expect(favoritosALaVista(TODOS, false)).toHaveLength(4);
  });
  it("ordenar los visibles no mueve ni repite el puesto de los ocultos", () => {
    const despues = ordenConOcultos(TODOS, moverFavorito(favoritosALaVista(TODOS, true), "Taxi", -1));
    expect(despues.map((f) => f.nombre)).toEqual(["Taxi", "Sueldo", "Ahorro", "Café"]);
    expect(cambiosDeOrden(TODOS, despues)).toEqual([{ id: "Taxi", orden: 0 }, { id: "Café", orden: 3 }]);
  });
  it("lo que lee la IA como ingreso nace como gasto y sin la categoría de ingreso", () => {
    expect(propuestaALaVista({ tipo: "ingreso", subcategoria: "sueldo" }, true)).toEqual({ tipo: "gasto", subcategoria: null });
    expect(propuestaALaVista({ tipo: "gasto", subcategoria: "café" }, true)).toEqual({ tipo: "gasto", subcategoria: "café" });
    expect(propuestaALaVista({ tipo: "ingreso", subcategoria: "sueldo" }, false).tipo).toBe("ingreso");
  });
});

describe("la Bandeja con «Solo gastos» (BAN-32)", () => {
  it("un gasto va sin signo y un ingreso que ya llegó conserva el suyo", () => {
    expect(importeALaVista(-89.9, true)).toEqual({ importe: 89.9, signo: false });
    expect(importeALaVista(1500, true)).toEqual({ importe: 1500, signo: true });
    expect(importeALaVista(-89.9, false)).toEqual({ importe: -89.9, signo: true });
  });
});

describe("las pantallas con «Solo gastos»", () => {
  let pintar: (soloGastos: boolean, importe: number) => string;
  let limpiar: () => void;
  beforeAll(async () => {
    const React = (globalThis as { React?: unknown }).React = (await import("react")).default;
    const { renderToStaticMarkup } = await import("react-dom/server");
    const traer = (ruta: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${ruta}`, import.meta.url).href);
    const { fijarPreferencias } = await traer("preferencias.ts");
    const { BandejaDetalle } = await traer("BandejaDetalle.tsx");
    limpiar = () => fijarPreferencias(null);
    pintar = (soloGastos, importe) => {
      fijarPreferencias({ soloGastos });
      const b = {
        sync_id: id("borrador"), note: "Wong", amount: importe, date: `${HOY}T17:00:00Z`, dia: HOY, divisa: "PEN", cuenta: "BCP", categoria: null, icono: null, color: null, etiquetas: [], origen: { tipo: "voice" }, estado: null,
        confianza: { monto: null, fecha: null, comercio: null, categoria: null }, falta: [], needs_user_input: [], account_ref: null, subcategory_ref: null, grupo: null, yaRegistrado: null, unidoCon: null, cuotas: null, pago: null, evidence: null, archivo: null,
      };
      return renderToStaticMarkup((React as typeof import("react")).createElement(BandejaDetalle, { b, cats: [], cuentas: [], edicion: undefined, onEdicion: () => undefined, onHecho: () => undefined }));
    };
  });
  afterEach(() => limpiar());

  it("un pendiente no pide Gasto o Ingreso, y su importe va sin «-»; un ingreso sigue con su «+»", () => {
    const [gasto, ingreso, apagado] = [pintar(true, -89.9), pintar(true, 1500), pintar(false, -89.9)];
    expect(gasto).not.toContain('aria-label="Tipo"');
    expect(gasto).not.toContain("-89");
    expect(ingreso).not.toContain('aria-label="Tipo"');
    expect(ingreso).toContain("+1,500");
    expect(apagado).toContain('aria-label="Tipo"');
    expect(apagado).toContain("-89");
  });
});

describe("encender «Solo gastos» avisa (AJU-30)", () => {
  it("la explicación y las dos preguntas están en todos los idiomas, y la de activar no es la de desactivar", () => {
    expect(Object.keys(TEXTOS)).toHaveLength(16);
    for (const [idioma, tx] of Object.entries(TEXTOS)) {
      for (const v of [tx.soloGastosNota, tx.soloGastosActivar, tx.soloGastosActivarTexto, tx.activar, tx.soloGastosDesactivar, tx.soloGastosDesactivarTexto, tx.desactivar]) expect(v, idioma).toBeTruthy();
      expect(tx.soloGastosActivar, idioma).not.toBe(tx.soloGastosDesactivar);
    }
  });
});
