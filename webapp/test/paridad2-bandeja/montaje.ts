/** Los ejemplos de los dos tickets de la Bandeja (YAL-852), de punta a punta por `app.ts` con la nube y el gateway falsos. */
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import type { WebGroupRows } from "../../src/worker/groups";
import type { Bandeja } from "../../src/worker/lecturas/bandeja";
import { plano as llano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { BASE, Browser, world, type FakeSupabase } from "../fakes";

export type Fila = Record<string, any>;
export type Llamada = { fn: string; args: Fila };
export const HOY = "2026-12-29";
export const ahora = `${HOY}T17:00:00.000Z`;
const u = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
export const C = { bcp: u(1), ahorros: u(2), dolares: u(3), grupos: u(4) };
export const S = { restaurantes: u(11), mercado: u(12), sueldo: u(13), prestamo: u(14), sale: u(15), entra: u(16) };
const CAT = { comida: u(21), ingresos: u(22), sistema: u(23), sistemaIn: u(24) };
export const T = { cusco: u(31), trabajo: u(32) };
export const G = { cusco: "g-cusco", lucia: "p-lucia", cena: u(41), taxi: u(42), pago: u(43), pagoCambiado: u(44), nuevo: u(45) };
export const D = { cena: u(51), taxi: u(52), pago: u(53), cambio: u(54), sale: u(55), entra: u(56), apple: u(57), dolares: u(58) };
export const TX = { suParte: u(61), miParteTaxi: u(62), prestamoTaxi: u(63), pagoViejo: u(64), taxiApuntado: u(65), otroDia: u(66) };

const miembro = (member_key: string, display_name: string) => ({ member_key, display_name, role: "member", status: "active" });
export function grupos(): WebGroupRows[] {
  const gasto = (sync_id: string, expense_description: string, amount: string, paid_by_member_key: string, subcategory_name: string) => ({
    sync_id, expense_description, amount, currency_code: "PEN", paid_by_member_key, subcategory_name, date: "2026-12-28T01:30:00Z",
  });
  const partes = (expense_id: string, n: string) => ["yo", "lucia", "beto"].map((member_key) => ({ expense_id, member_key, amount: n }));
  const pago = (sync_id: string, amount: string) => ({ sync_id, from_member_key: "lucia", to_member_key: "yo", amount, currency_code: "PEN", is_confirmed: true, date: "2026-12-28T17:00:00Z" });
  return [
    {
      group_id: G.cusco,
      me: "yo",
      group: { group_id: G.cusco, name: "Viaje a Cusco", currency_code: "PEN", icon_name: "airplane", color_hex: "#0E7490", is_archived: false },
      members: [miembro("yo", "Jürgen"), miembro("lucia", "Lucía"), miembro("beto", "Beto")],
      expenses: [gasto(G.cena, "Cena", "120.0000", "lucia", "Restaurantes"), gasto(G.taxi, "Taxi al aeropuerto", "90.0000", "yo", "")],
      shares: [...partes(G.cena, "40.0000"), ...partes(G.taxi, "30.0000")],
      settlements: [pago(G.pago, "35.0000"), pago(G.pagoCambiado, "35.0000")],
    },
    {
      group_id: G.lucia,
      me: "yo",
      group: { group_id: G.lucia, name: "Lucía", currency_code: "PEN", is_person: true, is_archived: false },
      members: [miembro("yo", "Jürgen"), miembro("lucia", "Lucía")],
      expenses: [],
      shares: [],
      settlements: [],
    },
  ];
}

const borrador = (sync_id: string, o: Fila): Fila => ({
  sync_id, status_raw: "pending", note: null, amount: null, date: "2026-12-28T17:00:00.000Z", created_at: "2026-12-29T01:35:00.000Z", needs_user_input: [],
  source_type_raw: "emailAlert", evidence: null, account_ref: null, subcategory_ref: null, tag_refs: null, cached_account_name: null, cached_subcategory_name: null,
  cached_currency_code: null, split_group_zone_id: null, origin_reason_key: null, origin_actor_name: null, origin_group_name: null, ...o,
});
const deGrupo = { split_group_zone_id: G.cusco, origin_group_name: "Viaje a Cusco", cached_currency_code: "PEN" };
const BCP = { account_ref: C.bcp, cached_account_name: "BCP", cached_currency_code: "PEN" };
export function borradores(): Fila[] {
  return [
    borrador(D.cena, { ...deGrupo, note: "Cena", amount: -40, date: "2026-12-28T01:30:00Z", source_type_raw: "groupExpense", needs_user_input: ["subcategory"], origin_actor_name: "Lucía", created_at: "2026-12-29T16:00:00Z", split_expense_id: G.cena }),
    borrador(D.taxi, { ...deGrupo, note: "Taxi al aeropuerto", amount: -90, date: "2026-12-28T01:30:00Z", source_type_raw: "groupExpense", needs_user_input: ["account", "subcategory"], split_expense_id: G.taxi }),
    borrador(D.pago, { ...deGrupo, note: "Pago de Lucía", amount: 35, source_type_raw: "groupSettlement", needs_user_input: ["account"], subcategory_ref: S.sueldo }),
    borrador(D.cambio, { ...deGrupo, note: "Pago de Lucía", amount: 35, source_type_raw: "groupSettlement", needs_user_input: [] }),
    borrador(D.sale, { ...BCP, note: "Transferencia a cuenta propia", amount: -500, evidence: "BCP · ****4321", tag_refs: [T.trabajo] }),
    borrador(D.entra, { account_ref: C.ahorros, cached_account_name: "Ahorros", cached_currency_code: "PEN", note: "Abono recibido", amount: 500, evidence: "BCP · ****9876" }),
    borrador(D.apple, { ...BCP, note: "Cena en Maido", amount: -180, source_type_raw: "applePay", subcategory_ref: S.restaurantes, cached_subcategory_name: "Restaurantes", date: "2026-12-28T01:00:00Z" }),
  ];
}

/** Lo que piden los pendientes de grupo, como lo cuenta `web_draft_group_options`. */
export function opciones(): Record<string, Fila> {
  return {
    [D.cena]: {
      kind: "classify", group_id: G.cusco, needs: ["subcategory"], amount: -40, subcategory_ref: null, currency: "PEN", expense_id: G.cena,
      legs: [{ id: TX.suParte, role: "share", amount: -40, classified: false }], candidates: [],
    },
    [D.taxi]: {
      kind: "account", group_id: G.cusco, needs: ["account", "subcategory"], amount: -90, subcategory_ref: null, currency: "PEN", expense_id: G.taxi,
      legs: [{ id: TX.miParteTaxi, role: "share", amount: -30, classified: false }],
      candidates: [
        { id: TX.taxiApuntado, date: "2026-12-28T01:40:00Z", local_day: "2026-12-27", note: "Taxi", amount: -90, account_ref: C.bcp, subcategory_ref: S.restaurantes },
        { id: TX.otroDia, date: "2026-12-28T17:00:00Z", local_day: "2026-12-28", note: "Taxi de otro día", amount: -90, account_ref: C.bcp, subcategory_ref: null },
      ],
    },
    [D.pago]: { kind: "settlement", group_id: G.cusco, needs: ["account"], amount: 35, subcategory_ref: S.sueldo, settlement_id: G.pago, currency: "PEN", target: null },
    [D.cambio]: {
      kind: "change", group_id: G.cusco, needs: [], amount: 35, subcategory_ref: null, settlement_id: G.pagoCambiado, currency: "PEN",
      target: { mark_id: u(71), reviewed: 25, tx_id: TX.pagoViejo, tx_amount: 25, currency: "PEN", account_ref: C.bcp, subcategory_ref: null, date: "2026-12-20T17:00:00Z" },
    },
  };
}

/** Los campos de un registro en llano, con el importe en número. */
export const plano = (campos: unknown): Fila => {
  const f: Fila = llano(campos);
  return "amount" in f ? { ...f, amount: Number(f.amount) } : f;
};

const tablas = (sb: FakeSupabase) => (sb as unknown as { tables: Map<string, Fila[]> }).tables;

export interface Opts {
  /** La nube aún no tiene `web9_11`. */
  sinSql?: boolean;
  cambiar?: (sb: FakeSupabase, g: WebGroupRows[], o: Record<string, Fila>) => void;
  responder?: (l: Llamada) => Response | undefined;
}

export async function montar(opts: Opts = {}) {
  const gs = grupos();
  const ops = opciones();
  const lector = {
    snapshot: async (_t: string, only?: string) => ({ ok: true as const, truncated: false, groups: gs.filter((g) => !only || g.group_id === only) }),
  };
  /** Como el gateway: el gasto queda en el grupo, a partes iguales. */
  const escritor = {
    addExpense: async (_t: string, i: Fila) => {
      const g = gs.find((x) => x.group_id === i.groupId)!;
      g.expenses.push({ sync_id: i.id, expense_description: i.description, amount: i.amount, currency_code: i.currency, paid_by_member_key: i.paidBy, date: i.date });
      for (const m of i.participants) g.shares.push({ expense_id: i.id, member_key: m, amount: i.amount / i.participants.length });
      return { ok: true, status: "applied" };
    },
    createGroup: async (_t: string, i: Fila) => {
      const id = String(i.id);
      gs.push({ group_id: id, me: "yo", group: { group_id: id, name: i.name, currency_code: i.currency }, members: [miembro("yo", i.memberName ?? "Jürgen")], expenses: [], shares: [], settlements: [] });
      return { ok: true, groupId: id };
    },
  };
  const w = await world({ GATEWAY_GROUPS: lector as never, GATEWAY_GROUPS_WRITER: escritor as never });
  const sb = w.supabase;
  const ana = sb.addUser({ email: "ana@yala.test", kind: "complete" });
  const cuenta = (sync_id: string, name: string, o: Fila = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null, ...o });
  sb.seed("accounts", ana, [
    cuenta(C.bcp, "BCP", { icon_name: "building.columns.fill", color_hex: "#EA580C" }), cuenta(C.ahorros, "Ahorros", { color_hex: "#0E7490" }), cuenta(C.dolares, "Dólares", { currency_code: "USD", color_hex: "#16A34A" }), cuenta(C.grupos, "Grupos PEN", { is_system_account: true }),
  ]);
  const cat = (sync_id: string, name: string, is_income = false, o: Fila = {}) => ({ sync_id, name, is_income, is_visible: true, sort_order: 1, icon_name: "fork.knife", color_hex: "#EA580C", is_system: false, ...o });
  sb.seed("categories", ana, [cat(CAT.comida, "Comida"), cat(CAT.ingresos, "Ingresos", true, { icon_name: "banknote.fill", color_hex: "#16A34A" }), cat(CAT.sistema, "Sistema", false, { is_system: true, is_visible: false }), cat(CAT.sistemaIn, "Sistema", true, { is_system: true, is_visible: false })]);
  const sub = (sync_id: string, name: string, category_ref: string, o: Fila = {}) => ({ sync_id, name, category_ref, is_visible: true, sort_order: 1, icon_name: "fork.knife", color_hex: null, is_system: false, is_default_seed: true, nature_raw_value: null, ...o });
  sb.seed("subcategories", ana, [
    sub(S.restaurantes, "Restaurantes", CAT.comida, { nature_raw_value: "opcional" }), sub(S.mercado, "Supermercado", CAT.comida, { icon_name: "cart.fill" }), sub(S.sueldo, "Sueldo", CAT.ingresos, { icon_name: "banknote.fill" }),
    sub(S.prestamo, "Préstamo a grupos", CAT.sistemaIn, { is_system: true }), sub(S.sale, "Transferencia entre cuentas", CAT.sistema, { is_system: true }), sub(S.entra, "Transferencia entre cuentas", CAT.sistemaIn, { is_system: true }),
  ]);
  sb.seed("tags", ana, [{ sync_id: T.cusco, name: "cusco", is_archived: false }, { sync_id: T.trabajo, name: "trabajo", is_archived: false }]);
  sb.seed("exchange_rates", ana, ["2026-12-20", "2026-12-28", HOY].map((date_key, i) => ({ sync_id: `r${i}`, date_key, base: "USD", rates: { USD: 1, PEN: 4 }, timestamp: `${date_key}T06:00:00Z` })));
  sb.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima" }).map(([key, value]) => ({ key, value })));
  sb.seed("inbox_drafts", ana, borradores());
  sb.seed("inbox_draft_links", ana, borradores().map((b) => ({ sync_id: b.sync_id, status_raw: "pending", source_type_raw: b.source_type_raw, payment_ref: null, approved_ref: null, joined: false, join_info: null, notice_currency: null })));
  sb.seed("inbox_draft_joins", ana, []);
  for (const v of ["inbox_draft_links", "inbox_draft_joins", ...(opts.sinSql ? [] : ["inbox_group_drafts"])]) sb.readerTables.add(v);
  sb.seed("inbox_group_drafts", ana, borradores().filter((b) => b.split_group_zone_id).map((b) => ({ sync_id: b.sync_id, kind: ops[b.sync_id]!.kind })));
  opts.cambiar?.(sb, gs, ops);

  const llamadas: Llamada[] = [];
  const nueva = /^web_draft_/;
  const irse = (id: string) => {
    const filas = tablas(sb).get("inbox_drafts")!;
    const f = filas.find((x) => x.sync_id === id);
    if (f) f.status_raw = "approved";
  };
  const fetcher: typeof sb.fetcher = async (input, init) => {
    const fn = /\/rpc\/(web_\w+)$/.exec(new URL(input instanceof Request ? input.url : String(input)).pathname)?.[1];
    if (!fn) return sb.fetcher(input, init);
    const args = JSON.parse(String(init?.body)) as Fila;
    if (opts.sinSql && nueva.test(fn)) return Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 });
    const otra = opts.responder?.({ fn, args });
    if (fn === "web_draft_group_options") return otra ?? (ops[args.p_draft_id] ? Response.json(ops[args.p_draft_id]) : Response.json({ code: "P0001", message: "yala_not_allowed" }, { status: 400 }));
    llamadas.push({ fn, args });
    if (otra) return otra;
    if (nueva.test(fn)) {
      irse(args.p_draft_id);
      if (args.p_partner) irse(args.p_partner.id);
    } else if (fn === "web_approve_inbox_draft") irse(args.p_sync_id ?? args.p_draft_id);
    return Response.json({ op: "upsert", noop: false, created: true });
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(w.env, sb.jwks), appVerify: makeAppVerifier(w.env, sb.jwks), nowSec: () => w.clock.now, nowMs: () => w.clock.now * 1000 });
  const browser = new Browser((req) => app.fetch(req, w.env));
  await w.socialLogin(ana, { browser });
  w.clock.now = Date.parse(ahora) / 1000;
  const post = async (ruta: string, cuerpo: unknown): Promise<{ status: number; body: Fila }> => {
    const raw = JSON.stringify(cuerpo);
    const r = await browser.request(ruta, { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
    return { status: r.status, body: (await r.json()) as Fila };
  };
  const bandeja = async () => (await (await browser.request("/api/bandeja")).json()) as Bandeja;
  const ultima = (fn: string) => llamadas.filter((l) => l.fn === fn).at(-1)?.args;
  return { post, bandeja, llamadas, ultima, browser, app, env: w.env, tabla: (t: string) => tablas(sb).get(t) ?? [], gs };
}
