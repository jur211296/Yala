/**
 * Lote 8 de la auditoría del 16-dic-2026: Pagos planificados mes a mes, el calendario y el detalle de un pago.
 *
 * Los casos y los números salen de los tests de Swift: `ScheduledPaymentDateCalculatorTests` (qué días pinta cada mes),
 * `CalendarioOpcionALogicaTests` (las cápsulas del mes y la marca del día) y `ScheduledPaymentDetailLogicTests` (historial,
 * próximas, «Próxima fecha» y qué registro paga cada fecha). «Pagado» se compara con la regla de `paid.ts`.
 *
 * El reloj de las rutas está en 2027-01-15 08:00 UTC (03:00 en Lima): hoy es el 15 de enero de 2027.
 */
import { describe, expect, it } from "vitest";
import { world, type World } from "./fakes";
import {
  calcularDetalle,
  calcularMes,
  diaSaltado,
  esTerminado,
  estadoDeFecha,
  fechasEnlazadas,
  leerMes,
  proximaDelDetalle,
  proximoCobro,
  type Contexto,
  type DetalleDePago,
  type Enlazado,
  type MesDePagos,
  celdasDelMes,
  marcaDelDia,
} from "../src/worker/lecturas/pagos";
import { paidCharges, chargeKey } from "../src/worker/paid";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { skipKey, type ScheduleRow } from "../../shared-core/src/logic/schedule";

const TZ = "America/Lima";
const ACC = "11111111-1111-4111-8111-111111111111";
const P1 = "55555555-5555-4555-8555-555555555551";
const P2 = "55555555-5555-4555-8555-555555555552";
const P3 = "55555555-5555-4555-8555-555555555553";
const P4 = "55555555-5555-4555-8555-555555555554";
const P5 = "55555555-5555-4555-8555-555555555555";
const P6 = "55555555-5555-4555-8555-555555555556";

/** Medianoche de Lima de un día, como guarda la app las fechas del pago. */
const lima = (d: string) => `${d}T05:00:00Z`;

function pago(over: Partial<ScheduleRow> & { sync_id: string }): ScheduleRow {
  return {
    name: "Pago",
    amount: 10,
    currency_code: "PEN",
    transaction_type: "expense",
    is_recurring: true,
    recurrence_type: "monthly",
    recurrence_interval: 1,
    next_due_date: lima("2026-01-15"),
    end_date: null,
    payment_category: "recurring",
    is_active: true,
    last_paid_date: null,
    subcategory_ref: null,
    account_ref: ACC,
    created_at: lima("2025-01-01"),
    day_of_month: null,
    selected_weekdays: null,
    yearly_month: null,
    yearly_day: null,
    skipped_dates_raw: [],
    ...over,
  } as ScheduleRow;
}

function tx(ref: string, dia: string, amount = -10, over: Partial<Enlazado> = {}): Enlazado {
  return { sync_id: `tx-${ref.slice(-1)}-${dia}`, scheduled_payment_ref: ref, date: `${dia}T17:00:00Z`, local_day: null, amount, currency_code: "PEN", ...over };
}

const SIN_REFS = buildLookup({});
const ctx = (hoy: string): Contexto => ({ hoy, hoyUtc: hoy, tz: TZ, fw: 2, divisa: "PEN", tasas: buildRateBook([]) });
const dias = (r: { fechas: { dia: string }[] }) => r.fechas.map((f) => f.dia);

describe("qué días pinta cada mes (ScheduledPaymentDateCalculatorTests)", () => {
  it("semanal cada 2 lunes desde el 2 de febrero de 2026: el 2 y el 16", () => {
    const p = pago({ sync_id: P1, recurrence_type: "weekly", recurrence_interval: 2, next_due_date: lima("2026-02-02"), selected_weekdays: "2" });
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-02-01", ctx("2026-02-01")))).toEqual(["2026-02-02", "2026-02-16"]);
  });

  it("semanal cada lunes: los 4 lunes de febrero de 2026", () => {
    const p = pago({ sync_id: P1, recurrence_type: "weekly", selected_weekdays: "2" });
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-02-01", ctx("2026-02-01")))).toEqual(["2026-02-02", "2026-02-09", "2026-02-16", "2026-02-23"]);
  });

  it("anual el 29 de febrero: el 28 en 2027, nada en marzo y el 29 en 2028", () => {
    const p = pago({ sync_id: P1, recurrence_type: "yearly", next_due_date: lima("2027-02-28"), created_at: lima("2026-10-14"), yearly_month: 2, yearly_day: 29 });
    const c = ctx("2026-10-14");
    expect(dias(calcularMes([p], [], SIN_REFS, "2027-02-01", c))).toEqual(["2027-02-28"]);
    expect(dias(calcularMes([p], [], SIN_REFS, "2027-03-01", c))).toEqual([]);
    expect(dias(calcularMes([p], [], SIN_REFS, "2028-02-01", c))).toEqual(["2028-02-29"]);
  });

  it("mensual cada 3 meses desde enero: enero sí, febrero no, abril sí", () => {
    const p = pago({ sync_id: P1, recurrence_interval: 3, next_due_date: lima("2026-01-15"), day_of_month: 15 });
    const c = ctx("2026-01-01");
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-01-01", c))).toEqual(["2026-01-15"]);
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-02-01", c))).toEqual([]);
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-04-01", c))).toEqual(["2026-04-15"]);
  });

  it("mensual con fin el 31 de marzo: marzo una fecha, abril ninguna", () => {
    const p = pago({ sync_id: P1, next_due_date: lima("2026-01-15"), day_of_month: 15, end_date: lima("2026-03-31") });
    const c = ctx("2026-01-01");
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-03-01", c))).toEqual(["2026-03-15"]);
    expect(dias(calcularMes([p], [], SIN_REFS, "2026-04-01", c))).toEqual([]);
  });

  it("una fecha saltada se pinta, como «Saltado», y no suma", () => {
    const p = pago({ sync_id: P1, recurrence_type: "weekly", selected_weekdays: "2", skipped_dates_raw: [skipKey("2026-02-09", TZ)] });
    const r = calcularMes([p], [], SIN_REFS, "2026-02-01", ctx("2026-02-01"));
    expect(r.fechas.map((f) => [f.dia, f.estado])).toEqual([
      ["2026-02-02", "proximo"],
      ["2026-02-09", "saltado"],
      ["2026-02-16", "proximo"],
      ["2026-02-23", "proximo"],
    ]);
    expect(r.totales.todos.por_pagar).toBe(30);
  });

  it("la rejilla del mes empieza el día que toca: febrero de 2026 empieza en domingo", () => {
    expect(celdasDelMes("2026-02", 2).slice(0, 7)).toEqual([null, null, null, null, null, null, "2026-02-01"]);
    expect(celdasDelMes("2026-02", 1).slice(0, 1)).toEqual(["2026-02-01"]);
    expect(celdasDelMes("2026-02", 2).filter(Boolean)).toHaveLength(28);
  });
});

describe("«Pagado» es la regla de paid.ts, en meses pasados y futuros", () => {
  const mensual = pago({ sync_id: P1, day_of_month: 20, next_due_date: lima("2026-11-20") });
  const semanal = pago({ sync_id: P2, recurrence_type: "weekly", selected_weekdays: "2", skipped_dates_raw: [skipKey("2027-02-01", TZ)] });
  const enlazados = [
    tx(P1, "2026-12-03"), // diciembre (pasado): paga el 20 aunque llegó antes
    tx(P1, "2027-02-02"), // febrero (futuro): adelantado
    tx(P2, "2027-02-03"), // febrero: el 1 está saltado, así que paga el 8
    tx(P2, "2027-02-04"), // y este el 15
  ];

  for (const mes of ["2026-12-01", "2027-01-01", "2027-02-01"]) {
    it(`${mes.slice(0, 7)}: las fechas pagadas son las de paidCharges`, () => {
      const r = calcularMes([mensual, semanal], enlazados, SIN_REFS, mes, ctx("2027-01-15"));
      const deLaRegla = paidCharges([mensual, semanal], enlazados, [mes], TZ, 2);
      const pagadas = r.fechas.filter((f) => f.estado === "pagado").map((f) => chargeKey(f.id, f.dia));
      expect(new Set(pagadas)).toEqual(deLaRegla);
    });
  }

  it("cuáles: el 20 de diciembre, el 20 de febrero y los lunes 8 y 15 de febrero", () => {
    const pagadas = (mes: string) =>
      calcularMes([mensual, semanal], enlazados, SIN_REFS, mes, ctx("2027-01-15"))
        .fechas.filter((f) => f.estado === "pagado")
        .map((f) => f.dia);
    expect(pagadas("2026-12-01")).toEqual(["2026-12-20"]);
    expect(pagadas("2027-01-01")).toEqual([]);
    expect(pagadas("2027-02-01")).toEqual(["2027-02-08", "2027-02-15", "2027-02-20"]);
  });

  it("lo pagado suma con el importe real del registro", () => {
    const r = calcularMes([mensual], [tx(P1, "2026-12-03", -12.5)], SIN_REFS, "2026-12-01", ctx("2027-01-15"));
    expect(r.fechas[0]!.pagado_con).toEqual({ importe: 12.5, divisa: "PEN" });
    expect(r.totales.todos.pagado).toBe(12.5);
  });

  it("un pago de una sola vez ya pagado (inactivo) sigue en Pagado", () => {
    const unico = pago({ sync_id: P3, is_recurring: false, is_active: false, last_paid_date: lima("2027-01-05"), next_due_date: lima("2027-01-05"), amount: 40 });
    const r = calcularMes([unico], [], SIN_REFS, "2027-01-01", ctx("2027-01-15"));
    expect(r.fechas.map((f) => [f.dia, f.estado])).toEqual([["2027-01-05", "pagado"]]);
    expect(r.totales.todos.pagado).toBe(40);
    expect(r.pausados).toEqual([]);
  });
});

describe("las cápsulas del mes (CalendarioOpcionALogicaTests)", () => {
  const hoy = ctx("2027-01-15");
  const mensual = (id: string, dia: number, amount: number, over: Partial<ScheduleRow> = {}) =>
    pago({ sync_id: id, day_of_month: dia, amount, next_due_date: lima(`2027-01-${String(dia).padStart(2, "0")}`), ...over });

  it("pagado 150; por pagar 55, con los 25 vencidos dentro (YAL-823)", () => {
    const pagos = [mensual(P1, 5, 100), mensual(P2, 6, 50), mensual(P3, 25, 30), mensual(P4, 10, 20), mensual(P5, 12, 5)];
    const r = calcularMes(pagos, [tx(P1, "2027-01-05", -100), tx(P2, "2027-01-06", -50)], SIN_REFS, "2027-01-01", hoy);
    expect(r.totales.todos).toMatchObject({ pagado: 150, por_pagar: 55, vencido: 25, por_cobrar: 0, total: 205 });
    expect(r.fechas.filter((f) => f.estado === "vencido").map((f) => f.dia)).toEqual(["2027-01-10", "2027-01-12"]);
  });

  it("fuera de las cápsulas: ingresos, saltadas y lo pendiente de un pago pausado; lo pagado de un pausado cuenta", () => {
    const pagos = [
      mensual(P1, 20, 2000, { transaction_type: "income" }),
      mensual(P2, 21, 40, { skipped_dates_raw: [skipKey("2027-01-21", TZ)] }),
      mensual(P3, 22, 60, { is_active: false }),
      mensual(P4, 10, 70, { is_active: false }),
      mensual(P5, 3, 10, { is_active: false }),
    ];
    const r = calcularMes(pagos, [tx(P5, "2027-01-03")], SIN_REFS, "2027-01-01", hoy);
    expect(r.totales.todos).toMatchObject({ pagado: 10, por_pagar: 0, vencido: 0, por_cobrar: 2000 });
    // Los pausados van aparte: solo su fecha pagada sale en el mes.
    expect(r.fechas.map((f) => f.id).sort()).toEqual([P1, P2, P5].sort());
    expect(r.pausados.map((p) => [p.id, p.dia])).toEqual([[P4, "2027-01-10"], [P3, "2027-01-22"]]);
  });

  it("cuadran con la cabecera: pagado + por pagar = 150", () => {
    const pagos = [mensual(P1, 5, 100), mensual(P2, 25, 30), mensual(P3, 10, 20), mensual(P4, 26, 9, { skipped_dates_raw: [skipKey("2027-01-26", TZ)] })];
    const t = calcularMes(pagos, [tx(P1, "2027-01-05", -100)], SIN_REFS, "2027-01-01", hoy).totales.todos;
    expect([t.pagado + t.por_pagar, t.total]).toEqual([150, 150]);
  });

  it("cada filtro suma solo lo suyo", () => {
    const pagos = [mensual(P1, 20, 30, { payment_category: "subscription" }), mensual(P2, 21, 50), mensual(P3, 22, 900, { transaction_type: "income", payment_category: null })];
    const r = calcularMes(pagos, [], SIN_REFS, "2027-01-01", hoy);
    expect(r.totales.suscripciones.por_pagar).toBe(30);
    expect(r.totales.recurrentes.por_pagar).toBe(50);
    expect(r.totales.ingresos).toMatchObject({ pagado: 0, por_pagar: 0, vencido: 0, por_cobrar: 900 });
    expect(r.totales.todos.por_pagar).toBe(80);
  });

  it("la marca del día: vencido manda, todo pagado lleva ✓", () => {
    const e = (estado: "pagado" | "vencido" | "proximo" | "saltado") => ({ estado });
    expect(marcaDelDia([e("pagado"), e("vencido"), e("pagado")])).toBe("vencido");
    expect(marcaDelDia([e("proximo"), e("vencido")])).toBe("vencido");
    expect(marcaDelDia([e("pagado"), e("pagado")])).toBe("pagado");
    expect(marcaDelDia([e("pagado"), e("proximo")])).toBe("pendiente");
    expect(marcaDelDia([e("saltado")])).toBe("saltado");
    expect(marcaDelDia([e("pagado"), e("saltado")])).toBe("pagado");
    expect(marcaDelDia([])).toBeNull();
  });

  it("el estado de la fila, en el orden de la app", () => {
    expect(estadoDeFecha({ pagado: true, saltado: true, pausado: true, enDias: -3 })).toBe("pagado");
    expect(estadoDeFecha({ pagado: false, saltado: true, pausado: true, enDias: -3 })).toBe("saltado");
    expect(estadoDeFecha({ pagado: false, saltado: false, pausado: true, enDias: -3 })).toBe("pausado");
    expect(estadoDeFecha({ pagado: false, saltado: false, pausado: false, enDias: -1 })).toBe("vencido");
    expect(estadoDeFecha({ pagado: false, saltado: false, pausado: false, enDias: 0 })).toBe("hoy");
    expect(estadoDeFecha({ pagado: false, saltado: false, pausado: false, enDias: 4 })).toBe("proximo");
  });

  it("terminado: inactivo y, si se repite, pasada su fecha de fin", () => {
    expect(esTerminado(pago({ sync_id: P1, is_active: false, end_date: lima("2026-12-31"), next_due_date: lima("2027-01-15") }))).toBe(true);
    expect(esTerminado(pago({ sync_id: P1, is_active: false }))).toBe(false);
    expect(esTerminado(pago({ sync_id: P1, is_active: true, end_date: lima("2026-12-31"), next_due_date: lima("2027-01-15") }))).toBe(false);
  });
});

describe("ninguna suscripción enseña una fecha anterior a hoy", () => {
  // Hoy, 15 de enero de 2027. Su fecha del 10 de enero ya pasó y la del 10 de febrero está saltada: en 30 días no hay
  // ninguna, y el núcleo caía en `next_due_date` (el 10 de enero).
  const saltada = pago({
    sync_id: P1,
    name: "Netflix",
    payment_category: "subscription",
    day_of_month: 10,
    next_due_date: lima("2027-01-10"),
    skipped_dates_raw: [skipKey("2027-02-10", TZ)],
  });

  it("la próxima es el 10 de marzo", () => {
    expect(proximoCobro(saltada, "2027-01-15", TZ, 2)).toBe("2027-03-10");
  });

  it("con su fecha de fin ya pasada no enseña ninguna", () => {
    expect(proximoCobro(pago({ sync_id: P2, payment_category: "subscription", day_of_month: 10, end_date: lima("2026-12-31") }), "2027-01-15", TZ, 2)).toBeNull();
  });

  it("una fecha ya pagada tampoco es la próxima", () => {
    const p = pago({ sync_id: P2, payment_category: "subscription", day_of_month: 20 });
    expect(proximoCobro(p, "2027-01-15", TZ, 2, new Set([chargeKey(P2, "2027-01-20")]))).toBe("2027-02-20");
  });

  it("en /api/pagos y en /api/pagos/mes, ninguna «Próximo» antes de hoy", async () => {
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    seedBase(w, ana);
    w.supabase.seed("scheduled_payments", ana, [{ ...saltada }, { ...pago({ sync_id: P2, name: "Spotify", payment_category: "subscription", day_of_month: 20 }) }]);
    await w.socialLogin(ana);
    const viejo = (await (await w.browser.request("/api/pagos")).json()) as { suscripciones: { id: string; proximo_cobro: string | null }[] };
    const nuevo = (await (await w.browser.request("/api/pagos/mes")).json()) as MesDePagos;
    for (const lista of [viejo.suscripciones, nuevo.suscripciones]) {
      expect(lista.map((s) => [s.id, s.proximo_cobro]).sort()).toEqual([
        [P1, "2027-03-10"],
        [P2, "2027-01-20"],
      ]);
    }
  });
});

describe("el detalle (ScheduledPaymentDetailLogicTests)", () => {
  it("qué registro paga cada fecha: mismo mes sí, otro mes no, en orden y sin gastar en una saltada", () => {
    expect([...fechasEnlazadas(["2026-10-15", "2026-11-15"], ["2026-10-04"])]).toEqual([[0, 0]]);
    expect([...fechasEnlazadas(["2026-10-01"], ["2026-09-17"])]).toEqual([]);
    expect(new Map(fechasEnlazadas(["2026-10-12", "2026-10-05"], ["2026-10-07", "2026-10-05"]))).toEqual(
      new Map([
        [1, 1],
        [0, 0],
      ]),
    );
    expect([...fechasEnlazadas(["2026-10-05", "2026-10-12"], ["2026-10-13"], (d) => d === "2026-10-05")]).toEqual([[1, 0]]);
  });

  it("«Próxima fecha»: un vencido sin pagar la mantiene; salta la saltada y la pagada", () => {
    const c = { hoy: "2026-10-20", tz: TZ, fw: 2 as const };
    expect(proximaDelDetalle(pago({ sync_id: P1, day_of_month: 1, next_due_date: lima("2026-10-01") }), [], c)).toBe("2026-10-01");
    expect(proximaDelDetalle(pago({ sync_id: P1, day_of_month: 22, next_due_date: lima("2026-10-22"), skipped_dates_raw: [skipKey("2026-10-22", TZ)] }), [], c)).toBe("2026-11-22");
    expect(proximaDelDetalle(pago({ sync_id: P1, day_of_month: 5, next_due_date: lima("2026-10-05") }), ["2026-10-05"], c)).toBe("2026-11-05");
  });

  it("mensual el 15, hoy 15 de enero: próximas, historial con su registro, saltadas y registros", () => {
    const p = pago({ sync_id: P1, name: "Alquiler", amount: 2400, day_of_month: 15, next_due_date: lima("2026-11-15"), skipped_dates_raw: [skipKey("2026-10-15", TZ)] });
    const d: DetalleDePago = calcularDetalle(p, [tx(P1, "2026-12-04", -2400, { note: "Transferencia", account_ref: ACC })], buildLookup({ accounts: [{ sync_id: ACC, name: "BCP" } as never] }), null, {
      hoy: "2027-01-15",
      tz: TZ,
      fw: 2,
    });
    // «La fecha de hoy es historial, no próxima».
    expect(d.proximas.map((p) => p.dia)).toEqual(["2027-02-15", "2027-03-15", "2027-04-15"]);
    expect(d.historial.map((h) => [h.dia, h.estado, h.pagado_con?.dia ?? null])).toEqual([
      ["2027-01-15", "hoy", null],
      ["2026-12-15", "pagado", "2026-12-04"],
      ["2026-11-15", "vencido", null],
      ["2026-10-15", "saltado", null],
    ]);
    expect(d.saltadas).toEqual(["2026-10-15"]);
    expect(d.registros).toEqual([{ id: "tx-1-2026-12-04", dia: "2026-12-04", importe: 2400, divisa: "PEN", nota: "Transferencia", cuenta: "BCP" }]);
    // Vencido el 15 de noviembre y sin pagar: la app la mantiene como próxima.
    expect(d.proxima_fecha).toBe("2026-11-15");
    expect(d.cuenta).toBe("BCP");
    // Sin las columnas opcionales, sin nota, aviso ni «Estimado» (y el resto sale).
    expect([d.nota, d.aviso, d.estimado]).toEqual([null, null, null]);
  });

  it("nota, aviso y monto estimado, cuando la nube los trae", () => {
    const p = pago({ sync_id: P1, day_of_month: 15 });
    const d = calcularDetalle(p, [], SIN_REFS, { note: " Pagar en ventanilla ", notify_on_due_date: true, notify_days_before: 3, is_variable_amount: true }, { hoy: "2027-01-15", tz: TZ, fw: 2 });
    expect([d.nota, d.aviso, d.estimado]).toEqual(["Pagar en ventanilla", { el_dia: true, dias_antes: 3 }, true]);
  });

  it("una clave de fecha saltada vuelve a su día también en una zona por delante de UTC", () => {
    expect(diaSaltado(skipKey("2027-03-10", "Asia/Tokyo"), "Asia/Tokyo")).toBe("2027-03-10");
    expect(diaSaltado(skipKey("2027-03-10", TZ), TZ)).toBe("2027-03-10");
  });
});

// ─── Las rutas ───────────────────────────────────────────────────────────────────────────────────────────────────

function seedBase(w: World, user: Parameters<World["supabase"]["seed"]>[1]) {
  w.supabase.seed("accounts", user, [
    { sync_id: ACC, name: "BCP", currency_code: "PEN", type: "bank", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null },
  ]);
  w.supabase.seed("user_preferences", user, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: TZ },
  ]);
}

function txFila(id: string, ref: string, dia: string, amount: number) {
  return {
    sync_id: id,
    date: `${dia}T17:00:00Z`,
    local_day: null,
    amount,
    currency_code: "PEN",
    note: null,
    category_ref: null,
    subcategory_ref: null,
    account_ref: ACC,
    tag_refs: [],
    amount_in_preferred_currency: amount,
    preferred_currency_code: "PEN",
    is_exchange_rate_provisional: false,
    need_override: null,
    scheduled_payment_ref: ref,
    balance_adjustment_type: null,
    transfer_pair_id: null,
    split_expense_id: null,
    split_lines_raw: null,
  };
}

describe("las rutas /api/pagos/mes y /api/pagos/detalle", () => {
  async function conPagos() {
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    seedBase(w, ana);
    w.supabase.seed("scheduled_payments", ana, [
      { ...pago({ sync_id: P1, name: "Alquiler", amount: 2400, day_of_month: 5, next_due_date: lima("2027-01-05") }) },
      { ...pago({ sync_id: P2, name: "Luz", amount: 80, day_of_month: 10, next_due_date: lima("2027-01-10") }) },
      { ...pago({ sync_id: P3, name: "Sueldo", amount: 5000, day_of_month: 28, transaction_type: "income", payment_category: null, next_due_date: lima("2027-01-28") }) },
      { ...pago({ sync_id: P6, name: "Gimnasio", amount: 120, day_of_month: 20, is_active: false }) },
    ]);
    w.supabase.seed("tx_items", ana, [txFila("aaaaaaaa-0000-4000-8000-000000000001", P1, "2027-01-05", -2400)]);
    await w.socialLogin(ana);
    return w;
  }

  it("el mes de hoy: pagado, vencido, por cobrar y el pausado aparte", async () => {
    const w = await conPagos();
    const res = await w.browser.request("/api/pagos/mes");
    expect(res.status).toBe(200);
    const m = (await res.json()) as MesDePagos;
    expect(m.mes).toBe("2027-01");
    expect(m.hoy).toBe("2027-01-15");
    expect(m.fechas.map((f) => [f.nombre, f.dia, f.estado])).toEqual([
      ["Alquiler", "2027-01-05", "pagado"],
      ["Luz", "2027-01-10", "vencido"],
      ["Sueldo", "2027-01-28", "proximo"],
    ]);
    expect(m.totales.todos).toMatchObject({ pagado: 2400, por_pagar: 80, vencido: 80, por_cobrar: 5000 });
    expect(m.pausados.map((p) => p.nombre)).toEqual(["Gimnasio"]);
    expect(m.hay_pagos).toBe(true);
  });

  it("otro mes por `?mes=`; uno que no vale es un 400", async () => {
    const w = await conPagos();
    const feb = (await (await w.browser.request("/api/pagos/mes?mes=2027-02")).json()) as MesDePagos;
    expect(feb.mes).toBe("2027-02");
    expect(feb.fechas.every((f) => f.estado === "proximo")).toBe(true);
    expect(feb.totales.todos.por_pagar).toBe(2480);
    expect((await w.browser.request("/api/pagos/mes?mes=2027-13")).status).toBe(400);
    expect((await w.browser.request("/api/pagos/mes?mes=enero")).status).toBe(400);
  });

  it("el detalle de un pago, y uno que no está", async () => {
    const w = await conPagos();
    const r = (await (await w.browser.request(`/api/pagos/detalle?id=${P1}`)).json()) as { pago: DetalleDePago };
    expect(r.pago.nombre).toBe("Alquiler");
    expect(r.pago.historial[0]).toEqual({ dia: "2027-01-05", estado: "pagado", pagado_con: { id: "aaaaaaaa-0000-4000-8000-000000000001", dia: "2027-01-05", importe: 2400, divisa: "PEN" } });
    expect(r.pago.proxima_fecha).toBe("2027-02-05");
    const nada = (await (await w.browser.request("/api/pagos/detalle?id=99999999-9999-4999-8999-999999999999")).json()) as { pago: null };
    expect(nada.pago).toBeNull();
    expect((await w.browser.request("/api/pagos/detalle?id=no-es-un-id")).status).toBe(400);
  });

  it("leerMes: sin mes, el de hoy; a más de cinco años, fuera", () => {
    expect(leerMes(null, "2027-01-15")).toBe("2027-01-01");
    expect(leerMes("2027-03", "2027-01-15")).toBe("2027-03-01");
    expect(() => leerMes("2040-01", "2027-01-15")).toThrow();
  });
});
