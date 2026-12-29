/** Las cuentas del tipo de cambio de «Nuevo registro». Sin textos ni JSX, para probarlas sin navegador. */

/** ¿Se enseña al revés? Una tasa menor que 1 dice cuánto vale una unidad de la otra. */
export const alReves = (tasa: number): boolean => tasa > 0 && tasa < 1;

/**
 * La tasa escrita, con coma o punto. Un solo separador es el decimal aunque detrás haya tres cifras: «3,725» es 3,725 y no tres mil
 * setecientos veinticinco (en un importe sería al revés). `null`: no es un número mayor que cero.
 */
export function tasaEscrita(texto: string): number | null {
  const s = texto.normalize("NFKC").replace(/[\s'’]/g, "");
  if (!/^[\d.,]+$/.test(s) || !/\d/.test(s)) return null;
  const corte = Math.max(s.lastIndexOf(","), s.lastIndexOf("."));
  const separadores = s.match(/[.,]/g) ?? [];
  // El mismo separador más de una vez solo puede ser de miles («1.234.567»).
  const soloMiles = separadores.length > 1 && new Set(separadores).size === 1;
  const n = Number(corte < 0 || soloMiles ? s.replace(/[.,]/g, "") : `${s.slice(0, corte).replace(/[.,]/g, "") || "0"}.${s.slice(corte + 1) || "0"}`);
  return Number.isFinite(n) && n > 0 ? n : null;
}

/** `importe` con esa tasa, al céntimo: lo que se enseña y lo que llega en una transferencia. */
export const convertido = (importe: number, tasa: number): number => Math.round(importe * tasa * 100) / 100;
