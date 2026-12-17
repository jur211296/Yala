/**
 * Tus divisas y el tipo de cambio (lote 23 de la auditoría del 16-dic-2026).
 *
 * - Los casos de `FXPnLLogicTests` (YalaTests/FXPnLLogicTests.swift) con los mismos números. El doble de la app separa la
 *   tasa de HOY de la del pasado por divisa; aquí eso es una fila de tasas en el día de hoy y otra en el día del registro.
 *   Una calidad «arrastrada» de la app es una fila de hoy que no trae esa divisa y una anterior que sí.
 * - La tasa de la tabla es la que usa el saldo del mismo día (`computeBalances`).
 * - Una cuenta con una sola divisa no ve la tarjeta «Tipo de cambio».
 * - Las tres rutas contra el PostgREST falso, también sin permiso de preferencias.
 */
import { describe, expect, it } from "vitest";
import { computeBalances } from "../../shared-core/src/logic/balances";
import { buildRateBook, type RateBook } from "../../shared-core/src/logic/fx";
import type { AccountRow, ExchangeRateRow } from "../../shared-core/src/logic/types";
import { resumenCambio, seMuestra, CASI_CERO, type MovCambio, type ResumenCambio } from "../src/worker/lecturas/cambio";
import { agrupacionDe, divisasDeLaTarjeta, motivoAproximado, puntosDeLaSerie, tablaDeTasas, tasaDeHoy, type Divisas, type SerieDivisas } from "../src/worker/lecturas/divisas";
import { world, type TestUser, type World } from "./fakes";

const HOY = "2026-12-17";
const O = { hoyUtc: HOY, hoy: HOY, tz: "UTC" } as const;

/** `day(n)` de los tests de Swift: 1.600.000.000 s más n días. */
const dia = (n: number) => new Date((1_600_000_000 + n * 86_400) * 1000).toISOString();
const clave = (n: number) => dia(n).slice(0, 10);

/** Una fila de tasas con lo que vale en soles cada divisa (como el doble de la app); se guarda «por 1 USD», como la nube. */
function fila(date_key: string, enSoles: Record<string, number>, o: { sinSoles?: boolean } = {}): ExchangeRateRow {
  const penPorUsd = enSoles.USD ?? 3.8;
  const rates: Record<string, number> = { USD: 1 };
  if (!o.sinSoles) rates.PEN = penPorUsd;
  for (const [c, v] of Object.entries(enSoles)) if (c !== "USD") rates[c] = penPorUsd / v;
  return { sync_id: `r-${date_key}-${Object.keys(enSoles).join("")}`, date_key, base: "USD", rates, timestamp: null } as ExchangeRateRow;
}

const cuenta = (id: string, o: Partial<AccountRow> = {}) =>
  ({ sync_id: id, name: id, currency_code: "USD", type: "bank", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...o }) as AccountRow;

function tx(amount: number, code: string, n: number, account: string, o: { historico?: number; preferida?: string; provisional?: boolean; traspaso?: boolean } = {}): MovCambio {
  return {
    account_ref: account,
    amount,
    currency_code: code,
    date: dia(n),
    local_day: null,
    amount_in_preferred_currency: o.historico ?? 0,
    preferred_currency_code: o.preferida ?? "PEN",
    is_exchange_rate_provisional: o.provisional ?? false,
    balance_adjustment_type: o.traspaso ? "transfer" : null,
  };
}

const cerca = (a: number, b: number, tol = 0.01) => Math.abs(a - b) <= tol;

function correr(cuentas: AccountRow[], movs: MovCambio[], filas: ExchangeRateRow[]): ResumenCambio | null {
  return resumenCambio(cuentas, movs, "PEN", buildRateBook(filas), O);
}
const hoy = (enSoles: Record<string, number>) => [fila(HOY, enSoles)];

// ─── FXPnLLogicTests ────────────────────────────────────────────────────────────────────────────────────────────

describe("ganancia o pérdida cambiaria (`FXPnLLogicTests`)", () => {
  const acc = cuenta("Main");

  it("gain_dollarsWorthMoreToday", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], hoy({ USD: 3.8 }))!;
    const f = s.filas[0]!;
    expect(cerca(f.tasa_entrada, 3.5)).toBe(true);
    expect(cerca(f.tasa_hoy, 3.8)).toBe(true);
    expect(cerca(f.resultado, 300)).toBe(true);
    expect(s.mostrar).toBe(true);
  });

  it("loss_dollarsWorthLessToday", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], hoy({ USD: 3.2 }))!;
    expect(cerca(s.filas[0]!.resultado, -300)).toBe(true);
    expect(s.filas[0]!.variacion).toBeLessThan(0);
  });

  it("spentMoney_doesNotDragTheEntryRate: FIFO, lo vendido se lleva lo más antiguo", () => {
    const movs = [tx(100, "USD", 1, "Main", { historico: 400 }), tx(1000, "USD", 20, "Main", { historico: 3000 }), tx(-1000, "USD", 21, "Main", { historico: -3000 })];
    const f = correr([acc], movs, hoy({ USD: 3.5 }))!.filas[0]!;
    expect(f.saldo).toBe(100);
    expect(cerca(f.tasa_entrada, 3.0)).toBe(true);
    expect(cerca(f.resultado, 50)).toBe(true);
  });

  it("internalTransfer_doesNotRewriteTheCost", () => {
    const movs = [tx(1000, "USD", 1, "A", { historico: 3500 }), tx(-1000, "USD", 60, "A", { historico: -3900, traspaso: true }), tx(1000, "USD", 60, "B", { historico: 3900, traspaso: true })];
    const f = correr([cuenta("A"), cuenta("B")], movs, hoy({ USD: 3.8 }))!.filas[0]!;
    expect(f.saldo).toBe(1000);
    expect(cerca(f.tasa_entrada, 3.5)).toBe(true);
    expect(cerca(f.resultado, 300)).toBe(true);
  });

  it("debtInForeignCurrency_isALossWhenRateRises", () => {
    const f = correr([acc], [tx(-1000, "USD", 1, "Main", { historico: -3500 })], hoy({ USD: 3.8 }))!.filas[0]!;
    expect(cerca(f.tasa_hoy, 3.8)).toBe(true);
    expect(cerca(f.resultado, -300)).toBe(true);
    expect(f.variacion).toBeGreaterThan(0);
  });

  it("provisionalHistoricalRate_marksTheRow", () => {
    const f = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500, provisional: true })], hoy({ USD: 3.8 }))!.filas[0]!;
    expect(f.aproximado).toBe(true);
    expect(f.motivo).toEqual({ entrada_provisional: true, hoy: [] });
  });

  it("provisionalTodayRate_marksTheRow, y dice qué divisa y de qué día salió la tasa", () => {
    // La fila de hoy no trae soles: salen de la del 15.
    const filas = [fila(HOY, { USD: 3.8 }, { sinSoles: true }), fila("2026-12-15", { USD: 3.8 })];
    const f = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], filas)!.filas[0]!;
    expect(f.aproximado).toBe(true);
    expect(f.motivo).toEqual({ entrada_provisional: false, hoy: [{ divisa: "PEN", dia: HOY, desde: "2026-12-15" }] });
  });

  it("exactBothWays_isNotMarked", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], hoy({ USD: 3.8 }))!;
    expect(s.filas[0]!.aproximado).toBe(false);
    expect(s.aproximado).toBe(false);
    expect(s.filas[0]!.motivo).toBeNull();
  });

  // Los yenes de hoy salen de una fila anterior (la «carriedForward» de la app).
  const conYenesArrastrados = [fila(HOY, { USD: 3.8 }), fila("2026-12-15", { USD: 3.8, JPY: 28 / 1000 })];

  it("approximateMark_isPerCurrency_notForTheWholeTable", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 }), tx(90000, "JPY", 1, "Main", { historico: 2300 })], conYenesArrastrados)!;
    const usd = s.filas.find((f) => f.divisa === "USD")!;
    const jpy = s.filas.find((f) => f.divisa === "JPY")!;
    expect(usd.aproximado).toBe(false);
    expect(jpy.aproximado).toBe(true);
    expect(jpy.motivo?.hoy).toEqual([{ divisa: "JPY", dia: HOY, desde: "2026-12-15" }]);
    // JPY aporta 220 de 520: pesa, y el total lleva «≈».
    expect(cerca(jpy.resultado, 220)).toBe(true);
    expect(s.aproximado).toBe(true);
    expect(s.alguna_aproximada).toBe(true);
  });

  it("approximateMark_onTheTotal_needsTheDoubtfulRowToWeigh", () => {
    const s = correr([acc], [tx(10000, "USD", 1, "Main", { historico: 35000 }), tx(1000, "JPY", 1, "Main", { historico: 23 })], conYenesArrastrados)!;
    const jpy = s.filas.find((f) => f.divisa === "JPY")!;
    expect(jpy.aproximado).toBe(true);
    expect(s.alguna_aproximada).toBe(true);
    // 5 de un resultado de 3.005 (0,17 %) no marca el total.
    expect(cerca(s.total, 3005)).toBe(true);
    expect(s.aproximado).toBe(false);
  });

  it("zeroHistoricalAmount_isTreatedAsAbsent_notAsFree", () => {
    const filas = [...hoy({ USD: 3.8 }), fila(clave(1), { USD: 3.5 })];
    const f = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 0 })], filas)!.filas[0]!;
    expect(cerca(f.tasa_entrada, 3.5)).toBe(true);
    expect(cerca(f.resultado, 300)).toBe(true);
  });

  it("staleSnapshotCurrency_isReconverted_notDiscarded", () => {
    const filas = [...hoy({ USD: 3.8 }), fila(clave(2), { USD: 3.6 })];
    const movs = [tx(1000, "USD", 1, "Main", { historico: 3500, preferida: "PEN" }), tx(1000, "USD", 2, "Main", { historico: 900, preferida: "EUR" })];
    const f = correr([acc], movs, filas)!.filas[0]!;
    expect(f.saldo).toBe(2000);
    expect(cerca(f.tasa_entrada, 3.55)).toBe(true);
  });

  it("lotsThatDoNotCoverTheBalance_dropTheCurrency", () => {
    const movs = [tx(1000, "USD", 1, "Visible", { historico: 3500 }), tx(5000, "USD", 2, "Visible", { historico: 19000, traspaso: true })];
    expect(correr([cuenta("Visible"), cuenta("Fuera")], movs, hoy({ USD: 3.8 }))).toBeNull();
  });

  it("preferredCurrency_neverProducesPnL", () => {
    expect(correr([acc], [tx(5000, "PEN", 1, "Main", { historico: 5200 })], hoy({ USD: 3.8 }))).toBeNull();
  });

  it("total_equalsSumOfRows", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 }), tx(500, "EUR", 1, "Main", { historico: 1900 })], hoy({ USD: 3.8, EUR: 4.0 }))!;
    expect(s.filas).toHaveLength(2);
    expect(cerca(s.total, s.filas.reduce((a, f) => a + f.resultado, 0))).toBe(true);
  });

  it("rows_orderedByExposure_butDominantIsTheOneThatMovedTheNumber", () => {
    const s = correr([acc], [tx(10000, "USD", 1, "Main", { historico: 35000 }), tx(1000, "EUR", 1, "Main", { historico: 4000 })], hoy({ USD: 3.5, EUR: 3.0 }))!;
    expect(s.filas.map((f) => f.divisa)).toEqual(["USD", "EUR"]);
    expect(s.dominante).toBe("EUR");
    expect(s.total).toBeLessThan(0);
  });

  it("tinyMovement_isNoise", () => {
    expect(correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], hoy({ USD: 3.501 }))!.mostrar).toBe(false);
  });

  it("movementOverThreshold_showsCard", () => {
    expect(correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 })], hoy({ USD: 3.52 }))!.mostrar).toBe(true);
  });

  it("amountThatRoundsToZeroOnScreen_isNotPresented", () => {
    const s = correr([acc], [tx(0.02, "USD", 1, "Main", { historico: 0.017 })], hoy({ USD: 0.92 }))!;
    expect(Math.abs(s.total)).toBeLessThan(CASI_CERO);
    expect(s.mostrar).toBe(false);
  });

  it("cancellingPositions_doNotDegenerateTheThreshold", () => {
    const s = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 }), tx(-3500, "PEN", 1, "Main", { historico: -3500 })], hoy({ USD: 3.5005 }))!;
    expect(cerca(s.expuesto, 3500)).toBe(true);
    expect(s.mostrar).toBe(false);
  });

  it("excludedAccount_countsInNeitherSide", () => {
    const movs = [tx(1000, "USD", 1, "Visible", { historico: 3500 }), tx(7000, "USD", 1, "Excluida", { historico: 28000 })];
    const f = correr([cuenta("Visible"), cuenta("Excluida", { exclude_from_statistics: true })], movs, hoy({ USD: 3.8 }))!.filas[0]!;
    expect(f.saldo).toBe(1000);
    expect(cerca(f.tasa_entrada, 3.5)).toBe(true);
  });

  it("residualBalance_isFilteredOut", () => {
    expect(correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 }), tx(-1000, "USD", 2, "Main", { historico: -3600 })], hoy({ USD: 3.8 }))).toBeNull();
  });

  it("lo fechado después de hoy no está, como en el saldo", () => {
    const futuro = { ...tx(5000, "USD", 0, "Main", { historico: 19000 }), date: "2026-12-20T12:00:00Z" };
    const f = correr([acc], [tx(1000, "USD", 1, "Main", { historico: 3500 }), futuro], hoy({ USD: 3.8 }))!.filas[0]!;
    expect(f.saldo).toBe(1000);
  });

  it("seMuestra: el umbral es sobre lo expuesto", () => {
    expect(seMuestra(10, 1000)).toBe(true);
    expect(seMuestra(4, 1000)).toBe(false);
    expect(seMuestra(0.005, 0.5)).toBe(false);
  });
});

// ─── La tabla de tasas ──────────────────────────────────────────────────────────────────────────────────────────

describe("la tasa de la tabla es la del saldo de hoy", () => {
  const book: RateBook = buildRateBook([fila(HOY, { USD: 3.75, EUR: 4.1 }), fila("2026-12-16", { USD: 3.7, EUR: 4.0, JPY: 0.025 })]);
  const saldo = (divisa: string, importe: number) =>
    computeBalances([cuenta("c", { currency_code: divisa })], [{ account_ref: "c", amount: importe, currency_code: divisa, date: "2026-12-01T12:00:00Z", local_day: null }], "PEN", book, {
      incluirArchivadas: false,
      todayUtc: HOY,
      today: HOY,
      tz: "UTC",
    }).total;

  it("dólares, euros y yenes: la tabla por el saldo es el total convertido", () => {
    const tabla = tablaDeTasas("PEN", book, HOY);
    for (const [divisa, importe] of [["USD", 1000], ["EUR", 250.5], ["JPY", 90000]] as const) {
      const t = tabla.find((x) => x.divisa === divisa)!;
      const s = saldo(divisa, importe);
      expect(cerca(t.tasa * importe, s.importe)).toBe(true);
      expect(t.calidad !== "exact").toBe(s.aproximado);
    }
  });

  it("las 53 divisas menos la principal, y la principal no sale", () => {
    const tabla = tablaDeTasas("PEN", book, HOY);
    expect(tabla).toHaveLength(53);
    expect(tabla.some((t) => t.divisa === "PEN")).toBe(false);
    expect(tabla.find((t) => t.divisa === "USD")!.tasa).toBeCloseTo(3.75, 10);
  });

  it("el «≈» dice qué divisa y de qué día salió, o que salió de la tabla fija", () => {
    expect(tasaDeHoy("JPY", "PEN", book, HOY)!.motivo).toEqual([{ divisa: "JPY", dia: HOY, desde: "2026-12-16" }]);
    expect(tasaDeHoy("MXN", "PEN", book, HOY)!.motivo).toEqual([{ divisa: "MXN", dia: HOY, desde: null }]);
    expect(tasaDeHoy("EUR", "PEN", book, HOY)!.motivo).toBeNull();
    expect(motivoAproximado(book, HOY, ["USD", "PEN"])).toEqual([]);
  });
});

// ─── La tarjeta del Panel ───────────────────────────────────────────────────────────────────────────────────────

describe("la tarjeta «Tipo de cambio»", () => {
  it("una cuenta con una sola divisa no ve la tarjeta", () => {
    expect(divisasDeLaTarjeta("PEN", [], ["PEN"])).toEqual([]);
    expect(divisasDeLaTarjeta("PEN", ["PEN"], [])).toEqual([]);
  });

  it("las secundarias primero, como mucho dos; sin ellas, las de tus cuentas", () => {
    expect(divisasDeLaTarjeta("PEN", ["USD", "EUR", "MXN"], ["JPY"])).toEqual(["USD", "EUR"]);
    expect(divisasDeLaTarjeta("PEN", [], ["PEN", "USD"])).toEqual(["USD"]);
    expect(divisasDeLaTarjeta("PEN", ["XXX"], ["USD"])).toEqual(["USD"]);
  });

  it("la agrupación de la app: día, semana o mes", () => {
    expect(agrupacionDe("semana", 7)).toBe("dia");
    expect(agrupacionDe("mes", 17)).toBe("semana");
    expect(agrupacionDe("anio", 351)).toBe("mes");
    expect(agrupacionDe("rango", 10)).toBe("dia");
    expect(agrupacionDe("rango", 40)).toBe("semana");
  });

  it("cada tramo es la media de sus días con fila; un tramo sin filas no sale", () => {
    const book = buildRateBook([fila("2026-12-01", { USD: 3.7 }), fila("2026-12-03", { USD: 3.8 }), fila("2026-12-15", { USD: 3.9 })]);
    const puntos = puntosDeLaSerie(book, "PEN", ["USD"], "2026-12-01", "2026-12-17", "semana");
    expect(puntos.map((p) => p.dia)).toEqual(["2026-12-01", "2026-12-15"]);
    expect(puntos[0]!.tasas.USD).toBeCloseTo(3.75, 10);
    expect(puntos[1]!.tasas.USD).toBeCloseTo(3.9, 10);
  });
});

// ─── Las rutas ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/divisas, /api/divisas/serie y /api/divisas/cambio", () => {
  // Hoy es 15 de enero de 2027 (el reloj de `world`).
  const HOY_W = "2027-01-15";
  const sembrar = (s: World["supabase"], u: TestUser, o: { secundarias?: string; soloSoles?: boolean } = {}) => {
    s.seed("user_preferences", u, [
      { key: "defaultCurrencyCode", value: "PEN" },
      { key: "timeZoneIdentifier", value: "America/Lima" },
      ...(o.secundarias !== undefined ? [{ key: "secondaryCurrencies", value: o.secundarias }] : []),
    ]);
    s.seed("accounts", u, [
      { ...cuenta("00000000-0000-4000-8000-000000000001", { currency_code: "PEN", name: "Soles" }) },
      ...(o.soloSoles ? [] : [{ ...cuenta("00000000-0000-4000-8000-000000000002", { currency_code: "USD", name: "Dólares" }) }]),
    ]);
    s.seed("tx_items", u, [
      { sync_id: "t1", account_ref: "00000000-0000-4000-8000-000000000001", amount: 500, currency_code: "PEN", date: "2026-12-01T15:00:00Z", local_day: "2026-12-01", amount_in_preferred_currency: 500, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, balance_adjustment_type: null },
      ...(o.soloSoles
        ? []
        : [{ sync_id: "t2", account_ref: "00000000-0000-4000-8000-000000000002", amount: 1000, currency_code: "USD", date: "2026-12-01T15:00:00Z", local_day: "2026-12-01", amount_in_preferred_currency: 3500, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, balance_adjustment_type: null }]),
    ]);
    s.seed("exchange_rates", u, [
      { ...fila(HOY_W, { USD: 3.8, EUR: 4.2 }), timestamp: "2027-01-15T14:02:00Z" },
      { ...fila("2027-01-14", { USD: 3.7, EUR: 4.1 }) },
      { ...fila("2027-01-10", { USD: 3.6, EUR: 4.0 }) },
    ]);
  };
  const entrar = async (o: Parameters<typeof sembrar>[2] = {}, sinPreferencias = false) => {
    const m = await world();
    if (sinPreferencias) m.supabase.readerTables.delete("user_preferences");
    const ana = m.supabase.addUser({ email: "ana@yala.test" });
    sembrar(m.supabase, ana, o);
    await m.socialLogin(ana);
    return m;
  };
  const pedir = async <T>(m: World, ruta: string) => {
    const r = await m.browser.request(ruta);
    expect(r.status).toBe(200);
    return (await r.json()) as T;
  };

  it("la tabla con la fecha de la última fila y la tasa del saldo", async () => {
    const m = await entrar({ secundarias: "USD,EUR" });
    const d = await pedir<Divisas>(m, "/api/divisas");
    expect(d.principal).toBe("PEN");
    expect(d.secundarias).toEqual(["USD", "EUR"]);
    expect(d.deTusCuentas.sort()).toEqual(["PEN", "USD"]);
    expect(d.actualizada).toBe("2027-01-15T14:02:00Z");
    expect(d.hoy).toBe(HOY_W);
    expect(d.tasas.find((t) => t.divisa === "USD")!.tasa).toBeCloseTo(3.8, 10);
    expect(d.tasas.find((t) => t.divisa === "MXN")!.motivo).toEqual([{ divisa: "MXN", dia: HOY_W, desde: null }]);
  });

  it("la serie del mes, con las secundarias", async () => {
    const m = await entrar({ secundarias: "USD,EUR" });
    const s = await pedir<SerieDivisas>(m, "/api/divisas/serie?periodo=mes");
    expect(s.divisas).toEqual(["USD", "EUR"]);
    expect(s.agrupacion).toBe("semana");
    expect(s.limites).toEqual({ desde: "2027-01-01", hasta: HOY_W });
    expect(s.puntos.map((p) => p.dia)).toEqual(["2027-01-08", "2027-01-15"]);
    expect(s.puntos[0]!.tasas.USD).toBeCloseTo(3.65, 10);
    expect(s.actuales.map((t) => t.divisa)).toEqual(["USD", "EUR"]);
  });

  it("solo soles: la tarjeta no sale, ni la ganancia", async () => {
    const m = await entrar({ soloSoles: true });
    const s = await pedir<SerieDivisas>(m, "/api/divisas/serie?periodo=mes");
    expect(s.divisas).toEqual([]);
    expect((await pedir<{ resumen: ResumenCambio | null }>(m, "/api/divisas/cambio")).resumen).toBeNull();
  });

  it("la ganancia de hoy con los dólares de diciembre", async () => {
    const m = await entrar();
    const { resumen } = await pedir<{ resumen: ResumenCambio | null }>(m, "/api/divisas/cambio");
    expect(resumen!.total).toBeCloseTo(300, 2);
    expect(resumen!.mostrar).toBe(true);
  });

  it("sin permiso de preferencias la tabla sale igual, con la principal deducida", async () => {
    const m = await entrar({ secundarias: "USD" }, true);
    const d = await pedir<Divisas>(m, "/api/divisas");
    expect(d.incompleto).toBe(true);
    expect(d.secundarias).toEqual([]);
    expect(d.tasas.length).toBe(53);
  });

  it("un período que no existe es un 400", async () => {
    const m = await entrar();
    expect((await m.browser.request("/api/divisas/serie?periodo=nada")).status).toBe(400);
  });
});
