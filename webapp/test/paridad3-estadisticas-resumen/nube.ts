/** Una nube de mentira al 29 de diciembre de 2026, el día de la auditoría: los ejemplos de los tickets de Estadísticas (YAL-874). */
import { expect, vi } from "vitest";
import { world, type World } from "../fakes";

const ids = new Map<string, string>();
export const id = (s: string): string => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};
export type Fila = Record<string, unknown>;

let cuenta = 0;
const look = { icon_name: null, color_hex: null };
export const cta = (s: string, over: Fila = {}): Fila => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
export const mov = (nota: string | null, dia: string, amount: number, over: Fila = {}): Fila => ({
  sync_id: id(`tx ${(cuenta += 1)}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id(amount > 0 ? "Ingresos" : "Comida"), subcategory_ref: null, account_ref: id("BCP"), tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
});
/** Lo que ya había en la cuenta: no es ingreso ni gasto. */
export const saldoInicial = (dia: string, amount: number, over: Fila = {}): Fila => mov(null, dia, amount, { category_ref: null, balance_adjustment_type: "initial_balance", ...over });
export const pago = (nombre: string, amount: number, dia: string, over: Fila = {}): Fila => ({
  sync_id: id(`pago ${nombre}`), name: nombre, amount, currency_code: "PEN", transaction_type: "expense", is_recurring: false, recurrence_type: "once", recurrence_interval: 1, next_due_date: `${dia}T17:00:00Z`, end_date: null,
  payment_category: "recurring", is_active: true, subcategory_ref: null, account_ref: id("BCP"), created_at: "2026-11-01T12:00:00Z", group_zone_id: null, last_paid_date: null, skipped_dates: null, sale_total: null, ...over,
});
export const presupuesto = (nombre: string, limite: number, sub: string): Fila => ({
  sync_id: id(`pres ${nombre}`), name: nombre, currency_code: "PEN", limit_amount: limite, period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [id(sub)], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses: false, created_at: "2026-10-01T12:00:00Z",
});

export async function montar({ txs, pagos = [], presupuestos = [], prefs = {}, extra = {}, hoy = "2026-12-29" }: { txs: Fila[]; pagos?: Fila[]; presupuestos?: Fila[]; prefs?: Record<string, string>; /** Filas de más, por tabla. */ extra?: Record<string, Fila[]>; hoy?: string }): Promise<World> {
  // La firma de la sesión se comprueba con el reloj de verdad: el de la prueba va fijo, o caducaría un día.
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(Date.parse(`${hoy}T17:00:00Z`));
  const w = await world();
  w.clock.now = Date.now() / 1000;
  for (const t of ["cashflow_plans", "cashflow_lines", "cashflow_overrides", "budgets", "split_settlements"]) w.supabase.readerTables.add(t);
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  w.supabase.seed("accounts", ana, [cta("BCP"), cta("Ahorros"), cta("Vieja", { exclude_from_statistics: true })] as never);
  w.supabase.seed("categories", ana, [["Comida", false], ["Transporte", false], ["Ingresos", true]].map(([s, is_income]) => ({ sync_id: id(s as string), name: s, is_income, is_visible: true, sort_order: 1, ...look })) as never);
  w.supabase.seed("subcategories", ana, [["Sueldo", "Ingresos"], ["Café", "Comida"], ["Taxi", "Transporte"], ["Cenas", "Comida"]].map(([s, c]) => ({ sync_id: id(s!), name: s, category_ref: id(c!), nature_raw_value: "esencial", is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, ...look })) as never);
  w.supabase.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...prefs }).map(([key, value]) => ({ key, value })) as never);
  w.supabase.seed("tx_items", ana, txs as never);
  w.supabase.seed("scheduled_payments", ana, pagos as never);
  w.supabase.seed("budgets", ana, presupuestos as never);
  for (const [tabla, filas] of Object.entries(extra)) w.supabase.seed(tabla, ana, filas as never);
  await w.socialLogin(ana);
  return w;
}

export async function leer<T>(w: World, ruta: string, q: Record<string, string> = {}, estado = 200): Promise<T> {
  const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(r.status).toBe(estado);
  return (await r.json()) as T;
}
