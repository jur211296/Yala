/**
 * Los atajos de teclado de la web (PANEL-42, YAL-864). Los de la app llevan ⌘, y el navegador se queda con ⌘N, ⌘E, ⌘, y ⌘1 a ⌘9: aquí
 * van con la tecla sola, como la N que ya había. ⌘K abre la búsqueda en los dos lados (decisión 11 de Jürgen, 29-dic-2026) y ⌘Z
 * deshace mientras se ve un aviso con «Deshacer».
 *
 * Sin navegador, para probarlo: `Shell.tsx` escucha las teclas y hace lo que toque.
 */
import { SIDE, TABS_SOLO, type Sec } from "./navegacion";

export type Atajo = { que: "buscar" | "deshacer" | "nuevo" | "gasto-grupo" | "ia" | "ajustes" | "editar" } | { que: "seccion"; sec: Sec };

export interface Tecla {
  key: string;
  metaKey: boolean;
  ctrlKey: boolean;
  altKey: boolean;
  shiftKey: boolean;
  repeat: boolean;
  isComposing: boolean;
}

/** Las secciones de las teclas 1 a 9: la barra lateral, en su orden. */
export function seccionesConTecla(solo: boolean): readonly Sec[] {
  return (solo ? TABS_SOLO : SIDE).slice(0, 9);
}

/** La tecla de una sección, para enseñarla a su lado. */
export function teclaDe(sec: Sec, solo: boolean): string | null {
  if (sec === "configurar") return ",";
  if (sec === "ia") return solo ? null : "I";
  const i = seccionesConTecla(solo).indexOf(sec);
  return i < 0 ? null : String(i + 1);
}

/**
 * Qué pide una tecla. `escribiendo`: el foco está en un campo, y ahí la tecla se escribe. `conHoja`: hay algo abierto encima, y una
 * hoja no abre otra; editar sí, porque el registro puede estar abierto en una.
 */
export function atajoDe(e: Tecla, { escribiendo, conHoja, solo }: { escribiendo: boolean; conHoja: boolean; solo: boolean }): Atajo | null {
  if (e.isComposing) return null;
  const tecla = e.key.toLowerCase();
  if (e.metaKey || e.ctrlKey) {
    if (e.altKey || e.shiftKey) return null;
    if (tecla === "k") return { que: "buscar" };
    return tecla === "z" && !escribiendo && !e.repeat ? { que: "deshacer" } : null;
  }
  if (e.altKey || e.repeat || escribiendo) return null;
  if (tecla === "e" && !solo) return { que: "editar" };
  if (conHoja) return null;
  if (tecla === "n" && !solo) return { que: "nuevo" };
  if (tecla === "g") return { que: "gasto-grupo" };
  if (tecla === "i" && !solo) return { que: "ia" };
  if (tecla === ",") return { que: "ajustes" };
  const sec = /^[1-9]$/.test(tecla) ? seccionesConTecla(solo)[Number(tecla) - 1] : undefined;
  return sec ? { que: "seccion", sec } : null;
}
