/**
 * Leer y cambiar registros por las funciones de web9_09 (YAL-849): cada fila llega con su versión (`seq`) y con lo que se
 * puede hacer con ella (`class`), y los cambios entran todos o ninguno. Lo usan editar varios (`escrituraVarios.ts`) y, de uno
 * en uno, las transferencias y los gastos de grupo (`escrituraMovimientos.ts`).
 */
import { empaquetar } from "./escrituraPersonal";
import type { PeticionDeEscritura, RespuestaDeEscritura } from "./rutasEscritura";

/** Una fila de `web_records_contents`: las columnas que la web puede cambiar, con su nombre en la nube. */
export interface FilaEditable {
  id: string;
  seq: number;
  /** Es una de las pedidas; `false`, la otra pata de una transferencia pedida. */
  asked: boolean;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  amount_in_preferred_currency: number | string | null;
  exchange_rate: number | string | null;
  preferred_currency_code: string | null;
  is_exchange_rate_provisional: boolean | null;
  currency_code: string | null;
  note: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  account_ref: string | null;
  tag_refs: string[] | null;
  need_override: string | null;
  split_divisor: number | string | null;
  split_my_value: number | string | null;
  split_total_amount: number | string | null;
  split_type: string | null;
  /** `balance_adjustment_type`. */
  type: string | null;
  pair: string | null;
  /** `own`, tuyo; `paid`, un gasto de grupo que pagaste tú; `share`, tu parte de uno que pagó otro; `locked`, lo manda el grupo. */
  class: "own" | "paid" | "share" | "locked";
  /** Tu parte está partida en líneas: su categoría sale de ellas. */
  recipe: boolean;
}

export type Fallo = Extract<RespuestaDeEscritura, { ok: false }>;
export type Plano = Record<string, unknown>;

export const VARIOS_MAX = 1000;

export async function leerFilas(p: PeticionDeEscritura, ids: readonly string[]): Promise<{ ok: true; filas: FilaEditable[] } | Fallo> {
  const r = await p.rpc("web_records_contents", { p_ids: ids });
  return r.ok ? { ok: true, filas: (r.value.rows ?? []) as FilaEditable[] } : r;
}

/** La otra pata de una transferencia. `null` si no está o hay más de una: a ciegas no se toca (`partnerSkipIfAmbiguous`). */
export function parejaDe(f: FilaEditable, filas: readonly FilaEditable[]): FilaEditable | null {
  if (!f.pair) return null;
  const otras = filas.filter((x) => x.pair === f.pair && x.id !== f.id);
  return otras.length === 1 ? otras[0]! : null;
}

/** Guarda los cambios en una sola operación. Con `deshacer`, lo que alguien cambió después se queda como está. */
export async function guardarFilas(
  p: PeticionDeEscritura,
  cambios: readonly { id: string; seq: number; plano: Plano }[],
  deshacer = false,
): Promise<{ ok: true; cambiados: number; saltados: number; versiones: Map<string, number> } | Fallo> {
  const edits: unknown[] = [];
  for (const { id, seq, plano } of cambios) {
    const e = empaquetar("tx_items", plano);
    if (!e.ok) return { ok: false, error: "invalid", campo: e.campo };
    edits.push({ id, seq, fields: e.campos });
  }
  const r = await p.rpc("web_edit_records", { p_edits: edits, p_undo: deshacer, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  const v = r.value as { changed?: number; skipped?: number; rows?: { id: string; seq: number }[] };
  return { ok: true, cambiados: v.changed ?? 0, saltados: v.skipped ?? 0, versiones: new Map((v.rows ?? []).map((x) => [x.id, x.seq])) };
}
