/**
 * «Mi parte» de un gasto con devoluciones (propuesta E, 2.4). Pagas S/ 100 por la mesa y te devuelven 30, 30 y 25: tu parte
 * es 15. El gasto y sus devoluciones llevan el mismo `tx_items.refund_bag_id`; aquí se decide, entre las filas de esa unión,
 * cuál es el gasto y cuánto te queda. Port de `BolsaDelGastoLogic` (Yala/App/Logic/Devoluciones/BolsaDelGastoLogic.swift), sin
 * cambios de regla: los dos pasan los casos de `YalaTests/DevolucionesECalculo/casos-mi-parte.json`.
 *
 * - El gasto es la fila en negativo; las devoluciones, las positivas. Por el signo y no por la categoría.
 * - Con dos gastos en la misma unión manda el más antiguo; a igual fecha, el mayor. El otro cuenta entero.
 * - Sin gasto en la unión no hay nada que repartir: cada devolución resta por su cuenta, en su fecha.
 * - Si te devuelven más de lo que pagaste, tu parte queda a favor y la categoría baja.
 *
 * Quién lo aplica a las cifras es `buildGroupAdjustment` (groups.ts). Los saldos nunca leen la unión.
 */

/** Una fila de la unión, con su importe con signo. */
export interface FilaDeBolsa {
  importe: number;
  /** Instante en milisegundos. Sin fecha, `Infinity`: nunca le gana a uno que sí la tiene. */
  fecha: number;
  /** Último criterio entre dos gastos iguales: el `sync_id`, en mayúsculas como lo escribe la app. */
  desempate: string;
}

/** El gasto de la unión, tenga o no devoluciones. */
export function gastoQueManda<T extends FilaDeBolsa>(filas: readonly T[]): T | null {
  const antes = (a: T, b: T) =>
    a.fecha !== b.fecha ? a.fecha < b.fecha : a.importe !== b.importe ? a.importe < b.importe : a.desempate < b.desempate;
  return filas.filter((f) => f.importe < 0).reduce<T | null>((m, f) => (m === null || antes(f, m) ? f : m), null);
}

/** Cuál es el gasto y cuáles sus devoluciones. `null` sin gasto o sin devoluciones: no hay nada que ajustar. */
export function repartoDeBolsa<T extends FilaDeBolsa>(filas: readonly T[]): { gasto: T; devoluciones: T[] } | null {
  const devoluciones = filas.filter((f) => f.importe > 0);
  const gasto = gastoQueManda(filas);
  return gasto && devoluciones.length > 0 ? { gasto, devoluciones } : null;
}

/** Sumar decimales deja restos (100 − 33,33 − 33,33 − 33,34 no da 0 exacto): por debajo de una millonésima es 0. */
export const limpio = (importe: number): number => (Math.abs(importe) < 0.000_001 ? 0 : importe);
