/**
 * Lote 9 de la auditoría del 16-dic-2026: abrir un presupuesto y ver en qué se fue.
 *
 * Lo que el encargo pide comprobar:
 * - la suma del desglose es lo gastado de la tarjeta (también con divisas y céntimos que no cuadran al redondear);
 * - el período anterior es `budgetPeriod` del núcleo aplicado a esa fecha;
 * - los días que quedan (hoy incluido) y «Cerrado» salen del `hoy` del servidor en la zona guardada, no del reloj del navegador.
 * Y además: favoritos y regla del límite en la lista, la lista sin ellos si esas columnas no se leen, y la ruta del detalle.
 *
 * El reloj de las rutas está en 2027-01-15 08:00 UTC (03:00 en Lima): hoy es el 15 de enero de 2027, un viernes.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import { world, type World } from "./fakes";
import {
  calcularDetalle,
  cupoDelDia,
  DESPLAZAMIENTOS,
  diaDelPeriodo,
  diasRestantes,
  extrasDe,
  leerDesplazamiento,
  leerExtras,
  ordenDeLaApp,
  reglaDe,
  repartirCentimos,
  type Contexto,
  type DetalleDePresupuesto,
  type Extras,
  type ListaDePresupuestos,
} from "../src/worker/lecturas/presupuestos";
import { texts } from "../src/client/i18n";
import { tPresupuestos } from "../src/client/i18n/areas/presupuestos";
import { budgetPeriod, budgetStatuses } from "../../shared-core/src/logic/budgets";
import { addDays } from "../../shared-core/src/logic/dates";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import type { BudgetRow, TxRow } from "../../shared-core/src/logic/types";
import type { ToolContext } from "../../shared-core/src/toolCore";

// La hoja importa `Shell` y la Gota (con JSX al cargar); aquí solo se prueban sus funciones puras.
vi.mock("../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));

// Las funciones puras de la hoja, por import dinámico: el tsconfig de las pruebas no compila JSX.
const hoja = (await import(/* @vite-ignore */ new URL("../src/client/app/PresupuestoDetalle.tsx", import.meta.url).href)) as {
  etiquetaDias: (periodo: { desde: string; hasta: string }, hoy: string, dias: number) => string;
  totalDePresupuestos: (lista: readonly ListaDePresupuestos["presupuestos"][number][]) => { gastado: number; limite: number; restante: number } | null;
  tramosDeBarra: (porcentaje: number | null) => { hasta: number; extra: number };
  nombreDelPeriodo: (tipo: DetalleDePresupuesto["tipo_periodo"], periodo: { desde: string; hasta: string }, n: number, hoy: string) => string;
};
const { etiquetaDias, nombreDelPeriodo } = hoja;
const { TOPES } = (await import(/* @vite-ignore */ new URL("../src/client/app/presupuestos/Periodo.tsx", import.meta.url).href)) as { TOPES: Record<string, readonly [number, number]> };

/** Una fila tipada, tal como la siembra el falso de la nube. */
const fila = (x: object) => x as Record<string, unknown>;

const TZ = "America/Lima";
const HOY = "2027-01-15";
const ACC = "11111111-1111-4111-8111-111111111111";
const ACC2 = "11111111-1111-4111-8111-111111111112";
const CAT = "22222222-2222-4222-8222-222222222222";
const SUB1 = "33333333-3333-4333-8333-333333333331";
const SUB2 = "33333333-3333-4333-8333-333333333332";
const SUB3 = "33333333-3333-4333-8333-333333333333";
const B1 = "bbbbbbbb-0000-4000-8000-000000000001";
const B2 = "bbbbbbbb-0000-4000-8000-000000000002";
const B3 = "bbbbbbbb-0000-4000-8000-000000000003";

function presupuesto(over: Partial<BudgetRow> = {}): BudgetRow {
  return {
    sync_id: B1,
    name: "Comida",
    currency_code: "PEN",
    limit_amount: 500,
    period_type: "monthly",
    start_date: null,
    end_date: null,
    natures: [],
    subcategory_ids: [SUB1, SUB2],
    account_ids: [],
    tag_refs: [],
    is_active: true,
    include_shared_expenses: true,
    ...over,
  };
}

let n = 0;
function tx(dia: string, amount: number, over: Partial<TxRow> = {}): TxRow {
  n += 1;
  return {
    sync_id: `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`,
    date: `${dia}T17:00:00Z`,
    local_day: null,
    amount,
    currency_code: "PEN",
    note: null,
    category_ref: CAT,
    subcategory_ref: SUB1,
    account_ref: ACC,
    tag_refs: [],
    amount_in_preferred_currency: null,
    preferred_currency_code: null,
    is_exchange_rate_provisional: false,
    need_override: null,
    scheduled_payment_ref: null,
    balance_adjustment_type: null,
    transfer_pair_id: null,
    split_expense_id: null,
    ...over,
  } as TxRow;
}

const LOOKUP = buildLookup({
  accounts: [
    { sync_id: ACC, name: "BCP", currency_code: "PEN" },
    { sync_id: ACC2, name: "Efectivo", currency_code: "PEN" },
  ] as never,
  categories: [{ sync_id: CAT, name: "Comida" }] as never,
  subcategories: [
    { sync_id: SUB1, name: "Comidas fuera", category_ref: CAT },
    { sync_id: SUB2, name: "Supermercado", category_ref: CAT },
    { sync_id: SUB3, name: "Cine", category_ref: CAT },
  ] as never,
});
// Un dólar, 3.7537 soles: así los céntimos de cada registro no cuadran al redondear.
const TASAS = buildRateBook([{ date_key: HOY, base: "USD", rates: { PEN: 3.7537 }, timestamp: `${HOY}T00:00:00Z` }]);
const CTX: Contexto = { hoy: HOY, hoyUtc: HOY, tz: TZ, fw: 2, tasas: TASAS };
const SIN_EXTRAS: Extras = { favorito: false, orden_favorito: 0, regla: null, alertas: [] };

/** El gastado de la tarjeta, del núcleo tal cual, para el período que contiene `dia`. */
function tarjeta(b: BudgetRow, txs: TxRow[], dia: string) {
  return budgetStatuses([b], txs, LOOKUP, { today: dia, todayUtc: HOY, tz: TZ, rates: TASAS, firstWeekday: 2, soloActivos: false }).presupuestos[0]!;
}

const cent = (v: number) => Math.round(v * 100);

describe("la suma del desglose es lo gastado de la tarjeta", () => {
  it("con registros en dólares y céntimos que no cuadran al redondear cada uno", () => {
    const b = presupuesto();
    const txs = [
      tx("2027-01-02", -10.01, { currency_code: "USD" }),
      tx("2027-01-03", -3.33, { currency_code: "USD", subcategory_ref: SUB2 }),
      tx("2027-01-04", -7.77, { currency_code: "USD", subcategory_ref: SUB2 }),
      tx("2027-01-05", -0.01, { currency_code: "USD" }),
      tx("2027-01-06", -12.5),
      tx("2027-01-07", -40, { subcategory_ref: SUB3 }), // otra subcategoría: no cuenta
      tx("2027-01-08", 25), // un ingreso en la subcategoría: el núcleo lo cuenta por su valor absoluto
      tx("2026-12-31", -99), // del mes pasado
    ];
    const d = calcularDetalle(b, txs, LOOKUP, SIN_EXTRAS, CTX, 0);
    const card = tarjeta(b, txs, HOY);
    expect(d.gastado).toBe(card.gastado);
    expect(d.desglose.reduce((a, g) => a + cent(g.importe), 0)).toBe(cent(card.gastado));
    expect(d.desglose.map((g) => g.nombre).sort()).toEqual(["Comidas fuera", "Supermercado"]);
    // Los registros son los que el núcleo cuenta: seis, sin el de Cine ni el de diciembre.
    expect(d.registros).toHaveLength(card.movimientos);
    expect(d.desglose.reduce((a, g) => a + g.movimientos, 0)).toBe(card.movimientos);
    // La línea acumulada termina en lo gastado.
    expect(d.acumulado.at(-1)).toEqual({ dia: HOY, importe: card.gastado });
  });

  it("filtrado por cuenta, por necesidad y sin gastos de grupo, como el núcleo", () => {
    const b = presupuesto({ account_ids: [ACC2], subcategory_ids: [] });
    const txs = [tx("2027-01-02", -10, { account_ref: ACC2 }), tx("2027-01-03", -20), tx("2027-01-04", -5.55, { account_ref: ACC2, subcategory_ref: null })];
    const d = calcularDetalle(b, txs, LOOKUP, SIN_EXTRAS, CTX, 0);
    expect(d.gastado).toBe(tarjeta(b, txs, HOY).gastado);
    expect(d.gastado).toBe(15.55);
    expect(d.desglose).toEqual([
      expect.objectContaining({ id: SUB1, importe: 10 }),
      expect.objectContaining({ id: null, nombre: null, importe: 5.55 }),
    ]);
    expect(d.cuenta.cuentas).toEqual(["Efectivo"]);
    expect(d.cuenta.subcategorias).toEqual([]);
  });

  it("repartirCentimos suma siempre el total, y no se aparta más de un céntimo de cada parte", () => {
    let semilla = 7;
    const azar = () => ((semilla = (semilla * 16807) % 2147483647) / 2147483647);
    for (let k = 0; k < 300; k++) {
      const partes = Array.from({ length: 1 + Math.floor(azar() * 6) }, () => azar() * 200);
      const total = Math.round(partes.reduce((a, b) => a + b, 0) * 100) / 100;
      const r = repartirCentimos(partes, total);
      expect(r.reduce((a, b) => a + cent(b), 0)).toBe(cent(total));
      r.forEach((v, i) => expect(Math.abs(v - partes[i]!)).toBeLessThan(0.011));
    }
  });
});

describe("el período anterior es el del núcleo en esa fecha", () => {
  const casos: [string, Partial<BudgetRow>][] = [
    ["semanal", { period_type: "weekly" }],
    ["mensual", { period_type: "monthly" }],
    ["anual", { period_type: "yearly" }],
  ];
  for (const [nombre, over] of casos) {
    it(`${nombre}: cada paso atrás es el período que termina justo antes del siguiente`, () => {
      const b = presupuesto(over);
      let siguiente = calcularDetalle(b, [], LOOKUP, SIN_EXTRAS, CTX, 0).periodo;
      const deHoy = budgetPeriod(b, HOY, TZ, 2);
      expect(siguiente).toEqual({ desde: deHoy.desde, hasta: deHoy.hasta });
      for (let k = -1; k >= -14; k--) {
        const d = calcularDetalle(b, [], LOOKUP, SIN_EXTRAS, CTX, k);
        // `budgetPeriod` del núcleo aplicado al día anterior al período siguiente.
        const nucleo = budgetPeriod(b, addDays(siguiente.desde, -1), TZ, 2);
        expect(d.periodo).toEqual({ desde: nucleo.desde, hasta: nucleo.hasta });
        expect(d.desplazamiento).toBe(k);
        siguiente = d.periodo;
      }
    });
  }

  it("las fechas que dice la app: semana de lunes a domingo, diciembre entero, 2026", () => {
    expect(calcularDetalle(presupuesto({ period_type: "weekly" }), [], LOOKUP, SIN_EXTRAS, CTX, 0).periodo).toEqual({ desde: "2027-01-11", hasta: "2027-01-17" });
    expect(calcularDetalle(presupuesto({ period_type: "weekly" }), [], LOOKUP, SIN_EXTRAS, CTX, -1).periodo).toEqual({ desde: "2027-01-04", hasta: "2027-01-10" });
    expect(calcularDetalle(presupuesto(), [], LOOKUP, SIN_EXTRAS, CTX, -1).periodo).toEqual({ desde: "2026-12-01", hasta: "2026-12-31" });
    expect(calcularDetalle(presupuesto({ period_type: "yearly" }), [], LOOKUP, SIN_EXTRAS, CTX, -1).periodo).toEqual({ desde: "2026-01-01", hasta: "2026-12-31" });
    // Con la semana empezando el domingo (firstWeekday 1).
    expect(calcularDetalle(presupuesto({ period_type: "weekly" }), [], LOOKUP, SIN_EXTRAS, { ...CTX, fw: 1 }, 0).periodo).toEqual({ desde: "2027-01-10", hasta: "2027-01-16" });
  });

  it("del 31 de marzo, el mes anterior es febrero entero (no se salta meses cortos)", () => {
    const b = presupuesto();
    const d = calcularDetalle(b, [], LOOKUP, SIN_EXTRAS, { ...CTX, hoy: "2027-03-31" }, -1);
    expect(d.periodo).toEqual({ desde: "2027-02-01", hasta: "2027-02-28" });
    expect(diaDelPeriodo("monthly", "2027-03-31", -1)).toBe("2027-02-01");
  });

  it("un único no se mueve, y no tiene historial", () => {
    const b = presupuesto({ period_type: "unique", start_date: "2027-01-05T05:00:00Z", end_date: "2027-01-25T05:00:00Z" });
    const d = calcularDetalle(b, [], LOOKUP, SIN_EXTRAS, CTX, -3);
    expect(d.movible).toBe(false);
    expect(d.desplazamiento).toBe(0);
    expect(d.periodo).toEqual({ desde: budgetPeriod(b, HOY, TZ, 2).desde, hasta: budgetPeriod(b, HOY, TZ, 2).hasta });
    expect(d.historial).toEqual([]);
    expect(d.cuenta.fechas).toEqual(d.periodo);
  });

  it("el historial son 6 períodos que terminan en el elegido, con las cifras del núcleo", () => {
    const b = presupuesto();
    const txs = [tx("2026-11-10", -30), tx("2026-12-05", -620), tx("2027-01-02", -10)];
    const d = calcularDetalle(b, txs, LOOKUP, SIN_EXTRAS, CTX, -1);
    expect(d.historial.map((h) => h.desplazamiento)).toEqual([-6, -5, -4, -3, -2, -1]);
    expect(d.historial.at(-1)).toEqual({ desplazamiento: -1, desde: "2026-12-01", hasta: "2026-12-31", gastado: 620, limite: 500, estado: "excedido" });
    expect(d.historial.at(-2)!.gastado).toBe(30);
    expect(d.estado).toBe("excedido");
    // Un período cerrado: sin cupo, y la línea llega al último día.
    expect(d.cupo).toBeNull();
    expect(d.dias_restantes).toBe(0);
    expect(d.acumulado.at(-1)).toEqual({ dia: "2026-12-31", importe: 620 });
  });
});

describe("los días y «Cerrado» con el hoy de la zona guardada", () => {
  const t = texts();

  it("diasRestantes cuenta como `dias_restantes` del núcleo", () => {
    for (const [hasta, hoy] of [["2027-01-31", HOY], ["2027-01-15", HOY], ["2027-01-16", HOY]] as const) {
      const b = presupuesto({ period_type: "unique", start_date: "2027-01-01T05:00:00Z", end_date: `${hasta}T05:00:00Z` });
      expect(diasRestantes({ desde: "2027-01-01", hasta }, hoy)).toBe(tarjeta(b, [], hoy).dias_restantes);
    }
    expect(diasRestantes({ desde: "2026-12-01", hasta: "2026-12-31" }, HOY)).toBe(0);
    expect(diasRestantes({ desde: "2027-02-01", hasta: "2027-02-28" }, HOY)).toBe(0);
  });

  it("la etiqueta sale del hoy que se le da, no del reloj", () => {
    const p = { desde: "2027-01-01", hasta: "2027-01-15" };
    expect(etiquetaDias(p, "2027-01-15", 1)).toBe(t.pre.dias(1));
    expect(etiquetaDias(p, "2027-01-16", 0)).toBe(t.pre.cerrado);
    expect(etiquetaDias(p, "2027-01-10", 5)).toBe(t.pre.dias(5));
    expect(etiquetaDias({ desde: "2027-02-01", hasta: "2027-02-28" }, HOY, 0)).toBe(tPresupuestos.aunNoEmpieza);
  });

  it("la ruta manda `hoy` en la zona guardada aunque en UTC ya sea otro día", async () => {
    // 2027-01-15 08:00 UTC es el 14 a las 22:00 en Honolulu y el 15 a las 03:00 en Lima. El presupuesto acaba el 14
    // (12:00 UTC: el 14 en las dos zonas). Un navegador en UTC diría «0 días» en las dos; la web, lo de cada zona.
    for (const [zona, hoy] of [["Pacific/Honolulu", "2027-01-14"], ["America/Lima", "2027-01-15"]] as const) {
      const w = await world();
      const ana = w.supabase.addUser({ email: "ana@yala.test" });
      seedBase(w, ana, zona);
      w.supabase.seed("budgets", ana, [fila(presupuesto({ sync_id: B1, period_type: "unique", start_date: "2027-01-01T12:00:00Z", end_date: "2027-01-14T12:00:00Z", subcategory_ids: [] }))]);
      await w.socialLogin(ana);
      const l = (await (await w.browser.request("/api/presupuestos")).json()) as ListaDePresupuestos;
      expect(l.hoy).toBe(hoy);
      const p = l.presupuestos[0]!;
      expect(etiquetaDias(p.periodo, l.hoy, p.dias_restantes)).toBe(hoy === "2027-01-14" ? t.pre.dias(1) : t.pre.cerrado);
      const det = (await (await w.browser.request(`/api/presupuestos/detalle?id=${B1}`)).json()) as { presupuesto: DetalleDePresupuesto };
      expect(det.presupuesto.hoy).toBe(hoy);
      expect(det.presupuesto.dias_restantes).toBe(p.dias_restantes);
    }
  });

  it("los nombres del selector son los de la app cerca de hoy", () => {
    const m = { desde: "2026-12-01", hasta: "2026-12-31" };
    expect(nombreDelPeriodo("mensual", m, -1, HOY)).toBe(tPresupuestos.mesPasado);
    expect(nombreDelPeriodo("mensual", m, 0, HOY)).toBe(tPresupuestos.esteMes);
    expect(nombreDelPeriodo("semanal", m, 1, HOY)).toBe(tPresupuestos.proximaSemana);
    expect(nombreDelPeriodo("anual", { desde: "2025-01-01", hasta: "2025-12-31" }, -2, HOY)).toBe("2025");
  });
});

describe("el cupo del día (DailyAllowanceLogic)", () => {
  it("lo que quedaba al empezar el día, entre los días que faltan con hoy", () => {
    expect(cupoDelDia(1200, 636.1, 51.4, 17)).toEqual({ dias: 17, al_empezar_el_dia: 615.3, por_dia: 36.19, gastado_hoy: 51.4, por_encima: 15.21 });
    expect(cupoDelDia(300, 89.9, 0, 17)).toEqual({ dias: 17, al_empezar_el_dia: 210.1, por_dia: 12.36, gastado_hoy: 0, por_encima: 0 });
  });
  it("sin cupo: cerrado, sin límite o agotado", () => {
    expect(cupoDelDia(100, 10, 0, 0)).toBeNull();
    expect(cupoDelDia(0, 10, 0, 5)).toBeNull();
    expect(cupoDelDia(100, 100, 0, 5)).toBeNull();
    expect(cupoDelDia(100, 120, 0, 5)).toBeNull();
  });
});

describe("favoritos, regla del límite y orden", () => {
  it("la regla como la lee la app: solo en un mensual; lo que no entiende es un monto fijo", () => {
    expect(reglaDe("incomePercent", "20", "monthly")).toEqual({ tipo: "segun_ingresos", porcentaje: 20 });
    expect(reglaDe("incomePercent", 140, null)).toEqual({ tipo: "segun_ingresos", porcentaje: 100 });
    expect(reglaDe("typicalSpending", null, "monthly")).toEqual({ tipo: "segun_gasto", porcentaje: null });
    expect(reglaDe("typicalSpending", null, "weekly")).toBeNull();
    expect(reglaDe("otraCosa", 10, "monthly")).toBeNull();
    expect(reglaDe(null, null, "monthly")).toBeNull();
  });

  it("si la nube no deja leer favoritos ni regla, la lista sale sin ellos", async () => {
    const ctx = { reader: { all: () => Promise.reject(new Error("42703: column budgets.limit_rule does not exist")) } } as unknown as ToolContext;
    const e = await leerExtras(ctx);
    expect(e.fav.size).toBe(0);
    expect(extrasDe(B1, "monthly", e)).toEqual(SIN_EXTRAS);
  });

  it("orden por nombre, como la app dentro de cada sección", () => {
    expect(ordenDeLaApp([{ nombre: "Viajes" }, { nombre: "Comida" }, { nombre: "Ahorro" }]).map((x) => x.nombre)).toEqual(["Ahorro", "Comida", "Viajes"]);
  });

  it("la ruta de la lista lleva favoritos, regla y el orden por nombre", async () => {
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    seedBase(w, ana);
    w.supabase.seed("budgets", ana, [
      { ...presupuesto({ sync_id: B1, name: "Transporte" }), is_favorite: true, favorite_order: 2, limit_rule: null, limit_rule_percent: null },
      { ...presupuesto({ sync_id: B2, name: "Comida" }), is_favorite: true, favorite_order: 1, limit_rule: "incomePercent", limit_rule_percent: 20 },
      { ...presupuesto({ sync_id: B3, name: "Ocio", period_type: "weekly" }), is_favorite: false, favorite_order: 0, limit_rule: "incomePercent", limit_rule_percent: 5 },
    ]);
    await w.socialLogin(ana);
    const l = (await (await w.browser.request("/api/presupuestos")).json()) as ListaDePresupuestos;
    expect(l.presupuestos.map((p) => [p.nombre, p.favorito, p.orden_favorito, p.regla])).toEqual([
      ["Comida", true, 1, { tipo: "segun_ingresos", porcentaje: 20 }],
      ["Ocio", false, 0, null],
      ["Transporte", true, 2, null],
    ]);
  });
});

describe("la ruta del detalle", () => {
  async function mundo(): Promise<World> {
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    seedBase(w, ana);
    w.supabase.seed("subcategories", ana, [
      { sync_id: SUB1, name: "Comidas fuera", category_ref: CAT, is_visible: true, sort_order: 1 },
      { sync_id: SUB2, name: "Supermercado", category_ref: CAT, is_visible: true, sort_order: 2 },
    ]);
    w.supabase.seed("budgets", ana, [{ ...presupuesto({ sync_id: B1 }), is_favorite: true, favorite_order: 1 }]);
    w.supabase.seed("tx_items", ana, [
      tx("2027-01-03", -100.1, { note: "Almuerzo" }),
      tx("2027-01-15", -20.2, { subcategory_ref: SUB2 }),
      tx("2026-12-10", -333.33),
    ].map(fila));
    await w.socialLogin(ana);
    return w;
  }

  it("el período de hoy y el anterior, con desglose que suma lo gastado de la lista", async () => {
    const w = await mundo();
    const lista = (await (await w.browser.request("/api/presupuestos")).json()) as ListaDePresupuestos;
    const r = (await (await w.browser.request(`/api/presupuestos/detalle?id=${B1}`)).json()) as { presupuesto: DetalleDePresupuesto; incompleto: boolean };
    const d = r.presupuesto;
    expect(d.gastado).toBe(lista.presupuestos[0]!.gastado);
    expect(d.gastado).toBe(120.3);
    expect(d.desglose.map((g) => [g.nombre, g.importe])).toEqual([["Comidas fuera", 100.1], ["Supermercado", 20.2]]);
    expect(d.registros.map((x) => x.dia)).toEqual(["2027-01-15", "2027-01-03"]);
    expect(d.registros[1]).toEqual(expect.objectContaining({ nota: "Almuerzo", subcategoria_id: SUB1, subcategoria: "Comidas fuera", cuenta: "BCP", importe: 100.1, original: -100.1, divisa_original: "PEN" }));
    expect(d.favorito).toBe(true);
    expect(d.cupo).toEqual(cupoDelDia(500, 120.3, 20.2, d.dias_restantes));
    expect(d.historial).toHaveLength(6);
    expect(r.incompleto).toBe(false);
    const ant = (await (await w.browser.request(`/api/presupuestos/detalle?id=${B1}&desplazamiento=-1`)).json()) as { presupuesto: DetalleDePresupuesto };
    expect(ant.presupuesto.periodo).toEqual({ desde: "2026-12-01", hasta: "2026-12-31" });
    expect(ant.presupuesto.gastado).toBe(333.33);
    expect(ant.presupuesto.historial.at(-1)!.gastado).toBe(333.33);
  });

  it("uno que no está, null; id o desplazamiento malos, 400", async () => {
    const w = await mundo();
    const nada = (await (await w.browser.request("/api/presupuestos/detalle?id=99999999-9999-4999-8999-999999999999")).json()) as { presupuesto: null };
    expect(nada.presupuesto).toBeNull();
    for (const q of ["id=", "id=no%20vale", `id=${B1}&desplazamiento=-121`, `id=${B1}&desplazamiento=13`, `id=${B1}&desplazamiento=1.5`, `id=${B1}&desplazamiento=uno`]) {
      expect((await w.browser.request(`/api/presupuestos/detalle?${q}`)).status, q).toBe(400);
    }
    expect(leerDesplazamiento(null)).toBe(0);
    expect(leerDesplazamiento("-60")).toBe(-60);
    expect(leerDesplazamiento("12")).toBe(12);
  });

  it("sin sesión, 401; una cuenta «solo Grupos», 409", async () => {
    const w = await world();
    expect((await w.browser.request(`/api/presupuestos/detalle?id=${B1}`)).status).toBe(401);
    const beto = w.supabase.addUser({ email: "beto@yala.test", kind: "groups_only" });
    await w.socialLogin(beto);
    expect((await w.browser.request(`/api/presupuestos/detalle?id=${B1}`)).status).toBe(409);
  });

  it("los topes del selector son los mismos en el navegador y en el servidor", () => {
    expect(TOPES).toEqual({ semanal: DESPLAZAMIENTOS.weekly, mensual: DESPLAZAMIENTOS.monthly, anual: DESPLAZAMIENTOS.yearly, unico: DESPLAZAMIENTOS.unique });
  });
});

function seedBase(w: World, user: Parameters<World["supabase"]["seed"]>[1], zona = TZ) {
  w.supabase.seed("accounts", user, [
    { sync_id: ACC, name: "BCP", currency_code: "PEN", type: "bank", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null },
  ]);
  w.supabase.seed("categories", user, [{ sync_id: CAT, name: "Comida", is_income: false, is_visible: true, sort_order: 1 }]);
  w.supabase.seed("user_preferences", user, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: zona },
  ]);
}

describe("lo que queda entre todos (rediseño, pieza 7)", () => {
  type P = ListaDePresupuestos["presupuestos"][number];
  const p = (o: object = {}): P =>
    ({ activo: true, limite: 100, gastado: 30.1, divisa: "PEN", periodo: { tipo: "mensual", desde: "2027-01-01", hasta: "2027-01-31" }, filtros: { subcategorias: 1 }, aproximado: false, ...o }) as unknown as P;
  const { totalDePresupuestos: total, tramosDeBarra: tramos } = hoja;

  it("suma los activos con límite, sin los inactivos ni los que no tienen límite", () => {
    expect(total([p(), p({ gastado: 120.2 }), p({ activo: false, gastado: 999 }), p({ limite: 0, divisa: "USD" })])).toMatchObject({ gastado: 150.3, limite: 200, restante: 49.7 });
    expect(total([p({ gastado: 150 }), p({ gastado: 90 })])?.restante).toBe(-40);
  });

  it("no hay cifra si no se pueden sumar: uno solo, otra divisa, otro período o uno que cuenta todos los gastos", () => {
    expect(total([p()])).toBeNull();
    expect(total([p(), p({ divisa: "USD" })])).toBeNull();
    expect(total([p(), p({ periodo: { tipo: "semanal", desde: "2027-01-11", hasta: "2027-01-17" } })])).toBeNull();
    expect(total([p(), p({ filtros: { subcategorias: 0 } })])).toBeNull();
  });

  it("la barra: hasta el límite y, pasado, lo de más en su propio tramo", () => {
    expect(tramos(null)).toEqual({ hasta: 0, extra: 0 });
    expect(tramos(100)).toEqual({ hasta: 100, extra: 0 });
    expect(tramos(200)).toEqual({ hasta: 50, extra: 50 });
  });

  // Lo que te pasaste de un presupuesto va en rosa, como en la app (Jürgen, 29-dic-2026); un pago vencido sigue en ámbar.
  it("lo pasado va en rosa y lo vencido en ámbar: nunca en rojo, sin degradados y con los seis tamaños de letra", () => {
    for (const [f, prohibidos] of [["presupuestos.css", "owe|rosa|bad|aviso"], ["pagos.css", "owe|pinkt?|rosa|bad|aviso"]] as const) {
      const css = readFileSync(new URL(`../src/client/app/${f}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
      expect(css, f).not.toMatch(new RegExp(`var\\(--(${prohibidos})\\)|gradient\\(|#[0-9a-f]{3,8}\\b`, "i"));
      for (const m of css.matchAll(/font-size: (\d+)px/g)) expect([13, 15, 17, 22, 28, 44], f).toContain(Number(m[1]));
    }
  });
});
