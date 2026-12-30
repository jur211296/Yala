/**
 * Las ventas en cuotas: lo que te pagan por partes por algo que vendiste. Port de `VentaCuotasLogic`
 * (`Yala/App/Logic/VentasEnCuotas24`), con los casos de sus tests en `test/cuotas.test.ts`.
 *
 * Lo cobrado es la suma de los registros enlazados a la venta y llena las cuotas en orden: media cuota cobrada se queda en
 * la que toca. Una cuota con la fecha pasada está atrasada hasta que se cobra entera; nadie la da por cobrada.
 */
import { monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { centimos, fechaDeCuota, plan, sumar } from "./cuotasCalculo";

export interface VentaLeida {
  id: string;
  titulo: string;
  divisa: string;
  total: number;
  cuotas: number;
  primera: Day;
  cobrado: number;
  /** Cómo cuenta lo que cobras: como ingreso, o como algo que te devuelven. */
  modo: "ingreso" | "devolucion";
  /** El grupo de dos de quien te compró (`split_groups`), o `null`. */
  persona: string | null;
  /** La cuenta en la que entra lo cobrado. */
  cuenta: string | null;
  /** Los ids de la cuenta y de la subcategoría, para cobrarla y editarla. */
  cuenta_id: string | null;
  subcategoria: string | null;
  vendida: Day | null;
}

export interface CuotaDeVenta {
  numero: number;
  fecha: Day;
  monto: number;
  /** Lo que ya entró de ella. */
  cobrado: number;
  falta: number;
  estado: "cobrada" | "por_cobrar" | "atrasada";
  /** Días de atraso; 0 si no lo está. */
  dias: number;
}

/** Cualquier valor que no sea `repayment` cuenta como ingreso. */
export const modoDe = (raw: string | null | undefined): VentaLeida["modo"] => (raw === "repayment" ? "devolucion" : "ingreso");

/** Los montos de cada cuota: sin intereses y con lo que sobra en la última. */
export const montos = (total: number, cuotas: number): number[] => (plan(total, 0, cuotas)?.filas ?? []).map((f) => f.cuota);

type Datos = Pick<VentaLeida, "total" | "cuotas" | "primera" | "cobrado">;

const diasEntre = (desde: Day, hasta: Day) => Math.round((Date.parse(hasta) - Date.parse(desde)) / 86_400_000);

export function calendarioDeVenta(v: Datos, hoy: Day): CuotaDeVenta[] {
  let restante = Math.max(0, centimos(v.cobrado));
  return montos(v.total, v.cuotas).map((monto, i) => {
    const fecha = fechaDeCuota(i + 1, v.primera);
    const llena = Math.min(centimos(monto), restante);
    restante -= llena;
    const falta = (centimos(monto) - llena) / 100;
    const estado = falta === 0 ? "cobrada" : fecha < hoy ? "atrasada" : "por_cobrar";
    return { numero: i + 1, fecha, monto, cobrado: llena / 100, falta, estado, dias: estado === "atrasada" ? diasEntre(fecha, hoy) : 0 };
  });
}

/** Cómo queda el pago planificado de la venta: la cuota que toca y lo que falta de ella (`VentaCuotasLogic.pendiente`). */
export interface Pendiente {
  proxima: Day;
  monto: number;
  activa: boolean;
  /** La fecha de la última cuota cobrada del todo. */
  ultima_cobrada: Day | null;
}

export function pendiente(v: Datos): Pendiente {
  // Con el día de hoy tan atrás que ninguna sale atrasada: aquí solo importa si está cobrada.
  const cuotas = calendarioDeVenta(v, "0001-01-01");
  const cobradas = cuotas.filter((c) => c.estado === "cobrada");
  const ultima = cobradas.at(-1)?.fecha ?? null;
  const actual = cuotas.find((c) => c.estado !== "cobrada");
  if (actual) return { proxima: actual.fecha, monto: actual.falta, activa: true, ultima_cobrada: ultima && ultima < actual.fecha ? ultima : null };
  return { proxima: cuotas.at(-1)!.fecha, monto: cuotas.at(-1)!.monto, activa: false, ultima_cobrada: ultima };
}

/** Lo que falta cobrar de la venta entera. */
export function faltan(v: Datos): number {
  return Math.max(0, centimos(sumar(montos(v.total, v.cuotas))) - centimos(v.cobrado)) / 100;
}

/**
 * Lo pendiente de las cuotas de un mes. En el de hoy entran también las atrasadas de antes: se quedan en el mes de hoy
 * hasta que se cobran. Un mes pasado no recibe nada.
 */
export function pendientesDelMes(v: Datos, mes: Day, hoy: Day): CuotaDeVenta[] {
  if (monthStart(mes) < monthStart(hoy)) return [];
  const desde = monthStart(mes) === monthStart(hoy) ? "" : monthStart(mes);
  return calendarioDeVenta(v, hoy).filter((c) => c.estado !== "cobrada" && c.fecha >= desde && c.fecha <= monthEnd(mes));
}

export interface Venta extends VentaLeida {
  faltan: number;
  /** La cuota que toca, o `null` si está cobrada entera. */
  actual: CuotaDeVenta | null;
  /** Lo que falta cobrar este mes, con lo atrasado. */
  este_mes: number;
  termina: Day;
  calendario: CuotaDeVenta[];
}

export interface Ventas {
  /** Por divisa: lo que te pagan este mes, qué parte está atrasada y lo que falta cobrar en total. */
  resumen: { divisa: string; este_mes: number; atrasado: number; falta: number }[];
  /** Las que siguen por cobrar y las cobradas, en el orden en que se crearon. */
  por_cobrar: Venta[];
  cobradas: Venta[];
}

export function resumenDeVentas(leidas: readonly VentaLeida[], hoy: Day): Ventas {
  const ventas = leidas.map((v): Venta => {
    const calendario = calendarioDeVenta(v, hoy);
    return {
      ...v,
      faltan: faltan(v),
      actual: calendario.find((c) => c.estado !== "cobrada") ?? null,
      este_mes: sumar(pendientesDelMes(v, hoy, hoy).map((c) => c.falta)),
      termina: fechaDeCuota(v.cuotas, v.primera),
      calendario,
    };
  });
  const por_cobrar = ventas.filter((v) => v.actual !== null);
  const resumen = [...new Set(por_cobrar.map((v) => v.divisa))].sort().map((divisa) => {
    const suyas = por_cobrar.filter((v) => v.divisa === divisa);
    const atrasadas = suyas.flatMap((v) => v.calendario.filter((c) => c.estado === "atrasada"));
    return { divisa, este_mes: sumar(suyas.map((v) => v.este_mes)), atrasado: sumar(atrasadas.map((c) => c.falta)), falta: sumar(suyas.map((v) => v.faltan)) };
  });
  return { resumen, por_cobrar, cobradas: ventas.filter((v) => v.actual === null) };
}
