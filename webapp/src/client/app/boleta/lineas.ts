/** Las líneas de la boleta mientras se editan: topes, el % escrito y el recálculo de propinas. Puro. */
import { rehacerPorcentajes, type LineaDeBoleta } from "../../../worker/groupsWrite";
import { parseAmount } from "../importe";

/** Los topes de la app (`DividirBoletaLogic.maxPeople` y `maxNameLength`). */
export const GENTE_MAX = 20;
export const NOMBRE_MAX = 24;

/** El % escrito (hasta 100, con dos decimales) o `null`. */
export function porcentajeEscrito(texto: string): number | null {
  const n = parseAmount(texto);
  return n !== null && n > 0 && n <= 100 ? Math.round(n * 100) / 100 : null;
}

/** Las propinas y los servicios en % siguen al consumo: 10 % de 100 son 10, y al quitar un plato de 40, 6. */
export const alDia = <L extends LineaDeBoleta & { texto: string }>(ls: readonly L[]): L[] =>
  rehacerPorcentajes(ls).map((l) => (l.porcentaje === undefined ? l : { ...l, texto: l.importe ? l.importe.toFixed(2) : "" }));
