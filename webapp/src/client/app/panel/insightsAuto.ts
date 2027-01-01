/**
 * Cuándo sale SOLO un texto de Yala IA en Estadísticas (YAL-884, BAN-47): con Yala Pro y el permiso dado, como en el iPhone. Port de
 * `StatsAIAutoRefreshLogic`, con sus mismos números: una vez al día o ante un cambio relevante de las cifras, 10 minutos entre dos
 * intentos de lo mismo y 4 al día por página. Con las mismas cifras se enseña lo guardado: diría lo mismo.
 *
 * Lo guardado va por persona en este navegador (en un equipo compartido, solo en la pestaña) y se borra al cerrar sesión, como la
 * conversación con Yala IA. Sin componentes: las pruebas lo usan con un almacén y un reloj de mentira.
 */
import { alCerrarSesion } from "../api";
import { todayKey } from "../format";
import type { Almacen } from "../yala-ia/permisos";

/** Las páginas con texto propio. Distribución enseña el titular del Resumen. */
export type PaginaIA = "resumen" | "tendencias" | "hormiga";

/** Las cifras que cita el texto: cuántos registros y los totales. */
export interface FotoDeCifras {
  registros: number;
  totales: number[];
}

export interface Guardado<T = unknown> {
  /** Las cifras y los ajustes con los que se escribió: si son iguales, el texto sigue valiendo. */
  huella: string;
  en: number;
  foto: FotoDeCifras;
  datos: T;
}

interface Libro {
  dia: string;
  /** Las automáticas de hoy, y todas las de hoy, por página. */
  autos: Partial<Record<PaginaIA, number>>;
  todas: Partial<Record<PaginaIA, number>>;
  /** El último intento de cada ranura (página, período, filtros e idioma), de cualquier día. */
  intentos: Record<string, number>;
  guardados: Record<string, Guardado>;
}

export const MINIMO_DE_REGISTROS = 5;
export const TOPE_DIARIO = 4;
export const VIEJO_MS = 24 * 60 * 60 * 1000;
export const ENTRE_INTENTOS_MS = 10 * 60 * 1000;
const PREFIJO = "yala.ia.solo.";
/** Las ranuras que se guardan: las de los últimos períodos y filtros mirados. */
const RANURAS_MAX = 12;

export const huellaDe = (foto: FotoDeCifras, ajustes: string): string => JSON.stringify([foto.registros, foto.totales, ajustes]);

/** ±3 registros, o un total que se mueve un 10 % o más. */
export function cambioRelevante(antes: FotoDeCifras, ahora: FotoDeCifras): boolean {
  if (Math.abs(ahora.registros - antes.registros) >= 3 || antes.totales.length !== ahora.totales.length) return true;
  return antes.totales.some((x, i) => Math.abs(ahora.totales[i]! - x) / Math.max(Math.abs(x), 1) >= 0.1);
}

export interface Situacion {
  pro: boolean;
  permiso: boolean;
  foto: FotoDeCifras;
  /** Los registros del período, que son los que cuentan para el mínimo. */
  registrosDelPeriodo: number;
  huella: string;
  guardado: Pick<Guardado, "huella" | "en" | "foto"> | null;
  autosHoy: number;
  todasHoy: number;
  ultimoIntento: number | null;
  ahora: number;
}

/** ¿Toca pedirlo? `StatsAIAutoRefreshLogic.decide`. */
export function tocaPedir(s: Situacion): boolean {
  if (!s.pro || !s.permiso || s.registrosDelPeriodo < MINIMO_DE_REGISTROS) return false;
  if (s.guardado?.huella === s.huella) return false;
  if (s.ultimoIntento !== null && s.ahora - s.ultimoIntento < ENTRE_INTENTOS_MS) return false;
  if (s.autosHoy >= TOPE_DIARIO) return false;
  if (!s.guardado || cambioRelevante(s.guardado.foto, s.foto)) return true;
  return s.ahora - s.guardado.en >= VIEJO_MS && s.todasHoy === 0;
}

const vacio = (dia: string): Libro => ({ dia, autos: {}, todas: {}, intentos: {}, guardados: {} });

export function leerLibro(a: Almacen | null, persona: string, dia: string = todayKey()): Libro {
  if (!a || !persona) return vacio(dia);
  try {
    const o = JSON.parse(a.getItem(PREFIJO + persona) ?? "null") as Libro | null;
    if (!o || typeof o !== "object" || !o.guardados || !o.intentos) return vacio(dia);
    // Otro día: los topes empiezan de cero y lo escrito se queda.
    return o.dia === dia ? o : { ...o, dia, autos: {}, todas: {} };
  } catch {
    return vacio(dia);
  }
}

function guardarLibro(a: Almacen | null, persona: string, l: Libro): void {
  if (!a || !persona) return;
  const recientes = Object.entries(l.intentos).sort(([, x], [, y]) => y - x).slice(0, RANURAS_MAX);
  const quedan = new Set(recientes.map(([k]) => k));
  try {
    a.setItem(PREFIJO + persona, JSON.stringify({ ...l, intentos: Object.fromEntries(recientes), guardados: Object.fromEntries(Object.entries(l.guardados).filter(([k]) => quedan.has(k))) }));
  } catch {
    // Sin sitio o sin permiso para guardar: vale para esta visita.
  }
}

/** Se apunta ANTES de pedirlo: un fallo también cuenta, y no se repite en cada repintado. */
export function anotarIntento(a: Almacen | null, persona: string, pagina: PaginaIA, ranura: string, automatico: boolean, ahora: number, dia: string = todayKey()): void {
  const l = leerLibro(a, persona, dia);
  if (automatico) l.autos[pagina] = (l.autos[pagina] ?? 0) + 1;
  l.todas[pagina] = (l.todas[pagina] ?? 0) + 1;
  l.intentos[ranura] = ahora;
  guardarLibro(a, persona, l);
}

export function anotarRespuesta(a: Almacen | null, persona: string, ranura: string, g: Guardado, dia: string = todayKey()): void {
  const l = leerLibro(a, persona, dia);
  l.guardados[ranura] = g;
  guardarLibro(a, persona, l);
}

/** Al cerrar sesión no queda nada escrito con las cifras de nadie. */
export function olvidarLoEscrito(a: Almacen | null): void {
  if (!a) return;
  const claves = Array.from({ length: a.length }, (_, i) => a.key(i)).filter((k): k is string => !!k?.startsWith(PREFIJO));
  claves.forEach((k) => a.removeItem(k));
}
const olvidar = () => {
  olvidarLoEscrito(window.localStorage);
  olvidarLoEscrito(window.sessionStorage);
};
alCerrarSesion(olvidar);
if (typeof document !== "undefined") {
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) olvidar();
  });
}
