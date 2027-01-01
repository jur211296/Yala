/**
 * El detalle completo de un registro, el calendario y las columnas del archivo (lote 15 de la auditoría del 16-dic-2026).
 *
 * Paridad con la app: el detalle con `TransactionDetailSheetTests` (origen y destino de una transferencia, «Tipo de cambio»
 * y la tasa que falta ese día), el reparto con `GroupExpenseBreakdownLogicTests` (Pagaste, Tu parte, Te deben), lo gastado
 * de cada día con `DailySpendingCalculatorTests` (tu parte de un gasto de grupo) y las columnas con
 * `TransactionsExportServiceTests` (`exchange_rate` y `rate_currency`, `split_portion`, `kind`, `transfer_id`). Contra la
 * nube falsa, que ejecuta las consultas de verdad.
 */
import { beforeAll, describe, expect, it } from "vitest";
import type { PaginaRegistros, ResumenRegistros } from "../src/client/app/api";
import { buildCsv, cabeceras, celdas, COLUMNAS, type CsvRow } from "../src/client/app/csv";
import { cifraCorta, etiquetasVisibles, formatoTasa, gastadoDelDia, mesesDe, resumenDelDia } from "../src/client/app/registro";

import { esLineaDeTuParte, numeroSinExponente, porcionDelReparto, repartoDe, type DetalleRegistro } from "../src/worker/lecturas/registros";
import { world, type World } from "./fakes";

const ids = new Map<string, string>();
const id = (n: string) => {
  if (!ids.has(n)) ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(n)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
function sembrar(w: World, ana: Parameters<World["supabase"]["seed"]>[1]) {
  const cuenta = (n: string, over: object = {}) => ({ sync_id: id(n), name: n, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, ...over });
  w.supabase.seed("accounts", ana, [cuenta("BCP"), cuenta("Ahorro"), cuenta("Préstamos a grupos", { is_system_account: true })]);
  const categoria = (n: string, is_income = false) => ({ sync_id: id(n), name: n, is_income, is_visible: true, sort_order: 1, icon_name: null, color_hex: null });
  w.supabase.seed("categories", ana, [categoria("Alimentación"), categoria("Ingresos", true)]);
  w.supabase.seed("subcategories", ana, []);
  w.supabase.seed("tags", ana, []);
  w.supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  w.supabase.seed("scheduled_payments", ana, [{ sync_id: id("Netflix"), name: "Netflix", deleted: false }]);
  w.supabase.seed("savings_goals", ana, [
    { sync_id: id("Viaje"), name: "Viaje a Cusco", account_ids_raw: id("Ahorro").toUpperCase(), is_archived: false, deleted: false },
    { sync_id: id("Fondo"), name: "Fondo de emergencia", account_ids_raw: null, is_archived: false, deleted: false },
  ]);
  const tx = (nota: string, dia: string, amount: number, cta: string, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota,
    category_ref: id("Alimentación"), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null,
    scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", ana, [
    // Pagué 90 por tres: me deben 60 y mi parte es 30.
    tx("Cena", "2027-01-14", -90, "BCP", { split_expense_id: "g1", split_total_amount: 90, split_type: "equal", split_my_value: 3, split_divisor: null }),
    tx("Préstamo de la cena", "2027-01-14", 60, "Préstamos a grupos", { split_expense_id: "g1", category_ref: null }),
    tx("Café", "2027-01-14", -10, "BCP", { meta_ref: `uso:${id("Fondo").toUpperCase()}`, scheduled_payment_ref: id("Netflix") }),
    tx("Sueldo", "2027-01-05", 1000, "BCP", { category_ref: id("Ingresos") }),
    tx("Al ahorro", "2027-01-09", -100, "BCP", { category_ref: null, balance_adjustment_type: "transfer", transfer_pair_id: "par", date: "2027-01-09T19:30:00Z" }),
    tx("Del BCP", "2027-01-09", 100, "Ahorro", { category_ref: null, balance_adjustment_type: "transfer", transfer_pair_id: "par", date: "2027-01-09T19:30:00Z" }),
    tx("Libro", "2027-01-10", -20, "BCP", { currency_code: "USD", amount_in_preferred_currency: -75, exchange_rate: 3.75, date: "2027-01-10T05:00:00Z" }),
    tx("Sin convertir", "2027-01-11", -20, "BCP", { currency_code: "EUR", amount_in_preferred_currency: 0, exchange_rate: 0 }),
    tx("Televisor", "2027-01-03", -1200, "BCP", { installment_count: 12, installment_annual_rate: 0, installment_first_due_date: "2026-12-15T17:00:00Z" }),
  ]);
}

let w: World;
beforeAll(async () => {
  w = await world();
  w.supabase.readerTables.add("savings_goals");
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  sembrar(w, ana);
  await w.socialLogin(ana);
});

const pedir = async <T>(mundo: World, ruta: string, q: Record<string, string>): Promise<T> => {
  const res = await mundo.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(res.status, JSON.stringify(q)).toBe(200);
  return (await res.json()) as T;
};
const detalle = async (nota: string, mundo = w) => (await pedir<PaginaRegistros>(mundo, "/api/registros", { id: id(`tx ${nota}`), detalle: "1" })).detalle as DetalleRegistro;

describe("el total del día con un gasto de grupo (`DailySpendingCalculator`)", () => {
  it("cuenta tu parte: 90 pagados entre tres son 30, más el café", async () => {
    const r = await pedir<ResumenRegistros>(w, "/api/registros/resumen", { periodo: "mes" });
    expect(r.dias["2027-01-14"]).toBe(40);
  });

  it("el calendario pinta las mismas cifras que la cabecera del día, y lo que entró", async () => {
    const r = await pedir<ResumenRegistros>(w, "/api/registros/resumen", { periodo: "mes" });
    expect(r.entradas).toMatchObject({ "2027-01-05": 1000 });
    // Una transferencia no es gasto ni ingreso del día.
    expect(r.dias["2027-01-09"]).toBeUndefined();
    expect(r.entradas?.["2027-01-09"]).toBeUndefined();
    expect(resumenDelDia(r.dias["2027-01-14"]!, r.entradas?.["2027-01-14"] ?? 0, "PEN")).toMatch(/^Gastaste S\/\s?40\.00$/);
  });

  it("sin el resumen, la página no suma el importe entero de un gasto de grupo", () => {
    const fila = (importe: number, gasto_de_grupo = false) => ({ tipo: "gasto", importe_en_divisa_preferida: importe, gasto_de_grupo, nota: null, categoria: null, subcategoria: null, cuenta: null }) as Parameters<typeof gastadoDelDia>[0][number];
    expect(gastadoDelDia([fila(-90, true), fila(-10)])).toBeNull();
    expect(gastadoDelDia([fila(-10), fila(-5)])).toBe(15);
  });
});

describe("el detalle completo (`TransactionDetailSheet`)", () => {
  it("una transferencia dice de dónde salió y adónde fue, y su hora", async () => {
    const sale = await detalle("Al ahorro");
    expect(sale.transferencia).toEqual({ origen: "BCP", destino: "Ahorro" });
    expect(sale.hora).toBe("14:30:00");
    expect((await detalle("Del BCP")).transferencia).toEqual({ origen: "BCP", destino: "Ahorro" });
  });

  it("medianoche exacta es un registro de solo fecha: sin hora", async () => {
    expect((await detalle("Libro")).hora).toBeNull();
  });

  it("en otra divisa: el importe en la tuya y la tasa", async () => {
    expect((await detalle("Libro")).conversion).toEqual({ importe: -75, divisa: "PEN", tasa: 3.75 });
    expect((await detalle("Café")).conversion).toBeNull();
  });

  it("sin la conversión escrita ni la tasa de ese día, lo dice en vez de inventar un importe", async () => {
    expect((await detalle("Sin convertir")).conversion).toEqual({ sin_tasa: true, divisa: "PEN" });
  });

  it("un gasto de grupo: Pagaste, Tu parte y Te deben", async () => {
    const d = await detalle("Cena");
    expect(d.reparto).toEqual({ pagaste: 90, tu_parte: 30, te_deben: 60 });
    expect(d.monto_total).toBeNull();
  });

  it("las cuotas, el pago planificado y la meta", async () => {
    expect((await detalle("Televisor")).cuotas).toMatchObject({ cuotas: 12, estado: { tipo: "en_curso", numero: 2 } });
    const cafe = await detalle("Café");
    expect(cafe.pago_planificado).toBe("Netflix");
    expect(cafe.metas).toEqual(["Fondo de emergencia"]);
    // Sin `meta_ref`, las metas que guardan en la cuenta del registro.
    expect((await detalle("Del BCP")).metas).toEqual(["Viaje a Cusco"]);
    expect((await detalle("Sueldo")).metas).toEqual([]);
  });

  describe("con cuotas adelantadas", () => {
    /** El televisor (12 cuotas, la primera el 15 de diciembre) con `adelantadas`; hoy es 15 de enero. */
    const televisor = async (adelantadas: number | null) => {
      const otro = await world();
      const ana = otro.supabase.addUser({ email: "ana3@yala.test" });
      sembrar(otro, ana);
      // `null`: la nube no tiene la columna, y pedirla falla.
      if (adelantadas === null) otro.supabase.deniedColumns.set("tx_items", new Set(["installment_prepaid_count"]));
      else Object.assign(otro.supabase.tables.get("tx_items")!.find((t) => t.note === "Televisor")!, { installment_prepaid_count: adelantadas });
      await otro.socialLogin(ana);
      const { cuotas } = await detalle("Televisor", otro);
      // La nube falsa devuelve la fila entera: que la columna se pida de verdad se mira aparte.
      expect(otro.supabase.calls.some((c) => c.search.includes("installment_prepaid_count"))).toBe(true);
      return cuotas;
    };

    it("lo que queda no cuenta las adelantadas", async () => {
      expect((await detalle("Televisor")).cuotas).toMatchObject({ estado: { tipo: "en_curso", numero: 2, quedan: 1000 } });
      expect(await televisor(3)).toMatchObject({ cuotas: 12, estado: { tipo: "en_curso", numero: 2, quedan: 700 } });
    });

    it("pagada la primera y adelantadas las otras 11, la compra terminó", async () => {
      expect(await televisor(11)).toEqual({ cuotas: 12, estado: { tipo: "terminada" } });
    });

    it("si la nube aún no tiene la columna, las cuotas salen como sin adelanto", async () => {
      expect(await televisor(null)).toMatchObject({ cuotas: 12, estado: { tipo: "en_curso", numero: 2, quedan: 1000 } });
    });
  });

  it("si a la nube le faltan las columnas de 2.4 o el permiso de metas, el resto del detalle llega", async () => {
    const otro = await world();
    const ana = otro.supabase.addUser({ email: "ana2@yala.test" });
    sembrar(otro, ana);
    otro.supabase.deniedColumns.set("tx_items", new Set(["installment_count", "meta_ref"]));
    await otro.socialLogin(ana);
    const d = await detalle("Café", otro);
    expect(d.cuotas).toBeNull();
    expect(d.metas).toEqual([]);
    expect(d.pago_planificado).toBe("Netflix");
    expect((await detalle("Cena", otro)).reparto).toEqual({ pagaste: 90, tu_parte: 30, te_deben: 60 });
  });

  it("un id sin `detalle=1` no lo pide", async () => {
    const p = await pedir<PaginaRegistros>(w, "/api/registros", { id: id("tx Café") });
    expect(p.detalle).toBeUndefined();
  });
});

describe("el reparto, la regla (`GroupExpenseBreakdownLogic.breakdown`)", () => {
  it("con la pata real: lo pagado, tu parte y lo que te deben", () => {
    expect(repartoDe([{ importe: -90, sistema: false, linea: false }, { importe: 60, sistema: true, linea: false }])).toEqual({ pagaste: 90, tu_parte: 30, te_deben: 60 });
  });
  it("pagó otro: solo tu parte, con la línea de tu parte", () => {
    expect(repartoDe([{ importe: -30, sistema: true, linea: false }, { importe: -5, sistema: true, linea: true }])).toEqual({ pagaste: null, tu_parte: 35, te_deben: null });
  });
  it("sin nada que explique el reparto, nada", () => {
    expect(repartoDe([{ importe: 60, sistema: true, linea: false }])).toBeNull();
  });
  it("la marca de una línea de tu parte", () => {
    expect(esLineaDeTuParte(`{"v":1,"of":"${id("x")}"}`)).toBe(true);
    expect(esLineaDeTuParte(`{"v":1,"of":"${id("x")}","k":"cobrado"}`)).toBe(false);
    expect(esLineaDeTuParte(`{"v":1,"of":"${id("x")}","l":[]}`)).toBe(false);
    expect(esLineaDeTuParte("no es json")).toBe(false);
  });
});

describe("las columnas del archivo (`TransactionsExportService`)", () => {
  it("las de la app, en su orden, y la tasa con su moneda", () => {
    expect(cabeceras(COLUMNAS)).toEqual([
      "date", "amount", "currency", "account", "card", "category", "subcategory", "tags", "note", "split_total", "split_portion", "time", "exchange_rate", "rate_currency", "need", "kind", "transfer_id", "refund_id",
    ]);
    expect(cabeceras(["note", "date"])).toEqual(["date", "note"]);
  });

  it("lo que solo sabe el servidor llega con `exportar=1`", async () => {
    const p = await pedir<PaginaRegistros>(w, "/api/registros", { periodo: "mes", exportar: "1", limite: "200" });
    const de = (nota: string) => p.columnas?.[id(`tx ${nota}`)];
    expect(de("Libro")).toMatchObject({ time: "00:00:00", exchange_rate: "3.75", rate_currency: "PEN", kind: "expense" });
    expect(de("Cena")).toMatchObject({ split_total: "90.00", split_portion: "1/3", kind: "expense" });
    expect(de("Al ahorro")).toMatchObject({ kind: "transfer", transfer_id: "par", time: "14:30:00" });
    expect(de("Sueldo")).toMatchObject({ kind: "income", exchange_rate: "", rate_currency: "" });
    // Una tasa provisional o sin escribir no se exporta.
    expect(de("Sin convertir")).toMatchObject({ exchange_rate: "", rate_currency: "" });
  });

  it("el reparto y la tasa, como los escribe la app", () => {
    expect(porcionDelReparto("percentage", 50, null)).toBe("50%");
    expect(porcionDelReparto("percentage", 33.3, null)).toBe("33.3%");
    expect(porcionDelReparto("equal", 3, null)).toBe("1/3");
    expect(porcionDelReparto("shares", 2, 5)).toBe("2/5");
    expect(porcionDelReparto("exact", 12.5, null)).toBe("12.50");
    expect(porcionDelReparto(null, 3, null)).toBe("");
    expect(numeroSinExponente(0.0000408163265306)).toBe("0.0000408163265306");
    expect(numeroSinExponente(3.7512)).toBe("3.7512");
    expect(numeroSinExponente(24500)).toBe("24500");
  });

  it("el CSV con columnas elegidas y las celdas del servidor", () => {
    const fila: CsvRow = {
      fecha: "2027-01-10", importe: -20, divisa: "usd", cuenta: "BCP", categoria: "Libros", subcategoria: null, etiquetas: ["a", "b"], nota: "Libro, usado",
      columnas: { card: "", time: "12:00:00", exchange_rate: "3.75", rate_currency: "PEN", split_total: "", split_portion: "", need: "", kind: "expense", transfer_id: "", refund_id: "" },
    };
    expect(celdas([fila], ["date", "amount", "exchange_rate", "kind"])).toEqual([["2027-01-10", "-20.00", "3.75", "PEN", "expense"]]);
    expect(buildCsv([fila], ["date", "tags", "note"]).split("\n")).toEqual(["\uFEFFdate,tags,note", '2027-01-10,a;b,"Libro, usado"']);
  });
});

describe("lo que se ve", () => {
  it("hasta tres etiquetas y «+N»", () => {
    expect(etiquetasVisibles(["a", "b"])).toEqual({ vistas: ["a", "b"], mas: 0 });
    expect(etiquetasVisibles(["a", "b", "c", "d", "e"])).toEqual({ vistas: ["a", "b", "c"], mas: 2 });
  });

  it("la tasa como `ExchangeRateDisplayFormatter`", () => {
    expect(formatoTasa(3.8, "es-PE")).toBe("3.80");
    expect(formatoTasa(3.75123, "es-ES")).toBe("3,7512");
    expect(formatoTasa(0.26666, "en-US")).toBe("0.2667");
    expect(formatoTasa(0.0000408163, "en-US")).toBe("0.00004082");
  });

  it("la cifra corta de la celda (`CompactAmountFormatter`)", () => {
    expect(cifraCorta(850.4, "es-PE")).toBe("850");
    expect(cifraCorta(1000, "es-PE")).toBe("1k");
    expect(cifraCorta(1250, "es-ES")).toBe("1,3k");
    expect(cifraCorta(2_400_000, "en-US")).toBe("2.4M");
  });

  it("los meses de un período", () => {
    expect(mesesDe("2026-11-20", "2027-01-15")).toEqual(["2026-11", "2026-12", "2027-01"]);
    expect(mesesDe("2027-01-01", "2027-01-15")).toEqual(["2027-01"]);
    expect(mesesDe("2017-01-15", "2027-01-15")).toHaveLength(121);
  });
});
