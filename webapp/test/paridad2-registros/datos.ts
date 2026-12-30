/** Los registros de los ejemplos de los tickets de YAL-849. Hoy es el 15 de enero de 2027 en Lima. */
import type { FakeSupabase, TestUser } from "../fakes";

export const AHORA = 1_800_000_000_000;
const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
export const tx = (n: number) => id("d", n);

export const BCP = id("a", 1);
export const WISE = id("a", 2);
export const VIEJA = id("a", 3);
export const EFECTIVO = id("a", 4);
export const VISA = id("a", 5);
export const GRUPOS = id("a", 6);
export const CAT = { otros: id("b", 1), transporte: id("b", 2), ingresos: id("b", 3) };
export const SUB = { otros: id("c", 1), taxi: id("c", 2), sueldo: id("c", 3), prestamo: id("c", 4) };
export const VIAJE = id("f", 1);
export const TRABAJO = id("f", 2);

/** `tx(n)`: quién es quién. */
export const T = { otros1: tx(1), otros2: tx(2), viaje: tx(3), sale: tx(4), entra: tx(5), saleUsd: tx(6), entraUsd: tx(7), pagado: tx(8), parte: tx(9), prestamo: tx(10), pago: tx(11), ajuste: tx(12), inicialVisa: tx(13), uber1: tx(14), uber2: tx(15), uberEfectivo: tx(16), dolares: tx(17), receta: tx(18), miParte: tx(19) };

export function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const cuenta = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, ...over });
  sb.seed("accounts", ana, [cuenta(BCP, "BCP"), cuenta(WISE, "Wise", { currency_code: "USD" }), cuenta(VIEJA, "Vieja", { is_archived: true }), cuenta(EFECTIVO, "Efectivo"), cuenta(VISA, "Visa", { type: "Tarjeta de crédito" }), cuenta(GRUPOS, "Grupos PEN", { is_system_account: true })]);
  const categoria = (sync_id: string, name: string, is_income = false) => ({ sync_id, name, is_income, is_visible: true, sort_order: 1, icon_name: null, color_hex: null });
  sb.seed("categories", ana, [categoria(CAT.otros, "Otros"), categoria(CAT.transporte, "Transporte"), categoria(CAT.ingresos, "Ingresos", true)]);
  const sub = (sync_id: string, name: string, category_ref: string, over: object = {}) => ({ sync_id, name, category_ref, nature_raw_value: "opcional", is_visible: true, sort_order: 1, is_system: false, is_default_seed: true, icon_name: null, ...over });
  sb.seed("subcategories", ana, [sub(SUB.otros, "Otros", CAT.otros), sub(SUB.taxi, "Taxi", CAT.transporte, { nature_raw_value: "prioritaria" }), sub(SUB.sueldo, "Sueldo", CAT.ingresos), sub(SUB.prestamo, "Préstamo a grupos", CAT.otros, { is_system: true })]);
  sb.seed("tags", ana, [{ sync_id: VIAJE, name: "viaje" }, { sync_id: TRABAJO, name: "trabajo" }]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-14", base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: "2027-01-14T06:00:00Z" }]);
  const r = (sync_id: string, amount: number, note: string | null, over: object = {}) => ({
    sync_id, date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14", amount, currency_code: "PEN", note, category_ref: null, subcategory_ref: null, account_ref: BCP, tag_refs: [],
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", exchange_rate: 1, is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null,
    transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_group_zone_id: null, split_lines_raw: null, split_type: null, split_total_amount: null, split_my_value: null, split_divisor: null,
    installment_count: null, installment_annual_rate: null, installment_first_due_date: null, installment_prepaid_count: null, meta_ref: null, created_at: "2027-01-14T17:00:00.000Z", ...over,
  });
  const otros = { category_ref: CAT.otros, subcategory_ref: SUB.otros };
  const taxi = { category_ref: CAT.transporte, subcategory_ref: SUB.taxi };
  const pareja = (n: string) => ({ balance_adjustment_type: "transfer", transfer_pair_id: `EEEEEEEE-0000-4000-8000-00000000000${n}` });
  const deGrupo = (gasto: string) => ({ split_expense_id: gasto, split_group_zone_id: "SplitGroup-cusco" });
  sb.seed("tx_items", ana, [
    r(T.otros1, -10, "Bus", otros),
    r(T.otros2, -20, "Peaje", otros),
    r(T.viaje, -30, "Cine", { ...otros, tag_refs: [VIAJE], need_override: "esencial" }),
    r(T.sale, -550, "Transferencia a Efectivo", pareja("1")),
    r(T.entra, 550, "Transferencia de BCP", { ...pareja("1"), account_ref: EFECTIVO }),
    r(T.saleUsd, -400, "A Wise", pareja("2")),
    r(T.entraUsd, 100, "A Wise", { ...pareja("2"), account_ref: WISE, currency_code: "USD", amount_in_preferred_currency: 400, exchange_rate: 4 }),
    r(T.pagado, -90, "Hotel", deGrupo("g1")),
    r(T.parte, -30, "Cena", { ...deGrupo("g2"), account_ref: GRUPOS }),
    r(T.prestamo, 60, "Hotel", { ...deGrupo("g1"), account_ref: GRUPOS, category_ref: CAT.otros, subcategory_ref: SUB.prestamo }),
    r(T.pago, -15, "Pago a Luis", { split_settlement_id: "s1", split_group_zone_id: "SplitGroup-cusco" }),
    r(T.ajuste, -5, "Ajuste", { balance_adjustment_type: "adjustment" }),
    r(T.inicialVisa, -900, "Saldo inicial", { balance_adjustment_type: "initial_balance", account_ref: VISA }),
    r(T.uber1, -26, "Uber", { ...taxi, created_at: "2027-01-14T18:00:00.000Z" }),
    r(T.uber2, -26, " uber ", { ...taxi, created_at: "2027-01-14T19:00:00.000Z" }),
    r(T.uberEfectivo, -26, "Uber", { ...taxi, account_ref: EFECTIVO }),
    r(T.dolares, -10, "Spotify", { ...otros, account_ref: WISE, currency_code: "USD", amount_in_preferred_currency: -40, exchange_rate: 4, split_type: "equal", split_total_amount: 20, split_my_value: 2, split_divisor: 2 }),
    r(T.receta, -40, "Súper", { ...deGrupo("g3"), split_lines_raw: '{"v":1,"l":[{"a":"1"},{"a":"2"}]}' }),
    r(T.miParte, -40, "Pizza", { ...otros, split_type: "equal", split_total_amount: 120, split_my_value: 3, split_divisor: 3 }),
  ]);
}
