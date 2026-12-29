/**
 * «Solo gastos» en lo que se escribe: favoritos, Bandeja y captura con IA (YAL-831). Con el modo, lo nuevo nace como gasto y
 * lo que ya existe nunca cambia de tipo. Sin JSX, para probarlo.
 */
import type { Favorito } from "./api";

/** Los favoritos que se ofrecen: con el modo, solo los de gasto (`FavoritesVisibility.shown`). */
export function favoritosALaVista(lista: readonly Favorito[], soloGastos: boolean): Favorito[] {
  return lista.filter((f) => !soloGastos || f.tipo === "gasto");
}

/** La lista entera con los visibles en su nuevo orden: los que no se ven conservan su puesto. */
export function ordenConOcultos(todos: readonly Favorito[], visibles: readonly Favorito[]): Favorito[] {
  const aLaVista = new Set(visibles.map((f) => f.id));
  let i = 0;
  return todos.map((f) => (aLaVista.has(f.id) ? visibles[i++]! : f));
}

/** Cómo se pinta un importe: con el modo un gasto va sin «-», y un ingreso conserva su «+» (`SoloGastosPulidoLogic.shownAmount`). */
export function importeALaVista(importe: number, soloGastos: boolean): { importe: number; signo: boolean } {
  return soloGastos && importe < 0 ? { importe: -importe, signo: false } : { importe, signo: true };
}

/** Lo que propone la IA: con el modo nace como gasto (`DraftBuilder.build`). La categoría de un ingreso no le sirve. */
export function propuestaALaVista<P extends { tipo: "gasto" | "ingreso"; subcategoria: string | null }>(p: P, soloGastos: boolean): P {
  return soloGastos && p.tipo === "ingreso" ? { ...p, tipo: "gasto", subcategoria: null } : p;
}
