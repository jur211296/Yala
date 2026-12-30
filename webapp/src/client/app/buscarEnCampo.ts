/**
 * Qué se le pide al servidor al buscar un texto (YAL-864), desde ⌘K y desde Registros: el texto, en qué campo y qué necesidades se
 * llaman así. El nombre de una necesidad depende del idioma de la página, así que las casa ella y no el servidor.
 */
import { texts } from "../i18n";
import { plano } from "./api";
import type { CampoDeBusqueda } from "../../worker/lecturas/registros";

/** Los chips de la app (`SearchFilter`), en su orden. «Todo» es no elegir campo. */
export const CAMPOS = ["todo", "nota", "categoria", "subcategoria", "cuenta", "necesidad", "etiqueta"] as const;
export type Campo = (typeof CAMPOS)[number];

/** Las necesidades cuyo nombre contiene lo escrito, sin tildes ni mayúsculas. */
export function necesidadesQueCasan(texto: string, nombres: Readonly<Record<string, string>> = texts().app.necesidades): string[] {
  const buscado = plano(texto.trim());
  return buscado ? Object.entries(nombres).filter(([, nombre]) => plano(nombre).includes(buscado)).map(([clave]) => clave) : [];
}

/** Los parámetros de la búsqueda; sin texto, ninguno. */
export function consultaDeTexto(texto: string, campo?: CampoDeBusqueda): Record<string, string> {
  if (!texto) return {};
  const necesidades = !campo || campo === "necesidad" ? necesidadesQueCasan(texto) : [];
  return { texto, ...(campo ? { campo } : {}), ...(necesidades.length > 0 ? { necesidades: necesidades.join(",") } : {}) };
}
