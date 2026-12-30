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
 * - Los totales, los de la cabecera de la app (`ScheduledPaymentsViewModel.ensureMonthlyTotalsCached`): sin ingresos ni fechas
 *   saltadas; lo pagado cuenta siempre y lo pendiente solo si el pago está activo. «Por pagar» es TODO lo que falta, también
 *   lo vencido, y «Vencido» dice cuánto de eso ya venció (YAL-823). «Por cobrar» es lo mismo para los ingresos (en la app no
 *   hay cápsula: lo pide el encargo). Con la tasa de hoy, como `convertWithLatestRate`.
 * - «≈» en un total: si suma un monto estimado sin pagar, o si lo convertido con una tasa dudosa pesa en él
 *   (`ScheduledPaymentCalendarLogic.RatedSum` y `monthEstimates`).
 * - Los próximos de otros meses (`siguientes`), `ScheduledPaymentsUpcomingLogic`: con el mes de hoy a la vista, cada pago sin
 *   nada pendiente en él suma su siguiente fecha. Los usa la tarjeta del Panel.
 * - Terminado y pausado, `ScheduledPaymentListLogic.isFinished` / `isPaused`.
 * - El detalle: las próximas 3 fechas (`ScheduledPaymentDetailLogic.upcomingOccurrences`), el historial de hasta 10 fechas en los
 *   últimos 4 meses (`pastOccurrences`), qué movimiento pagó cada una (`linkedOccurrences`) y los movimientos enlazados de los
 *   últimos 4 meses (`ScheduledPaymentsViewModel.fetchLinkedTransactions`).
 *
 * Con «Solo gastos» encendido los ingresos no salen en el mes: ni en las listas, ni en los totales, ni como filtro
 * (`ScheduledPaymentsViewModel.calculatePaymentData`). El detalle de uno sigue abriendo con su enlace.
 *
 * - Lo de arriba del detalle (`arriba`, YAL-851): la etiqueta de `ScheduledPaymentDetailView.topStatus`, si el mes en curso ya
 *   está hecho (`currentMonthSettled`, `settledMonth`) y a qué fecha apuntan «Ya lo pagué» y «Saltar» (`actionTarget`).
 * - Un préstamo del banco (`prestamo`, YAL-856): qué cuota es, cuánto debes y su avance; se abre en Cuotas.
 * - Los registros que se ofrecen para una fecha (`candidatosDePago`), `fetchCandidateTransactions`.
 *
 * Marcar pagado, saltar y deshacerlo se escriben en `escrituraPagos.ts`. Nota, aviso y «Estimado» se leen aparte: si a la nube
 * le falta una de esas columnas, el resto sale igual.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { addDays, addMonths, dayInZone, InvalidInputError, monthEnd, monthStart, txDay, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { convertOn, type RateBook } from "../../../../shared-core/src/logic/fx";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { monthlyMultiplier } from "../../../../shared-core/src/logic/recurring";
import { paymentDatesInMonth, skipKey, skippedKeys, withLinkedDays, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { isIncomeOf } from "../../../../shared-core/src/logic/summary";
import { num, round2 } from "../../../../shared-core/src/logic/types";
import { firstWeekday, loadLookup, loadPrefs, loadRates, resolvePreferredCurrency, todayUtcKey, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import { chargeKey, paidChargeTxs, type LinkedTx } from "../paid";
import { porParecido, ventana } from "../pagosFechas";
import { leerParticipantes } from "../repartoDePago";
import { avanceDePrestamo, datosDePrestamo, numeroDeCuota } from "./cuotasCalculo";
import { soloGastosDe } from "./soloGastos";

// ─── Lo que viaja ────────────────────────────────────────────────────────────────────────────────────────────────

export type Filtro = "todos" | "recurrentes" | "suscripciones" | "ingresos";
export const FILTROS: readonly Filtro[] = ["todos", "recurrentes", "suscripciones", "ingresos"];

/** El estado de una fecha, como la píldora de la app. */
export type Estado = "pagado" | "saltado" | "pausado" | "vencido" | "hoy" | "proximo";

/** Lo que dice la fila de un préstamo del banco (`PrestamoFilaLogic`): la cuota de SU fecha, y lo que debes y el avance de HOY. */
export interface AvanceEnFila {
  /** `null` si la fecha cae fuera del préstamo. */
  cuota: number | null;
  cuotas: number;
  debes: number;
  /** Las pagadas sobre el total (0…1). */
  fraccion: number;
  terminado: boolean;
}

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
  /** Solo en un préstamo del banco: se abre en Cuotas (YAL-856). */
  prestamo?: AvanceEnFila;
  /** El logo elegido a mano (`none`, ninguno); sin él, el del nombre (`app/logos/comercios.ts`). */
  logo?: string;
  /** La foto propia, que gana al logo. */
  foto?: string;
  /** Se comparte con un grupo (PAGO-24): `importe` es tu parte. */
  compartido?: CompartidoEnFila;
}

export interface CompartidoEnFila {
  /** Lo que cuesta entero. */
  total: number;
  /** Entre cuántas personas. */
  entre: number;
  tipo: string;
}

export interface FechaDePago extends PagoBase {
  dia: Day;
  /** Días desde hoy (negativo: ya pasó). */
  en_dias: number;
  estado: Estado;
  activo: boolean;
  /** Pagado: el importe y la divisa del movimiento que lo pagó (lo que suma en «Pagado»). */
  pagado_con: { importe: number; divisa: string } | null;
  /** Monto variable y aún sin un registro que diga cuánto costó: lleva «≈». */
  estimado: boolean;
}

export interface Totales {
  pagado: number;
  /** Lo que falta pagar del mes, con lo vencido dentro. */
  por_pagar: number;
  /** La parte de `por_pagar` que ya venció. */
  vencido: number;
  por_cobrar: number;
  /** Lo pagado y lo que falta, juntos. */
  total: number;
  /** Qué cifras llevan «≈». */
  aprox: { pagado: boolean; por_pagar: boolean; vencido: boolean; por_cobrar: boolean; total: boolean };
  /** Alguna de esas «≈» viene de un cambio de moneda sin la tasa exacta. */
  tasa_dudosa: boolean;
}

type Cifra = "pagado" | "por_pagar" | "vencido" | "por_cobrar";

/** Una suma y lo que hace falta para saber si lleva «≈». */
class Suma {
  total = 0;
  private dudoso = 0;
  private estimado = false;
  add(v: number, dudoso: boolean, estimado: boolean): void {
    this.total += v;
    if (dudoso) this.dudoso += Math.abs(v);
    if (estimado && v !== 0) this.estimado = true;
  }
  mas(o: Suma): Suma {
    const r = new Suma();
    r.total = this.total + o.total;
    r.dudoso = this.dudoso + o.dudoso;
    r.estimado = this.estimado || o.estimado;
    return r;
  }
  /** Lo convertido con una tasa dudosa pesa en la cifra (`ApproximateMarkThreshold`: un 5 %). */
  get porTasa(): boolean {
    return marksApproximate(this.dudoso, this.total);
  }
  get aprox(): boolean {
    return this.estimado || this.porTasa;
  }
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
  logo?: string;
  foto?: string;
  compartido?: CompartidoEnFila;
}

export interface MesDePagos {
  zona_horaria: string;
  divisa: string;
  /** AAAA-MM. */
  mes: string;
  hoy: Day;
  primer_dia_semana: 1 | 2;
  fechas: FechaDePago[];
  /** Con el mes de hoy: la siguiente fecha, en otro mes, de cada pago activo que ya no tiene nada pendiente en este. */
  siguientes: FechaDePago[];
  totales: Record<Filtro, Totales>;
  pausados: PagoFuera[];
  terminados: PagoFuera[];
  suscripciones: Suscripcion[];
  suscripciones_mensual: number;
  /** «Solo gastos» está encendido: no hay ingresos que filtrar. */
  solo_gastos: boolean;
  /** Hay algún pago planificado a la vista (de cualquier mes). Sin ninguno, la pantalla enseña su vacío. */
  hay_pagos: boolean;
  /** Algún importe no entró en los totales: Yala no reconoce su divisa. */
  sin_convertir: boolean;
  incompleto: boolean;
}

// ─── Reglas puras ─────────────────────────────────────────────────────────────────────────────────────────────────

/** `ScheduledPaymentListLogic.isFinished`: inactivo y, si es de una vez, ya pagado; si se repite, pasada su fecha de fin. */
/**
 * Uno compartido con un grupo no tiene un registro suyo que lo diga: el gasto está en el grupo. Una fecha está apuntada si la
 * próxima ya pasó de ella y se pagó ese día o después (`recordPaidOccurrence` mueve las dos cosas).
 */
export function apuntadoEnElGrupo(p: Pick<ScheduleRow, "last_paid_date" | "next_due_date" | "is_recurring" | "is_active">, dia: Day, tz: string): boolean {
  if (!p.last_paid_date || !p.next_due_date) return false;
  // Uno de una sola vez no tiene fecha siguiente: al apuntarlo se termina.
  if (p.is_recurring === false) return p.is_active === false && dia === dayInZone(p.next_due_date, tz);
  return dia < dayInZone(p.next_due_date, tz) && dia <= dayInZone(p.last_paid_date, tz);
}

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

/** La primera fecha sin saltar en los 24 meses que siguen a `mes` (`ScheduledPaymentsUpcomingLogic.nextOccurrence`). */
function siguienteDeOtroMes(p: ScheduleRow, mes: Day, c: Pick<Contexto, "hoy" | "tz" | "fw">): Day | null {
  const skipped = skippedKeys(p);
  for (let i = 1; i <= 24; i++) {
    const d = paymentDatesInMonth(p, addMonths(mes, i), c.tz, c.fw, c.hoy).sort().find((x) => !skipped.has(skipKey(x, c.tz)));
    if (d) return d;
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

/** El mes `mes` (primer día) de todos los pagos: cada fecha con su estado, los totales por filtro y lo que va aparte. `variables`: los ids de los pagos de monto estimado. */
export function calcularMes(
  leidos: ScheduleRow[],
  enlazados: Enlazado[],
  refs: Pick<Lookup, "subcategories" | "categories">,
  mes: Day,
  c: Contexto,
  variables: ReadonlySet<string> = new Set(),
  compartidos: ReadonlySet<string> = new Set(),
): Omit<MesDePagos, "zona_horaria" | "incompleto" | "hay_pagos" | "solo_gastos"> {
  const pagos = withLinkedDays(leidos, enlazados, c.tz);
  const pagadas = paidChargeTxs(pagos, enlazados, [mes], c.tz, c.fw, c.hoy);
  const esMesDeHoy = mes === monthStart(c.hoy);
  const fechas: FechaDePago[] = [];
  const siguientes: FechaDePago[] = [];
  const pausados: PagoFuera[] = [];
  const terminados: PagoFuera[] = [];
  const acum = Object.fromEntries(FILTROS.map((f) => [f, { pagado: new Suma(), por_pagar: new Suma(), vencido: new Suma(), por_cobrar: new Suma() }])) as Record<Filtro, Record<Cifra, Suma>>;
  let sinConvertir = false;

  for (const p of pagos) {
    const b = base(p, refs);
    const activo = p.is_active !== false;
    const terminado = esTerminado(p);
    if (!activo) (terminado ? terminados : pausados).push({ ...b, estado: terminado ? "terminado" : "pausado" });
    const skipped = skippedKeys(p);
    const id = p.sync_id.toLowerCase();
    const variable = variables.has(id);
    const enGrupo = compartidos.has(id);
    let pendiente = false;
    for (const d of paymentDatesInMonth(p, mes, c.tz, c.fw, c.hoy)) {
      const saltado = skipped.has(skipKey(d, c.tz));
      const tx = saltado ? undefined : pagadas.get(chargeKey(id, d));
      const pagado = !saltado && (tx !== undefined || (terminado && p.is_recurring === false) || (enGrupo && apuntadoEnElGrupo(p, d, c.tz)));
      // Pausados y terminados van aparte; solo su fecha ya pagada sale en el mes (cuenta en «Pagado»).
      if (!activo && !pagado) continue;
      const enDias = dayDiff(c.hoy, d);
      const estado = estadoDeFecha({ pagado, saltado, pausado: !activo && !terminado, enDias });
      const txImporte = tx ? num(tx.amount ?? null) : null;
      const pagadoCon = tx && txImporte !== null ? { importe: round2(Math.abs(txImporte)), divisa: (tx.currency_code ?? b.divisa).toUpperCase() } : null;
      const estimado = variable && !pagadoCon;
      fechas.push({ ...b, dia: d, en_dias: enDias, estado, activo, pagado_con: pagadoCon, estimado });

      if (saltado) continue;
      if (!pagado) pendiente = true;
      const [importe, divisa] = pagadoCon ? [pagadoCon.importe, pagadoCon.divisa] : [b.importe, b.divisa];
      const v = convertOn(importe, divisa, c.divisa, c.hoyUtc, c.tasas);
      if (!v) {
        sinConvertir = true;
        continue;
      }
      const cifras: Cifra[] = b.movimiento === "ingreso" ? (pagado ? [] : ["por_cobrar"]) : pagado ? ["pagado"] : estado === "vencido" ? ["por_pagar", "vencido"] : ["por_pagar"];
      for (const f of b.filtros) for (const k of cifras) acum[f][k].add(v.value, v.quality !== "exact", estimado);
    }
    if (esMesDeHoy && activo && !pendiente) {
      const d = siguienteDeOtroMes(p, mes, c);
      if (d) siguientes.push({ ...b, dia: d, en_dias: dayDiff(c.hoy, d), estado: "proximo", activo, pagado_con: null, estimado: variable });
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

  const porDia = (a: FechaDePago, b: FechaDePago) => (a.dia === b.dia ? a.nombre.localeCompare(b.nombre, "es") : a.dia < b.dia ? -1 : 1);
  fechas.sort(porDia);
  const porNombre = (a: PagoBase, b: PagoBase) => a.nombre.localeCompare(b.nombre, "es");
  const totales = Object.fromEntries(
    FILTROS.map((f) => {
      const { pagado, por_pagar, vencido, por_cobrar } = acum[f];
      const total = pagado.mas(por_pagar);
      return [
        f,
        {
          pagado: round2(pagado.total),
          por_pagar: round2(por_pagar.total),
          vencido: round2(vencido.total),
          por_cobrar: round2(por_cobrar.total),
          total: round2(total.total),
          aprox: { pagado: pagado.aprox, por_pagar: por_pagar.aprox, vencido: vencido.aprox, por_cobrar: por_cobrar.aprox, total: total.aprox },
          tasa_dudosa: [pagado, por_pagar, vencido, por_cobrar].some((x) => x.porTasa),
        },
      ];
    }),
  ) as Record<Filtro, Totales>;
  return {
    divisa: c.divisa,
    mes: mes.slice(0, 7),
    hoy: c.hoy,
    primer_dia_semana: c.fw,
    fechas,
    siguientes: siguientes.sort(porDia),
    totales,
    pausados: pausados.sort(porNombre),
    terminados: terminados.sort(porNombre),
    suscripciones,
    suscripciones_mensual: round2(mensual),
    sin_convertir: sinConvertir,
  };
}

/** `?mes=AAAA-MM`, hasta veinte años atrás (un rango del Panel) y cinco por delante. Sin `mes`, el de hoy. */
export function leerMes(valor: string | null, hoy: Day): Day {
  if (valor === null || valor === "") return monthStart(hoy);
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(valor)) throw new InvalidInputError("mes no es válido");
  const mes = `${valor}-01`;
  if (mes < addMonths(monthStart(hoy), -240) || mes > addMonths(monthStart(hoy), 60)) throw new InvalidInputError("mes fuera de rango");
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
  tag_refs?: string[] | null;
}

/** La etiqueta de arriba, si el mes en curso ya está hecho y a qué fecha van las acciones. */
export interface ArribaDelDetalle {
  estado: Estado | "terminado";
  /** La fecha que toca; las acciones son de esta. `null` si el pago no tiene ninguna. */
  dia: Day | null;
  en_dias: number;
  /** Todas las fechas de este mes, pagadas, saltadas o de las dos: la que toca es de otro mes. */
  mes_hecho: "pagado" | "saltado" | "mixto" | null;
  /** Con el mes hecho, cómo se nombra la que toca: por su mes, si es la única, o por su día. */
  nombrar: "mes" | "dia" | null;
}

export interface DetalleDePago extends PagoBase {
  /** Los nombres de sus etiquetas (PAGO-23). */
  etiquetas?: string[];
  arriba: ArribaDelDetalle;
  /** De un grupo o una venta en cuotas: sus fechas no se tocan aquí. Uno compartido se apunta en el grupo. */
  de_grupo: boolean;
  /** Una venta en cuotas: se corrige y se elimina en Cuotas, como un préstamo (YAL-856). */
  venta: boolean;
  /** Lo que un registro pide y el pago no tiene (o su cuenta se archivó). */
  sin_cuenta: boolean;
  sin_subcategoria: boolean;
  activo: boolean;
  estado: "activo" | "pausado" | "terminado";
  cuenta: string | null;
  /** Monto estimado: el real se ajusta al aprobarlo. `null` si la nube no lo dice. */
  estimado: boolean | null;
  dia_del_mes: number | null;
  dias_semana: number[];
  proxima_fecha: Day | null;
  fecha_fin: Day | null;
  proximas: FechaDelDetalle[];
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

/**
 * El detalle de un pago. `enlazados`: sus movimientos desde tres meses antes de `mes`, ya ordenados del más nuevo al más viejo.
 * `mes`: el elegido en la lista (su primer día), que es donde termina el historial; uno futuro cuenta como el de hoy.
 */
export function calcularDetalle(leido: ScheduleRow, enlazados: Enlazado[], refs: Lookup, extras: Extras | null, c: Pick<Contexto, "hoy" | "tz" | "fw">, mes?: Day, compartido = false): DetalleDePago {
  const p = withLinkedDays([leido], enlazados, c.tz)[0]!;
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

  // Historial: hasta 10 fechas que ya llegaron, del mes elegido y los tres anteriores.
  const ancla = mes && mes < hoyMes ? mes : hoyMes;
  const pasadas: Day[] = [];
  for (let i = 0; i <= 3; i++) for (const d of en(addMonths(ancla, -i))) if (d <= c.hoy) pasadas.push(d);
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
  const pausado = !activo && !terminado;
  const enElGrupo = (d: Day) => compartido && apuntadoEnElGrupo(p, d, c.tz);
  const conEstado = (d: Day, i: number): FechaDelDetalle => {
    const pagado_con = pagoDe(i);
    return { dia: d, estado: estadoDeFecha({ pagado: pagado_con !== null || enElGrupo(d), saltado: saltada(d), pausado, enDias: dayDiff(c.hoy, d) }), pagado_con };
  };
  const historial = historialDias.map(conEstado);
  const siguientes = proximasUnicas.map((d, k) => conEstado(d, historialDias.length + k));

  // Lo de arriba: la fecha que toca. Un pago de una vez, la suya; uno que se repite, la primera sin pagar ni saltar.
  // Las de uno compartido ya apuntadas no tienen un registro que las cubra: las dice el propio pago.
  const dias = compartido ? [...new Set(Array.from({ length: 17 }, (_, i) => en(addMonths(hoyMes, i - 4))).flat())].filter(enElGrupo) : conDia.map((x) => x.dia);
  const vence = p.next_due_date ? dayInZone(p.next_due_date, c.tz) : null;
  const proxima = p.is_recurring === false ? vence : proximaDelDetalle(p, dias, c);
  const deEsteMes = [...new Set(en(hoyMes))].sort();
  const pagadasDelMes = fechasEnlazadas(deEsteMes, dias, saltada);
  const mesHecho =
    p.is_recurring !== false && activo && deEsteMes.length > 0 && proxima !== null && proxima > c.hoy && monthStart(proxima) !== hoyMes && deEsteMes.every((d, i) => pagadasDelMes.has(i) || saltada(d));
  const conRegistro = (d: Day) => {
    const suMes = [...new Set(en(monthStart(d)))].sort();
    return fechasEnlazadas(suMes, dias, saltada).has(suMes.indexOf(d));
  };
  const deUnaVezPagado = terminado && p.is_recurring === false;
  const toca = deUnaVezPagado && p.last_paid_date ? dayInZone(p.last_paid_date, c.tz) : proxima;
  const enDias = toca ? dayDiff(c.hoy, toca) : 0;
  const arriba: ArribaDelDetalle = {
    estado: terminado && !deUnaVezPagado ? "terminado" : estadoDeFecha({ pagado: deUnaVezPagado || (activo && toca !== null && conRegistro(toca)), saltado: activo && toca !== null && saltada(toca), pausado, enDias }),
    dia: toca,
    en_dias: enDias,
    mes_hecho: mesHecho ? (pagadasDelMes.size === deEsteMes.length ? "pagado" : pagadasDelMes.size === 0 ? "saltado" : "mixto") : null,
    nombrar: mesHecho ? (en(monthStart(proxima!)).length > 1 ? "dia" : "mes") : null,
  };

  const saltadas = [...skipped].map((k) => diaSaltado(k, c.tz)).filter((d): d is Day => d !== null).sort().reverse();
  const cuenta = p.account_ref ? (refs.accounts.get(p.account_ref)?.name ?? null) : null;
  const avisoDias = extras?.notify_days_before ?? 0;
  const aviso = extras && (extras.notify_on_due_date || avisoDias > 0) ? { el_dia: extras.notify_on_due_date === true, dias_antes: Math.max(0, avisoDias) } : null;

  // «Registros que lo pagaron»: los últimos 4 meses, también cuando el historial mira más atrás.
  const desdeRegistros = addMonths(c.hoy, -4);
  return {
    ...b,
    arriba,
    de_grupo: false,
    venta: false,
    sin_cuenta: !p.account_ref || (refs.accounts.get(p.account_ref)?.is_archived ?? true) === true,
    sin_subcategoria: !p.subcategory_ref || !refs.subcategories.has(p.subcategory_ref),
    activo,
    estado: activo ? "activo" : terminado ? "terminado" : "pausado",
    cuenta,
    estimado: extras ? extras.is_variable_amount === true : null,
    dia_del_mes: p.recurrence_type === "monthly" || p.recurrence_type == null ? (p.day_of_month ?? (p.next_due_date ? Number(dayInZone(p.next_due_date, c.tz).slice(8, 10)) : null)) : null,
    dias_semana: p.recurrence_type === "weekly" ? [...new Set(String(Array.isArray(p.selected_weekdays) ? p.selected_weekdays.join(",") : (p.selected_weekdays ?? "")).split(",").map(Number).filter((n) => n >= 1 && n <= 7))].sort() : [],
    proxima_fecha: activo ? proximaDelDetalle(p, dias, c) : null,
    fecha_fin: p.end_date ? dayInZone(p.end_date, c.tz) : null,
    proximas: activo ? siguientes : [],
    historial,
    saltadas,
    aviso,
    nota: extras?.note?.trim() ? extras.note.trim() : null,
    registros: conDia
      .filter((x) => x.dia >= desdeRegistros)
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
const EXTRAS = "sync_id,note,notify_on_due_date,notify_days_before,is_variable_amount,tag_refs";

async function contexto(ctx: ToolContext) {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zone = await zoneOf(ctx, {}, prefsP);
  const prefs = await prefsP;
  const tz = zone.tz;
  return { prefs, tz, hoy: dayInZone(ctx.now, tz), hoyUtc: todayUtcKey(ctx), fw: firstWeekday(prefs, {}) };
}

interface FilaPrestamo {
  sync_id: string;
  amount: number | string | null;
  next_due_date: string | null;
  loan_principal: number | string | null;
  loan_annual_rate: number | string | null;
  loan_installment_count: number | null;
  loan_first_due_date: string | null;
}
export type Prestamos = ReadonlyMap<string, (dia: Day | null) => AvanceEnFila>;

/** El avance de cada préstamo. Aparte y sin fallar: sin esas columnas, el préstamo sale como un pago más. */
async function leerPrestamos(ctx: ToolContext, tz: string, id?: string): Promise<Prestamos> {
  const filas = await ctx.reader
    .all<FilaPrestamo>("scheduled_payments", [
      ["select", "sync_id,amount,next_due_date,loan_principal,loan_annual_rate,loan_installment_count,loan_first_due_date"],
      NOT_DELETED,
      ["loan_principal", "not.is.null"],
      ...(id ? [["sync_id", `eq.${id}`] as [string, string]] : []),
      ["order", "sync_id.asc"],
    ])
    .then(
      (r) => r.rows,
      () => [] as FilaPrestamo[],
    );
  return new Map(
    filas.flatMap((f) => {
      const d = datosDePrestamo(num(f.loan_principal), num(f.loan_annual_rate), f.loan_installment_count, f.loan_first_due_date ? dayInZone(f.loan_first_due_date, tz) : null, num(f.amount) ?? 0);
      const a = d && f.next_due_date ? avanceDePrestamo(d, dayInZone(f.next_due_date, tz)) : null;
      if (!d || !a) return [];
      const comun = { cuotas: d.cuotas, debes: a.debes, fraccion: a.pagadas / d.cuotas, terminado: a.actual === null };
      return [[f.sync_id.toLowerCase(), (dia: Day | null) => ({ cuota: dia ? numeroDeCuota({ primerPago: d.primerVencimiento, cuotas: d.cuotas }, dia) : a.actual, ...comun })] as const];
    }),
  );
}

/** Cada fila de un préstamo, con su avance; la de otro pago, igual. */
export const conPrestamo = <T extends PagoBase & { dia?: Day }>(filas: T[], prestamos: Prestamos): T[] =>
  filas.map((f) => {
    const de = prestamos.get(f.id.toLowerCase());
    return de ? { ...f, prestamo: de(f.dia ?? null) } : f;
  });

interface FilaCompartida {
  sync_id: string;
  split_type: string | null;
  split_total_amount: number | string | null;
  split_participant_ids_raw: string | null;
}
type Adorno = Pick<PagoBase, "logo" | "foto" | "compartido">;

/** El logo y el reparto de cada pago. Aparte y sin fallar, como los préstamos: sin esas columnas, el pago sale sin adornos. */
async function leerAdornos(ctx: ToolContext, id?: string): Promise<Map<string, Adorno>> {
  const suyo = id ? [["sync_id", `eq.${id}`] as [string, string]] : [];
  const lista = <T>(select: string, donde: [string, string]) =>
    ctx.reader.all<T>("scheduled_payments", [["select", select], NOT_DELETED, donde, ...suyo, ["order", "sync_id.asc"]]).then(
      (r) => r.rows,
      () => [] as T[],
    );
  const [logos, repartos] = await Promise.all([
    lista<{ sync_id: string; brand_logo_id: string | null; custom_logo_ref: string | null }>("sync_id,brand_logo_id,custom_logo_ref", ["or", "(brand_logo_id.not.is.null,custom_logo_ref.not.is.null)"]),
    lista<FilaCompartida>("sync_id,split_type,split_total_amount,split_participant_ids_raw", ["group_zone_id", "not.is.null"]),
  ]);
  const out = new Map<string, Adorno>();
  const poner = (ref: string, a: Adorno) => out.set(ref.toLowerCase(), { ...out.get(ref.toLowerCase()), ...a });
  for (const l of logos) poner(l.sync_id, { ...(l.brand_logo_id ? { logo: l.brand_logo_id } : {}), ...(l.custom_logo_ref ? { foto: l.custom_logo_ref } : {}) });
  for (const c of repartos) poner(c.sync_id, { compartido: { total: round2(Math.abs(num(c.split_total_amount) ?? 0)), entre: leerParticipantes(c.split_participant_ids_raw).length, tipo: c.split_type ?? "equal" } });
  return out;
}

const conAdorno = <T extends { id: string }>(filas: T[], adornos: Map<string, Adorno>): T[] => filas.map((f) => ({ ...f, ...adornos.get(f.id.toLowerCase()) }));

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
  const [leidos, linked, lookup, tasas, variables, prestamos, adornos] = await Promise.all([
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
    // Aparte, como en el detalle: si el rol no ve la columna, el mes sale igual, sin «≈» por monto estimado.
    ctx.reader.all<{ sync_id: string }>("scheduled_payments", [["select", "sync_id"], NOT_DELETED, ["is_variable_amount", "is.true"], ["order", "sync_id.asc"]]).then(
      (r) => new Set(r.rows.map((x) => x.sync_id.toLowerCase())),
      () => new Set<string>(),
    ),
    leerPrestamos(ctx, tz),
    leerAdornos(ctx),
  ]);
  const payments = { ...leidos, rows: leidos.rows.filter((p) => p.sync_id.toLowerCase() !== sin) };
  const divisa = resolvePreferredCurrency(prefs, payments.rows.map((p) => p.currency_code)).code;
  const soloGastos = await soloGastosP;
  const pagos = soloGastos ? payments.rows.filter((p) => p.transaction_type !== "income") : payments.rows;
  const compartidos = new Set([...adornos].filter(([, a]) => a.compartido).map(([id]) => id));
  const r = calcularMes(pagos, linked.rows, lookup, mes, { hoy, hoyUtc, tz, fw, divisa, tasas }, variables, compartidos);
  const con = <T extends PagoBase & { dia?: Day }>(filas: T[]) => conAdorno(conPrestamo(filas, prestamos), adornos);
  const suyos = { fechas: con(r.fechas), siguientes: con(r.siguientes), pausados: con(r.pausados), terminados: con(r.terminados), suscripciones: conAdorno(r.suscripciones, adornos) };
  return { zona_horaria: tz, ...r, ...suyos, solo_gastos: soloGastos, hay_pagos: pagos.length > 0, incompleto: payments.truncated || linked.truncated };
}

/** `GET /api/pagos/detalle?id=[&mes=AAAA-MM]`. `null` si el pago no está (la pantalla dice «Pago no encontrado»). `mes`: el elegido en la lista. */
export async function detalleDePago(ctx: ToolContext, q: URLSearchParams): Promise<{ pago: DetalleDePago | null; incompleto: boolean }> {
  const id = q.get("id") ?? "";
  if (!UUID.test(id)) throw new InvalidInputError("id no es válido");
  const { tz, hoy, fw } = await contexto(ctx);
  const mes = leerMes(q.get("mes"), hoy);
  const delHistorial = addDays(addMonths(mes < monthStart(hoy) ? mes : monthStart(hoy), -3), -1);
  const hace4 = addMonths(hoy, -4);
  const desde = zonedDayStartUtc(delHistorial < hace4 ? delHistorial : hace4, tz).toISOString();
  const [payments, linked, lookup, extras, deGrupo, venta, prestamos, adornos] = await Promise.all([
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
    // Si no se puede leer, la base lo rechaza igual al escribir.
    ctx.reader.all<{ group_zone_id: string | null; sale_person_zone_id: string | null }>("scheduled_payments", [["select", "sync_id,group_zone_id,sale_person_zone_id"], NOT_DELETED, ["sync_id", `eq.${id}`]]).then(
      (r) => r.rows.some((f) => !!f.group_zone_id || !!f.sale_person_zone_id),
      () => false,
    ),
    ctx.reader.all<{ sync_id: string }>("scheduled_payments", [["select", "sync_id"], NOT_DELETED, ["sync_id", `eq.${id}`], ["sale_total", "not.is.null"]]).then(
      (r) => r.rows.length > 0,
      () => false,
    ),
    leerPrestamos(ctx, tz, id),
    leerAdornos(ctx, id),
  ]);
  const p = payments.rows[0];
  if (!p) return { pago: null, incompleto: false };
  const compartido = !!adornos.get(id.toLowerCase())?.compartido;
  const [pago] = conAdorno(conPrestamo([calcularDetalle(p, linked.rows, lookup, extras, { hoy, tz, fw }, mes, compartido)], prestamos), adornos);
  const etiquetas = (extras?.tag_refs ?? []).map((t) => (lookup.tags.get(t) ?? lookup.tags.get(t.toLowerCase()))?.name).filter((n): n is string => !!n);
  return { pago: { ...pago!, etiquetas, de_grupo: deGrupo, venta }, incompleto: linked.truncated };
}

// ─── «Ya lo apunté»: qué registro lo pagó ─────────────────────────────────────────────────────────────────────────

export interface RegistroCandidato {
  id: string;
  dia: Day;
  importe: number;
  divisa: string;
  nota: string | null;
  categoria: string | null;
  cuenta: string | null;
}

const CANDIDATOS_MAX = 100;

/**
 * `GET /api/pagos/candidatos?id=&dia=`: los registros de ±15 días que pudieron pagar esa fecha, del más parecido al menos. Sin
 * transferencias, ajustes ni lo que ya es de un pago, y del mismo tipo. Los de un grupo tampoco: la base no deja enlazarlos.
 */
export async function candidatosDePago(ctx: ToolContext, q: URLSearchParams): Promise<{ registros: RegistroCandidato[] }> {
  const id = q.get("id") ?? "";
  if (!UUID.test(id)) throw new InvalidInputError("id no es válido");
  const dia = q.get("dia") ?? "";
  if (!/^\d{4}-\d{2}-\d{2}$/.test(dia) || Number.isNaN(Date.parse(dia))) throw new InvalidInputError("dia no es válido");
  const { tz } = await contexto(ctx);
  const v = ventana(dia);
  const [pagos, txs, lookup] = await Promise.all([
    ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["sync_id", `eq.${id}`]]),
    ctx.reader.one<Enlazado & { sync_id: string; category_ref: string | null; subcategory_ref: string | null }>(
      "tx_items",
      [
        ["select", "sync_id,scheduled_payment_ref,date,local_day,amount,currency_code,note,account_ref,category_ref,subcategory_ref"],
        NOT_DELETED,
        ["scheduled_payment_ref", "is.null"],
        ["balance_adjustment_type", "is.null"],
        ["split_expense_id", "is.null"],
        ["split_settlement_id", "is.null"],
        ["and", `(date.gte."${zonedDayStartUtc(v.desde, tz).toISOString()}",date.lt."${zonedDayStartUtc(addDays(v.hasta, 1), tz).toISOString()}")`],
        ["order", "date.desc,sync_id.asc"],
      ],
      1000,
    ),
    loadLookup(ctx),
  ]);
  const p = pagos.rows[0];
  if (!p) return { registros: [] };
  const esIngreso = p.transaction_type === "income";
  const orden = porParecido({ nombre: p.name ?? "", subcategoria: p.subcategory_ref ?? null, cuenta: p.account_ref ?? null, divisa: (p.currency_code ?? "").toUpperCase(), importe: num(p.amount) ?? 0 });
  return {
    registros: txs
      .filter((t) => t.date && isIncomeOf(categoryOf(lookup, t), { amount: t.amount ?? null }) === esIngreso)
      .map((t) => ({ t, c: { nota: t.note ?? null, subcategoria: t.subcategory_ref, cuenta: t.account_ref ?? null, divisa: (t.currency_code ?? "").toUpperCase(), importe: num(t.amount ?? null) ?? 0, fecha: t.date! } }))
      .sort((a, b) => orden(a.c, b.c))
      .slice(0, CANDIDATOS_MAX)
      .map(({ t, c }) => ({
        id: t.sync_id.toLowerCase(),
        dia: txDay(t, tz)!,
        importe: round2(Math.abs(c.importe)),
        divisa: c.divisa,
        nota: c.nota?.trim() || null,
        categoria: (t.subcategory_ref ? lookup.subcategories.get(t.subcategory_ref)?.name : null) ?? categoryOf(lookup, t)?.name ?? null,
        cuenta: (t.account_ref ? lookup.accounts.get(t.account_ref)?.name : null) ?? null,
      })),
  };
}
