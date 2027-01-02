/**
 * Lo que Grupos guarda en este navegador (YAL-934), por cuenta: los saldos de Splitwise o Tricount que esperan a su gente
 * (GRU-19) y las solicitudes rechazadas que la persona quitó de su lista (GRU-39). En un equipo compartido no pasa de la pestaña, y
 * se borra al cerrar la sesión.
 */
import { useSyncExternalStore } from "react";
import { alCerrarSesion } from "./api";
import type { DeudaImportada, Pendiente } from "./importarGrupo";
import { almacen, quienEs, type Almacen } from "./yala-ia/permisos";

const CLAVE = "yala.grupos.";
const deTraido = (persona: string, grupo: string) => `${CLAVE}traido.${persona}.${grupo}`;
const deRechazadas = (persona: string) => `${CLAVE}rechazadas.${persona}`;

/** Lo que falta de un grupo traído. `yo`: quién es la persona en el archivo, hasta saber su clave en el grupo. */
export interface PendienteGuardado extends Pendiente {
  yo: string | null;
}

let version = 0;
const oyentes = new Set<() => void>();
const avisar = () => {
  version += 1;
  oyentes.forEach((f) => f());
};
/** La pantalla se vuelve a pintar cuando cambia algo de aquí. */
export function useAlmacenDeGrupos(): number {
  const seguir = (f: () => void) => {
    oyentes.add(f);
    return () => void oyentes.delete(f);
  };
  return useSyncExternalStore(seguir, () => version, () => version);
}

const esDeuda = (d: unknown): d is DeudaImportada => {
  const o = (d ?? {}) as Record<string, unknown>;
  return [o.id, o.debe, o.aQuien, o.moneda].every((x) => typeof x === "string") && typeof o.centimos === "number" && typeof o.puesta === "boolean";
};

export function leerPendiente(a: Almacen | null, persona: string, grupo: string): PendienteGuardado | null {
  try {
    const o = JSON.parse(a?.getItem(deTraido(persona, grupo)) ?? "null") as Partial<PendienteGuardado> | null;
    if (!persona || !o || (o.origen !== "splitwise" && o.origen !== "tricount") || !Array.isArray(o.personas) || !Array.isArray(o.deudas) || !o.deudas.every(esDeuda)) return null;
    return { origen: o.origen, personas: o.personas.filter((x) => typeof x === "string"), deudas: o.deudas, quienEs: { ...(o.quienEs ?? {}) }, yo: typeof o.yo === "string" ? o.yo : null };
  } catch {
    return null;
  }
}

/** Guarda lo que falta; sin nada por poner, lo borra. */
export function escribirPendiente(a: Almacen | null, persona: string, grupo: string, p: PendienteGuardado | null): void {
  if (!persona) return;
  try {
    if (p && p.deudas.some((d) => !d.puesta)) a?.setItem(deTraido(persona, grupo), JSON.stringify(p));
    else a?.removeItem(deTraido(persona, grupo));
  } catch {
    // Sin sitio donde guardarlo, los saldos se pueden añadir a mano.
  }
  avisar();
}

export const miPendiente = (grupo: string): PendienteGuardado | null => leerPendiente(almacen(), quienEs().persona, grupo);
export const guardarPendiente = (grupo: string, p: PendienteGuardado | null): void => escribirPendiente(almacen(), quienEs().persona, grupo, p);

export function rechazadasOcultas(a: Almacen | null = almacen(), persona: string = quienEs().persona): string[] {
  try {
    const l = JSON.parse(a?.getItem(deRechazadas(persona)) ?? "[]") as unknown;
    return Array.isArray(l) ? l.filter((x): x is string => typeof x === "string") : [];
  } catch {
    return [];
  }
}

/** Oculta una solicitud rechazada, o deja de ocultarla si se vuelve a pedir entrar. */
export function ocultarRechazada(grupo: string, ocultar: boolean, a: Almacen | null = almacen(), persona: string = quienEs().persona): void {
  const otras = rechazadasOcultas(a, persona).filter((x) => x !== grupo);
  try {
    a?.setItem(deRechazadas(persona), JSON.stringify(ocultar ? [...otras, grupo] : otras));
  } catch {
    // Vuelve a salir en la próxima carga.
  }
  avisar();
}

/** Borra lo de Grupos de un almacén, de todas las cuentas. */
export function vaciar(a: Almacen): void {
  for (let i = a.length - 1; i >= 0; i--) {
    const k = a.key(i);
    if (k?.startsWith(CLAVE)) a.removeItem(k);
  }
}

function olvidar(): void {
  for (const cual of ["localStorage", "sessionStorage"] as const) {
    try {
      vaciar(window[cual]);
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
