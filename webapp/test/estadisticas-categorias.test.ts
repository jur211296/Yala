/**
 * Estadísticas por períodos, categorías y filtros (lote 4 de la auditoría del 16-dic-2026).
 *
 * Los primeros bloques son los casos de `TopSubcategoriesCalculatorTests`, `TagSpendingCalculatorTests` y
 * `AntExpensesCalculatorTests` de la app, con sus números; los del período anterior, los de `PreviousPeriodHelperTests` y
 * `DateAlignmentHelperTests`. El resto va contra el PostgREST falso, y se compara con el núcleo compartido.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import { distribution, statsPeriods, type StatsContext } from "../../shared-core/src/logic/stats";
import type { CategoryRow, SubcategoryRow, TagRow, TxRow } from "../../shared-core/src/logic/types";
import type { PaginaRegistros } from "../src/client/app/api";
import { cuantosFiltros, guardarEstado, leerEstado, repartoDe, type Estadisticas, type EstadoEst, type Lado, type TrozoCategoria } from "../src/client/app/estadisticas/tipos";
import { anteriorA, filasDe, repartir } from "../src/worker/lecturas/estadisticas";
import { gastosHormiga, type GastoHormiga } from "../src/worker/lecturas/hormiga";
import type { Calendario, Periodo } from "../src/worker/lecturas/periodos";
import { world, type World } from "./fakes";

// ─── Las piezas de los tests de Swift ──────────────────────────────────────────────────────────────────────────

const HOY = "2026-07-15";
const cat = (sync_id: string, is_income = false) => ({ sync_id, name: sync_id, is_income, is_visible: true, sort_order: 1 }) as CategoryRow;
const sub = (sync_id: string, category_ref: string, nature_raw_value: string | null = null) => ({ sync_id, name: sync_id, category_ref, nature_raw_value }) as SubcategoryRow;
const tag = (sync_id: string): TagRow => ({ sync_id, name: sync_id });
let n = 0;
function tx(amount: number, o: Partial<TxRow> = {}): TxRow {
  return {
    sync_id: `t${++n}`, date: `${o.local_day ?? HOY}T12:00:00Z`, local_day: HOY, amount, currency_code: "USD", note: "", category_ref: null, subcategory_ref: null, account_ref: null, tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "USD", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, ...o,
  };
}
const lookup = buildLookup({
  accounts: [],
  categories: [cat("Food"), cat("Transport"), cat("Groceries"), cat("General"), cat("Salary", true), cat("Work", true)],
  subcategories: [sub("Restaurants", "Food", "opcional"), sub("Mercado", "Food", "esencial"), sub("Coffee", "Food"), sub("Gas", "Transport", "prioritaria"), sub("Wages", "Salary")],
  tags: ["Food", "Small", "Big", "A", "B", "Salary", "Mixed"].map(tag),
});
const ctx = (rates = buildRateBook([])): StatsContext => ({ today: HOY, tz: "UTC", preferredCurrency: "USD", rates });
const lim = { desde: "2026-06-16", hasta: HOY };
const reparto = (txs: TxRow[], lado: Lado = "gasto", c = ctx()) => repartir(filasDe(txs, lookup, lim, c), null, lado, lookup);
const food = (amount: number, subcategory_ref: string | null = null, o: Partial<TxRow> = {}) => tx(amount, { category_ref: "Food", subcategory_ref, ...o });

describe("subcategorías (`TopSubcategoriesCalculatorTests`)", () => {
  const subs = (txs: TxRow[], c = ctx()) => reparto(txs, "gasto", c).subcategorias;
  it("sin movimientos, nada", () => expect(reparto([])).toMatchObject({ total: 0, categorias: [], subcategorias: [], etiquetas: [], necesidades: [] }));
  it("una sola: el 100 % del total y de su categoría", () => {
    const r = reparto([food(-100, "Restaurants")]);
    expect(r.subcategorias).toMatchObject([{ nombre: "Restaurants", importe: 100, porcentaje: 100 }]);
    expect(r.categorias[0]!.subcategorias).toMatchObject([{ porcentaje: 100 }]);
  });
  it("sin subcategoría: su fila, dentro de la categoría", () => {
    expect(subs([food(-100)])).toMatchObject([{ id: null, nombre: null, categoria: "Food", importe: 100 }]);
  });
  it("dos de la misma categoría: 60 % y 40 %", () => {
    const r = reparto([food(-300, "Restaurants"), food(-200, "Mercado")]);
    for (const lista of [r.subcategorias, r.categorias[0]!.subcategorias]) expect(lista.map((s) => [s.nombre, s.porcentaje])).toEqual([["Restaurants", 60], ["Mercado", 40]]);
  });
  it("de mayor a menor", () => expect(subs([food(-50, "Coffee"), food(-500, "Restaurants")]).map((s) => s.nombre)).toEqual(["Restaurants", "Coffee"]));
  it("una transferencia no entra", () => expect(subs([food(-100, "Restaurants", { balance_adjustment_type: "transfer" })])).toEqual([]));
  it("en otra divisa, convertida con la tasa de su día: 50 × 2 = 100", () => {
    const rates = buildRateBook([{ sync_id: "r", date_key: HOY, base: "USD", rates: { EUR: 0.5 }, timestamp: null } as never]);
    expect(subs([food(-50, "Restaurants", { currency_code: "EUR", preferred_currency_code: "EUR" })], ctx(rates))[0]!.importe).toBe(100);
  });
  it("dentro de una categoría el porcentaje es sobre ella; en la lista, sobre todo", () => {
    const r = reparto([food(-300, "Restaurants"), food(-200, "Mercado"), tx(-200, { category_ref: "Transport", subcategory_ref: "Gas" })]);
    expect(r.categorias.find((c) => c.id === "Food")!.subcategorias.map((s) => s.porcentaje)).toEqual([60, 40]);
    const de = (x: string) => r.subcategorias.find((s) => s.nombre === x)!.porcentaje;
    expect(de("Restaurants")).toBeCloseTo(42.857, 2);
    expect(de("Mercado")).toBeCloseTo(28.571, 2);
  });
  it("los ingresos no están entre los gastos, y sí entre los ingresos", () => {
    const txs = [tx(5000, { category_ref: "Salary", subcategory_ref: "Wages" })];
    expect(subs(txs)).toEqual([]);
    expect(reparto(txs, "ingreso").subcategorias).toMatchObject([{ nombre: "Wages", importe: 5000 }]);
  });
});

describe("por comercio y por cuenta", () => {
  it("el mismo comercio escrito de dos formas es uno, con el nombre de su compra más grande", () => {
    const r = reparto([food(-10, "Coffee", { note: "starbucks" }), food(-30, "Coffee", { note: "Starbucks" }), food(-5, "Coffee")]);
    expect(r.comercios.map((x) => [x.nombre, x.importe, x.movimientos])).toEqual([["Starbucks", 40, 2], [null, 5, 1]]);
    expect(r.comercios.reduce((s, x) => s + x.importe, 0)).toBe(r.total);
  });
  it("cada cuenta con lo suyo; las líneas de una cuenta van con ella", () => {
    const cuentas = buildLookup({
      accounts: [{ sync_id: "a", name: "BCP", currency_code: "USD", sort_order: 1 }, { sync_id: "b", name: "Efectivo", currency_code: "USD", sort_order: 2 }] as never,
      categories: [cat("Food")], subcategories: [], tags: [],
    });
    const r = repartir(filasDe([food(-10, null, { account_ref: "a" }), food(-30, null, { account_ref: "b" }), food(-5, null, { account_ref: "a" })], cuentas, lim, ctx()), null, "gasto", cuentas);
    expect(r.cuentas.map((x) => [x.id, x.nombre, x.importe])).toEqual([["b", "Efectivo", 30], ["a", "BCP", 15]]);
  });
});

describe("etiquetas (`TagSpendingCalculatorTests`)", () => {
  const tags = (txs: TxRow[], lado: Lado = "gasto") => reparto(txs, lado).etiquetas.map((e) => [e.nombre, e.importe, e.porcentaje]);
  const con = (amount: number, tag_refs: string[], o: Partial<TxRow> = {}) => tx(amount, { category_ref: "Groceries", tag_refs, ...o });
  it.each<[string, TxRow[], Lado, unknown[]]>([
    ["una", [con(-100, ["Food"])], "gasto", [["Food", 100, 100]]],
    ["la misma dos veces suma", [con(-100, ["Food"]), con(-200, ["Food"])], "gasto", [["Food", 300, 100]]],
    ["de mayor a menor", [con(-100, ["Small"]), con(-500, ["Big"])], "gasto", [["Big", 500, 83.33], ["Small", 100, 16.67]]],
    ["60 % y 40 %", [con(-300, ["A"]), con(-200, ["B"])], "gasto", [["A", 300, 60], ["B", 200, 40]]],
    ["un movimiento con dos cuenta entero en las dos", [con(-100, ["A", "B"])], "gasto", [["A", 100, 50], ["B", 100, 50]]],
    ["fuera del período no entra", [con(-100, ["Food"], { local_day: "2025-07-15" })], "gasto", []],
    ["sin categoría cuenta por su signo", [con(-100, ["Food"], { category_ref: null }), con(70, ["Food"], { category_ref: null })], "gasto", [["Food", 100, 100]]],
    ["sin etiquetas no entra", [tx(-100, { category_ref: "Groceries" }), con(-100, [])], "gasto", []],
    ["una transferencia no entra", [con(-100, ["Food"], { balance_adjustment_type: "transfer" })], "gasto", []],
    ["un ingreso no está en los gastos", [con(5000, ["Salary"], { category_ref: "Work" })], "gasto", []],
    ["y sí en los ingresos", [con(5000, ["Salary"], { category_ref: "Work" })], "ingreso", [["Salary", 5000, 100]]],
    ["los dos lados suman", [con(-100, ["Mixed"]), con(200, ["Mixed"], { category_ref: "Work" })], "ambos", [["Mixed", 300, 100]]],
    ["la de una etiqueta borrada no sale", [con(-100, ["ya-no-existe"])], "gasto", []],
  ])("%s", (_, txs, lado, esperado) => expect(tags(txs, lado)).toEqual(esperado));
});

describe("devoluciones", () => {
  // Comida: 100 de restaurante y 20 devueltos en el mercado. Transporte: solo una devolución.
  const txs = [food(-100, "Restaurants"), food(20, "Mercado"), tx(15, { category_ref: "Transport", subcategory_ref: "Gas" }), tx(-40)];
  const r = reparto(txs);
  it("el donut no pasa del 100 %, y lo devuelto no es parte de él", () => {
    expect(r.categorias.map((c) => [c.nombre, c.importe, c.porcentaje])).toEqual([["Food", 80, 66.67], [null, 40, 33.33], ["Transport", -15, 0]]);
    for (const lista of [r.categorias, r.subcategorias, r.necesidades]) expect(lista.reduce((s, c) => s + c.porcentaje, 0)).toBeLessThanOrEqual(100.02);
  });
  it("las subcategorías suman su categoría, y las categorías, el total", () => {
    for (const c of r.categorias) if (c.id) expect(c.subcategorias.reduce((s, x) => s + x.importe, 0)).toBeCloseTo(c.importe, 2);
    expect(r.total).toBe(105);
    for (const lista of [r.categorias, r.subcategorias, r.necesidades]) expect(lista.reduce((s, x) => s + x.importe, 0)).toBeCloseTo(r.total, 2);
  });
  it("las cifras, con su signo, los porcentajes y el orden son los del núcleo (la app)", () => {
    const conCuenta = buildLookup({ accounts: [{ sync_id: "c", name: "c" } as never], categories: [...lookup.categories.values()] });
    const suyas = txs.map((t) => ({ ...t, account_ref: "c" }));
    const app = distribution(suyas, conCuenta, { ...lim, etiqueta: "" }, ctx());
    expect(r.categorias.map((c) => [c.id, c.importe, c.porcentaje, c.movimientos])).toEqual(app.categorias.map((c) => [c.id, c.importe, c.porcentaje, c.movimientos]));
  });
  it("con los dos lados, «Sin categoría» suma cada lado sin restarlos", () => {
    expect(reparto([tx(-40), tx(100)], "ambos")).toMatchObject({ total: 140, categorias: [{ id: null, importe: 140, movimientos: 2 }] });
  });
});

describe("necesidad (`NeedTrendHelper`)", () => {
  it("solo gastos, por la puesta a mano y, si no, la de su subcategoría; lo demás, sin clasificar", () => {
    // El gasto en Gas (prioritaria) marcado a mano «opcional» cuenta como opcional (YAL-567, `effectiveNeed`).
    const txs = [food(-10, "Restaurants"), food(-30, "Mercado"), food(-5), tx(-5), tx(-50, { category_ref: "Transport", subcategory_ref: "Gas", need_override: "opcional" }), tx(999, { category_ref: "Work" })];
    const esperado = [["esencial", 30], ["opcional", 60], ["sin_clasificacion", 10]];
    expect(reparto(txs).necesidades.map((x) => [x.id, x.importe])).toEqual(esperado);
    expect(reparto(txs, "ambos").necesidades.map((x) => [x.id, x.importe])).toEqual(esperado);
    expect(reparto(txs, "ingreso").necesidades).toEqual([]);
  });
});

describe("gastos hormiga (`AntExpensesCalculatorTests`)", () => {
  const g = (amount: number, note: string | null, o: Partial<GastoHormiga["tx"]> & { ingreso?: boolean; sub?: string } = {}): GastoHormiga => {
    const { ingreso = false, sub = null, ...t } = o;
    return { tx: { amount, note, scheduled_payment_ref: null, balance_adjustment_type: null, ...t }, ingreso, subcategoria: sub, importe: Math.abs(amount), aprox: 0 };
  };
  const x = (veces: number, ...a: Parameters<typeof g>) => Array.from({ length: veces }, () => g(...a));
  const cafes = [g(-8, "Café"), g(-8, "café "), g(-8, "CAFÉ"), g(-8, "Café")];
  const grandes = [g(-2200, "Alquiler"), g(-400, "Súper"), g(-150, "Zapatillas"), g(-90, "Cena")];
  const mes = [...cafes, ...x(3, -12, "Taxi"), ...grandes];
  const nombres = (gs: GastoHormiga[]) => gastosHormiga(gs, 30)?.grupos.map((y) => y.nombre);

  it("agrupa sin mayúsculas ni espacios, y suma solo lo que se repite", () => {
    expect(gastosHormiga(mes, 30)).toEqual({
      total: 68, compras: 7, aproximado: false, tope: 12, ritmo: null,
      grupos: [
        { nombre: "Taxi", veces: 3, total: 36, aproximado: false, notas: ["Taxi"], sub: null },
        { nombre: "Café", veces: 4, total: 32, aproximado: false, notas: ["CAFÉ", "Café", "café "], sub: null },
      ],
    });
  });
  it("dos veces no; tres sí", () => expect(nombres([...cafes, ...x(2, -12, "Taxi"), ...grandes])).toEqual(["Café"]));
  it("por encima de la mediana no cuenta, aunque se repita", () => {
    expect(nombres([g(-2, "Chicle"), g(-3, "Agua"), g(-5, "Pan"), ...x(3, -8, "Café"), ...x(3, -200, "Gasolina"), g(-500, "Súper"), g(-600, "Viaje")])).toEqual(["Café"]);
  });
  it("ingresos, devoluciones, transferencias y pagos planificados no entran", () => {
    const reales = [-200, -300, -500, -250, -350, -450].map((v, i) => g(v, `Grande ${i}`));
    expect(gastosHormiga([...reales, ...x(3, -5, "Propina", { ingreso: true }), ...x(3, 4, "Reembolso"), ...x(3, -3, "Ahorro", { balance_adjustment_type: "transfer" }), ...x(3, -6, "Spotify", { scheduled_payment_ref: "p" })], 30)).toBeNull();
  });
  it("sin nota, la subcategoría; sin ninguna, nada que nombrar", () => {
    const base = [g(-200, "Súper"), g(-300, "Ropa"), g(-500, "Viaje")];
    expect(nombres([...base, ...x(3, -5, null, { sub: "Snacks" }), ...x(3, -4, "Chicle")])?.sort()).toEqual(["Chicle", "Snacks"]);
    expect(gastosHormiga([...base, ...x(4, -5, null)], 30)).toBeNull();
  });
  it("con pocos gastos no hay tarjeta", () => expect(gastosHormiga([...x(3, -8, "Café"), g(-100, "Cena")], 30)).toBeNull());
  it("un período largo trae su equivalente al mes", () => expect(gastosHormiga(mes, 90)!.ritmo).toEqual({ tipo: "al_mes", importe: 22.67 })); // 68 / 90 × 30
});

describe("el período anterior, alineado", () => {
  const p = (tipo: Periodo["tipo"], o: Partial<Periodo> = {}): Periodo => ({ tipo, ...o });
  it.each<[string, Periodo, string, [string, string] | null]>([
    ["esta semana (miércoles) → lunes a miércoles de la anterior", p("semana"), "2026-07-08", ["2026-06-29", "2026-07-01"]],
    ["últimos 7 días → los 7 de antes", p("7dias"), "2026-07-15", ["2026-07-02", "2026-07-08"]],
    ["últimos 30 días → los 30 de antes", p("30dias"), "2026-07-15", ["2026-05-17", "2026-06-15"]],
    ["este mes → los mismos días", p("mes"), "2026-03-15", ["2026-02-01", "2026-02-15"]],
    ["el 31 de marzo → febrero entero", p("mes"), "2026-03-31", ["2026-02-01", "2026-02-28"]],
    ["mes pasado → dos meses atrás, entero", p("pasado"), "2026-04-15", ["2026-02-01", "2026-02-28"]],
    ["este año → el mismo tramo", p("anio"), "2026-12-31", ["2025-01-01", "2025-12-31"]],
    ["el 29 de febrero → el 28", p("anio"), "2028-02-29", ["2027-01-01", "2027-02-28"]],
    ["año pasado → el de antes", p("anio_pasado"), "2026-04-15", ["2024-01-01", "2024-12-31"]],
    ["todo el tiempo no se compara", p("todo"), "2026-04-15", null],
    ["diez días → los diez de antes", p("rango", { desde: "2026-10-01", hasta: "2026-10-10" }), "2026-10-18", ["2026-09-21", "2026-09-30"]],
  ])("%s", (_, periodo, hoy, esperado) => {
    const r = anteriorA(periodo, { hoy, primerDia: 2 });
    expect(r && [r.desde, r.hasta]).toEqual(esperado);
  });
  it("los tres que ya tenía el núcleo dan lo mismo, los 731 días", () => {
    for (let i = 0; i < 731; i++) {
      const cal: Calendario = { hoy: new Date(Date.UTC(2027, 0, 1 + i)).toISOString().slice(0, 10), primerDia: 2 };
      for (const [tipo, suyo] of [["mes", "mes_actual"], ["pasado", "mes_pasado"], ["anio", "anio_actual"]] as const) {
        const { desde, hasta } = statsPeriods(suyo, cal.hoy).anterior;
        expect(anteriorA(p(tipo), cal), `${tipo} ${cal.hoy}`).toEqual({ desde, hasta });
      }
    }
  });
});

describe("lo elegido en la pantalla", () => {
  it("va y vuelve por el historial", () => {
    const e: EstadoEst = { periodo: { tipo: "rango", desde: "2026-10-05", hasta: "2026-10-11", paso: 7 }, tab: "distribucion", lado: "ambos", dim: "necesidades", filtros: { cuenta: "a,b", no_categoria: "c", necesidad: "esencial" } };
    expect(leerEstado(guardarEstado(e))).toEqual(e);
    // Desde YAL-875 la categoría también se elige en la hoja, y cuenta.
    expect(cuantosFiltros(e.filtros)).toBe(4);
  });
  it("lo que no se entiende queda como al entrar, y los ingresos no tienen necesidad", () => {
    const inicial = { periodo: { tipo: "mes" }, tab: "resumen", lado: "gasto", dim: "categorias", filtros: {} };
    for (const malo of ["", "café", "null", "[]", '{"periodo":"ayer","tab":1,"filtros":{"hormiga":"x","cuenta":3}}']) expect(leerEstado(malo), malo).toEqual(inicial);
    expect(leerEstado('{"lado":"ingreso","dim":"necesidades"}').dim).toBe("categorias");
  });
});

// ─── Contra la nube falsa ──────────────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
function sembrar(w: World, quien: Parameters<World["supabase"]["seed"]>[1]) {
  const look = { icon_name: null, color_hex: null };
  const cuenta = (s: string, over: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
  w.supabase.seed("accounts", quien, [cuenta("BCP"), cuenta("Visa"), cuenta("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }), cuenta("Oculta", { exclude_from_statistics: true })]);
  const categoria = (s: string, is_income = false, over: object = {}) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1, ...look, ...over });
  w.supabase.seed("categories", quien, [categoria("Comida", false, { icon_name: "fork.knife", color_hex: "#F59E0B" }), categoria("Transporte"), categoria("Ingresos", true)]);
  const subc = (s: string, c: string, nature_raw_value: string | null) => ({ sync_id: id(s), name: s, category_ref: id(c), nature_raw_value, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, ...look });
  w.supabase.seed("subcategories", quien, [subc("Restaurantes", "Comida", "opcional"), subc("Mercado", "Comida", "esencial"), subc("Taxi", "Transporte", "prioritaria")]);
  w.supabase.seed("tags", quien, [{ sync_id: id("Cusco"), name: "Cusco" }]);
  w.supabase.seed("user_preferences", quien, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const mov = (nota: string, dia: string, amount: number, cta: string | null, c: string | null, s: string | null, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: c && id(c), subcategory_ref: s && id(s), account_ref: cta && id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", quien, [
    mov("Almuerzo", "2027-01-14", -60, "BCP", "Comida", "Restaurantes", { tag_refs: [id("Cusco")] }),
    mov("Plaza Vea", "2027-01-12", -120, "Visa", "Comida", "Mercado"),
    mov("Devolución", "2027-01-06", 20, "BCP", "Comida", "Mercado"),
    mov("Uber", "2027-01-13", -10, "Visa dólares", "Transporte", "Taxi", { currency_code: "USD", amount_in_preferred_currency: -38 }),
    mov("Sin categoría", "2027-01-02", -22, "BCP", null, null),
    mov("Sueldo", "2027-01-01", 5000, "BCP", "Ingresos", null),
    mov("Ahorro", "2027-01-05", -300, "BCP", null, null, { balance_adjustment_type: "transfer" }),
    mov("No cuenta", "2027-01-05", -999, "Oculta", "Comida", null),
    mov("Sin cuenta", "2027-01-05", -7, null, "Comida", null),
    // Diciembre: hasta el 15 se compara con enero; lo del 20, no.
    mov("Cena", "2026-12-10", -80, "BCP", "Comida", "Restaurantes"),
    mov("Navidad", "2026-12-20", -500, "BCP", "Comida", "Restaurantes"),
    // En dólares y sin convertir, con una tasa que no es la de su día: aproximado.
    mov("Lima en dólares", "2026-11-10", -100, "Visa dólares", "Transporte", "Taxi", { currency_code: "USD", amount_in_preferred_currency: 0 }),
    mov("Viejo", "2021-03-05", -11, "BCP", "Transporte", "Taxi"),
  ]);
}

describe("la lectura", () => {
  let w: World;
  const leer = async (q: Record<string, string> = {}) => {
    const r = await w.browser.request(`/api/estadisticas?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as Estadisticas;
  };
  const cats = (l: readonly TrozoCategoria[]) => l.map((c) => [c.nombre, c.importe]);
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
  });

  it("este mes, comparado con los mismos días de diciembre", async () => {
    const r = await leer({ periodo: "mes" });
    expect(r.resumen).toMatchObject({ gastos: 220, ingresos: 5000, neto: 4780, dias: 15, periodo: { desde: "2027-01-01", hasta: "2027-01-15" }, anterior: { desde: "2026-12-01", hasta: "2026-12-15" }, variacion: { gastos: 175, ingresos: null } });
    expect(cats(r.distribucion.categorias)).toEqual([["Comida", 160], ["Transporte", 38], [null, 22]]);
    const comida = r.distribucion.categorias[0]!;
    expect(comida).toMatchObject({ icono: "fork.knife", color: "#F59E0B", variacion: 100, movimientos: 3, ingreso: false });
    expect(comida.subcategorias.map((s) => [s.nombre, s.importe, s.variacion])).toEqual([["Mercado", 100, null], ["Restaurantes", 60, -25]]);
    expect(r.distribucion.etiquetas).toMatchObject([{ nombre: "Cusco", importe: 60 }]);
    expect(r.distribucion.necesidades.map((x) => [x.id, x.importe])).toEqual([["esencial", 100], ["prioritaria", 38], ["opcional", 60], ["sin_clasificacion", 22]]);
    expect(cats(r.distribucion_ingreso.categorias)).toEqual([["Ingresos", 5000]]);
    expect(r.distribucion_ambos.total).toBe(5220);
    expect(r.calendario).toEqual({ hoy: "2027-01-15", primerDia: 2, diaDeCobro: null });
    for (const lado of ["gasto", "ingreso", "ambos"] as const) {
      const rep = repartoDe(r, lado);
      expect(rep.categorias.reduce((s, c) => s + c.importe, 0)).toBeCloseTo(rep.total, 2);
    }
    expect(r.distribucion.total).toBe(r.resumen.gastos);
  });

  it.each([
    ["semana", 218], ["7dias", 218], ["30dias", 720], ["mes", 220], ["pasado", 580], ["anio", 220], ["todo", null], ["2026-12-20_2026-12-20", 500],
  ])("%s: los gastos", async (periodo, gastos) => {
    const r = await leer({ periodo: periodo as string });
    expect(r.periodo).toBe(periodo);
    if (gastos !== null) expect(r.resumen.gastos).toBe(gastos);
    else expect(r.resumen).toMatchObject({ anterior: null, variacion: { gastos: null, ingresos: null, neto: null, gasto_medio_diario: null } });
  });

  it("«Todo el tiempo» reparte desde el primer registro, no desde hace diez años", async () => {
    expect((await leer({ periodo: "todo" })).resumen.dias).toBe(2143); // del 5-mar-2021 al 15-ene-2027
  });

  it("los nombres de antes siguen valiendo", async () => {
    expect((await leer({ periodo: "mes_pasado" })).resumen.gastos).toBe(580);
  });

  it("un período sin datos enseña ceros y listas vacías, no un error", async () => {
    const r = await leer({ periodo: "2019-01-01_2019-01-31" });
    expect(r.resumen).toMatchObject({ gastos: 0, ingresos: 0, movimientos: 0, gasto_mas_alto: null, hormiga: null, top_categorias: [], variacion: { gastos: null } });
    expect(r.distribucion).toMatchObject({ total: 0, categorias: [], subcategorias: [], etiquetas: [], necesidades: [] });
    expect(r.tendencias).toHaveLength(6);
  });

  it.each<[string, () => Record<string, string>, (string | null)[][] | unknown]>([
    ["una cuenta", () => ({ cuenta: id("BCP") }), [["Comida", 40], [null, 22]]],
    ["una tarjeta con su línea en dólares", () => ({ cuenta: id("Visa") }), [["Comida", 120], ["Transporte", 38]]],
    ["sin una cuenta", () => ({ no_cuenta: id("Visa") }), [["Comida", 40], [null, 22]]],
    ["una etiqueta", () => ({ etiqueta: id("Cusco") }), [["Comida", 60]]],
    ["sin una etiqueta", () => ({ no_etiqueta: id("Cusco") }), [["Comida", 100], ["Transporte", 38], [null, 22]]],
    ["una necesidad", () => ({ necesidad: "prioritaria" }), [["Transporte", 38]]],
    ["sin una necesidad", () => ({ no_necesidad: "esencial,sin_clasificacion" }), [["Comida", 60], ["Transporte", 38]]],
    ["ver solo una categoría", () => ({ categoria: id("Comida") }), [["Comida", 160]]],
    ["ocultar una categoría", () => ({ no_categoria: id("Comida") }), [["Transporte", 38], [null, 22]]],
    ["dos a la vez", () => ({ categoria: id("Comida"), no_cuenta: id("Visa") }), [["Comida", 40]]],
  ])("filtro: %s", async (_, q, esperado) => {
    const r = await leer({ periodo: "mes", ...q() });
    expect(cats(r.distribucion.categorias)).toEqual(esperado);
    expect(r.resumen.gastos).toBe(r.distribucion.total);
    expect(r.tendencias.at(-1)!.gastos).toBe(r.resumen.gastos);
  });

  it("los registros de una categoría son los que suman en su detalle", async () => {
    const r = await leer({ periodo: "mes" });
    const p = (await (await w.browser.request(`/api/registros?${new URLSearchParams({ periodo: "mes", categoria: id("Comida"), tipo: "gasto" })}`)).json()) as PaginaRegistros;
    const suyos = p.movimientos.filter((m) => m.cuenta !== null);
    expect(suyos).toHaveLength(r.distribucion.categorias[0]!.movimientos);
    expect(-suyos.reduce((s, m) => s + m.importe!, 0)).toBe(160);
  });

  it("de un gasto de grupo cuenta tu parte, también filtrando; el préstamo se ve en Registros y aquí no suma", async () => {
    const otro = await world();
    const bea = otro.supabase.addUser({ email: "bea@yala.test" });
    sembrar(otro, bea);
    const base = { currency_code: "PEN", preferred_currency_code: "PEN", date: "2027-01-10T17:00:00Z", local_day: "2027-01-10", category_ref: id("Comida"), subcategory_ref: id("Restaurantes"), tag_refs: null, split_expense_id: id("gasto"), is_exchange_rate_provisional: false, balance_adjustment_type: null, scheduled_payment_ref: null };
    otro.supabase.seed("accounts", bea, [{ sync_id: id("BCP"), name: "BCP", currency_code: "PEN" }, { sync_id: id("Grupos"), name: "Grupos", currency_code: "PEN", is_system_account: true }]);
    otro.supabase.seed("tx_items", bea, [
      { ...base, sync_id: id("pagado"), account_ref: id("BCP"), amount: -100, amount_in_preferred_currency: -100, note: "Pizza" },
      { ...base, sync_id: id("prestado"), account_ref: id("Grupos"), amount: 75, amount_in_preferred_currency: 75, note: "Pizza" },
    ]);
    await otro.socialLogin(bea);
    // Pagó 100 y le deben 75: son 25 más que en el mes de siempre (Comida, 160; en el BCP, 40).
    const pedir = async (q: Record<string, string>) => (await (await otro.browser.request(`/api/estadisticas?${new URLSearchParams(q)}`)).json()) as Estadisticas;
    const [todo, soloBcp] = await Promise.all([pedir({ periodo: "mes" }), pedir({ periodo: "mes", cuenta: id("BCP") })]);
    expect(cats(todo.distribucion.categorias)[0]).toEqual(["Comida", 185]);
    expect(todo.no_suman).toEqual([id("prestado")]);
    expect(cats(soloBcp.distribucion.categorias)[0]).toEqual(["Comida", 65]);
  });

  it("el «aproximado» de Tendencias sale de sus meses, no del período", async () => {
    const r = await leer({ periodo: "mes" });
    expect(r.resumen.aproximado).toEqual({ ingresos: false, gastos: false, neto: false });
    expect(r.tendencias_aproximado).toBe(true);
    expect((await leer({ periodo: "mes", cuenta: id("BCP") })).tendencias_aproximado).toBe(false);
  });

  it("el Panel enseña la misma Distribución, con «Sin categoría»", async () => {
    const panel = (await (await w.browser.request("/api/panel")).json()) as { distribucion: TrozoCategoria[] };
    const r = await leer({ periodo: "mes" });
    expect(cats(panel.distribucion)).toEqual(cats(r.resumen.top_categorias));
    expect(cats(panel.distribucion)).toContainEqual([null, 22]);
  });

  it("uno mal escrito es un 400", async () => {
    for (const q of ["periodo=ayer", "cuenta=BCP", "no_categoria=x", "necesidad=mucha", "etiqueta=a,b"]) expect((await w.browser.request(`/api/estadisticas?${q}`)).status, q).toBe(400);
  });
});
