/**
 * Pagos planificados por mes y el detalle de un pago (lote 8 de la auditoría del 16-dic-2026). Hasta aquí la web enseñaba
 * 30 días hacia delante y nada más.
 *
 * Las reglas son las de la app, y cada una dice de dónde sale:
 *
 * - Las fechas de cada mes, `paymentDatesInMonth` (port de `ScheduledPaymentDateCalculator`, `shared-core`).
 * - «Pagado», la regla de `paid.ts` (las N piezas enlazadas del mes pagan las N primeras fechas no saltadas) más el pago de una
 *   sola vez ya terminado (`ScheduledPaymentSummary.rowState`). Lo pagado suma con el importe real del movimiento
 *   (`displayAmount`).
 * - El estado de cada fecha, `ScheduledPaymentListLogic.rowState`: pagado › saltado › pausado › vencido › hoy › próximo.
 * - Los totales, `ScheduledPaymentCalendarLogic.monthTotals`: sin ingresos ni fechas saltadas; lo pagado cuenta siempre y lo
 *   pendiente solo si el pago está activo; «Por pagar» es lo que aún no venció y lo vencido va aparte. «Por cobrar» es lo
 *   mismo para los ingresos (en la app no hay cápsula: lo pide el encargo). Con la tasa de hoy, como `convertWithLatestRate`.
 * - Terminado y pausado, `ScheduledPaymentListLogic.isFinished` / `isPaused`.
 * - El detalle: las próximas 3 fechas (`ScheduledPaymentDetailLogic.upcomingOccurrences`), el historial de hasta 10 fechas en los
 *   últimos 4 meses (`pastOccurrences`), qué movimiento pagó cada una (`linkedOccurrences`) y los movimientos enlazados de los
 *   últimos 4 meses (`ScheduledPaymentsViewModel.fetchLinkedTransactions`).
 *
 * Con «Solo gastos» encendido los ingresos no salen en el mes: ni en las listas, ni en los totales, ni como filtro
 * (`ScheduledPaymentsViewModel.calculatePaymentData`). El detalle de uno sigue abriendo con su enlace.
 *
 * En lectura: marcar pagado, saltar o pausar sigue en el iPhone. Nota, aviso y «Estimado» se leen aparte: si a la nube le
 * falta una de esas columnas, el resto sale igual.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { addDays, addMonths, dayInZone, InvalidInputError, monthEnd, monthStart, txDay, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, type RateBook } from "../../../../shared-core/src/logic/fx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { monthlyMultiplier } from "../../../../shared-core/src/logic/recurring";
import { paymentDatesInMonth, skipKey, skippedKeys, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { num, round2 } from "../../../../shared-core/src/logic/types";
import { firstWeekday, loadLookup, loadPrefs, loadRates, resolvePreferredCurrency, todayUtcKey, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import { chargeKey, paidChargeTxs, type LinkedTx } from "../paid";
import { soloGastosDe } from "./soloGastos";

// ─── Lo que viaja ────────────────────────────────────────────────────────────────────────────────────────────────

export type Filtro = "todos" | "recurrentes" | "suscripciones" | "ingresos";
export const FILTROS: readonly Filtro[] = ["todos", "recurrentes", "suscripciones", "ingresos"];

/** El estado de una fecha, como la píldora de la app. */
export type Estado = "pagado" | "saltado" | "pausado" | "vencido" | "hoy" | "proximo";

/** Lo común de un pago en cualquier lista. */
export interface PagoBase {
  id: string;
  nombre: string;
  importe: number;
  divisa: string;
  movimiento: "gasto" | "ingreso";
  tipo: "suscripcion" | "recurrente" | "unico";
  /** «diaria», «semanal», «mensual», «anual» o «una_vez». */
  frecuencia: string;
  cada: number;
  categoria: string | null;
  /** En qué filtros sale (siempre «todos»). */
  filtros: Filtro[];
}

export interface FechaDePago extends PagoBase {
  dia: Day;
  /** Días desde hoy (negativo: ya pasó). */
  en_dias: number;
  estado: Estado;
  activo: boolean;
  /** Pagado: el importe y la divisa del movimiento que lo pagó (lo que suma en «Pagado»). */
  pagado_con: { importe: number; divisa: string } | null;
}

export interface Totales {
  pagado: number;
  por_pagar: number;
  vencido: number;
  por_cobrar: number;
}

export interface PagoFuera extends PagoBase {
  estado: "pausado" | "terminado";
}

export interface Suscripcion {
  id: string;
  nombre: string;
  importe: number;
  divisa: string;
  frecuencia: string;
  cada: number;
  proximo_cobro: Day | null;
  equivalente_mensual_en_divisa_preferida: number | null;
  categoria: string | null;
}

export interface MesDePagos {
  zona_horaria: string;
  divisa: string;
  /** AAAA-MM. */
  mes: string;
  hoy: Day;
  primer_dia_semana: 1 | 2;
  fechas: FechaDePago[];
  totales: Record<Filtro, Totales>;
  pausados: PagoFuera[];
  terminados: PagoFuera[];
  suscripciones: Suscripcion[];
  suscripciones_mensual: number;
  /** «Solo gastos» está encendido: no hay ingresos que filtrar. */
  solo_gastos: boolean;
  /** Hay algún pago planificado a la vista (de cualquier mes). Sin ninguno, la pantalla enseña su vacío. */
  hay_pagos: boolean;
  aproximado: boolean;
  incompleto: boolean;
}

// ─── Reglas puras ─────────────────────────────────────────────────────────────────────────────────────────────────

/** `ScheduledPaymentListLogic.isFinished`: inactivo y, si es de una vez, ya pagado; si se repite, pasada su fecha de fin. */
export function esTerminado(p: ScheduleRow): boolean {
  if (p.is_active !== false) return false;
  if (p.is_recurring === false) return p.last_paid_date != null;
  if (p.end_date && p.next_due_date) return Date.parse(p.next_due_date) > Date.parse(p.end_date);
  return false;
}

/** `ScheduledPaymentListLogic.rowState`. */
export function estadoDeFecha(o: { pagado: boolean; saltado: boolean; pausado: boolean; enDias: number }): Estado {
  if (o.pagado) return "pagado";
  if (o.saltado) return "saltado";
  if (o.pausado) return "pausado";
  if (o.enDias < 0) return "vencido";
  if (o.enDias === 0) return "hoy";
  return "proximo";
}

function dayDiff(from: Day, to: Day): number {
  return Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000);
}

/** El día saltado que guarda una clave de `skipped_dates_raw` (la inversa de `skipKey`: en una zona por delante de UTC, la clave es el día anterior). */
export function diaSaltado(clave: string, tz: string): Day | null {
  const k = clave.trim().slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(k)) return null;
  for (const d of [k, addDays(k, 1), addDays(k, -1)]) if (skipKey(d, tz) === k) return d;
  return null;
}

const FREQ: Record<string, string> = { daily: "diaria", weekly: "semanal", monthly: "mensual", yearly: "anual" };

function base(p: ScheduleRow, refs: Pick<Lookup, "subcategories" | "categories">): PagoBase {
  const movimiento = (p.transaction_type ?? "expense") === "income" ? "ingreso" : "gasto";
  const sub = p.subcategory_ref ? refs.subcategories.get(p.subcategory_ref) : undefined;
  const cat = sub?.category_ref ? refs.categories.get(sub.category_ref) : undefined;
  const filtros: Filtro[] = ["todos"];
  if (p.payment_category === "recurring") filtros.push("recurrentes");
  if (p.payment_category === "subscription") filtros.push("suscripciones");
  if (movimiento === "ingreso") filtros.push("ingresos");
  return {
    id: p.sync_id,
    nombre: p.name ?? "(sin nombre)",
    importe: round2(Math.abs(num(p.amount) ?? 0)),
    divisa: (p.currency_code ?? "USD").toUpperCase(),
    movimiento,
    tipo: p.is_recurring === false ? "unico" : p.payment_category === "subscription" ? "suscripcion" : "recurrente",
    frecuencia: p.is_recurring === false ? "una_vez" : (FREQ[p.recurrence_type ?? "monthly"] ?? "mensual"),
    cada: Math.max(1, p.recurrence_interval ?? 1),
    categoria: sub?.name ?? cat?.name ?? null,
    filtros,
  };
}

/**
 * La primera fecha de cobro desde `hoy` (incluido) que no está saltada ni pagada, buscando `meses` meses. Sin ninguna, `null`:
 * nunca una fecha pasada (antes, una suscripción cuyo próximo cobro estaba saltado caía en `next_due_date`).
 */
export function proximoCobro(p: ScheduleRow, hoy: Day, tz: string, fw: 1 | 2, pagadas: ReadonlySet<string> = new Set(), meses = 24): Day | null {
  const skipped = skippedKeys(p);
  const id = p.sync_id.toLowerCase();
  for (let i = 0, mo = monthStart(hoy); i < meses; i++, mo = addMonths(mo, 1)) {
    for (const d of paymentDatesInMonth(p, mo, tz, fw, hoy)) {
      if (d < hoy || skipped.has(skipKey(d, tz)) || pagadas.has(chargeKey(id, d))) continue;
      return d;
    }
  }
  return null;
}

export interface Contexto {
  hoy: Day;
  hoyUtc: string;
  tz: string;
  fw: 1 | 2;
  divisa: string;
  tasas: RateBook;
}

/** Movimiento enlazado con lo que hace falta para el importe pagado y el historial. */
export interface Enlazado extends LinkedTx {
  sync_id?: string;
  amount?: number | string | null;
  currency_code?: string | null;
  note?: string | null;
  account_ref?: string | null;
}

/** El mes `mes` (primer día) de todos los pagos: cada fecha con su estado, los totales por filtro y lo que va aparte. */
export function calcularMes(
  pagos: ScheduleRow[],
  enlazados: Enlazado[],
  refs: Pick<Lookup, "subcategories" | "categories">,
  mes: Day,
  c: Contexto,
): Omit<MesDePagos, "zona_horaria" | "incompleto" | "hay_pagos" | "solo_gastos"> {
  const pagadas = paidChargeTxs(pagos, enlazados, [mes], c.tz, c.fw, c.hoy);
  const fechas: FechaDePago[] = [];
  const pausados: PagoFuera[] = [];
  const terminados: PagoFuera[] = [];
  const acum = Object.fromEntries(FILTROS.map((f) => [f, { pagado: 0, por_pagar: 0, vencido: 0, por_cobrar: 0 }])) as Record<Filtro, Totales>;
  let aproximado = false;
  const convertir = (importe: number, divisa: string): number | null => {
    const v = convertOn(importe, divisa, c.divisa, c.hoyUtc, c.tasas);
    if (!v) {
      aproximado = true;
      return null;
    }
    if (v.quality !== "exact") aproximado = true;
    return v.value;
  };

  for (const p of pagos) {
    const b = base(p, refs);
    const activo = p.is_active !== false;
    const terminado = esTerminado(p);
    if (!activo) (terminado ? terminados : pausados).push({ ...b, estado: terminado ? "terminado" : "pausado" });
    const skipped = skippedKeys(p);
    const id = p.sync_id.toLowerCase();
    for (const d of paymentDatesInMonth(p, mes, c.tz, c.fw, c.hoy)) {
      const saltado = skipped.has(skipKey(d, c.tz));
      const tx = saltado ? undefined : pagadas.get(chargeKey(id, d));
      const pagado = !saltado && (tx !== undefined || (terminado && p.is_recurring === false));
      // Pausados y terminados van aparte; solo su fecha ya pagada sale en el mes (cuenta en «Pagado»).
      if (!activo && !pagado) continue;
      const enDias = dayDiff(c.hoy, d);
      const estado = estadoDeFecha({ pagado, saltado, pausado: !activo && !terminado, enDias });
      const txImporte = tx ? num(tx.amount ?? null) : null;
      const pagadoCon = tx && txImporte !== null ? { importe: round2(Math.abs(txImporte)), divisa: (tx.currency_code ?? b.divisa).toUpperCase() } : null;
      fechas.push({ ...b, dia: d, en_dias: enDias, estado, activo, pagado_con: pagadoCon });

      if (saltado) continue;
      const [importe, divisa] = pagadoCon ? [pagadoCon.importe, pagadoCon.divisa] : [b.importe, b.divisa];
      const v = convertir(importe, divisa);
      if (v === null) continue;
      for (const f of b.filtros) {
        const t = acum[f];
        if (b.movimiento === "ingreso") {
          if (!pagado && activo) t.por_cobrar += v;
        } else if (pagado) t.pagado += v;
        else if (activo) {
          if (estado === "vencido") t.vencido += v;
          else t.por_pagar += v;
        }
      }
    }
  }

  // Suscripciones activas de gasto, con su próximo cobro (el arreglo) y su equivalente mensual (`listar_recurrentes`).
  const suscripciones: Suscripcion[] = [];
  let mensual = 0;
  const pagadasHoy = paidChargeTxs(pagos, enlazados, [monthStart(c.hoy)], c.tz, c.fw, c.hoy);
  for (const p of pagos) {
    if (p.is_active === false || p.payment_category !== "subscription" || (p.transaction_type ?? "expense") !== "expense") continue;
    const b = base(p, refs);
    const m = convertOn(b.importe * monthlyMultiplier(p), b.divisa, c.divisa, c.hoyUtc, c.tasas);
    if (m) mensual += m.value;
    suscripciones.push({
      id: b.id,
      nombre: b.nombre,
      importe: b.importe,
      divisa: b.divisa,
      frecuencia: b.frecuencia,
      cada: b.cada,
      proximo_cobro: proximoCobro(p, c.hoy, c.tz, c.fw, new Set(pagadasHoy.keys())),
      equivalente_mensual_en_divisa_preferida: m ? round2(m.value) : null,
      categoria: b.categoria,
    });
  }
  suscripciones.sort(
    (a, b) => (b.equivalente_mensual_en_divisa_preferida ?? 0) - (a.equivalente_mensual_en_divisa_preferida ?? 0) || a.nombre.localeCompare(b.nombre, "es"),
  );

  fechas.sort((a, b) => (a.dia === b.dia ? a.nombre.localeCompare(b.nombre, "es") : a.dia < b.dia ? -1 : 1));
  const porNombre = (a: PagoBase, b: PagoBase) => a.nombre.localeCompare(b.nombre, "es");
  const totales = Object.fromEntries(
    FILTROS.map((f) => [f, { pagado: round2(acum[f].pagado), por_pagar: round2(acum[f].por_pagar), vencido: round2(acum[f].vencido), por_cobrar: round2(acum[f].por_cobrar) }]),
  ) as Record<Filtro, Totales>;
  return {
    divisa: c.divisa,
    mes: mes.slice(0, 7),
    hoy: c.hoy,
    primer_dia_semana: c.fw,
    fechas,
    totales,
    pausados: pausados.sort(porNombre),
    terminados: terminados.sort(porNombre),
    suscripciones,
    suscripciones_mensual: round2(mensual),
    aproximado,
  };
}

/** `?mes=AAAA-MM`, a cinco años de hoy como mucho. Sin `mes`, el de hoy. */
export function leerMes(valor: string | null, hoy: Day): Day {
  if (valor === null || valor === "") return monthStart(hoy);
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(valor)) throw new InvalidInputError("mes no es válido");
  const mes = `${valor}-01`;
  if (mes < addMonths(monthStart(hoy), -60) || mes > addMonths(monthStart(hoy), 60)) throw new InvalidInputError("mes fuera de rango");
  return mes;
}

// ─── El calendario ────────────────────────────────────────────────────────────────────────────────────────────────

export type Marca = "vencido" | "pagado" | "pendiente" | "saltado";

/** La marca de un día a partir de sus fechas (`ScheduledPaymentCalendarLogic.dayMark`, más pendiente y saltado para el resto: sin logos, un día con pagos lleva marca). La usa el calendario (`PagosCalendario.tsx`). */
export function marcaDelDia(fechas: readonly Pick<FechaDePago, "estado">[]): Marca | null {
  if (fechas.length === 0) return null;
  if (fechas.some((f) => f.estado === "vencido")) return "vencido";
  const vivas = fechas.filter((f) => f.estado !== "saltado");
  if (vivas.length === 0) return "saltado";
  if (vivas.every((f) => f.estado === "pagado")) return "pagado";
  return "pendiente";
}

/** Las celdas del mes: `null` para los huecos antes del día 1. `fw`: 1 = la semana empieza el domingo, 2 = el lunes. */
export function celdasDelMes(mes: string, fw: 1 | 2): (string | null)[] {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const primero = new Date(Date.UTC(y, m - 1, 1)).getUTCDay(); // 0 = domingo
  const hueco = (primero - (fw === 1 ? 0 : 1) + 7) % 7;
  const dias = new Date(Date.UTC(y, m, 0)).getUTCDate();
  return [...Array<null>(hueco).fill(null), ...Array.from({ length: dias }, (_, i) => `${mes}-${String(i + 1).padStart(2, "0")}`)];
}

// ─── El detalle ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Una fecha del historial o de las próximas, con el movimiento que la pagó si lo hay. */
export interface FechaDelDetalle {
  dia: Day;
  estado: Estado;
  pagado_con: { id: string | null; dia: Day | null; importe: number; divisa: string } | null;
}

export interface RegistroEnlazado {
  id: string | null;
  dia: Day | null;
  importe: number;
  divisa: string;
  nota: string | null;
  cuenta: string | null;
}

export interface Extras {
  note?: string | null;
  notify_on_due_date?: boolean | null;
  notify_days_before?: number | null;
  is_variable_amount?: boolean | null;
}

export interface DetalleDePago extends PagoBase {
  activo: boolean;
  estado: "activo" | "pausado" | "terminado";
  cuenta: string | null;
  /** Monto estimado: el real se ajusta al aprobarlo. `null` si la nube no lo dice. */
  estimado: boolean | null;
  dia_del_mes: number | null;
  dias_semana: number[];
  proxima_fecha: Day | null;
  fecha_fin: Day | null;
  proximas: Day[];
  historial: FechaDelDetalle[];
  saltadas: Day[];
  aviso: { el_dia: boolean; dias_antes: number } | null;
  nota: string | null;
  registros: RegistroEnlazado[];
  hoy: Day;
}

/**
 * `ScheduledPaymentDetailLogic.linkedOccurrences`: dentro de cada mes, los movimientos del mes cubren las fechas del mes por
 * orden, saltándose las saltadas. Devuelve índice de fecha → índice de movimiento.
 */
export function fechasEnlazadas(fechas: Day[], diasEnlazados: Day[], saltada: (d: Day) => boolean = () => false): Map<number, number> {
  const porMes = <T>(xs: T[], dia: (x: T) => Day) => {
    const m = new Map<string, number[]>();
    xs.forEach((x, i) => {
      const k = dia(x).slice(0, 7);
      m.set(k, [...(m.get(k) ?? []), i]);
    });
    return m;
  };
  const fechasPorMes = porMes(fechas, (d) => d);
  const enlazadosPorMes = porMes(diasEnlazados, (d) => d);
  const out = new Map<number, number>();
  for (const [mes, idx] of fechasPorMes) {
    const cola = [...(enlazadosPorMes.get(mes) ?? [])].sort((a, b) => (diasEnlazados[a]! < diasEnlazados[b]! ? -1 : diasEnlazados[a]! > diasEnlazados[b]! ? 1 : a - b));
    for (const i of [...idx].sort((a, b) => (fechas[a]! < fechas[b]! ? -1 : 1))) {
      if (cola.length === 0 || saltada(fechas[i]!)) continue;
      out.set(i, cola.shift()!);
    }
  }
  return out;
}

/**
 * «Próxima fecha» del detalle, como `ScheduledPaymentDetailLogic.nextDate(nextDueDate:)`: desde `next_due_date` (que puede
 * estar vencida y sin pagar: entonces se queda), la primera fecha del pago en 13 meses que no se saltó ni se pagó. Sin
 * `next_due_date`, la primera desde hoy (`proximoCobro`).
 */
export function proximaDelDetalle(p: ScheduleRow, diasEnlazados: Day[], c: Pick<Contexto, "hoy" | "tz" | "fw">): Day | null {
  if (!p.next_due_date) return proximoCobro(p, c.hoy, c.tz, c.fw);
  const desde = dayInZone(p.next_due_date, c.tz);
  const skipped = skippedKeys(p);
  const saltada = (d: Day) => skipped.has(skipKey(d, c.tz));
  const todas: Day[] = [];
  for (let i = 0, mo = monthStart(desde); i <= 13; i++, mo = addMonths(mo, 1)) todas.push(...paymentDatesInMonth(p, mo, c.tz, c.fw, c.hoy));
  const unicas = [...new Set(todas)].sort();
  const pagadas = new Set(fechasEnlazadas(unicas, diasEnlazados, saltada).keys());
  const i = unicas.findIndex((d, k) => d >= desde && !saltada(d) && !pagadas.has(k));
  return i === -1 ? desde : unicas[i]!;
}

/** El detalle de un pago. `enlazados`: sus movimientos de los últimos 4 meses en adelante, ya ordenados del más nuevo al más viejo. */
export function calcularDetalle(p: ScheduleRow, enlazados: Enlazado[], refs: Lookup, extras: Extras | null, c: Pick<Contexto, "hoy" | "tz" | "fw">): DetalleDePago {
  const b = base(p, refs);
  const activo = p.is_active !== false;
  const terminado = esTerminado(p);
  const skipped = skippedKeys(p);
  const saltada = (d: Day) => skipped.has(skipKey(d, c.tz));
  const hoyMes = monthStart(c.hoy);
  const en = (mo: Day) => paymentDatesInMonth(p, mo, c.tz, c.fw, c.hoy);

  // Próximas: las 3 primeras después de hoy, mirando 12 meses (solo si se repite).
  const proximas: Day[] = [];
  if (p.is_recurring !== false) {
    for (let i = 0; i <= 12 && proximas.length < 3; i++) for (const d of en(addMonths(hoyMes, i))) if (d > c.hoy) proximas.push(d);
  }
  const proximasUnicas = [...new Set(proximas)].sort().slice(0, 3);

  // Historial: hasta 10 fechas de los últimos 4 meses (este incluido) que ya llegaron.
  const pasadas: Day[] = [];
  for (let i = 0; i <= 3; i++) for (const d of en(addMonths(hoyMes, -i))) if (d <= c.hoy) pasadas.push(d);
  const historialDias = [...new Set(pasadas)].sort().reverse().slice(0, 10);

  const diasTx = enlazados.map((t) => txDay(t, c.tz));
  const conDia = enlazados.map((t, i) => ({ t, dia: diasTx[i] })).filter((x): x is { t: Enlazado; dia: Day } => x.dia !== null);
  const fechas = [...historialDias, ...proximasUnicas];
  const enlaces = fechasEnlazadas(
    fechas,
    conDia.map((x) => x.dia),
    saltada,
  );
  const pagoDe = (i: number) => {
    const j = enlaces.get(i);
    if (j === undefined) return null;
    const { t, dia } = conDia[j]!;
    return { id: t.sync_id ?? null, dia, importe: round2(Math.abs(num(t.amount ?? null) ?? 0)), divisa: (t.currency_code ?? b.divisa).toUpperCase() };
  };
  const historial: FechaDelDetalle[] = historialDias.map((d, i) => {
    const pagado_con = pagoDe(i);
    const pausado = !activo && !terminado;
    return { dia: d, estado: estadoDeFecha({ pagado: pagado_con !== null, saltado: saltada(d), pausado, enDias: dayDiff(c.hoy, d) }), pagado_con };
  });
  // Una próxima ya pagada (por adelantado) también es historial.
  proximasUnicas.forEach((d, k) => {
    const pagado_con = pagoDe(historialDias.length + k);
    if (pagado_con) historial.unshift({ dia: d, estado: "pagado", pagado_con });
  });

  const saltadas = [...skipped].map((k) => diaSaltado(k, c.tz)).filter((d): d is Day => d !== null).sort().reverse();
  const cuenta = p.account_ref ? (refs.accounts.get(p.account_ref)?.name ?? null) : null;
  const avisoDias = extras?.notify_days_before ?? 0;
  const aviso = extras && (extras.notify_on_due_date || avisoDias > 0) ? { el_dia: extras.notify_on_due_date === true, dias_antes: Math.max(0, avisoDias) } : null;

  return {
    ...b,
    activo,
    estado: activo ? "activo" : terminado ? "terminado" : "pausado",
    cuenta,
    estimado: extras ? extras.is_variable_amount === true : null,
    dia_del_mes: p.recurrence_type === "monthly" || p.recurrence_type == null ? (p.day_of_month ?? (p.next_due_date ? Number(dayInZone(p.next_due_date, c.tz).slice(8, 10)) : null)) : null,
    dias_semana: p.recurrence_type === "weekly" ? [...new Set(String(Array.isArray(p.selected_weekdays) ? p.selected_weekdays.join(",") : (p.selected_weekdays ?? "")).split(",").map(Number).filter((n) => n >= 1 && n <= 7))].sort() : [],
    proxima_fecha: activo ? proximaDelDetalle(p, conDia.map((x) => x.dia), c) : null,
    fecha_fin: p.end_date ? dayInZone(p.end_date, c.tz) : null,
    proximas: activo ? proximasUnicas : [],
    historial,
    saltadas,
    aviso,
    nota: extras?.note?.trim() ? extras.note.trim() : null,
    registros: conDia
      .map(({ t, dia }) => ({
        id: t.sync_id ?? null,
        dia,
        importe: round2(Math.abs(num(t.amount ?? null) ?? 0)),
        divisa: (t.currency_code ?? b.divisa).toUpperCase(),
        nota: t.note?.trim() ? t.note.trim() : null,
        cuenta: t.account_ref ? (refs.accounts.get(t.account_ref)?.name ?? null) : null,
      }))
      .sort((a, b) => (a.dia < b.dia ? 1 : a.dia > b.dia ? -1 : 0)),
    hoy: c.hoy,
  };
}

// ─── Las lecturas ─────────────────────────────────────────────────────────────────────────────────────────────────

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EXTRAS = "sync_id,note,notify_on_due_date,notify_days_before,is_variable_amount";

async function contexto(ctx: ToolContext) {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zone = await zoneOf(ctx, {}, prefsP);
  const prefs = await prefsP;
  const tz = zone.tz;
  return { prefs, tz, hoy: dayInZone(ctx.now, tz), hoyUtc: todayUtcKey(ctx), fw: firstWeekday(prefs, {}) };
}

/** `GET /api/pagos/mes?mes=AAAA-MM&sin=<id>`. `sin`: el pago que espera su borrado, que no sale ni cuenta en los totales. */
export async function pagosDelMes(ctx: ToolContext, q: URLSearchParams): Promise<MesDePagos> {
  const { prefs, tz, hoy, hoyUtc, fw } = await contexto(ctx);
  const mes = leerMes(q.get("mes"), hoy);
  const soloGastosP = soloGastosDe(ctx.reader);
  soloGastosP.catch(() => undefined);
  // El mes pedido y el de hoy (las suscripciones miran lo pagado del mes en curso); un día de margen a cada lado.
  const desdeMes = mes < monthStart(hoy) ? mes : monthStart(hoy);
  const hastaMes = mes > monthStart(hoy) ? mes : monthStart(hoy);
  const from = zonedDayStartUtc(addDays(desdeMes, -1), tz).toISOString();
  const to = zonedDayStartUtc(addDays(monthEnd(hastaMes), 2), tz).toISOString();
  const sin = q.get("sin")?.toLowerCase();
  const [leidos, linked, lookup, tasas] = await Promise.all([
    ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<Enlazado>("tx_items", [
      ["select", "sync_id,scheduled_payment_ref,date,local_day,amount,currency_code"],
      NOT_DELETED,
      ["scheduled_payment_ref", "not.is.null"],
      ["and", `(date.gte."${from}",date.lt."${to}")`],
      ["order", "date.asc,sync_id.asc"],
    ]),
    loadLookup(ctx),
    loadRates(ctx, hoyUtc),
  ]);
  const payments = { ...leidos, rows: leidos.rows.filter((p) => p.sync_id.toLowerCase() !== sin) };
  const divisa = resolvePreferredCurrency(prefs, payments.rows.map((p) => p.currency_code)).code;
  const soloGastos = await soloGastosP;
  const pagos = soloGastos ? payments.rows.filter((p) => p.transaction_type !== "income") : payments.rows;
  const r = calcularMes(pagos, linked.rows, lookup, mes, { hoy, hoyUtc, tz, fw, divisa, tasas });
  return { zona_horaria: tz, ...r, solo_gastos: soloGastos, hay_pagos: pagos.length > 0, incompleto: payments.truncated || linked.truncated };
}

/** `GET /api/pagos/detalle?id=`. `null` si el pago no está (la pantalla dice «Pago no encontrado»). */
export async function detalleDePago(ctx: ToolContext, q: URLSearchParams): Promise<{ pago: DetalleDePago | null; incompleto: boolean }> {
  const id = q.get("id") ?? "";
  if (!UUID.test(id)) throw new InvalidInputError("id no es válido");
  const { tz, hoy, fw } = await contexto(ctx);
  const desde = zonedDayStartUtc(addMonths(hoy, -4), tz).toISOString();
  const [payments, linked, lookup, extras] = await Promise.all([
    ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["sync_id", `eq.${id}`]]),
    ctx.reader.all<Enlazado>("tx_items", [
      ["select", "sync_id,scheduled_payment_ref,date,local_day,amount,currency_code,note,account_ref"],
      NOT_DELETED,
      ["scheduled_payment_ref", `eq.${id}`],
      ["date", `gte.${desde}`],
      ["order", "date.desc,sync_id.asc"],
    ]),
    loadLookup(ctx),
    // Columnas que el rol puede no ver todavía: si falla, el detalle sale sin nota, aviso ni «Estimado».
    ctx.reader.all<Extras>("scheduled_payments", [["select", EXTRAS], NOT_DELETED, ["sync_id", `eq.${id}`]]).then(
      (r) => r.rows[0] ?? null,
      () => null,
    ),
  ]);
  const p = payments.rows[0];
  if (!p) return { pago: null, incompleto: false };
  return { pago: calcularDetalle(p, linked.rows, lookup, extras, { hoy, tz, fw }), incompleto: linked.truncated };
}
