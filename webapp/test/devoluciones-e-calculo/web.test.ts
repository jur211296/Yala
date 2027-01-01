/**
 * «Mi parte» de un gasto con devoluciones en todas las cifras de Yala web (YAL-922). Los casos son los del iPhone, leídos de su
 * archivo (`YalaTests/DevolucionesECalculo/casos-mi-parte.json`); el cálculo de base está en `mcp/test/devoluciones-e-calculo/`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { YalaReader } from "../../../shared-core/src/data";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { TEXTOS } from "../../src/client/i18n/areas/flujo";
import { comparativa } from "../../src/worker/lecturas/comparativa";
import { cuentas, detalleDeCuenta } from "../../src/worker/lecturas/cuentas";
import { estadisticas, loCompartido } from "../../src/worker/lecturas/estadisticas";
import { flujoDeCaja } from "../../src/worker/lecturas/flujo";
import { opciones } from "../../src/worker/lecturas/flujoPlan";
import { gastoDelMes } from "../../src/worker/lecturas/panel";
import { detalleDePresupuesto, listaDePresupuestos } from "../../src/worker/lecturas/presupuestos";
import { proyeccion } from "../../src/worker/lecturas/proyeccion";
import { resumenRegistros } from "../../src/worker/lecturas/registros";
import { tendencias } from "../../src/worker/lecturas/tendencias";
import { panel } from "../../src/worker/data";
import { postgrest } from "../fakes";

interface Caso {
  nombre: string;
  gasto: number;
  devoluciones: { importe: number; tasa?: number }[];
  miParte: number;
}
const CASOS = (JSON.parse(readFileSync(new URL("../../../YalaTests/DevolucionesECalculo/casos-mi-parte.json", import.meta.url), "utf8")) as { casos: Caso[] }).casos;
const LA_MESA = CASOS[3]!;
const DE_MAS = CASOS.at(-1)!;

type Fila = Record<string, unknown>;
const uid = (n: number) => `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [BCP, GRUPOS, COMIDA, TAXIS, SUELDO, CENAS, PRESTAMO, VIAJE, LIMITE, PLAN] = [1, 2, 11, 12, 13, 21, 22, 31, 41, 51].map(uid) as [string, string, string, string, string, string, string, string, string, string];

let n = 1000;
const mov = (dia: string, amount: number, o: Fila = {}): Fila => ({
  sync_id: uid(++n), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: null, category_ref: COMIDA, subcategory_ref: CENAS, account_ref: BCP, tag_refs: [],
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null,
  transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, meta_ref: null, refund_bag_id: null, created_at: `${dia}T17:00:00Z`, ...o,
});
/** La mesa del 30 de diciembre y sus devoluciones, desde el 2 de enero; con un taxi y el sueldo de diciembre. */
const mesa = (c: Pick<Caso, "gasto" | "devoluciones">, gasto: Fila = {}): Fila[] => [
  mov("2025-12-30", c.gasto, { refund_bag_id: "mesa", ...gasto }),
  ...c.devoluciones.map(({ importe, tasa }, i) => mov(`2026-01-0${i + 2}`, importe, { refund_bag_id: "mesa", ...(tasa ? { currency_code: "USD", amount_in_preferred_currency: importe * tasa } : {}) })),
  mov("2025-12-03", -50, { category_ref: TAXIS, subcategory_ref: null }),
  mov("2025-12-01", 3000, { category_ref: SUELDO, subcategory_ref: null }),
];

function nube(tx: Fila[], { ahora = "2026-01-20", prefs = {} as Record<string, string>, sinColumna = false, otras = {} as Record<string, Fila[]> } = {}) {
  const tablas: Record<string, Fila[]> = {
    accounts: [
      { sync_id: BCP, name: "BCP", currency_code: "PEN", type: "checking", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null },
      { sync_id: GRUPOS, name: "Grupos", currency_code: "PEN", type: "checking", is_archived: false, exclude_from_statistics: false, is_system_account: true, parent_account_id: null },
    ],
    categories: [[COMIDA, "Comida", false], [TAXIS, "Taxis", false], [SUELDO, "Sueldo", true]].map(([sync_id, name, is_income], i) => ({ sync_id, name, is_income, is_visible: true, sort_order: i })),
    subcategories: [{ sync_id: CENAS, name: "Cenas", category_ref: COMIDA, is_visible: true, sort_order: 0 }, { sync_id: PRESTAMO, name: "Préstamo a grupos", category_ref: SUELDO, is_visible: true, is_system: true, sort_order: 1 }],
    tags: [{ sync_id: VIAJE, name: "Viaje" }],
    budgets: [{ sync_id: LIMITE, name: "Comida", currency_code: "PEN", limit_amount: 500, period_type: "monthly", subcategory_ids: [CENAS], account_ids: [], tag_refs: [], natures: [], is_active: true, include_shared_expenses: true }],
    cashflow_plans: [{ sync_id: PLAN, name: "Plan", is_active: true, default_months_back: 3, default_months_ahead: 3, created_at: "2025-01-01T00:00:00Z" }],
    user_preferences: Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", firstWeekday: "2", ...prefs }).map(([key, value]) => ({ key, value })),
    tx_items: tx,
    ...otras,
  };
  const pedidas: string[] = [];
  const fetcher = async (url: string | URL | Request) => {
    const u = new URL(String(url));
    const tabla = u.pathname.split("/").at(-1)!;
    const columnas = (u.searchParams.get("select") ?? "").split(",");
    pedidas.push(`${tabla}?${decodeURIComponent(u.search)}`);
    if (sinColumna && tabla === "tx_items" && columnas.includes("refund_bag_id")) return Response.json({ code: "42703", message: "column tx_items.refund_bag_id does not exist" }, { status: 400 });
    return Response.json(postgrest((tablas[tabla] ?? []).map((f) => ({ deleted: false, ...f })), u.searchParams).map((f) => Object.fromEntries(columnas.map((c) => [c, f[c] ?? null]))));
  };
  const env = { SUPABASE_URL: "https://ejemplo.supabase.co", SUPABASE_ANON_KEY: "anon", DEFAULT_TIMEZONE: "America/Lima" };
  const ctx = (): ToolContext => ({ reader: new YalaReader(env, "t", fetcher), env, now: new Date(`${ahora}T17:00:00Z`) });
  return { ctx, pedidas };
}
const q = (o: Record<string, string>) => new URLSearchParams(o);
const DICIEMBRE = "2025-12-01_2025-12-31";
const ENERO = "mes";

describe("los casos del iPhone, en las pantallas de la web", () => {
  it.each(CASOS)("$nombre: diciembre cuenta $miParte en todas, y enero nada", async (c) => {
    const { ctx } = nube(mesa(c));
    const todo = c.miParte + 50;

    const e = await estadisticas(ctx(), q({ periodo: DICIEMBRE }));
    expect([e.resumen.gastos, e.resumen.ingresos]).toEqual([todo, 3000]);
    expect(e.distribucion.categorias.find((x) => x.nombre === "Comida")?.importe).toBe(c.miParte);
    const enero = await estadisticas(ctx(), q({ periodo: ENERO }));
    expect([enero.resumen.gastos, enero.resumen.ingresos]).toEqual([0, 0]);

    const r = await resumenRegistros(ctx(), q({ periodo: DICIEMBRE }));
    expect([r.gastos, r.dias["2025-12-30"]]).toEqual([todo, c.miParte]);
    expect((await resumenRegistros(ctx(), q({ periodo: ENERO }))).gastos).toBe(0);

    expect((await tendencias(ctx(), q({ periodo: DICIEMBRE }))).total.gastos).toBe(todo);
    const t = await comparativa(ctx(), q({ periodo: DICIEMBRE }));
    expect(t.meses.find((m) => m.mes === "2025-12")?.gastos).toBe(todo);

    // Solo gastos: la tarjeta y la ficha de la cuenta. El saldo sigue con el dinero real.
    const saldo = 2850 + c.devoluciones.reduce((s, d) => s + d.importe * (d.tasa ?? 1), 0);
    const lista = await cuentas(ctx(), q({ gastado: DICIEMBRE }));
    expect(lista.cuentas.find((x) => x.id === BCP)?.gastado).toBe(todo);
    const ficha = (await detalleDeCuenta(ctx(), q({ id: BCP, periodo: DICIEMBRE }))).miembros[0]!;
    expect([ficha.gastado, ficha.salio, ficha.entro]).toEqual([todo, 150, 3000]);
    if (!c.devoluciones.some((d) => d.tasa)) expect(ficha.saldo).toBeCloseTo(saldo);
  });

  it.each(CASOS)("$nombre: el presupuesto y el Panel del mes del gasto, con la devolución en otro mes", async (c) => {
    // El gasto, este mes; las devoluciones, el anterior: cada pantalla solo lee los días de su período.
    const filas = mesa(c).map((t, i) => ({ ...t, date: i === 0 ? "2026-01-10T17:00:00Z" : `2025-12-${String(i).padStart(2, "0")}T17:00:00Z`, local_day: null }));
    const { ctx } = nube(filas);
    expect((await listaDePresupuestos(ctx())).presupuestos[0]!.gastado).toBe(c.miParte);
    const d = (await detalleDePresupuesto(ctx(), q({ id: LIMITE }))).presupuesto!;
    expect([d.gastado, d.registros.reduce((s, x) => s + x.importe, 0)]).toEqual([c.miParte, c.miParte]);
    const panel = JSON.stringify(await gastoDelMes(ctx(), q({})));
    if (c.miParte > 0) expect(panel).toContain(String(c.miParte));
    else expect(panel).not.toContain("100");
  });
});

describe("si devolvieron de más, resta también donde se suma sin signo", () => {
  const filas = mesa(DE_MAS, { tag_refs: [VIAJE] }).map((t) => (t.amount === -50 ? { ...t, date: "2025-12-30T17:00:00Z", local_day: "2025-12-30", tag_refs: [VIAJE] } : t));

  it("etiquetas, día de la semana y mayor gasto", async () => {
    const e = await estadisticas(nube(filas).ctx(), q({ periodo: DICIEMBRE }));
    expect(e.distribucion.etiquetas.map((x) => [x.nombre, x.importe, x.porcentaje])).toEqual([["Viaje", 30, 100]]);
    expect([e.distribucion.total_etiquetas?.importe, e.resumen.gasto_mas_alto?.importe]).toEqual([30, 50]);
    const t = await tendencias(nube(filas).ctx(), q({ periodo: DICIEMBRE }));
    expect(t.semana?.dias.reduce((s, d) => s + d.total, 0)).toBe(30);
  });

  it("lo de tus grupos: el nombre que más pesa se mide con el mismo signo que el total", () => {
    const f = (name: string, valor: number, tamano: number) => ({ tx: { split_expense_id: "g", balance_adjustment_type: null, split_lines_raw: null }, sub: { name }, cat: null, ingreso: false, valor, tamano, aprox: 0 });
    const c = loCompartido([f("Cena", 60, 60), f("Cena", -20, -20), f("Taxi", 30, 30)] as never, null, { isSuppressed: () => false });
    expect(c).toMatchObject({ total: 70, mayor: { nombre: "Cena", porcentaje: expect.closeTo((40 / 70) * 100, 0) } });
  });

  it("no se vuelve ingreso aunque el gasto no tenga categoría", async () => {
    const e = await estadisticas(nube(filas.map((t) => (t.refund_bag_id ? { ...t, category_ref: null, subcategory_ref: null } : t))).ctx(), q({ periodo: DICIEMBRE }));
    expect([e.resumen.gastos, e.resumen.ingresos]).toEqual([30, 3000]);
  });
});

describe("el Flujo de caja", () => {
  const meses = async (filas: Fila[], ahora = "2026-01-20") => new Map((await flujoDeCaja(nube(filas, { ahora }).ctx())).meses.map((m) => [m.mes.slice(0, 7), m]));
  const cuadra = (m: { empieza: number | null; entro: number; falta_entrar: number; salio: number; falta_salir: number; cierra: number | null; movio: { importe: number }[] }) =>
    expect(m.empieza! + m.entro + m.falta_entrar - m.salio - m.falta_salir + m.movio.reduce((s, x) => s + x.importe, 0)).toBeCloseTo(m.cierra!);

  it("nombra lo que mueve el saldo: −85 en diciembre y +85 en enero, y cuadra", async () => {
    const m = await meses(mesa(LA_MESA));
    const [dic, ene] = [m.get("2025-12")!, m.get("2026-01")!];
    expect([dic.salio, dic.movio, ene.salio, ene.entro, ene.movio]).toEqual([65, [{ motivo: "devoluciones", importe: -85 }], 0, 0, [{ motivo: "devoluciones", importe: 85 }]]);
    [dic, ene].forEach(cuadra);
  });

  it("sobre un gasto de grupo, cada motivo se lleva lo suyo", async () => {
    const filas = [
      mov("2025-12-30", -300, { refund_bag_id: "mesa", split_expense_id: "g" }),
      mov("2025-12-30", 200, { split_expense_id: "g", account_ref: GRUPOS, subcategory_ref: PRESTAMO, category_ref: SUELDO }),
      mov("2026-01-04", 30, { refund_bag_id: "mesa" }),
    ];
    const dic = (await meses(filas)).get("2025-12")!;
    expect(dic.salio).toBe(70);
    expect(dic.movio.find((x) => x.motivo === "devoluciones")?.importe).toBe(-30);
    cuadra(dic);
  });

  it("con fecha por delante, sube el cierre en su día sin ser ingreso", async () => {
    const filas = mesa(LA_MESA);
    const ene = (await meses(filas, "2026-01-03")).get("2026-01")!;
    // Hasta hoy llegaron dos de 30; la de 25 llega mañana.
    expect([ene.entro + ene.falta_entrar, ene.movio]).toEqual([0, [{ motivo: "devoluciones", importe: 85 }]]);
    cuadra(ene);
    // Ver proyectado: lo mismo que si ya hubiera llegado, más esos 25 en su día.
    const lee = async (tx: Fila[]) => (await proyeccion(nube(tx, { ahora: "2026-01-03" }).ctx(), q({ periodo: "mes" })))!;
    const [con, ya] = [await lee(filas), await lee(filas.map((t) => (t.amount === 25 ? { ...t, date: "2026-01-03T12:00:00Z", local_day: "2026-01-03" } : t)))];
    for (const k of [0, con.dias.length - 1]) expect(con.saldo.mas[k]! - ya.saldo.mas[k]!).toBeCloseTo(25);
    expect([con.ingresos.mas, con.gastos.mas]).toEqual([ya.ingresos.mas, ya.gastos.mas]);
  });

  it("una devolución que además salda un préstamo por delante cuenta una sola vez", async () => {
    const llega = mov("2026-01-05", 30, { refund_bag_id: "mesa" });
    const n = nube([mov("2025-12-30", -100, { refund_bag_id: "mesa" }), llega], { ahora: "2026-01-03", otras: { inbox_drafts: [{ sync_id: uid(61), status_raw: "approved", split_settlement_id: "pago", approved_transaction_ref: llega.sync_id }] } });
    const pago = { importe: 30, divisa: "PEN", fechaAcordada: null, nota: null };
    const ana = { nombre: "Ana", pagos: [{ ...pago, id: "prestamo", deMi: true, esPrestamo: true, fecha: "2025-12-20T17:00:00Z" }, { ...pago, id: "pago", deMi: false, esPrestamo: false, fecha: "2026-01-05T17:00:00Z" }] };
    const ene = (await flujoDeCaja(n.ctx(), async () => [ana])).meses.find((m) => m.mes.startsWith("2026-01"))!;
    expect(ene.movio).toEqual([{ motivo: "devoluciones", importe: 30 }]);
    cuadra(ene);
  });

  it("«en 6 meses» cuenta mi parte", async () => {
    const o = await opciones(nube(mesa(LA_MESA)).ctx());
    expect(o.categorias.find((x) => x.nombre === "Comida")?.seis_meses).toBe(15);
  });

  it("los 16 idiomas tienen el nombre de la partida, el mismo del iPhone", () => {
    expect(Object.keys(TEXTOS)).toHaveLength(16);
    for (const [idioma, t] of Object.entries(TEXTOS)) {
      const tabla = readFileSync(new URL(`../../../Yala/Resources/${idioma}.lproj/DevolucionesECalculo.strings`, import.meta.url), "utf8");
      expect(t.motivos.devoluciones).toBe(/partida" = "(.*)";/.exec(tabla)![1]);
    }
  });
});

describe("una cuenta eliminada y la ficha de la cuenta", () => {
  const mes = async (filas: Fila[]) => ((await panel(nube(filas).ctx())).mes as { gastos: { total: number } | number }).gastos;
  it.each([
    ["la del gasto", [mov("2026-01-05", -100, { refund_bag_id: "b", account_ref: uid(99) }), mov("2026-01-06", 30, { refund_bag_id: "b" }), mov("2026-01-07", -200)], 200],
    ["la de la devolución", [mov("2026-01-05", -100, { refund_bag_id: "b" }), mov("2026-01-06", 30, { refund_bag_id: "b", account_ref: uid(99) })], 70],
  ] as const)("sin %s, el mes del Panel dice lo mismo que Estadísticas", async (_, filas, total) => {
    expect((await estadisticas(nube([...filas]).ctx(), q({ periodo: ENERO }))).resumen.gastos).toBe(total);
    expect(JSON.stringify(await mes([...filas]))).toContain(String(total));
  });

  it("marca «≈» la categoría si la devolución se convirtió con una tasa dudosa, y cuenta un solo movimiento", async () => {
    const filas = [mov("2026-01-05", -100, { refund_bag_id: "b" }), mov("2026-01-06", 20, { refund_bag_id: "b", currency_code: "USD", amount_in_preferred_currency: 70, is_exchange_rate_provisional: true })];
    const trozo = async (tx: Fila[]) => (await detalleDeCuenta(nube(tx).ctx(), q({ id: BCP, periodo: ENERO }))).miembros[0]!.categorias.map((c) => [c.importe, c.movimientos, c.aproximado]);
    expect(await trozo(filas)).toEqual([[30, 1, true]]);
    expect(await trozo(filas.map((t) => ({ ...t, is_exchange_rate_provisional: false })))).toEqual([[30, 1, false]]);

    // Un gasto en dólares en la cuenta en soles: la duda se mide en soles, como el importe (35 de 315, no 10 de 315). Del día en que llegó la devolución no hay tasa.
    const enDolares = [
      mov("2026-01-05", -100, { refund_bag_id: "b", currency_code: "USD", amount_in_preferred_currency: -350 }),
      mov("2026-01-06", 35, { refund_bag_id: "b", is_exchange_rate_provisional: true }),
    ];
    const fx = { exchange_rates: ["2026-01-05"].map((date_key) => ({ sync_id: date_key, date_key, base: "USD", rates: { USD: 1, PEN: 3.5 }, timestamp: `${date_key}T12:00:00Z` })) };
    const r = (await detalleDeCuenta(nube(enDolares, { otras: fx }).ctx(), q({ id: BCP, periodo: ENERO }))).miembros[0]!.categorias;
    expect(r.map((c) => [c.importe, c.aproximado])).toEqual([[315, true]]);
  });
});

describe("lo que no cambia", () => {
  const sinUniones = mesa(LA_MESA).map((t): Fila => ({ ...t, refund_bag_id: null }));
  const todas = async (o: Parameters<typeof nube>[1], tx: Fila[]) => {
    const { ctx, pedidas } = nube(tx, o);
    const salida = JSON.stringify([
      await estadisticas(ctx(), q({ periodo: DICIEMBRE })), await resumenRegistros(ctx(), q({ periodo: "todo" })), await cuentas(ctx(), q({ gastado: DICIEMBRE })),
      await detalleDeCuenta(ctx(), q({ id: BCP, periodo: "todo" })), await listaDePresupuestos(ctx()), await flujoDeCaja(ctx()),
    ]);
    return { salida, pedidas };
  };

  it("sin uniones, o con la nube todavía sin la columna, las cifras son las mismas y no se busca ninguna", async () => {
    const hoy = await todas({}, sinUniones);
    const sinSql = await todas({ sinColumna: true }, mesa(LA_MESA).map((t, i) => ({ ...t, sync_id: sinUniones[i]!.sync_id })));
    expect(sinSql.salida).toBe(hoy.salida);
    for (const x of [hoy, sinSql]) expect(x.pedidas.some((p) => p.includes("refund_bag_id=in."))).toBe(false);
  });

  it("con lo de grupos fuera de Estadísticas, la devolución de un gasto de grupo no resta sola en su mes", async () => {
    const filas = [mov("2025-12-30", -300, { refund_bag_id: "mesa", split_expense_id: "g" }), mov("2026-01-04", 30, { refund_bag_id: "mesa" }), mov("2026-01-05", -40)];
    const e = await estadisticas(nube(filas, { prefs: { includeGroupTransactionsInStats: "false" } }).ctx(), q({ periodo: ENERO }));
    expect(e.resumen.gastos).toBe(40);
  });
});
