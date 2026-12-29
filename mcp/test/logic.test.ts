import { describe, expect, it } from "vitest";
import { computeBalances, sumsInBalance, type BalanceTx } from "../src/logic/balances";
import { addDays } from "../src/logic/dates";
import { linesByHead, lineNode, resolveLines, spendingAccountIds } from "../src/logic/accountLines";
import { budgetStatuses } from "../src/logic/budgets";
import { buildRateBook, convertOn, resolveRates } from "../src/logic/fx";
import { buildGroupAdjustment, isCollectedLeg } from "../src/logic/groups";
import { buildLookup } from "../src/logic/lookup";
import { canonicalMerchant } from "../src/logic/merchant";
import { listRecurring, monthlyMultiplier } from "../src/logic/recurring";
import { summarize, txKindOf } from "../src/logic/summary";
import { resolvePeriod } from "../src/logic/dates";
import { account, budget, category, scheduled, subcategory, tag, tx, uuid } from "./fixtures";

const RATES = buildRateBook([
  { date_key: "2026-09-01", base: "USD", rates: { USD: "1", PEN: "3.50", EUR: "0.90" } },
  { date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "3.40", EUR: "0.85" } },
]);
/** «Hoy» en UTC para las tasas: el día de la última fila, así la tasa de hoy es exacta. */
const TODAY_UTC = "2026-09-09";

describe("divisas (port de CurrencyConverter.resolveRates)", () => {
  it("con la fila del día convierte exacto, pasando por USD", () => {
    expect(convertOn(34, "PEN", "USD", "2026-09-09", RATES)).toEqual({ value: 10, quality: "exact" });
    expect(convertOn(-10, "USD", "PEN", "2026-09-09", RATES)?.value).toBeCloseTo(-34);
    expect(convertOn(8.5, "EUR", "PEN", "2026-09-09", RATES)?.value).toBeCloseTo(34);
    expect(convertOn(5, "pen", "PEN", "2020-01-01", RATES)).toEqual({ value: 5, quality: "exact" });
  });

  it("sin fila ese día usa la anterior más reciente, nunca una posterior", () => {
    expect(convertOn(35, "PEN", "USD", "2026-09-05", RATES)).toEqual({ value: 10, quality: "carried" });
    expect(convertOn(34, "PEN", "USD", "2026-09-26", RATES)).toEqual({ value: 10, quality: "carried" });
  });

  it("antes de la primera fila, o una divisa que ninguna fila trae, sale de la tabla estática", () => {
    expect(convertOn(3.72, "PEN", "USD", "2026-08-01", RATES)).toEqual({ value: 1, quality: "static" });
    expect(convertOn(150, "JPY", "USD", "2026-09-09", RATES)).toEqual({ value: 1, quality: "static" });
  });

  it("una divisa que la app no conoce no se convierte", () => {
    expect(convertOn(5, "XXX", "PEN", "2026-09-09", RATES)).toBeNull();
  });

  it("la ventana hacia atrás es de 30 filas, como la app", () => {
    const rows = [{ date_key: "2026-01-01", base: "USD", rates: { USD: 1, PEN: 3.3, EUR: 0.8 } }];
    for (let d = 1; d <= 30; d++) rows.push({ date_key: `2026-02-${String(d).padStart(2, "0")}`, base: "USD", rates: { USD: 1, PEN: 3.6 } as never });
    const book = buildRateBook(rows);
    // EUR solo está en una fila 31 filas atrás: la app ya no llega y usa la tabla estática.
    expect(resolveRates(book, "2026-03-01", ["EUR", "USD"]).quality).toBe("static");
    expect(resolveRates(book, "2026-02-30", ["EUR", "USD"]).quality).toBe("carried");
  });

  it("la ventana cuenta FILAS: con dos filas por día solo llega a 15 días atrás", () => {
    const rows: { date_key: string; base: string; rates: Record<string, number> }[] = [
      { date_key: "2026-01-10", base: "USD", rates: { USD: 1, JPY: 100 } },
    ];
    for (let d = 1; d <= 20; d++) {
      const key = `2026-02-${String(d).padStart(2, "0")}`;
      rows.push({ date_key: key, base: "USD", rates: { USD: 1, PEN: 3.5 } }, { date_key: key, base: "USD", rates: { USD: 1, PEN: 3.5 } });
    }
    const book = buildRateBook(rows);
    // La app no alcanza la fila del 10-ene (40 filas atrás) y usa la tabla estática: JPY = 150.
    expect(convertOn(10_000, "JPY", "PEN", "2026-02-21", book)).toEqual({ value: (10_000 / 150) * 3.5, quality: "static" });
  });

  it("una tasa se lee como la app: número o texto numérico exacto, y la clave tal cual", () => {
    const book = buildRateBook([
      { date_key: "2026-09-09", base: "USD", rates: { USD: 1, PEN: " 3.4", eur: "0.9", JPY: true as never, GBP: "0.75" } },
    ]);
    const day = book.byDay.get("2026-09-09");
    expect(day?.has("PEN")).toBe(false);
    expect(day?.has("EUR")).toBe(false);
    expect(day?.has("JPY")).toBe(false);
    expect(day?.get("GBP")).toBe(0.75);
  });

  it("varias filas del mismo día se funden: por divisa gana la de timestamp más reciente", () => {
    const book = buildRateBook([
      { sync_id: "b", date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "3.40", EUR: "0.85" }, timestamp: "2026-09-09T10:00:00Z" },
      { sync_id: "a", date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "3.80" }, timestamp: "2026-09-09T12:00:00Z" },
      { sync_id: "c", date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "9.99", GBP: "0.7" }, timestamp: null },
    ]);
    const day = book.byDay.get("2026-09-09");
    expect(day?.get("PEN")).toBe(3.8);
    expect(day?.get("EUR")).toBe(0.85);
    expect(day?.get("GBP")).toBe(0.7);
  });
});

describe("comercio canónico (port de MerchantCanonicalizer)", () => {
  it("quita prefijos de pasarela, símbolos y espacios de más, y conserva la Ñ", () => {
    expect(canonicalMerchant("DP*Starbucks Coffee #123")).toBe("STARBUCKS COFFEE 123");
    expect(canonicalMerchant("  Panadería   Ñuñoa ")).toBe("PANADERÍA ÑUÑOA");
    expect(canonicalMerchant("***")).toBeNull();
    expect(canonicalMerchant(null)).toBeNull();
  });
});

describe("saldos", () => {
  const pen = uuid(1001);
  const usd = uuid(1002);
  const archived = uuid(1003);
  const excluded = uuid(1004);
  const accounts = [
    account({ sync_id: pen, name: "BCP", currency_code: "PEN" }),
    account({ sync_id: usd, name: "Ahorro USD", currency_code: "USD" }),
    account({ sync_id: archived, name: "Vieja", is_archived: true }),
    account({ sync_id: excluded, name: "Préstamo", exclude_from_statistics: true }),
  ];
  const past = { date: "2026-09-01T12:00:00Z", local_day: "2026-09-01" };
  const txs: BalanceTx[] = [
    { account_ref: pen, amount: 1000, currency_code: "PEN", ...past }, // saldo inicial
    { account_ref: pen, amount: -150.5, currency_code: "PEN", ...past },
    { account_ref: usd, amount: 100, currency_code: "USD", ...past },
    { account_ref: archived, amount: 50, currency_code: "PEN", ...past },
    { account_ref: excluded, amount: -999, currency_code: "PEN", ...past },
    { account_ref: pen, amount: null, currency_code: "PEN", ...past }, // fila a medias: no cuenta
  ];
  /** Hoy = el día de TODAY_UTC, en UTC. */
  const cut = { today: TODAY_UTC, tz: "UTC" };

  it("el saldo de cada cuenta es la suma de sus movimientos en su divisa", () => {
    const r = computeBalances(accounts, txs, "PEN", RATES, { incluirArchivadas: true, todayUtc: TODAY_UTC, ...cut });
    const byName = Object.fromEntries(r.cuentas.map((c) => [c.nombre, c.saldo]));
    expect(byName).toEqual({ BCP: 849.5, "Ahorro USD": 100, Vieja: 50, Préstamo: -999 });
  });

  it("el total deja fuera las excluidas y las archivadas, y convierte cada divisa con la tasa de hoy", () => {
    // Archivar saca del saldo y conserva el historial (decisión 6 de 2.3, como `Account.sumsInBalance` de la app):
    // «Vieja» ni se lista sin pedirla ni suma.
    const r = computeBalances(accounts, txs, "PEN", RATES, { incluirArchivadas: false, todayUtc: TODAY_UTC, ...cut });
    expect(r.total.importe).toBeCloseTo(849.5 + 340);
    expect(r.total.aproximado).toBe(false);
    // Sin fila de hoy se usa la última anterior, y eso es «≈», igual que en la app.
    expect(computeBalances(accounts, txs, "PEN", RATES, { incluirArchivadas: false, todayUtc: "2026-09-26", ...cut }).total.aproximado).toBe(true);
    expect(r.cuentas.map((c) => c.nombre)).not.toContain("Vieja");
  });

  it("la cuenta sistema de Grupos que archiva la app sigue sumando, como `Account.sumsInBalance` de la app", () => {
    // Decisión 6 de 2.3: archivar saca del saldo solo lo que archiva la persona. La cuenta sistema de Grupos archivada
    // la archivó la app al fundir duplicadas tras una carrera entre dispositivos: su saldo sigue en el total.
    const duplicated = uuid(1005);
    const withSystem = [
      ...accounts,
      account({ sync_id: duplicated, name: "Grupos (duplicada)", is_archived: true, is_system_account: true }),
    ];
    const r = computeBalances(
      withSystem,
      [...txs, { account_ref: duplicated, amount: 300, currency_code: "PEN", ...past }],
      "PEN",
      RATES,
      { incluirArchivadas: false, todayUtc: TODAY_UTC, ...cut },
    );
    expect(r.total.importe).toBeCloseTo(849.5 + 340 + 300);
    // La regla entera, las cuatro combinaciones de los dos flags y la de la cuenta sistema.
    const row = (exclude_from_statistics: boolean, is_archived: boolean, is_system_account = false) => ({
      exclude_from_statistics,
      is_archived,
      is_system_account,
    });
    expect(sumsInBalance(row(false, false))).toBe(true);
    expect(sumsInBalance(row(true, false))).toBe(false);
    expect(sumsInBalance(row(false, true))).toBe(false);
    expect(sumsInBalance(row(true, true))).toBe(false);
    expect(sumsInBalance(row(false, true, true))).toBe(true);
    expect(sumsInBalance(row(true, true, true))).toBe(false);
  });

  it("una divisa con tasa de otro día que no pesa no marca el total, como el panorama de la app", () => {
    // Decisión B del 2026-10-12: el mismo umbral del 5 % que la app. 340 PEN dudosos sobre ~101.239 no marcan.
    const r = computeBalances(accounts, [...txs, { account_ref: pen, amount: 100000, currency_code: "PEN", ...past }], "PEN", RATES, {
      incluirArchivadas: false,
      todayUtc: "2026-09-26",
      ...cut,
    });
    expect(r.total.aproximado).toBe(false);
  });

  it("una divisa que la app no conoce no se suma y se declara", () => {
    const r = computeBalances(accounts, [...txs, { account_ref: pen, amount: 7, currency_code: "XXX", ...past }], "PEN", RATES, {
      incluirArchivadas: false,
      todayUtc: TODAY_UTC,
      ...cut,
    });
    expect(r.total.sin_convertir).toEqual([{ divisa: "XXX", importe: 7 }]);
  });

  describe("el corte de hoy (LiveBalanceCalculator.TodayCutoff, decisión A del 2026-10-18)", () => {
    // El ejemplo del ticket: 1.000 hoy y −200 mañana. La app dice 1.000; el conector decía 800.
    const today = TODAY_UTC;
    const tomorrow = addDays(TODAY_UTC, 1);
    const one = [account({ sync_id: pen, name: "BCP", currency_code: "PEN" })];
    const rows = (extra: BalanceTx[]): BalanceTx[] => [
      { account_ref: pen, amount: 1000, currency_code: "PEN", date: `${today}T12:00:00Z`, local_day: today },
      ...extra,
    ];
    const run = (t: BalanceTx[], tz = "UTC", day = today) =>
      computeBalances(one, t, "PEN", RATES, { incluirArchivadas: true, todayUtc: TODAY_UTC, today: day, tz });

    it("lo fechado mañana no está en el total ni en el saldo de la cuenta, y se cuenta aparte", () => {
      const r = run(rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: `${tomorrow}T12:00:00Z`, local_day: tomorrow }]));
      expect(r.total.importe).toBe(1000);
      expect(r.cuentas[0]!.saldo).toBe(1000);
      expect(r.cuentas[0]!.movimientos).toBe(1);
      expect(r.futuros_excluidos).toBe(1);
    });

    it("lo de hoy sí cuenta, hasta el último minuto del día", () => {
      const r = run(rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: `${today}T23:59:59Z`, local_day: today }]));
      expect(r.total.importe).toBe(800);
      expect(r.futuros_excluidos).toBe(0);
    });

    it("manda el instante en la zona de hoy, no el local_day de cuando se apuntó (como la app)", () => {
      // Apuntado en Madrid para «mañana» (local_day = mañana), pero el instante, 23:00 UTC de hoy, ya pasó en Lima.
      const t = rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: `${today}T23:00:00Z`, local_day: tomorrow }]);
      expect(run(t, "America/Lima").total.importe).toBe(800);
      // Sin fecha legible, manda el local_day.
      const sinFecha = rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: null, local_day: tomorrow }]);
      expect(run(sinFecha, "America/Lima").futuros_excluidos).toBe(1);
    });

    it("sin local_day, el día sale de la fecha en la zona: la misma hora es hoy en Lima y mañana en UTC", () => {
      const t = rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: `${tomorrow}T03:00:00Z`, local_day: null }]);
      expect(run(t, "America/Lima").total.importe).toBe(800);
      expect(run(t, "UTC").total.importe).toBe(1000);
    });

    it("un movimiento sin fecha legible se queda dentro: no hay con qué decir que es futuro", () => {
      const r = run(rows([{ account_ref: pen, amount: -200, currency_code: "PEN", date: null, local_day: null }]));
      expect(r.total.importe).toBe(800);
    });
  });
});

describe("resumen de periodo (port de CashFlowCalculator)", () => {
  const acc = uuid(2001);
  const excludedAcc = uuid(2002);
  const food = uuid(2101);
  const salary = uuid(2102);
  const lookup = buildLookup({
    accounts: [account({ sync_id: acc }), account({ sync_id: excludedAcc, exclude_from_statistics: true })],
    categories: [category({ sync_id: food, name: "Comida" }), category({ sync_id: salary, name: "Sueldo", is_income: true })],
  });
  const period = resolvePeriod("mes_actual", "2026-09-26");
  const ctx = { today: "2026-09-26", tz: "America/Lima", preferredCurrency: "PEN", rates: RATES, top: 5 };
  const base = { account_ref: acc, preferred_currency_code: "PEN" };

  const txs = [
    tx({ ...base, category_ref: salary, amount: 3000, amount_in_preferred_currency: 3000, note: "Planilla" }),
    tx({ ...base, category_ref: food, amount: -100, amount_in_preferred_currency: -100, note: "DP*Tambo" }),
    tx({ ...base, category_ref: food, amount: -50, amount_in_preferred_currency: -50, note: "Tambo" }),
    // Reembolso: gasto positivo, RESTA del gasto (acumulación con signo, no abs).
    tx({ ...base, category_ref: food, amount: 20, amount_in_preferred_currency: 20, note: "Devolución" }),
    // Fuera: ajuste de saldo, cuenta excluida, futuro, transferencia, fila a medias. El sin categoría (−30) CUENTA como
    // gasto por su signo desde el 2026-10-23, como en la app (`TransactionClassificationLogic`).
    tx({ ...base, category_ref: food, amount: -999, amount_in_preferred_currency: -999, balance_adjustment_type: "initial_balance" }),
    tx({ ...base, account_ref: excludedAcc, category_ref: food, amount: -999, amount_in_preferred_currency: -999 }),
    tx({ ...base, category_ref: food, date: "2026-09-28T15:00:00Z", amount: -999, amount_in_preferred_currency: -999 }),
    tx({ ...base, amount: -30 }),
    // Una pata de transferencia, como la escribe la app: con `balance_adjustment_type`.
    tx({ ...base, amount: -500, transfer_pair_id: "t1", balance_adjustment_type: "transfer" }),
    tx({ ...base, category_ref: food, amount: null }),
    // Del mes anterior, aunque `date` UTC caiga en septiembre: local_day manda.
    tx({ ...base, category_ref: food, date: "2026-09-01T02:00:00Z", local_day: "2026-08-31", amount: -999, amount_in_preferred_currency: -999 }),
    // Otra divisa guardada con otra preferida: se reconvierte con la tasa de SU día (10-sep, sin fila → la del 9) → ≈.
    tx({ ...base, category_ref: food, currency_code: "USD", amount: -10, amount_in_preferred_currency: -10, preferred_currency_code: "USD" }),
  ];

  it("clasifica por categoría, acumula con signo y aplica el filtro de elegibilidad del chat", () => {
    const r = summarize(txs, lookup, period, ctx);
    expect(r.ingresos).toBe(3000);
    expect(r.gastos).toBeCloseTo(100 + 50 - 20 + 34 + 30);
    expect(r.neto).toBeCloseTo(3000 - 194);
    expect(r.movimientos).toBe(6);
    expect(r.sin_categoria).toEqual({ movimientos: 1, importe_absoluto: 30 });
    expect(r.aproximado).toBe(true);
    expect(r.aproximado_detalle).toEqual({ ingresos: false, gastos: true, neto: false });
    // Periodo en curso: el día de hoy no cuenta en el denominador, como `DateIntervalDayCount` hasta `now`.
    expect(r.gasto_medio_diario).toBeCloseTo(194 / 25, 2);
    // Periodo cerrado: cuentan todos sus días.
    const agosto = summarize(
      [tx({ ...base, category_ref: food, date: "2026-08-10T15:00:00Z", amount: -310, amount_in_preferred_currency: -310 })],
      lookup,
      resolvePeriod("mes_pasado", "2026-09-26"),
      ctx,
    );
    expect(agosto.gasto_medio_diario).toBe(10);
  });

  it("una cuenta archivada conserva su historial aunque esté excluida, como `Account.keepsHistory` de la app", () => {
    // Decisión 6 de 2.3: archivar saca del saldo y conserva el historial. La archivada y excluida (como la dejaba
    // archivar desde el formulario hasta entonces) cuenta en el resumen; la excluida a secas, no.
    const archivedExcluded = uuid(2003);
    const withArchived = buildLookup({
      accounts: [
        account({ sync_id: acc }),
        account({ sync_id: excludedAcc, exclude_from_statistics: true }),
        account({ sync_id: archivedExcluded, is_archived: true, exclude_from_statistics: true }),
      ],
      categories: [category({ sync_id: food, name: "Comida" })],
    });
    const r = summarize(
      [
        tx({ ...base, account_ref: archivedExcluded, category_ref: food, amount: -40, amount_in_preferred_currency: -40 }),
        tx({ ...base, account_ref: excludedAcc, category_ref: food, amount: -7, amount_in_preferred_currency: -7 }),
      ],
      withArchived,
      period,
      ctx,
    );
    expect(r.gastos).toBeCloseTo(40);
    expect(r.movimientos).toBe(1);
  });

  it("una fila suelta con el importe convertido a 0 se reconvierte con la tasa de su día, con «≈»", () => {
    // Ticket `resolved-amount-trusts-a-zero-converted-amount`: el 0 guardado es una conversión que no se escribió.
    // 10 USD con la tasa del 9-sep (sin fila del 10) = 34 PEN, arrastrada ⇒ «≈». Con el bug: 0 y sin marca.
    const sinConvertir = tx({ ...base, category_ref: food, currency_code: "USD", amount: -10, amount_in_preferred_currency: 0 });
    const r = summarize([sinConvertir], lookup, period, ctx);
    expect(r.gastos).toBeCloseTo(34);
    expect(r.aproximado_detalle.gastos).toBe(true);
    // Control: con el importe convertido escrito, manda lo guardado.
    const convertida = tx({ ...base, category_ref: food, currency_code: "USD", amount: -10, amount_in_preferred_currency: -37 });
    expect(summarize([convertida], lookup, period, ctx).gastos).toBeCloseTo(37);
    // Y el «sin categoría», que porta el importe del chat (`chatAmount`), tampoco cuenta 0.
    const sinCategoria = tx({ ...base, currency_code: "USD", amount: -10, amount_in_preferred_currency: 0 });
    expect(summarize([sinCategoria], lookup, period, ctx).sin_categoria.importe_absoluto).toBeCloseTo(34);
  });

  it("agrupa comercios por nota canónica y ordena el top por gasto", () => {
    const r = summarize(txs, lookup, period, ctx);
    expect(r.top_comercios_gasto[0]).toEqual({ comercio: "TAMBO", importe: 150, movimientos: 2 });
    expect(r.top_categorias_gasto[0]?.categoria).toBe("Comida");
  });

  it("un gasto de grupo que pagaste tú cuenta por tu parte, y su pata de préstamo no es ingreso", () => {
    const groupsAcc = uuid(2003);
    const loanCat = uuid(2103);
    const lk = buildLookup({
      accounts: [account({ sync_id: acc }), account({ sync_id: groupsAcc, name: "Grupos", is_system_account: true })],
      categories: [category({ sync_id: food, name: "Comida" }), category({ sync_id: loanCat, name: "Cobros de grupos", is_income: true })],
    });
    const legs = [
      tx({ ...base, category_ref: food, amount: -300, amount_in_preferred_currency: -300, split_expense_id: "s1" }),
      tx({ ...base, account_ref: groupsAcc, category_ref: loanCat, amount: 200, amount_in_preferred_currency: 200, split_expense_id: "s1" }),
    ];
    const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
    const r = summarize(legs, lk, period, { ...ctx, groups });
    expect(r.gastos).toBe(100);
    expect(r.ingresos).toBe(0);
    expect(r.avisos.join(" ")).not.toMatch(/grupo|tasa/);
  });

  describe("Grupos B: tu parte en líneas", () => {
    const groupsAcc = uuid(2201);
    const sip = uuid(2202);
    const loanCat = uuid(2211);
    const comisiones = uuid(2212);
    const super_ = uuid(2213);
    const hogar = uuid(2214);
    const transferOut = uuid(2215);
    const transferIn = uuid(2216);
    const lk = buildLookup({
      accounts: [
        account({ sync_id: acc }),
        account({ sync_id: sip, name: "Sip" }),
        account({ sync_id: groupsAcc, name: "Grupos", is_system_account: true }),
      ],
      categories: [
        category({ sync_id: loanCat, name: "Cobros de grupos", is_income: true }),
        category({ sync_id: comisiones, name: "Comisiones" }),
        category({ sync_id: super_, name: "Supermercado" }),
        category({ sync_id: hogar, name: "Hogar" }),
        category({ sync_id: transferOut, name: "Otros" }),
        category({ sync_id: transferIn, name: "Ingresos", is_income: true }),
      ],
    });
    const t = "transfer";

    it("caso Pía (pagó otro: 500 de recarga a Sip + 10 de comisión): 10 de Comisiones y nada de la recarga", () => {
      const legs = [
        // La pata conservada es la línea de gasto (la ancla); la recarga sale de «Grupos» y entra en Sip sin puntero.
        tx({ ...base, account_ref: groupsAcc, category_ref: comisiones, amount: -10, amount_in_preferred_currency: -10, split_expense_id: "p1" }),
        tx({ ...base, account_ref: groupsAcc, category_ref: transferOut, amount: -500, amount_in_preferred_currency: -500, split_expense_id: "p1", balance_adjustment_type: t, transfer_pair_id: "L1" }),
        tx({ ...base, account_ref: sip, category_ref: transferIn, amount: 500, amount_in_preferred_currency: 500, balance_adjustment_type: t, transfer_pair_id: "L1" }),
      ];
      const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
      const r = summarize(legs, lk, period, { ...ctx, groups });
      expect(r.gastos).toBe(10);
      expect(r.ingresos).toBe(0);
      expect(r.top_categorias_gasto).toEqual([expect.objectContaining({ categoria: "Comisiones", importe: 10 })]);
    });

    it("caso súper (pagaste 200 con BCP, tu parte 100 = Supermercado 80 + Hogar 20): 80 + 20", () => {
      const legs = [
        tx({ ...base, category_ref: super_, amount: -200, amount_in_preferred_currency: -200, split_expense_id: "s9" }),
        // Préstamo = lo que te deben (100) + las líneas derivadas apuntadas en «Grupos» (20).
        tx({ ...base, account_ref: groupsAcc, category_ref: loanCat, amount: 120, amount_in_preferred_currency: 120, split_expense_id: "s9" }),
        tx({ ...base, account_ref: groupsAcc, category_ref: hogar, amount: -20, amount_in_preferred_currency: -20, split_expense_id: "s9" }),
      ];
      const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
      const r = summarize(legs, lk, period, { ...ctx, groups });
      expect(r.gastos).toBe(100);
      expect(r.ingresos).toBe(0);
      const porCategoria = Object.fromEntries(r.top_categorias_gasto.map((c) => [c.categoria, c.importe]));
      expect(porCategoria).toEqual({ Supermercado: 80, Hogar: 20 });
    });

    it("una pata de transferencia con puntero no se toma por la real: el préstamo se netea contra el gasto", () => {
      // Si la entrada de una recarga llegara con `split_expense_id` (un aparato que no siguiera D4), «la real» por orden
      // sería ella y el préstamo se netearía contra la recarga: el gasto saldría entero.
      const legs = [
        tx({ ...base, account_ref: sip, category_ref: transferIn, amount: 20, amount_in_preferred_currency: 20, split_expense_id: "s8", balance_adjustment_type: t, transfer_pair_id: "L2" }),
        tx({ ...base, category_ref: super_, amount: -200, amount_in_preferred_currency: -200, split_expense_id: "s8" }),
        tx({ ...base, account_ref: groupsAcc, category_ref: loanCat, amount: 120, amount_in_preferred_currency: 120, split_expense_id: "s8" }),
        tx({ ...base, account_ref: groupsAcc, category_ref: transferOut, amount: -20, amount_in_preferred_currency: -20, split_expense_id: "s8", balance_adjustment_type: t, transfer_pair_id: "L2" }),
      ];
      const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
      const r = summarize(legs, lk, period, { ...ctx, groups });
      expect(r.gastos).toBe(80);
      expect(r.ingresos).toBe(0);
    });
  });

  describe("Grupos B: ventas por cobrar (cards 8-11)", () => {
    const groupsAcc = uuid(2301);
    const ventas = uuid(2311);
    const ropa = uuid(2312);
    const lk = buildLookup({
      accounts: [account({ sync_id: acc }), account({ sync_id: groupsAcc, name: "Grupos", is_system_account: true })],
      categories: [category({ sync_id: ventas, name: "Ventas", is_income: true }), category({ sync_id: ropa, name: "Ropa" })],
    });
    const g = { ...base, account_ref: groupsAcc };
    /** La marca de una pata cobrada, como la escribe la app (`encodeCollectedMarker`, claves ordenadas). */
    const cobrada = (eventId: string) => JSON.stringify({ k: "c", of: eventId, v: 1 });
    const pago = "8B5B7E0B-0D35-4C8E-9C1E-7C3A52B0A001";
    const agosto = resolvePeriod("mes_pasado", "2026-09-26");

    it("lo por cobrar no es ingreso; lo cobrado sí, en el mes del pago", () => {
      // Venta de 120 del 25-ago; Ana pagó 50 el 8-sep. Quedan 70 por cobrar (fechados en la venta) y 50 cobrados.
      const legs = [
        tx({ ...g, category_ref: ventas, date: "2026-08-25T15:00:00Z", amount: 70, amount_in_preferred_currency: 70, split_expense_id: "v1", balance_adjustment_type: "receivable" }),
        tx({ ...g, category_ref: ventas, date: "2026-09-08T15:00:00Z", amount: 50, amount_in_preferred_currency: 50, split_expense_id: "v1", split_lines_raw: cobrada(pago) }),
      ];
      const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
      expect(summarize(legs, lk, period, { ...ctx, groups }).ingresos).toBe(50);
      expect(summarize(legs, lk, agosto, { ...ctx, groups }).ingresos).toBe(0);
    });

    it("antes del pago, la venta entera por cobrar no suma ingreso (control: sin su tipo, sí)", () => {
      const porCobrar = tx({ ...g, category_ref: ventas, amount: 120, amount_in_preferred_currency: 120, split_expense_id: "v2", balance_adjustment_type: "receivable" });
      expect(summarize([porCobrar], lk, period, ctx).ingresos).toBe(0);
      const sinTipo = { ...porCobrar, balance_adjustment_type: null };
      expect(summarize([sinTipo], lk, period, ctx).ingresos).toBe(120);
    });

    it("lo cobrado no se netea contra una pata real del mismo gasto", () => {
      // Un aparato que aún no repasó una venta que pasó a ser gasto: la pata real (−120) y lo cobrado (+50) conviven.
      // Tomado por préstamo, lo cobrado se suprimiría y la real saldría por 70.
      const legs = [
        tx({ ...base, category_ref: ropa, amount: -120, amount_in_preferred_currency: -120, split_expense_id: "v3" }),
        tx({ ...g, category_ref: ventas, amount: 50, amount_in_preferred_currency: 50, split_expense_id: "v3", split_lines_raw: cobrada(pago) }),
      ];
      const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
      const r = summarize(legs, lk, period, { ...ctx, groups });
      expect(r.gastos).toBe(120);
      expect(r.ingresos).toBe(50);
      expect(groups.isSuppressed(legs[1]!)).toBe(false);
    });

    it("solo la marca de una pata cobrada cuenta como tal", () => {
      expect(isCollectedLeg(cobrada(pago))).toBe(true);
      // La marca de una línea de tu parte (sin `k`), una receta, una versión posterior o texto roto: no.
      expect(isCollectedLeg(JSON.stringify({ of: pago, v: 1 }))).toBe(false);
      expect(isCollectedLeg(JSON.stringify({ l: [], v: 1 }))).toBe(false);
      expect(isCollectedLeg(JSON.stringify({ k: "c", of: pago, v: 2 }))).toBe(false);
      expect(isCollectedLeg("{roto")).toBe(false);
      // Un `of` que no es un UUID no es una marca (la app lo lee ilegible); un `l` nulo es como ausente.
      expect(isCollectedLeg(JSON.stringify({ k: "c", of: "no-es-un-uuid", v: 1 }))).toBe(false);
      expect(isCollectedLeg(JSON.stringify({ k: "c", l: null, of: pago, v: 1 }))).toBe(true);
      expect(isCollectedLeg(null)).toBe(false);
    });
  });

  it("sin categoría también cuenta tu parte, y una pata de préstamo suprimida no entra aunque su categoría no resuelva", () => {
    const groupsAcc = uuid(2004);
    const lk = buildLookup({ accounts: [account({ sync_id: acc }), account({ sync_id: groupsAcc, is_system_account: true })] });
    const legs = [
      // La app deja sin categoría la pata real cuando falla el auto-match de subcategoría.
      tx({ ...base, amount: -300, amount_in_preferred_currency: -300, split_expense_id: "s2" }),
      tx({ ...base, account_ref: groupsAcc, category_ref: uuid(2999), amount: 200, amount_in_preferred_currency: 200, split_expense_id: "s2" }),
    ];
    const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
    const r = summarize(legs, lk, period, { ...ctx, groups });
    expect(r.sin_categoria).toEqual({ movimientos: 1, importe_absoluto: 100 });
  });

  it("sin categoría: tu parte guardada con otra divisa principal se reconvierte, como en la app", () => {
    const groupsAcc = uuid(2005);
    const lk = buildLookup({ accounts: [account({ sync_id: acc }), account({ sync_id: groupsAcc, is_system_account: true })] });
    // Las dos patas se guardaron cuando la principal era USD y no se recalcularon: tu parte (100 USD) vale
    // 100 × 3,40 = 340 PEN, no 100.
    const usd = { currency_code: "USD", preferred_currency_code: "USD" };
    const legs = [
      tx({ ...base, ...usd, amount: -300, amount_in_preferred_currency: -300, split_expense_id: "s3" }),
      tx({ ...base, ...usd, account_ref: groupsAcc, category_ref: uuid(2998), amount: 200, amount_in_preferred_currency: 200, split_expense_id: "s3" }),
    ];
    const groups = buildGroupAdjustment(legs, lk.accounts, lk.subcategories);
    const r = summarize(legs, lk, period, { ...ctx, groups });
    expect(r.sin_categoria.movimientos).toBe(1);
    expect(r.sin_categoria.importe_absoluto).toBeCloseTo(340);
  });

  it("un gasto de grupo con la pata de préstamo sin convertir cuenta tu parte, no el grupo entero", () => {
    const groupsAcc = uuid(2006);
    const loanCat = uuid(2104);
    const lk = buildLookup({
      accounts: [account({ sync_id: acc }), account({ sync_id: groupsAcc, name: "Grupos", is_system_account: true })],
      categories: [category({ sync_id: food, name: "Comida" }), category({ sync_id: loanCat, name: "Cobros de grupos", is_income: true })],
    });
    // 100 USD del 9-sep (fila exacta, 3,40): tu parte son 10 USD = 34 PEN. La pata de préstamo llegó con su importe
    // convertido a 0 y, sumándolo tal cual, salían los 340 del grupo entero.
    const usd = { currency_code: "USD", date: "2026-09-09T15:00:00Z" };
    const legs = [
      tx({ ...base, ...usd, category_ref: food, amount: -100, amount_in_preferred_currency: -340, split_expense_id: "s4" }),
      tx({ ...base, ...usd, account_ref: groupsAcc, category_ref: loanCat, amount: 90, amount_in_preferred_currency: 0, split_expense_id: "s4" }),
    ];
    const exacta = summarize(legs, lk, period, { ...ctx, groups: buildGroupAdjustment(legs, lk.accounts, lk.subcategories, RATES) });
    expect(exacta.gastos).toBeCloseTo(34);
    expect(exacta.aproximado_detalle.gastos).toBe(false);
    // Sin fila ese día (10-sep → la del 9): la misma cifra, con «≈».
    const arrastrada = legs.map((l) => ({ ...l, date: "2026-09-10T15:00:00Z" }));
    const r = summarize(arrastrada, lk, period, {
      ...ctx,
      groups: buildGroupAdjustment(arrastrada, lk.accounts, lk.subcategories, RATES),
    });
    expect(r.gastos).toBeCloseTo(34);
    expect(r.aproximado_detalle.gastos).toBe(true);
  });
});

describe("tipo de buscar_movimientos (TransactionClassificationLogic)", () => {
  const row = (amount: number, bat: string | null = null, pair: string | null = null) => ({
    amount,
    balance_adjustment_type: bat,
    transfer_pair_id: pair,
  });
  const gasto = { is_income: false };
  const ingreso = { is_income: true };

  it("sin categoría decide el signo, y el cero es ingreso", () => {
    expect(txKindOf(row(-40), null)).toBe("gasto");
    expect(txKindOf(row(70), null)).toBe("ingreso");
    expect(txKindOf(row(0), null)).toBe("ingreso");
  });

  it("con categoría manda la categoría, también con el signo contrario", () => {
    expect(txKindOf(row(20), gasto)).toBe("gasto");
    expect(txKindOf(row(-20), ingreso)).toBe("ingreso");
  });

  it("una pata de transferencia es transferencia; otro ajuste de saldo, ajuste", () => {
    expect(txKindOf(row(-100, "transfer", "T"), null)).toBe("transferencia");
    expect(txKindOf(row(-100, null, "T"), null)).toBe("transferencia");
    expect(txKindOf(row(500, "initial_balance"), null)).toBe("ajuste_de_saldo");
  });
});

describe("presupuestos (port de BudgetsViewModel.calculateSpending)", () => {
  const acc1 = uuid(3001);
  const acc2 = uuid(3002);
  const food = uuid(3101);
  const salary = uuid(3102);
  const super_ = uuid(3201);
  const cinema = uuid(3202);
  const trip = uuid(3301);
  const lookup = buildLookup({
    accounts: [account({ sync_id: acc1 }), account({ sync_id: acc2 })],
    categories: [category({ sync_id: food, name: "Comida" }), category({ sync_id: salary, is_income: true })],
    subcategories: [
      subcategory({ sync_id: super_, category_ref: food, nature_raw_value: "esencial" }),
      subcategory({ sync_id: cinema, category_ref: food, nature_raw_value: "opcional" }),
    ],
    tags: [tag({ sync_id: trip, name: "viaje" })],
  });
  const ctx = { today: "2026-09-26", todayUtc: TODAY_UTC, tz: "America/Lima", rates: RATES, firstWeekday: 2 as const, soloActivos: true };
  const e = (p: Parameters<typeof tx>[0]) => tx({ account_ref: acc1, category_ref: food, subcategory_ref: super_, ...p });

  const txs = [
    e({ amount: -40 }),
    e({ amount: -60, subcategory_ref: cinema }),
    e({ amount: -25, account_ref: acc2, tag_refs: [trip] }),
    e({ amount: -10, split_expense_id: "g1" }),
    e({ amount: 500, category_ref: salary }), // ingreso: nunca cuenta
    e({ amount: -999, date: "2026-08-31T15:00:00Z" }), // mes anterior
    e({ amount: -999, date: "2026-10-01T05:00:00Z" }), // 1 de octubre en Lima: ni futuro ni de septiembre
    e({ amount: -10, currency_code: "USD" }), // 34 PEN con la tasa de hoy
  ];

  it("sin filtros suma el valor absoluto de todos los gastos del periodo", () => {
    const r = budgetStatuses([budget({ sync_id: uuid(), limit_amount: 200 })], txs, lookup, ctx);
    const b = r.presupuestos[0]!;
    expect(b.gastado).toBeCloseTo(40 + 60 + 25 + 10 + 34);
    expect(b.periodo).toEqual({ tipo: "mensual", desde: "2026-09-01", hasta: "2026-09-30" });
    // Contando hoy, como la app.
    expect(b.dias_restantes).toBe(5);
    expect(b.estado).toBe("en_riesgo");
    // La tasa salió de la fila de hoy: exacta.
    expect(b.aproximado).toBe(false);
  });

  it("una tasa que falta en la fila de hoy se toma de la anterior y marca aproximado", () => {
    const rates = buildRateBook([
      { date_key: "2026-09-09", base: "USD", rates: { USD: "1", PEN: "3.40" } },
      { date_key: "2026-09-01", base: "USD", rates: { USD: "1", PEN: "3.50", EUR: "0.85" } },
    ]);
    const r = budgetStatuses(
      [budget({ sync_id: uuid(3450) })],
      [e({ amount: -8.5, currency_code: "EUR" })],
      lookup,
      { ...ctx, rates },
    ).presupuestos[0]!;
    expect(r.gastado).toBeCloseTo(34);
    expect(r.aproximado).toBe(true);
  });

  it("filtra por cuenta, subcategoría, etiqueta, naturaleza y gastos compartidos", () => {
    const [byAccount, bySub, byTag, byNature, noShared] = budgetStatuses(
      [
        budget({ sync_id: uuid(3401), account_ids: [acc2] }),
        budget({ sync_id: uuid(3402), subcategory_ids: [cinema] }),
        budget({ sync_id: uuid(3403), tag_refs: [trip] }),
        budget({ sync_id: uuid(3404), natures: ["esencial"] }),
        budget({ sync_id: uuid(3405), include_shared_expenses: false }),
      ],
      txs,
      lookup,
      ctx,
    ).presupuestos.sort((a, b) => a.id.localeCompare(b.id));
    expect(byAccount?.gastado).toBe(25);
    expect(bySub?.gastado).toBe(60);
    expect(byTag?.gastado).toBe(25);
    expect(byNature?.gastado).toBeCloseTo(40 + 25 + 10 + 34);
    expect(noShared?.gastado).toBeCloseTo(40 + 60 + 25 + 34);
  });

  it("naturalezas como la app: valores no reconocidos (el inglés de staging) dejan el presupuesto en 0", () => {
    const r = budgetStatuses([budget({ sync_id: uuid(3460), natures: ["essential", "priority"] })], txs, lookup, ctx);
    expect(r.presupuestos[0]?.gastado).toBe(0);
    expect(r.avisos.join(" ")).toMatch(/naturaleza que la app no reconoce/);
  });

  it("un override de naturaleza no reconocido es «sin clasificación» y no mira la subcategoría", () => {
    const r = budgetStatuses(
      [budget({ sync_id: uuid(3470), natures: ["esencial"] }), budget({ sync_id: uuid(3471), natures: ["sin_clasificacion"] })],
      [e({ amount: -5, need_override: "essential" })],
      lookup,
      ctx,
    ).presupuestos;
    const byId = Object.fromEntries(r.map((b) => [b.id, b.gastado]));
    expect(byId[uuid(3470)]).toBe(0);
    expect(byId[uuid(3471)]).toBe(5);
  });

  it("un null del wire vale el default del modelo: activo, y categoría con is_income nulo cuenta como gasto", () => {
    const nullIncome = uuid(3480);
    const lk = buildLookup({
      accounts: [account({ sync_id: acc1 })],
      categories: [category({ sync_id: nullIncome, is_income: null })],
    });
    const r = budgetStatuses([budget({ sync_id: uuid(3481), is_active: null })], [tx({ account_ref: acc1, category_ref: nullIncome, amount: -7 })], lk, ctx);
    expect(r.presupuestos[0]).toMatchObject({ activo: true, gastado: 7 });
  });

  it("estado: excedido, sin límite e inactivo", () => {
    const r = budgetStatuses(
      [
        budget({ sync_id: uuid(3501), limit_amount: 50 }),
        budget({ sync_id: uuid(3502), limit_amount: 0 }),
        budget({ sync_id: uuid(3503), is_active: false }),
      ],
      txs,
      lookup,
      { ...ctx, soloActivos: false },
    ).presupuestos;
    const byId = Object.fromEntries(r.map((b) => [b.id, b.estado]));
    expect(byId[uuid(3501)]).toBe("excedido");
    expect(byId[uuid(3502)]).toBe("sin_limite");
    expect(byId[uuid(3503)]).toBe("inactivo");
  });

  it("semanal empieza el lunes por defecto; único usa sus fechas", () => {
    const r = budgetStatuses(
      [
        budget({ sync_id: uuid(3601), period_type: "weekly" }),
        budget({ sync_id: uuid(3602), period_type: "unique", start_date: "2026-09-05T05:00:00Z", end_date: "2026-09-20T05:00:00Z" }),
      ],
      txs,
      lookup,
      ctx,
    ).presupuestos;
    const byId = Object.fromEntries(r.map((b) => [b.id, b.periodo]));
    expect(byId[uuid(3601)]).toEqual({ tipo: "semanal", desde: "2026-09-21", hasta: "2026-09-27" });
    expect(byId[uuid(3602)]).toEqual({ tipo: "unico", desde: "2026-09-05", hasta: "2026-09-20" });
  });
});

describe("recurrentes (port de monthlyMultiplier y monthlyTotal)", () => {
  it("equivalente mensual por frecuencia", () => {
    expect(monthlyMultiplier({ is_recurring: true, recurrence_type: "daily", recurrence_interval: 1 })).toBe(30);
    expect(monthlyMultiplier({ is_recurring: true, recurrence_type: "weekly", recurrence_interval: 2 })).toBeCloseTo(2.165);
    expect(monthlyMultiplier({ is_recurring: true, recurrence_type: "monthly", recurrence_interval: 3 })).toBeCloseTo(1 / 3);
    expect(monthlyMultiplier({ is_recurring: true, recurrence_type: "yearly", recurrence_interval: 1 })).toBeCloseTo(1 / 12);
    expect(monthlyMultiplier({ is_recurring: false, recurrence_type: "yearly", recurrence_interval: 1 })).toBe(1);
  });

  it("totales solo de gastos activos, y marca lo que conviene revisar sin decir «sin usar»", () => {
    const netflix = uuid(4001);
    const gym = uuid(4002);
    const rent = uuid(4003);
    const salary = uuid(4004);
    const old = uuid(4005);
    const lastLinked = new Map([
      [netflix, "2026-09-05"],
      [gym, "2026-06-01"],
    ]);
    const r = listRecurring(
      [
        scheduled({ sync_id: netflix, name: "Netflix", amount: -44.9, payment_category: "subscription" }),
        scheduled({ sync_id: gym, name: "Gimnasio", amount: 120, payment_category: "subscription", next_due_date: "2026-09-01T12:00:00Z" }),
        scheduled({ sync_id: rent, name: "Alquiler", amount: 1500, payment_category: "recurring", currency_code: "PEN" }),
        scheduled({ sync_id: salary, name: "Sueldo", amount: 5000, transaction_type: "income", payment_category: "recurring" }),
        scheduled({ sync_id: old, name: "Antiguo", amount: 10, is_active: false }),
      ],
      lastLinked,
      { subcategories: new Map(), categories: new Map() },
      { today: "2026-09-26", todayUtc: TODAY_UTC, tz: "America/Lima", preferredCurrency: "PEN", rates: RATES, soloActivos: true },
    );
    expect(r.pagos.map((p) => p.nombre)).not.toContain("Antiguo");
    expect(r.totales_gasto.suscripciones_mensual).toBeCloseTo(164.9);
    expect(r.totales_gasto.recurrentes_mensual).toBe(1500);
    expect(r.totales_gasto.total_anual).toBeCloseTo((164.9 + 1500) * 12);
    const flags = Object.fromEntries(r.pagos.map((p) => [p.nombre, p.revisar]));
    expect(flags.Netflix).toEqual([]);
    expect(flags.Gimnasio).toEqual(["sin_movimiento_reciente", "proximo_cobro_vencido"]);
    expect(flags.Alquiler).toEqual(["sin_movimiento_reciente"]);
    expect(flags.Sueldo).toEqual([]);
    expect(r.a_revisar).toBe(2);
    expect(JSON.stringify(r)).not.toMatch(/sin usar/i);
  });
});

describe("tarjeta con varias divisas (port de AccountLineLogic.resolve y Budget.spendingAccountIDs)", () => {
  const card = uuid(3501);
  const usdLine = uuid(3502);
  const loose = uuid(3503);
  const food = uuid(3511);
  const ctx = { today: "2026-09-26", todayUtc: TODAY_UTC, tz: "America/Lima", rates: RATES, firstWeekday: 2 as const, soloActivos: true };
  const e = (p: Parameters<typeof tx>[0]) => tx({ category_ref: food, ...p });

  it("resuelve la principal y su línea; una línea en la divisa de la principal o huérfana se lee suelta", () => {
    const roles = resolveLines([
      lineNode(account({ sync_id: card, currency_code: "PEN" })),
      lineNode(account({ sync_id: usdLine, currency_code: "USD", parent_account_id: card })),
      lineNode(account({ sync_id: loose, currency_code: "PEN", parent_account_id: card })),
      lineNode(account({ sync_id: uuid(3504), currency_code: "EUR", parent_account_id: uuid(3599) })),
    ]);
    expect(roles.get(card)).toEqual({ kind: "principal", lineIds: [usdLine] });
    expect(roles.get(usdLine)).toEqual({ kind: "line", principalId: card });
    expect(roles.get(loose)).toEqual({ kind: "broken", reason: "sameCurrencyAsPrincipal" });
    expect(roles.get(uuid(3504))).toEqual({ kind: "broken", reason: "orphan" });
  });

  it("dos líneas vivas en la misma divisa: gana el menor id, como en la app", () => {
    const a = "00000000-0000-4000-8000-00000000000a";
    const b = "00000000-0000-4000-8000-000000000009";
    const roles = resolveLines([
      lineNode(account({ sync_id: card, currency_code: "PEN" })),
      lineNode(account({ sync_id: a, currency_code: "USD", parent_account_id: card })),
      lineNode(account({ sync_id: b, currency_code: "USD", parent_account_id: card })),
    ]);
    expect(roles.get(b)).toEqual({ kind: "line", principalId: card });
    expect(roles.get(a)).toEqual({ kind: "broken", reason: "duplicateCurrency" });
  });

  it("el presupuesto de la tarjeta cuenta su línea convertida; el de la línea, solo la línea", () => {
    const lookup = buildLookup({
      accounts: [
        account({ sync_id: card, currency_code: "PEN" }),
        account({ sync_id: usdLine, currency_code: "USD", parent_account_id: card }),
        account({ sync_id: loose, currency_code: "PEN" }),
      ],
      categories: [category({ sync_id: food, name: "Comida" })],
    });
    const txs = [
      e({ account_ref: card, amount: -100 }),
      e({ account_ref: usdLine, amount: -10, currency_code: "USD" }), // 34 PEN con la tasa de hoy
      e({ account_ref: loose, amount: -7 }),
    ];
    const r = budgetStatuses(
      [
        budget({ sync_id: uuid(3521), account_ids: [card], limit_amount: 1000 }),
        budget({ sync_id: uuid(3522), account_ids: [usdLine], limit_amount: 1000 }),
      ],
      txs,
      lookup,
      ctx,
    );
    const byId = new Map(r.presupuestos.map((b) => [b.id, b]));
    expect(byId.get(uuid(3521))?.gastado).toBeCloseTo(134);
    expect(byId.get(uuid(3521))?.movimientos).toBe(2);
    // Lo guardado no cambia: el filtro sigue diciendo una cuenta.
    expect(byId.get(uuid(3521))?.filtros.cuentas).toBe(1);
    expect(byId.get(uuid(3522))?.gastado).toBeCloseTo(34);
  });

  it("sin `parent_account_id` (filas de antes) nada cambia", () => {
    const lookup = buildLookup({
      accounts: [account({ sync_id: card }), account({ sync_id: usdLine, currency_code: "USD" })],
      categories: [category({ sync_id: food })],
    });
    const r = budgetStatuses(
      [budget({ sync_id: uuid(3531), account_ids: [card], limit_amount: 1000 })],
      [e({ account_ref: card, amount: -100 }), e({ account_ref: usdLine, amount: -10, currency_code: "USD" })],
      lookup,
      ctx,
    );
    expect(r.presupuestos[0]?.gastado).toBeCloseTo(100);
  });

  it("los ids se comparan sin mayúsculas", () => {
    expect(spendingAccountIds([card.toUpperCase()], linesByHead([
      account({ sync_id: card, currency_code: "PEN" }),
      account({ sync_id: usdLine.toUpperCase(), currency_code: "USD", parent_account_id: card.toUpperCase() }),
    ]))).toEqual(new Set([card, usdLine]));
  });
});
