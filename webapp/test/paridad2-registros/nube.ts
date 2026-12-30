/**
 * Una nube que guarda de verdad: las funciones de web6_01 y web9_09 que tocan registros, sobre las tablas de `FakeSupabase`,
 * para mirar lo que queda y no solo lo que se manda. Lo que hacen las de verdad está en `sql/correr.sh`.
 */
import type { FakeSupabase } from "../fakes";
import { plano, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

type Fila = Record<string, unknown>;
const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });

export function nube(sb: FakeSupabase, sin9_09 = false): (l: Llamada) => Response | undefined {
  let reloj = 1000;
  const tabla = (t: string) => (sb as unknown as { tables: Map<string, Fila[]> }).tables.get(t) ?? [];
  const vivas = () => tabla("tx_items").filter((t) => t.deleted !== true);
  const seq = (t: Fila) => (t.server_seq ??= reloj++) as number;
  const par = (t: Fila) => (t.balance_adjustment_type === "transfer" ? String(t.transfer_pair_id ?? "").trim().toUpperCase() || null : null);
  const lineas = (t: Fila) => {
    const o = JSON.parse(String(t.split_lines_raw ?? "null")) as { of?: unknown; l?: unknown[] } | null;
    return Array.isArray(o?.l) ? "recipe" : typeof o?.of === "string" ? "leg" : null;
  };
  const clase = (t: Fila) => {
    if (lineas(t) === "leg" || t.split_settlement_id) return "locked";
    if (!t.split_expense_id) return t.split_group_zone_id ? "locked" : "own";
    const cuenta = tabla("accounts").find((a) => a.sync_id === t.account_ref);
    if (!cuenta || t.balance_adjustment_type) return "locked";
    if (cuenta.is_system_account !== true) return "paid";
    return tabla("subcategories").find((s) => s.sync_id === t.subcategory_ref)?.is_system === true ? "locked" : "share";
  };
  const conParejas = (ids: string[]) => {
    const pares = new Set(vivas().filter((t) => ids.includes(String(t.sync_id)) && par(t)).map(par));
    return vivas().filter((t) => ids.includes(String(t.sync_id)) || (par(t) && pares.has(par(t))));
  };
  const aplicar = (t: Fila, campos: unknown) => {
    for (const [k, v] of Object.entries(plano(campos))) t[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v;
    t.server_seq = reloj++;
  };

  return ({ fn, args }) => {
    if (sin9_09 && /^web_(records_contents|edit_records|delete_records)$/.test(fn)) return Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });
    if (fn === "web_records_contents") {
      const ids = args.p_ids as string[];
      const rows = conParejas(ids).map((t) => ({
        ...Object.fromEntries(["date", "local_day", "amount", "amount_in_preferred_currency", "exchange_rate", "preferred_currency_code", "is_exchange_rate_provisional", "currency_code", "note", "category_ref", "subcategory_ref", "account_ref", "tag_refs", "need_override", "split_divisor", "split_my_value", "split_total_amount", "split_type"].map((k) => [k, t[k] ?? null])),
        id: t.sync_id, seq: seq(t), asked: ids.includes(String(t.sync_id)), type: t.balance_adjustment_type ?? null, pair: par(t), class: clase(t), recipe: lineas(t) === "recipe",
      }));
      return Response.json({ rows });
    }
    if (fn === "web_edit_records") {
      const edits = args.p_edits as { id: string; seq: number; fields: unknown }[];
      const hechas: Fila[] = [];
      for (const e of edits) {
        const t = vivas().find((x) => x.sync_id === e.id);
        const cambio = !t || seq(t) !== e.seq;
        if (cambio && args.p_undo !== true) return error(t ? "yala_conflict" : "yala_not_found");
        if (!cambio) hechas.push(t);
      }
      for (const t of hechas) aplicar(t, edits.find((e) => e.id === t.sync_id)!.fields);
      return Response.json({ op: "upsert", noop: false, changed: hechas.length, skipped: edits.length - hechas.length, rows: hechas.map((t) => ({ id: t.sync_id, seq: t.server_seq })) });
    }
    if (fn === "web_delete_records") {
      const filas = conParejas(args.p_ids as string[]);
      const mias = filas.filter((t) => clase(t) === "own");
      for (const t of mias) t.deleted = true;
      return Response.json({ op: "tombstone", noop: mias.length === 0, deleted: mias.length, group: filas.length - mias.length });
    }
    if (fn === "web_delete_tx_item") {
      const filas = conParejas([String(args.p_sync_id)]);
      if (filas.length === 0) return error("yala_not_found");
      for (const t of filas) t.deleted = true;
      return Response.json({ op: "tombstone", noop: false, deleted: filas.length });
    }
    if (fn === "web_upsert_tx_item") {
      const t = vivas().find((x) => x.sync_id === args.p_sync_id);
      if (t) aplicar(t, args.p_fields);
      return Response.json({ op: "upsert", sync_id: args.p_sync_id, noop: false, created: !t });
    }
    return undefined;
  };
}
