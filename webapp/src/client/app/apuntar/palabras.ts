/** «taxi» encuentra Transporte por app (NUEVO-25): el port de `CategoryEverydayWords`. Los datos, en `palabrasDeCategoria.ts`. */
import { lang, type Lang } from "../../i18n";
import { NOMBRES, PALABRAS } from "./palabrasDeCategoria";
import { normalizar } from "./sugerencias";

const semillas = new Map(Object.entries(NOMBRES).flatMap(([s, nombres]) => nombres.map((n) => [normalizar(n), s] as const)));
/** Desde cuántas letras se miran: con una, casi todo casa. */
const MIN = 2;

/** ¿Alguna palabra de cada día de esta categoría casa con lo buscado? Una creada o renombrada por la persona no tiene. */
export function casaPorPalabra(nombre: string, consulta: string, idioma: Lang = lang()): boolean {
  const q = normalizar(consulta);
  if ([...q].length < MIN) return false;
  const semilla = semillas.get(normalizar(nombre));
  return semilla !== undefined && PALABRAS[idioma][semilla]!.split(/[,、，]/).some((p) => normalizar(p).includes(q));
}
