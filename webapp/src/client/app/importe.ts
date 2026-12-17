/**
 * Leer el importe que alguien escribe, sin adivinar. Lo usan «Nuevo registro», «Nuevo gasto» y «Saldar».
 *
 * Antes se quitaba todo lo que no fuera cifra o separador y se leía lo que quedara: «5+5» se guardaba como 55, «-20» como
 * 20 y «0,125» como 125. Ahora, lo que no es un número escrito entero no se lee (`null`) y el formulario lo dice.
 *
 * Reglas: con los dos separadores, el último es el decimal («1.234,50», «1,234.50»). Con uno solo, separa miles si los
 * grupos cuadran («12.345», «1.234.567») y, si no, decimales («12,5», «0,125»): un importe no lleva tres decimales, pero
 * ningún grupo de miles empieza por cero.
 */

/** La divisa delante o detrás («S/ 20», «US$20», «20 €», «20 PEN»): no cambia el importe. */
const DIVISA_DELANTE = /^(?:S\/\.?|\p{L}{0,3}\p{Sc}|\p{L}{1,4}\.?(?=[\s\d]))\s*/iu;
const DIVISA_DETRAS = /\s*(?:\p{Sc}|\p{L}{1,4})$/u;
/** Espacio o apóstrofo como separador de miles («1 234,50», «1'234.50»): siempre con tres cifras detrás. */
const MILES_SUELTOS = /(?<=\d)[\s'’](?=\d{3}(?!\d))/g;

/** ¿Es un entero con los miles bien separados? También el agrupado indio («1,00,000»). */
function milesCuadran(entero: string, sep: "." | ","): boolean {
  const g = entero.split(sep);
  const primero = g[0]!;
  if (g.length === 1) return /^\d+$/.test(primero);
  return /^[1-9]\d{0,2}$/.test(primero) && g.slice(1, -1).every((x) => /^\d{2,3}$/.test(x)) && /^\d{3}$/.test(g[g.length - 1]!);
}

/** El número escrito, o `null` si no es un número positivo que se entienda de una sola manera. */
export function parseAmount(raw: string): number | null {
  // NFKC: las cifras de ancho completo del teclado japonés y los espacios duros.
  const s = raw.normalize("NFKC").trim().replace(DIVISA_DELANTE, "").replace(DIVISA_DETRAS, "").replace(MILES_SUELTOS, "").trim();
  if (!/^[\d.,]+$/.test(s) || !/\d/.test(s)) return null;
  const coma = s.lastIndexOf(",");
  const punto = s.lastIndexOf(".");
  let entero = s;
  let decimales = "";
  if (coma >= 0 && punto >= 0) {
    const corte = Math.max(coma, punto);
    const miles = coma > punto ? "." : ",";
    entero = s.slice(0, corte);
    decimales = s.slice(corte + 1);
    if (!milesCuadran(entero, miles)) return null;
    entero = entero.split(miles).join("");
  } else if (coma >= 0 || punto >= 0) {
    const sep = coma >= 0 ? "," : ".";
    if (milesCuadran(s, sep)) {
      entero = s.split(sep).join("");
    } else {
      const partes = s.split(sep);
      if (partes.length !== 2) return null;
      entero = partes[0]!;
      decimales = partes[1]!;
    }
  }
  const n = Number(`${entero || "0"}.${decimales || "0"}`);
  return Number.isFinite(n) ? n : null;
}

/** Un importe que se puede guardar: mayor que cero y con dos decimales como mucho. */
export function importeValido(raw: string): number | null {
  const n = parseAmount(raw);
  if (n === null || n <= 0 || Math.abs(Math.round(n * 100) - n * 100) > 1e-6) return null;
  return n;
}
