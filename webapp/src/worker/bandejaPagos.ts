/**
 * Qué le pasa a un pago planificado cuando se guarda, se descarta, se elimina o vuelve su pendiente de la Bandeja (YAL-821).
 *
 * Port de `ScheduledDraftOccurrenceLogic`, `ScheduledPaymentDraftService.recordPaidOccurrence`, `advanceToNextDueDate` y
 * `DraftService.dismissScheduledOccurrence` / `restoreScheduledOccurrence` del iPhone. Todo en días civiles de la zona de
 * la persona, como el resto de los pagos en la web (`shared-core/src/logic/schedule.ts`). Puro: la base valida y escribe.
 */
import { addDays, addMonths, dayInZone, monthEnd, monthStart, weekStart, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { parseWeekdays, skipKey, skippedKeys } from "../../../shared-core/src/logic/schedule";

/** El pago, con las columnas que mueve su pendiente. */
export interface PagoDeBandeja {
  sync_id: string;
  name: string | null;
  amount: number | string | null;
  currency_code: string | null;
  is_variable_amount: boolean | null;
  transaction_type: string | null;
  account_ref: string | null;
  subcategory_ref: string | null;
  tag_refs: string[] | null;
  note?: string | null;
  payment_category: string | null;
  is_recurring: boolean | null;
  is_active: boolean | null;
  recurrence_type: string | null;
  recurrence_interval: number | null;
  next_due_date: string | null;
  day_of_month: number | null;
  selected_weekdays: string[] | string | null;
  yearly_month: number | null;
  yearly_day: number | null;
  end_date: string | null;
  last_paid_date: string | null;
  skipped_dates_raw: string[] | string | null;
  group_zone_id: string | null;
  sale_person_zone_id: string | null;
}

/** Lo que cambia en el pago. Solo viaja lo que cambió. */
export interface CambioDePago {
  last_paid_date?: string | null;
  next_due_date?: string;
  is_active?: boolean;
  skipped_dates_raw?: string[];
}

/** Un registro ya enlazado al pago. */
export interface Enlazada {
  id: string;
  fecha: string;
}

export interface Calendario {
  tz: string;
  primerDia: 1 | 2;
}

const partes = (d: Day) => ({ a: Number(d.slice(0, 4)), m: Number(d.slice(5, 7)), d: Number(d.slice(8, 10)) });
const largo = (d: Day) => partes(monthEnd(d)).d;
const enElMes = (d: Day, dia: number): Day => `${d.slice(0, 7)}-${String(Math.min(Math.max(1, dia), largo(d))).padStart(2, "0")}`;
/** 1 = domingo … 7 = sábado, como `Calendar`. */
const diaDeSemana = (d: Day) => new Date(`${d}T12:00:00Z`).getUTCDay() + 1;
const diasEntre = (a: Day, b: Day) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);
const cadaCuanto = (p: PagoDeBandeja) => Math.max(1, Number(p.recurrence_interval ?? 1) || 1);

export function puntero(p: PagoDeBandeja, tz: string): Day | null {
  return p.next_due_date ? dayInZone(p.next_due_date, tz) : null;
}

function varios(p: PagoDeBandeja): Set<number> | null {
  if (p.recurrence_type !== "weekly") return null;
  const dias = parseWeekdays(p.selected_weekdays);
  return dias.size > 1 ? dias : null;
}

/** Un paso del calendario del pago, hacia atrás (−1) o hacia delante (1). `null` si la repetición no se conoce. */
function paso(p: PagoDeBandeja, desde: Day, sentido: 1 | -1, diaMensual: number): Day | null {
  const n = cadaCuanto(p) * sentido;
  switch (p.recurrence_type) {
    case "daily":
      return addDays(desde, n);
    case "weekly":
      return addDays(desde, n * 7);
    case "monthly":
      return enElMes(addMonths(monthStart(desde), n), diaMensual);
    case "yearly":
      return enElMes(addMonths(monthStart(desde), n * 12), Number(p.yearly_day ?? partes(desde).d));
    default:
      return null;
  }
}

/** ¿`dia` es una ocurrencia del pago anterior a su próxima fecha? */
export function esOcurrencia(p: PagoDeBandeja, dia: Day, proxima: Day, cal: Calendario): boolean {
  if (!p.is_recurring) return false;
  const dias = varios(p);
  if (dias) {
    if (dia >= proxima || !dias.has(diaDeSemana(dia))) return false;
    const n = cadaCuanto(p);
    return (diasEntre(weekStart(proxima, cal.primerDia), weekStart(dia, cal.primerDia)) / 7) % n === 0;
  }
  const diaMensual = Number(p.day_of_month ?? partes(proxima).d);
  let actual = proxima;
  for (let i = 0; actual > dia && i < 2000; i++) {
    const antes = paso(p, actual, -1, diaMensual);
    if (!antes || antes >= actual) return false;
    actual = antes;
  }
  return actual === dia;
}

/** La ocurrencia que retiene un pendiente con esta fecha (`heldOccurrence`). */
export function ocurrenciaRetenida(p: PagoDeBandeja, fecha: Day, cal: Calendario): Day | null {
  const proxima = puntero(p, cal.tz);
  if (!proxima) return null;
  return fecha < proxima && esOcurrencia(p, fecha, proxima, cal) ? fecha : proxima;
}

export const saltada = (p: PagoDeBandeja, dia: Day, tz: string) => skippedKeys(p as never).has(skipKey(dia, tz));

/** La fecha siguiente (`advanceToNextDueDate`). Un pago único se da por terminado. */
export function avanzar(p: PagoDeBandeja, cal: Calendario): CambioDePago {
  if (!p.is_recurring) return { is_active: false };
  const proxima = puntero(p, cal.tz);
  if (!proxima) return {};
  const dias = varios(p);
  let sigue: Day | null = null;
  if (dias) {
    const n = cadaCuanto(p);
    const ancla = weekStart(proxima, cal.primerDia);
    for (let i = 1; i <= 7 * (n + 1) && !sigue; i++) {
      const c = addDays(proxima, i);
      if (dias.has(diaDeSemana(c)) && (n === 1 || (diasEntre(ancla, weekStart(c, cal.primerDia)) / 7) % n === 0)) sigue = c;
    }
  }
  sigue ??= paso(p, proxima, 1, Number(p.day_of_month ?? partes(proxima).d));
  if (!sigue) return {};
  const cambio: CambioDePago = { next_due_date: zonedDayStartUtc(sigue, cal.tz).toISOString() };
  if (p.end_date && sigue > dayInZone(p.end_date, cal.tz)) cambio.is_active = false;
  return cambio;
}

/** El registro que pagó la ocurrencia anterior a `dia` en un pago de varios días por semana. */
function pagoAnterior(p: PagoDeBandeja, dia: Day, hasta: Day, enlazadas: Enlazada[], cal: Calendario): string | null {
  if (!varios(p) || !p.last_paid_date) return null;
  let previa: Day | null = null;
  for (let i = 1; i <= 7 * cadaCuanto(p) && !previa; i++) {
    const c = addDays(dia, -i);
    if (esOcurrencia(p, c, dia, cal)) previa = c;
  }
  if (!previa || dayInZone(p.last_paid_date, cal.tz) < previa || saltada(p, previa, cal.tz)) return null;
  const desde = addDays(previa, -1);
  const suyas = enlazadas
    .filter((e) => { const d = dayInZone(e.fecha, cal.tz); return d >= desde && d < hasta; })
    .sort((a, b) => Date.parse(a.fecha) - Date.parse(b.fecha));
  return suyas[0]?.id ?? null;
}

/** ¿Hay ya un registro de este pago ese día, con un día de margen? (`hasLinkedTransaction`). */
export function tieneRegistro(p: PagoDeBandeja, dia: Day, enlazadas: Enlazada[], cal: Calendario): boolean {
  const desde = addDays(dia, -1);
  const hasta = addDays(dia, 2);
  const cerca = enlazadas.filter((e) => { const d = dayInZone(e.fecha, cal.tz); return d >= desde && d < hasta; });
  if (!cerca.length) return false;
  const previo = pagoAnterior(p, dia, hasta, enlazadas, cal);
  return previo ? cerca.some((e) => e.id !== previo) : true;
}

/**
 * Guardar el pendiente deja el pago hecho: fecha de pago y próxima fecha. `ocurrencia` es la fecha del pendiente antes de
 * unirse con un cargo del banco; `pagado`, el instante con el que queda.
 */
export function alGuardar(p: PagoDeBandeja, ocurrencia: string, pagado: string, enlazadas: Enlazada[], cal: Calendario): CambioDePago {
  const proxima = puntero(p, cal.tz);
  if (!proxima) return { last_paid_date: pagado };
  const dia = dayInZone(ocurrencia, cal.tz);
  const atrasada = dia < proxima && esOcurrencia(p, dia, proxima, cal);
  const avanza = !atrasada || saltada(p, dia, cal.tz) || tieneRegistro(p, dia, enlazadas, cal)
    || (!!p.last_paid_date && dayInZone(p.last_paid_date, cal.tz) === dia);
  return resuelta(p, { ocurrencia, pagado, avanza }, cal);
}

/** La fecha de pago y la próxima fecha tras pagar una ocurrencia (`paidDateBelowNextDue`): la de pago nunca llega a la próxima. */
export function resuelta(p: PagoDeBandeja, o: { ocurrencia: string; pagado: string; avanza: boolean }, cal: Calendario): CambioDePago {
  const cambio: CambioDePago = o.avanza ? avanzar(p, cal) : {};
  const mayor = (a: string, b: string) => (Date.parse(a) >= Date.parse(b) ? a : b);
  let ultima = p.last_paid_date ? mayor(p.last_paid_date, o.pagado) : o.pagado;
  const nueva = dayInZone(cambio.next_due_date ?? (p.next_due_date as string), cal.tz);
  if (dayInZone(ultima, cal.tz) >= nueva) {
    const deCual = o.avanza ? (p.next_due_date as string) : o.ocurrencia;
    const suelo = p.last_paid_date ? mayor(p.last_paid_date, deCual) : deCual;
    if (dayInZone(suelo, cal.tz) < nueva) ultima = suelo;
  }
  if (ultima !== p.last_paid_date) cambio.last_paid_date = ultima;
  return cambio;
}

export interface Descarte {
  pago: CambioDePago;
  /** La fecha que se queda en el pendiente archivado, para saber qué ocurrencia devolver. `null` si no cambia. */
  fecha: Day | null;
}

/**
 * Descartar (o eliminar) salta la ocurrencia. `otras` son las fechas de los demás pendientes de este pago: si uno
 * retiene la misma, el pago no se toca.
 */
export function alDescartar(p: PagoDeBandeja, ocurrencia: string, otras: string[], hoy: Day, cal: Calendario): Descarte {
  const nada: Descarte = { pago: {}, fecha: null };
  const proxima = puntero(p, cal.tz);
  const dia = dayInZone(ocurrencia, cal.tz);
  const retenida = ocurrenciaRetenida(p, dia, cal);
  if (!proxima || !retenida) return nada;
  if (retenida < proxima && p.last_paid_date && dayInZone(p.last_paid_date, cal.tz) >= retenida) return nada;
  if (otras.some((o) => ocurrenciaRetenida(p, dayInZone(o, cal.tz), cal) === retenida)) return nada;
  const claves = skippedKeys(p as never);
  claves.add(skipKey(retenida, cal.tz));
  const pago: CambioDePago = { skipped_dates_raw: [...claves].sort() };
  if (retenida === proxima && retenida <= hoy) Object.assign(pago, avanzar(p, cal));
  return { pago, fecha: retenida <= hoy && dia !== retenida ? retenida : null };
}

/** «Volver a pendientes» deshace el salto que hizo el descarte. */
export function alDevolver(p: PagoDeBandeja, ocurrencia: string, cal: Calendario): CambioDePago {
  const retenida = ocurrenciaRetenida(p, dayInZone(ocurrencia, cal.tz), cal);
  if (!retenida) return {};
  const claves = skippedKeys(p as never);
  if (!claves.delete(skipKey(retenida, cal.tz))) return {};
  return { skipped_dates_raw: [...claves].sort() };
}
