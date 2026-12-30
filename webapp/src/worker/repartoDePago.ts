/**
 * El reparto de un pago planificado que se comparte con un grupo (PAGO-24): las partes salen como en el gasto de la app
 * (`GroupSplitCalculator`) y se guardan como la app las lee (`SplitConfigCodec`). Lo usan el formulario y el servidor: lo que
 * enseña uno es lo que guarda el otro.
 */
import { equalSplit } from "../../../shared-core/src/logic/groupSplit";

export const TIPOS_DE_REPARTO = ["equal", "percentage", "exact", "shares"] as const;
export type TipoDeReparto = (typeof TIPOS_DE_REPARTO)[number];

export interface Reparto {
  tipo: TipoDeReparto;
  /** Las personas, en el orden en que la app reparte. */
  participantes: readonly string[];
  /** El %, el monto o las partes de cada una. Vacío en partes iguales. */
  valores: Readonly<Record<string, number>>;
}

const centimos = (x: number) => Math.round(Number((x * 100).toFixed(6)));

/** Los céntimos de cada persona, en el orden de `participantes`, o `null` si lo escrito no reparte el total. */
export function partesDeReparto(total: number, r: Reparto): { persona: string; centimos: number }[] | null {
  const n = r.participantes.length;
  if (!(total > 0) || n === 0) return null;
  // Entre uno, todo: sea cual sea el modo.
  if (n === 1) return [{ persona: r.participantes[0]!, centimos: centimos(total) }];
  if (r.tipo === "equal") return equalSplit(total, r.participantes)!.map((x) => ({ persona: x.member, centimos: centimos(x.amount) }));
  const valores = r.participantes.map((p) => r.valores[p] ?? 0);
  if (valores.some((v) => !Number.isFinite(v) || v < 0)) return null;
  const suma = valores.reduce((s, v) => s + v, 0);
  if (r.tipo === "exact") return valores.reduce((s, v) => s + centimos(v), 0) === centimos(total) ? r.participantes.map((persona, i) => ({ persona, centimos: centimos(valores[i]!) })) : null;
  if (r.tipo === "percentage" ? Math.abs(suma - 100) >= 0.005 : valores.some((v) => v <= 0)) return null;
  const de = r.tipo === "percentage" ? 100 : suma;
  const out = r.participantes.map((persona, i) => ({ persona, centimos: centimos((total * valores[i]!) / de) }));
  // El céntimo del redondeo, al último.
  out[n - 1]!.centimos += centimos(total) - out.reduce((s, x) => s + x.centimos, 0);
  return out;
}

/** `SplitConfigCodec.encodeParticipants`: los ids de la app, en orden y sin repetir. */
export const participantesRaw = (refs: readonly string[]): string => [...new Set(refs.map((x) => x.toUpperCase()))].sort().join(",");
/** `SplitConfigCodec.encodeValues`; nada en partes iguales. */
export const valoresRaw = (valores: readonly (readonly [string, number])[]): string | null =>
  valores.length ? valores.map(([ref, v]) => `${ref.toUpperCase()}:${v}`).sort().join(",") : null;

export const leerParticipantes = (raw: string | null): string[] => (raw ?? "").split(",").map((x) => x.trim()).filter(Boolean);

export function leerValores(raw: string | null): Map<string, number> {
  const out = new Map<string, number>();
  for (const par of (raw ?? "").split(",")) {
    const [ref, v, ...mas] = par.split(":").map((x) => x.trim());
    if (ref && v && mas.length === 0 && Number.isFinite(Number(v))) out.set(ref.toUpperCase(), Number(v));
  }
  return out;
}
