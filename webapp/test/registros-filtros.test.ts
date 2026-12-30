/**
 * Registros con los períodos, los filtros y la búsqueda de la app (lote 3 de la auditoría del 16-dic-2026).
 *
 * Los casos de los períodos y de las flechas son los de `DetailPeriodDateIntervalTests`, `DetailPeriodDateIntervalMoreTests`,
 * `PeriodEndsBeforeTomorrowMidnightTests` y `PeriodStepLogicTests` (`UXAudit22Lote11Tests.swift`), con sus números; los de la
 * búsqueda, los de `RecordsListSearchTests`. Los filtros van contra el PostgREST falso, que los ejecuta de verdad.
 */
import { beforeAll, describe, expect, it } from "vitest";
import {
  conReciente,
  desempaquetar,
  empaquetar,
  marcar,
  marcarSubcategoria,
  monedaDelMonto,
  montoDe,
  sinMontoSuelto,
  valores,
  type Filtros,
  type Movimiento,
  type OpcionesRegistros,
  type PaginaRegistros,
  type ResumenRegistros,
} from "../src/client/app/api";
import { buildCsv } from "../src/client/app/csv";
import { importeBuscado } from "../src/worker/lecturas/registros";
import { escribirPeriodo, formaDelRango, leerPeriodo, limites, mover, PERIODOS, type Calendario, type Periodo, type TipoPeriodo } from "../src/worker/lecturas/periodos";
import { world, type World } from "./fakes";

// ─── Períodos ──────────────────────────────────────────────────────────────────────────────────────────────────

const lunes = (hoy: string): Calendario => ({ hoy, primerDia: 2 });
const p = (tipo: TipoPeriodo): Periodo => ({ tipo });
const rango = (desde: string, hasta: string, paso?: number): Periodo => ({ tipo: "rango", desde, hasta, ...(paso ? { paso } : {}) });

describe("los períodos de calendario (`DetailPeriod.dateInterval`)", () => {
  // Miércoles 15 de julio de 2026, la fecha de los tests de Swift.
  const cal = lunes("2026-07-15");
  it.each<[TipoPeriodo, string, string]>([
    ["semana", "2026-07-13", "2026-07-15"],
    ["7dias", "2026-07-09", "2026-07-15"],
    ["30dias", "2026-06-16", "2026-07-15"],
    ["mes", "2026-07-01", "2026-07-15"],
    ["pasado", "2026-06-01", "2026-06-30"],
    ["anio", "2026-01-01", "2026-07-15"],
    ["anio_pasado", "2025-01-01", "2025-12-31"],
    ["todo", "2016-07-15", "2026-07-15"],
    ["rango", "2026-07-01", "2026-07-15"],
  ])("%s", (tipo, desde, hasta) => {
    expect(limites(p(tipo), cal)).toEqual({ desde, hasta });
  });

  it("son los once de la app: estos y «Mi mes» y «Mi mes pasado», que están en `paridad2-mi-mes`", () => expect(PERIODOS).toHaveLength(11));

  it("la semana empieza en domingo si la persona lo eligió", () => {
    expect(limites(p("semana"), { hoy: "2026-07-15", primerDia: 1 }).desde).toBe("2026-07-12");
    expect(limites(p("semana"), { hoy: "2026-07-12", primerDia: 2 }).desde).toBe("2026-07-06");
  });

  it("enero y el 29 de febrero", () => {
    expect(limites(p("pasado"), lunes("2027-01-31"))).toEqual({ desde: "2026-12-01", hasta: "2026-12-31" });
    expect(limites(p("todo"), lunes("2028-02-29")).desde).toBe("2018-02-28");
  });
});

describe("las flechas (`PeriodStepLogic`)", () => {
  // Domingo 18 de octubre de 2026, lunes primero.
  const cal = lunes("2026-10-18");
  it.each<[string, Periodo, -1 | 1, Periodo | null]>([
    ["este mes → mes pasado", p("mes"), -1, p("pasado")],
    ["este mes no tiene siguiente", p("mes"), 1, null],
    ["mes pasado → agosto entero", p("pasado"), -1, rango("2026-08-01", "2026-08-31")],
    ["mes pasado → este mes", p("pasado"), 1, p("mes")],
    ["agosto → julio", rango("2026-08-01", "2026-08-31"), -1, rango("2026-07-01", "2026-07-31")],
    ["agosto → mes pasado", rango("2026-08-01", "2026-08-31"), 1, p("pasado")],
    ["últimos 7 días → los 7 anteriores", p("7dias"), -1, rango("2026-10-05", "2026-10-11", 7)],
    ["y vuelta, recordando que se llegó por días", rango("2026-10-05", "2026-10-11", 7), 1, p("7dias")],
    ["los mismos días elegidos a mano son una semana", rango("2026-10-05", "2026-10-11"), 1, p("semana")],
    ["últimos 7 días no tiene siguiente", p("7dias"), 1, null],
    ["este año → año pasado", p("anio"), -1, p("anio_pasado")],
    ["año pasado → este año", p("anio_pasado"), 1, p("anio")],
    ["año pasado → 2024", p("anio_pasado"), -1, rango("2024-01-01", "2024-12-31")],
    ["todo no tiene anterior", p("todo"), -1, null],
    ["esta semana → la anterior", p("semana"), -1, rango("2026-10-05", "2026-10-11")],
    ["diez días → los diez anteriores", rango("2026-10-01", "2026-10-10"), -1, rango("2026-09-21", "2026-09-30", 10)],
    ["diez días → los siguientes, cortados hoy", rango("2026-10-01", "2026-10-10"), 1, rango("2026-10-11", "2026-10-18", 10)],
  ])("%s", (_, de, hacia, a) => {
    expect(mover(de, hacia, cal)).toEqual(a);
  });

  it("va y vuelve por la dirección, y lo que no es un período no pasa", () => {
    for (const x of [...PERIODOS.filter((t) => t !== "rango").map(p), rango("2026-10-05", "2026-10-11", 7), rango("2026-08-01", "2026-08-31")]) {
      expect(leerPeriodo(escribirPeriodo(x))).toEqual(x);
    }
    for (const malo of ["", "ayer", "2026-02-30_2026-03-01", "2026-03-02_2026-03-01", "2026-03-01", "2026-03-01_2026-03-02_x", "2026-03-01_2026-03-02_7_8"]) {
      expect(leerPeriodo(malo), malo).toBeNull();
    }
  });

  it("un mes entero se llama por su nombre, también si se llegó por días", () => {
    expect(formaDelRango(rango("2026-08-01", "2026-08-31"), cal)).toBe("mes");
    expect(formaDelRango(rango("2024-01-01", "2024-12-31"), cal)).toBe("anio");
    expect(formaDelRango(rango("2026-10-01", "2026-10-10"), cal)).toBe("dias");
  });
});

// ─── Contra la nube falsa ──────────────────────────────────────────────────────────────────────────────────────

/** Un identificador de prueba por nombre. */
const ids = new Map<string, string>();
const id = (n: string) => {
  if (!ids.has(n)) ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(n)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
function sembrar(w: World, ana: Parameters<World["supabase"]["seed"]>[1]) {
  const cuenta = (n: string, over: object = {}) => ({ sync_id: id(n), name: n, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, ...over });
  w.supabase.seed("accounts", ana, [
    cuenta("BCP"),
    cuenta("BCP bis", { name: "BCP" }),
    cuenta("Visa"),
    cuenta("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }),
    cuenta("Vieja", { is_archived: true }),
    cuenta("Oculta", { exclude_from_statistics: true }),
  ]);
  const categoria = (n: string, is_income = false, over: object = {}) => ({ sync_id: id(n), name: n, is_income, is_visible: true, sort_order: 1, icon_name: null, color_hex: null, ...over });
  w.supabase.seed("categories", ana, [categoria("Alimentación"), categoria("Comida bis", false, { name: "Alimentación", is_visible: false }), categoria("Transporte"), categoria("Ingresos", true)]);
  const sub = (n: string, cat: string, nature_raw_value: string | null) => ({ sync_id: id(n), name: n, category_ref: id(cat), nature_raw_value, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, icon_name: null, color_hex: null });
  w.supabase.seed("subcategories", ana, [sub("Restaurantes", "Alimentación", "opcional"), sub("Mercado", "Alimentación", "esencial"), sub("Taxi", "Transporte", "prioritaria"), sub("Otros", "Transporte", null)]);
  w.supabase.seed("tags", ana, [{ sync_id: id("Viaje a Cusco"), name: "Viaje a Cusco" }, { sync_id: id("Trabajo"), name: "Trabajo" }]);
  w.supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const tx = (nota: string, dia: string, amount: number, cta: string | null, cat: string | null, sb: string | null, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota,
    category_ref: cat && id(cat), subcategory_ref: sb && id(sb), account_ref: cta && id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null,
    scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", ana, [
    tx("Almuerzo de trabajo", "2027-01-14", -45.9, "BCP", "Alimentación", "Restaurantes", { tag_refs: [id("Viaje a Cusco")] }),
    tx("Café", "2027-01-14", -12, "BCP bis", "Alimentación", "Restaurantes"),
    tx("Plaza Vea", "2027-01-13", -200, "Visa", "Alimentación", "Mercado", { tag_refs: [id("Trabajo")] }),
    tx("Uber", "2027-01-13", -30, "Visa dólares", "Transporte", "Taxi", { currency_code: "USD", amount: -8, amount_in_preferred_currency: -30 }),
    tx("Peaje", "2027-01-12", -5, "Vieja", "Transporte", "Otros"),
    tx("Sueldo", "2027-01-05", 3000, "BCP", "Ingresos", null),
    tx("Devolución", "2027-01-06", 20, "BCP", "Alimentación", "Mercado"),
    tx("Sin categoría", "2027-01-07", -10, "BCP", null, null),
    tx("Otra alimentación", "2027-01-08", -60, "BCP", "Comida bis", null),
    tx("A Visa", "2027-01-09", -100, "BCP", null, null, { balance_adjustment_type: "transfer", transfer_pair_id: "par" }),
    tx("Desde BCP", "2027-01-09", 100, "Visa", null, null, { balance_adjustment_type: "transfer", transfer_pair_id: "par" }),
    tx("Saldo inicial", "2027-01-02", 500, "BCP", null, null, { balance_adjustment_type: "initial_balance" }),
    tx("Escondido", "2027-01-10", -77, "Oculta", "Transporte", "Taxi"),
    tx("Sin cuenta", "2027-01-11", -3, null, "Transporte", null),
    // El día 1 a medianoche en Lima, sin el día del teléfono: es de enero, no de diciembre.
    tx("Día uno", "2027-01-01", -1, "BCP", "Transporte", "Taxi", { date: "2027-01-01T05:00:00Z", local_day: null }),
    tx("Fin de año", "2026-12-31", -2, "BCP", "Transporte", "Taxi", { date: "2027-01-01T04:59:59Z", local_day: null }),
    // Mañana a medianoche: de ningún período en curso.
    tx("Mañana", "2027-01-16", -4, "BCP", "Transporte", "Taxi", { date: "2027-01-16T05:00:00Z", local_day: null }),
    tx("Hace años", "2015-03-01", -9, "BCP", "Transporte", "Taxi"),
  ]);
}

let w: World;
beforeAll(async () => {
  w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  sembrar(w, ana);
  await w.socialLogin(ana);
});

const pedir = async <T>(ruta: string, q: Record<string, string>): Promise<T> => {
  const res = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(res.status, JSON.stringify(q)).toBe(200);
  return (await res.json()) as T;
};
const lista = (q: Filtros | Record<string, string>) => pedir<PaginaRegistros>("/api/registros", { periodo: "mes", ...q });
const resumen = (q: Filtros | Record<string, string>) => pedir<ResumenRegistros>("/api/registros/resumen", { periodo: "mes", ...q });
const notas = async (q: Filtros | Record<string, string>) => (await lista(q)).movimientos.map((m) => m.nota!).sort();

const ENERO = [
  "A Visa", "Almuerzo de trabajo", "Café", "Desde BCP", "Devolución", "Día uno", "Otra alimentación", "Peaje", "Plaza Vea", "Saldo inicial", "Sin categoría", "Sin cuenta", "Sueldo", "Uber",
];
const menos = (...fuera: string[]) => ENERO.filter((n) => !fuera.includes(n));

describe("el período, en la consulta", () => {
  it("este mes: desde el día 1 a medianoche hasta hoy, sin lo de mañana", async () => {
    expect(await notas({})).toEqual(ENERO);
  });
  it("mes pasado acaba un segundo antes", async () => {
    expect(await notas({ periodo: "pasado" })).toEqual(["Fin de año"]);
  });
  it("esta semana, 7 días, año pasado, todo y un rango", async () => {
    expect(await notas({ periodo: "semana" })).toEqual(["Almuerzo de trabajo", "Café", "Peaje", "Plaza Vea", "Sin cuenta", "Uber"]);
    expect(await notas({ periodo: "7dias" })).toEqual(["A Visa", "Almuerzo de trabajo", "Café", "Desde BCP", "Peaje", "Plaza Vea", "Sin cuenta", "Uber"]);
    expect(await notas({ periodo: "anio_pasado" })).toEqual(["Fin de año"]);
    expect(await notas({ periodo: "todo" })).toEqual([...ENERO, "Fin de año"].sort());
    expect(await notas({ periodo: "2026-12-31_2027-01-01" })).toEqual(["Día uno", "Fin de año"]);
  });
  it("con la semana en domingo, el domingo entra", async () => {
    const otro = await world();
    const bea = otro.supabase.addUser({ email: "bea@yala.test" });
    sembrar(otro, bea);
    otro.supabase.seed("user_preferences", bea, [{ key: "firstWeekday", value: "1" }]);
    await otro.socialLogin(bea);
    const r = (await (await otro.browser.request("/api/registros?periodo=semana")).json()) as PaginaRegistros;
    expect(r.calendario).toEqual({ hoy: "2027-01-15", primerDia: 1, diaDeCobro: null });
    expect(r.movimientos.map((m) => m.nota)).not.toContain("A Visa"); // sábado 9
  });
  it("uno mal escrito es un 400", async () => {
    for (const q of ["periodo=ayer", "cuenta=BCP", "monto=mucho", "tipo=todo", "necesidad=x", "divisa=soles", "id=1", "etiqueta=a,b"]) {
      expect((await w.browser.request(`/api/registros?${q}`)).status, q).toBe(400);
    }
  });
});

describe("cada filtro", () => {
  it.each<[string, () => Filtros, string[]]>([
    ["una cuenta, y no la que se llama igual", () => ({ cuenta: id("BCP bis") }), ["Café"]],
    ["varias cuentas, también la archivada", () => ({ cuenta: `${id("BCP bis")},${id("Vieja")}` }), ["Café", "Peaje"]],
    ["una tarjeta con su línea en dólares", () => ({ cuenta: id("Visa") }), ["Desde BCP", "Plaza Vea", "Uber"]],
    ["sin una tarjeta (lo que no tiene cuenta se queda)", () => ({ no_cuenta: id("Visa") }), menos("Desde BCP", "Plaza Vea", "Uber")],
    ["una categoría, y no la que se llama igual", () => ({ categoria: id("Comida bis") }), ["Otra alimentación"]],
    ["una subcategoría", () => ({ categoria: id("Taxi") }), ["Día uno", "Uber"]],
    ["una categoría y una subcategoría de otra", () => ({ categoria: `${id("Comida bis")},${id("Taxi")}` }), ["Día uno", "Otra alimentación", "Uber"]],
    ["sin una categoría ni una subcategoría", () => ({ no_categoria: `${id("Alimentación")},${id("Taxi")}` }), menos("Almuerzo de trabajo", "Café", "Plaza Vea", "Devolución", "Uber", "Día uno")],
    ["una etiqueta", () => ({ etiqueta: id("Trabajo") }), ["Plaza Vea"]],
    ["sin una etiqueta", () => ({ no_etiqueta: id("Trabajo") }), menos("Plaza Vea")],
    ["gastos", () => ({ tipo: "gasto" }), menos("A Visa", "Desde BCP", "Saldo inicial", "Sueldo")],
    ["ingresos", () => ({ tipo: "ingreso" }), ["Sueldo"]],
    ["transferencias", () => ({ tipo: "transferencia" }), ["A Visa", "Desde BCP"]],
    ["ingresos y transferencias", () => ({ tipo: "ingreso,transferencia" }), ["A Visa", "Desde BCP", "Sueldo"]],
    ["una necesidad", () => ({ necesidad: "esencial" }), ["Devolución", "Plaza Vea"]],
    ["sin clasificación: lo que no tiene subcategoría y la que no la dice", () => ({ necesidad: "sin_clasificacion" }), ["A Visa", "Desde BCP", "Otra alimentación", "Peaje", "Saldo inicial", "Sin categoría", "Sin cuenta", "Sueldo"]],
    ["sin una necesidad", () => ({ no_necesidad: "opcional" }), menos("Almuerzo de trabajo", "Café")],
    ["una divisa", () => ({ divisa: "USD" }), ["Uber"]],
    ["sin una divisa", () => ({ no_divisa: "USD" }), menos("Uber")],
    ["importe mayor, sin mirar el signo", () => ({ monto: "mayor:100" }), ["Plaza Vea", "Saldo inicial", "Sueldo"]],
    ["importe menor", () => ({ monto: "menor:5" }), ["Día uno", "Sin cuenta"]],
    ["importe entre, con los dos extremos", () => ({ monto: "entre:20:60" }), ["Almuerzo de trabajo", "Devolución", "Otra alimentación"]],
    ["nota, sin tildes ni mayúsculas", () => ({ nota: "CAFE" }), ["Café"]],
    ["la nota no mira la categoría", () => ({ nota: "transporte" }), []],
  ])("%s", async (_, filtros, esperado) => {
    expect(await notas(filtros())).toEqual([...esperado].sort());
  });

  it("tres a la vez: solo Alimentación, sin Trabajo, hasta 50", async () => {
    expect(await notas({ categoria: id("Alimentación"), no_etiqueta: id("Trabajo"), monto: "menor:50" })).toEqual(["Almuerzo de trabajo", "Café", "Devolución"]);
  });
  it("«solo» y «sin» en el mismo filtro: solo Alimentación, sin Restaurantes", async () => {
    expect(await notas({ categoria: id("Alimentación"), no_categoria: id("Restaurantes") })).toEqual(["Devolución", "Plaza Vea"]);
  });
  it("con tipo, cuenta, divisa y texto", async () => {
    expect(await notas({ tipo: "gasto", cuenta: id("Visa"), divisa: "PEN", texto: "plaza" })).toEqual(["Plaza Vea"]);
  });
});

describe("buscar (`RecordsListSearchLogic`)", () => {
  it.each<[string, string[]]>([
    ["almuerzo", ["Almuerzo de trabajo"]],
    ["ALIMENTACION", ["Almuerzo de trabajo", "Café", "Devolución", "Otra alimentación", "Plaza Vea"]],
    ["restaurantes", ["Almuerzo de trabajo", "Café"]],
    ["vieja", ["Peaje"]],
    ["cusco", ["Almuerzo de trabajo"]],
    ["45,90", ["Almuerzo de trabajo"]],
    ["S/ 45", ["Almuerzo de trabajo"]],
    ["  almuerzo  ", ["Almuerzo de trabajo"]],
    ["45.91", []],
    ["zzz", []],
    [".*", []],
    ['a")', []],
    ["[a", []],
  ])("«%s»", async (texto, esperado) => {
    expect(await notas({ texto })).toEqual(esperado);
  });

  it("lee los importes como se escriben", () => {
    const c = (centimos: number, conDecimales: boolean) => ({ centimos, conDecimales });
    for (const t of ["45.90", "45,90", "45,9", "S/ 45.90", "US$45.90", "-45.90"]) expect(importeBuscado(t), t).toEqual(c(4590, true));
    for (const t of ["1.234,50", "1,234.50"]) expect(importeBuscado(t), t).toEqual(c(123_450, true));
    expect(importeBuscado("1.234")).toEqual(c(123_400, false));
    expect(importeBuscado("45")).toEqual(c(4500, false));
    for (const t of ["almuerzo", "Bus 12", "", "S/"]) expect(importeBuscado(t), t).toBeNull();
  });
});

describe("«Te queda» es la suma de lo que se ve", () => {
  /** Lo que suma la lista: sin transferencias, ajustes de saldo ni lo que no tiene cuenta, en la divisa principal. */
  const suma = (m: Movimiento[]) => m.filter((x) => x.tipo === "gasto" || x.tipo === "ingreso").filter((x) => x.cuenta !== null).reduce((s, x) => s + x.importe_en_divisa_preferida!, 0);
  it.each<[string, () => Filtros]>([
    ["sin filtros", () => ({})],
    ["una cuenta", () => ({ cuenta: id("BCP") })],
    ["sin una categoría", () => ({ no_categoria: id("Transporte") })],
    ["tres filtros", () => ({ cuenta: id("Visa"), tipo: "gasto", monto: "mayor:5" })],
    ["solo transferencias", () => ({ tipo: "transferencia" })],
    ["nada", () => ({ nota: "zzz" })],
  ])("%s", async (_, filtros) => {
    const [l, r] = await Promise.all([lista(filtros()), resumen(filtros())]);
    expect(r.neto).toBeCloseTo(suma(l.movimientos), 2);
    expect(r.neto).toBeCloseTo(r.ingresos - r.gastos, 2);
    expect(r.registros).toBe(l.movimientos.length);
  });

  it("con una búsqueda, y lo gastado de cada día con los filtros puestos", async () => {
    expect(await resumen({ texto: "alimentacion" })).toMatchObject({ divisa: "PEN", neto: -297.9, dias: { "2027-01-14": 57.9, "2027-01-13": 200, "2027-01-08": 60, "2027-01-06": -20 } });
    expect((await resumen({ cuenta: id("BCP") })).dias["2027-01-14"]).toBe(45.9);
    expect((await resumen({})).dias["2027-01-13"]).toBe(230);
  });

  it("sin filtros da lo mismo que Estadísticas", async () => {
    const est = await pedir<{ resumen: { neto: number; ingresos: number; gastos: number } }>("/api/estadisticas", { periodo: "mes_actual" });
    const { neto, ingresos, gastos } = await resumen({});
    expect({ neto, ingresos, gastos }).toEqual({ neto: est.resumen.neto, ingresos: est.resumen.ingresos, gastos: est.resumen.gastos });
  });

  it("un rango que pasa de hoy suma también lo fechado después, porque se ve", async () => {
    const q = { periodo: "2027-01-15_2027-01-31" };
    expect(await notas(q)).toEqual(["Mañana"]);
    expect((await resumen(q)).neto).toBe(-4);
  });
});

describe("la lista", () => {
  it("con filtros, sigue de página en página sin repetir ni saltarse nada", async () => {
    const otro = await world();
    const bea = otro.supabase.addUser({ email: "bea@yala.test" });
    sembrar(otro, bea);
    const base = { currency_code: "PEN", account_ref: id("BCP"), category_ref: id("Transporte"), subcategory_ref: id("Taxi"), tag_refs: null, amount: -1, deleted: false };
    otro.supabase.seed("tx_items", bea, Array.from({ length: 120 }, (_, i) => ({ ...base, sync_id: id(`más ${i}`), note: `bus ${i}`, date: "2027-01-03T12:00:00Z", local_day: "2027-01-03" })));
    await otro.socialLogin(bea);
    const vistos: string[] = [];
    let cursor: string | null = null;
    do {
      const q = new URLSearchParams({ periodo: "mes", nota: "bus", ...(cursor ? { cursor } : {}) });
      const r = (await (await otro.browser.request(`/api/registros?${q}`)).json()) as PaginaRegistros;
      vistos.push(...r.movimientos.map((m) => m.id));
      cursor = r.siguiente_cursor;
    } while (cursor);
    expect(vistos).toHaveLength(120);
    expect(new Set(vistos).size).toBe(120);
  });

  it("los de una cuenta excluida de las estadísticas no salen, como en la app; por su enlace, sí", async () => {
    expect(await notas({ texto: "escondido" })).toEqual([]);
    expect(await notas({ id: id("tx Escondido") })).toEqual(["Escondido"]);
    expect(await notas({ id: id("tx Hace años") })).toEqual(["Hace años"]);
  });

  it("exportar a CSV lleva solo lo filtrado", async () => {
    const { movimientos } = await lista({ categoria: id("Alimentación"), no_etiqueta: id("Trabajo"), limite: "200" });
    const filas = buildCsv(movimientos).split("\n").slice(1);
    expect(filas.map((f) => f.split(",").at(-1)).sort()).toEqual(["Almuerzo de trabajo", "Café", "Devolución"]);
  });

  it("lo que se puede elegir: lo archivado y lo oculto también, las líneas de una tarjeta no", async () => {
    const o = await pedir<OpcionesRegistros>("/api/registros/filtros", {});
    expect(o.cuentas.map((c) => [c.id, c.archivada])).toEqual([[id("BCP"), false], [id("BCP bis"), false], [id("Visa"), false], [id("Vieja"), true]]);
    expect(o.categorias.find((c) => c.id === id("Comida bis"))?.oculta).toBe(true);
    expect(o.etiquetas.map((e) => e.nombre)).toEqual(["Trabajo", "Viaje a Cusco"]);
    expect(o.divisas).toEqual(["PEN", "USD"]);
  });
});

// ─── Los filtros en la página ──────────────────────────────────────────────────────────────────────────────────

describe("marcar y quitar", () => {
  it("un valor no está en los dos lados: gana el último", () => {
    const f = marcar(marcar({}, "cuenta", false, ["a", "b"], true), "cuenta", true, ["a"], true);
    expect(f).toEqual({ cuenta: "b", no_cuenta: "a" });
    expect(marcar(f, "cuenta", true, ["a"], false)).toEqual({ cuenta: "b" });
  });

  it("todas las subcategorías son la categoría entera, y quitar una deja las demás", () => {
    const hijas = ["s1", "s2", "s3"];
    let f: Filtros = marcar({}, "categoria", false, ["c"], true);
    f = marcarSubcategoria(f, false, "c", hijas, "s2");
    expect(valores(f, "categoria")).toEqual(["s1", "s3"]);
    f = marcarSubcategoria(f, false, "c", hijas, "s2");
    expect(valores(f, "categoria")).toEqual(["c"]);
  });

  it("el importe necesita una sola moneda a la vista, y si deja de haberla se quita", () => {
    expect(monedaDelMonto({}, ["PEN"])).toBe("PEN");
    expect(monedaDelMonto({}, ["PEN", "USD"])).toBeNull();
    expect(monedaDelMonto({ no_divisa: "USD" }, ["PEN", "USD"])).toBe("PEN");
    expect(monedaDelMonto({ divisa: "USD" }, ["PEN", "USD"])).toBe("USD");
    expect(sinMontoSuelto({ monto: "mayor:5", divisa: "USD" }, ["PEN", "USD"])).toEqual({ monto: "mayor:5", divisa: "USD" });
    expect(sinMontoSuelto({ monto: "mayor:5" }, ["PEN", "USD"])).toEqual({});
  });

  it("el importe escrito, con coma o con punto, y entre al derecho", () => {
    expect(montoDe("mayor", "10,5", "")).toBe("mayor:10.5");
    expect(montoDe("entre", "20", "10")).toBe("entre:10:20");
    expect(montoDe("entre", "20", "")).toBeNull();
    expect(montoDe("menor", "abc", "")).toBeNull();
  });
});

describe("lo que se guarda", () => {
  it("el historial devuelve el texto y todos los filtros; un enlace, las cuentas y las categorías", () => {
    const estado = { texto: "farmacia", filtros: { cuenta: "a", monto: "mayor:10" } };
    expect(desempaquetar(empaquetar(estado), { cuenta: "otra" })).toEqual(estado);
    expect(empaquetar({ texto: "farmacia", filtros: {} })).toBe("farmacia");
    expect(desempaquetar("", { cuenta: "a,b", categoria: "c" })).toEqual({ texto: "", filtros: { cuenta: "a,b", categoria: "c" } });
    expect(desempaquetar("", { cuenta: "BCP <b>" }).filtros).toEqual({});
  });

  it("las recientes: la última primero, sin repetir y como mucho seis", () => {
    expect(conReciente(["café", "uber"], " Café ")).toEqual(["Café", "uber"]);
    expect(conReciente(["a"], "x")).toEqual(["a"]);
    expect(conReciente(["1a", "2a", "3a", "4a", "5a", "6a"], "nueva")).toHaveLength(6);
  });
});
