/**
 * Los atajos de la descripción (NUEVO-16), como `MentionState` de la app: «#» propone etiquetas, «!» categorías y «@» cuentas.
 * Manda la última palabra; al elegir, lo escrito desde el signo se quita de la descripción.
 */
import type { Movimiento } from "../api";
import { normalizar } from "./sugerencias";

export type Signo = "#" | "!" | "@";
export interface Mencion {
  signo: Signo;
  /** Lo escrito tras el signo. */
  consulta: string;
  /** Dónde empieza, para quitarlo al elegir. */
  desde: number;
}

export const MAX_MENCIONES = 5;

/** El atajo que se está escribiendo, o `null`: solo si la última palabra empieza por su signo. */
export function detectar(texto: string): Mencion | null {
  const desde = texto.search(/\S+$/);
  const signo = desde < 0 ? "" : texto[desde]!;
  return signo === "#" || signo === "!" || signo === "@" ? { signo, consulta: texto.slice(desde + 1), desde } : null;
}

export const sinMencion = (texto: string, m: Mencion): string => texto.slice(0, m.desde).trimEnd();

/** Los de siempre primero: `uso` va del más reciente al más antiguo y lo que no se usó conserva su orden. */
export function porUso<T>(lista: readonly T[], clave: (x: T) => string, uso: readonly string[]): T[] {
  const puesto = new Map(uso.map((id, i) => [id, i]));
  return [...lista].sort((a, b) => (puesto.get(clave(a)) ?? uso.length) - (puesto.get(clave(b)) ?? uso.length));
}

/** Lo que casa con lo escrito, sin tildes ni mayúsculas: primero lo que empieza así. Hasta cinco. */
export function casan<T>(lista: readonly T[], consulta: string, nombre: (x: T) => string, limite = MAX_MENCIONES): T[] {
  const q = normalizar(consulta);
  const con = q ? lista.filter((x) => normalizar(nombre(x)).includes(q)) : [...lista];
  return [...con].sort((a, b) => Number(normalizar(nombre(b)).startsWith(q)) - Number(normalizar(nombre(a)).startsWith(q))).slice(0, limite);
}

/** Lo usado en los últimos registros, sin repetir, del más reciente al más antiguo. */
export function usados(movimientos: readonly Movimiento[], de: (m: Movimiento) => readonly (string | null | undefined)[]): string[] {
  return [...new Set(movimientos.flatMap((m) => de(m).filter((x): x is string => !!x)))];
}

export const RECIENTES_MAX = 8;
/** «Recientes» de la lista de categorías (NUEVO-14): hasta ocho, de los registros del mismo tipo y que sigan a la vista. */
export function categoriasRecientes(movimientos: readonly Movimiento[], tipo: string, visibles: ReadonlySet<string>): string[] {
  return usados(
    movimientos.filter((m) => m.tipo === tipo),
    (m) => [m.subcategoria_id],
  )
    .filter((id) => visibles.has(id))
    .slice(0, RECIENTES_MAX);
}
