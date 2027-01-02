/**
 * El registro a medio escribir (NUEVO-17), como `NewRecordDraftStore` de la app: si la pestaña se cierra o se vuelve atrás, la hoja
 * lo recupera con «Empezar de cero». Solo el de un registro nuevo de siempre: ni una copia, ni una edición, ni tu parte de una boleta.
 *
 * Vive en este navegador y por persona; en un equipo compartido, solo en la pestaña. Caduca a las 24 horas y se borra al guardar, al
 * descartar y al cerrar sesión.
 */
import type { Parte } from "../../../worker/miParte";
import { alCerrarSesion } from "../api";
import { almacen, quienEs, type Almacen } from "../yala-ia/permisos";

export interface RegistroAMedias {
  tipo: "gasto" | "ingreso" | "transferencia";
  importe: string;
  descripcion: string;
  subcategoria: string;
  cuenta: string;
  destino: string;
  /** «AAAA-MM-DD». */
  fecha: string;
  /** La moneda elegida a mano; `null`, la de la cuenta. */
  divisa: string | null;
  etiquetas: string[];
  necesidad: string | null;
  parte: Parte | null;
  /** El id del gasto al que devuelve. Un borrador de antes no lo trae. */
  devolucion?: string | null;
}

export const VIDA_MS = 24 * 60 * 60 * 1000;
const CLAVE = "yala.registro.a-medias.";

/** ¿Hay algo que perder? La cuenta, el día o el tipo solos no lo son: vienen puestos. */
export function tieneContenido(r: RegistroAMedias): boolean {
  return r.importe.trim() !== "" || r.descripcion.trim() !== "" || r.subcategoria !== "" || r.etiquetas.length > 0 || !!r.devolucion;
}

const texto = (v: unknown): v is string => typeof v === "string";

/** Lo guardado, o `null` si no hay, no se entiende o ya caducó. */
export function leerAMedias(a: Almacen | null, persona: string, ahora = Date.now()): RegistroAMedias | null {
  if (!persona) return null;
  try {
    const crudo = a?.getItem(CLAVE + persona);
    if (!crudo) return null;
    const { ms, r } = JSON.parse(crudo) as { ms?: unknown; r?: RegistroAMedias };
    // Un reloj que se corrige hacia atrás no borra lo recién escrito.
    const edad = Math.abs(ahora - Number(ms));
    const vale =
      edad < VIDA_MS &&
      !!r &&
      ["gasto", "ingreso", "transferencia"].includes(r.tipo) &&
      [r.importe, r.descripcion, r.subcategoria, r.cuenta, r.destino].every(texto) &&
      /^\d{4}-\d{2}-\d{2}$/.test(r.fecha) &&
      Array.isArray(r.etiquetas) &&
      r.etiquetas.every(texto) &&
      (!r.devolucion || texto(r.devolucion));
    if (vale && tieneContenido(r)) return r;
    a?.removeItem(CLAVE + persona);
  } catch {
    // Un navegador que no deja leer, o algo que no es nuestro: se empieza en blanco.
  }
  return null;
}

/** Guarda lo escrito; sin nada que perder, borra lo que hubiera. */
export function guardarAMedias(a: Almacen | null, persona: string, r: RegistroAMedias | null, ahora = Date.now()): void {
  if (!persona) return;
  try {
    if (r && tieneContenido(r)) a?.setItem(CLAVE + persona, JSON.stringify({ ms: ahora, r }));
    else a?.removeItem(CLAVE + persona);
  } catch {
    // Sin sitio donde guardarlo, la hoja pregunta igual antes de cerrar.
  }
}

export const miRegistroAMedias = (): RegistroAMedias | null => leerAMedias(almacen(), quienEs().persona);
export const guardarElMio = (r: RegistroAMedias | null): void => guardarAMedias(almacen(), quienEs().persona, r);

function olvidar(): void {
  for (const cual of ["localStorage", "sessionStorage"] as const) {
    try {
      const a = window[cual];
      for (let i = a.length - 1; i >= 0; i--) {
        const k = a.key(i);
        if (k?.startsWith(CLAVE)) a.removeItem(k);
      }
    } catch {
      // Sin almacén no hay nada que olvidar.
    }
  }
}
if (typeof document !== "undefined") {
  alCerrarSesion(olvidar);
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) olvidar();
  });
}
