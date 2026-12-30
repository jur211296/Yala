/**
 * Lo que la persona contestó a «Pagos que se repiten» (PAGO-33 y PAGO-34): «Ahora no», «No es fijo», «Dejar así», «Sigue activo» y el
 * interruptor. En el iPhone se queda en el teléfono (`RecurringProposalPreferences`, `RecurringChangePreferences`); aquí, en este
 * navegador y por persona, y en un equipo compartido no pasa de la pestaña.
 *
 * No se guarda ningún nombre de comercio: solo la huella de la clave. Por eso los descartados se enseñan con lo que el servidor
 * sigue detectando (`descartados`).
 */
import type { CambioDePagoVisto, PropuestaDePago } from "../../../worker/lecturas/repetidosTipos";

/** Lo que se usa del almacén del navegador (`almacen()` de `yala-ia/permisos.ts`). */
export interface Almacen {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
}

export interface Respuestas {
  apagado: boolean;
  /** «No es fijo»: huella → el día en que se contestó. */
  no: Record<string, string>;
  /** «Ahora no»: huella → el último cobro que había; con uno nuevo se vuelve a proponer. */
  luego: Record<string, string>;
  /** «Dejar así» y «Sigue activo»: pago → la ficha contestada; con otro monto u otra fecha se vuelve a preguntar. */
  cambios: Record<string, string>;
}
export const SIN_RESPUESTAS: Respuestas = { apagado: false, no: {}, luego: {}, cambios: {} };

/** cyrb53: 53 bits bastan para distinguir unas decenas de comercios. */
export function huella(s: string): string {
  let [a, b] = [0xdeadbeef, 0x41c6ce57];
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    a = Math.imul(a ^ c, 2654435761);
    b = Math.imul(b ^ c, 1597334677);
  }
  a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909);
  b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909);
  return (4294967296 * (2097151 & b) + (a >>> 0)).toString(36);
}

const claveDe = (persona: string) => `yala.pagos.repetidos.${persona}`;
const mapa = (x: unknown): Record<string, string> =>
  x && typeof x === "object" && !Array.isArray(x) ? Object.fromEntries(Object.entries(x).filter((e): e is [string, string] => typeof e[1] === "string")) : {};

export function leerRespuestas(a: Almacen | null, persona: string): Respuestas {
  try {
    const x = JSON.parse(a?.getItem(claveDe(persona)) ?? "{}") as Partial<Respuestas> | null;
    return { apagado: x?.apagado === true, no: mapa(x?.no), luego: mapa(x?.luego), cambios: mapa(x?.cambios) };
  } catch {
    return SIN_RESPUESTAS;
  }
}
export function guardarRespuestas(a: Almacen | null, persona: string, r: Respuestas): void {
  try {
    a?.setItem(claveDe(persona), JSON.stringify(r));
  } catch {
    // Sin almacén, la respuesta vale mientras la página siga abierta.
  }
}

const sin = (m: Record<string, string>, k: string) => Object.fromEntries(Object.entries(m).filter(([x]) => x !== k));

export const noEsFijo = (r: Respuestas, p: PropuestaDePago, hoy: string): Respuestas => ({ ...r, no: { ...r.no, [huella(p.clave)]: hoy }, luego: sin(r.luego, huella(p.clave)) });
export const ahoraNo = (r: Respuestas, p: PropuestaDePago): Respuestas => ({ ...r, luego: { ...r.luego, [huella(p.clave)]: p.ultimo } });
/** Volver a proponerlo, o haberlo creado: no queda nada contestado de ese comercio. */
export const olvidarPropuesta = (r: Respuestas, p: PropuestaDePago): Respuestas => ({ ...r, no: sin(r.no, huella(p.clave)), luego: sin(r.luego, huella(p.clave)) });
export const dejarAsi = (r: Respuestas, c: CambioDePagoVisto): Respuestas => ({ ...r, cambios: { ...r.cambios, [c.pago]: c.ficha } });

export function propuestasVisibles(r: Respuestas, todas: readonly PropuestaDePago[]): PropuestaDePago[] {
  if (r.apagado) return [];
  return todas.filter((p) => {
    const h = huella(p.clave);
    return !r.no[h] && !(r.luego[h] && p.ultimo <= r.luego[h]);
  });
}
export const cambiosVisibles = (r: Respuestas, todos: readonly CambioDePagoVisto[]): CambioDePagoVisto[] => (r.apagado ? [] : todos.filter((c) => r.cambios[c.pago] !== c.ficha));
/** Los marcados «No es fijo», del más reciente al más antiguo. */
export const descartados = (r: Respuestas, todas: readonly PropuestaDePago[]): { p: PropuestaDePago; dia: string }[] =>
  todas.flatMap((p) => (r.no[huella(p.clave)] ? [{ p, dia: r.no[huella(p.clave)]! }] : [])).sort((a, b) => b.dia.localeCompare(a.dia));
