/**
 * Reportes › Flujo de caja (rediseño de la web, pieza 12): con cuánto cierra cada mes, real y estimado, con el plan de la
 * persona. Aquí solo se lee; el plan se crea y se cambia en `../escrituraFlujo.ts`.
 *
 * Port de `CashFlowPlanViewModel.recalculate` y de `CashFlowProjectionCalculator.calculate`; el motor del mes está en
 * `flujoCalculo.ts`. `test/flujo.test.ts` compara mes a mes con lo que calcula la app (`mcp/test/golden/flujo-parity.json`).
 *
 * - Lo real son los movimientos de las cuentas que suman en el saldo del Panel; los promedios salen de todas las cuentas.
 * - Un mes pasado cierra con el saldo que había; el de hoy, con el saldo de hoy más lo que falta; los que vienen, con el
 *   cierre anterior más lo que entra menos lo que sale.
 * - `movio` es lo que movió el saldo sin ser ingreso ni gasto (transferencias, ajustes, grupos, ventas, devoluciones, tipo de cambio): con
 *   ella, empieza + entra − sale + movio = cierra.
 *
 * Cada categoría trae sus líneas (`Fila.lineas`), y cada línea lo que la explica: sus pagos, su moneda y cómo cierra el mes.
 * El detalle de una línea —sus registros, sus seis meses— se lee aparte (`flujoLinea.ts`).
 *
 * Aparte van la devolución de los préstamos con personas (`flujoPrestamos.ts`), que suma o resta en su mes si tiene fecha, y lo
 * que solo informa: el aporte a las metas y el pago de las tarjetas (`flujoExtras.ts`).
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
  claveEstable,
  esperado,
  explicar,
  importesPorLinea,
  metodoDe,
  repartir,
  type Estimacion,
  type Lado,
  type Linea,
  type LineaMes,
  type MesCalculado,
  type Movimiento,
  type Pendiente,
} from "./flujoCalculo";
import { metasDelFlujo, tarjetasDelFlujo, type MetasDelMes, type TarjetaDelMes } from "./flujoExtras";
import { leerPrestamos, prestamosEnFlujo, type FilaPrestamo, type LectorDePrestamos, type PrestamosLeidos } from "./flujoPrestamos";
import { haySuficiente, predecir, type Prediccion, type SinHistoria } from "./flujoPrediccion";
import { sinPermiso } from "./metas";
import { calendarioDe } from "./registros";
import { calendarioDeVenta, modoDe } from "./ventasCuotas";
import { centimos } from "./cuotasCalculo";

// ─── La respuesta ──────────────────────────────────────────────────────────────────────────────────────────────

export type Motivo = "ajustes" | "transferencias" | "grupos" | "ventas" | "devoluciones" | "prestamos" | "cambio";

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
  /** Las líneas del plan que suma: en una categoría, las suyas; en una línea sin categoría, ella. Sin esto, no está en el plan. */
  lineas?: FilaLinea[];
  /** Lo anotado en la categoría sin subcategoría, cuando el plan la lleva por subcategorías: no es de ninguna línea. */
  sin_sub?: number;
}

/** Una línea del plan en un mes (`CashFlowDetailLineRow`). */
export interface FilaLinea {
  /** `l:<línea>`. */
  id: string;
  nombre: string;
  icono: string | null;
  color: string | null;
  real: number;
  falta: number;
  plan: number;
  /** Lo planeado se convirtió con una tasa que no es la de sus días. */
  plan_aproximado: boolean;
  /** Lo real de cada subcategoría, en una línea por categoría con más de una. `null`: sin subcategoría. */
  partes: { nombre: string | null; real: number }[];
  /** Lo planeado en su moneda, si es otra. */
  original: Importe | null;
  /** Cuántos pagos planificados suma y si lleva un monto extra; `null` si es uno solo o no va por pagos. */
  pagos: { cuantos: number; extra: boolean } | null;
  /** Cómo cierra el mes en curso; solo en los gastos. */
  cierre: Cierre | null;
}

export interface Importe {
  importe: number;
  divisa: string;
}

/** `pagos`: lo que suman sus pagos planificados. `ritmo`: lo que llevas más lo que sueles gastar de aquí a fin de mes. */
export type Cierre = { tipo: "pagos"; cierre: number } | { tipo: "ritmo"; cierre: number; minimo: number; maximo: number; meses: number; poca_certeza: boolean };

/** Los límites del mes que vienen de otra moneda (`convertedLimitsNote`). */
export interface Convertidos {
  cuantos: number;
  /** La moneda y su tasa del mes, si es una sola. */
  divisa: string | null;
  tasa: number | null;
  aproximada: boolean;
}

export interface FilaOtros extends Fila {
  /** De qué categorías es. */
  dentro: Fila[];
  /** De `falta`, lo que se suele gastar sin repetirse: no es de ninguna categoría. */
  variable: number;
  /** Lo mismo que `dentro`, por subcategoría: lo que se agrega al plan y lo que se considera a futuro. */
  partidas: PartidaDeOtros[];
  /** Con menos de tres meses completos de registros todavía no se distingue lo que se repite. */
  detecta: boolean;
}

/** Una fila de «Gastos no considerados» (`OtherSubcategoryItem`). */
export interface PartidaDeOtros {
  id: string;
  /** `madre`: lo anotado en una categoría con subcategorías, sin decir cuál. Solo las dos primeras se agregan al plan. */
  tipo: "subcategoria" | "categoria" | "madre" | "sin_categoria";
  /** La subcategoría o la categoría que se agrega. */
  ref: string | null;
  nombre: string | null;
  categoria: string | null;
  icono: string | null;
  color: string | null;
  real: number;
  /** Lo fechado por delante y los pagos planificados que faltan. */
  programado: number;
  proyectado: number;
  aislado: number;
  fijos: FijoDeOtros[];
}

export interface FijoDeOtros {
  /** La de «Considerar a futuro». */
  clave: string;
  /** El comercio, si es de uno. */
  comercio: string | null;
  monto: number;
  /** `null`: llega varias veces al mes. */
  dia: number | null;
  vistos: number;
  de: number;
  considerado: boolean;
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
  convertidos: Convertidos | null;
  /** Lo que falta devolver de cada préstamo. Con fecha, ya está en `falta_entrar` o `falta_salir`; sin fecha, solo se enseña. */
  prestamos: FilaPrestamo[];
  metas: MetasDelMes | null;
  tarjetas: TarjetaDelMes[];
}

export interface FlujoDeCaja {
  /** Falso si la nube no deja leer el plan. */
  disponible: boolean;
  /** Falso si la persona todavía no hizo su plan. */
  hay_plan: boolean;
  /** Cuántos meses enseña el plan. */
  horizonte: { adelante: number; atras: number };
  /** Falso si no se pudieron leer los préstamos con personas: el cierre puede ser otro. */
  prestamos_leidos: boolean;
  divisa: string;
  hoy: Day;
  saldo_hoy: number | null;
  /** De lo que planeó gastar este mes, qué parte lleva, en %. */
  llevas: number | null;
  /** Con menos de un mes completo de registros, desde qué día se dirá cómo cierra cada gasto. */
  prediccion_desde: Day | null;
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
const entreMeses = (v: number | null, deFabrica: number) => Math.min(Math.max(v ?? deFabrica, 0), TOPE_DE_MESES);

const PREF_APAGADOS = "cashFlowFutureExcludedFixed";
const PREF_GRUPOS = "includeGroupsInPanelTotal";

/** Un plan que aún no existe. */
const SIN_PLAN: PlanRow = { sync_id: "", default_months_ahead: null, default_months_back: null, show_other_expenses: true, created_at: null };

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
  /** Los préstamos con personas. Sin leer, `null`. */
  prestamos?: PrestamosLeidos | null;
}

export const id = (v: string | null | undefined) => v?.trim().toLowerCase() || null;
const lista = (v: string[] | string | null | undefined) => (Array.isArray(v) ? v.map(String) : (v ?? "").split(",")).map((x) => x.trim()).filter(Boolean);
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

/** Los pagos de una línea «por pagos»: su lista y, sin ella, el de antes (`CashFlowLine.scheduledPaymentIDs`). */
export function pagosDe(l: Pick<LineaRow, "scheduled_payment_ids_raw" | "scheduled_payment_ref">): string[] {
  const suyos = l.scheduled_payment_ids_raw === null || l.scheduled_payment_ids_raw === undefined ? [l.scheduled_payment_ref] : l.scheduled_payment_ids_raw.split(",");
  return [...new Set(suyos.map(id).filter((x): x is string => x !== null && UUID.test(x)))];
}

export interface Tasa {
  factor: number;
  aproximada: boolean;
  estado: "cerrado" | "en_curso" | "estimado";
}

/**
 * Cuánto vale una divisa en cada mes (`FlujoTasaDelMes`): en un mes cerrado, el promedio de sus días con cotización exacta;
 * en el de hoy, el de los días que van; en los que vienen, la última, aproximada.
 */
function tasasPorMes({ rates, divisa, hoy, tz, ahora }: Pick<Leido, "rates" | "divisa" | "hoy" | "tz" | "ahora">): (codigo: string, mes: Day) => Tasa {
  const ultima = (codigo: string) => convertOn(1, codigo, divisa, utcDateKey(ahora)!, rates)?.value ?? 0;
  const hechas = new Map<string, Tasa>();
  const calcularTasa = (codigo: string, mes: Day): Tasa => {
    const estado = mes > monthStart(hoy) ? "estimado" : mes === monthStart(hoy) ? "en_curso" : "cerrado";
    if (codigo === divisa) return { factor: 1, aproximada: false, estado };
    if (estado === "estimado") return { factor: ultima(codigo), aproximada: true, estado };
    const dias = mes === monthStart(hoy) ? Number(hoy.slice(8, 10)) : daysInclusive(mes, monthEnd(mes));
    const porCalidad = { exact: [] as number[], carried: [] as number[], static: [] as number[] };
    for (let i = 0; i < dias; i++) {
      const mediodia = new Date(zonedDayStartUtc(addDays(mes, i), tz).getTime() + 12 * 3_600_000);
      const c = convertOn(1, codigo, divisa, utcDateKey(mediodia)!, rates);
      if (c && c.value > 0) porCalidad[c.quality].push(c.value);
    }
    const media = (v: number[]) => v.reduce((a, b) => a + b, 0) / v.length;
    if (porCalidad.exact.length) return { factor: media(porCalidad.exact), aproximada: false, estado };
    return { factor: porCalidad.carried.length ? media(porCalidad.carried) : ultima(codigo), aproximada: true, estado };
  };
  return (codigo, mes) => {
    const clave = `${codigo}|${mes}`;
    const t = hechas.get(clave) ?? calcularTasa(codigo, mes);
    hechas.set(clave, t);
    return t;
  };
}

/** Un pago de una línea en un mes (`FlujoLimiteEnMoneda.PagoDelMes`). */
export interface PagoDelMes {
  id: string;
  pago: PagoRow | null;
  divisa: string;
  /** El importe de cada vez, en su moneda. */
  importe: number;
  veces: number;
  /** Lo que suma este mes, en la divisa del plan. */
  convertido: number;
  aproximado: boolean;
  estado: "suma" | "pausado" | "terminado" | "no_cae" | "no_esta";
}

/** De qué se compone un límite que no sale de los registros: sus pagos y su extra, o un monto fijo en otra moneda. */
export interface Desglose {
  monto: number;
  aproximado: boolean;
  pagos: PagoDelMes[];
  extra: number | null;
  /** Lo que se enseña como original: el monto fijo, o los pagos que suman si van todos en la misma moneda y no hay extra. */
  original: Importe | null;
  /** Las monedas distintas de la del plan que entran este mes, y la tasa si es una sola. */
  divisas: string[];
  tasa: Tasa | null;
}

/** Lo planeado de una línea en un mes y de dónde sale (`resolvePlanned`). */
export interface Planeado {
  monto: number;
  aproximado: boolean;
  /** Un ajuste solo de ese mes. */
  ajuste: boolean;
  /** El monto se cambió «desde» este mes. */
  desde: Day | null;
  desglose: Desglose | null;
  /** Los meses que miró, si sale de un método que mira la historia. */
  estimacion: Estimacion | null;
}
const NADA: Planeado = { monto: 0, aproximado: false, ajuste: false, desde: null, desglose: null, estimacion: null };

/** Lo planeado de cada línea en cada mes. */
export function limites(l: Leido, lineas: readonly LineaRow[], motor: readonly Linea[], historia: readonly Movimiento[], meses: readonly Day[]) {
  const { divisa, hoy, tz, primerDia } = l;
  const tasa = tasasPorMes(l);
  const porLinea = importesPorLinea(historia, motor);
  const pagoPorId = new Map(l.pagos.map((p) => [p.sync_id.toLowerCase(), p]));
  const cambios = new Map<string, CambioRow[]>();
  for (const c of l.cambios) {
    const k = `${id(c.line_ref)}|${c.month_key}`;
    cambios.set(k, [...(cambios.get(k) ?? []), c]);
  }

  const unPago = (x: string, mes: Day): PagoDelMes => {
    const p = pagoPorId.get(x);
    if (!p) return { id: x, pago: null, divisa, importe: 0, veces: 0, convertido: 0, aproximado: false, estado: "no_esta" };
    const codigo = p.currency_code || divisa;
    const importe = Math.abs(num(p.amount) ?? 0);
    const t = tasa(codigo, mes);
    const base = { id: x, pago: p, divisa: codigo, importe, aproximado: t.aproximada };
    if (p.is_active === false) return { ...base, veces: 0, convertido: 0, estado: "pausado" };
    if (p.end_date && dayInZone(p.end_date, tz) < mes) return { ...base, veces: 0, convertido: 0, estado: "terminado" };
    const veces = paymentDatesInMonth(p, mes, tz, primerDia, hoy).length;
    return { ...base, veces, convertido: importe * veces * t.factor, estado: veces > 0 ? "suma" : "no_cae" };
  };

  const porPagos = (r: LineaRow, mes: Day): Desglose | null => {
    const pagos = pagosDe(r).map((x) => unPago(x, mes));
    const extra = Math.max(num(r.limit_extra_amount) ?? 0, 0) || null;
    if (extra === null && pagos.every((p) => p.estado === "no_esta")) return null;
    const suman = pagos.filter((p) => p.estado === "suma");
    const monto = suman.reduce((a, p) => a + p.convertido, 0) + (extra ?? 0);
    const dudoso = suman.filter((p) => p.aproximado).reduce((a, p) => a + p.convertido, 0);
    const divisas = [...new Set(suman.map((p) => p.divisa))].filter((d) => d !== divisa);
    const unica = divisas.length === 1 ? divisas[0]! : null;
    return {
      monto,
      aproximado: dudoso > 0 && marksApproximate(dudoso, monto),
      pagos,
      extra,
      original: unica && extra === null && suman.every((p) => p.divisa === unica) ? { importe: suman.reduce((a, p) => a + p.importe * p.veces, 0), divisa: unica } : null,
      divisas,
      tasa: unica ? tasa(unica, mes) : null,
    };
  };

  /** Lo de una línea por pagos o de monto fijo en otra moneda, sin mirar si ese mes se ajustó a mano. */
  const desglose = (r: LineaRow, mes: Day): Desglose | null => {
    const metodo = metodoDe(r.estimation_method);
    if (metodo === "scheduled") return porPagos(r, mes);
    const fijo = num(r.limit_foreign_amount);
    if (metodo !== "manual" || !r.limit_currency_code || fijo === null || r.limit_currency_code === divisa) return null;
    const t = tasa(r.limit_currency_code, mes);
    return { monto: Math.abs(fijo) * t.factor, aproximado: t.aproximada, pagos: [], extra: null, original: { importe: Math.abs(fijo), divisa: r.limit_currency_code }, divisas: [r.limit_currency_code], tasa: t };
  };

  const porSuMetodo = (r: LineaRow, mes: Day): Planeado => {
    const de = desglose(r, mes);
    if (de) return { ...NADA, monto: de.monto, aproximado: de.aproximado, desglose: de };
    const metodo = metodoDe(r.estimation_method);
    // El monto fijo se escribió en la moneda que hoy es la del plan: vale tal cual.
    if (metodo === "manual" && r.limit_currency_code && num(r.limit_foreign_amount) !== null) return { ...NADA, monto: Math.abs(num(r.limit_foreign_amount)!) };
    if (metodo === "scheduled" || metodo === "manual") return { ...NADA, monto: num(r.manual_amount) ?? 0 };
    if (!r.category_ref && !r.subcategory_ref) return NADA;
    const totalDe = (m: Day) => porLinea.get(r.sync_id.toLowerCase())?.get(m) ?? 0;
    if (metodo === "custom") {
      const elegidos = lista(r.custom_months_raw).filter((m) => /^\d{4}-(0[1-9]|1[0-2])$/.test(m));
      const usados = elegidos.map((m): Day => `${m}-01`);
      const monto = usados.length ? usados.reduce((a, m) => a + totalDe(m), 0) / usados.length : 0;
      return { ...NADA, monto, estimacion: { monto, usados, aislados: [] } };
    }
    // Hacia atrás se mira desde el mes que se estima, y los que vienen, desde el de hoy.
    const estimacion = explicar(metodo, mes < monthStart(hoy) ? mes : monthStart(hoy), totalDe);
    return { ...NADA, monto: estimacion.monto, estimacion };
  };

  const out = new Map<string, Planeado>();
  for (const r of lineas) {
    const linea = r.sync_id.toLowerCase();
    const desdeUnMes = cambiosDe(r.amount_changes_raw);
    for (const mes of meses) {
      const clave = mes.slice(0, 7);
      // Dos ajustes del mismo mes: gana el de identificador menor, como en la app.
      const ajuste = (cambios.get(`${linea}|${clave}`) ?? []).sort((a, b) => (a.sync_id < b.sync_id ? -1 : 1))[0];
      const cambio = desdeUnMes.filter((c) => c.mes <= clave).at(-1);
      out.set(`${linea}|${mes}`, ajuste ? { ...NADA, monto: num(ajuste.amount) ?? 0, ajuste: true } : cambio ? { ...NADA, monto: cambio.monto, desde: `${cambio.mes}-01` } : porSuMetodo(r, mes));
    }
  }
  return {
    de: (linea: string, mes: Day) => out.get(`${linea}|${mes}`) ?? NADA,
    desglose,
    tasa,
    aproximado: [...out.values()].some((p) => p.aproximado),
  };
}

/** Un pago que falta, con el día en que se dibuja: el suyo, o mañana si es de hoy o ya venció. */
export interface PendienteConDia extends Pendiente {
  dia: Day;
  aproximado: boolean;
}

/** Los pagos planificados que faltan, y las cuotas por cobrar de las ventas. `cuenta`: qué pagos entran; sin él, los de las cuentas del saldo. */
export function porVenir(l: Leido, enSaldo: ReadonlySet<string> | null, ultimo: Day, cuenta?: (p: PagoRow) => boolean): { pendientes: PendienteConDia[]; devoluciones: { mes: Day; dia: Day; importe: number }[]; aproximado: boolean } {
  const { hoy, tz, primerDia, divisa, rates, ahora } = l;
  const pendientes: PendienteConDia[] = [];
  const devoluciones: { mes: Day; dia: Day; importe: number }[] = [];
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
    const suCuenta = id(p.account_ref);
    const suma = cuenta ? cuenta(p) : enSaldo === null || (suCuenta !== null && enSaldo.has(suCuenta));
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
          devoluciones.push({ mes: monthStart(dia), dia: dia > hoy ? dia : manana, importe });
          if (codigo !== divisa) aproximado = true;
        } else pendientes.push({ mes: monthStart(dia), dia: dia > hoy ? dia : manana, pago, categoria: null, subcategoria: null, esIngreso: true, importe, aproximado: codigo !== divisa });
      }
      continue;
    }
    if (p.is_active === false || p.group_zone_id !== null || !p.next_due_date || manana > fin) continue;
    const convertido = convertOn(Math.abs(num(p.amount) ?? 0), p.currency_code ?? "USD", divisa, utcDateKey(ahora)!, rates);
    const importe = convertido?.value ?? 0;
    if (!convertido || importe <= 0) continue;
    const primero = dayInZone(p.next_due_date, tz);
    const ultimoPago = p.last_paid_date ? dayInZone(p.last_paid_date, tz) : null;
    const saltadas = skippedKeys(p);
    const sub = l.lookup.subcategories.get(id(p.subcategory_ref) ?? "");
    for (const d of meses.flatMap((m) => paymentDatesInMonth(p, m, tz, primerDia, hoy))) {
      if (d < primero || d > fin || saltadas.has(skipKey(d, tz)) || pagados.has(`${pago}|${d}`) || (ultimoPago && d <= ultimoPago)) continue;
      pendientes.push({
        // Lo vencido se espera mañana.
        mes: monthStart(d > hoy ? d : manana),
        dia: d > hoy ? d : manana,
        aproximado: convertido.quality !== "exact",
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

/** Lo que comparten la pantalla y el detalle de una línea: el plan, los movimientos con su dueño y los meses calculados. */
export interface Preparado {
  meses: Day[];
  /** Las encendidas del plan, en su orden: como fila de la nube y como las lee el motor. */
  filas: LineaRow[];
  lineas: Linea[];
  /** Todos los movimientos, y los de las cuentas que suman en el saldo. */
  historia: Movimiento[];
  movimientos: Movimiento[];
  registro: ReadonlyMap<Movimiento, TxRow>;
  diaDe: ReadonlyMap<TxRow, Day>;
  enSaldo: ReadonlySet<string> | null;
  /** Los de cada línea, de las cuentas que suman en el saldo. */
  porLinea: ReadonlyMap<string, Movimiento[]>;
  /** El mes del primer movimiento de la persona, de cualquier tipo. */
  primerMes: Day | null;
  planeado: ReturnType<typeof limites>;
  venir: ReturnType<typeof porVenir>;
  calculado: MesCalculado[];
  sinConvertir: number;
  aproximado: boolean;
}

/** Otra mirada del mismo motor, para «Ver proyectado» (`proyeccion.ts`): qué meses, qué movimientos y qué pagos cuentan. */
export interface Alcance {
  meses: Day[];
  cuentan: (tx: TxRow) => boolean;
  pago: (p: PagoRow) => boolean;
  /** Con filtros no hay plan que sepa repartirse, y los promedios salen solo de lo filtrado. */
  conFiltros: boolean;
}

export function preparar(l: Leido, alcance?: Alcance): Preparado {
  const { hoy, tz, divisa, lookup, rates, grupos } = l;
  const mesDeHoy = monthStart(hoy);
  const atras = entreMeses(l.plan.default_months_back, MESES_ATRAS);
  const meses = alcance?.meses ?? Array.from({ length: atras + entreMeses(l.plan.default_months_ahead, MESES_ADELANTE) + 1 }, (_, i) => addMonths(mesDeHoy, i - atras));
  const sinPlan = alcance !== undefined && (alcance.conFiltros || l.plan.sync_id === "");

  // Las cuentas del saldo del Panel. Sin ninguna, todos los movimientos y sin saldo.
  const cuentas = [...lookup.accounts.values()].filter((a) => sumsInBalance(a) && (l.conGrupos || a.is_system_account !== true));
  const enSaldo = cuentas.length ? new Set(cuentas.map((a) => a.sync_id)) : null;

  let sinConvertir = 0;
  let aproximado = false;
  const historia: Movimiento[] = [];
  const movimientos: Movimiento[] = [];
  const diaDe = new Map<TxRow, Day>();
  const registro = new Map<Movimiento, TxRow>();
  for (const tx of l.txs) {
    if (!tx.date) continue;
    const dia = dayInZone(tx.date, tz);
    diaDe.set(tx, dia);
    if (tx.balance_adjustment_type || grupos.isSuppressed(tx)) continue;
    const suya = alcance ? alcance.cuentan(tx) : enSaldo === null || (tx.account_ref !== null && enSaldo.has(tx.account_ref));
    if (alcance?.conFiltros && !suya) continue;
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
    registro.set(m, tx);
    if (importe.approximate > 0) aproximado = true;
  }

  const encendidas = (sinPlan ? [] : l.lineas)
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
  const venir = porVenir(l, enSaldo, meses.at(-1)!, alcance?.pago);
  const calculado = calcular({
    meses,
    mesEnCurso: mesDeHoy,
    quedanDias: hoy < monthEnd(hoy),
    lineas,
    limite: (linea, mes) => planeado.de(linea, mes).monto,
    movimientos,
    historia,
    pendientes: venir.pendientes,
    excluidos: l.excluidos,
    sinPlan,
  });
  const primerDiaConAlgo = [...diaDe.values()].reduce<Day | null>((a, d) => (a === null || d < a ? d : a), null);
  return {
    meses,
    filas: encendidas,
    lineas,
    historia,
    movimientos,
    registro,
    diaDe,
    enSaldo,
    porLinea: repartir(movimientos, lineas),
    primerMes: primerDiaConAlgo && monthStart(primerDiaConAlgo),
    planeado,
    venir,
    calculado,
    sinConvertir,
    aproximado,
  };
}

/** Cómo cierra una línea de gasto el mes en curso (`PrediccionGastoEntrada.resultado`). */
export function cierreDe(p: Preparado, linea: LineaRow, x: LineaMes, hoy: Day): { pagos: number } | Prediccion | SinHistoria {
  if (metodoDe(linea.estimation_method) === "scheduled") return { pagos: esperado(x) };
  return predecir(x.real, p.porLinea.get(linea.sync_id.toLowerCase()) ?? [], p.primerMes, hoy);
}

export function calcularFlujo(l: Leido): Omit<FlujoDeCaja, "disponible" | "hay_plan" | "incompleto"> {
  const { hoy, divisa } = l;
  const mesDeHoy = monthStart(hoy);
  const p = preparar(l);
  const { meses, enSaldo, diaDe, calculado, venir, planeado } = p;
  const prestamos = prestamosEnFlujo(l, enSaldo, meses.at(-1)!);
  const primero = meses[0]!;
  const porLlegar = devolucionesFechadas(l, enSaldo, diaDe, monthEnd(meses.at(-1)!));
  const saldo = saldos(l, enSaldo, diaDe);
  const explicado = loQueMovio(l, enSaldo, diaDe, primero);
  const saldoHoy = saldo && saldo(addDays(hoy, 1));
  let anterior = saldo && saldo(primero);
  const plan = planPorMes(l, p);
  const salida = calculado.map((m): MesDelFlujo => {
    const tipo = m.mes < mesDeHoy ? "real" : m.mes === mesDeHoy ? "hoy" : "estimado";
    const { ingresos: i, gastos: g } = m;
    const suyos = tipo === "real" ? [] : prestamos.filas.filter((f) => f.mes === m.mes);
    const conFecha = suyos.filter((f) => f.fecha !== null);
    const suma = (v: readonly { importe: number }[]) => v.reduce((a, x) => a + x.importe, 0);
    const vuelve = suma(conFecha.filter((f) => f.sentido === "lePreste"));
    const devuelves = suma(conFecha.filter((f) => f.sentido === "mePresto"));
    const yaEnElSaldo = suma(conFecha.filter((f) => f.ya_en_el_saldo).map((f) => ({ importe: f.sentido === "lePreste" ? f.importe : -f.importe })));
    // Lo que un préstamo o un abono con fecha por delante mueve en tus cuentas: ni ingreso ni gasto.
    const fechado = tipo === "real" ? 0 : suma(prestamos.fechados.filter((f) => f.mes === m.mes));
    const devoluciones = tipo === "real" ? 0 : suma(porLlegar.fechados.filter((f) => monthStart(f.dia) === m.mes));
    const mueve = vuelve - devuelves - yaEnElSaldo + fechado + devoluciones;
    const devuelto = tipo === "real" ? 0 : venir.devoluciones.filter((d) => d.mes === m.mes).reduce((a, d) => a + d.importe, 0);
    const empieza = tipo === "hoy" ? saldo && saldo(mesDeHoy) : anterior;
    const cierra =
      tipo === "real"
        ? saldo && saldo(addMonths(m.mes, 1))
        : tipo === "hoy"
          ? saldoHoy !== null && saldoHoy + (i.total - i.real) - (g.total - g.real) + devuelto + mueve
          : anterior !== null && anterior + i.total - g.total + devuelto + mueve;
    const cierre = cierra === false ? null : cierra;
    anterior = cierre;
    let movio: MesDelFlujo["movio"] = [];
    if (empieza !== null && cierre !== null) {
      const x = { ...(explicado.get(m.mes) ?? SIN_PARTIDA), prestamos: -yaEnElSaldo };
      x.ventas += devuelto;
      x.grupos += fechado;
      x.devoluciones += devoluciones;
      const cambio = cierre - (empieza + i.total + vuelve - g.total - devuelves) - (x.ajustes + x.transferencias + x.grupos + x.ventas + x.devoluciones + x.prestamos);
      movio = Object.entries({ ...x, cambio })
        .map(([motivo, importe]) => ({ motivo: motivo as Motivo, importe: round2(importe) }))
        .filter((f) => f.importe !== 0);
    }
    return {
      mes: m.mes,
      tipo,
      empieza: empieza === null ? null : round2(empieza),
      entro: round2(i.real),
      falta_entrar: round2(i.total - i.real + vuelve),
      salio: round2(g.real),
      falta_salir: round2(g.total - g.real + devuelves),
      movio,
      cierra: cierre === null ? null : round2(cierre),
      ...plan(m.mes, i, "ingresos"),
      ...plan(m.mes, g, "gastos"),
      convertidos: convertidos(p, m.mes),
      prestamos: suyos.map((f) => ({ ...f, importe: round2(f.importe) })),
      metas: null,
      tarjetas: [],
    } as MesDelFlujo;
  });

  const este = calculado.find((m) => m.mes === mesDeHoy)?.gastos.lineas;
  const planeadoHoy = [...(este?.values() ?? [])].reduce((a, x) => a + x.limite, 0);
  const llevado = [...(este?.values() ?? [])].reduce((a, x) => a + x.real, 0);
  const prediccion = predecir(0, [], p.primerMes, hoy);
  return {
    divisa,
    hoy,
    saldo_hoy: saldoHoy === null ? null : round2(saldoHoy),
    llevas: planeadoHoy > 0 ? Math.trunc((llevado / planeadoHoy) * 100) : null,
    prediccion_desde: haySuficiente(prediccion) ? null : prediccion.desde,
    aproximado: p.aproximado || planeado.aproximado || venir.aproximado || prestamos.aproximado || porLlegar.aproximado,
    horizonte: { adelante: entreMeses(l.plan.default_months_ahead, MESES_ADELANTE), atras: entreMeses(l.plan.default_months_back, MESES_ATRAS) },
    prestamos_leidos: !!l.prestamos,
    meses: salida,
    sin_convertir: p.sinConvertir,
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

type Partida = Record<Exclude<Motivo, "cambio" | "prestamos">, number>;
const SIN_PARTIDA: Partida = { ajustes: 0, transferencias: 0, grupos: 0, ventas: 0, devoluciones: 0 };

/**
 * Las devoluciones de un gasto con fecha por delante (`DevolucionesEnFlujo.fechados`): no son ingreso ni gasto, porque el flujo ya
 * cuenta «mi parte» en la fecha del gasto, pero el dinero sí entrará. Si el que va por delante es el gasto, lo que pagarás de más
 * sobre tu parte. De mañana a `ultimo`, en las cuentas del saldo.
 */
export function devolucionesFechadas(l: Leido, enSaldo: ReadonlySet<string> | null, diaDe: ReadonlyMap<TxRow, Day>, ultimo: Day): { fechados: { dia: Day; importe: number }[]; aproximado: boolean } {
  const devoluciones = l.grupos.refundsOnly;
  const fechados: { dia: Day; importe: number }[] = [];
  let aproximado = false;
  for (const tx of l.txs) {
    const dia = diaDe.get(tx);
    if (!dia || dia <= l.hoy || dia > ultimo || !devoluciones.isAdjusted(tx) || !tx.account_ref || !enSaldo?.has(tx.account_ref)) continue;
    const entero = preferredAmount(tx, l.divisa, l.rates, NO_GROUP_ADJUSTMENT);
    const miParte = preferredAmount(tx, l.divisa, l.rates, devoluciones);
    const importe = (entero?.value ?? 0) - (miParte?.value ?? 0);
    if (Math.abs(importe) < 0.005) continue;
    fechados.push({ dia, importe });
    if ((entero?.approximate ?? 0) + (miParte?.approximate ?? 0) > 0 || (tx.currency_code ?? "USD").toUpperCase() !== l.divisa) aproximado = true;
  }
  return { fechados, aproximado };
}

/** Lo que movió el saldo hasta hoy sin ser ingreso ni gasto (`FlujoPartidaDeSaldo.explicadoPorMes`). */
function loQueMovio(l: Leido, enSaldo: ReadonlySet<string> | null, diaDe: ReadonlyMap<TxRow, Day>, desde: Day) {
  const out = new Map<Day, Partida>();
  const soloDevoluciones = l.grupos.refundsOnly;
  const deVentas = saleRepaymentLegIds(l.txs, l.pagos.map((p) => ({ sync_id: p.sync_id, sale_total: p.sale_total, sale_counts_as: p.sale_counts_as })));
  for (const tx of l.txs) {
    const dia = diaDe.get(tx);
    if (!dia || dia < desde || dia > l.hoy || !tx.account_ref || !enSaldo?.has(tx.account_ref)) continue;
    const suprimida = l.grupos.isSuppressed(tx);
    if (!tx.balance_adjustment_type && !suprimida && !l.grupos.isAdjusted(tx)) continue;
    const entero = preferredAmount(tx, l.divisa, l.rates, NO_GROUP_ADJUSTMENT)?.value ?? 0;
    const x = out.get(monthStart(dia)) ?? { ...SIN_PARTIDA };
    if (tx.balance_adjustment_type === "transfer") x.transferencias += entero;
    else if (tx.balance_adjustment_type) x.ajustes += entero;
    else if (deVentas.has(tx.sync_id)) x.ventas += entero;
    else if (l.grupos.isLinkedRefund(tx)) x.devoluciones += entero;
    else if (suprimida) x.grupos += entero;
    else {
      // En un gasto de grupo con devoluciones, cada motivo se lleva lo suyo.
      const sinDevoluciones = l.grupos.isRefundedExpense(tx) ? (preferredAmount(tx, l.divisa, l.rates, soloDevoluciones)?.value ?? 0) : entero;
      x.devoluciones += entero - sinDevoluciones;
      x.grupos += sinDevoluciones - (preferredAmount(tx, l.divisa, l.rates, l.grupos)?.value ?? 0);
    }
    out.set(monthStart(dia), x);
  }
  return out;
}

/** Los límites de otra moneda que lleva el mes, para la nota de debajo de sus categorías. */
function convertidos(p: Preparado, mes: Day): Convertidos | null {
  const de = p.lineas.map((x) => p.planeado.de(x.id, mes).desglose).filter((d) => d !== null && d.divisas.length > 0) as Desglose[];
  if (!de.length) return null;
  const divisas = new Set(de.flatMap((d) => d.divisas));
  const tasa = divisas.size === 1 ? (de.find((d) => d.tasa)?.tasa ?? null) : null;
  return { cuantos: de.length, divisa: divisas.size === 1 ? [...divisas][0]! : null, tasa: tasa && tasa.factor, aproximada: tasa?.aproximada ?? false };
}

/** El icono y el color de una línea: los de su subcategoría o, si no tiene, los de su categoría. */
export function caraDeLinea(x: Linea, lookup: Lookup): { icono: string | null; color: string | null } {
  type Aspecto = { icon_name?: unknown; color_hex?: unknown } | undefined;
  const [s, c] = [lookup.subcategories.get(x.subcategoria ?? "") as Aspecto, lookup.categories.get(x.categoria ?? "") as Aspecto];
  return { icono: sfSymbol(s?.icon_name) ?? sfSymbol(c?.icon_name), color: hexColor(s?.color_hex) ?? hexColor(c?.color_hex) };
}

/** Lo real de cada subcategoría de una línea por categoría, si hay más de una (`subcategoryBreakdown`). */
function partesDe(x: Linea, mes: Day, p: Preparado, lookup: Lookup): FilaLinea["partes"] {
  if (x.subcategoria || !x.categoria) return [];
  const por = new Map<string | null, number>();
  for (const m of p.porLinea.get(x.id) ?? []) {
    if (m.mes !== mes || m.fechado) continue;
    const sub = m.categoria === x.categoria ? m.subcategoria : null;
    por.set(sub, (por.get(sub) ?? 0) + m.importe);
  }
  const orden = (s: string | null) => (s === null ? Infinity : (lookup.subcategories.get(s)?.sort_order ?? 0));
  const partes = [...por]
    .filter(([s, v]) => s !== null || Math.abs(v) > 0.0005)
    .sort(([a], [b]) => orden(a) - orden(b))
    .map(([s, v]) => ({ nombre: s === null ? null : (lookup.subcategories.get(s)?.name?.trim() ?? ""), real: round2(v) }));
  return partes.length > 1 ? partes : [];
}

const totalDePartida = (p: PartidaDeOtros) => p.real + p.programado + p.proyectado;

/** Las filas de un lado: una por categoría del plan con sus líneas, una por línea sin categoría y «Otros». */
function planPorMes(l: Leido, p: Preparado) {
  const { lookup, pagos, hoy } = l;
  const { lineas } = p;
  const conOtros = l.plan.show_other_expenses !== false;
  const porId = new Map(p.filas.map((r) => [r.sync_id.toLowerCase(), r]));
  // Un registro con subcategoría y sin categoría cae en «Sin categoría», salvo que un pago planificado nombre esa
  // subcategoría. Es lo que hace la app.
  const nombradas = new Set(pagos.filter((p) => num(p.sale_total) === null).map((p) => id(p.subcategory_ref)));
  const cara = (categoria: string | null) => {
    const c = (categoria ? lookup.categories.get(categoria) : undefined) as { name: string | null; icon_name?: unknown; color_hex?: unknown } | undefined;
    return { nombre: c ? (c.name?.trim() ?? "") : null, icono: sfSymbol(c?.icon_name), color: hexColor(c?.color_hex) };
  };
  const conSubcategorias = new Set([...lookup.subcategories.values()].filter((s) => (s as { is_visible?: boolean | null }).is_visible !== false).map((s) => s.category_ref));
  const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);
  const unaLinea = (linea: Linea, x: LineaMes, mes: Day): FilaLinea => {
    const r = porId.get(linea.id)!;
    const { aproximado, desglose } = p.planeado.de(linea.id, mes);
    const cuantos = desglose?.pagos.filter((q) => q.estado !== "no_esta").length ?? 0;
    const cierre = linea.esIngreso || mes !== monthStart(hoy) ? null : cierreDe(p, r, x, hoy);
    return {
      id: `l:${linea.id}`,
      nombre: linea.nombre,
      ...caraDeLinea(linea, lookup),
      real: round2(x.real),
      falta: round2(esperado(x) - x.real),
      plan: round2(x.limite),
      plan_aproximado: aproximado,
      partes: mes > monthStart(hoy) ? [] : partesDe(linea, mes, p, lookup),
      original: desglose?.original ?? null,
      pagos: desglose && metodoDe(r.estimation_method) === "scheduled" && (cuantos > 1 || desglose.extra !== null) ? { cuantos, extra: desglose.extra !== null } : null,
      cierre: cierre === null ? null : "pagos" in cierre ? { tipo: "pagos", cierre: round2(cierre.pagos) } : haySuficiente(cierre) ? { tipo: "ritmo", cierre: round2(cierre.cierre), minimo: round2(cierre.minimo), maximo: round2(cierre.maximo), meses: cierre.meses, poca_certeza: cierre.poca_certeza } : null,
    };
  };
  const lineaPorId = new Map(lineas.map((x) => [x.id, x]));
  return (mes: Day, lado: Lado, cual: "ingresos" | "gastos") => {
    const deGrupo = new Set(lado.grupos.flatMap((g) => g.lineas));
    const filas: Fila[] = lado.grupos.map((g) => {
      const suyas = g.lineas.map((x) => lado.lineas.get(x)!);
      const real = suma(suyas.map((x) => x.real)) + g.sinSub.real;
      const total = suma(suyas.map(esperado)) + esperado({ ...g.sinSub, falta: 0 });
      return { id: `c:${g.categoria}`, ...cara(g.categoria), real: round2(real), falta: round2(total - real), plan: round2(suma(suyas.map((x) => x.limite))), lineas: g.lineas.map((x) => unaLinea(lineaPorId.get(x)!, lado.lineas.get(x)!, mes)), sin_sub: round2(esperado({ ...g.sinSub, falta: 0 })) };
    });
    for (const linea of lineas) {
      const x = lado.lineas.get(linea.id);
      if (x && !deGrupo.has(linea.id)) filas.push({ id: `l:${linea.id}`, nombre: linea.nombre, icono: null, color: null, real: round2(x.real), falta: round2(esperado(x) - x.real), plan: round2(x.limite), lineas: [unaLinea(linea, x, mes)] });
    }
    const dentro = new Map<string | null, Fila>();
    for (const p of lado.otros.partidas) {
      const sub = p.base.startsWith("s:") ? p.base.slice(2) : null;
      const c = p.categoria ?? (sub && nombradas.has(sub) ? (lookup.subcategories.get(sub)?.category_ref ?? null) : null);
      if (Math.abs(p.real + p.programado + p.proyectado) <= 0.0005) continue;
      const f = dentro.get(c) ?? { id: `o:${c ?? "n"}`, ...cara(c), real: 0, falta: 0, plan: null };
      f.real += p.real;
      f.falta += p.programado + p.proyectado;
      dentro.set(c, f);
    }
    const o = lado.otros;
    const partidas = o.partidas
      .map((q): PartidaDeOtros => {
        const sub = q.base.startsWith("s:") ? q.base.slice(2) : null;
        const c = q.categoria ?? (sub ? (lookup.subcategories.get(sub)?.category_ref ?? null) : null);
        const s = lookup.subcategories.get(sub ?? "") as { name: string | null; icon_name?: unknown; color_hex?: unknown } | undefined;
        const madre = !sub && c !== null && conSubcategorias.has(c);
        const deLaCategoria = cara(c);
        return {
          id: q.base,
          tipo: sub ? "subcategoria" : c === null ? "sin_categoria" : madre ? "madre" : "categoria",
          ref: sub ?? (madre ? null : c),
          nombre: s?.name?.trim() ?? deLaCategoria.nombre,
          categoria: deLaCategoria.nombre,
          icono: sfSymbol(s?.icon_name) ?? deLaCategoria.icono,
          color: hexColor(s?.color_hex) ?? deLaCategoria.color,
          real: round2(q.real),
          programado: round2(q.programado),
          proyectado: round2(q.proyectado),
          aislado: round2(q.aislado),
          fijos: q.fijos.map(({ fijo, considerado }) => ({ clave: claveEstable(fijo), comercio: fijo.visible, monto: round2(fijo.monto), dia: fijo.unaVezAlMes ? fijo.dia : null, vistos: fijo.vistos, de: fijo.ventana, considerado })),
        };
      })
      .sort((a, b) => totalDePartida(b) - totalDePartida(a) || (a.id < b.id ? -1 : 1));
    const otros: FilaOtros = {
      id: "otros",
      nombre: null,
      icono: null,
      color: null,
      real: round2(o.real),
      falta: round2(esperado(o) - o.real),
      plan: null,
      variable: round2(o.faltaVariable),
      partidas,
      detecta: o.detecta || o.historia === 0,
      dentro: [...dentro.values()].map((f) => ({ ...f, real: round2(f.real), falta: round2(f.falta) })).sort((a, b) => b.real + b.falta - a.real - a.falta),
    };
    return { [cual]: filas, [`otros_${cual}`]: conOtros ? otros : null } as Partial<Pick<MesDelFlujo, "ingresos" | "gastos" | "otros_ingresos" | "otros_gastos">>;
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

export interface OpcionesDeLectura {
  /** Sin plan, lee igual lo demás con uno vacío (`plan.sync_id` en blanco): de ahí sale la propuesta para crearlo. */
  sinPlan?: boolean;
  /** Si la nube no deja leer el plan (`web8_04` sin aplicar), sigue como si no hubiera. */
  aunqueNoSeLea?: boolean;
  /** Las tasas, al menos desde este día. */
  tasasDesde?: Day;
  /** De dónde salen los préstamos con personas. Sin él no se leen. */
  prestamos?: LectorDePrestamos;
}

/** Lo que hace falta de la nube, o por qué no se puede: sin permiso para leer el plan, o sin plan. */
export async function leerFlujo(ctx: ToolContext, o: OpcionesDeLectura = {}): Promise<{ vacio: FlujoDeCaja } | { leido: Leido; incompleto: boolean }> {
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
    horizonte: { adelante: MESES_ADELANTE, atras: MESES_ATRAS },
    prestamos_leidos: true,
    divisa: resolvePreferredCurrency(cal.prefs, []).code,
    hoy: cal.hoy,
    saldo_hoy: null,
    llevas: null,
    prediccion_desde: null,
    aproximado: false,
    meses: [],
    sin_convertir: 0,
    incompleto: false,
  };
  let leido;
  try {
    leido = await planP;
  } catch (e) {
    if (!sinPermiso(e)) throw e;
    if (!o.aunqueNoSeLea) return { vacio: { ...vacio, disponible: false } };
    const nada = { rows: [], truncated: false };
    leido = [nada, nada, nada] as unknown as Awaited<typeof planP>;
  }
  const [planes, lineas, cambios] = leido;
  // La app usa uno solo. Con más de uno (dos teléfonos que crearon el suyo), el más antiguo.
  const plan = [...planes.rows].sort((a, b) => (a.created_at ?? "").localeCompare(b.created_at ?? ""))[0] ?? (o.sinPlan ? SIN_PLAN : null);
  if (!plan) return { vacio };

  const [prefs, lookup, pagos, txs, prestamos] = await Promise.all([
    reader.all<{ key: string; value: string | null }>("user_preferences", [["select", "key,value"], ["key", `in.(${PREF_APAGADOS},${PREF_GRUPOS})`], ["order", "key.asc"]]),
    loadLookup(ctx),
    reader.all<PagoRow>("scheduled_payments", [["select", COLS_PAGO], NOT_DELETED, POR_ID]),
    reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["order", "date.desc,sync_id.desc"]]),
    o.prestamos ? leerPrestamos(ctx, o.prestamos) : null,
  ]);
  const divisa = resolvePreferredCurrency(cal.prefs, [...lookup.accounts.values()].map((a) => a.currency_code)).code;
  const primera = txs.rows.reduce((a, t) => (t.date && t.date.slice(0, 10) < a ? t.date.slice(0, 10) : a), todayUtcKey(ctx));
  const hayOtra =
    txs.rows.some((t) => (t.currency_code ?? "USD") !== divisa || (t.preferred_currency_code ?? "PEN") !== divisa) ||
    pagos.rows.some((p) => p.currency_code !== divisa) ||
    lineas.rows.some((r) => r.limit_currency_code && r.limit_currency_code !== divisa) ||
    prestamos?.personas.some((x) => x.pagos.some((q) => q.divisa !== divisa));
  const desde = [todayUtcKey(ctx), ...(hayOtra ? [addDays(primera, -1)] : []), ...(o.tasasDesde ? [o.tasasDesde] : [])].sort()[0]!;
  const rates = await loadRates(ctx, desde, todayUtcKey(ctx));
  const grupos = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const pref = new Map(prefs.rows.map((r) => [r.key, r.value]));
  return {
    leido: {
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
      prestamos,
    },
    incompleto: txs.truncated || pagos.truncated || lineas.truncated || cambios.truncated,
  };
}

export async function flujoDeCaja(ctx: ToolContext, prestamos?: LectorDePrestamos): Promise<FlujoDeCaja> {
  const r = await leerFlujo(ctx, { prestamos });
  if ("vacio" in r) return r.vacio;
  const f = calcularFlujo(r.leido);
  // Solo informan: si no se pueden leer, el flujo sale igual.
  const queda = (m: MesDelFlujo) => round2(m.entro + m.falta_entrar - m.salio - m.falta_salir);
  const [metas, tarjetas] = await Promise.all([
    metasDelFlujo(ctx, r.leido, f.meses.map((m) => ({ mes: m.mes, queda: queda(m) }))).catch(() => null),
    tarjetasDelFlujo(ctx, r.leido.lookup).catch(() => []),
  ]);
  const meses = f.meses.map((m, i) => ({ ...m, metas: metas?.[i] ?? null, tarjetas: tarjetas.filter((t) => monthStart(t.fecha) === m.mes) }));
  return { disponible: true, hay_plan: true, ...f, meses, incompleto: r.incompleto };
}
