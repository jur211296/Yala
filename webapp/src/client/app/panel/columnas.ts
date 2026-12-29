/**
 * Las dos columnas del Panel (rediseño del 28-dic-2026, pieza 4): el mes a la izquierda, lo pendiente a la derecha.
 *
 * Cada sección que se mueve en «Configurar Panel» dice aquí su columna, y el orden elegido manda dentro de cada una. La salud,
 * «Por revisar» y el análisis de Yala IA van siempre en la derecha y no se ordenan.
 */
import type { SeccionMovible } from "../preferencias";

export type Columna = "izquierda" | "derecha";

export const COLUMNA: Record<SeccionMovible, Columna> = {
  tendencias: "izquierda",
  latestRecords: "izquierda",
  distribucion: "izquierda",
  planificacion: "derecha",
  tools: "derecha",
};

/** Sin preferencias guardadas: el orden de la maqueta aprobada. */
export const ORDEN_DE_LA_WEB: readonly SeccionMovible[] = ["tendencias", "latestRecords", "distribucion", "planificacion", "tools"];

export interface Columnas {
  izquierda: SeccionMovible[];
  derecha: SeccionMovible[];
  /**
   * Con las tres secciones de la izquierda a la vista, la última sigue debajo de las dos columnas, a todo el ancho: así la
   * derecha, más corta, no deja un hueco al lado.
   */
  pie: SeccionMovible | null;
}

export function columnasDelPanel(bloques: readonly SeccionMovible[]): Columnas {
  const izquierda = bloques.filter((k) => COLUMNA[k] === "izquierda");
  const derecha = bloques.filter((k) => COLUMNA[k] === "derecha");
  const pie = izquierda.length > 2 ? izquierda.pop()! : null;
  return { izquierda, derecha, pie };
}
