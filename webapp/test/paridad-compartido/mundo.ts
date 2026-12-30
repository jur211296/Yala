/** El ejemplo de la auditoría: tus cuentas suman 1,000 y Grupos está en −200. Diciembre: 300 tuyos y 400 de tus grupos. */
import { expect } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { Browser, world } from "../fakes";

export const HOY = "2026-12-29";
const ids = new Map<string, string>();
export const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};
const look = { icon_name: null, color_hex: null };
let n = 0;
export const mov = (nota: string, dia: string, amount: number, cta: string, o: object = {}) => ({
  sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, created_at: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id("Comida"), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_lines_raw: null, ...o,
});
const prestamo = { category_ref: null, subcategory_ref: id("Préstamo a grupos") };

export async function mundo(prefs: Record<string, string> = {}, o: { movs?: object[]; borradores?: object[]; presupuestos?: object[]; sinWeb906?: boolean; sinWeb913?: boolean; pagos?: object[]; grupos?: string[] } = {}) {
  const lector = { snapshot: async (_t: string, only?: string) => ({ ok: true, truncated: false, groups: (o.grupos ?? []).filter((g) => !only || g === only).map((g) => ({ group_id: g, me: "yo", group: { group_id: g, name: g, currency_code: "PEN", is_person: g.startsWith("persona") }, members: [], expenses: [], shares: [], settlements: [] })) }) };
  const w = await world({ GATEWAY_GROUPS: lector as never });
  const ana = w.supabase.addUser({ email: `ana-${++n}@yala.test` });
  const cuenta = (s: string, x: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...x });
  w.supabase.seed("accounts", ana, [cuenta("BCP"), cuenta("Grupos PEN", { is_system_account: true })]);
  w.supabase.seed("categories", ana, [{ sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 1, ...look }]);
  w.supabase.seed("subcategories", ana, [{ sync_id: id("Préstamo a grupos"), name: "Préstamo a grupos", category_ref: null, is_visible: true, sort_order: 1, ...look }]);
  w.supabase.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: HOY, base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: `${HOY}T06:00:00Z` }]);
  w.supabase.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...prefs }).map(([key, value]) => ({ key, value })));
  w.supabase.seed("tx_items", ana, [
    mov("Saldo inicial", "2026-11-01", 1500, "BCP", { balance_adjustment_type: "initial_balance", category_ref: null }),
    mov("Mercado", "2026-12-05", -300, "BCP"),
    // Cena de 200 que pagaste: tu parte es 100 y te deben 100.
    mov("Cena", "2026-12-10", -200, "BCP", { split_expense_id: id("gasto cena") }),
    mov("Cena, te deben", "2026-12-10", 100, "Grupos PEN", { split_expense_id: id("gasto cena"), ...prestamo }),
    // Hotel que pagó otro: debes 300.
    mov("Hotel", "2026-12-12", -300, "Grupos PEN", { split_expense_id: id("gasto hotel") }),
    ...(o.movs ?? []),
  ] as Record<string, unknown>[]);
  w.supabase.seed("inbox_drafts", ana, (o.borradores ?? []) as Record<string, unknown>[]);
  w.supabase.seed("budgets", ana, (o.presupuestos ?? []) as Record<string, unknown>[]);
  w.supabase.seed("scheduled_payments", ana, (o.pagos ?? []) as Record<string, unknown>[]);
  if (o.sinWeb906) w.supabase.deniedColumns.set("inbox_drafts", new Set(["split_expense_id", "opt_in_personal_only"]));
  // Las funciones que escriben se anotan. `web_apply_pref` contesta como una base sin web9_06 si así se pide.
  const escrito: { fn: string; args: Record<string, any> }[] = [];
  const fetcher: typeof w.supabase.fetcher = async (input, init) => {
    const fn = /\/rpc\/(web_\w+)$/.exec(new URL(input instanceof Request ? input.url : String(input)).pathname)?.[1];
    if (!fn) return w.supabase.fetcher(input, init);
    const args = JSON.parse(String(init?.body)) as Record<string, any>;
    if (o.sinWeb906 && String(args.p_key).startsWith("includeGroup")) return Response.json({ code: "P0001", message: "yala_bad_request" }, { status: 400 });
    if (o.sinWeb913 && String(args.p_key).startsWith("cicloDeCobro")) return Response.json({ code: "P0001", message: "yala_bad_request" }, { status: 400 });
    escrito.push({ fn, args });
    return Response.json(fn === "web_apply_pref" ? { applied: true } : { op: "upsert", sync_id: args.p_sync_id, noop: false, created: true });
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(w.env, w.supabase.jwks), appVerify: makeAppVerifier(w.env, w.supabase.jwks), nowSec: () => w.clock.now, nowMs: () => w.clock.now * 1000 });
  const browser = new Browser((req) => app.fetch(req, w.env));
  await w.socialLogin(ana, { browser });
  w.clock.now = Date.parse(`${HOY}T17:00:00Z`) / 1000;
  const pedir = async <T = any>(ruta: string, q: Record<string, string> = {}): Promise<T> => {
    const r = await browser.request(`${ruta}?${new URLSearchParams(q)}`);
    expect(r.status, ruta).toBe(200);
    return (await r.json()) as T;
  };
  const mandar = async (ruta: string, body: object): Promise<{ status: number; body: any }> => {
    const raw = JSON.stringify(body);
    const r = await browser.request(ruta, { method: "POST", headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: browser.origin }, body: raw });
    return { status: r.status, body: await r.json() };
  };
  return { ana, pedir, mandar, escrito, browser };
}
export const APAGADO = { includeGroupsInPanelTotal: "false", includeGroupTransactionsInStats: "false", includeGroupTransactionsInFeed: "false" };
