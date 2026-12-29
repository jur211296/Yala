/**
 * Cuánto cambió una cifra frente al período anterior: los umbrales y el redondeo de la app (`ComparisonChange`,
 * `Yala/App/Logic/ComparisonPhraseLogic.swift`). Uno solo para Reportes y Estadísticas (EST-52).
 */
import { localeNumeros } from "../../i18n";

/** Por debajo de este cambio (en %) la flecha va en gris. */
const MENOR = 1;
/** Por debajo de esto el porcentaje redondea a 0: «igual». */
const IGUAL = 0.05;
const TOPE = 999;

export type Magnitud = "igual" | "menor" | "normal";

export function magnitudDelCambio(variacion: number): Magnitud {
  const m = Math.abs(variacion);
  return m < IGUAL ? "igual" : m < MENOR ? "menor" : "normal";
}

/** El porcentaje sin signo, que lo dice la flecha: «4.5 %», sin decimales desde el 10 % y «> 999 %» pasado el tope. */
export function textoDelCambio(variacion: number, idioma = localeNumeros()): string {
  const m = Math.abs(variacion);
  // `roundingMode`: el de `NumberFormatter`. La versión de TypeScript del proyecto aún no lo tipa.
  const o = { maximumFractionDigits: m < 10 ? 1 : 0, roundingMode: "halfEven" } as Intl.NumberFormatOptions;
  const cifra = new Intl.NumberFormat(idioma, o).format(Math.min(m, TOPE));
  return `${m > TOPE ? ">\u00a0" : ""}${cifra}\u00a0%`;
}
