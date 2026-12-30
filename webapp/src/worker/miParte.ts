/**
 * «Mi parte» de un gasto (`SplitCalculator` y `SplitType` de la app): de un total, lo que te toca. El registro guarda tu
 * parte como importe y, aparte, de dónde salió (`tx_split`). Lo usan la hoja de editar y el Worker.
 */
export type TipoDeParte = "equal" | "percentage" | "exact" | "shares";
export const TIPOS_DE_PARTE: readonly TipoDeParte[] = ["equal", "percentage", "exact", "shares"];

export interface Parte {
  tipo: TipoDeParte;
  total: number;
  /** Personas, porcentaje, tu monto o tus partes, según el tipo. */
  valor: number;
  /** Solo en `shares`: de cuántas partes. */
  de: number | null;
}

/** Lo que te toca, a dos decimales; `null` si los datos no valen. */
export function calcularParte({ tipo, total, valor, de }: Parte): number | null {
  if (!(total > 0) || !(valor > 0)) return null;
  const r2 = (n: number) => Math.round((n + Number.EPSILON) * 100) / 100;
  if (tipo === "percentage") return valor <= 100 ? r2((total * valor) / 100) : null;
  if (tipo === "equal") return valor >= 1 ? r2(total / valor) : null;
  if (tipo === "shares") return de !== null && de > 0 && valor <= de ? r2((total * valor) / de) : null;
  return valor <= total ? r2(valor) : null;
}

/** El divisor que guarda la app: 100 en un porcentaje, las personas en partes iguales, ninguno en un monto exacto. */
export const divisorDe = ({ tipo, valor, de }: Parte): number | null => (tipo === "percentage" ? 100 : tipo === "equal" ? valor : tipo === "shares" ? de : null);

/** Lo guardado en un registro, o `null` si no lleva reparto o no se entiende. */
export function parteGuardada(tipo: unknown, total: number | null, valor: number | null, divisor: number | null): Parte | null {
  if (!TIPOS_DE_PARTE.includes(tipo as TipoDeParte) || total === null || valor === null) return null;
  return { tipo: tipo as TipoDeParte, total, valor, de: tipo === "shares" ? divisor : null };
}
