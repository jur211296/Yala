/**
 * Los días 1 y 2 de «Este mes»: el Panel dice «Día 1 de 31», ofrece dos atajos a otro período y no enseña cuánto cambió
 * frente al anterior, que con un solo día no dice nada. Desde el día 3, o con otro período, no hay línea. Port de
 * `PanelEarlyMonthLogic` (iOS). Sin JSX, para probarlo.
 */
import { addDays, monthEnd, monthStart } from "../../../../../shared-core/src/logic/dates";
import type { Calendario, Periodo } from "../../../worker/lecturas/periodos";

/** Desde este día los cambios vuelven y la línea se va. */
const PRIMER_DIA_COMPARABLE = 3;

export interface InicioDeMes {
  dia: number;
  dias: number;
  /** El primer día del mes anterior. */
  anterior: string;
  /** El mes anterior es de otro año: su nombre lo lleva. */
  otroAnio: boolean;
}

export function inicioDeMes(p: Periodo, { hoy }: Pick<Calendario, "hoy">): InicioDeMes | null {
  const dia = Number(hoy.slice(8, 10));
  if (p.tipo !== "mes" || dia >= PRIMER_DIA_COMPARABLE) return null;
  const anterior = monthStart(addDays(monthStart(hoy), -1));
  return { dia, dias: Number(monthEnd(hoy).slice(8, 10)), anterior, otroAnio: anterior.slice(0, 4) !== hoy.slice(0, 4) };
}
