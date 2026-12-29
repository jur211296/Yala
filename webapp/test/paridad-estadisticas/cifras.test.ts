/** Las cifras de Estadísticas, iguales en la web y en el iPhone (YAL-829): los ejemplos del ticket, contra la nube falsa. */
import { beforeAll, describe, expect, it } from "vitest";
import { filtroHormiga, unicoHormiga } from "../../src/client/app/api";
import { pendienteDe, recorrido } from "../../src/client/app/estadisticas/calculos";
import type { Estadisticas } from "../../src/client/app/estadisticas/tipos";
import type { Flujo } from "../../src/worker/lecturas/sankey";
import type { Tendencias } from "../../src/worker/lecturas/tendencias";
import { world, type World } from "../fakes";

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

type Fila = Record<string, unknown>;
let cuenta = 0;
const look = { icon_name: null, color_hex: null };
const cta = (s: string, over: Fila = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
const mov = (nota: string | null, dia: string, amount: number, over: Fila = {}) => ({
  sync_id: id(`tx ${(cuenta += 1)}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id("Comida"), subcategory_ref: null, account_ref: id("BCP"), tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
});
const enDolares = (nota: string, dia: string, amount: number, en: string) => mov(nota, dia, amount, { account_ref: id(en), currency_code: "USD", amount_in_preferred_currency: amount * 3.75 });

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
async function mundo(txs: Fila[], pagos: Fila[] = []) {
  const w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  w.supabase.seed("accounts", ana, [cta("BCP"), cta("Ahorros USD", { currency_code: "USD" }), cta("Visa", { type: "credit" }), cta("Visa USD", { type: "credit", currency_code: "USD", parent_account_id: id("Visa") })]);
  w.supabase.seed("categories", ana, [["Comida", false], ["Ingresos", true]].map(([s, is_income]) => ({ sync_id: id(s as string), name: s, is_income, is_visible: true, sort_order: 1, ...look })));
  w.supabase.seed("subcategories", ana, [["Sueldo", "Ingresos"], ["Snacks", "Comida"]].map(([s, c]) => ({ sync_id: id(s!), name: s, category_ref: id(c!), nature_raw_value: null, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, ...look })));
  w.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  w.supabase.seed("tx_items", ana, txs as never);
  w.supabase.seed("scheduled_payments", ana, pagos as never);
  await w.socialLogin(ana);
  return w;
}
async function leer<T>(w: World, ruta: string, q: Record<string, string>, estado = 200): Promise<T> {
  const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(r.status).toBe(estado);
  return (await r.json()) as T;
}

describe("«Por cuenta»: cada cuenta en su divisa (EST-09)", () => {
  let r: Tendencias;
  const de = (n: string) => r.por_cuenta.find((c) => c.nombre === n)!;
  beforeAll(async () => {
    const w = await mundo([
      enDolares("Hotel", "2027-01-05", -100, "Ahorros USD"),
      enDolares("Hotel", "2026-12-05", -40, "Ahorros USD"),
      mov("Cena", "2027-01-06", -50, { account_ref: id("Visa") }),
      enDolares("Amazon", "2027-01-07", -20, "Visa USD"),
      mov("Mercado", "2027-01-08", -30),
    ]);
    r = await leer<Tendencias>(w, "/api/estadisticas/tendencias", { periodo: "mes" });
  });

  it("un gasto de US$ 100 en una cuenta en dólares sale como US$ 100, no como S/ 375", () => {
    expect(de("Ahorros USD")).toMatchObject({ divisa: "USD", gastos: 100, aproximado: false, anterior: { gastos: 40 } });
    expect(de("Ahorros USD").tramos.reduce((s, x) => s + x.gastos, 0)).toBe(100);
  });
  it("una tarjeta con varias divisas sigue en la principal, con «≈»", () => {
    expect(de("Visa")).toMatchObject({ divisa: "PEN", gastos: 125, aproximado: true });
  });
  it("una cuenta en la divisa principal no cambia, ni el total", () => {
    expect(de("BCP")).toMatchObject({ divisa: "PEN", gastos: 30, aproximado: false });
    expect(r.total.gastos).toBe(530);
  });
});

describe("«A dónde va tu dinero» descuenta lo planificado que falta (EST-06)", () => {
  const pago = (n: string, o: Fila = {}) => ({
    sync_id: id(n), name: n, amount: "1500", currency_code: "PEN", transaction_type: "expense", is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1, is_active: true, account_ref: id("BCP"),
    created_at: "2026-10-01T15:00:00Z", next_due_date: "2027-01-20T05:00:00Z", end_date: null, last_paid_date: null, payment_category: "recurring", subcategory_ref: null, day_of_month: 20, ...o,
  });
  const txs = [mov("Sueldo", "2027-01-01", 3000, { category_ref: id("Ingresos"), subcategory_ref: id("Sueldo") }), mov("Súper", "2027-01-10", -1000)];
  const dibujo = async (w: World, periodo: string, soloGastos = false) => {
    const [d, f] = await Promise.all([leer<Estadisticas>(w, "/api/estadisticas", { periodo }), leer<Flujo>(w, "/api/estadisticas/flujo", { periodo })]);
    const r = recorrido(d, { soloGastos, subcategorias: false, pendiente: pendienteDe(f.nodos) });
    return { r, aviso: f.aviso_planificados, puntas: r.destino.map((p) => [p.tipo, p.importe]) };
  };

  it("ingresos 3,000, gastos 1,000 y un alquiler de 1,500 por pagar: quedan 500", async () => {
    const { r, puntas, aviso } = await dibujo(await mundo(txs, [pago("Alquiler")]), "mes");
    expect(puntas).toEqual([["trozo", 1000], ["planificados", 1500], ["queda", 500]]);
    expect(r.total).toBe(3000);
    expect(aviso).toBe(false);
  });
  it("el alquiler ya pagado no se cuenta dos veces", async () => {
    const pagado = mov("Alquiler", "2027-01-12", -1500, { scheduled_payment_ref: id("Alquiler") });
    const { puntas } = await dibujo(await mundo([...txs, pagado], [pago("Alquiler", { next_due_date: "2027-02-12T05:00:00Z", day_of_month: 12, last_paid_date: "2027-01-12T17:00:00Z" })]), "mes");
    expect(puntas).toEqual([["trozo", 2500], ["queda", 500]]);
  });
  it("si lo que falta pasa de lo que entró, sale de «Otros fondos»", async () => {
    const { r, puntas } = await dibujo(await mundo(txs, [pago("Alquiler"), pago("Netflix", { amount: "700", payment_category: "subscription" })]), "mes");
    expect(puntas).toEqual([["trozo", 1000], ["planificados", 2200]]);
    expect(r.origen.map((p) => [p.tipo, p.importe])).toEqual([["trozo", 3000], ["fondos", 200]]);
  });
  it("«Este año» lleva la nota; el mes pasado no tiene nada planificado", async () => {
    const w = await mundo(txs, [pago("Alquiler")]);
    expect((await dibujo(w, "anio")).aviso).toBe(true);
    expect((await dibujo(w, "pasado")).puntas).toEqual([]);
  });
  it("en «Solo gastos» lo planificado también sale", async () => {
    expect((await dibujo(await mundo(txs, [pago("Alquiler")]), "mes", true)).puntas).toEqual([["trozo", 1000], ["planificados", 1500]]);
  });
});

describe("«Ver compras» de los gastos hormiga abre solo las de la tarjeta (EST-18)", () => {
  const sueltas = ["Agua", "Pan", "Kiosko", "Caramelos", "Copias", "Propina, taxi (noche)"];
  const chicas = [
    ...["Café", "café ", "CAFÉ", "Café"].map((n, i) => mov(n, `2027-01-0${i + 1}`, -8)),
    ...Array.from({ length: 5 }, (_, i) => mov("Bus", `2027-01-0${i + 1}`, -12)),
    ...sueltas.map((n) => mov(n, "2027-01-06", -3)),
  ];
  const grandes = Array.from({ length: 14 }, (_, i) => mov(`Grande ${i}`, "2027-01-07", -100 - i));
  // Llevan el nombre de un comercio de la tarjeta y no suman en ella.
  const ajenas = [mov("Café", "2027-01-08", -90), mov("Cafetería", "2027-01-08", -6), mov("Bus", "2027-01-08", 5), mov("Bus", "2027-01-08", -12, { scheduled_payment_ref: id("Pase") })];

  interface Pagina { movimientos: { nota: string | null; importe: number }[] }
  const abrir = async (w: World, cuales: (h: NonNullable<Estadisticas["resumen"]["hormiga"]>) => { nombre: string; sub: string | null; notas: string[] }[]) => {
    const h = (await leer<Estadisticas>(w, "/api/estadisticas", { periodo: "mes" })).resumen.hormiga!;
    const q = { periodo: "mes", tipo: "gasto", monto: `menor:${(h.tope + 0.01).toFixed(2)}`, hormiga: filtroHormiga(cuales(h)) };
    return { h, lista: (await leer<Pagina>(w, "/api/registros", q)).movimientos };
  };

  it("Café (4) y Bus (5) son 9 compras; las 6 sueltas de hasta el tope quedan fuera", async () => {
    const { h, lista } = await abrir(await mundo([...chicas, ...grandes]), (x) => x.grupos);
    expect(h).toMatchObject({ compras: 9, tope: 12 });
    expect(h.grupos.map((g) => [g.nombre, g.veces])).toEqual([["Bus", 5], ["Café", 4]]);
    expect(lista).toHaveLength(9);
    expect(lista.filter((m) => sueltas.includes(m.nota ?? ""))).toEqual([]);
  });
  it("ni las caras, ni las de nombre parecido, ni devoluciones, ni pagos planificados", async () => {
    const { h, lista } = await abrir(await mundo([...chicas, ...grandes, ...ajenas]), (x) => x.grupos);
    expect(lista).toHaveLength(h.compras);
  });
  it("al tocar un comercio, solo las suyas", async () => {
    const { lista } = await abrir(await mundo([...chicas, ...grandes]), (x) => x.grupos.filter((g) => g.nombre === "Café"));
    expect(lista.map((m) => m.nota).sort()).toEqual(["CAFÉ", "Café", "Café", "café "].sort());
  });
  it("las que no tienen nota se abren por su subcategoría", async () => {
    const snack = (dia: string, nota: string | null) => mov(nota, dia, -4, { subcategory_ref: id("Snacks") });
    const { h, lista } = await abrir(await mundo([snack("2027-01-02", null), snack("2027-01-03", null), snack("2027-01-04", "***"), snack("2027-01-05", "Chicle"), ...grandes.slice(0, 4)]), (x) => x.grupos);
    expect(h.grupos).toMatchObject([{ nombre: "Snacks", veces: 3, sub: "Snacks" }]);
    expect(lista.map((m) => m.nota ?? "")).not.toContain("Chicle");
    expect(lista).toHaveLength(3);
  });
  it("el chip dice el comercio si es uno; mal escrito es un 400", async () => {
    expect(unicoHormiga(filtroHormiga([{ nombre: "Café", sub: null, notas: ["Café"] }]))).toBe("Café");
    expect(unicoHormiga(filtroHormiga([{ nombre: "Café", sub: null, notas: [] }, { nombre: "Bus", sub: null, notas: [] }]))).toBeNull();
    const w = await mundo(chicas);
    for (const hormiga of ["no", "[]", '[{"sub":1,"notas":[]}]', '[{"sub":null,"notas":[2]}]']) await leer(w, "/api/registros", { periodo: "mes", hormiga }, 400);
  });
});

describe("el saldo solo lo cambia el filtro de cuentas (EST-23)", () => {
  it("con categoría, etiqueta o necesidad es el mismo; con una cuenta, no", async () => {
    const w = await mundo([mov("Sueldo", "2027-01-01", 3000), mov("Cena", "2027-01-10", -300, { tag_refs: [id("Viaje")] }), mov("Visa", "2027-01-10", -80, { account_ref: id("Visa") })]);
    const saldo = async (q: Record<string, string>) => (await leer<Tendencias>(w, "/api/estadisticas/tendencias", { periodo: "mes", ...q })).saldo;
    const todo = await saldo({});
    expect(todo.final).toBe(2620);
    for (const q of <Record<string, string>[]>[{ categoria: id("Comida") }, { no_etiqueta: id("Viaje") }, { etiqueta: id("Viaje") }, { necesidad: "esencial" }]) expect(await saldo(q)).toEqual(todo);
    expect((await saldo({ cuenta: id("BCP") })).final).toBe(2700);
  });
});
