/**
 * Una nube de prueba que guarda de verdad, con los pagos y las metas de los ejemplos de YAL-851. Hoy es el 15 de enero de 2027
 * en Lima. Las funciones `web_*` hacen aquí lo justo para ver qué queda; lo que hacen las de verdad está en `sql/correr.sh`.
 */
import type { Env } from "../../src/worker/env";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";

export type Fila = Record<string, any>;
export const AHORA = Date.parse("2027-01-15T17:00:00.000Z");
const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;

export const BCP = id("a", 1);
export const AHORROS = id("a", 2);
export const WISE = id("a", 3);
export const CAT = { casa: id("b", 1), ingresos: id("b", 2) };
export const SUB = { servicios: id("c", 1), viajes: id("c", 2), sueldo: id("c", 3) };
export const HOGAR = id("f", 1);
/** Luz venció el 12 y espera en la Bandeja; el gimnasio toca el 18; Netflix se pagó el 5; el seguro es de una vez. */
export const PAGO = { luz: id("9", 1), gimnasio: id("9", 2), netflix: id("9", 3), seguro: id("9", 4), clases: id("9", 5), incompleto: id("9", 6), grupo: id("9", 7), sueldo: id("9", 8) };
export const BORRADOR = { luz: id("7", 1) };
export const TX = { sueldo: id("d", 1), netflix: id("d", 2), luzSuelta: id("d", 3), ahorro: id("d", 4), traspasoSale: id("d", 5), traspasoEntra: id("d", 6), deGrupo: id("d", 7), abono: id("d", 8), nov: id("d", 9) };
export const META = { viaje: id("8", 1), auto: id("8", 2) };
export const PRESUPUESTO = id("6", 1);

export const lima = (dia: string) => `${dia}T05:00:00.000Z`;
const mediodia = (dia: string) => `${dia}T17:00:00.000Z`;

export const registro = (sync_id: string, dia: string, amount: number, note: string | null, over: object = {}): Fila => ({
  sync_id, date: mediodia(dia), local_day: dia, amount, currency_code: "PEN", note, category_ref: null, subcategory_ref: null, account_ref: BCP, tag_refs: [],
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", exchange_rate: 1, is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null,
  balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_group_zone_id: null, split_lines_raw: null, split_type: null,
  split_total_amount: null, split_my_value: null, split_divisor: null, installment_count: null, installment_annual_rate: null, installment_first_due_date: null,
  installment_prepaid_count: null, meta_ref: null, created_at: mediodia(dia), ...over,
});

export const pago = (sync_id: string, name: string, amount: number, dia: string, over: object = {}): Fila => ({
  sync_id, name, note: null, amount, currency_code: "PEN", is_variable_amount: false, transaction_type: "expense", account_ref: BCP, subcategory_ref: SUB.servicios, tag_refs: [],
  payment_category: "recurring", is_recurring: true, is_active: true, recurrence_type: "monthly", recurrence_interval: 1, next_due_date: lima(dia), day_of_month: Number(dia.slice(8)),
  selected_weekdays: null, yearly_month: null, yearly_day: null, end_date: null, last_paid_date: null, skipped_dates_raw: [], group_zone_id: null, sale_person_zone_id: null,
  loan_principal: null, sale_total: null, notify_on_due_date: true, notify_days_before: 0, created_at: mediodia("2026-09-01"), split_type: null, split_total_amount: null,
  split_participant_ids_raw: null, split_values_raw: null, need_override: null, ...over,
});

export const borrador = (sync_id: string, pagoId: string, dia: string, note: string, amount: number, over: object = {}): Fila => ({
  sync_id, note, amount, date: lima(dia), account_ref: BCP, subcategory_ref: SUB.servicios, tag_refs: [], source_type_raw: "scheduledPayment", source_scheduled_payment_ref: pagoId,
  status_raw: "pending", evidence: null, needs_user_input: [], cached_currency_code: null, cached_account_name: null, cached_subcategory_name: null, cached_subcategory_icon: null,
  cached_category_color_hex: null, approved_transaction_ref: null, join_record_raw: null, split_group_zone_id: null, split_expense_id: null, split_settlement_id: null,
  created_at: lima(dia), ...over,
});

export const meta = (sync_id: string, name: string, target_amount: number, over: object = {}): Fila => ({
  sync_id, name, target_amount, target_date: null, monthly_amount: 0, currency_code: "PEN", account_ids_raw: AHORROS.toUpperCase(), initial_allocations_raw: "", movements_raw: "",
  color_hex: "#0E9F8A", icon_name: "target", sort_order: 0, is_archived: false, created_at: mediodia("2026-10-01"), ...over,
});

export function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.readerTables.add("savings_goals");
  sb.readerTables.add("inbox_draft_links");
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  const cuenta = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, annual_yield_rate: null, term_deposit_maturity: null, ...over });
  sb.seed("accounts", ana, [cuenta(BCP, "BCP"), cuenta(AHORROS, "Ahorros"), cuenta(WISE, "Wise", { currency_code: "USD" })]);
  const categoria = (sync_id: string, name: string, is_income = false) => ({ sync_id, name, is_income, is_visible: true, sort_order: 1, icon_name: null, color_hex: null });
  sb.seed("categories", ana, [categoria(CAT.casa, "Casa"), categoria(CAT.ingresos, "Ingresos", true)]);
  const sub = (sync_id: string, name: string, category_ref: string) => ({ sync_id, name, category_ref, nature_raw_value: "esencial", is_visible: true, sort_order: 1, is_system: false, is_default_seed: true, icon_name: null });
  sb.seed("subcategories", ana, [sub(SUB.servicios, "Servicios", CAT.casa), sub(SUB.viajes, "Viajes", CAT.casa), sub(SUB.sueldo, "Sueldo", CAT.ingresos)]);
  sb.seed("tags", ana, [{ sync_id: HOGAR, name: "hogar" }]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-14", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2027-01-14T06:00:00Z" }]);
  sb.seed("scheduled_payments", ana, [
    pago(PAGO.luz, "Luz del Sur", 120, "2027-01-12", { tag_refs: [HOGAR], last_paid_date: mediodia("2026-12-12") }),
    pago(PAGO.gimnasio, "Gimnasio", 99, "2027-01-18", { last_paid_date: mediodia("2026-12-18") }),
    pago(PAGO.netflix, "Netflix", 44.9, "2027-02-05", { payment_category: "subscription", last_paid_date: mediodia("2027-01-05") }),
    pago(PAGO.seguro, "Seguro del auto", 850, "2027-01-20", { is_recurring: false }),
    pago(PAGO.incompleto, "Agua", 60, "2027-01-25", { subcategory_ref: null, created_at: mediodia("2027-01-02") }),
    pago(PAGO.sueldo, "Sueldo", 3000, "2027-01-30", { transaction_type: "income", subcategory_ref: SUB.sueldo, created_at: mediodia("2027-01-02") }),
    pago(PAGO.grupo, "Internet de la casa", 100, "2027-01-28", { group_zone_id: "SplitGroup-casa", created_at: mediodia("2027-01-02") }),
  ]);
  sb.seed("inbox_drafts", ana, [borrador(BORRADOR.luz, PAGO.luz, "2027-01-12", "Luz del Sur", -120, { tag_refs: [HOGAR] })]);
  const servicios = { category_ref: CAT.casa, subcategory_ref: SUB.servicios };
  sb.seed("tx_items", ana, [
    registro(TX.sueldo, "2027-01-02", 4000, "Sueldo", { category_ref: CAT.ingresos, subcategory_ref: SUB.sueldo }),
    registro(TX.netflix, "2027-01-05", -44.9, "Netflix", { ...servicios, scheduled_payment_ref: PAGO.netflix }),
    registro(TX.luzSuelta, "2027-01-13", -118.5, "luz del sur s.a.a.", servicios),
    registro(TX.deGrupo, "2027-01-13", -120, "Luz de la casa", { ...servicios, split_expense_id: "G-1", split_group_zone_id: "SplitGroup-casa" }),
    registro(TX.traspasoSale, "2027-01-10", -500, "Transferencia a Ahorros", { balance_adjustment_type: "transfer", transfer_pair_id: "EEEEEEEE-0000-4000-8000-000000000001" }),
    registro(TX.traspasoEntra, "2027-01-10", 500, "Transferencia de BCP", { account_ref: AHORROS, balance_adjustment_type: "transfer", transfer_pair_id: "EEEEEEEE-0000-4000-8000-000000000001" }),
    registro(TX.ahorro, "2026-09-10", 2500, "Saldo inicial", { account_ref: AHORROS, balance_adjustment_type: "initial_balance" }),
  ]);
  // «Viaje» lleva S/ 2,000 de los 3,000 que hay en Ahorros.
  sb.seed("savings_goals", ana, [meta(META.viaje, "Viaje", 5000, { initial_allocations_raw: JSON.stringify({ [AHORROS.toUpperCase()]: 200_000 }) })]);
  sb.seed("budgets", ana, [{ sync_id: PRESUPUESTO, name: "Casa", currency_code: "PEN", limit_amount: 1000, period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], category_id: null, is_active: true, is_favorite: false, favorite_order: 0, include_shared_expenses: true, alert_enabled: false, created_at: mediodia("2026-10-01") }]);
}

export interface Nube extends Montaje {
  tabla: (t: string) => Fila[];
  /** Una fila viva o borrada, por su id. */
  fila: (t: string, id: string) => Fila;
  vivas: (t: string) => Fila[];
  /** Lo que contesta una función a partir de ahora; `null`: lo de siempre. */
  forzar: (fn: string, r: ((args: Fila) => Response | undefined) | null) => void;
  leer: (ruta: string) => Promise<any>;
  pedir: (ruta: string, body: object) => Promise<readonly [number, Fila]>;
}

export const FALLO = () => Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 });

export async function abrir(o: { sin9_12?: boolean; ahoraMs?: number; env?: Partial<Env>; sembrarMas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Nube> {
  let sb!: FakeSupabase;
  let dueno = "";
  const forzadas = new Map<string, (args: Fila) => Response | undefined>();
  const tabla = (t: string) => (sb.tables.get(t) ?? sb.tables.set(t, []).get(t)!) as Fila[];
  const fila = (t: string, x: string) => tabla(t).find((r) => r.sync_id === x)!;
  /** La vista `inbox_draft_links` de web9_01. */
  const lazos = () =>
    sb.tables.set(
      "inbox_draft_links",
      tabla("inbox_drafts").filter((d) => !d.deleted).map((d) => ({
        sync_id: d.sync_id, user_id: d.user_id, deleted: false, status_raw: d.status_raw, source_type_raw: d.source_type_raw, payment_ref: d.source_scheduled_payment_ref,
        approved_ref: d.approved_transaction_ref, joined: !!d.join_record_raw, join_info: d.join_record_raw ? JSON.parse(d.join_record_raw) : null, notice_currency: null,
      })),
    );
  const poner = (t: string, x: string, campos: Fila) => {
    let r = fila(t, x);
    if (!r) tabla(t).push((r = { sync_id: x, user_id: dueno, deleted: false }));
    for (const [k, v] of Object.entries(campos)) r[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) && !k.startsWith("confidence") ? Number(v) : v;
  };
  /** `web_inbox_move_payment`: con el pago vivo hay que decir cómo se leyó. */
  const mover = (draft: Fila, p: Fila | null): Response | null => {
    const ref = draft.source_scheduled_payment_ref;
    const pag = ref ? fila("scheduled_payments", ref) : null;
    if (!pag || pag.deleted) return null;
    if (!p || p.id !== ref || !p.expect || !p.set) return Response.json({ code: "P0001", message: "yala_bad_request" }, { status: 400 });
    const mismo = (a: unknown, b: unknown) => (a ?? null) === (b ?? null) || Date.parse(String(a)) === Date.parse(String(b));
    if (!mismo(p.expect.next_due_date, pag.next_due_date) || !mismo(p.expect.last_paid_date, pag.last_paid_date) || p.expect.is_active !== pag.is_active || JSON.stringify(p.expect.skipped_dates_raw ?? []) !== JSON.stringify(pag.skipped_dates_raw ?? [])) return FALLO();
    poner("scheduled_payments", ref, p.set);
    return null;
  };
  const ok = (x: object = {}) => Response.json({ op: "upsert", noop: false, ...x });
  const m = await montar({
    ahoraMs: o.ahoraMs ?? AHORA,
    env: o.env,
    sembrar: (s, ana) => {
      sb = s;
      dueno = ana.id;
      sembrar(s, ana);
      o.sembrarMas?.(s, ana);
      lazos();
    },
    responder: (l) => {
      const { fn } = l;
      const a = l.args as Fila;
      const forzada = forzadas.get(fn)?.(a);
      if (forzada) return forzada;
      const hecho = ((): Response | undefined => {
        switch (fn) {
          case "web_upsert_tx_item":
            poner("tx_items", a.p_sync_id, plano(a.p_fields));
            return ok();
          case "web_delete_tx_item":
            fila("tx_items", a.p_sync_id).deleted = true;
            return ok({ deleted: 1 });
          case "web_upsert_scheduled_payment":
            poner("scheduled_payments", a.p_sync_id, plano(a.p_fields));
            return ok();
          case "web_upsert_savings_goal":
            poner("savings_goals", a.p_sync_id, plano(a.p_fields));
            return ok();
          case "web_upsert_account":
            poner("accounts", a.p_sync_id, plano(a.p_fields));
            return ok();
          case "web_approve_linked_draft": {
            const d = fila("inbox_drafts", a.p_draft_id);
            const mal = mover(d, a.p_payment);
            if (mal) return mal;
            poner("tx_items", a.p_tx_id, plano(a.p_tx_fields));
            Object.assign(d, a.p_cols, { status_raw: "approved", approved_transaction_ref: a.p_tx_id });
            return ok();
          }
          case "web_discard_linked_draft": {
            const d = fila("inbox_drafts", a.p_sync_id);
            const mal = mover(d, a.p_payment);
            if (mal) return mal;
            d.status_raw = "rejected";
            return ok();
          }
          case "web_return_draft": {
            const d = fila("inbox_drafts", a.p_sync_id);
            if (d.approved_transaction_ref && !fila("tx_items", d.approved_transaction_ref).deleted) return FALLO();
            const mal = mover(d, a.p_payment);
            if (mal) return mal;
            Object.assign(d, { status_raw: "pending", needs_user_input: a.p_needs });
            return ok();
          }
          case "web_new_payment_draft":
            if (o.sin9_12) return Response.json({ code: "PGRST202" }, { status: 404 });
            if (tabla("inbox_drafts").some((d) => !d.deleted && d.status_raw === "pending" && d.source_scheduled_payment_ref === a.p_payment_id)) return ok({ noop: true, reason: "exists" });
            poner("inbox_drafts", a.p_sync_id, { ...borrador(a.p_sync_id, a.p_payment_id, "2027-01-01", "", 0), ...a.p_cols });
            return ok();
          default:
            return undefined;
        }
      })();
      lazos();
      return hecho;
    },
  });
  return {
    ...m, tabla, fila,
    vivas: (t) => tabla(t).filter((r) => !r.deleted),
    forzar: (fn, r) => (r ? forzadas.set(fn, r) : forzadas.delete(fn)),
    leer: async (ruta) => (await m.browser.request(ruta)).json(),
    pedir: async (ruta, body) => {
      const r = await post(m.browser, ruta, body);
      return [r.status, (await r.json()) as Fila] as const;
    },
  };
}
