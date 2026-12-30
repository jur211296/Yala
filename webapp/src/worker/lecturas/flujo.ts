/**
 * Reportes › Flujo de caja (rediseño de la web, pieza 12): con cuánto cierra cada mes, real y estimado, con el plan que la
 * persona hizo en su iPhone. Solo lectura.
 *
 * Port de `CashFlowPlanViewModel.recalculate` y de `CashFlowProjectionCalculator.calculate`; el motor del mes está en
 * `flujoCalculo.ts`. `test/flujo.test.ts` compara mes a mes con lo que calcula la app (`mcp/test/golden/flujo-parity.json`).
 *
 * - Lo real son los movimientos de las cuentas que suman en el saldo del Panel; los promedios salen de todas las cuentas.
 * - Un mes pasado cierra con el saldo que había; el de hoy, con el saldo de hoy más lo que falta; los que vienen, con el
 *   cierre anterior más lo que entra menos lo que sale.
 * - `movio` es lo que movió el saldo sin ser ingreso ni gasto (transferencias, ajustes, grupos, ventas, tipo de cambio): con
 *   ella, empieza + entra − sale + movio = cierra.
 *
 * Lo que NO entra: los préstamos con personas. La app guarda qué pago es un préstamo solo en el teléfono y no lo sube a la
 * nube (ver `shared-core/src/logic/groups.ts`), así que su devolución con fecha no está aquí.
 *
 * SIN PERMISO de lectura sobre `cashflow_plans`, `cashflow_lines` y `cashflow_overrides`, `disponible: false`, como Metas.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { sumsInBalance } from "../../../../shared-core/src/logic/balances";
import { addDays, addMonths, daysInclusive, dayInZone, monthEnd, monthStart, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { convertOn, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import { NO_GROUP_ADJUSTMENT, saleRepaymentLegIds, type GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { paymentDatesInMonth, skipKey, skippedKeys, withLinkedDays, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { isIncomeOf, preferredAmount } from "../../../../shared-core/src/logic/summary";
import { num, round2, type TxRow } from "../../../../shared-core/src/logic/types";
import { hexColor, loadGroupAdjustment, loadLookup, loadRates, resolvePreferredCurrency, sfSymbol, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import {
  calcular,
  cambiosDe,
  esperado,
  estimar,
  importesPorLinea,
  metodoDe,
  type Lado,
  type Linea,
  type Metodo,
  type Movimiento,
  type Pendiente,
} from "./flujoCalculo";
import { sinPermiso } from "./metas";
import { calendarioDe } from "./registros";
import { calendarioDeVenta, modoDe } from "./ventasCuotas";
import { centimos } from "./cuotasCalculo";

// ─── La respuesta ──────────────────────────────────────────────────────────────────────────────────────────────

export type Motivo = "ajustes" | "transferencias" | "grupos" | "ventas" | "cambio";

/** Lo de una categoría, o de una línea sin categoría, en un mes. */
export interface Fila {
  id: string;
  /** `null`: lo que no está en el plan («Otros»), o sin categoría dentro de él. */
  nombre: string | null;
  icono: string | null;
  color: string | null;
  real: number;
  /** Lo que se estima que falta. */
  falta: number;
  /** Lo que se planeó, o `null` si no está en el plan. */
  plan: number | null;
}

export interface FilaOtros extends Fila {
  /** De qué categorías es. */
  dentro: Fila[];
  /** De `falta`, lo que se suele gastar sin repetirse: no es de ninguna categoría. */
  variable: number;
}

export interface MesDelFlujo {
  mes: Day;
  tipo: "real" | "hoy" | "estimado";
  /** `null` si ninguna cuenta suma en el saldo. */
  empieza: number | null;
  entro: number;
  falta_entrar: number;
  salio: number;
  falta_salir: number;
  /** Lo que movió el saldo sin ser ingreso ni gasto, por motivo; sin los que van en cero. */
  movio: { motivo: Motivo; importe: number }[];
  cierra: number | null;
  ingresos: Fila[];
  gastos: Fila[];
  /** «Otros»: lo que no está en el plan. `null` si la persona lo ocultó en su plan. */
  otros_ingresos: FilaOtros | null;
  otros_gastos: FilaOtros | null;
}

export interface FlujoDeCaja {
  /** Falso si la nube no deja leer el plan. */
  disponible: boolean;
  /** Falso si la persona todavía no hizo su plan en el iPhone. */
  hay_plan: boolean;
  divisa: string;
  hoy: Day;
  saldo_hoy: number | null;
  /** De lo que planeó gastar este mes, qué parte lleva, en %. */
  llevas: number | null;
  /** Alguna cifra se convirtió sin la cotización exacta de su día. */
  aproximado: boolean;
  meses: MesDelFlujo[];
  /** Movimientos en una divisa que la app no reconoce: no suman. */
  sin_convertir: number;
  incompleto: boolean;
}

// ─── Las filas de la nube ──────────────────────────────────────────────────────────────────────────────────────

type Numero = number | string | null;

export interface PlanRow {
  sync_id: string;
  default_months_ahead: number | null;
  default_months_back: number | null;
  show_other_expenses: boolean | null;
  created_at: string | null;
}

export interface LineaRow {
  sync_id: string;
  name: string | null;
  is_income: boolean | null;
  sort_order: number | null;
  is_enabled: boolean | null;
  estimation_method: string | null;
  manual_amount: Numero;
  custom_months_raw: string[] | string | null;
  amount_changes_raw: string | null;
  scheduled_payment_ids_raw: string | null;
  limit_extra_amount: Numero;
  limit_currency_code: string | null;
  limit_foreign_amount: Numero;
  category_ref: string | null;
  subcategory_ref: string | null;
  scheduled_payment_ref: string | null;
  plan_ref: string | null;
}

export interface CambioRow {
  sync_id: string;
  month_key: string | null;
  amount: Numero;
  line_ref: string | null;
}

export interface PagoRow extends ScheduleRow {
  group_zone_id: string | null;
  sale_total: Numero;
  sale_installment_count: number | null;
  sale_first_due_date: string | null;
  sale_counts_as: string | null;
}

const COLS_PLAN = "sync_id,default_months_ahead,default_months_back,show_other_expenses,created_at";
const COLS_LINEA =
  "sync_id,name,is_income,sort_order,is_enabled,estimation_method,manual_amount,custom_months_raw,amount_changes_raw,scheduled_payment_ids_raw," +
  "limit_extra_amount,limit_currency_code,limit_foreign_amount,category_ref,subcategory_ref,scheduled_payment_ref,plan_ref";
const COLS_CAMBIO = "sync_id,month_key,amount,line_ref";
const COLS_PAGO = `${COLUMNS.scheduledCalendar},group_zone_id,sale_total,sale_installment_count,sale_first_due_date,sale_counts_as`;
const POR_ID: [string, string] = ["order", "sync_id.asc"];

/** Las de la app sin plan guardado (`CashFlowPlan`). */
const MESES_ADELANTE = 6;
const MESES_ATRAS = 3;
/** Un plan ilegible no pide mil meses. La app ofrece hasta 12. */
const TOPE_DE_MESES = 24;

const PREF_APAGADOS = "cashFlowFutureExcludedFixed";
const PREF_GRUPOS = "includeGroupsInPanelTotal";

// ─── El cálculo ────────────────────────────────────────────────────────────────────────────────────────────────

export interface Leido {
  ahora: Date;
  tz: string;
  hoy: Day;
  primerDia: 1 | 2;
  divisa: string;
  plan: PlanRow;
  /** Las del plan, también las apagadas. */
  lineas: LineaRow[];
  cambios: CambioRow[];
  /** Todos los pagos planificados, con las ventas en cuotas. */
  pagos: PagoRow[];
  /** Todos los movimientos de la persona. */
  txs: TxRow[];
  lookup: Lookup;
  rates: RateBook;
  grupos: GroupAdjustment;
  /** «Grupos en el total» del Panel. */
  conGrupos: boolean;
  excluidos: ReadonlySet<string>;
}

const id = (v: string | null | undefined) => v?.trim().toLowerCase() || null;
const lista = (v: string[] | string | null | undefined) => (Array.isArray(v) ? v.map(String) : (v ?? "").split(",")).map((x) => x.trim()).filter(Boolean);
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

/** Los pagos de una línea «por pagos»: su lista y, sin ella, el de antes (`CashFlowLine.scheduledPaymentIDs`). */
function pagosDe(l: LineaRow): string[] {
  const suyos = l.scheduled_payment_ids_raw === null || l.scheduled_payment_ids_raw === undefined ? [l.scheduled_payment_ref] : l.scheduled_payment_ids_raw.split(",");
  return [...new Set(suyos.map(id).filter((x): x is string => x !== null && UUID.test(x)))];
}

interface Tasa {
  factor: number;
  aproximada: boolean;
}

/**
 * Cuánto vale una divisa en cada mes (`FlujoTasaDelMes`): en un mes cerrado, el promedio de sus días con cotización exacta;
 * en el de hoy, el de los días que van; en los que vienen, la última, aproximada.
 */
function tasasPorMes({ rates, divisa, hoy, tz, ahora }: Pick<Leido, "rates" | "divisa" | "hoy" | "tz" | "ahora">): (codigo: string, mes: Day) => Tasa {
  const ultima = (codigo: string) => convertOn(1, codigo, divisa, utcDateKey(ahora)!, rates)?.value ?? 0;
  const hechas = new Map<string, Tasa>();
  const calcularTasa = (codigo: string, mes: Day): Tasa => {
    if (codigo === divisa) return { factor: 1, aproximada: false };
    if (mes > monthStart(hoy)) return { factor: ultima(codigo), aproximada: true };
    const dias = mes === monthStart(hoy) ? Number(hoy.slice(8, 10)) : daysInclusive(mes, monthEnd(mes));
    const porCalidad = { exact: [] as number[], carried: [] as number[], static: [] as number[] };
    for (let i = 0; i < dias; i++) {
      const mediodia = new Date(zonedDayStartUtc(addDays(mes, i), tz).getTime() + 12 * 3_600_000);
      const c = convertOn(1, codigo, divisa, utcDateKey(mediodia)!, rates);
      if (c && c.value > 0) porCalidad[c.quality].push(c.value);
    }
    const media = (v: number[]) => v.reduce((a, b) => a + b, 0) / v.length;
    if (porCalidad.exact.length) return { factor: media(porCalidad.exact), aproximada: false };
    return { factor: porCalidad.carried.length ? media(porCalidad.carried) : ultima(codigo), aproximada: true };
  };
  return (codigo, mes) => {
    const clave = `${codigo}|${mes}`;
    const t = hechas.get(clave) ?? calcularTasa(codigo, mes);
    hechas.set(clave, t);
    return t;
  };
}

/** Lo planeado de cada línea en cada mes, y si alguno lleva una tasa dudosa. */
function limites(l: Leido, lineas: readonly LineaRow[], motor: readonly Linea[], historia: readonly Movimiento[], meses: readonly Day[]) {
  const { divisa, hoy, tz, primerDia } = l;
  const tasa = tasasPorMes(l);
  const porLinea = importesPorLinea(historia, motor);
  const pagoPorId = new Map(l.pagos.map((p) => [p.sync_id.toLowerCase(), p]));
  const cambios = new Map<string, CambioRow[]>();
  for (const c of l.cambios) {
    const k = `${id(c.line_ref)}|${c.month_key}`;
    cambios.set(k, [...(cambios.get(k) ?? []), c]);
  }
  let aproximado = false;

  const porPagos = (r: LineaRow, ids: readonly string[], mes: Day): number | null => {
    let [total, dudoso, hay] = [0, 0, false];
    for (const p of ids.map((x) => pagoPorId.get(x))) {
      if (!p) continue;
      hay = true;
      if (p.is_active === false || (p.end_date && dayInZone(p.end_date, tz) < mes)) continue;
      const t = tasa(p.currency_code || divisa, mes);
      const suyo = Math.abs(num(p.amount) ?? 0) * paymentDatesInMonth(p, mes, tz, primerDia, hoy).length * t.factor;
      total += suyo;
      if (t.aproximada) dudoso += suyo;
    }
    const extra = Math.max(num(r.limit_extra_amount) ?? 0, 0);
    if (!hay && extra === 0) return null;
    if (dudoso > 0 && marksApproximate(dudoso, total + extra)) aproximado = true;
    return total + extra;
  };

  const estimado = (r: LineaRow, metodo: Metodo, mes: Day): number => {
    const manual = num(r.manual_amount) ?? 0;
    // Hacia atrás se mira desde el mes que se estima, y los que vienen, desde el de hoy.
    const desde = mes < monthStart(hoy) ? mes : monthStart(hoy);
    const totalDe = (m: Day) => porLinea.get(r.sync_id.toLowerCase())?.get(m) ?? 0;
    if (metodo === "scheduled") return porPagos(r, pagosDe(r), mes) ?? manual;
    if (metodo === "manual") {
      const monto = num(r.limit_foreign_amount);
      if (!r.limit_currency_code || monto === null) return manual;
      const t = tasa(r.limit_currency_code, mes);
      if (t.aproximada) aproximado = true;
      return Math.abs(monto) * t.factor;
    }
    if (!r.category_ref && !r.subcategory_ref) return 0;
    if (metodo === "custom") {
      const elegidos = lista(r.custom_months_raw).filter((m) => /^\d{4}-(0[1-9]|1[0-2])$/.test(m));
      return elegidos.length ? elegidos.reduce((a, m) => a + totalDe(`${m}-01`), 0) / elegidos.length : 0;
    }
    return estimar(metodo, desde, totalDe);
  };

  const out = new Map<string, number>();
  for (const r of lineas) {
    const linea = r.sync_id.toLowerCase();
    const desdeUnMes = cambiosDe(r.amount_changes_raw);
    for (const mes of meses) {
      const clave = mes.slice(0, 7);
      // Dos ajustes del mismo mes: gana el de identificador menor, como en la app.
      const ajuste = (cambios.get(`${linea}|${clave}`) ?? []).sort((a, b) => (a.sync_id < b.sync_id ? -1 : 1))[0];
      const cambio = desdeUnMes.filter((c) => c.mes <= clave).at(-1);
      out.set(`${linea}|${mes}`, ajuste ? (num(ajuste.amount) ?? 0) : cambio ? cambio.monto : estimado(r, metodoDe(r.estimation_method), mes));
    }
  }
  return { limite: (linea: string, mes: Day) => out.get(`${linea}|${mes}`) ?? 0, aproximado: () => aproximado };
}

/** Los pagos planificados que faltan, y las cuotas por cobrar de las ventas. */
function porVenir(l: Leido, enSaldo: ReadonlySet<string> | null, ultimo: Day): { pendientes: Pendiente[]; devoluciones: { mes: Day; importe: number }[]; aproximado: boolean } {
  const { hoy, tz, primerDia, divisa, rates, ahora } = l;
  const pendientes: Pendiente[] = [];
  const devoluciones: { mes: Day; importe: number }[] = [];
  let aproximado = false;
  const manana = addDays(hoy, 1);
  const inicio = monthStart(hoy);
  const fin = monthEnd(ultimo);
  const meses: Day[] = [];
  for (let m = inicio; m <= fin; m = addMonths(m, 1)) meses.push(m);
  const pagados = new Set<string>();
  const cobrado = new Map<string, number>();
  for (const tx of l.txs) {
    const pago = id(tx.scheduled_payment_ref);
    if (!pago) continue;
    if (tx.date) pagados.add(`${pago}|${dayInZone(tx.date, tz)}`);
    cobrado.set(pago, (cobrado.get(pago) ?? 0) + centimos(Math.max(0, num(tx.amount) ?? 0)));
  }
  for (const p of l.pagos) {
    const pago = p.sync_id.toLowerCase();
    const cuenta = id(p.account_ref);
    const suma = enSaldo === null || (cuenta !== null && enSaldo.has(cuenta));
    if (!suma) continue;
    const total = num(p.sale_total);
    if (total !== null) {
      const cuotas = p.sale_installment_count ?? 0;
      if (total <= 0 || cuotas <= 0 || !p.sale_first_due_date) continue;
      const modo = modoDe(p.sale_counts_as);
      if (modo === "devolucion" && enSaldo === null) continue;
      const venta = { total, cuotas, primera: dayInZone(p.sale_first_due_date, tz), cobrado: (cobrado.get(pago) ?? 0) / 100 };
      for (const c of calendarioDeVenta(venta, hoy)) {
        // Lo atrasado se espera hoy.
        const dia = c.fecha > hoy ? c.fecha : hoy;
        if (c.falta <= 0 || dia > fin) continue;
        const codigo = p.currency_code ?? "USD";
        const importe = codigo === divisa ? c.falta : (convertOn(c.falta, codigo, divisa, utcDateKey(zonedDayStartUtc(dia, tz))!, rates)?.value ?? 0);
        if (modo === "devolucion") {
          devoluciones.push({ mes: monthStart(dia), importe });
          if (codigo !== divisa) aproximado = true;
        } else pendientes.push({ mes: monthStart(dia), pago, categoria: null, subcategoria: null, esIngreso: true, importe });
      }
      continue;
    }
    if (p.is_active === false || p.group_zone_id !== null || !p.next_due_date || manana > fin) continue;
    const importe = convertOn(Math.abs(num(p.amount) ?? 0), p.currency_code ?? "USD", divisa, utcDateKey(ahora)!, rates)?.value ?? 0;
    if (importe <= 0) continue;
    const primero = dayInZone(p.next_due_date, tz);
    const ultimoPago = p.last_paid_date ? dayInZone(p.last_paid_date, tz) : null;
    const saltadas = skippedKeys(p);
    const sub = l.lookup.subcategories.get(id(p.subcategory_ref) ?? "");
    for (const d of meses.flatMap((m) => paymentDatesInMonth(p, m, tz, primerDia, hoy))) {
      if (d < primero || d > fin || saltadas.has(skipKey(d, tz)) || pagados.has(`${pago}|${d}`) || (ultimoPago && d <= ultimoPago)) continue;
      pendientes.push({
        // Lo vencido se espera mañana.
        mes: monthStart(d > hoy ? d : manana),
        pago,
        categoria: sub && l.lookup.categories.has(sub.category_ref ?? "") ? sub.category_ref : null,
        subcategoria: sub?.sync_id ?? null,
        esIngreso: p.transaction_type === "income",
        importe,
      });
    }
  }
  return { pendientes, devoluciones, aproximado };
}

export function calcularFlujo(l: Leido): Omit<FlujoDeCaja, "disponible" | "hay_plan" | "incompleto"> {
  const { hoy, tz, divisa, lookup, rates, grupos } = l;
  const mesDeHoy = monthStart(hoy);
  const entre = (v: number | null, deFabrica: number) => Math.min(Math.max(v ?? deFabrica, 0), TOPE_DE_MESES);
  const atras = entre(l.plan.default_months_back, MESES_ATRAS);
  const meses = Array.from({ length: atras + entre(l.plan.default_months_ahead, MESES_ADELANTE) + 1 }, (_, i) => addMonths(mesDeHoy, i - atras));
  const primero = meses[0]!;

  // Las cuentas del saldo del Panel. Sin ninguna, todos los movimientos y sin saldo.
  const cuentas = [...lookup.accounts.values()].filter((a) => sumsInBalance(a) && (l.conGrupos || a.is_system_account !== true));
  const enSaldo = cuentas.length ? new Set(cuentas.map((a) => a.sync_id)) : null;

  let sinConvertir = 0;
  let aproximado = false;
  const historia: Movimiento[] = [];
  const movimientos: Movimiento[] = [];
  const diaDe = new Map<TxRow, Day>();
  for (const tx of l.txs) {
    if (!tx.date) continue;
    const dia = dayInZone(tx.date, tz);
    diaDe.set(tx, dia);
    if (tx.balance_adjustment_type || grupos.isSuppressed(tx)) continue;
    const suya = enSaldo === null || (tx.account_ref !== null && enSaldo.has(tx.account_ref));
    const importe = preferredAmount(tx, divisa, rates, grupos);
    if (!importe) {
      sinConvertir += 1;
      continue;
    }
    const categoria = categoryOf(lookup, tx);
    const esIngreso = isIncomeOf(categoria, tx);
    const m: Movimiento = {
      mes: monthStart(dia),
      dia: Number(dia.slice(8, 10)),
      importe: esIngreso ? importe.value : -importe.value,
      esIngreso,
      categoria: categoria?.sync_id ?? null,
      subcategoria: tx.subcategory_ref && lookup.subcategories.has(tx.subcategory_ref) ? tx.subcategory_ref : null,
      pago: id(tx.scheduled_payment_ref),
      fechado: dia > hoy,
      nota: tx.note,
    };
    historia.push(m);
    if (!suya) continue;
    movimientos.push(m);
    if (importe.approximate > 0) aproximado = true;
  }

  const encendidas = l.lineas
    .filter((r) => r.is_enabled !== false)
    .sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0) || (a.sync_id < b.sync_id ? -1 : 1));
  const lineas = encendidas.map((r): Linea => {
    const sub = lookup.subcategories.get(r.subcategory_ref ?? "");
    const cat = lookup.categories.get(r.category_ref ?? "") ?? lookup.categories.get(sub?.category_ref ?? "");
    return {
      id: r.sync_id.toLowerCase(),
      nombre: r.name?.trim() ?? "",
      esIngreso: r.is_income === true,
      categoria: cat?.sync_id ?? null,
      subcategoria: sub?.sync_id ?? null,
      pagos: metodoDe(r.estimation_method) === "scheduled" ? pagosDe(r) : [],
    };
  });
  const planeado = limites(l, encendidas, lineas, historia, meses);
  const venir = porVenir(l, enSaldo, meses.at(-1)!);
  const calculado = calcular({
    meses,
    mesEnCurso: mesDeHoy,
    quedanDias: hoy < monthEnd(hoy),
    lineas,
    limite: planeado.limite,
    movimientos,
    historia,
    pendientes: venir.pendientes,
    excluidos: l.excluidos,
  });

  const saldo = saldos(l, enSaldo, diaDe);
  const explicado = loQueMovio(l, enSaldo, diaDe, primero);
  const saldoHoy = saldo && saldo(addDays(hoy, 1));
  let anterior = saldo && saldo(primero);
  const plan = planPorMes(lineas, lookup, l.pagos, l.plan.show_other_expenses !== false);
  const salida = calculado.map((m): MesDelFlujo => {
    const tipo = m.mes < mesDeHoy ? "real" : m.mes === mesDeHoy ? "hoy" : "estimado";
    const { ingresos: i, gastos: g } = m;
    const devuelto = tipo === "real" ? 0 : venir.devoluciones.filter((d) => d.mes === m.mes).reduce((a, d) => a + d.importe, 0);
    const empieza = tipo === "hoy" ? saldo && saldo(mesDeHoy) : anterior;
    const cierra =
      tipo === "real"
        ? saldo && saldo(addMonths(m.mes, 1))
        : tipo === "hoy"
          ? saldoHoy !== null && saldoHoy + (i.total - i.real) - (g.total - g.real) + devuelto
          : anterior !== null && anterior + i.total - g.total + devuelto;
    const cierre = cierra === false ? null : cierra;
    anterior = cierre;
    let movio: MesDelFlujo["movio"] = [];
    if (empieza !== null && cierre !== null) {
      const x = { ...(explicado.get(m.mes) ?? { ajustes: 0, transferencias: 0, grupos: 0, ventas: 0 }) };
      x.ventas += devuelto;
      const cambio = cierre - (empieza + i.total - g.total) - (x.ajustes + x.transferencias + x.grupos + x.ventas);
      movio = Object.entries({ ...x, cambio })
        .map(([motivo, importe]) => ({ motivo: motivo as Motivo, importe: round2(importe) }))
        .filter((f) => f.importe !== 0);
    }
    return {
      mes: m.mes,
      tipo,
      empieza: empieza === null ? null : round2(empieza),
      entro: round2(i.real),
      falta_entrar: round2(i.total - i.real),
      salio: round2(g.real),
      falta_salir: round2(g.total - g.real),
      movio,
      cierra: cierre === null ? null : round2(cierre),
      ...plan(i, "ingresos"),
      ...plan(g, "gastos"),
    } as MesDelFlujo;
  });

  const este = calculado.find((m) => m.mes === mesDeHoy)?.gastos.lineas;
  const planeadoHoy = [...(este?.values() ?? [])].reduce((a, x) => a + x.limite, 0);
  const llevado = [...(este?.values() ?? [])].reduce((a, x) => a + x.real, 0);
  return {
    divisa,
    hoy,
    saldo_hoy: saldoHoy === null ? null : round2(saldoHoy),
    llevas: planeadoHoy > 0 ? Math.trunc((llevado / planeadoHoy) * 100) : null,
    aproximado: aproximado || planeado.aproximado() || venir.aproximado,
    meses: salida,
    sin_convertir: sinConvertir,
  };
}

/**
 * El saldo justo antes de que empiece un día: todo lo que se movió antes en las cuentas del saldo, con la tasa del día de
 * antes (o la de ahora, si el corte es mañana).
 */
function saldos(l: Leido, enSaldo: ReadonlySet<string> | null, diaDe: ReadonlyMap<TxRow, Day>): ((antesDe: Day) => number) | null {
  if (!enSaldo) return null;
  const suyos = l.txs.filter((tx) => tx.account_ref !== null && enSaldo.has(tx.account_ref));
  return (antesDe) => {
    const porDivisa = new Map<string, number>();
    for (const tx of suyos) {
      const dia = diaDe.get(tx);
      if (dia !== undefined && dia >= antesDe) continue;
      const codigo = (tx.currency_code ?? "USD").toUpperCase();
      porDivisa.set(codigo, (porDivisa.get(codigo) ?? 0) + (num(tx.amount) ?? 0));
    }
    const cierre = addDays(antesDe, -1);
    const tasa = cierre >= l.hoy ? utcDateKey(l.ahora)! : cierre;
    return [...porDivisa].reduce((a, [codigo, importe]) => a + (codigo === l.divisa ? importe : (convertOn(importe, codigo, l.divisa, tasa, l.rates)?.value ?? 0)), 0);
  };
}

/** Lo que movió el saldo hasta hoy sin ser ingreso ni gasto (`FlujoPartidaDeSaldo.explicadoPorMes`). */
function loQueMovio(l: Leido, enSaldo: ReadonlySet<string> | null, diaDe: ReadonlyMap<TxRow, Day>, desde: Day) {
  const out = new Map<Day, Record<Exclude<Motivo, "cambio">, number>>();
  const deVentas = saleRepaymentLegIds(l.txs, l.pagos.map((p) => ({ sync_id: p.sync_id, sale_total: p.sale_total, sale_counts_as: p.sale_counts_as })));
  for (const tx of l.txs) {
    const dia = diaDe.get(tx);
    if (!dia || dia < desde || dia > l.hoy || !tx.account_ref || !enSaldo?.has(tx.account_ref)) continue;
    const suprimida = l.grupos.isSuppressed(tx);
    if (!tx.balance_adjustment_type && !suprimida && !l.grupos.isAdjusted(tx)) continue;
    const entero = preferredAmount(tx, l.divisa, l.rates, NO_GROUP_ADJUSTMENT)?.value ?? 0;
    const x = out.get(monthStart(dia)) ?? { ajustes: 0, transferencias: 0, grupos: 0, ventas: 0 };
    if (tx.balance_adjustment_type === "transfer") x.transferencias += entero;
    else if (tx.balance_adjustment_type) x.ajustes += entero;
    else if (deVentas.has(tx.sync_id)) x.ventas += entero;
    else if (suprimida) x.grupos += entero;
    else x.grupos += entero - (preferredAmount(tx, l.divisa, l.rates, l.grupos)?.value ?? 0);
    out.set(monthStart(dia), x);
  }
  return out;
}

/** Las filas de un lado: una por categoría del plan, una por línea sin categoría y «Otros». */
function planPorMes(lineas: readonly Linea[], lookup: Lookup, pagos: readonly PagoRow[], conOtros: boolean) {
  // Un registro con subcategoría y sin categoría cae en «Sin categoría», salvo que un pago planificado nombre esa
  // subcategoría. Es lo que hace la app.
  const nombradas = new Set(pagos.filter((p) => num(p.sale_total) === null).map((p) => id(p.subcategory_ref)));
  const cara = (categoria: string | null) => {
    const c = (categoria ? lookup.categories.get(categoria) : undefined) as { name: string | null; icon_name?: unknown; color_hex?: unknown } | undefined;
    return { nombre: c ? (c.name?.trim() ?? "") : null, icono: sfSymbol(c?.icon_name), color: hexColor(c?.color_hex) };
  };
  const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);
  return (lado: Lado, cual: "ingresos" | "gastos") => {
    const deGrupo = new Set(lado.grupos.flatMap((g) => g.lineas));
    const filas: Fila[] = lado.grupos.map((g) => {
      const suyas = g.lineas.map((x) => lado.lineas.get(x)!);
      const real = suma(suyas.map((x) => x.real)) + g.sinSub.real;
      const total = suma(suyas.map(esperado)) + esperado({ ...g.sinSub, falta: 0 });
      return { id: `c:${g.categoria}`, ...cara(g.categoria), real: round2(real), falta: round2(total - real), plan: round2(suma(suyas.map((x) => x.limite))) };
    });
    for (const l of lineas) {
      const x = lado.lineas.get(l.id);
      if (x && !deGrupo.has(l.id)) filas.push({ id: `l:${l.id}`, nombre: l.nombre, icono: null, color: null, real: round2(x.real), falta: round2(esperado(x) - x.real), plan: round2(x.limite) });
    }
    const dentro = new Map<string | null, Fila>();
    for (const p of lado.otros.partidas) {
      const sub = p.base.startsWith("s:") ? p.base.slice(2) : null;
      const c = p.categoria ?? (sub && nombradas.has(sub) ? (lookup.subcategories.get(sub)?.category_ref ?? null) : null);
      const f = dentro.get(c) ?? { id: `o:${c ?? "n"}`, ...cara(c), real: 0, falta: 0, plan: null };
      f.real += p.real;
      f.falta += p.programado + p.proyectado;
      dentro.set(c, f);
    }
    const o = lado.otros;
    const otros: FilaOtros = {
      id: "otros",
      nombre: null,
      icono: null,
      color: null,
      real: round2(o.real),
      falta: round2(esperado(o) - o.real),
      plan: null,
      variable: round2(o.faltaVariable),
      dentro: [...dentro.values()].map((f) => ({ ...f, real: round2(f.real), falta: round2(f.falta) })).sort((a, b) => b.real + b.falta - a.real - a.falta),
    };
    return { [cual]: filas, [`otros_${cual}`]: conOtros ? otros : null };
  };
}

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

/** La lista JSON de claves apagadas (`FlujoFijosAFuturo.decodificar`). Lo ilegible es ninguna. */
export function apagados(raw: string | null | undefined): Set<string> {
  try {
    const v: unknown = JSON.parse(raw || "[]");
    return new Set(Array.isArray(v) && v.every((x) => typeof x === "string") ? v : []);
  } catch {
    return new Set();
  }
}

export async function flujoDeCaja(ctx: ToolContext): Promise<FlujoDeCaja> {
  const { reader } = ctx;
  const planP = Promise.all([
    reader.all<PlanRow>("cashflow_plans", [["select", COLS_PLAN], NOT_DELETED, POR_ID]),
    reader.all<LineaRow>("cashflow_lines", [["select", COLS_LINEA], NOT_DELETED, POR_ID]),
    reader.all<CambioRow>("cashflow_overrides", [["select", COLS_CAMBIO], NOT_DELETED, POR_ID]),
  ]);
  planP.catch(() => undefined);
  const cal = await calendarioDe(ctx);
  const vacio: FlujoDeCaja = {
    disponible: true,
    hay_plan: false,
    divisa: resolvePreferredCurrency(cal.prefs, []).code,
    hoy: cal.hoy,
    saldo_hoy: null,
    llevas: null,
    aproximado: false,
    meses: [],
    sin_convertir: 0,
    incompleto: false,
  };
  let leido;
  try {
    leido = await planP;
  } catch (e) {
    if (sinPermiso(e)) return { ...vacio, disponible: false };
    throw e;
  }
  const [planes, lineas, cambios] = leido;
  // La app usa uno solo. Con más de uno (dos teléfonos que crearon el suyo), el más antiguo.
  const plan = [...planes.rows].sort((a, b) => (a.created_at ?? "").localeCompare(b.created_at ?? ""))[0];
  if (!plan) return vacio;

  const [prefs, lookup, pagos, txs] = await Promise.all([
    reader.all<{ key: string; value: string | null }>("user_preferences", [["select", "key,value"], ["key", `in.(${PREF_APAGADOS},${PREF_GRUPOS})`], ["order", "key.asc"]]),
    loadLookup(ctx),
    reader.all<PagoRow>("scheduled_payments", [["select", COLS_PAGO], NOT_DELETED, POR_ID]),
    reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["order", "date.desc,sync_id.desc"]]),
  ]);
  const divisa = resolvePreferredCurrency(cal.prefs, [...lookup.accounts.values()].map((a) => a.currency_code)).code;
  const primera = txs.rows.reduce((a, t) => (t.date && t.date.slice(0, 10) < a ? t.date.slice(0, 10) : a), todayUtcKey(ctx));
  const hayOtra =
    txs.rows.some((t) => (t.currency_code ?? "USD") !== divisa || (t.preferred_currency_code ?? "PEN") !== divisa) ||
    pagos.rows.some((p) => p.currency_code !== divisa) ||
    lineas.rows.some((r) => r.limit_currency_code && r.limit_currency_code !== divisa);
  const rates = await loadRates(ctx, hayOtra ? addDays(primera, -1) : todayUtcKey(ctx), todayUtcKey(ctx));
  const grupos = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const pref = new Map(prefs.rows.map((r) => [r.key, r.value]));
  return {
    disponible: true,
    hay_plan: true,
    ...calcularFlujo({
      ahora: ctx.now,
      ...cal,
      divisa,
      plan,
      lineas: lineas.rows.filter((r) => r.plan_ref === plan.sync_id),
      cambios: cambios.rows,
      pagos: withLinkedDays(pagos.rows, txs.rows, cal.tz),
      txs: txs.rows,
      lookup,
      rates,
      grupos,
      conGrupos: pref.get(PREF_GRUPOS) !== "false",
      excluidos: apagados(pref.get(PREF_APAGADOS)),
    }),
    incompleto: txs.truncated || pagos.truncated || lineas.truncated || cambios.truncated,
  };
}
