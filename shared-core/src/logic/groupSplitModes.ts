/**
 * Los cuatro repartos de un gasto de grupo, como el iPhone (`GroupSplitCalculator`, `GroupSplitConversion`,
 * `GroupSplitPlaceholderLogic` y `GroupExpenseViewModel`). Los usa la hoja de gasto de Yala web (GRU-05).
 *
 * La app guarda el importe de cada persona y el tipo de reparto; los porcentajes y las proporciones no se guardan, se sacan
 * de los importes al reabrir (`valoresGuardados`). Quien queda sin valor no participa.
 *
 * Los participantes van siempre en el orden de la app (`enOrden`): en porcentaje y proporciones, el último se lleva la
 * diferencia del redondeo; en partes iguales, los céntimos que sobran van a los primeros.
 */
import { round2 } from "./groupBalances";
import { equalSplit } from "./groupSplit";

/** Como lo guarda la app en `split_type`. */
export const MODOS_DE_REPARTO = ["equal", "exact", "percentage", "shares"] as const;
export type ModoDeReparto = (typeof MODOS_DE_REPARTO)[number];
export const esModoDeReparto = (v: unknown): v is ModoDeReparto => (MODOS_DE_REPARTO as readonly unknown[]).includes(v);

/** Lo escrito para cada persona, por su clave: importe, porcentaje o número de partes. */
export type Valores = Readonly<Record<string, string>>;
export interface Parte {
  member: string;
  amount: number;
}

/** `GroupSplitCalculator.balanceTolerance`: solo el ruido de la coma flotante. */
const CUADRA = 0.005;

/** Un número escrito a mano: coma o punto decimal; con los dos, la coma son miles. Vacío, `null`; ilegible, `NaN`. */
export function numeroEscrito(texto: string | undefined): number | null {
  const s = (texto ?? "").trim();
  if (!s) return null;
  const limpio = s.includes(",") && s.includes(".") ? s.replaceAll(",", "") : s.replace(",", ".");
  return /^\d+(\.\d*)?$|^\.\d+$/.test(limpio) ? Number(limpio) : Number.NaN;
}

/** Quienes participan: en partes iguales, los marcados; en los demás, quienes tienen valor. */
export function quienesParticipan(modo: ModoDeReparto, marcados: readonly string[], valores: Valores): string[] {
  return modo === "equal" ? [...marcados] : marcados.filter((k) => numeroEscrito(valores[k]) !== null);
}

/** `GroupSplitCalculator.calculate`: la parte de cada uno, o `null` si no cuadra. `claves`, en el orden de la app. */
export function repartir(modo: ModoDeReparto, total: number, claves: readonly string[], valores: Valores): Parte[] | null {
  if (!(total > 0) || claves.length === 0) return null;
  if (modo === "equal") return equalSplit(total, claves);
  const v = claves.map((k) => numeroEscrito(valores[k]) ?? 0);
  if (v.some((x) => !Number.isFinite(x) || x < 0)) return null;
  // Entre uno solo no hay nada que repartir.
  if (claves.length === 1) return [{ member: claves[0]!, amount: round2(total) }];
  const suma = v.reduce((a, b) => a + b, 0);
  if (modo === "exact") return Math.abs(suma - total) < CUADRA ? claves.map((member, i) => ({ member, amount: round2(v[i]!) })) : null;
  if (modo === "percentage" ? Math.abs(suma - 100) >= CUADRA : v.some((x) => x <= 0)) return null;
  const partes = claves.map((member, i) => ({ member, amount: round2((total * v[i]!) / (modo === "percentage" ? 100 : suma)) }));
  const ultimo = partes[partes.length - 1]!;
  ultimo.amount = round2(ultimo.amount + round2(total - partes.reduce((a, p) => a + p.amount, 0)));
  // Con muchos participantes y muy poco dinero, el redondeo puede dejar al último en negativo: eso no es un reparto.
  return ultimo.amount < 0 ? null : partes;
}

/** Lo que falta por asignar (negativo: sobra), en dinero o en porcentaje. `null`: en este modo siempre cuadra. */
export function loQueFalta(modo: ModoDeReparto, total: number, claves: readonly string[], valores: Valores): number | null {
  if (modo === "equal" || modo === "shares") return null;
  const suma = claves.reduce((a, k) => a + (numeroEscrito(valores[k]) || 0), 0);
  const falta = round2((modo === "exact" ? total : 100) - suma);
  return Math.abs(falta) < CUADRA ? 0 : falta;
}

const porcentaje = (n: number) => (Number.isInteger(n) ? String(n) : n.toFixed(1));

/** `GroupSplitPlaceholderLogic`: la pista de un campo vacío. El primero vacío enseña lo que falta. */
export function pistaDe(modo: ModoDeReparto, clave: string, claves: readonly string[], valores: Valores, total: number): string {
  if (modo === "equal") return "";
  if (modo === "shares") return "1";
  const suma = claves.reduce((a, k) => a + (numeroEscrito(valores[k]) || 0), 0);
  const falta = (modo === "exact" ? total : 100) - suma;
  const primero = claves.find((k) => numeroEscrito(valores[k]) === null);
  if (primero !== clave || !(suma > 0) || !(falta > 0)) return "0";
  return modo === "exact" ? falta.toFixed(2) : porcentaje(round2(falta));
}

/** El importe de cada uno con lo que hay escrito, aunque no cuadre (`GroupSplitConversion.effectiveAmounts`). */
export function importesDe(modo: ModoDeReparto, total: number, claves: readonly string[], valores: Valores): Parte[] {
  const v = claves.map((k) => Math.max(0, numeroEscrito(valores[k]) || 0));
  const suma = v.reduce((a, b) => a + b, 0);
  return claves.map((member, i) => ({
    member,
    amount: !(total > 0) ? 0 : modo === "equal" ? total / claves.length : modo === "exact" ? v[i]! : modo === "percentage" ? (total * v[i]!) / 100 : suma > 0 ? (total * v[i]!) / suma : 0,
  }));
}

/** El resto del redondeo es de quien pagó, si participa; si no, del primero (`remainderTargetID`). */
function conResto(claves: readonly string[], redondos: number[], meta: number, minimo: number, paga: string): number[] {
  const resto = round2(meta - redondos.reduce((a, b) => a + b, 0));
  if (Math.abs(resto) < minimo) return redondos;
  const i = Math.max(0, claves.indexOf(paga));
  return redondos.map((v, j) => (j === i ? round2(v + resto) : v));
}

function comoPorcentajes(partes: readonly Parte[], total: number, paga: string): Record<string, string> {
  const claves = partes.map((p) => p.member);
  const r = conResto(claves, partes.map((p) => Math.round(((p.amount * 100) / total) * 10) / 10), 100, 0.05, paga);
  return Object.fromEntries(claves.map((k, i) => [k, porcentaje(r[i]!)]));
}

/** `GroupSplitConversion.deriveCounts`: 60/40 → 3 y 2; 33.33/33.33/33.34 → 1, 1 y 1. */
function comoProporciones(partes: readonly Parte[]): Record<string, string> {
  const positivos = partes.map((p) => p.amount).filter((x) => x > 0);
  if (positivos.length === 0) return Object.fromEntries(partes.map((p) => [p.member, "1"]));
  const menor = Math.min(...positivos);
  const razones = partes.map((p) => Math.max(0, p.amount) / menor);
  let elegidas = razones;
  for (let d = 1; d <= 12; d++) {
    const x = razones.map((r) => r * d);
    if (x.every((y) => Math.abs(y - Math.round(y)) < 0.05)) {
      elegidas = x;
      break;
    }
  }
  return Object.fromEntries(partes.map((p, i) => [p.member, String(Math.max(1, Math.round(elegidas[i]!)))]));
}

/** Los importes de cada uno, escritos en otro modo. */
function escribir(modo: ModoDeReparto, partes: readonly Parte[], total: number, paga: string): Record<string, string> {
  if (modo === "equal" || !(total > 0) || partes.length === 0) return {};
  if (modo === "percentage") return comoPorcentajes(partes, total, paga);
  if (modo === "shares") return comoProporciones(partes);
  const claves = partes.map((p) => p.member);
  const r = conResto(claves, partes.map((p) => round2(p.amount)), total, 0.01, paga);
  return Object.fromEntries(claves.map((k, i) => [k, r[i]!.toFixed(2)]));
}

/**
 * Cambiar de modo sin perder lo repartido (`convertSplitValues`): 60 % y 40 % de 100 pasan a 60 y 40, y a 3 y 2 partes. Sin
 * importe todavía, los porcentajes y las proporciones se convierten entre sí; los montos se quedan por escribir.
 */
export function cambiarDeModo(de: ModoDeReparto, a: ModoDeReparto, total: number, claves: readonly string[], valores: Valores, paga: string): Record<string, string> {
  if (de === a) return { ...valores };
  const hay = total > 0;
  if (claves.length === 0 || (!hay && (de === "exact" || a === "exact"))) return {};
  const base = hay ? total : 100;
  return escribir(a, importesDe(de, base, claves, valores), base, paga);
}

/** Lo que se enseña al reabrir un gasto guardado: sus importes, como porcentajes o como proporciones. */
export function valoresGuardados(modo: ModoDeReparto, partes: readonly Parte[], total: number, paga: string): Record<string, string> {
  return escribir(modo, partes, total, paga);
}
