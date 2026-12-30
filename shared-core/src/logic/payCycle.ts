/**
 * «Mi mes»: el mes que va del día en que te pagan al día anterior del siguiente cobro. Con el 25: del 25 de diciembre al 24
 * de enero. Port de `CicloDeCobroLogic` (`Yala/App/Logic/CicloDeCobro/CicloDeCobroLogic.swift`), en días inclusivos: si
 * cambias uno, cambia el otro. Un mes que no tiene ese día (29 a 31) empieza el último.
 *
 * Es un solo día, elegido por la persona. No lee ni cambia el día de corte ni el de pago de ninguna tarjeta.
 */
import { addDays, addMonths, monthEnd, monthStart, type Day } from "./dates";

/** Las claves del ciclo en `user_preferences`: las mismas que en el iPhone (`CicloDeCobroStore.Keys`). */
export const PAY_CYCLE_KEYS = {
  day: "cicloDeCobro.dia",
  defaultPeriod: "cicloDeCobro.periodoPredeterminado",
  budgets: "cicloDeCobro.presupuestos",
} as const;

export interface PayCycle {
  desde: Day;
  hasta: Day;
}

/** El día guardado, de 1 a 31, o `null` si no se ha elegido o no se entiende. */
export function payDay(raw: string | null | undefined): number | null {
  return raw && /^([1-9]|[12]\d|3[01])$/.test(raw) ? Number(raw) : null;
}

/** El día `n` del mes de `month`, o el último si no lo tiene. */
function dayInMonth(month: Day, n: number): Day {
  const day = `${monthStart(month).slice(0, 8)}${String(n).padStart(2, "0")}`;
  const last = monthEnd(month);
  return day < last ? day : last;
}

/** El ciclo entero que contiene `day`, o el que está `offset` ciclos más allá. Sin día elegido, el mes de calendario. */
export function payCycle(day: Day, payday: number | null | undefined, offset = 0): PayCycle {
  const n = payday ?? 1;
  // El mes en que empieza: el de la fecha, o el anterior si ese mes todavía no ha llegado el cobro.
  const first = day < dayInMonth(day, n) ? offset - 1 : offset;
  return { desde: dayInMonth(addMonths(day, first), n), hasta: addDays(dayInMonth(addMonths(day, first + 1), n), -1) };
}

/** Si unos días son justo un ciclo. Sin día elegido, no. */
export function isPayCycle({ desde, hasta }: PayCycle, payday: number | null | undefined): boolean {
  if (!payday) return false;
  const c = payCycle(desde, payday);
  return c.desde === desde && c.hasta === hasta;
}

/**
 * El mismo día en el ciclo anterior (3 de diciembre → 3 de noviembre), sin salirse de él: con cobro el 31, el 31 de marzo
 * abre su ciclo y le toca el 28 de febrero, que abre el anterior.
 */
export function dayInPreviousPayCycle(day: Day, payday: number | null | undefined): Day {
  const previous = payCycle(day, payday, -1);
  const shifted = dayInMonth(addMonths(day, -1), Number(day.slice(8, 10)));
  if (shifted < previous.desde) return previous.desde;
  return shifted > previous.hasta ? previous.hasta : shifted;
}
