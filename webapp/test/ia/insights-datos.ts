/**
 * Datos de ejemplo de los análisis con IA (parte 9): tres meses completos y medio enero de una cuenta en soles, con un
 * presupuesto que se queda corto (Supermercado), uno sin tocar (Alquiler), gastos sin presupuesto (Restaurantes, Café) y
 * cafés pequeños escritos de varias formas. Lo usan `insights.test.ts` y el arnés local de capturas.
 *
 * Hoy, con el reloj de `world()` (1 800 000 000 s), es el 15 de enero de 2027 en Lima.
 */
import type { World } from "../fakes";

export const IDS = {
  bcp: "11111111-1111-4111-8111-111111111111",
  comida: "22222222-2222-4222-8222-222222222221",
  transporte: "22222222-2222-4222-8222-222222222222",
  ingresos: "22222222-2222-4222-8222-222222222223",
  hogar: "22222222-2222-4222-8222-222222222224",
  super: "33333333-3333-4333-8333-333333333331",
  restaurantes: "33333333-3333-4333-8333-333333333332",
  cafe: "33333333-3333-4333-8333-333333333333",
  taxi: "33333333-3333-4333-8333-333333333334",
  sueldo: "33333333-3333-4333-8333-333333333335",
  alquiler: "33333333-3333-4333-8333-333333333336",
  presSuper: "bbbbbbbb-0000-4000-8000-000000000001",
  presAlquiler: "bbbbbbbb-0000-4000-8000-000000000002",
  netflix: "cccccccc-0000-4000-8000-000000000001",
} as const;

type Usuario = Parameters<World["supabase"]["seed"]>[1];

let n = 0;
function tx(dia: string, amount: number, sub: string, cat: string, note: string | null = null): Record<string, unknown> {
  n += 1;
  return {
    sync_id: `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`,
    date: `${dia}T17:00:00Z`,
    local_day: null,
    amount,
    currency_code: "PEN",
    note,
    category_ref: cat,
    subcategory_ref: sub,
    account_ref: IDS.bcp,
    tag_refs: [],
    amount_in_preferred_currency: null,
    preferred_currency_code: null,
    is_exchange_rate_provisional: false,
    need_override: null,
    scheduled_payment_ref: null,
    balance_adjustment_type: null,
    transfer_pair_id: null,
    split_expense_id: null,
  };
}

const d2 = (x: number) => String(x).padStart(2, "0");

/** Los movimientos de un mes (`mes`: «2026-10»), hasta el día `hasta`. */
function delMes(mes: string, hasta = 31): Record<string, unknown>[] {
  const out: Record<string, unknown>[] = [];
  const dia = (d: number) => `${mes}-${d2(d)}`;
  const si = (d: number, f: () => Record<string, unknown>) => (d <= hasta ? out.push(f()) : 0);
  si(1, () => tx(dia(1), 5000, IDS.sueldo, IDS.ingresos, "Sueldo"));
  si(3, () => tx(dia(3), -1500, IDS.alquiler, IDS.hogar, "Alquiler"));
  [5, 12, 19, 26].forEach((d, i) => si(d, () => tx(dia(d), -(110 + i * 10), IDS.super, IDS.comida, "Wong")));
  [8, 16, 24].forEach((d) => si(d, () => tx(dia(d), -70, IDS.restaurantes, IDS.comida, "Pardos")));
  // Cafés pequeños: la misma tienda escrita de tres formas, y otra tienda.
  const cafes = ["Starbucks", "STARBUCKS COFFEE", "Starbucks Larco"];
  [2, 4, 6, 9, 11, 13, 15, 17, 20, 22, 25, 27].forEach((d, i) => si(d, () => tx(dia(d), -12, IDS.cafe, IDS.comida, cafes[i % 3]!)));
  [7, 14, 21, 28].forEach((d) => si(d, () => tx(dia(d), -8, IDS.cafe, IDS.comida, "Tambo")));
  [10, 18].forEach((d) => si(d, () => tx(dia(d), -15, IDS.taxi, IDS.transporte, "Uber")));
  return out;
}

/** Siembra la cuenta entera. */
export function sembrarInsights(w: World, u: Usuario): void {
  w.supabase.seed("user_preferences", u, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  w.supabase.seed("accounts", u, [
    { sync_id: IDS.bcp, name: "BCP Soles", currency_code: "PEN", type: "bank", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, initial_balance: 2000 },
  ]);
  const cat = (sync_id: string, name: string, is_income: boolean, sort_order: number) => ({ sync_id, name, is_income, is_visible: true, sort_order });
  w.supabase.seed("categories", u, [cat(IDS.comida, "Comida", false, 0), cat(IDS.transporte, "Transporte", false, 1), cat(IDS.hogar, "Hogar", false, 2), cat(IDS.ingresos, "Ingresos", true, 3)]);
  const sub = (sync_id: string, name: string, category_ref: string, nature_raw_value: string | null) => ({ sync_id, name, category_ref, nature_raw_value, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false });
  w.supabase.seed("subcategories", u, [
    sub(IDS.super, "Supermercado", IDS.comida, "esencial"),
    sub(IDS.restaurantes, "Restaurantes", IDS.comida, "opcional"),
    sub(IDS.cafe, "Café", IDS.comida, "opcional"),
    sub(IDS.taxi, "Taxi", IDS.transporte, "prioritaria"),
    sub(IDS.sueldo, "Sueldo", IDS.ingresos, null),
    sub(IDS.alquiler, "Alquiler", IDS.hogar, "esencial"),
  ]);
  const pres = (sync_id: string, name: string, limit_amount: number, subcategory_ids: string[]) => ({
    sync_id,
    name,
    currency_code: "PEN",
    limit_amount,
    period_type: "monthly",
    start_date: null,
    end_date: null,
    natures: [],
    subcategory_ids,
    account_ids: [],
    tag_refs: [],
    is_active: true,
    include_shared_expenses: false,
  });
  w.supabase.seed("budgets", u, [pres(IDS.presSuper, "Supermercado", 300, [IDS.super]), pres(IDS.presAlquiler, "Alquiler", 1500, [IDS.alquiler])]);
  w.supabase.seed("scheduled_payments", u, [
    {
      sync_id: IDS.netflix,
      name: "Netflix",
      amount: 44.9,
      currency_code: "PEN",
      transaction_type: "expense",
      is_recurring: true,
      recurrence_type: "monthly",
      recurrence_interval: 1,
      next_due_date: "2027-01-20T05:00:00Z",
      end_date: null,
      payment_category: "subscription",
      is_active: true,
      last_paid_date: null,
      subcategory_ref: null,
      account_ref: IDS.bcp,
      created_at: "2026-01-01T05:00:00Z",
      day_of_month: 20,
      selected_weekdays: null,
      yearly_month: null,
      yearly_day: null,
      skipped_dates_raw: [],
    },
  ]);
  n = 0;
  w.supabase.seed("tx_items", u, [...delMes("2026-10"), ...delMes("2026-11", 30), ...delMes("2026-12"), ...delMes("2027-01", 14)]);
}
