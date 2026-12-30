/**
 * Las letras de un texto como las cuenta la app (`String.count` de Swift): un emoji, una bandera o una letra con su tilde
 * aparte son una. La usan la página y el Worker para el máximo de 20 de una etiqueta (`TagNameLimit`).
 */
const partidor = new Intl.Segmenter(undefined, { granularity: "grapheme" });

export function letras(s: string): number {
  let n = 0;
  for (const _ of partidor.segment(s)) n += 1;
  return n;
}

/** Las primeras `max` letras. */
export function recortar(s: string, max: number): string {
  let out = "";
  let n = 0;
  for (const x of partidor.segment(s)) {
    if (n === max) break;
    out += x.segment;
    n += 1;
  }
  return out;
}

/** `TagNameLimit`: el máximo del nombre de una etiqueta y desde cuántas letras se avisa. */
export const ETIQUETA_MAX = 20;
export const ETIQUETA_AVISO = 15;
