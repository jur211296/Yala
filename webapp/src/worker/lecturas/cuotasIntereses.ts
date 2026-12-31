/**
 * El interés de cada cuota, apuntado como un gasto de la tarjeta el día de su corte. Port de `InteresCuotasLogic` (iPhone):
 * la misma marca en `meta_ref`, así que los dos reconocen lo que apuntó el otro y no lo repiten. Sin red: qué crear, corregir
 * y borrar. Lo escribe `escrituraCuotas.ts`.
 */
import type { Day } from "../../../../shared-core/src/logic/dates";
import { centimos, diaValido, esAdelantada, fechaDeCuota, plan, sumarMeses, type DiasTarjeta, type Terminos } from "./cuotasCalculo";

const PREFIJO = "cuotaInteres";

/** `cuotaInteres:<milisegundo en que se creó la compra>:<número de cuota>`. */
export const marcaDeInteres = (compraMs: number, cuota: number): string => `${PREFIJO}:${compraMs}:${cuota}`;

export function leerMarcaDeInteres(metaRef: string | null | undefined): { compraMs: number; cuota: number } | null {
  const m = /^cuotaInteres:(\d+):(\d+)$/.exec(metaRef ?? "");
  return m ? { compraMs: Number(m[1]), cuota: Number(m[2]) } : null;
}

/** La expresión que casa las marcas de una compra. Los dos lados redondean la hora a su manera: ±1 ms es la misma. */
export const marcasDeLaCompra = (compraMs: number): string => `^${PREFIJO}:(${compraMs - 1}|${compraMs}|${compraMs + 1}):[0-9]+$`;

export interface Apunte {
  cuota: number;
  fecha: Day;
  /** Positivo. */
  monto: number;
}

/**
 * El día en que se apunta el interés de la cuota que se paga en `pago`: el corte cuyo pago cae en ese mismo mes. Sin día de
 * corte o de pago, el día de la cuota.
 */
export function fechaDelInteres(pago: Day, dias: DiasTarjeta): Day {
  const corte = diaValido(dias.corte);
  const diaDePago = diaValido(dias.pago);
  if (corte === null || diaDePago === null) return pago;
  const mes = `${pago.slice(0, 7)}-01`;
  return `${(diaDePago > corte ? mes : sumarMeses(mes, -1)).slice(0, 7)}-${String(corte).padStart(2, "0")}`;
}

/** Los intereses de todo el plan, también los de cortes que aún no llegan. Las cuotas adelantadas no llevan interés. */
export function apuntesDeInteres(t: Terminos, dias: DiasTarjeta): Apunte[] {
  if (t.tea <= 0) return [];
  return (plan(t.monto, t.tea, t.cuotas)?.filas ?? [])
    .filter((f) => !esAdelantada(t, f.numero) && centimos(f.interes) > 0)
    .map((f) => ({ cuota: f.numero, fecha: fechaDelInteres(fechaDeCuota(f.numero, t.primerPago), dias), monto: f.interes }));
}

export interface InteresGuardado {
  id: string;
  cuota: number;
  fecha: Day | null;
  /** Positivo. */
  monto: number;
  /** El instante en que se creó, en milisegundos. */
  creado: number;
}

export interface PlanDeIntereses {
  crear: Apunte[];
  corregir: { id: string; apunte: Apunte }[];
  borrar: string[];
}

/**
 * Lo que falta para que los intereses guardados sean los del plan (`InteresCuotasLogic.reconciliar`): se crean los de cortes de
 * hoy o antes; uno ya guardado se corrige aunque su corte no haya llegado, y se borra lo que el plan ya no tiene. De dos copias
 * de la misma cuota se queda la primera; si nacieron en el mismo instante, ninguna se borra.
 */
export function reconciliarIntereses(apuntes: readonly Apunte[], hoy: Day, guardados: readonly InteresGuardado[]): PlanDeIntereses {
  const out: PlanDeIntereses = { crear: [], corregir: [], borrar: [] };
  for (const apunte of apuntes) {
    const [primera, ...copias] = guardados.filter((g) => g.cuota === apunte.cuota).sort((a, b) => a.creado - b.creado);
    if (!primera) {
      if (apunte.fecha <= hoy) out.crear.push(apunte);
      continue;
    }
    if (centimos(primera.monto) !== centimos(apunte.monto) || primera.fecha !== apunte.fecha) out.corregir.push({ id: primera.id, apunte });
    out.borrar.push(...copias.filter((c) => c.creado !== primera.creado).map((c) => c.id));
  }
  const delPlan = new Set(apuntes.map((a) => a.cuota));
  out.borrar.push(...guardados.filter((g) => !delPlan.has(g.cuota)).map((g) => g.id));
  return out;
}
