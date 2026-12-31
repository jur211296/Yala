/**
 * La nota de salud financiera (lote 21 de la auditoría del 16-dic-2026).
 *
 * 1. Los casos de `FinancialScoreCalculatorTests` (`YalaTests/`), con sus números: presupuestos, ritmo, compromisos y la
 *    nota. Corren contra `calcularSalud`, la misma función que sirve `/api/salud-financiera`, con los datos ya leídos.
 * 2. Los de `FinancialScoreFewDataAndAlertsTests`: sin dos de tres partes no hay nota, qué falta, y las alertas.
 * 3. Las curvas sueltas (`overspendScore`, `rhythmScore`, `savingsScore`) y la hoja (estado, consejo, racha).
 *
 * El «ahora» de la app es el martes 17 de marzo de 2026 a las 12:00; aquí, el día `2026-03-17` en UTC.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { buildRateBook } from "../../shared-core/src/logic/fx";
import { buildLookup } from "../../shared-core/src/logic/lookup";
import type { ScheduleRow } from "../../shared-core/src/logic/schedule";
import type { AccountRow, BudgetRow, CategoryRow, TxRow } from "../../shared-core/src/logic/types";
import type { Periodo } from "../src/worker/lecturas/periodos";
import {
  consejoDe,
  estadoDe,
  faltan,
  mensajeDeLaTarjeta,
  notaRitmo,
  notaTotal,
  overspendScore,
  pesoVisible,
  racha,
  rhythmScore,
  savingsScore,
  titular,
  type DatosDeLaHoja,
} from "../src/worker/lecturas/saludCalculo";
import { calcularSalud, type Leido, type SaludFinanciera } from "../src/worker/lecturas/saludFinanciera";
import { world, type World } from "./fakes";

/** Con JSX: se carga por su dirección, como `Apuntar.tsx` en `apuntar.test.ts`. */
const { dia } = (await import(/* @vite-ignore */ new URL("../src/client/app/SaludFinanciera.tsx", import.meta.url).href)) as { dia: (d: string) => string };

// ─── El fixture ──────────────────────────────────────────────────────────────────────────────────────────────────

const HOY = "2026-03-17";
const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};
const categoria = (s: string, is_income: boolean) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1 }) as CategoryRow;
const CATEGORIAS = [categoria("Food", false), categoria("Comida", false), categoria("Sueldo", true)];

let n = 0;
/** Un movimiento a las 12:00 del día. Sin `cat`, un gasto de `monto` en «Food» (con signo: en positivo sería una devolución). */
function tx(monto: number, dia: string, o: Partial<TxRow> & { cat?: string } = {}): TxRow {
  const { cat = "Food", ...resto } = o;
  const amount = o.cat ? monto : -monto;
  n += 1;
  return {
    sync_id: `tx-${n}`,
    date: `${dia}T12:00:00.000Z`,
    local_day: dia,
    amount,
    currency_code: "USD",
    note: null,
    category_ref: id(cat),
    subcategory_ref: null,
    account_ref: null,
    tag_refs: null,
    amount_in_preferred_currency: amount,
    preferred_currency_code: "USD",
    is_exchange_rate_provisional: false,
    need_override: null,
    scheduled_payment_ref: null,
    balance_adjustment_type: null,
    transfer_pair_id: null,
    split_expense_id: null,
    ...resto,
  };
}
/** Como el `tx` de `FinancialScoreFewDataAndAlertsTests`: negativo es «Comida», positivo «Sueldo». */
const txSigno = (amount: number, dia: string, cuenta?: AccountRow) => tx(amount, dia, { cat: amount < 0 ? "Comida" : "Sueldo", account_ref: cuenta?.sync_id ?? null });

/** Un presupuesto mensual en USD creado el 1 de enero, como `makeBudget`. */
function presupuesto(limite: number, nombre = "Budget", creado = "2026-01-01"): BudgetRow & { creado: string; conRegla: boolean } {
  return {
    sync_id: id(`b-${nombre}`),
    name: nombre,
    currency_code: "USD",
    limit_amount: limite,
    period_type: "monthly",
    start_date: null,
    end_date: null,
    natures: null,
    subcategory_ids: null,
    account_ids: null,
    tag_refs: null,
    is_active: true,
    include_shared_expenses: true,
    creado,
    conRegla: false,
  };
}

/** Un pago de una sola vez de 500 USD, como `makeScheduledPayment`. */
function pago(dia: string, o: Partial<ScheduleRow> = {}): ScheduleRow {
  return {
    sync_id: id(`p-${dia}-${JSON.stringify(o)}`),
    name: "Rent",
    amount: 500,
    currency_code: "USD",
    transaction_type: "expense",
    is_recurring: false,
    recurrence_type: null,
    recurrence_interval: null,
    next_due_date: `${dia}T12:00:00.000Z`,
    end_date: null,
    payment_category: null,
    is_active: true,
    last_paid_date: null,
    subcategory_ref: null,
    account_ref: null,
    created_at: "2026-01-01T12:00:00.000Z",
    ...o,
  };
}

const TARJETA = "Tarjeta de crédito";
function cuenta(nombre: string, o: Partial<AccountRow> = {}): AccountRow {
  return { sync_id: id(`a-${nombre}`), name: nombre, currency_code: "USD", type: "Cuenta corriente", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...o } as AccountRow;
}

interface Escenario {
  txs?: TxRow[];
  presupuestos?: ReturnType<typeof presupuesto>[];
  pagos?: ScheduleRow[];
  cuentas?: AccountRow[];
  periodo?: Periodo;
  hoy?: string;
  soloGastos?: boolean;
}

/** `FinancialScoreCalculator.calculate` de los tests: USD, sin tasas que hagan falta, en UTC. */
function nota({ txs = [], presupuestos = [], pagos = [], cuentas = [], periodo = { tipo: "mes" }, hoy = HOY, soloGastos = false }: Escenario) {
  const lookup = buildLookup({ accounts: cuentas, categories: CATEGORIAS });
  const fin = periodo.tipo === "pasado" ? "2026-02-28" : hoy;
  const reales = txs.filter((t) => !t.balance_adjustment_type && t.local_day! <= fin).map((t) => t.local_day!).sort();
  const leido: Leido = {
    hoy,
    hoyUtc: hoy,
    tz: "UTC",
    primerDia: 2,
    divisa: "USD",
    soloGastos,
    periodo,
    lookup,
    txs,
    ultimoRegistro: reales.at(-1) ?? null,
    presupuestos,
    pagos,
    enlazados: txs.filter((t) => t.scheduled_payment_ref),
    cuentas,
    saldos: txs.filter((t) => t.account_ref),
    elegidas: new Map(),
    sctx: { today: hoy, tz: "UTC", preferredCurrency: "USD", rates: buildRateBook([]) },
  };
  return calcularSalud(leido);
}

// ─── 1 · FinancialScoreCalculatorTests ───────────────────────────────────────────────────────────────────────────

describe("Presupuestos", () => {
  it("sin presupuestos no hay parte", () => {
    expect(nota({}).partes.budget).toBeNull();
  });
  it("pasarse un 10 % casi no resta: 99", () => {
    expect(nota({ presupuestos: [presupuesto(1000)], txs: [tx(1100, "2026-03-10")] }).partes.budget).toBe(99);
  });
  it("dos pasados: promedio entero de [66, 30] = 48", () => {
    const r = nota({ presupuestos: [presupuesto(1000, "B1"), presupuesto(500, "B2")], txs: [tx(1100, "2026-03-10"), tx(600, "2026-03-12")] });
    expect(r.partes.budget).toBe(48);
  });
  it("tres de 300 que ven 450: 83", () => {
    const r = nota({ presupuestos: [1, 2, 3].map((i) => presupuesto(300, `B${i}`)), txs: [1, 2, 3].map(() => tx(150, "2026-03-10")) });
    expect(r.partes.budget).toBe(83);
  });
  it("del 90 % al límite con menos del 30 % del mes por delante: 97", () => {
    expect(nota({ presupuestos: [presupuesto(1000)], txs: [tx(950, "2026-03-20")], hoy: "2026-03-29" }).partes.budget).toBe(97);
  });
  it("950 de 1000 el día 17 (queda casi la mitad del mes): 100", () => {
    expect(nota({ presupuestos: [presupuesto(1000)], txs: [tx(950, "2026-03-10")] }).partes.budget).toBe(100);
  });
  it("dos de 1000 con 600: 100", () => {
    const r = nota({ presupuestos: [presupuesto(1000, "B1"), presupuesto(1000, "B2")], txs: [tx(300, "2026-03-05"), tx(300, "2026-03-06")] });
    expect(r.partes.budget).toBe(100);
  });
  it("seis de 1000 con 100: 100", () => {
    const r = nota({ presupuestos: [1, 2, 3, 4, 5, 6].map((i) => presupuesto(1000, `B${i}`)), txs: [tx(100, "2026-03-05")] });
    expect(r.partes.budget).toBe(100);
  });
  it("justo en el límite, con medio mes por delante: 100", () => {
    expect(nota({ presupuestos: [presupuesto(1000)], txs: [tx(1000, "2026-03-10")] }).partes.budget).toBe(100);
  });
  it("el doble o más: 30, el suelo; [30, 100] promedian 65", () => {
    expect(nota({ presupuestos: [presupuesto(500)], txs: [tx(1000, "2026-03-10")] }).partes.budget).toBe(30);
    expect(nota({ presupuestos: [presupuesto(500, "B1"), presupuesto(1300, "B2")], txs: [tx(1000, "2026-03-10")] }).partes.budget).toBe(65);
  });
  it("un presupuesto creado a mitad de mes cuenta ya; uno creado el mes que viene, no", () => {
    expect(nota({ presupuestos: [presupuesto(100, "Nuevo", "2026-03-10")], txs: [tx(150, "2026-03-15")] }).partes.budget).toBe(83);
    expect(nota({ presupuestos: [presupuesto(100, "Futuro", "2026-04-02")], txs: [tx(150, "2026-03-15")] }).partes.budget).toBeNull();
  });
});

describe("Ritmo", () => {
  const dias = (...d: string[]) => d.map((x) => tx(10, x));
  const ritmo = (txs: TxRow[], periodo: Periodo = { tipo: "mes" }) => nota({ txs, periodo }).partes.activity;
  it("sin movimientos, o solo ajustes de saldo, no hay parte", () => {
    expect(ritmo([])).toBeNull();
    expect(ritmo([tx(10, "2026-03-15", { balance_adjustment_type: "adjustment" }), tx(10, "2026-03-16", { balance_adjustment_type: "adjustment" })])).toBeNull();
  });
  it("hasta 3 días sin registrar es gracia", () => {
    expect(ritmo(dias("2026-03-15", "2026-03-16", "2026-03-17"))).toBe(100);
    expect(ritmo(dias("2026-03-14", "2026-03-17"))).toBe(100);
    expect(ritmo(dias("2026-03-13", "2026-03-17"))).toBe(100);
    expect(ritmo(dias("2026-03-12", "2026-03-17"))).toBe(92);
  });
  it("después, 8 puntos por día", () => {
    expect(ritmo(dias("2026-03-09", "2026-03-17"))).toBe(68);
    expect(ritmo(dias("2026-03-01", "2026-03-13"))).toBe(36);
  });
  it("el hueco hasta hoy cuenta en un período en curso", () => {
    expect(ritmo(dias("2026-03-01", "2026-03-02", "2026-03-03", "2026-03-04", "2026-03-05", "2026-03-06"))).toBe(44);
    expect(ritmo(dias(...Array.from({ length: 13 }, (_, i) => `2026-03-${String(i + 1).padStart(2, "0")}`)))).toBe(100);
    expect(ritmo(dias(...Array.from({ length: 12 }, (_, i) => `2026-03-${String(i + 1).padStart(2, "0")}`)))).toBe(92);
  });
  it("quien dejó de registrar antes del período sigue con su hueco: 0", () => {
    expect(ritmo(dias("2026-02-20"))).toBe(0);
  });
  it("un período pasado no mira hasta hoy", () => {
    expect(ritmo(dias("2026-02-01", "2026-02-02"), { tipo: "pasado" })).toBe(100);
  });
  it("«Este año» promedia los huecos de cada mes", () => {
    expect(ritmo(dias("2026-01-05", "2026-02-05", "2026-02-06", "2026-03-16"), { tipo: "anio" })).toBe(100);
    expect(ritmo(dias("2026-01-01", "2026-01-12", "2026-02-05", "2026-02-06", "2026-02-07", "2026-03-16"), { tipo: "anio" })).toBe(97);
    expect(ritmo(dias("2026-01-05", "2026-02-05", "2026-02-06"), { tipo: "anio" })).toBe(23);
  });
  it("un ajuste de saldo hoy no reinicia el hueco", () => {
    const txs = [...dias("2026-03-01", "2026-03-02", "2026-03-03", "2026-03-04", "2026-03-05", "2026-03-06"), tx(10, HOY, { balance_adjustment_type: "adjustment" })];
    expect(ritmo(txs)).toBe(44);
  });
  it("un rango de dos meses o más también promedia por mes", () => {
    const p = { tipo: "rango" as const, desde: "2026-01-01", hasta: "2026-03-01" };
    // Enero, un hueco de 10; febrero, ninguno: (10 + 0) / 2 = 5 → 84. Sin promediar, el hueco del 12-ene al 1-feb da 0.
    expect(notaRitmo(["2026-01-01", "2026-01-12", "2026-02-01", "2026-02-02"], "2026-02-02", "rango", p, HOY)).toBe(84);
  });
});

describe("Curvas", () => {
  it("rhythmScore: 0-3 → 100, luego 8 por día, 16 → 0", () => {
    expect([0, 1, 2, 3, 4, 7, 10, 15, 16, 30].map(rhythmScore)).toEqual([100, 100, 100, 100, 92, 68, 44, 4, 0, 0]);
  });
  it("overspendScore", () => {
    expect([1.0, 1.05, 1.1, 1.25, 1.5, 1.8, 2.0, 5.0].map(overspendScore)).toEqual([100, 100, 99, 96, 83, 55, 30, 30]);
    const xs = Array.from({ length: 30 }, (_, i) => 1 + i * 0.05).map(overspendScore);
    expect(xs.every((v, i) => i === 0 || v <= xs[i - 1]!)).toBe(true);
  });
  it("savingsScore: 20 % o más → 100; 0 → 50; −20 % → 30, el suelo", () => {
    expect([0.2, 0.5, 0.1, 0, -0.1, -0.2, -1, Number.NaN].map(savingsScore)).toEqual([100, 100, 75, 50, 40, 30, 30, 30]);
  });
  it("el peso visible: 32 / 20 / 28 / 20; en «Solo gastos», 40 / 25 / 35", () => {
    expect(["budget", "activity", "bills", "savings"].map((p) => pesoVisible(p as "budget", false))).toEqual([32, 20, 28, 20]);
    expect(["budget", "activity", "bills"].map((p) => pesoVisible(p as "budget", true))).toEqual([40, 25, 35]);
  });
});

describe("Compromisos", () => {
  it("sin pagos, o con pagos inactivos, no hay parte", () => {
    expect(nota({}).partes.bills).toBeNull();
    expect(nota({ pagos: [pago("2026-03-25", { is_active: false })] }).partes.bills).toBeNull();
  });
  it("en «Últimos 7 días» y «Esta semana» no cuenta", () => {
    expect(nota({ pagos: [pago("2026-03-25")], periodo: { tipo: "7dias" } }).partes.bills).toBeNull();
    expect(nota({ pagos: [pago("2026-03-25")], periodo: { tipo: "semana" } }).partes.bills).toBeNull();
  });
  it("un pago pendiente el 25 sin dinero ni ingresos: cobertura 0 + carga 50 → 25", () => {
    expect(nota({ pagos: [pago("2026-03-25")] }).partes.bills).toBe(25);
  });
  it("pagado con un movimiento enlazado, o saltado: cobertura 100 + carga 50 → 75", () => {
    const p = pago("2026-03-25");
    expect(nota({ pagos: [p], txs: [tx(500, "2026-03-17", { scheduled_payment_ref: p.sync_id })] }).partes.bills).toBe(75);
    expect(nota({ pagos: [pago("2026-03-25", { skipped_dates_raw: "2026-03-25" })] }).partes.bills).toBe(75);
  });
  it("un pago de ingreso no es un compromiso", () => {
    expect(nota({ pagos: [pago("2026-03-25", { transaction_type: "income" })] }).partes.bills).toBeNull();
  });
  it("«Este mes» mira el mes entero: un pago del 30 cuenta", () => {
    expect(nota({ pagos: [pago("2026-03-30")] }).partes.bills).toBe(25);
    expect(nota({ pagos: [pago("2026-04-01")] }).partes.bills).toBe(75);
  });
  it("caso propio de la web: el dinero cubre el doble y lo pendiente es la mitad de lo que entró → (100 + 60) / 2 = 80", () => {
    const banco = cuenta("Banco");
    expect(nota({ pagos: [pago("2026-03-25")], cuentas: [banco], txs: [tx(1000, "2026-03-01", { account_ref: banco.sync_id, cat: "Sueldo" })] }).partes.bills).toBe(80);
  });
});

describe("La nota", () => {
  const tres = () => [tx(10, "2026-03-15"), tx(10, "2026-03-16"), tx(10, "2026-03-17")];
  it("sin nada, no hay nota", () => {
    expect(nota({}).total).toBeNull();
  });
  it("solo ritmo: sin nota, y faltan presupuestos y compromisos", () => {
    const r = nota({ txs: tres() });
    expect(r.partes.activity).toBe(100);
    expect(r.total).toBeNull();
    expect(r.sin_datos).toEqual(["budget", "bills"]);
  });
  it("100 / 100 / 75 → 91", () => {
    const p = pago("2026-03-28");
    const r = nota({ presupuestos: [presupuesto(10000)], txs: [...tres(), tx(500, "2026-03-17", { scheduled_payment_ref: p.sync_id })], pagos: [p] });
    expect([r.partes.budget, r.partes.activity, r.partes.bills, r.total]).toEqual([100, 100, 75, 91]);
  });
  it("sin suelo: 79 / 4 / 25 → 41", () => {
    const r = nota({ presupuestos: [presupuesto(100, "B")], txs: [tx(150, "2026-03-01"), tx(5, "2026-03-17")], pagos: [pago("2026-03-25")] });
    expect([r.partes.budget, r.partes.activity, r.partes.bills, r.total]).toEqual([79, 4, 25, 41]);
  });
  it("sin presupuesto, 100 y 75 se reparten el peso → 85", () => {
    const p = pago("2026-03-28");
    const r = nota({ txs: [...tres(), tx(500, "2026-03-17", { scheduled_payment_ref: p.sync_id })], pagos: [p] });
    expect(r.partes.budget).toBeNull();
    expect(r.total).toBe(85);
  });
  it("«Lo que te queda» suma a una nota que ya existe, pero no la desbloquea", () => {
    expect(notaTotal({ budget: null, activity: 100, bills: null, savings: 100 })).toBeNull();
    expect(notaTotal({ budget: 100, activity: 100, bills: 75, savings: 50 })).toBe(83);
  });
});

// ─── 2 · FinancialScoreFewDataAndAlertsTests ─────────────────────────────────────────────────────────────────────

describe("Pocos datos", () => {
  const tres = () => [txSigno(-10, "2026-03-15"), txSigno(-10, "2026-03-16"), txSigno(-10, "2026-03-17")];
  it("una sola parte con datos no da nota (antes, 100)", () => {
    const r = nota({ txs: tres() });
    expect(r.partes.activity).toBe(100);
    expect(r.total).toBeNull();
  });
  it("dos partes con datos sí dan nota", () => {
    const r = nota({ txs: tres(), pagos: [pago("2026-03-25")] });
    expect(r.partes.activity).toBe(100);
    expect(r.partes.bills).not.toBeNull();
    expect(r.total).not.toBeNull();
  });
  it("sin nota, la tarjeta nombra las dos partes que faltan", () => {
    expect(nota({ txs: tres() }).faltan).toEqual({ cuales: ["budget", "bills"] });
  });
  it("sin ninguna parte, la regla; con nota, nada", () => {
    expect(nota({}).faltan).toBe("todas");
    expect(faltan(80, [])).toBeNull();
  });
  it("con datos pero sin nota, «Todavía no hay nota»; sin nada, «Empieza con tu primer registro»", () => {
    expect(nota({ txs: tres() }).titular).toBe("notYet");
    expect(nota({}).titular).toBe("empty");
  });
  it("sin nota, la tarjeta pide lo primero que falta", () => {
    expect(nota({}).mensaje).toBe("startActivity");
    expect(nota({ txs: tres() }).mensaje).toBe("startBudget");
    expect(mensajeDeLaTarjeta({ budget: 100, activity: 100, bills: null, savings: null }, null, false)).toBe("startBills");
  });
  it("sin datos suficientes no viaja ningún número de nota", () => {
    const r = nota({ txs: tres() });
    expect(r.total).toBeNull();
    expect(r.titular).toBe("notYet");
  });
});

describe("Alertas", () => {
  it("una cuenta en negativo es algo que la nota no ve; una tarjeta de crédito en negativo, no", () => {
    const cash = cuenta("Efectivo");
    const card = cuenta("Visa", { type: TARJETA });
    const bank = cuenta("Banco");
    const r = nota({ txs: [txSigno(-58, "2026-03-16", cash), txSigno(-300, "2026-03-16", card), txSigno(1000, "2026-03-15", bank)], cuentas: [cash, card, bank] });
    expect(r.alertas.cuentasEnNegativo).toEqual(["Efectivo"]);
    expect(r.no_ve).toEqual(["Efectivo"]);
  });
  it("archivadas, excluidas, de Grupos y líneas de tarjeta no cuentan", () => {
    const todas = [cuenta("Vieja", { is_archived: true }), cuenta("Fuera", { exclude_from_statistics: true }), cuenta("Grupos USD", { is_system_account: true }), cuenta("Visa USD", { parent_account_id: id("otra") })];
    expect(nota({ txs: todas.map((c) => txSigno(-50, "2026-03-16", c)), cuentas: todas }).alertas.cuentasEnNegativo).toEqual([]);
  });
  it("en «Solo gastos» las cuentas en negativo no salen", () => {
    const cash = cuenta("Efectivo");
    const r = nota({ txs: [txSigno(-58, "2026-03-16", cash)], cuentas: [cash], soloGastos: true });
    expect(r.no_ve).toEqual([]);
  });
  it("un presupuesto pasado creado a mitad de mes cuenta en la nota y no sale en lo que no ve", () => {
    const r = nota({ presupuestos: [presupuesto(100, "Comidas fuera", "2026-03-10")], txs: [txSigno(-150, "2026-03-15")] });
    expect(r.alertas.presupuestosPasados).toEqual(["Comidas fuera"]);
    expect(r.no_ve).toEqual([]);
    expect(r.partes.budget ?? 100).toBeLessThan(100);
  });
  it("con alertas, una nota alta no dice «¡Vas increíble!»; en «Solo gastos» la cuenta en negativo no es alerta", () => {
    expect(titular(99, 1, false)).toBe("high");
    expect(titular(99, 1, true)).toBe("highWithAlerts");
    const cash = cuenta("Cuenta Principal");
    const conNegativa = (soloGastos: boolean) => {
      const p = pago("2026-03-28");
      const txs = [txSigno(-10, "2026-03-15", cash), txSigno(-10, "2026-03-16", cash), txSigno(-10, "2026-03-17", cash), tx(500, "2026-03-17", { scheduled_payment_ref: p.sync_id, cat: "Sueldo" })];
      return nota({ txs, pagos: [p], cuentas: [cash], presupuestos: [presupuesto(10000)], soloGastos });
    };
    expect(conNegativa(false).titular).toBe("highWithAlerts");
    expect(conNegativa(true).titular).toBe("high");
  });
  it("un período que no incluye hoy no trae alertas", () => {
    const cash = cuenta("Efectivo");
    const r = nota({ txs: [txSigno(-58, "2026-02-10", cash)], cuentas: [cash], periodo: { tipo: "pasado" } });
    expect(r.alertas).toEqual({ presupuestosPasados: [], cuentasEnNegativo: [] });
  });
});

// ─── 3 · La hoja ─────────────────────────────────────────────────────────────────────────────────────────────────

describe("La hoja", () => {
  const base: DatosDeLaHoja = {
    partes: { budget: 100, activity: 100, bills: 100, savings: 100 },
    soloGastos: false,
    hayPresupuestos: true,
    presupuestosAlLimite: 0,
    presupuestosPasados: [],
    hayPagos: true,
    pendiente: 100,
    saldo: 500,
    vencidos: [],
  };
  it("el consejo sigue la prioridad de la app", () => {
    expect(consejoDe({ ...base, saldo: 50, presupuestosPasados: ["A"] })).toEqual({ tipo: "noAlcanza" });
    expect(consejoDe({ ...base, saldo: 50, soloGastos: true, presupuestosPasados: ["A"] })).toEqual({ tipo: "presupuestoPasado", nombre: "A" });
    expect(consejoDe({ ...base, presupuestosPasados: ["A", "B"] })).toEqual({ tipo: "variosPasados", n: 2 });
    expect(consejoDe({ ...base, vencidos: [{ nombre: "Luz", dia: "2026-03-10" }] })).toEqual({ tipo: "pagoVencido", nombre: "Luz" });
    expect(consejoDe({ ...base, hayPresupuestos: false })).toEqual({ tipo: "creaPresupuesto" });
    expect(consejoDe({ ...base, hayPagos: false, pendiente: 0 })).toEqual({ tipo: "agregaPagos" });
    expect(consejoDe({ ...base, partes: { ...base.partes, activity: 68 } })).toEqual({ tipo: "registraMasSeguido" });
    expect(consejoDe(base)).toEqual({ tipo: "todoBien" });
  });
  it("el estado de cada sección", () => {
    expect(estadoDe("budgets", { ...base, partes: { ...base.partes, budget: null } })).toBe("noData");
    expect(estadoDe("budgets", { ...base, presupuestosAlLimite: 1 })).toBe("review");
    expect(estadoDe("commitments", { ...base, hayPagos: false })).toBe("noData");
    expect(estadoDe("commitments", { ...base, saldo: 10 })).toBe("review");
    expect(estadoDe("rhythm", { ...base, partes: { ...base.partes, activity: 70 } })).toBe("good");
    expect(estadoDe("rhythm", { ...base, partes: { ...base.partes, activity: 69 } })).toBe("review");
    expect(estadoDe("teQueda", { ...base, partes: { ...base.partes, savings: 49 } })).toBe("review");
  });
  it("la racha: hasta hoy, o hasta ayer si hoy aún no hay registro", () => {
    expect(racha(new Set(["2026-03-15", "2026-03-16", "2026-03-17"]), HOY)).toBe(3);
    expect(racha(new Set(["2026-03-15", "2026-03-16"]), HOY)).toBe(2);
    expect(racha(new Set(["2026-03-14"]), HOY)).toBe(0);
  });
  it("«Lo que te queda» no sale en «Solo gastos»", () => {
    const sueldo = [tx(1000, "2026-03-01", { cat: "Sueldo" }), tx(700, "2026-03-05")];
    expect(nota({ txs: sueldo }).partes.savings).toBe(100);
    expect(nota({ txs: sueldo }).hoja.secciones.map((s) => s.seccion)).toEqual(["budgets", "commitments", "rhythm", "teQueda"]);
    expect(nota({ txs: sueldo, soloGastos: true }).partes.savings).toBeNull();
    expect(nota({ txs: sueldo, soloGastos: true }).hoja.secciones.map((s) => s.seccion)).toEqual(["budgets", "commitments", "rhythm"]);
  });
});

// ─── 4 · La hoja, contra la nube falsa ───────────────────────────────────────────────────────────────────────────

describe("Los compromisos de la hoja", () => {
  let w: World;
  const leer = async (periodo: string) => {
    const r = await w.browser.request(`/api/salud-financiera?periodo=${periodo}`);
    expect(r.status).toBe(200);
    return (await r.json()) as SaludFinanciera;
  };
  // Hoy es el 15 de enero de 2027. El alquiler vence el 2 y se pagó el 2; el internet vence el 22.
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    w.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "USD" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    w.supabase.seed("accounts", ana, [{ ...cuenta("BCP") }]);
    w.supabase.seed("categories", ana, CATEGORIAS.map((c) => ({ ...c })));
    const fijo = (nombre: string, dia: string, amount: number) => ({
      ...pago(dia, { sync_id: id(`p-${nombre}`), name: nombre, amount, is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1 }), day_of_month: Number(dia.slice(8)), selected_weekdays: null, yearly_month: null, yearly_day: null, skipped_dates_raw: null,
    });
    w.supabase.seed("scheduled_payments", ana, [fijo("Alquiler", "2027-02-02", 500), fijo("Internet", "2027-01-22", 100)]);
    const deBcp = (amount: number, dia: string, o: Partial<TxRow> = {}) => ({ ...tx(amount, dia), account_ref: id("a-BCP"), ...o });
    w.supabase.seed("tx_items", ana, [
      { ...deBcp(3000, "2026-11-01"), amount: 3000, amount_in_preferred_currency: 3000, balance_adjustment_type: "initial_balance" },
      { ...deBcp(0, "2027-01-02"), amount: -500, amount_in_preferred_currency: -500, scheduled_payment_ref: id("p-Alquiler") },
      { ...deBcp(0, "2027-01-28"), amount: -200, amount_in_preferred_currency: -200 },
    ]);
    await w.socialLogin(ana);
  });

  it.each(["semana", "7dias", "30dias", "mes", "pasado", "anio", "anio_pasado", "todo", "2027-01-10_2027-01-12"])("%s: lo pagado el día 2 no sale vencido, y falta lo mismo en todos", async (periodo) => {
    const { hoja } = await leer(periodo);
    expect(hoja.compromisos.vencidos).toEqual([]);
    expect(hoja.compromisos).toMatchObject({ pendiente: 100, fechas_pendientes: 1, proximo: { nombre: "Internet", dia: "2027-01-22" } });
    expect(hoja.consejo.tipo).not.toBe("pagoVencido");
  });
  it("«hoy tienes» es el dinero de hoy; lo fechado después va aparte", async () => {
    expect((await leer("mes")).hoja.compromisos).toMatchObject({ saldo: 2500, diferencia_futura: -200 });
  });
  it("la fecha va sin el punto de la abreviatura, que la frase ya pone", () => {
    expect(dia("2026-12-02")).toBe("2 dic");
  });
});
