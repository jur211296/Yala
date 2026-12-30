/**
 * El importe que alguien escribe en un buscador. Lo usan la búsqueda de Registros (en el Worker) y la de un grupo (en la página),
 * para que «120» encuentre lo mismo en las dos y en la app.
 */
export interface ImporteBuscado {
  centimos: number;
  conDecimales: boolean;
}

/**
 * Un importe escrito a mano, o `null` si no lo parece. Port de `RecordsListSearchLogic.amount(from:)`: el último separador
 * seguido de 1 o 2 cifras es el decimal; los demás, de miles. Admite un símbolo o un código de moneda; «Bus 12» no lo es.
 */
export function importeBuscado(texto: string): ImporteBuscado | null {
  const cifras = texto.replace(/[^\d.,]/g, "");
  const letras = texto.match(/\p{L}/gu)?.join("") ?? "";
  if (/[^\d.,\p{L}$€£¥₩₹₱/+\-−\s]/u.test(texto) || !/\d/.test(cifras)) return null;
  if (letras.length > 3 || (letras !== letras.toUpperCase() && letras !== "s")) return null;
  const decimal = /^(.*)[.,](\d{1,2})$/.exec(cifras);
  const entero = (decimal ? decimal[1]! : cifras).replace(/\D/g, "");
  if (entero.length > 12) return null;
  return { centimos: Number(entero || "0") * 100 + (decimal ? Number(decimal[2]!.padEnd(2, "0")) : 0), conDecimales: decimal !== null };
}

/** Si un importe casa con lo buscado (`RecordsListSearchLogic.matches`): con decimales, al céntimo; sin ellos, «45» encuentra 45.90. */
export function casaImporte(importe: number, buscado: ImporteBuscado): boolean {
  const centimos = Math.round(Math.abs(importe) * 100);
  return buscado.conDecimales ? centimos === buscado.centimos : Math.floor(centimos / 100) === Math.floor(buscado.centimos / 100);
}
