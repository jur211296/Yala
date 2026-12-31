/**
 * `GET /api/salud-financiera?periodo=…`: la nota de salud financiera y lo que dice su hoja (lote 21 de la auditoría del
 * 16-dic-2026). Aquí solo se lee y se mapea; las reglas están en `saludCalculo.ts`.
 *
 * De dónde sale cada cifra, la misma pieza que la pantalla de al lado:
 * - Lo gastado de un presupuesto en cada ciclo, `budgetStatuses` del núcleo con ese presupuesto solo (como el historial de
 *   Presupuestos). El límite es el de Presupuestos, también con la regla «Según lo que ganas / gastas» (`limitePorRegla.ts`).
 * - Lo que falta pagar, `paymentDatesInMonth` sin saltadas y descontando lo pagado con un movimiento enlazado del período.
 * - «Tu dinero hoy», las cuentas que suman y son dinero para usar (`esDinero`, sin tarjetas de crédito por defecto), con lo
 *   apuntado a futuro, como la cobertura de la app.
 * - «Lo que te queda», las filas de Estadísticas (`filasDe`): la regla del hero, hasta hoy.
 *
 * «Solo gastos» se lee aparte: `calendarioDe` trae las tres preferencias del núcleo, y esa no está. La racha se sigue leyendo
 * hacia atrás mientras no se corte, para que diga los mismos días seguidos que la app.
 *
 * La fecha de creación de los presupuestos y su regla se leen aparte: si el rol no ve esas columnas, la nota sale igual
 * (cuentan todos los ciclos).
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { computeBalances, sumsInBalance, type BalanceTx } from "../../../../shared-core/src/logic/balances";
import { budgetStatuses, isBudgetActive, limitFigures } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, dayInZone, monthEnd, monthStart, txDay, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, convertOn, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { categoryOf } from "../../../../shared-core/src/logic/lookup";
import { paymentDatesInMonth, skipKey, skippedKeys, withLinkedDays, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { onScreen, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { isIncomeOf, preferredAmount, storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { num, round2, type AccountRow, type BudgetRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { compartidoDe, paraEstadisticas } from "./compartido";
import { esDinero, leerElegidas } from "./cuentas";
import { filasDe } from "./estadisticas";
import { limites, leerPeriodo, sigueElCobro, type Periodo, type TipoPeriodo } from "./periodos";
import { payCycle } from "../../../../shared-core/src/logic/payCycle";
import { leerLimites, type ReglaDelLimite } from "./limitePorRegla";
import { extrasDe, leerExtras } from "./presupuestos";
import { calendarioDe } from "./registros";
import {
  alertasDe,
  ciclosDelPresupuesto,
  consejoDe,
  cuentaVigilada,
  enNegativo,
  esPeriodoCorto,
  estadoDe,
  faltan,
  hayAlertas,
  intervaloDeCompromisos,
  mensajeDeLaTarjeta,
  mesesDe,
  motivoSinNota,
  notaCompromisos,
  notaPresupuestos,
  notaRitmo,
  notaTotal,
  noVe,
  partesSinDatos,
  pendientesDelPago,
  pesoVisible,
  racha,
  savingsScore,
  seccionesDe,
  tira,
  titular,
  type Alertas,
  type Consejo,
  type DatosDeLaHoja,
  type Estado,
  type Intervalo,
  type Mensaje,
  type Motivo,
  type Parte,
  type Partes,
  type PresupuestoDeLaNota,
  type Seccion,
  type Titular,
} from "./saludCalculo";

// ─── Lo que viaja ────────────────────────────────────────────────────────────────────────────────────────────────

export interface PresupuestoDeLaHoja {
  id: string;
  nombre: string;
  gastado: number;
  limite: number;
  divisa: string;
  /** El último día de su período, y cuántos quedan con hoy (0: no está en curso). */
  hasta: Day;
  dias_restantes: number;
  aproximado: boolean;
}

export interface PagoDeLaHoja {
  id: string;
  nombre: string;
  dia: Day;
  importe: number;
  divisa: string;
}

export interface Pendiente {
  importe: number;
  cuantos: number;
}

export interface SaludFinanciera {
  hoy: Day;
  periodo: { tipo: TipoPeriodo } & Intervalo;
  divisa: string;
  solo_gastos: boolean;
  /** `null`: aún no hay datos suficientes y no se enseña ningún número. */
  total: number | null;
  partes: Partes;
  /** El peso visible de cada parte, en % («Pesa N % de tu nota»). */
  pesos: Record<Parte, number>;
  sin_datos: Parte[];
  titular: Titular;
  faltan: ReturnType<typeof faltan>;
  mensaje: Mensaje;
  /** Lo que la nota no ve: cuentas en negativo hoy. Vacío en «Solo gastos». */
  no_ve: string[];
  alertas: Alertas;
  hoja: {
    secciones: { seccion: Seccion; estado: Estado; motivo: Motivo }[];
    consejo: Consejo;
    presupuestos: PresupuestoDeLaHoja[];
    compromisos: {
      hay_pagos: boolean;
      /** Lo que falta pagar este mes, en la divisa principal, y cuántas fechas son. */
      pendiente: number;
      fechas_pendientes: number;
      /** De lo anterior, lo de las suscripciones: en Ajustes se apagan por separado (EST-34). */
      suscripciones: Pendiente;
      fin_de_mes: Day;
      /** «Tu dinero hoy» con lo apuntado a futuro; `diferencia_futura` es lo apuntado con fecha posterior a hoy. */
      saldo: number;
      diferencia_futura: number;
      vencidos: PagoDeLaHoja[];
      proximo: PagoDeLaHoja | null;
      /** Todo lo que falta pagar este mes, por fecha: los vencidos, primero (PANEL-28). */
      pagos: PagoDeLaHoja[];
      /** Sin nada pendiente este mes, el primero de los siguientes. */
      despues: Pick<PagoDeLaHoja, "nombre" | "dia"> | null;
      /** Los cobros planificados que aún llegan este mes. Se nombran, no se suman. */
      ingresos: PagoDeLaHoja[];
      /** Las cuentas en negativo hoy, con su id para abrirlas. */
      en_negativo: { id: string; nombre: string }[];
    };
    ritmo: { racha: number; hoy: boolean; tira: { dia: Day; registro: boolean }[] };
    te_queda: { ingresos: number; gastos: number } | null;
  };
  /**
   * «Para decidir hoy» de Estadísticas con «Mi mes»: los presupuestos mensuales por el ciclo de ahora y lo que falta pagar
   * hasta el próximo cobro, como `InsightsCalculator` en la app. `null` con otro período: valen los de `hoja`. La nota y su
   * hoja siguen por mes de calendario.
   */
  para_decidir: { presupuestos: PresupuestoDeLaHoja[]; pendiente: number; fechas_pendientes: number; suscripciones: Pendiente; hasta: Day } | null;
  aproximado: boolean;
  incompleto: boolean;
}

// ─── El cálculo con los datos ya leídos ──────────────────────────────────────────────────────────────────────────

export interface Leido {
  hoy: Day;
  hoyUtc: string;
  tz: string;
  primerDia: 1 | 2;
  /** El día en que te pagan, para «Mi mes». */
  diaDeCobro?: number | null;
  divisa: string;
  soloGastos: boolean;
  periodo: Periodo;
  lookup: Parameters<typeof filasDe>[1];
  /** Movimientos de todos los días que pide la nota (período, ciclos, mes de compromisos y racha). */
  txs: TxRow[];
  /** Los que cuentan en Estadísticas, si no son todos: sin lo de tus grupos. Para el ritmo y «Lo que te queda». */
  deEstadisticas?: TxRow[];
  /** De ellos, los que tienen cuenta: «Lo que te queda» es lo que entra y sale en el Panel, que deja fuera los demás. */
  conCuenta?: TxRow[];
  /** Las cuentas de Grupos no suman en el saldo. */
  sinCuentasDeGrupos?: boolean;
  /** Los días con un registro real anteriores a `txs`, mientras la racha no se corte. */
  diasAntes?: ReadonlySet<Day>;
  /** El último día con un registro real hasta el fin del período y hasta hoy, en todo el historial. */
  ultimoRegistro: Day | null;
  presupuestos: (BudgetRow & { creado: Day | null })[];
  /** El límite de la regla de un presupuesto en el mes de ese día; `null` con un monto fijo. */
  limiteDe?: (b: BudgetRow, dia: Day) => number | null;
  pagos: ScheduleRow[];
  /** Movimientos enlazados a un pago (`scheduled_payment_ref`). */
  enlazados: Pick<TxRow, "scheduled_payment_ref" | "date" | "local_day">[];
  cuentas: AccountRow[];
  saldos: BalanceTx[];
  elegidas: ReadonlyMap<string, boolean>;
  sctx: StatsContext;
}

const TARJETA = "Tarjeta de crédito";

/** Cuántos meses se busca el siguiente pago cuando este mes no queda ninguno: uno anual cae dentro. */
const MESES_HASTA_EL_SIGUIENTE = 13;

/** La primera fecha sin saltar después de `dia`, y de qué pago es. */
function primeraFechaDespues(pagos: readonly ScheduleRow[], dia: Day, tz: string, primerDia: 1 | 2, hoy: Day): { p: ScheduleRow; dia: Day } | null {
  for (const m of mesesDe({ desde: addDays(dia, 1), hasta: monthEnd(addMonths(monthStart(dia), MESES_HASTA_EL_SIGUIENTE)) })) {
    const delMes = pagos.flatMap((p) => {
      const saltadas = skippedKeys(p);
      const d = paymentDatesInMonth(p, m, tz, primerDia, hoy).filter((x) => x > dia && !saltadas.has(skipKey(x, tz))).sort()[0];
      return d ? [{ p, dia: d }] : [];
    });
    if (delMes.length > 0) return delMes.reduce((a, b) => (b.dia < a.dia ? b : a));
  }
  return null;
}

/** La nota y la hoja con los datos ya leídos. Pura: se prueba sin nube. */
export function calcularSalud(l: Leido): Omit<SaludFinanciera, "incompleto"> {
  const { hoy, tz, primerDia, diaDeCobro, divisa } = l;
  const tipo = l.periodo.tipo;
  const periodo = limites(l.periodo, { hoy, primerDia, diaDeCobro });
  const enCurso = periodo.desde <= hoy && hoy <= periodo.hasta;
  let aproximado = false;
  const aPrincipal = (importe: number, de: string): number => {
    const v = convertOn(importe, de.toUpperCase(), divisa, l.hoyUtc, l.sctx.rates);
    if (!v) {
      aproximado = true;
      return 0;
    }
    if (v.quality !== "exact") aproximado = true;
    return v.value;
  };

  // Presupuestos: los activos, ciclo a ciclo.
  const activos = l.presupuestos.filter(isBudgetActive);
  const estado = (b: BudgetRow, dia: Day, payday?: number | null) => {
    const e = budgetStatuses([b], l.txs, l.lookup, { today: dia, todayUtc: l.hoyUtc, tz, rates: l.sctx.rates, firstWeekday: primerDia, soloActivos: false, groups: l.sctx.groups, payday }).presupuestos[0]!;
    // Con «Mi mes», la regla usa el mes en que empieza el ciclo: el mes en que te pagan.
    const limite = l.limiteDe?.(b, payday ? e.periodo.desde : dia) ?? null;
    return limite === null ? e : { ...e, ...limitFigures(limite, e.gastado, e.activo) };
  };
  const deLaNota: PresupuestoDeLaNota[] = activos.map((b) => ({
    tipo: b.period_type ?? "monthly",
    creado: b.creado,
    desde: b.start_date ? dayInZone(b.start_date, tz) : null,
    hasta: b.end_date ? dayInZone(b.end_date, tz) : null,
  }));
  const budget = notaPresupuestos(
    deLaNota,
    periodo,
    hoy,
    primerDia,
    (i, c) => l.limiteDe?.(activos[i]!, c.desde) ?? num(activos[i]!.limit_amount ?? null) ?? 0,
    (i, c) => estado(activos[i]!, c.desde).gastado,
  );

  // Ritmo: los días con un registro real (sin ajustes ni transferencias).
  const deEstadisticas = l.deEstadisticas ?? l.txs;
  const reales = deEstadisticas.filter((t) => !t.balance_adjustment_type);
  const diasReales = new Set(reales.map((t) => txDay(t, tz)).filter((d): d is Day => d !== null));
  const delPeriodo = [...diasReales].filter((d) => d >= periodo.desde && d <= periodo.hasta);
  const activity = notaRitmo(delPeriodo, l.ultimoRegistro, tipo, periodo, hoy);

  // Compromisos.
  const activosDePago = withLinkedDays(l.pagos, l.enlazados, tz).filter((p) => p.is_active !== false);
  const deGasto = activosDePago.filter((p) => p.transaction_type !== "income");
  // `pagadoEn`: dónde se busca lo ya pagado. La nota, en el período; la hoja, en el mes natural (`SaludFinancieraDetalleCargador`).
  const pendientesEn = (iv: Intervalo, pagadoEn: Intervalo, pagos: readonly ScheduleRow[] = deGasto) => {
    const out: { p: ScheduleRow; dia: Day }[] = [];
    for (const p of pagos) {
      const id = p.sync_id.toLowerCase();
      const pagadas = l.enlazados.filter((t) => {
        if (t.scheduled_payment_ref?.trim().toLowerCase() !== id) return false;
        const d = txDay(t, tz);
        return d !== null && d >= pagadoEn.desde && d <= pagadoEn.hasta;
      }).length;
      const fechas = mesesDe(iv)
        .flatMap((m) => paymentDatesInMonth(p, m, tz, primerDia, hoy))
        .filter((d) => d >= iv.desde && d <= iv.hasta)
        .sort();
      const saltadas = skippedKeys(p);
      for (const dia of pendientesDelPago(fechas, (d) => saltadas.has(skipKey(d, tz)), pagadas)) out.push({ p, dia });
    }
    return out;
  };
  const sumar = (l: { p: ScheduleRow }[]) => l.reduce((s, { p }) => s + aPrincipal(Math.abs(num(p.amount ?? null) ?? 0), p.currency_code ?? "USD"), 0);
  const deSuscripciones = (l: { p: ScheduleRow }[]): Pendiente => {
    const suyas = l.filter(({ p }) => p.payment_category === "subscription");
    return { importe: round2(sumar(suyas)), cuantos: suyas.length };
  };
  // «Tu dinero hoy»: las cuentas que suman y son dinero para usar, con todo lo apuntado (también a futuro).
  const usables = l.cuentas.filter((a) => sumsInBalance(a) && !(l.sinCuentasDeGrupos && a.is_system_account === true) && esDinero(a, l.cuentas, l.elegidas));
  const saldoEn = (dia: Day) => {
    const r = computeBalances(usables, l.saldos, divisa, l.sctx.rates, { incluirArchivadas: true, todayUtc: l.hoyUtc, today: dia, tz });
    if (r.total.aproximado || r.total.sin_convertir.length > 0) aproximado = true;
    return r.total.importe;
  };
  const saldo = saldoEn("9999-12-31");
  const intervaloCmt = intervaloDeCompromisos(tipo, periodo, hoy, diaDeCobro);
  let bills: number | null = null;
  if (!esPeriodoCorto(tipo) && deGasto.length > 0) {
    const ingresos = l.txs.reduce((s, t) => {
      const d = txDay(t, tz);
      if (!d || d < intervaloCmt.desde || d > intervaloCmt.hasta || t.balance_adjustment_type) return s;
      if (!isIncomeOf(categoryOf(l.lookup, t), t) || l.sctx.groups?.isSuppressed(t)) return s;
      const v = preferredAmount(t, divisa, l.sctx.rates, l.sctx.groups);
      return v ? s + Math.abs(v.value) : s;
    }, 0);
    bills = notaCompromisos(sumar(pendientesEn(intervaloCmt, periodo)), saldo, ingresos);
  }

  // Lo que te queda: la regla del hero, hasta hoy; no en «Solo gastos».
  let teQueda: { ingresos: number; gastos: number } | null = null;
  if (!l.soloGastos && periodo.desde <= hoy) {
    const filas = filasDe(l.conCuenta ?? deEstadisticas, l.lookup, { desde: periodo.desde, hasta: periodo.hasta < hoy ? periodo.hasta : hoy }, l.sctx);
    const ingresos = filas.filter((f) => f.ingreso).reduce((s, f) => s + f.valor, 0);
    const gastos = filas.filter((f) => !f.ingreso).reduce((s, f) => s + f.valor, 0);
    if (filas.some((f) => f.aprox > 0)) aproximado = true;
    if (ingresos > 0) teQueda = { ingresos: round2(ingresos), gastos: round2(gastos) };
  }
  const savings = teQueda ? savingsScore((teQueda.ingresos - teQueda.gastos) / teQueda.ingresos) : null;

  const partes: Partes = { budget, activity, bills, savings };
  const total = notaTotal(partes);

  // Alertas: el período en curso de cada presupuesto y el saldo de hoy de cada cuenta vigilada.
  const ahora = activos.map((b) => ({ b, e: estado(b, hoy) }));
  const pasados = ahora.filter(({ e }) => e.limite > 0 && e.gastado > e.limite);
  const deHoy = computeBalances(l.cuentas, l.saldos, divisa, l.sctx.rates, { incluirArchivadas: true, todayUtc: l.hoyUtc, today: hoy, tz }).cuentas;
  const negativas = l.cuentas
    .filter((a) => cuentaVigilada({ suma: sumsInBalance(a), sistema: a.is_system_account === true, linea: !!a.parent_account_id, tarjeta: a.type === TARJETA }))
    .filter((a) => enNegativo(deHoy.find((c) => c.id === a.sync_id)?.saldo ?? 0))
    .map((a) => ({ id: a.sync_id, nombre: a.name?.trim() || "—" }));
  const alertas = alertasDe(enCurso, pasados.map(({ b }) => b.name?.trim() || "—"), negativas.map((c) => c.nombre));
  const conAlertas = hayAlertas(alertas, l.soloGastos);
  const sinDatos = partesSinDatos(partes);

  // La hoja: compromisos de este mes natural, como la de la app.
  const mes = { desde: monthStart(hoy), hasta: monthEnd(hoy) };
  const nombreDe = (p: ScheduleRow) => p.name?.trim() || "—";
  const porDia = (a: { p: ScheduleRow; dia: Day }, b: { p: ScheduleRow; dia: Day }) => (a.dia < b.dia ? -1 : a.dia > b.dia ? 1 : nombreDe(a.p).localeCompare(nombreDe(b.p), "es", { numeric: true }));
  const delMes = pendientesEn(mes, mes).sort(porDia);
  // Los cobros del mes se descuentan desde el día 1 (un sueldo quincenal cobrado el 15 no tapa el del 30) y solo se nombran los que llegan.
  const cobros = pendientesEn(mes, mes, activosDePago.filter((p) => p.transaction_type === "income")).filter((x) => x.dia >= hoy).sort(porDia);
  const despues = delMes.length > 0 ? null : primeraFechaDespues(deGasto, mes.hasta, tz, primerDia, hoy);
  const pago = ({ p, dia }: { p: ScheduleRow; dia: Day }): PagoDeLaHoja => ({ id: p.sync_id, nombre: p.name?.trim() || "—", dia, importe: round2(Math.abs(num(p.amount ?? null) ?? 0)), divisa: (p.currency_code ?? "USD").toUpperCase() });
  const vencidos = delMes.filter((x) => x.dia < hoy).map(pago);
  const proximo = delMes.find((x) => x.dia >= hoy);
  const pendienteMes = round2(sumar(delMes));
  const saldoHoy = saldoEn(hoy);
  const datos: DatosDeLaHoja = {
    partes,
    soloGastos: l.soloGastos,
    hayPresupuestos: activos.length > 0,
    presupuestosAlLimite: ahora.filter(({ e }) => e.limite > 0 && e.gastado >= e.limite).length,
    presupuestosPasados: alertas.presupuestosPasados,
    hayPagos: deGasto.length > 0,
    pendiente: pendienteMes,
    saldo,
    vencidos,
  };

  const enLaHoja = (lista: { b: BudgetRow; e: ReturnType<typeof estado> }[]): PresupuestoDeLaHoja[] =>
    lista
      .map(({ b, e }) => ({ id: b.sync_id, nombre: b.name?.trim() || "—", gastado: e.gastado, limite: e.limite, divisa: e.divisa, hasta: e.periodo.hasta, dias_restantes: e.dias_restantes, aproximado: e.aproximado }))
      .sort((a, z) => z.gastado / (z.limite || 1) - a.gastado / (a.limite || 1) || a.nombre.localeCompare(z.nombre, "es"));
  // «Mi mes» en Estadísticas: lo de ahora, de cobro a cobro. Un ciclo cerrado no cambia hasta cuándo se paga.
  const ciclo = diaDeCobro && sigueElCobro(l.periodo, { hoy, primerDia, diaDeCobro }) ? (tipo === "cobro" ? payCycle(hoy, diaDeCobro) : mes) : null;
  const delCiclo = ciclo && pendientesEn(ciclo, ciclo);

  return {
    hoy,
    periodo: { tipo, ...periodo },
    divisa,
    solo_gastos: l.soloGastos,
    total,
    partes,
    pesos: { budget: pesoVisible("budget", l.soloGastos), activity: pesoVisible("activity", l.soloGastos), bills: pesoVisible("bills", l.soloGastos), savings: pesoVisible("savings", false) },
    sin_datos: sinDatos,
    titular: titular(total, sinDatos.length, conAlertas),
    faltan: faltan(total, sinDatos),
    mensaje: mensajeDeLaTarjeta(partes, total, conAlertas),
    no_ve: noVe(alertas, l.soloGastos),
    alertas,
    para_decidir: ciclo && delCiclo && {
      presupuestos: enLaHoja(activos.map((b) => ({ b, e: estado(b, hoy, diaDeCobro) }))),
      pendiente: round2(sumar(delCiclo)),
      fechas_pendientes: delCiclo.length,
      suscripciones: deSuscripciones(delCiclo),
      hasta: ciclo.hasta,
    },
    hoja: {
      secciones: seccionesDe(l.soloGastos).map((s) => ({ seccion: s, estado: estadoDe(s, datos), motivo: motivoSinNota(s, datos) })),
      consejo: consejoDe(datos),
      presupuestos: enLaHoja(ahora),
      compromisos: {
        hay_pagos: deGasto.length > 0,
        pendiente: pendienteMes,
        fechas_pendientes: delMes.length,
        suscripciones: deSuscripciones(delMes),
        fin_de_mes: mes.hasta,
        saldo: round2(saldoHoy),
        diferencia_futura: round2(saldo - saldoHoy),
        vencidos,
        proximo: proximo ? pago(proximo) : null,
        pagos: delMes.map(pago),
        despues: despues && { nombre: nombreDe(despues.p), dia: despues.dia },
        ingresos: cobros.map(pago),
        en_negativo: enCurso && !l.soloGastos ? negativas : [],
      },
      ritmo: { racha: racha(l.diasAntes ? new Set([...diasReales, ...l.diasAntes]) : diasReales, hoy), hoy: diasReales.has(hoy), tira: tira(diasReales, hoy) },
      te_queda: teQueda,
    },
    aproximado,
  };
}

// ─── La lectura ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Los días que se leen de entrada para la racha (la tira enseña 14) y, si no se cortó en ellos, los de cada bloque anterior. */
const DIAS_DE_RACHA = 120;
const BLOQUE_DE_RACHA = 180;

const masTemprano = (a: Day, b: Day) => (a < b ? a : b);
const masTarde = (a: Day, b: Day) => (a > b ? a : b);

/**
 * Los días con registro anteriores a `desde`, por bloques y solo mientras la racha llegue hasta ahí. Casi siempre no lee nada:
 * basta con un día sin registros en lo ya leído. Solo la fecha: son los días, no los importes.
 */
async function diasDeRachaAntes(ctx: ToolContext, leidos: ReadonlySet<Day>, desde: Day, hoy: Day, tz: string): Promise<{ dias: Set<Day>; truncado: boolean }> {
  const dias = new Set<Day>();
  let primero = desde;
  let truncado = false;
  const sigue = () => {
    const todos = new Set([...leidos, ...dias]);
    const n = racha(todos, hoy);
    return n > 0 && addDays(hoy, todos.has(hoy) ? 1 - n : -n) <= primero;
  };
  while (!truncado && sigue()) {
    const inicio = addDays(primero, -BLOQUE_DE_RACHA);
    const r = await ctx.reader.all<Pick<TxRow, "date" | "local_day">>("tx_items", [
      ["select", "date,local_day"],
      NOT_DELETED,
      ["balance_adjustment_type", "is.null"],
      // Un día de margen a cada lado: el día exacto lo decide `txDay`.
      ["date", `gte.${zonedDayStartUtc(addDays(inicio, -1), tz).toISOString()}`],
      ["date", `lt.${zonedDayStartUtc(addDays(primero, 1), tz).toISOString()}`],
      ["order", "date.desc,sync_id.desc"],
    ]);
    for (const t of r.rows) {
      const d = txDay(t, tz);
      if (d !== null && d >= inicio && d < primero) dias.add(d);
    }
    primero = inicio;
    truncado = r.truncated;
  }
  return { dias, truncado };
}

export async function saludFinanciera(ctx: ToolContext, q: URLSearchParams): Promise<SaludFinanciera> {
  const cal = await calendarioDe(ctx);
  const { hoy, tz, primerDia } = cal;
  const periodo = leerPeriodo(q.get("periodo")) ?? { tipo: "mes" as const };
  const lim = limites(periodo, cal);
  const hoyUtc = todayUtcKey(ctx);

  const ignorar = <T>(p: Promise<T[]>): Promise<T[]> => p.catch(() => [] as T[]);
  const finDelRitmo = masTemprano(lim.hasta, hoy);
  const estadisticas = paraEstadisticas(ctx);
  const [lookup, budgets, creados, extras, pagos, cuentas, saldos, elegidas, ultimo, modo, compartido] = await Promise.all([
    loadLookup(ctx),
    ctx.reader.all<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED, ["order", "sync_id.asc"]]),
    ignorar(ctx.reader.all<{ sync_id: string; created_at: string | null }>("budgets", [["select", "sync_id,created_at"], NOT_DELETED, ["order", "sync_id.asc"]]).then((r) => r.rows)),
    leerExtras(ctx),
    ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<AccountRow>("accounts", [["select", COLUMNS.accounts], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<BalanceTx>("tx_items", [["select", COLUMNS.txBalance], NOT_DELETED, ["account_ref", "not.is.null"], ["order", "sync_id.asc"]]),
    ignorar(ctx.reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", "eq.panelMoneyAccountOverrides"]], 1)),
    estadisticas.reader.one<Pick<TxRow, "date" | "local_day">>(
      "tx_items",
      [["select", "date,local_day"], NOT_DELETED, ["balance_adjustment_type", "is.null"], ["date", `lt.${zonedDayStartUtc(addDays(finDelRitmo, 1), tz).toISOString()}`], ["order", "date.desc,sync_id.desc"]],
      1,
    ),
    ctx.reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", "eq.expensesOnlyMode"]], 1),
    compartidoDe(ctx.reader),
  ]);
  const soloGastos = modo[0]?.value === "true";

  const creadoDe = new Map(creados.map((c) => [c.sync_id.toLowerCase(), c.created_at ? dayInZone(c.created_at, tz) : null]));
  const presupuestos = budgets.rows.map((b) => ({ ...b, creado: creadoDe.get(b.sync_id.toLowerCase()) ?? null }));
  const reglas = new Map<string, ReglaDelLimite>();
  for (const b of presupuestos) {
    const { regla } = extrasDe(b.sync_id, b.period_type, extras);
    if (regla && isBudgetActive(b)) reglas.set(b.sync_id, regla);
  }
  let reglasDesde = hoy;
  let reglasHasta = hoy;

  // Los días que hay que leer: el período, el mes o el año de compromisos, los ciclos de los presupuestos y la racha.
  let desde = masTemprano(lim.desde, addDays(hoy, -DIAS_DE_RACHA));
  let hasta = masTarde(lim.hasta, hoy);
  const cmt = intervaloDeCompromisos(periodo.tipo, lim, hoy, cal.diaDeCobro);
  desde = masTemprano(desde, masTemprano(cmt.desde, monthStart(hoy)));
  hasta = masTarde(hasta, masTarde(cmt.hasta, monthEnd(hoy)));
  if (cal.diaDeCobro && sigueElCobro(periodo, cal)) {
    // «Para decidir hoy» mira el ciclo de ahora aunque el período sea uno de antes.
    const ahora = payCycle(hoy, cal.diaDeCobro);
    desde = masTemprano(desde, ahora.desde);
    hasta = masTarde(hasta, ahora.hasta);
    reglasDesde = masTemprano(reglasDesde, ahora.desde);
  }
  for (const b of presupuestos.filter(isBudgetActive)) {
    const p = { tipo: b.period_type ?? "monthly", creado: b.creado, desde: b.start_date ? dayInZone(b.start_date, tz) : null, hasta: b.end_date ? dayInZone(b.end_date, tz) : null };
    for (const c of [...ciclosDelPresupuesto(p, lim, primerDia), ...ciclosDelPresupuesto(p, { desde: hoy, hasta: hoy }, primerDia)]) {
      desde = masTemprano(desde, c.desde);
      hasta = masTarde(hasta, c.hasta);
      if (reglas.has(b.sync_id)) {
        reglasDesde = masTemprano(reglasDesde, c.desde);
        reglasHasta = masTarde(reglasHasta, c.hasta);
      }
    }
  }
  // Los presupuestos y lo ya pagado miran todos los movimientos; el ritmo y «Lo que te queda», los de Estadísticas.
  const [txs, propios, limiteDeRegla] = await Promise.all([
    loadTxInRange(ctx, desde, hasta, tz),
    compartido.estadisticas ? null : loadTxInRange(estadisticas, desde, hasta, tz),
    reglas.size > 0 ? leerLimites(ctx, { hoy, tz, desde: reglasDesde, hasta: reglasHasta, lookup, divisas: presupuestos.map((b) => b.currency_code) }) : null,
  ]);

  const deEstadisticas = propios ?? txs;
  const reales = new Set(deEstadisticas.rows.filter((t) => !t.balance_adjustment_type).map((t) => txDay(t, tz)).filter((d): d is Day => d !== null));
  const antes = await diasDeRachaAntes(estadisticas, reales, desde, hoy, tz);

  const divisa = resolvePreferredCurrency(cal.prefs, txs.rows.map((t) => t.preferred_currency_code)).code;
  // Tasas de los días que hay que convertir (como `panel.ts`) y de hoy (presupuestos, pagos y saldos van a la tasa de hoy).
  const claves = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== divisa)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day)
    .filter((d): d is string => !!d)
    .concat(hoyUtc)
    .sort();
  const rates = claves.length > 0 ? await loadRates(ctx, addDays(claves[0]!, -2), addDays(claves[claves.length - 1]!, 2)) : buildRateBook([]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const sctx: StatsContext = { today: hoy, tz, preferredCurrency: divisa, rates, groups };

  const r = calcularSalud({
    hoy,
    hoyUtc,
    tz,
    primerDia,
    diaDeCobro: cal.diaDeCobro,
    divisa,
    soloGastos,
    periodo,
    lookup,
    txs: txs.rows,
    deEstadisticas: deEstadisticas.rows,
    conCuenta: onScreen(deEstadisticas.rows, lookup),
    sinCuentasDeGrupos: !compartido.saldo,
    diasAntes: antes.dias,
    ultimoRegistro: ultimo[0] ? txDay(ultimo[0], tz) : null,
    presupuestos,
    limiteDe: (b, dia) => {
      const regla = reglas.get(b.sync_id);
      return regla && limiteDeRegla ? limiteDeRegla(b, regla, dia).limite : null;
    },
    pagos: pagos.rows,
    enlazados: txs.rows.filter((t) => t.scheduled_payment_ref),
    cuentas: cuentas.rows,
    saldos: saldos.rows,
    elegidas: leerElegidas(elegidas[0]?.value ?? null),
    sctx,
  });
  return { ...r, incompleto: txs.truncated || deEstadisticas.truncated || budgets.truncated || pagos.truncated || saldos.truncated || antes.truncado };
}
