/** La frase del formulario (PAGO-26): «S/ 45.00 cada mes, el día 5. Primer pago: 5 ene.» (`ScheduledPaymentSummaryText` de la app). */
import { firstDueDay, type ScheduleRow } from "../../../../../shared-core/src/logic/schedule";
import { locale } from "../../i18n";
import { tPagoForm as tl } from "../../i18n/areas/pagos-formulario";

/** Lo que hace falta del formulario para saber cuándo cae. */
export interface Calendario {
  recurrente: boolean;
  frecuencia: "daily" | "weekly" | "monthly" | "yearly";
  cada: number;
  fecha: string;
  hasta: string;
  dia_del_mes: number;
  dias_semana: readonly number[];
  mes_anual: number;
  dia_anual: number;
}

/** «5 ene», con el año si no es el de hoy. Sin el punto de la abreviatura al final: detrás va el de la frase. */
export function fechaDicha(dia: string, hoy: string): string {
  const otro = dia.slice(0, 4) !== hoy.slice(0, 4);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(otro ? { year: "numeric" } : {}), timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`)).replace(/\.$/, "");
}

/** El primer día que cae: el de la fecha o el siguiente de sus días. La misma cuenta que el servidor al guardar. */
export function primerDia(b: Calendario, primerDiaSemana: 1 | 2 = 2): string {
  if (!b.recurrente || !b.fecha) return b.fecha;
  const fila = {
    sync_id: "",
    recurrence_type: b.frecuencia,
    recurrence_interval: b.cada,
    day_of_month: b.frecuencia === "monthly" ? b.dia_del_mes : null,
    selected_weekdays: b.frecuencia === "weekly" ? b.dias_semana.map(String) : null,
    yearly_month: b.frecuencia === "yearly" ? b.mes_anual : null,
    yearly_day: b.frecuencia === "yearly" ? b.dia_anual : null,
    end_date: b.hasta ? `${b.hasta}T00:00:00.000Z` : null,
  } as unknown as ScheduleRow;
  return firstDueDay(fila, b.fecha, "UTC", primerDiaSemana);
}

function cadencia(b: Calendario): string {
  const n = b.cada;
  switch (b.frecuencia) {
    case "daily":
      return n === 1 ? tl.cadaDia : tl.cadaDias(n);
    case "weekly":
      return n === 1 ? tl.cadaSemana : tl.cadaSemanas(n);
    case "monthly":
      return n === 1 ? tl.cadaMes(b.dia_del_mes) : tl.cadaMeses(n, b.dia_del_mes);
    case "yearly": {
      const dia = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(Date.UTC(2028, b.mes_anual - 1, b.dia_anual)));
      return n === 1 ? tl.cadaAnio(dia) : tl.cadaAnios(n, dia);
    }
  }
}

/** `monto`: ya con su moneda. `null` sin monto o sin fecha. */
export function resumenDePago(b: Calendario, monto: string | null, variable: boolean, hoy: string, primerDiaSemana: 1 | 2 = 2): string | null {
  if (!monto || !b.fecha) return null;
  const cifra = variable ? `≈ ${monto}` : monto;
  const dia = primerDia(b, primerDiaSemana);
  const cuando = dia === hoy ? tl.hoy : fechaDicha(dia, hoy);
  return b.recurrente ? tl.seRepite(cifra, cadencia(b), cuando) : tl.unaVez(cifra, fechaDicha(dia, hoy));
}
