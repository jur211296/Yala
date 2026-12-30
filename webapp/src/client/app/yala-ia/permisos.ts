/**
 * Los permisos de Yala IA en la página (YAL-861). Viven en la cuenta (`/api/ia/permisos`): los mismos que da o quita el iPhone.
 * Una cuenta «solo Grupos» no tiene preferencias en la nube, así que el suyo se guarda en este navegador, por persona.
 *
 * Aquí no se decide nada por la persona: sin respuesta, o si no se puede leer, es que no. El Worker lo vuelve a mirar antes de
 * cada llamada; esto solo sirve para preguntar a tiempo.
 */
import { useEffect, useSyncExternalStore } from "react";
import { SIN_PERMISOS, type PermisoDeIA, type PermisosDeIA } from "../../../worker/lecturas/permisosIA";
import { guardarPermisoIA, permisosIA } from "../api";

export type { EnfoqueDeIA, PermisoDeIA, PermisosDeIA, TonoDeIA } from "../../../worker/lecturas/permisosIA";

/** Lo que se usa de `localStorage` y `sessionStorage`: las pruebas ponen el suyo. */
export type Almacen = Pick<Storage, "getItem" | "setItem" | "removeItem" | "key" | "length">;

export interface QuienEs {
  /** La clave de la persona en este navegador (`persona` de `/api/me`). */
  persona: string;
  soloGrupos: boolean;
  /** En un equipo compartido nada pasa de la pestaña. */
  equipoCompartido: boolean;
}

let quien: QuienEs = { persona: "", soloGrupos: false, equipoCompartido: true };
export const quienEs = (): QuienEs => quien;

/** El almacén que toca: el de la pestaña en un equipo compartido. `null` si el navegador no lo deja usar. */
export function almacen(): Almacen | null {
  try {
    return quien.equipoCompartido ? window.sessionStorage : window.localStorage;
  } catch {
    return null;
  }
}

export type Lectura = { fase: "cargando" } | { fase: "fallo" } | { fase: "listo"; p: PermisosDeIA };
let lectura: Lectura | null = null;
const oyentes = new Set<() => void>();
const poner = (l: Lectura | null) => {
  lectura = l;
  oyentes.forEach((f) => f());
};

const claveLocal = (persona: string) => `yala.ia.permiso.${persona}`;

export function permisoLocal(a: Almacen | null, persona: string): PermisosDeIA {
  try {
    return { ...SIN_PERMISOS, captura: persona !== "" && a?.getItem(claveLocal(persona)) === "si" };
  } catch {
    return SIN_PERMISOS;
  }
}

/** La página ya sabe quién entró. Otra persona empieza sin nada leído. */
export function fijarQuienEs(q: QuienEs): void {
  if (q.persona !== quien.persona) lectura = null;
  quien = q;
}

/** Lee los permisos. Una lectura en marcha se aprovecha. */
let enMarcha: Promise<PermisosDeIA> | null = null;
export function leerPermisos(): Promise<PermisosDeIA> {
  if (quien.soloGrupos) {
    const p = permisoLocal(almacen(), quien.persona);
    poner({ fase: "listo", p });
    return Promise.resolve(p);
  }
  if (enMarcha) return enMarcha;
  if (lectura?.fase !== "listo") poner({ fase: "cargando" });
  enMarcha = permisosIA()
    .then(
      (p) => {
        poner({ fase: "listo", p });
        return p;
      },
      (err: unknown) => {
        poner({ fase: "fallo" });
        throw err;
      },
    )
    .finally(() => {
      enMarcha = null;
    });
  return enMarcha;
}

const yaQuedo = (p: PermisosDeIA, cambio: Parameters<typeof guardarPermisoIA>[0]): boolean =>
  "permiso" in cambio
    ? p[cambio.permiso] === cambio.dado
    : (cambio.tono === undefined || p.tono === cambio.tono) && (cambio.enfoque === undefined || p.enfoque === cambio.enfoque);

/**
 * Guarda un permiso, el tono o el enfoque. Un error no dice si llegó a guardarse, así que se vuelve a leer la cuenta: se enseña lo que
 * hay de verdad, y solo lanza si el cambio no está.
 */
export async function cambiarPermisos(cambio: Parameters<typeof guardarPermisoIA>[0]): Promise<PermisosDeIA> {
  if (quien.soloGrupos) {
    if (!("permiso" in cambio) || cambio.permiso !== "captura") return SIN_PERMISOS;
    const a = almacen();
    if (!a || !quien.persona) throw new Error("sin_almacen");
    if (cambio.dado) a.setItem(claveLocal(quien.persona), "si");
    else a.removeItem(claveLocal(quien.persona));
    const p = permisoLocal(a, quien.persona);
    poner({ fase: "listo", p });
    return p;
  }
  try {
    const p = await guardarPermisoIA(cambio);
    poner({ fase: "listo", p });
    return p;
  } catch (err) {
    const p = await leerPermisos().catch(() => null);
    if (p && yaQuedo(p, cambio)) return p;
    throw err;
  }
}

/** El Worker dijo que ese permiso ya no está: se quitó desde el iPhone. */
export function permisoRetirado(cual: PermisoDeIA): void {
  poner({ fase: "listo", p: { ...(lectura?.fase === "listo" ? lectura.p : SIN_PERMISOS), [cual]: false } });
}

const suscribir = (f: () => void) => {
  oyentes.add(f);
  return () => void oyentes.delete(f);
};

/** Los permisos de ahora. Los pide al entrar en la pantalla. */
export function usePermisosIA(): Lectura {
  const l = useSyncExternalStore(suscribir, () => lectura);
  useEffect(() => {
    void leerPermisos().catch(() => undefined);
  }, []);
  return l ?? { fase: "cargando" };
}
