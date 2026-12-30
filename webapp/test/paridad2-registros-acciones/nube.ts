/**
 * La nube de YAL-849 (`../paridad2-registros/nube.ts`) más lo de YAL-850: las funciones de web9_10 que lee la web y los pagos
 * planificados. Guarda de verdad, para mirar lo que queda. Lo que hacen las de verdad está en `sql/correr.sh`.
 */
import type { Env } from "../../src/worker/env";
import type { GroupsWriterBinding } from "../../src/worker/groupsWrite";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post, type Llamada, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { AHORA, BCP, CAT, EFECTIVO, GRUPOS, sembrar, SUB, VIAJE } from "../paridad2-registros/datos";
import { nube as base } from "../paridad2-registros/nube";

export type Fila = Record<string, any>;
const id = (n: number) => `dddddddd-0000-4000-9000-${String(n).padStart(12, "0")}`;
/** Pía pagó S/ 510 por mí; y el súper de S/ 100 que pagué entre dos. */
export const G = { pia: id(1), super: id(2), superPrestamo: id(3), netflix: id(4), semanal: id(5) };
export const PAGO = { netflix: "99999999-0000-4000-8000-000000000001", luz: "99999999-0000-4000-8000-000000000002" };
export const SUB_TRANS = { sale: "cccccccc-0000-4000-8000-000000000008", entra: "cccccccc-0000-4000-8000-000000000009" };

function sembrarAcciones(sb: FakeSupabase, ana: TestUser): void {
  sembrar(sb, ana);
  const sub = (sync_id: string, category_ref: string) => ({ sync_id, name: "Transferencia entre cuentas", category_ref, nature_raw_value: "sin_clasificacion", is_visible: true, sort_order: 9, is_system: true, is_default_seed: true, icon_name: null });
  sb.seed("subcategories", ana, [sub(SUB_TRANS.sale, CAT.otros), sub(SUB_TRANS.entra, CAT.ingresos)]);
  const r = (sync_id: string, amount: number, note: string, over: object) => ({
    sync_id, date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14", amount, currency_code: "PEN", note, category_ref: CAT.otros, subcategory_ref: SUB.otros, account_ref: BCP, tag_refs: [],
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", exchange_rate: 1, is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null,
    transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_group_zone_id: null, split_lines_raw: null, split_type: null, split_total_amount: null, split_my_value: null, split_divisor: null,
    installment_count: null, installment_annual_rate: null, installment_first_due_date: null, installment_prepaid_count: null, meta_ref: null, created_at: "2027-01-14T17:00:00.000Z", ...over,
  });
  const deGrupo = (split_expense_id: string, split_total_amount: number) => ({ split_expense_id, split_group_zone_id: "SplitGroup-cusco", split_total_amount, split_type: "equal" });
  sb.seed("tx_items", ana, [
    r(G.pia, -510, "Recarga", { ...deGrupo("PIA-1", 510), account_ref: GRUPOS, tag_refs: [VIAJE] }),
    r(G.super, -100, "Compras de la casa", deGrupo("SUPER-1", 100)),
    r(G.superPrestamo, 50, "Súper", { ...deGrupo("SUPER-1", 100), account_ref: GRUPOS, subcategory_ref: SUB.prestamo }),
    r(G.netflix, -44.9, "Netflix", { date: "2026-11-20T17:00:00.000Z", local_day: "2026-11-20", tag_refs: [VIAJE], need_override: "prioritaria" }),
    r(G.semanal, -30, "Clases", {}),
  ]);
  const pago = (sync_id: string, name: string, amount: number, over: object = {}) => ({
    sync_id, name, note: null, amount, currency_code: "PEN", is_variable_amount: false, transaction_type: "expense", account_ref: BCP, subcategory_ref: SUB.otros, tag_refs: [], payment_category: "recurring",
    is_recurring: true, is_active: true, recurrence_type: "monthly", recurrence_interval: 1, next_due_date: "2027-01-16T05:00:00.000Z", day_of_month: 16, selected_weekdays: null, yearly_month: null, yearly_day: null,
    end_date: null, last_paid_date: "2026-12-16T17:00:00.000Z", skipped_dates_raw: [], group_zone_id: null, sale_person_zone_id: null, created_at: "2026-01-01T17:00:00.000Z", ...over,
  });
  sb.seed("scheduled_payments", ana, [pago(PAGO.luz, "Luz del Sur", 120)]);
}

export interface Nube extends Montaje {
  tabla: (t: string) => Fila[];
  fila: (id: string) => Fila;
  /** Las patas y entradas vivas de un gasto de grupo, por su importe. */
  familia: (gasto: string) => Fila[];
  pago: (id: string) => Fila;
  /** Lo que contesta una función a partir de ahora; `null`: lo de siempre. */
  forzar: (fn: string, r: (() => Response) | null) => void;
}

export async function abrir(o: { sin9_10?: boolean; puente?: boolean; gateway?: GroupsWriterBinding; env?: Partial<Env>; sembrarMas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Nube> {
  let sb!: FakeSupabase;
  let siempre: ((l: Llamada) => Response | undefined) | undefined;
  const forzadas = new Map<string, () => Response>();
  const tabla = (t: string) => ((sb as unknown as { tables: Map<string, Fila[]> }).tables.get(t) ?? []) as Fila[];
  let reloj = 5000;
  const marca = (raw: unknown) => {
    const x = JSON.parse(String(raw ?? "null")) as { of?: string; l?: { i: string }[] } | null;
    return { of: x?.of?.toUpperCase(), lineas: x?.l?.map((l) => l.i) ?? [], kind: x?.l ? "recipe" : x?.of ? "leg" : null };
  };
  const familia = (gasto: string) => {
    const vivas = tabla("tx_items").filter((t) => t.deleted !== true);
    const patas = vivas.filter((t) => t.split_expense_id === gasto);
    const ids = new Set(patas.flatMap((t) => [marca(t.split_lines_raw).of, t.transfer_pair_id, ...marca(t.split_lines_raw).lineas]).filter(Boolean));
    return [...patas, ...vivas.filter((t) => !t.split_expense_id && marca(t.split_lines_raw).of && ids.has(marca(t.split_lines_raw).of))].sort((a, b) => a.amount - b.amount);
  };
  const aplicar = (t: Fila, campos: unknown) => {
    for (const [k, v] of Object.entries(plano(campos))) t[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v;
    t.server_seq = reloj++;
  };
  const m = await montar({
    ahoraMs: AHORA,
    env: { ...(o.gateway ? { GATEWAY_GROUPS_WRITER: o.gateway } : {}), ...o.env },
    sembrar: (s, ana) => {
      sb = s;
      sembrarAcciones(s, ana);
      o.sembrarMas?.(s, ana);
      siempre = base(s);
    },
    responder: (l) => {
      const { fn, args } = l as { fn: string; args: Fila };
      const forzada = forzadas.get(fn);
      if (forzada) return forzada();
      if (o.sin9_10 && /share_lines$/.test(fn)) return Response.json({ code: "PGRST202" }, { status: 404 });
      if (fn === "web_share_lines") {
        const tx = tabla("tx_items").find((t) => t.sync_id === args.p_id && t.deleted !== true);
        if (!tx) return Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 });
        const rows = familia(tx.split_expense_id).map((t) => ({
          ...t, id: t.sync_id, seq: (t.server_seq ??= reloj++), leg: !!t.split_expense_id, type: t.balance_adjustment_type, pair: t.transfer_pair_id, lines: t.split_lines_raw,
          kind: marca(t.split_lines_raw).kind, zone: t.split_group_zone_id, system: tabla("accounts").find((a) => a.sync_id === t.account_ref)?.is_system_account ?? null,
        }));
        return Response.json({ expense: tx.split_expense_id, bridge: o.puente !== false, rows });
      }
      if (fn === "web_set_share_lines") {
        for (const w of args.p_writes as Fila[]) {
          let t = tabla("tx_items").find((x) => x.sync_id === w.id);
          if (w.seq === null) tabla("tx_items").push((t = { sync_id: w.id, user_id: tabla("tx_items")[0]!.user_id, deleted: false }));
          else if (!t || t.server_seq !== w.seq) return Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 });
          aplicar(t, w.fields);
        }
        for (const d of args.p_deletes as Fila[]) tabla("tx_items").find((x) => x.sync_id === d.id)!.deleted = true;
        return Response.json({ op: "upsert", noop: false });
      }
      if (fn === "web_upsert_scheduled_payment") {
        let t = tabla("scheduled_payments").find((x) => x.sync_id === args.p_sync_id);
        if (!t) tabla("scheduled_payments").push((t = { sync_id: args.p_sync_id, user_id: tabla("tx_items")[0]!.user_id, deleted: false }));
        aplicar(t, args.p_fields);
        return Response.json({ op: "upsert", noop: false });
      }
      if (fn === "web_delete_scheduled_payment") {
        tabla("scheduled_payments").find((x) => x.sync_id === args.p_sync_id)!.deleted = true;
        return Response.json({ op: "tombstone", noop: false });
      }
      return siempre?.(l);
    },
  });
  return {
    ...m, tabla, familia,
    fila: (x) => tabla("tx_items").find((t) => t.sync_id === x)!,
    pago: (x) => tabla("scheduled_payments").find((t) => t.sync_id === x)!,
    forzar: (fn, r) => (r ? forzadas.set(fn, r) : forzadas.delete(fn)),
  };
}

export const pedir = async (m: Montaje, ruta: string, body: object): Promise<readonly [number, Fila]> => {
  const r = await post(m.browser, ruta, body);
  return [r.status, (await r.json()) as Fila];
};
export { AHORA, BCP, CAT, EFECTIVO, GRUPOS, SUB, VIAJE };
