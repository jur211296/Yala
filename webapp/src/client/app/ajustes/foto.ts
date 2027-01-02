/**
 * La foto del perfil en la web (YAL-883). Como en la app, se queda en el aparato donde se puso: aquí, en este navegador y por persona. En
 * un equipo compartido no pasa de la pestaña, y al salir se borra. Mientras está, va por delante del símbolo, el emoji y las iniciales.
 */
import { useSyncExternalStore } from "react";
import { alCerrarSesion } from "../api";
import { almacen, quienEs } from "../yala-ia/permisos";
import { borrarFotos, fotoDelPerfil, guardarFoto } from "./fotoGuardada";

/** El lado al que se reduce, el de la app (`ProfileImageStorage.maxPixelSize`). */
export const FOTO_LADO = 512;

const oyentes = new Set<() => void>();
const suscribir = (f: () => void) => {
  oyentes.add(f);
  return () => void oyentes.delete(f);
};
const leer = () => fotoDelPerfil(almacen(), quienEs().persona);

export const useFoto = (): string | null => useSyncExternalStore(suscribir, leer, leer);

/** `null`: quitarla. */
export function ponerFoto(url: string | null): void {
  guardarFoto(url, almacen(), quienEs().persona);
  for (const f of oyentes) f();
}

function olvidar(): void {
  for (const cual of ["localStorage", "sessionStorage"] as const) {
    try {
      borrarFotos(window[cual]);
    } catch {
      // Sin almacén no hay foto que borrar.
    }
  }
}

if (typeof document !== "undefined") {
  alCerrarSesion(olvidar);
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) olvidar();
  });
}
