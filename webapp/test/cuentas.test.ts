/**
 * Cuentas (lote 6 de la auditoría del 16-dic-2026): los casos de `CreditCardStatementLogicTests`, `TarjetaTresPartesTests`,
 * `HojaCuentaTarjetaLogicaTests`, `AccountDetailCalculatorTests` y `PanelMoneyScopeLogicTests` que aplican, con sus mismos
 * números, y las lecturas `/api/cuentas` y `/api/cuentas/detalle` contra el PostgREST falso.
 *
 * Sin pasar, porque la web no lo hace: los avisos antes de pagar, editar y lo que se pinta en «Solo gastos».
 */
import { beforeAll, describe, expect, it } from "vitest";
import type { DetalleDeCuenta, Cuentas, Apunte } from "../src/worker/lecturas/cuentas";
import { agrupar, esDinero, leerElegidas, resumenDeApuntes, saldoPorDia, soloCambios } from "../src/worker/lecturas/cuentas";
import type { Cuotas } from "../src/worker/lecturas/cuotas";
import { cicloDe, estadoDeCuenta, estadoDelPago, usoDeLinea, type Asiento } from "../src/worker/lecturas/tarjeta";
import { world, type TestUser, type World } from "./fakes";

// ─── CreditCardStatementLogicTests ─────────────────────────────────────────────────────────────────────────────

describe("el ciclo de la tarjeta (`CreditCardStatementLogic.cycle`)", () => {
  it.each([
    ["corte 15 y pago 5: se paga el mes siguiente", 15, 5, "2026-10-27", "2026-10-15", "2026-11-05", "2026-11-15"],
    ["antes del corte del mes, manda el del pasado", 15, 5, "2026-11-03", "2026-10-15", "2026-11-05", "2026-11-15"],
    ["el día del corte ya es el último", 15, 5, "2026-11-15", "2026-11-15", "2026-12-05", "2026-12-15"],
    ["pago después del corte: el mismo mes", 5, 25, "2026-10-10", "2026-10-05", "2026-10-25", "2026-11-05"],
    ["pago igual al corte: el siguiente", 10, 10, "2026-10-12", "2026-10-10", "2026-11-10", "2026-11-10"],
    ["cruza el año", 20, 10, "2027-01-05", "2026-12-20", "2027-01-10", "2027-01-20"],
  ])("%s", (_, corte, pago, hoy, c, p, s) => {
    expect(cicloDe(corte, pago, hoy)).toEqual({ corte: c, pago: p, siguiente: s });
  });

  it("sin los dos días, o fuera del 1 al 28, no hay ciclo", () => {
    for (const [c, p] of [[29, 5], [15, 0], [null, 5], [15, null]] as const) expect(cicloDe(c, p, "2026-10-01")).toBeNull();
  });
});

const a = (dia: string | null, importe: number, ajuste = false): Asiento => ({ dia, importe, ajuste });

describe("lo que debes (`CreditCardStatementLogic.statement`)", () => {
  const hoy = "2026-10-27";
  const ciclo = cicloDe(15, 5, hoy)!;
  const de = (...xs: Asiento[]) => estadoDeCuenta(xs, ciclo, hoy);

  it("sin pagos: en el corte, la deuda al corte; en el próximo, lo gastado después", () => {
    expect(de(a("2026-10-02", -1000), a("2026-10-15", -240), a("2026-10-20", -386.5))).toEqual({
      deuda_al_corte: 1240, pagado: 0, deuda: 1626.5, facturado: 1240, proximo_corte: 386.5, en_cuotas: 0,
    });
  });

  it("cada movimiento cae en un solo lado del corte", () => {
    expect(de(a("2026-10-15", -100), a("2026-10-16", -50))).toMatchObject({ facturado: 100, proximo_corte: 50 });
  });

  it("un pago parcial baja lo facturado", () => {
    expect(de(a("2026-10-10", -1240), a("2026-10-20", -300), a("2026-10-22", 1000))).toMatchObject({ pagado: 1000, facturado: 240, proximo_corte: 300 });
  });

  it("un pago de más lo deja en cero y baja lo del próximo", () => {
    expect(de(a("2026-10-10", -500), a("2026-10-20", -300), a("2026-10-22", 700))).toMatchObject({ facturado: 0, proximo_corte: 100, deuda: 100 });
  });

  it("un ajuste de saldo no es un pago, y lo facturado no pasa de la deuda de hoy", () => {
    expect(de(a("2026-10-10", -800), a("2026-10-20", 600, true))).toMatchObject({ pagado: 0, deuda: 200, facturado: 200, proximo_corte: 0 });
  });

  it("lo fechado después de hoy no cuenta, y un saldo a favor no es deuda", () => {
    expect(de(a("2026-10-10", -100), a("2026-10-28", -900))).toMatchObject({ deuda: 100, proximo_corte: 0 });
    expect(de(a("2026-10-10", 50))).toMatchObject({ facturado: 0, proximo_corte: 0, deuda: 0 });
  });

  it("una divisa de tres decimales no se redondea a dos", () => {
    expect(de(a("2026-10-10", -10.125)).facturado).toBe(10.125);
  });

  it("qué se dice: paga antes del 5, venció o nada", () => {
    expect(estadoDelPago([10], ciclo, "2026-11-05")).toBe("por_pagar");
    expect(estadoDelPago([0, 10], ciclo, "2026-11-06")).toBe("vencido");
    expect(estadoDelPago([0], ciclo, hoy)).toBe("nada");
  });
});

// ─── TarjetaTresPartesTests ────────────────────────────────────────────────────────────────────────────────────

describe("la tarjeta en tres partes", () => {
  const hoy = "2026-12-23";
  const de = (...xs: Asiento[]) => estadoDeCuenta(xs, cicloDe(20, 5, hoy)!, hoy);
  const enCuotas = (dia: string, monto: number, cuotas: number, primerPago: string): Asiento => ({ ...a(dia, -monto), cuotas: { monto, cuotas, tea: 0, primerPago } });

  it("suman lo que debes: la cuota de enero se paga ahora; la de febrero y las demás están en cuotas", () => {
    const r = de(enCuotas("2026-11-25", 6399, 12, "2027-01-05"), a("2026-12-10", -300), a("2026-12-22", -150));
    expect(r).toMatchObject({ facturado: 833.25, proximo_corte: 150, en_cuotas: 5865.75 });
    expect(r.facturado + r.proximo_corte + r.en_cuotas).toBeCloseTo(r.deuda, 5);
  });

  it("una compra en cuotas de después del corte va entera a «En cuotas»", () => {
    expect(de(a("2026-12-10", -300), enCuotas("2026-12-22", 1200, 6, "2027-02-05"), a("2026-12-22", -80))).toMatchObject({ facturado: 300, proximo_corte: 80, en_cuotas: 1200 });
  });

  it("un pago de más baja primero lo gastado desde el corte, y ninguna parte sale negativa", () => {
    expect(de(enCuotas("2026-11-25", 1200, 6, "2027-01-05"), a("2026-12-10", -300), a("2026-12-22", -150), a("2026-12-22", 1000))).toMatchObject({ deuda: 650, facturado: 0, proximo_corte: 0, en_cuotas: 650 });
  });
});

describe("la línea de crédito (`HojaCuentaTarjetaLogica.usoDeLinea`)", () => {
  const sin = () => null;
  const pen = (importe: number) => [{ divisa: "PEN", importe }];
  it("con límite: lo usado y lo disponible", () => {
    expect(usoDeLinea(pen(1247.5), 8000, "PEN", sin)).toEqual({ divisa: "PEN", limite: 8000, usado: 1247.5, disponible: 6752.5, convertidas: [] });
    expect(usoDeLinea(pen(1200), 1000, "PEN", sin)).toMatchObject({ usado: 1200, disponible: 0 });
  });
  it("sin un límite de verdad no hay línea", () => {
    for (const l of [null, 0, -500, Infinity, NaN]) expect(usoDeLinea(pen(300), l, "PEN", sin)).toBeNull();
  });
  it("otra divisa se convierte y se dice; un saldo a favor no descuenta; sin tipo de cambio no hay línea", () => {
    const dos = (usd: number) => [...pen(1000), { divisa: "USD", importe: usd }];
    expect(usoDeLinea(dos(100), 8000, "PEN", (v) => v * 3.75)).toMatchObject({ usado: 1375, convertidas: ["USD"] });
    expect(usoDeLinea(dos(-100), 8000, "PEN", sin)).toMatchObject({ usado: 1000, convertidas: [] });
    expect(usoDeLinea(dos(100), 8000, "PEN", sin)).toBeNull();
  });
});

// ─── AccountDetailCalculatorTests ──────────────────────────────────────────────────────────────────────────────

describe("el detalle (`AccountDetailCalculator`)", () => {
  const octubre = { desde: "2026-10-01", hasta: "2026-10-31" };
  const ap = (id: string, dia: string | null, importe: number, o: Partial<Apunte> = {}): Apunte => ({ id, dia, orden: `${dia}T17:00`, importe, ajuste: null, ingreso: importe >= 0, categoria: null, ...o });
  const dia = (d: number) => `2026-10-${String(d).padStart(2, "0")}`;

  it("entró y salió cuentan transferencias y ajustes, no el saldo inicial", () => {
    const r = resumenDeApuntes(
      [
        ap("inicial", dia(1), 1000, { ajuste: "initial_balance" }), ap("sueldo", dia(2), 3500), ap("super", dia(3), -480), ap("t+", dia(4), 200, { ajuste: "transfer" }),
        ap("t-", dia(5), -300, { ajuste: "transfer" }), ap("ajuste", dia(6), -20, { ajuste: "adjustment" }), ap("septiembre", "2026-09-30", -999),
      ],
      octubre,
      dia(20),
    );
    expect([r.entro, r.salio, r.gastado]).toEqual([3700, 800, 480]);
  });

  it("la línea acaba en el saldo de la cuenta y llega hasta hoy", () => {
    const serie = saldoPorDia([ap("antes", "2026-09-15", 1000), ap("a", dia(2), -100), ap("b", dia(5), 50)], octubre, dia(10));
    expect(serie).toHaveLength(10);
    expect([serie[0]!.saldo, serie[1]!.saldo, serie.at(-1)!.saldo]).toEqual([1000, 900, 950]);
  });

  it("lo fechado después de hoy no está, y un período que no ha llegado no tiene días", () => {
    expect(saldoPorDia([ap("hoy", dia(10), 1000), ap("futuro", dia(15), 500)], octubre, dia(10)).at(-1)!.saldo).toBe(1000);
    expect(saldoPorDia([], octubre, "2026-12-15")).toHaveLength(31);
    expect(saldoPorDia([], octubre, "2026-09-20")).toEqual([]);
  });

  it("empieza el día del primer movimiento; con uno sin fecha, al principio", () => {
    const suyos = [ap("a", dia(8), 100), ap("b", dia(9), -30)];
    expect(saldoPorDia(suyos, octubre, dia(10))).toEqual([{ dia: dia(8), saldo: 100 }, { dia: dia(9), saldo: 70 }, { dia: dia(10), saldo: 70 }]);
    expect(saldoPorDia([...suyos, ap("sin", null, 5)], octubre, dia(10))[0]).toEqual({ dia: dia(1), saldo: 5 });
  });

  it("solo viajan los días en que la línea dobla", () => {
    const serie = saldoPorDia([ap("a", dia(1), 100), ap("b", dia(20), -30)], octubre, dia(31));
    expect(soloCambios(serie).map((p) => [p.dia, p.saldo])).toEqual([[dia(1), 100], [dia(19), 100], [dia(20), 70], [dia(31), 70]]);
  });

  it("lo que había + entró − salió = lo que queda, también con el saldo inicial dentro", () => {
    const r = resumenDeApuntes(
      [ap("septiembre", "2026-09-30", 500), ap("inicial", dia(1), 1000, { ajuste: "initial_balance" }), ap("sueldo", dia(2), 3500), ap("super", dia(3), -480), ap("noviembre", "2026-11-02", -70)],
      octubre,
      dia(20),
    );
    expect([r.empezo, r.entro, r.salio, r.termino]).toEqual([1500, 3500, 480, 4520]);
  });

  it("un rango que pasa de hoy acaba hoy", () => {
    const r = resumenDeApuntes([ap("inicial", dia(1), 1000, { ajuste: "initial_balance" }), ap("futuro", dia(25), -200)], octubre, dia(18));
    expect([r.salio, r.termino, r.ultimos]).toEqual([0, 1000, []]);
  });

  it("en qué se fue: solo gastos, una devolución resta y lo que no tiene categoría también cuenta", () => {
    const en = (id: string, importe: number, categoria: string | null, o: Partial<Apunte> = {}) => ap(id, dia(3), importe, { categoria, ingreso: false, ...o });
    const r = resumenDeApuntes(
      [en("a", -100, "Super"), en("b", -50, "Super"), en("c", -120, "Taxi"), en("d", 30, "Taxi"), en("sueldo", 3000, "Sueldo", { ingreso: true }), en("t", -900, "Super", { ajuste: "transfer" }), en("sin", -700, null)],
      octubre,
      dia(20),
    );
    expect([...r.categorias].map(([c, v]) => [c, v.importe])).toEqual([["Super", 150], ["Taxi", 90], [null, 700]]);
    expect(r.gastado).toBe(940);
    expect(r.mayores).toEqual(["sin", "c", "a"]);
  });

  it("los últimos: cinco, del más reciente, sin el saldo inicial", () => {
    const r = resumenDeApuntes([...[1, 2, 3, 4, 5, 6, 7].map((n) => ap(`r${n}`, dia(n), -1)), ap("inicial", dia(9), 500, { ajuste: "initial_balance" })], octubre, dia(20));
    expect(r.ultimos).toEqual(["r7", "r6", "r5", "r4", "r3"]);
  });
});

// ─── Agrupar y «Tu dinero hoy» ─────────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (n: string) => ids.get(n) ?? ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`).get(n)!;
const cuenta = (n: string, o: object = {}) => ({
  sync_id: id(n), name: n, currency_code: "PEN", type: "Cuenta corriente", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null as string | null, ...o,
});
const TARJETA = { type: "Tarjeta de crédito" };

describe("agrupar una tarjeta con sus líneas (`AccountCardLogic.cards`)", () => {
  const forma = (cs: ReturnType<typeof cuenta>[]) => agrupar(cs).map((g) => [g.cuenta.name, ...g.lineas.map((l) => l.name)]);
  const visa = cuenta("Visa", TARJETA);
  const linea = (n: string, divisa: string, o: object = {}) => cuenta(n, { ...TARJETA, currency_code: divisa, parent_account_id: id("Visa"), ...o });

  it("las líneas van dentro, por divisa", () => {
    expect(forma([linea("Visa USD", "USD"), cuenta("BCP"), linea("Visa EUR", "EUR"), visa])).toEqual([["BCP"], ["Visa", "Visa EUR", "Visa USD"]]);
  });
  it("una línea archivada, rota o de una tarjeta que no está sale suelta", () => {
    expect(forma([visa, linea("Visa USD", "USD", { is_archived: true })])).toEqual([["Visa"], ["Visa USD"]]);
    expect(forma([visa, linea("Visa soles", "PEN")])).toEqual([["Visa"], ["Visa soles"]]);
    expect(forma([linea("Visa USD", "USD")])).toEqual([["Visa USD"]]);
  });
});

describe("qué es dinero para usar (`PanelMoneyScopeLogic`)", () => {
  const visa = cuenta("Visa", TARJETA);
  const usd = cuenta("Visa USD", { ...TARJETA, currency_code: "USD", parent_account_id: id("Visa") });
  const bcp = cuenta("BCP");
  const cuentan = (guardado: string | null) => [visa, usd, bcp].map((c) => esDinero(c, [visa, usd, bcp], leerElegidas(guardado)));

  it("de fábrica, todas menos las tarjetas", () => {
    expect(cuentan(null)).toEqual([false, false, true]);
  });
  it("lo elegido manda, y una línea sigue a su tarjeta", () => {
    expect(cuentan(`${id("Visa").toUpperCase()}:1,${id("BCP")}:0`)).toEqual([true, true, false]);
  });
  it("lo que no se entiende no cuenta", () => {
    expect(cuentan(`x:1,${id("BCP")}:2,${id("BCP")}`)).toEqual([false, false, true]);
  });
});

// ─── Las lecturas ──────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/cuentas y su detalle", () => {
  let w: World;
  // Hoy es 15 de enero de 2027 en Lima (el reloj de `world`).
  const tx = (n: string, de: string, importe: number, dia: string, o: object = {}) => ({
    sync_id: id(n), date: `${dia}T15:00:00Z`, local_day: dia, amount: importe, currency_code: "PEN", note: n, category_ref: importe < 0 ? id("Comida") : id("Sueldo"), subcategory_ref: null, account_ref: id(de), tag_refs: null,
    amount_in_preferred_currency: importe, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null,
    split_expense_id: null, split_lines_raw: null, installment_count: null, installment_annual_rate: null, installment_first_due_date: null, ...o,
  });
  const usd = { currency_code: "USD" };

  const sembrar = (s: World["supabase"], u: TestUser) => {
    s.seed("user_preferences", u, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    s.seed("exchange_rates", u, [{ sync_id: id("tasa"), date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-15T10:00:00Z" }]);
    s.seed("categories", u, [{ sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 0 }, { sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 1 }]);
    s.seed("accounts", u, [
      cuenta("BCP"),
      cuenta("Ahorros", { ...usd, type: "Cuenta de ahorros", annual_yield_rate: "0.04500000", term_deposit_maturity: "2027-06-30T05:00:00Z" }),
      cuenta("Visa", { ...TARJETA, credit_card_statement_day: 10, credit_card_payment_day: 5, credit_limit: "5000.0000" }),
      cuenta("Visa USD", { ...TARJETA, ...usd, parent_account_id: id("Visa") }),
      cuenta("Oh!", TARJETA),
      cuenta("Vieja", { is_archived: true }),
      cuenta("De mi mamá", { exclude_from_statistics: true }),
    ]);
    s.seed("tx_items", u, [
      tx("inicial", "BCP", 1000, "2026-11-01", { balance_adjustment_type: "initial_balance", category_ref: null }),
      tx("sueldo", "BCP", 3000, "2027-01-05"),
      tx("cena", "BCP", -120.5, "2027-01-08"),
      tx("sin categoría", "BCP", -30, "2027-01-09", { category_ref: null }),
      tx("mañana", "BCP", -999, "2027-01-16"),
      // Quedó en la divisa vieja tras cambiar la de la cuenta: entra convertido a soles en su saldo.
      tx("en dólares", "BCP", -10, "2027-01-15", usd),
      tx("guardado", "Ahorros", 200, "2026-12-01", usd),
      tx("super", "Visa", -300, "2027-01-03"),
      tx("pago", "Visa", 100, "2027-01-12", { balance_adjustment_type: "transfer", category_ref: null }),
      tx("taxi", "Visa", -40, "2027-01-13"),
      tx("laptop", "Visa", -600, "2026-12-15", { installment_count: 6, installment_first_due_date: "2027-02-05T05:00:00Z" }),
      tx("hotel", "Visa USD", -20, "2027-01-04", usd),
      tx("antigua", "Vieja", 50, "2026-06-01"),
      tx("suya", "De mi mamá", 70, "2027-01-02"),
    ]);
  };
  const entrar = async (mas?: (m: World, u: TestUser) => void) => {
    const m = await world();
    const ana = m.supabase.addUser({ email: "ana@yala.test" });
    sembrar(m.supabase, ana);
    mas?.(m, ana);
    await m.socialLogin(ana);
    return m;
  };
  const pedir = async <T>(m: World, ruta: string) => (await (await m.browser.request(ruta)).json()) as T;
  const lista = (m: World) => pedir<Cuentas>(m, "/api/cuentas");
  const detalle = (m: World, n: string, periodo = "mes") => pedir<DetalleDeCuenta>(m, `/api/cuentas/detalle?id=${id(n)}&periodo=${periodo}`);
  beforeAll(async () => {
    w = await entrar();
  });

  it("todas, las archivadas al final, con su marca y la tarjeta con su línea dentro", async () => {
    const r = await lista(w);
    expect(r.cuentas.map((c) => [c.nombre, c.saldo, c.fuera, c.lineas.map((l) => [l.nombre, l.saldo])])).toEqual([
      ["Ahorros", 200, null, []],
      ["BCP", 3812, null, []],
      ["De mi mamá", 70, "excluida", []],
      ["Oh!", 0, null, []],
      ["Visa", -840, null, [["Visa USD", -20]]],
      ["Vieja", 50, "archivada", []],
    ]);
    expect(r.cuentas.find((c) => c.nombre === "Visa")!.total).toBe(-915);
  });

  it("las que suman, convertidas, dan «Tu saldo hoy», el del Panel", async () => {
    const r = await lista(w);
    const suman = r.cuentas.flatMap((c) => [c, ...c.lineas]).filter((c) => c.fuera === null);
    expect(suman.reduce((s, c) => s + c.en_principal!, 0)).toBeCloseTo(r.saldo.importe, 2);
    const panel = await pedir<{ cuentas: { total: { importe: number } } }>(w, "/api/panel");
    expect(r.saldo.importe).toBe(panel.cuentas.total.importe);
    // Sin las tarjetas: 200 USD y lo del BCP.
    expect(r.dinero).toEqual({ importe: 4562, aproximado: r.dinero!.aproximado });
  });

  it("si todo lo que suma es dinero para usar, no hay segunda cifra", async () => {
    const m = await entrar((x, u) => x.supabase.seed("user_preferences", u, [{ key: "panelMoneyAccountOverrides", value: `${id("Visa")}:1,${id("Oh!")}:1` }]));
    expect((await lista(m)).dinero).toBeNull();
  });

  it("el último día de la línea es el saldo de la cuenta, en todas", async () => {
    for (const c of (await lista(w)).cuentas) {
      const d = await detalle(w, c.nombre);
      expect(d.miembros.map((m) => m.serie.at(-1)!.saldo), c.nombre).toEqual([c, ...c.lineas].map((m) => m.saldo));
      expect(d.miembros.map((m) => m.termino), c.nombre).toEqual([c, ...c.lineas].map((m) => m.saldo));
      expect(d.cuenta).toMatchObject({ id: c.id, saldo: c.saldo, total: c.total });
    }
  });

  it("una cuenta en el mes: cuánto había, qué entró, en qué se fue y sus registros", async () => {
    const [m] = (await detalle(w, "BCP")).miembros;
    expect(m).toMatchObject({ empezo: 1000, entro: 3000, salio: 188, termino: 3812, gastado: 188 });
    expect(m!.categorias.map((c) => [c.nombre, c.importe])).toEqual([["Comida", 158], [null, 30]]);
    expect(m!.mayores.map((x) => x.nota)).toEqual(["cena", "en dólares", "sin categoría"]);
    expect(m!.ultimos.map((x) => [x.nota, x.tipo, x.cuenta])).toEqual([["en dólares", "gasto", "BCP"], ["sin categoría", "gasto", "BCP"], ["cena", "gasto", "BCP"], ["sueldo", "ingreso", "BCP"]]);
    const pasado = (await detalle(w, "BCP", "pasado")).miembros[0]!;
    expect(pasado).toMatchObject({ empezo: 1000, entro: 0, salio: 0, termino: 1000, ultimos: [] });
  });

  it("la tarjeta: ciclo, las tres partes por divisa, la línea y sus compras en cuotas", async () => {
    const { tarjeta: t } = await detalle(w, "Visa");
    expect(t).toMatchObject({
      tipo: "estado", pago: "por_pagar", ciclo: { corte: "2027-01-10", pago: "2027-02-05", siguiente: "2027-02-10" },
      lineas: [{ divisa: "PEN", deuda: 840, pagado: 100, facturado: 300, proximo_corte: 40, en_cuotas: 500 }, { divisa: "USD", deuda: 20, facturado: 20 }],
      uso: { limite: 5000, usado: 915, disponible: 4085, convertidas: ["USD"] },
      cuotas: [{ titulo: "laptop", estado: { numero: 1 } }],
    });
  });

  it("por el enlace a una línea se abre su tarjeta; sin los días, se pide ponerlos; las demás no tienen nada de esto", async () => {
    expect((await detalle(w, "Visa USD")).cuenta!.nombre).toBe("Visa");
    expect((await detalle(w, "Oh!")).tarjeta).toEqual({ tipo: "sin_fechas", uso: null });
    expect((await detalle(w, "BCP")).tarjeta).toBeNull();
  });

  it("el ahorro: su tasa y cuándo vence", async () => {
    expect((await detalle(w, "Ahorros")).ahorro).toEqual({ trea: 0.045, vence: "2027-06-30" });
    expect((await detalle(w, "BCP")).ahorro).toBeNull();
  });

  /** Las lecturas que piden una de estas columnas fallan, como cuando la nube no la tiene. */
  const sinColumnas = (m: World, ...faltan: string[]) => {
    const { tables, calls } = m.supabase;
    const get = tables.get.bind(tables);
    tables.get = (tabla) => {
      if (faltan.some((f) => calls.at(-1)!.search.includes(f))) throw new Error("400");
      return get(tabla);
    };
  };

  it("si a la nube le falta una columna, lo demás sale", async () => {
    const m = await entrar();
    sinColumnas(m, "annual_yield_rate", "credit_limit", "panelMoneyAccountOverrides");
    expect(await detalle(m, "Ahorros")).toMatchObject({ ahorro: null, cuenta: { saldo: 200 } });
    expect((await detalle(m, "Visa")).tarjeta).toMatchObject({ tipo: "estado", uso: null });
    expect((await lista(m)).dinero).not.toBeNull();
  });

  it("sin un tipo de cambio guardado no se dice cuánto de la línea usas", async () => {
    const m = await entrar();
    m.supabase.tables.delete("exchange_rates");
    expect((await detalle(m, "Visa")).tarjeta).toMatchObject({ tipo: "estado", uso: null });
  });

  it("sin los días o sin las cuotas no se inventa lo que pagas", async () => {
    for (const columna of ["credit_card_statement_day", "installment_count"]) {
      const m = await entrar();
      sinColumnas(m, columna);
      expect(await detalle(m, "Visa"), columna).toMatchObject({ tarjeta: { tipo: "fallo" }, cuenta: { saldo: -840 } });
    }
  });

  describe("con cuotas adelantadas", () => {
    /** Cambia la compra «laptop» de la Visa: S/ 600 en 6, la primera el 5 de febrero, que es la del corte abierto. */
    const conLaptop = (o: object) => (m: World) => void Object.assign(m.supabase.tables.get("tx_items")!.find((t) => t.sync_id === id("laptop"))!, o);
    const visa = async (m: World) => {
      const { tarjeta: t, cuenta: c } = await detalle(m, "Visa");
      if (t?.tipo !== "estado") throw new Error(`tarjeta: ${t?.tipo}`);
      return { linea: t.lineas[0]!, cuotas: t.cuotas, uso: t.uso, saldo: c!.saldo };
    };
    const deCuotas = async (m: World) => (await pedir<Cuotas>(m, "/api/cuotas")).compras!.grupos.flatMap((g) => g.compras).find((c) => c.titulo === "laptop");

    it("2 de 100: pasan de «En cuotas» a «Pagas en el corte» y lo que debes no cambia", async () => {
      const m = await entrar(conLaptop({ installment_prepaid_count: 2 }));
      const v = await visa(m);
      // La nube falsa devuelve la fila entera: que la columna se pida de verdad se mira aparte.
      expect(m.supabase.calls.some((c) => c.search.includes("installment_prepaid_count"))).toBe(true);
      expect(v.linea).toMatchObject({ deuda: 840, pagado: 100, facturado: 500, proximo_corte: 40, en_cuotas: 300 });
      expect([v.saldo, v.uso?.usado]).toEqual([-840, 915]);
      expect(v.cuotas).toMatchObject([{ adelantadas: 2, estado: { tipo: "en_curso", numero: 1, quedan: 300 } }]);
    });

    it("con intereses y céntimos cuadra con la pantalla Cuotas", async () => {
      const compra = { amount: -599.9, amount_in_preferred_currency: -599.9, installment_count: 7, installment_annual_rate: "0.45000000" };
      const sin = await visa(await entrar(conLaptop(compra)));
      const m = await entrar(conLaptop({ ...compra, installment_prepaid_count: 3 }));
      const con = await visa(m);
      const enCuotas = await deCuotas(m);
      expect(enCuotas!.monto_adelantado).toBeGreaterThan(0);
      // Lo que sube «Pagas en el corte» y baja «En cuotas» es lo que Cuotas dice que ya adelantaste.
      expect(con.linea.facturado - sin.linea.facturado).toBeCloseTo(enCuotas!.monto_adelantado, 6);
      expect(sin.linea.en_cuotas - con.linea.en_cuotas).toBeCloseTo(enCuotas!.monto_adelantado, 6);
      expect(con.linea.deuda).toBe(sin.linea.deuda);
      expect(con.cuotas[0]).toMatchObject({ adelantadas: 3, monto_adelantado: enCuotas!.monto_adelantado, estado: enCuotas!.estado });
    });

    it("adelantadas todas las que quedaban, no queda nada «En cuotas»", async () => {
      expect((await visa(await entrar(conLaptop({ installment_prepaid_count: 5 })))).linea).toMatchObject({ deuda: 840, facturado: 800, proximo_corte: 40, en_cuotas: 0 });
      const liquidada = await visa(await entrar(conLaptop({ installment_prepaid_count: 6 })));
      expect(liquidada.linea).toMatchObject({ deuda: 840, facturado: 800, en_cuotas: 0 });
      expect(liquidada.cuotas).toEqual([]);
    });

    it("si la nube aún no tiene la columna, sale como sin adelanto y no falla", async () => {
      const m = await entrar();
      m.supabase.deniedColumns.set("tx_items", new Set(["installment_prepaid_count"]));
      expect((await visa(m)).linea).toMatchObject({ deuda: 840, facturado: 300, proximo_corte: 40, en_cuotas: 500 });
    });

    it("si esa lectura se corta por otra cosa, lo dice en vez de dar la cifra sin el adelanto", async () => {
      const m = await entrar(conLaptop({ installment_prepaid_count: 2 }));
      sinColumnas(m, "installment_prepaid_count");
      expect((await detalle(m, "Visa")).tarjeta).toEqual({ tipo: "fallo" });
    });
  });

  it("una que no existe, una consulta mal escrita y «solo Grupos»", async () => {
    expect(await detalle(w, "no está")).toMatchObject({ cuenta: null, miembros: [] });
    for (const q of ["id=x", `id=${id("BCP")}&periodo=ayer`, ""]) expect((await w.browser.request(`/api/cuentas/detalle?${q}`)).status, q).toBe(400);
    const g = await world();
    await g.socialLogin(g.supabase.addUser({ email: "grupos@yala.test", kind: "groups_only" }));
    for (const r of ["/api/cuentas", `/api/cuentas/detalle?id=${id("BCP")}`]) expect((await g.browser.request(r)).status).toBe(409);
  });

  it("no lee nada de otra persona", async () => {
    const m = await entrar();
    await m.socialLogin(m.supabase.addUser({ email: "luis@yala.test" }));
    expect((await lista(m)).cuentas).toEqual([]);
    expect((await detalle(m, "BCP")).cuenta).toBeNull();
  });
});
