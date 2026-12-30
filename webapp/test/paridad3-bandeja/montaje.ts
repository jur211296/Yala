/** Los ejemplos de los cinco tickets de la Bandeja (YAL-877), con la nube falsa contestando como la base. */
import { C, D, HOY, S, T, TX, montar as montarBase, plano, type Fila, type Llamada, type Opts } from "../paridad2-bandeja/montaje";
import type { FakeSupabase } from "../fakes";

export { C, D, HOY, S, T, TX, plano, type Fila };
const u = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
export const V = { visa: u(5), vieja: u(6) };
/** Los pendientes de los ejemplos. */
export const E = { laptop: u(501), digitos: u(502), sinCuenta: u(503), archivada: u(504), sinFecha: u(505), pago: u(506), ia: u(507), borroso: u(508) };
export const P = { luz: u(601), alquiler: u(602), netflix: u(603), agua: u(604) };
/** Diez gastos que llegaron sin categoría. */
export const DIEZ = Array.from({ length: 10 }, (_, i) => u(520 + i));

export const borrador = (sync_id: string, o: Fila = {}): Fila => ({
  sync_id, status_raw: "pending", note: null, amount: null, date: `${HOY}T15:00:00.000Z`, created_at: `${HOY}T15:05:00.000Z`, needs_user_input: [], source_type_raw: "applePay",
  evidence: null, account_ref: C.bcp, subcategory_ref: null, tag_refs: null, cached_account_name: "BCP", cached_subcategory_name: null, cached_currency_code: "PEN",
  split_group_zone_id: null, origin_reason_key: null, origin_actor_name: null, origin_group_name: null, ...o,
});
const visa = { account_ref: V.visa, cached_account_name: "Visa Interbank" };

export function ejemplos(): Fila[] {
  const diez = ["Uber", "Inkafarma", "Tambo", "Listo", "Rappi", "Cineplanet", "Sodimac", "Primax", "Oxxo", "Tottus"];
  return [
    borrador(E.laptop, { ...visa, note: "Laptop Coolbox", amount: -3600, subcategory_ref: S.mercado, cached_subcategory_name: "Supermercado" }),
    borrador(E.digitos, { ...visa, note: "Plaza Vea", amount: -84.2, source_type_raw: "emailAlert", evidence: "Interbank: consumo de S/ 84.20 en PLAZA VEA con tu tarjeta ****4821", subcategory_ref: S.mercado, cached_subcategory_name: "Supermercado", tag_refs: [T.cusco, T.trabajo] }),
    borrador(E.sinCuenta, { account_ref: null, cached_account_name: null, note: "Wong", amount: -120, source_type_raw: "siri", needs_user_input: ["account", "subcategory"] }),
    borrador(E.archivada, { account_ref: V.vieja, cached_account_name: "Cuenta vieja", note: "Farmacia", amount: -30, subcategory_ref: S.mercado, cached_subcategory_name: "Supermercado", date: "2026-12-28T15:00:00.000Z" }),
    borrador(E.sinFecha, { note: "Café", amount: -14, date: null, needs_user_input: ["date"], subcategory_ref: S.restaurantes, cached_subcategory_name: "Restaurantes", source_type_raw: "voice", evidence: "un café de catorce soles", created_at: "2026-12-28T15:05:00.000Z" }),
    borrador(E.borroso, { note: "Bodega", amount: -21.5, source_type_raw: "receiptPhoto", needs_user_input: ["subcategory"], confidence_amount: 0.42, confidence_date: 0.95, confidence_subcategory: 0.9, date: "2026-12-28T15:00:00.000Z" }),
    ...DIEZ.map((id, i) => borrador(id, { note: diez[i], amount: -10 * (i + 1), needs_user_input: ["subcategory"], date: "2026-12-27T15:00:00.000Z", created_at: `2026-12-27T15:${String(i).padStart(2, "0")}:00.000Z` })),
  ];
}

const pago = (sync_id: string, name: string, dia: string, o: Fila = {}): Fila => ({
  sync_id, name, amount: 80, currency_code: "PEN", transaction_type: "expense", payment_category: "recurring", frequency: "monthly", interval_months: 1, start_date: "2026-01-05T17:00:00Z",
  end_date: null, next_due_date: `${dia}T17:00:00Z`, day_of_month: Number(dia.slice(8)), last_paid_date: null, is_active: true, is_auto_pay: false, account_ref: C.bcp, subcategory_ref: S.mercado, notes: null, skipped_dates_raw: null, ...o,
});
export const pagos = (): Fila[] => [
  pago(P.alquiler, "Alquiler", "2026-12-26", { amount: 1500 }), pago(P.luz, "Luz del Sur", HOY), pago(P.agua, "Sedapal", "2026-12-31", { amount: 45 }), pago(P.netflix, "Netflix", "2027-01-15", { amount: 44.9, created_at: "2026-12-20T17:00:00Z" }),
];

export interface Opciones extends Omit<Opts, "cambiar"> {
  borradores?: Fila[];
  pagos?: Fila[];
  registros?: Fila[];
  /** La nube no tiene `web9_01`: ni devolver ni eliminar. */
  sinDevolver?: boolean;
  cambiar?: (sb: FakeSupabase, tablas: (t: string) => Fila[]) => void;
}
const mal = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });

export async function montar(o: Opciones = {}) {
  let sb!: FakeSupabase;
  let dueña: Fila = {};
  const tabla = (t: string): Fila[] => (sb as unknown as { tables: Map<string, Fila[]> }).tables.get(t) ?? [];
  const poner = (t: string, id: string, cambios: Fila) => Object.assign(tabla(t).find((x) => x.sync_id === id) ?? {}, cambios);
  const estado = (id: string, de: string, a: string) => {
    const f = tabla("inbox_drafts").find((x) => x.sync_id === id);
    if (f?.status_raw !== de) return mal("yala_conflict");
    f.status_raw = a;
    poner("inbox_draft_links", id, { status_raw: a });
    return Response.json({ op: "upsert", noop: false });
  };
  const responder = (l: Llamada): Response | undefined => {
    const otra = o.responder?.(l);
    if (otra) return otra;
    const { fn, args } = l;
    const id = String(args.p_sync_id ?? args.p_draft_id ?? "");
    if (fn === "web_update_inbox_draft") poner("inbox_drafts", id, plano(args.p_fields));
    else if (fn === "web_edit_linked_draft") poner("inbox_drafts", id, args.p_cols);
    else if (fn === "web_approve_inbox_draft" || fn === "web_approve_linked_draft") {
      if (args.p_tx_id) tabla("tx_items").push({ ...dueña, sync_id: args.p_tx_id, ...plano(args.p_tx_fields) });
      return estado(id, "pending", "approved");
    }
    else if (fn === "web_discard_inbox_draft" || fn === "web_discard_linked_draft") return estado(id, "pending", "rejected");
    else if (fn === "web_return_draft") return estado(id, "rejected", "pending");
    else if (fn === "web_delete_draft") return estado(id, "rejected", "borrado");
    else if (fn === "web_upsert_account") poner("accounts", id, plano(args.p_fields));
    return undefined;
  };
  const w = await montarBase({
    ...o,
    responder,
    cambiar: (s) => {
      sb = s;
      const [bcp] = tabla("accounts");
      const cuenta = (sync_id: string, name: string, x: Fila) => tabla("accounts").push({ ...bcp, sync_id, name, account_number: null, credit_card_statement_day: null, credit_card_payment_day: null, ...x });
      cuenta(V.visa, "Visa Interbank", { type: "Tarjeta de crédito", credit_card_statement_day: 20, credit_card_payment_day: 5, color_hex: "#0E9F8A" });
      cuenta(V.vieja, "Cuenta vieja", { is_archived: true });
      bcp!.account_number = "••••1111";
      const dueño = tabla("inbox_drafts")[0]!;
      const suyos = (filas: Fila[]) => filas.map((f) => ({ ...dueño, ...f }));
      const bs = o.borradores ?? ejemplos();
      tabla("inbox_drafts").splice(0, Infinity, ...suyos(bs));
      const lazo = tabla("inbox_draft_links")[0]!;
      tabla("inbox_draft_links").splice(0, Infinity, ...bs.map((b) => ({ ...lazo, sync_id: b.sync_id, status_raw: b.status_raw, source_type_raw: b.source_type_raw, payment_ref: b.payment_ref ?? null })));
      if (o.sinDevolver) for (const v of ["inbox_draft_links", "inbox_draft_joins"]) sb.readerTables.delete(v);
      const { sync_id: _, ...suyas } = Object.fromEntries(Object.entries(dueño).filter(([k]) => !(k in borrador("x")))) as Fila;
      dueña = { user_id: suyas.user_id, deleted: false };
      sb.tables.set("scheduled_payments", (o.pagos ?? pagos()).map((x) => ({ ...dueña, ...x })) as never);
      sb.tables.set("tx_items", (o.registros ?? []).map((x) => ({ ...dueña, ...x })) as never);
      o.cambiar?.(sb, tabla);
    },
  });
  return { ...w, sb, tabla };
}
