/**
 * La conversación con Yala IA en este navegador (YAL-861, BAN-43): se conserva hasta que cambia el día y se borra al cerrar
 * sesión, como en la app. Va por persona; en un equipo compartido no pasa de la pestaña (`almacen()`).
 *
 * Y las preguntas de hoy (BAN-49): el gateway no dice cuántas quedan, así que se cuentan aquí, como hace el iPhone. Su día es
 * el de UTC: es cuando el gateway las renueva. Quien pregunta también desde el teléfono puede quedarse sin ellas antes; entonces
 * manda la respuesta del gateway.
 *
 * Sin componentes: las pruebas lo usan con un almacén de mentira.
 */
import { CUPO_DE_CHAT } from "../../../worker/lecturas/permisosIA";
import { alCerrarSesion, type CosaQueCrear, type MensajeIA, type RespuestaDeCaptura } from "../api";
import type { Borrador } from "../apuntar/propuestas";
import { todayKey } from "../format";
import type { Dicho } from "./intencion";
import { almacen, quienEs, type Almacen } from "./permisos";

export type Camino = "anotar" | "preguntar" | "crear";

type Contenido =
  | { de: "tu"; texto: string }
  | { de: "yala"; tipo: "texto"; texto: string }
  /** Los registros que leyó la IA, como van quedando al revisarlos. */
  | { de: "yala"; tipo: "tarjetas"; borradores: Borrador[]; repetidos: RespuestaDeCaptura["repetidos"] }
  /** «¿Quieres registrar un gasto o estás preguntando?», sobre `frase`. */
  | { de: "yala"; tipo: "ambiguo"; frase: string }
  /** El formulario de lo que quiere crear, con lo que ya dijo. `hecho`: se guardó. */
  | { de: "yala"; tipo: "crear"; que: CosaQueCrear; dicho: Dicho; hecho: boolean }
  /** Lo que contesta Yala a uno de los tres caminos del inicio, sin usar la IA. */
  | { de: "yala"; tipo: "camino"; camino: Camino };
export type Mensaje = Contenido & { id: string };

let ultimo = 0;
export const mensaje = (c: Contenido): Mensaje => ({ ...c, id: `${Date.now().toString(36)}-${++ultimo}` });

const PREFIJO = "yala.ia.chat.";
/** Los mensajes que se guardan: de sobra para un día, y no llenan el navegador. */
const GUARDADOS_MAX = 120;

const esMensaje = (m: unknown): m is Mensaje => {
  if (!m || typeof m !== "object") return false;
  const o = m as Record<string, unknown>;
  if (typeof o.id !== "string") return false;
  if (o.de === "tu") return typeof o.texto === "string";
  if (o.de !== "yala") return false;
  if (o.tipo === "texto") return typeof o.texto === "string";
  if (o.tipo === "tarjetas") return Array.isArray(o.borradores) && !!o.repetidos;
  if (o.tipo === "ambiguo") return typeof o.frase === "string";
  if (o.tipo === "crear") return typeof o.que === "string" && !!o.dicho && typeof o.dicho === "object";
  return o.tipo === "camino" && typeof o.camino === "string";
};

/** Lo guardado hoy por esa persona. Lo de otro día se borra. */
export function leerConversacion(a: Almacen | null, persona: string, hoy: string = todayKey()): Mensaje[] {
  if (!a || !persona) return [];
  try {
    const crudo = a.getItem(PREFIJO + persona);
    if (!crudo) return [];
    const o = JSON.parse(crudo) as { dia?: unknown; mensajes?: unknown };
    if (o.dia !== hoy || !Array.isArray(o.mensajes)) {
      a.removeItem(PREFIJO + persona);
      return [];
    }
    return o.mensajes.filter(esMensaje).map((m) =>
      // Un guardado a medias al recargar: se deja otra vez por guardar.
      m.de === "yala" && m.tipo === "tarjetas" ? { ...m, borradores: m.borradores.map((b) => (b.estado === "guardando" ? { ...b, estado: "editando" as const } : b)) } : m,
    );
  } catch {
    return [];
  }
}

export function guardarConversacion(a: Almacen | null, persona: string, mensajes: readonly Mensaje[], hoy: string = todayKey()): void {
  if (!a || !persona) return;
  try {
    if (mensajes.length === 0) a.removeItem(PREFIJO + persona);
    else a.setItem(PREFIJO + persona, JSON.stringify({ dia: hoy, mensajes: mensajes.slice(-GUARDADOS_MAX) }));
  } catch {
    // Sin sitio o sin permiso para guardar: la conversación vive en la pantalla.
  }
}

/** Borra las conversaciones de este navegador, de quien sean. */
export function borrarConversaciones(a: Almacen | null): void {
  if (!a) return;
  const claves = Array.from({ length: a.length }, (_, i) => a.key(i)).filter((k): k is string => k !== null && k.startsWith(PREFIJO));
  for (const k of claves) a.removeItem(k);
}

/** Los turnos que se mandan a la IA: cada pregunta con su respuesta escrita, y la frase nueva. */
export function turnosPara(mensajes: readonly Mensaje[], frase: string): MensajeIA[] {
  const out: MensajeIA[] = [];
  mensajes.forEach((m, i) => {
    const sigue = mensajes[i + 1];
    if (m.de === "tu" && sigue?.de === "yala" && sigue.tipo === "texto") out.push({ rol: "usuario", texto: m.texto }, { rol: "yala", texto: sigue.texto });
  });
  return [...out.slice(-10), { rol: "usuario", texto: frase }];
}

// ─── Las preguntas de hoy ─────────────────────────────────────────────────────────────────────────────────────────

/** Desde cuántas quedan se avisa, como en la app. */
export const AVISO_DESDE = 10;
const CONTADOR = "yala.ia.preguntas.";
export const diaDelCupo = (ms = Date.now()): string => new Date(ms).toISOString().slice(0, 10);

/** Las que quedan hoy en este navegador. */
export function preguntasQueQuedan(a: Almacen | null, persona: string, dia: string = diaDelCupo()): number {
  try {
    const o = JSON.parse(a?.getItem(CONTADOR + persona) ?? "null") as { dia?: unknown; hechas?: unknown } | null;
    if (!o || o.dia !== dia || typeof o.hechas !== "number") return CUPO_DE_CHAT;
    return Math.min(CUPO_DE_CHAT, Math.max(0, CUPO_DE_CHAT - o.hechas));
  } catch {
    return CUPO_DE_CHAT;
  }
}

/** Anota una pregunta contestada; `agotadas`: el gateway dijo que no quedan. Contesta las que quedan. */
export function anotarPregunta(a: Almacen | null, persona: string, agotadas = false, dia: string = diaDelCupo()): number {
  const quedan = agotadas ? 0 : Math.max(0, preguntasQueQuedan(a, persona, dia) - 1);
  try {
    a?.setItem(CONTADOR + persona, JSON.stringify({ dia, hechas: CUPO_DE_CHAT - quedan }));
  } catch {
    // Sin almacén no hay cuenta: el límite lo dice el gateway.
  }
  return quedan;
}

// ─── Al salir ─────────────────────────────────────────────────────────────────────────────────────────────────────

function olvidar(): void {
  borrarConversaciones(window.localStorage);
  borrarConversaciones(window.sessionStorage);
}
alCerrarSesion(olvidar);
if (typeof document !== "undefined") {
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) olvidar();
  });
}

export const miConversacion = (): Mensaje[] => leerConversacion(almacen(), quienEs().persona);
export const guardarLaMia = (m: readonly Mensaje[]): void => guardarConversacion(almacen(), quienEs().persona, m);
