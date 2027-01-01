/**
 * «Mi parte» de un gasto con devoluciones en el conector y el gateway (YAL-922). Los casos son los MISMOS que pasa el iPhone
 * (`YalaTests/DevolucionesECalculo/casos-mi-parte.json`), leídos de su archivo: si cambia uno, cambian los dos lados.
 * Lo que sale en Yala web está en `webapp/test/devoluciones-e-calculo/`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { COLUMNS, YalaReader, type Fetcher } from "../../../shared-core/src/data";
import { budgetEligible, budgetExpenses } from "../../../shared-core/src/logic/budgets";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildGroupAdjustment } from "../../../shared-core/src/logic/groups";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import { highestExpense } from "../../../shared-core/src/logic/stats";
import { preferredAmount, summarize } from "../../../shared-core/src/logic/summary";
import type { TxRow } from "../../../shared-core/src/logic/types";
import { TOOL_CORES, type ToolContext } from "../../../shared-core/src/toolCore";
import { account, budget, category, subcategory, tx, uuid } from "../fixtures";

interface Caso {
  nombre: string;
  gasto: number;
  devoluciones: { importe: number; tasa?: number }[];
  devuelto: number;
  miParte: number;
  deMas: number;
}
const CASOS = (JSON.parse(readFileSync(new URL("../../../YalaTests/DevolucionesECalculo/casos-mi-parte.json", import.meta.url), "utf8")) as { casos: Caso[] }).casos;

const [BCP, GRUPOS, COMIDA, TAXIS, SUELDO, CENAS, PRESTAMO] = [1, 2, 11, 12, 13, 21, 22].map((n) => uuid(9000 + n)) as [string, string, string, string, string, string, string];
const ACCOUNTS = [account({ sync_id: BCP, name: "BCP" }), account({ sync_id: GRUPOS, name: "Grupos", is_system_account: true })];
const CATEGORIES = [category({ sync_id: COMIDA, name: "Comida" }), category({ sync_id: TAXIS, name: "Taxis" }), category({ sync_id: SUELDO, name: "Sueldo", is_income: true })];
const SUBCATEGORIES = [subcategory({ sync_id: CENAS, name: "Cenas", category_ref: COMIDA }), subcategory({ sync_id: PRESTAMO, name: "Préstamo a grupos", category_ref: SUELDO, is_system: true })];
const LOOKUP = buildLookup({ accounts: ACCOUNTS, categories: CATEGORIES, subcategories: SUBCATEGORIES, tags: [] });

const mov = (dia: string, amount: number, o: Partial<TxRow> = {}) =>
  tx({ date: `${dia}T17:00:00Z`, amount, account_ref: BCP, category_ref: COMIDA, subcategory_ref: CENAS, preferred_currency_code: "PEN", amount_in_preferred_currency: amount, ...o });
/** La mesa de diciembre y sus devoluciones, que llegan desde el 2 de enero. */
const mesa = (c: Pick<Caso, "gasto" | "devoluciones">) => [
  mov("2025-12-30", c.gasto, { refund_bag_id: "mesa" }),
  ...c.devoluciones.map(({ importe, tasa }, i) =>
    mov(`2026-01-0${i + 2}`, importe, { refund_bag_id: "mesa", ...(tasa ? { currency_code: "USD", amount_in_preferred_currency: importe * tasa } : {}) }),
  ),
];

/** PostgREST de mentira: filtra de verdad por día y por unión, y contesta 42703 si se pide una columna que no tiene. */
function nube(filas: TxRow[], { budgets = [], faltan = [] as string[], rates = [] as unknown[] }: { budgets?: unknown[]; faltan?: string[]; rates?: unknown[] } = {}) {
  const pedidas: string[] = [];
  const fetcher: Fetcher = async (input) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const tabla = url.pathname.replace("/rest/v1/", "");
    pedidas.push(`${tabla}?${decodeURIComponent(url.search)}`);
    const columnas = (url.searchParams.get("select") ?? "").split(",");
    const falta = tabla === "tx_items" ? columnas.find((c) => faltan.includes(c)) : undefined;
    if (falta) return new Response(JSON.stringify({ code: "42703", message: `column tx_items.${falta} does not exist` }), { status: 400 });
    let rows: Record<string, unknown>[] = {
      accounts: ACCOUNTS, categories: CATEGORIES, subcategories: SUBCATEGORIES, tx_items: filas, budgets, exchange_rates: rates,
      user_preferences: [{ key: "defaultCurrencyCode", value: "PEN" }],
    }[tabla] as never ?? [];
    for (const [k, v] of url.searchParams) {
      if (["select", "order", "limit", "offset", "deleted", "key"].includes(k)) continue;
      const [, op, valor] = /^(gte|lte|lt|in|eq|not)\.(.*)$/s.exec(v)!;
      const en = op === "in" ? valor!.slice(1, -1).split(",").map((x) => x.replace(/^"|"$/g, "")) : [];
      rows = rows.filter((r) => {
        const x = r[k] as string | null | undefined;
        if (op === "not") return x != null;
        if (x == null) return false;
        return op === "in" ? en.includes(x) : op === "gte" ? x >= valor! : op === "lte" ? x <= valor! : op === "lt" ? x < valor! : x === valor;
      });
    }
    const de = Number(url.searchParams.get("offset") ?? 0);
    const salen = rows.slice(de, de + Number(url.searchParams.get("limit") ?? 1000));
    return Response.json(salen.map((r) => Object.fromEntries(Object.entries(r).filter(([k]) => !faltan.includes(k)))));
  };
  const env = { SUPABASE_URL: "https://mi-parte.supabase.co", SUPABASE_ANON_KEY: "anon", DEFAULT_TIMEZONE: "America/Lima" };
  const ctx: ToolContext = { reader: new YalaReader(env, "t", fetcher), env, now: new Date("2026-01-20T17:00:00Z") };
  const pedir = (nombre: string, args: Record<string, unknown> = {}) => TOOL_CORES.find((t) => t.name === nombre)!.run(ctx, args) as Promise<Record<string, never>>;
  return { pedir, pedidas };
}
const mes = (n: ReturnType<typeof nube>, periodo: string) =>
  n.pedir("resumen_periodo", { periodo }) as unknown as Promise<{ gastos: number; ingresos: number; top_categorias_gasto: { categoria: string; importe: number }[] }>;

describe("los casos del iPhone, en las herramientas del conector", () => {
  it.each(CASOS)("$nombre: diciembre cuenta $miParte y enero, nada", async (c) => {
    const filas = [...mesa(c), mov("2025-12-03", -50, { category_ref: TAXIS, subcategory_ref: null }), mov("2025-12-01", 3000, { category_ref: SUELDO, subcategory_ref: null })];
    const n = nube(filas);
    const diciembre = await mes(n, "mes_pasado");
    expect([diciembre.gastos, diciembre.ingresos]).toEqual([c.miParte + 50, 3000]);
    expect(diciembre.top_categorias_gasto.find((x) => x.categoria === "Comida")?.importe).toBe(c.miParte);
    const enero = await mes(n, "mes_actual");
    expect([enero.gastos, enero.ingresos]).toEqual([0, 0]);
  });

  it.each(CASOS)("$nombre: el presupuesto del mes del gasto cuenta $miParte, aunque la devolución esté en otro mes", async (c) => {
    // El gasto, este mes; las devoluciones, el mes anterior: el presupuesto solo lee los días de su período.
    const filas = mesa(c).map((t, i) => ({ ...t, date: i === 0 ? "2026-01-10T17:00:00Z" : `2025-12-0${i}T17:00:00Z` }));
    const r = (await nube(filas, { budgets: [budget({ sync_id: uuid(9301), limit_amount: 500 })] }).pedir("estado_presupuestos")) as unknown as { presupuestos: { gastado: number; restante: number }[] };
    expect(r.presupuestos.map((p) => [p.gastado, p.restante])).toEqual([[c.miParte, 500 - c.miParte]]);
  });
});

describe("la nube", () => {
  it("sin la columna (el SQL sin aplicar) responde como antes: la devolución resta en su mes", async () => {
    for (const faltan of [["refund_bag_id"], ["meta_ref", "refund_bag_id"]]) {
      const n = nube(mesa(CASOS[3]!), { faltan });
      expect((await mes(n, "mes_pasado")).gastos).toBe(100);
      expect((await mes(n, "mes_actual")).gastos).toBe(-85);
      expect(n.pedidas.filter((p) => p.includes("refund_bag_id=in."))).toEqual([]);
      // Se descubre una vez: la segunda herramienta ya no la pide.
      expect(n.pedidas.filter((p) => /select=[^&]*refund_bag_id/.test(p))).toHaveLength(faltan.length);
    }
  });

  it("sin ninguna unión, no se pide nada de más", async () => {
    const n = nube([mov("2025-12-30", -100), mov("2025-12-31", 20)]);
    expect((await mes(n, "mes_pasado")).gastos).toBe(80);
    expect(n.pedidas.filter((p) => p.startsWith("tx_items") && p.includes("offset=0"))).toHaveLength(1);
  });

  it("una devolución en otra moneda sin su importe guardado se convierte con la tasa del día en que llegó", async () => {
    const rates = [
      { sync_id: "r1", date_key: "2025-12-04", base: "USD", rates: { USD: 1, PEN: 3.5 }, timestamp: "2025-12-04T00:00:00Z" },
      { sync_id: "r2", date_key: "2026-01-20", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2026-01-20T00:00:00Z" },
    ];
    const filas = [
      mov("2026-01-10", -100, { refund_bag_id: "mesa" }),
      mov("2025-12-04", 7, { refund_bag_id: "mesa", currency_code: "USD", amount_in_preferred_currency: 0 }),
    ];
    // El presupuesto solo carga la tasa de hoy (4,00): con ella saldría 72.
    const r = (await nube(filas, { rates, budgets: [budget({ sync_id: uuid(9301) })] }).pedir("estado_presupuestos")) as unknown as { presupuestos: { gastado: number }[] };
    expect(r.presupuestos[0]!.gastado).toBe(75.5);
  });
});

describe("las reglas de la unión", () => {
  const TASAS = buildRateBook([{ sync_id: "r", date_key: "2026-01-04", base: "USD", rates: { USD: 1, PEN: 3.5, EUR: 0.875 }, timestamp: "2026-01-04T00:00:00Z" }] as never);
  const ajuste = (filas: TxRow[], rates = TASAS) => buildGroupAdjustment(filas, LOOKUP.accounts, LOOKUP.subcategories, rates);
  const gastos = (filas: TxRow[], desde: string, hasta: string) =>
    summarize(filas, LOOKUP, { desde, hasta, etiqueta: "" }, { today: "2026-02-01", tz: "America/Lima", preferredCurrency: "PEN", rates: TASAS, groups: ajuste(filas), top: 5 }).gastos;

  it("sin el gasto todavía, la devolución resta por su cuenta; al llegar, se va a la fecha del gasto", () => {
    const yape = mov("2026-01-04", 30, { refund_bag_id: "mesa" });
    expect(ajuste([yape]).isSuppressed(yape)).toBe(false);
    expect(gastos([yape], "2026-01-01", "2026-01-31")).toBe(-30);
    const con = [yape, mov("2025-12-30", -100, { refund_bag_id: "mesa" })];
    expect([gastos(con, "2026-01-01", "2026-01-31"), gastos(con, "2025-12-01", "2025-12-31")]).toEqual([0, 70]);
  });

  it("con dos gastos en la unión manda el más antiguo; a igual fecha, el mayor; y el otro cuenta entero", () => {
    const [viejo, nuevo] = [mov("2025-12-01", -40, { refund_bag_id: "m" }), mov("2025-12-20", -100, { refund_bag_id: "m" })];
    const yape = mov("2025-12-25", 30, { refund_bag_id: "m" });
    const a = ajuste([nuevo, yape, viejo]);
    expect([a.amount(viejo), a.amount(nuevo)]).toEqual([-10, -100]);
    const [chico, grande] = [mov("2025-12-01", -40, { refund_bag_id: "m" }), mov("2025-12-01", -90, { refund_bag_id: "m" })];
    const b = ajuste([chico, grande, yape]);
    expect([b.amount(chico), b.amount(grande)]).toEqual([-40, -60]);
  });

  it("devolverlo entero en la moneda del gasto deja 0 aunque el cambio se haya movido", () => {
    const gasto = mov("2025-12-30", -10, { currency_code: "USD", amount_in_preferred_currency: -40, refund_bag_id: "m" });
    const a = ajuste([gasto, mov("2026-01-04", 10, { currency_code: "USD", amount_in_preferred_currency: 35, refund_bag_id: "m" })]);
    expect([a.amount(gasto), a.amountInPreferred(gasto)]).toEqual([0, 0]);
  });

  it("una tasa aproximada al convertir la devolución marca «≈» también en la moneda del gasto", () => {
    const gasto = mov("2025-12-30", -100, { refund_bag_id: "m" });
    const filas = [gasto, mov("2026-01-04", 7, { currency_code: "USD", preferred_currency_code: "EUR", amount_in_preferred_currency: 6, refund_bag_id: "m" })];
    expect(ajuste(filas).approximateNativeMagnitude(gasto)).toBe(0);
    const a = ajuste(filas, buildRateBook([]));
    const duda = a.approximateNativeMagnitude(gasto);
    expect(duda).toBeCloseTo(100 + a.amount(gasto)!);
    expect(duda).toBeGreaterThan(0);
    expect(preferredAmount(gasto, "PEN", TASAS, a)!.approximate).toBeCloseTo(duda);
    // En una tercera moneda viaja convertida: lo restado de verdad es exacto, la duda es solo la de la devolución.
    expect(preferredAmount({ ...gasto, date: "2026-01-04T17:00:00Z" }, "USD", TASAS, a)!.approximate).toBeCloseTo(duda / 3.5);
    const c = { todayUtc: "2026-01-04", tz: "America/Lima", rates: TASAS, groups: a };
    const de = (moneda: string) => budgetExpenses(budget({ sync_id: uuid(9302), currency_code: moneda }), budgetEligible(filas, c), { desde: "2025-12-01", hasta: "2025-12-31" }, LOOKUP, c).expenses[0]!.approximate;
    expect([de("PEN"), de("USD")]).toEqual([expect.closeTo(duda), expect.closeTo(duda / 3.5)]);
  });

  it("sobre un gasto de grupo resta de tu parte, y las cifras de la cuenta siguen con el gasto entero", () => {
    const gasto = mov("2025-12-30", -300, { split_expense_id: "g", refund_bag_id: "m" });
    const pata = mov("2025-12-30", 200, { split_expense_id: "g", account_ref: GRUPOS, subcategory_ref: PRESTAMO, category_ref: SUELDO });
    const filas = [gasto, pata, mov("2026-01-04", 30, { refund_bag_id: "m" })];
    const a = ajuste(filas);
    expect([a.amount(gasto), a.amountInPreferred(gasto), a.adjustedCount]).toEqual([-70, -70, 1]);
    expect([a.refundsOnly.amount(gasto), a.refundsOnly.isAdjusted(pata), a.refundsOnly.isSuppressed(pata)]).toEqual([-270, false, false]);
    // Sin la devolución, el gasto de grupo vale lo de siempre.
    expect(ajuste([gasto, pata]).amount(gasto)).toBe(-100);
  });

  it("una transferencia o un ajuste con la unión puesta no es gasto ni devolución", () => {
    const gasto = mov("2025-12-30", -100, { refund_bag_id: "m" });
    const a = ajuste([gasto, mov("2026-01-04", 30, { refund_bag_id: "m", balance_adjustment_type: "transfer" })]);
    expect([a.isAdjusted(gasto), a.amount(gasto)]).toEqual([false, -100]);
  });

  it("un gasto devuelto de más no es el mayor gasto, y el tamaño conserva su signo", () => {
    const [gasto, otro] = [mov("2025-12-30", -100, { refund_bag_id: "m" }), mov("2025-12-03", -5)];
    const filas = [gasto, otro, mov("2026-01-04", 120, { refund_bag_id: "m" })];
    const groups = ajuste(filas);
    const mayor = (f: TxRow[]) => highestExpense(f, LOOKUP, { desde: "2025-12-01", hasta: "2025-12-31", etiqueta: "" }, { today: "2026-02-01", tz: "America/Lima", preferredCurrency: "PEN", rates: TASAS, groups })?.importe;
    expect([mayor(filas), mayor([gasto])]).toEqual([5, undefined]);
    expect([groups.magnitude(20, gasto), groups.magnitude(-15, gasto), groups.magnitude(-5, otro)]).toEqual([-20, 15, 5]);
  });

  it("los saldos no leen la unión: la cuenta sigue con el dinero que entró y salió", async () => {
    expect(COLUMNS.txBalance).not.toContain("refund_bag_id");
    const filas = mesa(CASOS[2]!);
    const saldo = async (f: TxRow[]) => JSON.stringify(await nube(f).pedir("listar_cuentas"));
    expect(await saldo(filas)).toContain("-40");
    expect(await saldo(filas)).toBe(await saldo(filas.map((t) => ({ ...t, refund_bag_id: null }))));
  });
});
