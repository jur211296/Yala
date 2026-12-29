/**
 * El Panel con período y sus tarjetas (lote 16 de la auditoría del 16-dic-2026).
 *
 * 1. «Tu gasto del mes»: los casos de `GastoDelMesCalculoTests` (`YalaTests/Cuentas24/`), con sus números.
 * 2. La lectura `/api/panel/gasto-del-mes` contra el PostgREST falso: su total es el gasto de «Este mes» de Estadísticas con
 *    el mismo filtro de cuentas, que es la pantalla a la que lleva.
 * 3. Lo que decide el cliente: el estado en el historial, la moneda traducida a cuentas, qué tarjetas salen y en qué orden.
 * 4. Las dos columnas (rediseño del 28-dic-2026, pieza 4): dónde va cada sección y que el orden elegido manda en cada una.
 * 5. «Gastos de diciembre»: la comparación a la misma altura, el período anterior entero y la rejilla.
 * 6. Las hojas de estilo del Panel: los seis tamaños de letra y sin degradados.
 */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import type { StatsContext } from "../../shared-core/src/logic/stats";
import type { AccountRow, CategoryRow, TxRow } from "../../shared-core/src/logic/types";
import type { Filtros, Pagos, Presupuesto } from "../src/client/app/api";
import type { Periodo } from "../src/worker/lecturas/periodos";
import type { Estadisticas } from "../src/client/app/estadisticas/tipos";
import { columnasDelPanel, ORDEN_DE_LA_WEB } from "../src/client/app/panel/columnas";
import { acumulado, anteriorEntero, contraElAnterior, escala, esUnMes } from "../src/client/app/panel/gasto";
import type { Tendencias } from "../src/worker/lecturas/tendencias";
import { arribaYOtros, calcularGasto, COMERCIOS_VISIBLES, comercioDe, CUENTAS_VISIBLES, filtroDeCuentas, gastosDelMes, type GastoDelMes } from "../src/worker/lecturas/panel";
import { world, type World } from "./fakes";

// Las funciones del cliente viven junto a sus tarjetas (`Tarjetas.tsx`). La suite del Worker no compila JSX (ni `tsc`, que
// la revisa con el `tsconfig.json` del Worker, ni vitest, sin el plugin de React), así que el módulo se carga en marcha, con
// `React` a mano para el JSX clásico, y aquí se escriben los tipos de lo que se prueba.
type ConFavorito = Presupuesto & { favorito?: boolean; orden_favorito?: number };
interface ClienteDelPanel {
  consultaDe(p: Periodo, f: Filtros): string;
  consultaDelGasto(f: Filtros): string;
  cuantosFiltrosPanel(f: Filtros): number;
  filtrosParaEstadisticas(f: Filtros, cuentas: readonly { id: string; divisa: string | null }[] | null): Filtros | null;
  guardarEstadoPanel(e: { periodo: Periodo; filtros: Filtros }): string;
  leerEstadoPanel(g: string, inicial: Periodo): { periodo: Periodo; filtros: Filtros };
  presupuestosDelPanel(l: readonly ConFavorito[]): ConFavorito[];
  proximosPagos(p: Pagos): Pagos["proximos"];
  seVenTendencias(ocultas: readonly string[] | null): boolean;
  tarjetasDeDistribucion(l: { orden: string[]; ocultos: string[] } | null): string[];
}
const RUTA = "../src/client/app/panel/Tarjetas";
(globalThis as { React?: unknown }).React = (await import("react")).default;
const { consultaDe, consultaDelGasto, cuantosFiltrosPanel, filtrosParaEstadisticas, guardarEstadoPanel, leerEstadoPanel, presupuestosDelPanel, proximosPagos, seVenTendencias, tarjetasDeDistribucion } = (await import(
  /* @vite-ignore */ RUTA
)) as ClienteDelPanel;

// ─── 1 · `GastoDelMesCalculoTests` ─────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

const cuenta = (s: string, o: Partial<AccountRow> = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", is_archived: false, exclude_from_statistics: false, parent_account_id: null, ...o }) as AccountRow;
const categoria = (s: string, is_income = false) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1 }) as CategoryRow;
const CUENTAS = [cuenta("BCP"), cuenta("Visa"), cuenta("Dólares", { currency_code: "USD" }), cuenta("Excluida", { exclude_from_statistics: true })];
const lookup = buildLookup({ accounts: CUENTAS, categories: [categoria("Comida"), categoria("Sueldo", true)] });

let n = 0;
/** Un movimiento de Lima: `hora` en la hora local (−5). */
function tx(nota: string | null, amount: number, dia: string, cta: string, o: Partial<TxRow> & { hora?: number; cat?: string | null } = {}): TxRow {
  const { hora = 12, cat = "Comida", ...resto } = o;
  const utc = new Date(Date.UTC(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)), hora + 5));
  return {
    sync_id: `t${++n}`, date: utc.toISOString(), local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: cat && id(cat), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...resto,
  } as TxRow;
}

/** El escenario de los tests de Swift: diciembre de 2026, en soles. */
const DICIEMBRE: TxRow[] = [
  tx("Wong", -100, "2026-12-03", "BCP"),
  tx("wong ", -50, "2026-12-05", "Visa"),
  tx("Wong", -30, "2026-12-06", "Visa"),
  tx("Wong", 20, "2026-12-07", "Visa"),
  tx("Tottus", -80, "2026-12-08", "BCP"),
  tx("Rappi", -40, "2026-12-09", "BCP", { cat: null }),
  tx("Cliente", 500, "2026-12-09", "BCP", { cat: null }),
  tx("Sueldo", 3000, "2026-12-01", "BCP", { cat: "Sueldo" }),
  tx("", -25, "2026-12-10", "BCP"),
  tx("Amazon", -10, "2026-12-11", "Dólares", { currency_code: "USD", amount_in_preferred_currency: -37.5 }),
  tx("Transferencia", -200, "2026-12-12", "BCP", { balance_adjustment_type: "transfer" }),
  tx("Ajuste", -60, "2026-12-12", "BCP", { balance_adjustment_type: "adjustment" }),
  tx("Plaza Vea", -70, "2026-12-13", "Excluida"),
  tx("Starbucks", -15, "2026-12-01", "BCP", { hora: 0 }),
  tx("Enero", -999, "2027-01-01", "BCP", { hora: 0 }),
  tx("Noviembre", -300, "2026-11-30", "BCP", { hora: 23 }),
];

const sctx = (today: string): StatsContext => ({ today, tz: "America/Lima", preferredCurrency: "PEN", rates: buildRateBook([]) });
const nombre = (cid: string) => {
  const a = lookup.accounts.get(cid);
  return a ? { nombre: a.name ?? "", color: null } : undefined;
};
function calcular(txs: TxRow[], mes = { desde: "2026-12-01", hasta: "2026-12-31" }, q = new URLSearchParams()) {
  return calcularGasto(gastosDelMes(txs, lookup, mes, sctx(mes.hasta), filtroDeCuentas(q, CUENTAS)), nombre);
}

describe("Tu gasto del mes: los casos de GastoDelMesCalculoTests", () => {
  const r = calcular(DICIEMBRE);

  it("el total es el gasto del mes: fuera ingresos, ajustes, transferencias, la cuenta excluida y lo de otros meses", () => {
    expect(r.total).toBe(357.5);
  });

  it("los comercios y lo que no tiene descripción suman el total", () => {
    expect(Math.round((r.comercios.reduce((s, c) => s + c.monto, 0) + r.sin_comercio) * 100) / 100).toBe(r.total);
    expect([r.compras_sin_comercio, r.sin_comercio]).toEqual([1, 25]);
  });

  it("por cuenta: cada una con lo suyo y la excluida fuera", () => {
    const por = Object.fromEntries(r.cuentas.map((c) => [c.nombre, c.monto]));
    expect(por.Visa).toBe(60);
    expect(por["Dólares"]).toBe(37.5);
    expect(por.Excluida).toBeUndefined();
    expect(Math.round(r.cuentas.reduce((s, c) => s + c.monto, 0) * 100) / 100).toBe(r.total);
  });

  it("el comercio junta las escrituras, cuenta compras sin la devolución y resta lo devuelto", () => {
    const wong = r.comercios[0]!;
    expect(wong).toMatchObject({ nombre: "Wong", monto: 160, compras: 3 });
    expect(r.comercios.slice(0, 3).map((c) => c.nombre)).toEqual(["Wong", "Tottus", "Rappi"]);
  });

  it("de ocho comercios se nombran cinco y el resto va junto", () => {
    const ocho = [99, 98, 97, 96, 95, 94, 93, 92].map((m, i) => tx(`Tienda ${i}`, -m, "2026-12-15", "BCP"));
    const g = calcular(ocho);
    const { arriba, otros } = arribaYOtros(g.comercios, COMERCIOS_VISIBLES);
    expect(arriba.map((c) => c.monto)).toEqual([99, 98, 97, 96, 95]);
    expect(otros).toEqual({ cantidad: 3, monto: 92 + 93 + 94 });
    expect(CUENTAS_VISIBLES).toBe(4);
  });

  it("un mes sin gastos está vacío", () => {
    const g = calcular(DICIEMBRE, { desde: "2026-06-01", hasta: "2026-06-30" });
    expect(g).toMatchObject({ total: 0, comercios: [], cuentas: [], sin_comercio: 0, compras_sin_comercio: 0 });
  });

  it("solo Visa: el filtro de cuentas manda", () => {
    const g = calcular(DICIEMBRE, undefined, new URLSearchParams({ cuenta: id("Visa") }));
    expect(g.total).toBe(60);
    expect(g.cuentas).toHaveLength(1);
  });

  it("«Sin estas»: la cuenta queda fuera", () => {
    const g = calcular(DICIEMBRE, undefined, new URLSearchParams({ no_cuenta: id("BCP") }));
    expect(g.total).toBe(60 + 37.5);
  });

  it("sin descripción, o lo que al normalizar no deja nada, no es un comercio", () => {
    expect(comercioDe("   ")).toBeNull();
    expect(comercioDe(null)).toBeNull();
    expect(comercioDe(" Wong ")).toMatchObject({ nombre: "Wong" });
  });

  it("un filtro que no es una lista de identificadores no se acepta", () => {
    expect(() => filtroDeCuentas(new URLSearchParams({ cuenta: "BCP" }), CUENTAS)).toThrow();
  });
});

// ─── 2 · La lectura ────────────────────────────────────────────────────────────────────────────────────────────

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
function sembrar(w: World, quien: Parameters<World["supabase"]["seed"]>[1]) {
  const look = { icon_name: null, color_hex: null };
  const c = (s: string, over: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
  w.supabase.seed("accounts", quien, [c("BCP"), c("Visa"), c("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }), c("Oculta", { exclude_from_statistics: true })]);
  w.supabase.seed("categories", quien, [
    { sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 1, ...look },
    { sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 2, ...look },
  ]);
  w.supabase.seed("user_preferences", quien, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const mov = (nota: string, dia: string, amount: number, cta: string, over: object = {}) => ({
    sync_id: id(`tx ${nota} ${dia}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id("Comida"), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", quien, [
    mov("Wong", "2027-01-14", -60, "BCP"),
    mov("Wong", "2027-01-12", -120, "Visa"),
    mov("Uber", "2027-01-13", -10, "Visa dólares", { currency_code: "USD", amount_in_preferred_currency: -38 }),
    mov("Sueldo", "2027-01-01", 5000, "BCP", { category_ref: id("Sueldo") }),
    mov("Ahorro", "2027-01-05", -300, "BCP", { balance_adjustment_type: "transfer" }),
    mov("No cuenta", "2027-01-05", -999, "Oculta"),
    mov("Diciembre", "2026-12-20", -500, "BCP"),
  ]);
}

describe("la lectura /api/panel/gasto-del-mes", () => {
  let w: World;
  const pedir = async <T>(ruta: string, q: Record<string, string> = {}) => {
    const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as T;
  };
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana-panel@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
  });

  it("es el mes en curso hasta hoy, y su total es el gasto de «Este mes» de Estadísticas", async () => {
    const [g, e] = await Promise.all([pedir<GastoDelMes>("/api/panel/gasto-del-mes"), pedir<Estadisticas>("/api/estadisticas", { periodo: "mes" })]);
    expect(g).toMatchObject({ divisa: "PEN", limites: { desde: "2027-01-01", hasta: "2027-01-15" }, total: 218 });
    expect(g.total).toBe(e.resumen.gastos);
    expect(g.comercios.map((c) => [c.nombre, c.monto, c.compras])).toEqual([["Wong", 180, 2], ["Uber", 38, 1]]);
  });

  it("la tarjeta con su línea en dólares es una sola cuenta", async () => {
    const g = await pedir<GastoDelMes>("/api/panel/gasto-del-mes");
    expect(g.cuentas.map((c) => [c.nombre, c.monto])).toEqual([["Visa", 158], ["BCP", 60]]);
  });

  it("con el filtro de cuentas, lo mismo que Estadísticas con ese filtro", async () => {
    const q = { cuenta: id("Visa") };
    const [g, e] = await Promise.all([pedir<GastoDelMes>("/api/panel/gasto-del-mes", q), pedir<Estadisticas>("/api/estadisticas", { periodo: "mes", ...q })]);
    expect(g.total).toBe(158);
    expect(g.total).toBe(e.resumen.gastos);
  });

  it("un filtro mal escrito es un 400, no un 500", async () => {
    const r = await w.browser.request("/api/panel/gasto-del-mes?cuenta=BCP");
    expect(r.status).toBe(400);
  });
});

// ─── 3 · Lo que decide el cliente ──────────────────────────────────────────────────────────────────────────────

describe("el estado del Panel en el historial", () => {
  it("se guarda y se lee: período y los cuatro filtros", () => {
    const e = { periodo: { tipo: "30dias" as const }, filtros: { cuenta: "a,b", no_necesidad: "esencial", etiqueta: "t1", divisa: "USD" } };
    expect(leerEstadoPanel(guardarEstadoPanel(e), { tipo: "mes" })).toEqual(e);
    expect(cuantosFiltrosPanel(e.filtros)).toBe(5);
  });

  it("lo que no es suyo (nada, el texto de otra sección, la categoría) abre con el período de la app", () => {
    expect(leerEstadoPanel("", { tipo: "mes" })).toEqual({ periodo: { tipo: "mes" }, filtros: {} });
    expect(leerEstadoPanel('{"periodo":"anio"}', { tipo: "semana" })).toEqual({ periodo: { tipo: "semana" }, filtros: {} });
    expect(leerEstadoPanel('{"panel":1,"periodo":"anio","filtros":{"categoria":"x","cuenta":"c"}}', { tipo: "mes" })).toEqual({ periodo: { tipo: "anio" }, filtros: { cuenta: "c" } });
  });

  it("un rango a mano también", () => {
    const e = { periodo: { tipo: "rango" as const, desde: "2026-12-01", hasta: "2026-12-15" }, filtros: {} };
    expect(leerEstadoPanel(guardarEstadoPanel(e), { tipo: "mes" })).toEqual(e);
  });
});

describe("la moneda, traducida a cuentas para Estadísticas", () => {
  const cs = [
    { id: "pen1", divisa: "PEN" },
    { id: "pen2", divisa: "PEN" },
    { id: "usd1", divisa: "USD" },
  ];
  it("sin moneda, los filtros pasan igual", () => {
    expect(filtrosParaEstadisticas({ cuenta: "pen1", necesidad: "esencial" }, null)).toEqual({ cuenta: "pen1", necesidad: "esencial" });
  });
  it("con moneda, espera a saber la de cada cuenta", () => {
    expect(filtrosParaEstadisticas({ divisa: "USD" }, null)).toBeNull();
  });
  it("«Solo USD»: las cuentas en dólares", () => {
    expect(filtrosParaEstadisticas({ divisa: "USD", etiqueta: "t" }, cs)).toEqual({ cuenta: "usd1", etiqueta: "t" });
  });
  it("«Solo PEN» con una cuenta elegida: las que estén en las dos", () => {
    expect(filtrosParaEstadisticas({ divisa: "PEN", cuenta: "pen2,usd1" }, cs)).toEqual({ cuenta: "pen2" });
  });
  it("si no queda ninguna, no pasa nada (y no «todas»)", () => {
    expect(filtrosParaEstadisticas({ divisa: "EUR" }, cs)).toEqual({ cuenta: "00000000-0000-0000-0000-000000000000" });
  });
  it("«Sin PEN»: sin las cuentas en soles, junto a las que ya se ocultaban", () => {
    expect(filtrosParaEstadisticas({ no_divisa: "PEN", no_cuenta: "usd1" }, cs)).toEqual({ no_cuenta: "usd1,pen1,pen2" });
  });
  it("la consulta es la de Estadísticas; la del gasto del mes solo lleva las cuentas", () => {
    expect(consultaDe({ tipo: "mes" }, { cuenta: "a", necesidad: "esencial" })).toBe("periodo=mes&cuenta=a&necesidad=esencial");
    expect(consultaDelGasto({ cuenta: "a", no_cuenta: "b", necesidad: "esencial" })).toBe("cuenta=a&no_cuenta=b");
  });
});

describe("qué tarjetas salen, como en la app", () => {
  it("sin preferencias, todas las de Distribución", () => {
    expect(tarjetasDeDistribucion(null)).toEqual(["categorias", "subcategorias", "necesidades", "gasto", "etiquetas"]);
  });
  it("con preferencias: el orden y las ocultas de la app (valor guardado o nombre), torta y lista son una", () => {
    expect(tarjetasDeDistribucion({ orden: ["gasto_del_mes", "distribucion_por_etiquetas"], ocultos: ["categorias_torta", "subcategorias_principales", "gastos_por_naturaleza"] })).toEqual([
      "gasto",
      "etiquetas",
      "subcategorias",
      "categorias",
    ]);
    expect(tarjetasDeDistribucion({ orden: [], ocultos: ["gastoDelMes", "tagsPie"] })).toEqual(["categorias", "subcategorias", "necesidades"]);
  });
  it("Tendencias se ve salvo que la app la oculte", () => {
    expect(seVenTendencias(null)).toBe(true);
    expect(seVenTendencias(["distribucion", "tools"])).toBe(true);
    expect(seVenTendencias(["tendencias"])).toBe(false);
  });

  const pres = (id: string, porcentaje: number | null, o: object = {}) => ({ id, nombre: id, porcentaje, activo: true, ...o }) as ConFavorito;
  it("presupuestos: los favoritos en su orden", () => {
    const l = [pres("a", 90), pres("b", 10, { favorito: true, orden_favorito: 2 }), pres("c", 50, { favorito: true, orden_favorito: 1 }), pres("d", 99, { favorito: true, activo: false })];
    expect(presupuestosDelPanel(l).map((p) => p.id)).toEqual(["c", "b"]);
  });
  it("sin favoritos, los dos más gastados", () => {
    expect(presupuestosDelPanel([pres("a", 20), pres("b", 80), pres("c", null), pres("d", 50)]).map((p) => p.id)).toEqual(["b", "d"]);
  });
  it("los próximos cuatro pagos sin pagar", () => {
    const p = { proximos: ["a", "b", "c", "d", "e", "f"].map((id, i) => ({ id, pagado: i === 1 })) } as unknown as Pagos;
    expect(proximosPagos(p).map((x) => x.id)).toEqual(["a", "c", "d", "e"]);
  });
});

// ─── 4 · Las dos columnas ─────────────────────────────────────────────────────────────────────────────────────

describe("las columnas del Panel", () => {
  it("de fábrica: el mes a la izquierda, lo que viene a la derecha y la distribución debajo", () => {
    expect(columnasDelPanel(ORDEN_DE_LA_WEB)).toEqual({ izquierda: ["tendencias", "latestRecords"], derecha: ["planificacion"], pie: "distribucion" });
  });
  it("el orden elegido manda dentro de su columna", () => {
    expect(columnasDelPanel(["planificacion", "distribucion", "latestRecords", "tendencias"])).toEqual({ izquierda: ["distribucion", "latestRecords"], derecha: ["planificacion"], pie: "tendencias" });
  });
  it("con una sección oculta ya no hay nada debajo, y ninguna se pierde", () => {
    expect(columnasDelPanel(["latestRecords", "planificacion", "tendencias"])).toEqual({ izquierda: ["latestRecords", "tendencias"], derecha: ["planificacion"], pie: null });
    expect(columnasDelPanel(["planificacion"])).toEqual({ izquierda: [], derecha: ["planificacion"], pie: null });
    expect(columnasDelPanel([])).toEqual({ izquierda: [], derecha: [], pie: null });
  });
});

// ─── 5 · «Gastos de diciembre» ────────────────────────────────────────────────────────────────────────────────

describe("el gasto contra el período anterior", () => {
  const d = (gastos: number, antes: number | null) => ({ total: { gastos }, total_anterior: antes === null ? null : { gastos: antes } }) as unknown as Tendencias;
  it("compara a la misma altura: menos, más o igual", () => {
    expect(contraElAnterior(d(100, 173), null)).toEqual({ tipo: "menos", importe: 73 });
    expect(contraElAnterior(d(173, 100), null)).toEqual({ tipo: "mas", importe: 73 });
    expect(contraElAnterior(d(100.4, 100), null)).toEqual({ tipo: "igual", importe: 0 });
  });
  it("sin período anterior, o si en él no se gastó nada, no hay frase", () => {
    expect(contraElAnterior(d(100, null), null)).toBeNull();
    expect(contraElAnterior(d(100, 0), [0, 0])).toBeNull();
    // A estas alturas no se había gastado, pero después sí: la comparación vale.
    expect(contraElAnterior(d(100, 0), [0, 80])).toEqual({ tipo: "mas", importe: 100 });
  });
  it("la línea acumula lo gastado, y una devolución la baja", () => {
    expect(acumulado([{ gastos: 10 }, { gastos: 0 }, { gastos: -4 }])).toEqual([10, 10, 6]);
  });
  it("el anterior entero solo hace falta si el mes o el año aún corren", () => {
    const cal = { hoy: "2026-12-28", primerDia: 1 } as Parameters<typeof anteriorEntero>[1];
    expect(anteriorEntero({ tipo: "mes" }, cal)).toEqual({ tipo: "pasado" });
    expect(anteriorEntero({ tipo: "anio" }, cal)).toEqual({ tipo: "anio_pasado" });
    for (const tipo of ["pasado", "semana", "7dias", "30dias", "todo"] as const) expect(anteriorEntero({ tipo }, cal), tipo).toBeNull();
  });
  it("reconoce un mes natural", () => {
    expect(esUnMes({ tipo: "mes" }, { desde: "2026-12-01", hasta: "2026-12-05" })).toBe(true);
    expect(esUnMes({ tipo: "rango" }, { desde: "2028-02-01", hasta: "2028-02-29" })).toBe(true);
    expect(esUnMes({ tipo: "rango" }, { desde: "2026-12-01", hasta: "2026-12-30" })).toBe(false);
  });
  it("la rejilla va de cero a un número redondo, con cinco pasos como mucho", () => {
    expect(escala(3338)).toEqual([0, 1000, 2000, 3000, 4000]);
    expect(escala(5000)).toEqual([0, 1000, 2000, 3000, 4000, 5000]);
    expect(escala(0)).toEqual([0, 1]);
    for (const m of [0.7, 9, 11, 99.5, 1234, 48000, 7_654_321]) {
      const e = escala(m);
      expect(e.at(-1)!, String(m)).toBeGreaterThanOrEqual(m);
      expect(e.length, String(m)).toBeLessThanOrEqual(6);
    }
  });
});

// ─── 6 · Los estilos ──────────────────────────────────────────────────────────────────────────────────────────

describe("las hojas de estilo del Panel", () => {
  it.each(["panel.css", "insights-ia.css"])("%s: seis tamaños de letra, sin degradados ni colores sueltos", (hoja) => {
    const css = readFileSync(new URL(`../src/client/app/panel/${hoja}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const tamanos = [...css.matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)].map((m) => Number(m[1]));
    expect(tamanos.filter((n) => ![13, 15, 17, 22, 28, 44].includes(n))).toEqual([]);
    expect(css).not.toMatch(/gradient\(|#[0-9a-f]{3,8}\b|rgba?\(/i);
  });
});
