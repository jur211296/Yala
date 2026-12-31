/**
 * Lo que se dictó o se escribió en un grupo, ya leído (YAL-936): si queda listo para guardar y con qué descripción. Puro.
 */
import { esExtra, plegarNombre, repartoDeBoleta, sumaLeida, centimos, type Entre, type LineaDeBoleta } from "../../../worker/groupsWrite";
import type { RespuestaDeBoleta } from "../api";

/** El comercio o, con una sola cosa comprada, su nombre (`ReceiptSplitLogic.expenseDescription`). */
export function descripcionLeida(comercio: string | null, lineas: readonly Pick<LineaDeBoleta, "tipo" | "descripcion">[]): string {
  const cosas = lineas.filter((l) => !esExtra(l.tipo));
  return comercio?.trim() || (cosas.length === 1 ? cosas[0]!.descripcion.trim() : "");
}

/** Nada que revisar: todos los nombres casan, sin propinas ni descuentos que decidir, y las cuentas cuadran. */
export function quedaClaro(o: { lineas: readonly LineaDeBoleta[]; sinCasar: readonly string[]; impreso: number | null; personas: readonly string[]; entre: Entre }): boolean {
  if (o.sinCasar.length > 0 || o.lineas.length === 0) return false;
  if (o.lineas.some((l) => esExtra(l.tipo) || !l.descripcion.trim())) return false;
  if (o.impreso !== null && sumaLeida(o.lineas, o.impreso) !== centimos(o.impreso)) return false;
  return repartoDeBoleta(o.lineas, o.personas, o.entre) !== null;
}

/** «Pagué», «gasté»… en primera persona, plegado. */
const PAGUE =
  /\b(pague|gaste|puse|compre|pagamos|gastamos|(i|we)\s+(just\s+)?(paid|spent|bought)|paguei|gastei|comprei|j'?ai\s+(paye|depense|achete)|ich\s+hab\w*|ho\s+(pagato|speso|comprato)|ik\s+heb|zaplacil[ae]m|wydal[ae]m|kupil[ae]m)\b/;
/** Lo que va justo delante del primer nombre: «con Ana», «com a Ana». */
const CON = /(?<!\p{L})(con|with|com|avec|mit|met|ze?)\s+((el|la|o|a)\s+)?$/u;

/**
 * «Pagué 60 del taxi con Ana y Bruno» es entre los tres. Si la lectura deja fuera a quien habla, se le suma: la frase dice que pagó y
 * que fue CON ellos. Solo con una cosa y sin nadie nombrado antes («Bruno pagó con Ana» no dice que estabas).
 */
export function contigo(r: RespuestaDeBoleta, frase: string): RespuestaDeBoleta {
  const una = r.lineas.length === 1 ? r.lineas[0]! : null;
  if (!una || una.tipo !== "item" || una.personas.length === 0 || una.personas.some((p) => p.startsWith("@"))) return r;
  const s = plegarNombre(frase).replaceAll("ł", "l").replaceAll("’", "'");
  const donde = una.personas.map((p) => s.indexOf(plegarNombre(p).replaceAll("ł", "l")));
  if (donde.some((i) => i < 0)) return r;
  const antes = s.slice(0, Math.min(...donde));
  return PAGUE.test(antes) && CON.test(antes) ? { ...r, lineas: [{ ...una, personas: ["@me", ...una.personas] }] } : r;
}
