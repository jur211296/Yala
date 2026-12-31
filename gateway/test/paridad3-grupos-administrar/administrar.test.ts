/**
 * YAL-878 · las operaciones de Grupos que estrena la web con web9_27: ajustes, eliminar, dejar el grupo, administradores, saldos
 * iniciales, reutilizar el enlace y entrar. Unit OFFLINE. Lo que la base comprueba, en `webapp/test/paridad3-grupos-administrar/sql`.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";

const ANA = "11111111-2222-3333-4444-555555555555";
const GID = "SplitGroup-0000aaaa";
const NOW = Date.UTC(2026, 11, 30, 18, 0, 0);
const DIA = 24 * 3600 * 1000;
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/=+$/, "");
const jwt = (role: string) => `${b64({ alg: "ES256" })}.${b64({ sub: ANA, role })}.firma`;
const WEB = jwt("yala_web");

vi.mock("../../src/sync/userauth", async (original) => ({
  ...(await original<typeof import("../../src/sync/userauth")>()),
  verifyUserToken: vi.fn(async (_e: Env, token: string) => (token.endsWith(".firma") ? { sub: ANA, token } : null)),
}));
const fanOut = vi.fn(async () => {});
vi.mock("../../src/groups/routes", () => ({ fanOutGroupPush: (...a: unknown[]) => fanOut(...(a as [])) }));
const w = await import("../../src/web/groupsWriter");
const { readGroupRequestsForWeb } = await import("../../src/web/groupsReader");

const env = { ENVIRONMENT: "staging", SUPABASE_URL: "https://x.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100", GROUPS_ENC_KEY: "k-0123456789", WEB_GROUPS_READER: "on", WEB_GROUPS_WRITER: "on" } as unknown as Env;
type Fila = Record<string, unknown>;
let grupo: Fila;
let miembros: Fila[];
let gastos: Fila[];
let partes: Fila[];
let respuesta: Record<string, Response | unknown>;
let llamadas: { fn: string; body: Fila }[];

beforeEach(() => {
  grupo = { group_id: GID, name: "Viaje a Cusco", currency_code: "PEN", icon_name: "airplane", color_hex: "#FF8800", owner_user_id: ANA, simplify_debts: true, show_debts_in_single_currency: false, default_split_type: "equal", budget_limit_amount: null };
  miembros = [
    { member_key: "m-ana", user_id: ANA, display_name: "Ana", role: "admin", status: "active" },
    { member_key: "m-bruno", user_id: "b", display_name: "Bruno", role: "member", status: "active" },
    { member_key: "m-hueco", user_id: null, display_name: "Hueco", role: "member", status: "active" },
  ];
  gastos = [];
  partes = [];
  respuesta = {};
  llamadas = [];
  fanOut.mockClear();
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: "m-ana" }]);
    const fn = url.split("/rpc/")[1]!;
    const lecturas: Record<string, unknown> = { groups_pull_rows_split_groups: [grupo], groups_pull_rows_group_members: miembros, groups_pull_rows_split_expenses: gastos, groups_pull_rows_split_shares: partes, groups_pull_rows_split_settlements: [] };
    if (fn in lecturas) return Response.json(lecturas[fn]);
    llamadas.push({ fn, body: JSON.parse(String(init?.body ?? "{}")) as Fila });
    const r = respuesta[fn];
    if (r instanceof Response) return r;
    return r === undefined ? new Response('{"code":"PGRST202","message":"Could not find the function"}', { status: 404 }) : Response.json(r);
  }));
});
afterEach(() => vi.unstubAllGlobals());
const defer = vi.fn();
const falla = (message: string) => new Response(JSON.stringify({ code: "P0001", message }), { status: 400 });

describe("Ajustes del grupo (GRU-12, GRU-13, GRU-43)", () => {
  it("manda solo lo que cambia, una unidad por columna", async () => {
    respuesta.web_update_group = { noop: false };
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, simplifyDebts: false, defaultSplit: "shares", budget: 3000, singleCurrency: false }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(llamadas[0]!.body.p_fields).toEqual({ simplify_debts: { simplify_debts: false }, default_split_type: { default_split_type: "shares" }, budget_limit_amount: { budget_limit_amount: 3000 } });
  });

  it("quitar el presupuesto manda null; el que ya está no manda nada", async () => {
    grupo.budget_limit_amount = "3000.0000";
    respuesta.web_update_group = { noop: false };
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, budget: 3000 }, defer, NOW)).toEqual({ ok: true, status: "already" });
    await w.updateWebGroup(env, WEB, { groupId: GID, budget: null }, defer, NOW);
    expect(llamadas[0]!.body.p_fields).toEqual({ budget_limit_amount: { budget_limit_amount: null } });
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, budget: 0 }, defer, NOW)).toMatchObject({ error: "invalid", detail: "budget" });
  });

  it("la moneda, solo el dueño y con «una sola moneda» encendido", async () => {
    respuesta.web_update_group = { noop: false };
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, currency: "USD" }, defer, NOW)).toMatchObject({ detail: "single_currency" });
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, currency: "USD", singleCurrency: true }, defer, NOW)).toMatchObject({ ok: true });
    grupo.show_debts_in_single_currency = true;
    grupo.owner_user_id = "b";
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, currency: "USD" }, defer, NOW)).toMatchObject({ detail: "owner_only" });
    expect(llamadas).toHaveLength(1);
  });

  it("sin web9_27 en la base, lo nuevo dice «todavía no» y el nombre se guarda igual", async () => {
    respuesta.web_update_group = falla("yala_bad_request");
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, simplifyDebts: false }, defer, NOW)).toEqual({ ok: false, error: "disabled" });
    respuesta.web_update_group = { noop: false };
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, name: "Cusco" }, defer, NOW)).toMatchObject({ ok: true });
  });
});

describe("Eliminar, dejar el grupo y administradores (GRU-14, 15, 16)", () => {
  it("eliminar: el dueño; la base dice si quedan deudas", async () => {
    respuesta.web_delete_group = falla("yala_group_has_debts");
    expect(await w.deleteWebGroup(env, WEB, GID, defer, NOW)).toMatchObject({ error: "not_allowed", detail: "debts" });
    respuesta.web_delete_group = { already: false };
    expect(await w.deleteWebGroup(env, WEB, GID, defer, NOW)).toEqual({ ok: true, status: "applied" });
    grupo.owner_user_id = "b";
    expect(await w.deleteWebGroup(env, WEB, GID, defer, NOW)).toMatchObject({ detail: "owner_only" });
  });

  it("un grupo eliminado ya no se toca, y eliminarlo otra vez es «ya estaba»", async () => {
    grupo.is_hidden_for_all = true;
    expect(await w.deleteWebGroup(env, WEB, GID, defer, NOW)).toEqual({ ok: true, status: "already" });
    expect(await w.updateWebGroup(env, WEB, { groupId: GID, name: "X" }, defer, NOW)).toEqual({ ok: false, error: "not_found" });
  });

  it("dejar el grupo a quien se elige; alguien sin cuenta no puede quedar al frente", async () => {
    respuesta.web_transfer_group_and_leave = { status: "left" };
    expect(await w.transferWebGroup(env, WEB, { groupId: GID, memberKey: "m-hueco" })).toMatchObject({ detail: "no_account" });
    expect(await w.transferWebGroup(env, WEB, { groupId: GID, memberKey: "m-bruno" })).toEqual({ ok: true, status: "applied" });
    expect(llamadas).toEqual([{ fn: "web_transfer_group_and_leave", body: { p_group_id: GID, p_member_key: "m-bruno" } }]);
  });

  it("hacer administrador a Bruno", async () => {
    respuesta.web_set_group_member_role = { changed: true };
    expect(await w.setWebMemberRole(env, WEB, { groupId: GID, memberKey: "m-bruno", admin: true })).toEqual({ ok: true, status: "applied" });
    expect(llamadas[0]!.body).toEqual({ p_group_id: GID, p_member_key: "m-bruno", p_role: "admin" });
    expect(await w.setWebMemberRole(env, WEB, { groupId: GID, memberKey: "m-bruno", admin: false })).toEqual({ ok: true, status: "already" });
    respuesta.web_set_group_member_role = falla("yala_last_admin");
    expect(await w.setWebMemberRole(env, WEB, { groupId: GID, memberKey: "m-ana", admin: false })).toMatchObject({ detail: "last_admin" });
  });

  it("sin web9_27, las tres dicen «todavía no»", async () => {
    expect(await w.deleteWebGroup(env, WEB, GID, defer, NOW)).toEqual({ ok: false, error: "disabled" });
    expect(await w.transferWebGroup(env, WEB, { groupId: GID, memberKey: "m-bruno" })).toEqual({ ok: false, error: "disabled" });
    expect(await w.setWebMemberRole(env, WEB, { groupId: GID, memberKey: "m-bruno", admin: true })).toEqual({ ok: false, error: "disabled" });
  });
});

describe("Saldos iniciales (GRU-18)", () => {
  const ID = "0f8e2c1a-1111-4222-8333-444455556666";
  const saldo = { groupId: GID, id: ID, edit: false, debtor: "m-bruno", creditor: "m-ana", amount: 150, currency: "PEN", date: "2026-12-30T17:00:00.000Z", description: "Saldo inicial" };

  it("Bruno ya te debía S/ 150: un gasto que pagaste tú, con la parte de Bruno", async () => {
    respuesta.web_save_opening_balance = { already: false };
    expect(await w.saveWebOpeningBalance(env, WEB, saldo, defer, NOW)).toEqual({ ok: true, status: "applied" });
    const b = llamadas[0]!.body as { p_fields: Record<string, Fila>; p_share: { fields: Record<string, Fila> }; p_edit: boolean };
    expect(b.p_edit).toBe(false);
    expect(b.p_fields.gmoney).toEqual({ amount: 150, currency_code: "PEN" });
    expect(b.p_fields.is_opening_balance).toEqual({ is_opening_balance: true });
    expect(b.p_fields.paid_by_member_key).toEqual({ paid_by_member_key: await appMemberRef(GID, "m-ana") });
    expect(b.p_share.fields.gshare).toEqual({ expense_id: ID, member_key: await appMemberRef(GID, "m-bruno"), amount: 150 });
  });

  it("una fecha de más tarde hoy se queda en ahora; ni consigo mismo ni quien no está", async () => {
    respuesta.web_save_opening_balance = { already: false };
    await w.saveWebOpeningBalance(env, WEB, { ...saldo, date: "2026-12-30T23:00:00.000Z" }, defer, NOW);
    expect((llamadas[0]!.body.p_fields as Record<string, Fila>).date).toEqual({ date: new Date(NOW).toISOString() });
    expect(await w.saveWebOpeningBalance(env, WEB, { ...saldo, creditor: "m-bruno" }, defer, NOW)).toMatchObject({ detail: "members" });
    expect(await w.saveWebOpeningBalance(env, WEB, { ...saldo, creditor: "m-nadie" }, defer, NOW)).toMatchObject({ detail: "members" });
  });

  it("ya hay uno entre los dos: lo dice, y al aceptar se reemplaza", async () => {
    respuesta.web_save_opening_balance = falla("yala_opening_pair_taken");
    expect(await w.saveWebOpeningBalance(env, WEB, saldo, defer, NOW)).toMatchObject({ detail: "opening_pair" });
    respuesta.web_save_opening_balance = { already: false };
    await w.saveWebOpeningBalance(env, WEB, { ...saldo, replaces: ["0f8e2c1a-9999-4222-8333-444455556666"] }, defer, NOW);
    expect(llamadas[1]!.body.p_replaces).toEqual(["0f8e2c1a-9999-4222-8333-444455556666"]);
  });

  it("cambiar y quitar uno que está; con un pago confirmado no se puede", async () => {
    gastos = [{ sync_id: ID, is_opening_balance: true, amount: "150.0000", currency_code: "PEN" }];
    partes = [{ sync_id: "0f8e2c1a-aaaa-4222-8333-444455556666", expense_id: ID, member_key: await appMemberRef(GID, "m-bruno"), amount: "150" }];
    respuesta.web_save_opening_balance = { already: false };
    await w.saveWebOpeningBalance(env, WEB, { ...saldo, edit: true, amount: 120 }, defer, NOW);
    expect((llamadas[0]!.body.p_share as Fila).sync_id).toBe("0f8e2c1a-aaaa-4222-8333-444455556666");
    respuesta.web_delete_opening_balance = falla("yala_opening_balance_locked");
    expect(await w.deleteWebOpeningBalance(env, WEB, { groupId: GID, id: ID }, defer, NOW)).toMatchObject({ detail: "opening_locked" });
  });
});

describe("Invitar y entrar (GRU-21, GRU-39)", () => {
  const T = "0123456789abcdef0123456789abcdef";
  const enlace = (over: Fila = {}) => ({ token: T, created_at: new Date(NOW - DIA).toISOString(), expires_at: new Date(NOW + 6 * DIA).toISOString(), uses: 1, max_uses: 20, ...over });

  it("abrir Invitar tres veces da el mismo enlace", async () => {
    respuesta.web_list_group_invites = [enlace()];
    const r = await w.createWebInvite(env, WEB, GID, NOW);
    expect(r).toMatchObject({ ok: true, expiresAt: new Date(NOW + 6 * DIA).toISOString() });
    expect((r as { url: string }).url).toContain(`t=${T}`);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_list_group_invites"]);
  });

  it("uno a punto de vencer o sin usos no sirve: se crea otro", async () => {
    respuesta.create_group_invite = "f".repeat(32);
    for (const viejo of [enlace({ expires_at: new Date(NOW + DIA / 2).toISOString() }), enlace({ uses: 20 })]) {
      respuesta.web_list_group_invites = [viejo];
      expect(((await w.createWebInvite(env, WEB, GID, NOW)) as { url: string }).url).toContain(`t=${"f".repeat(32)}`);
    }
  });

  it("entrar: pide aprobación y guarda qué texto aceptó", async () => {
    respuesta.web_join_group = { group_id: GID, status: "pendingApproval", changed: true };
    expect(await w.joinWebGroup(env, WEB, { invite: T, displayName: " Carla ", consent: 1 })).toEqual({ ok: true, groupId: GID, status: "pendingApproval", already: false });
    expect(llamadas[0]!.body).toEqual({ p_token: T, p_display_name: "Carla", p_consent_version: 1, p_key: "k-0123456789" });
  });

  it("sin aceptar no entra; un enlace que ya no sirve lo dice", async () => {
    expect(await w.joinWebGroup(env, WEB, { invite: T, displayName: "Carla", consent: 0 })).toMatchObject({ detail: "consent" });
    respuesta.web_join_group = falla("yala_invalid_invite");
    expect(await w.joinWebGroup(env, WEB, { invite: T, displayName: "Carla", consent: 1 })).toEqual({ ok: false, error: "not_found" });
  });

  it("las solicitudes propias; el conector de IA no las lee, y sin web9_27 queda apagado", async () => {
    expect(await readGroupRequestsForWeb(env, WEB)).toEqual({ ok: false, error: "disabled" });
    respuesta.web_my_group_requests = [{ group_id: GID, name: "Viaje a Cusco", icon_name: "airplane", color_hex: "#FF8800", status: "rejected" }];
    expect(await readGroupRequestsForWeb(env, WEB)).toEqual({ ok: true, requests: [{ groupId: GID, name: "Viaje a Cusco", icon: "airplane", color: "#FF8800", status: "rejected" }] });
    expect(await readGroupRequestsForWeb(env, jwt("yala_mcp_reader"))).toEqual({ ok: false, error: "role" });
  });
});
