/**
 * Yala web, paridad 5/9 (YAL-586) · gestionar Grupos por la entrada interna `WebGroupsWriter`. Unit OFFLINE: se mockean
 * `verifyUserToken` y el fan-out de avisos, y se stubbea `fetch` de PostgREST (molde `web.groupsWriter.test.ts`).
 *
 * Lo que fija: cada operación llama a SU función cerrada de web7_02 con los argumentos que espera; solo el rol de la web;
 * quién puede (administrador para ajustes, miembros y enlaces; el grupo archivado solo se desarchiva o se deja); editar
 * un gasto conserva la cuota de cada persona (un reenvío es «ya estaba»; el detalle, en `grupos-y-saldo-tarjeta-24/`); borrar respeta la regla de la
 * app de los pagos confirmados posteriores; y los rechazos de la base llegan a la web con su motivo.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { appMemberRef } from "../../shared-core/src/logic/groupMemberRef";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTHER = "99999999-2222-3333-4444-555555555555";

function jwt(role: string): string {
  const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role })}.firma`;
}
const WEB = jwt("yala_web");
const CONNECTOR = jwt("yala_mcp_reader");
const PHONE = jwt("authenticated");

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => ([WEB, CONNECTOR, PHONE].includes(token) ? { sub: SUB, token } : null)),
  };
});
const fanOut = vi.fn(async () => {});
vi.mock("../src/groups/routes", () => ({ fanOutGroupPush: (...a: unknown[]) => fanOut(...(a as [])) }));

const W = await import("../src/web/groupsWriter");

const GID = "SplitGroup-0000aaaa";
const EXP = "0f8e2c1a-1111-4222-8333-444455556666";
const PAY = "0f8e2c1a-2222-4222-8333-444455556666";
const EDIT = "0f8e2c1a-3333-4222-8333-444455556666";
const TOKEN = "0123456789abcdef0123456789abcdef";
const NOW = Date.UTC(2026, 11, 18, 18, 0, 0);
const ref = (key: string) => appMemberRef(GID, key);

function env(over: Partial<Record<string, unknown>> = {}): Env {
  return {
    ENVIRONMENT: "staging",
    SUPABASE_URL: "https://web-writer.local",
    SUPABASE_ANON_KEY: "anon",
    GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
    GROUPS_ENC_KEY: "enc-key-unit-0123456789",
    WEB_GROUPS_READER: "on",
    WEB_GROUPS_WRITER: "on",
    ...over,
  } as unknown as Env;
}

interface World {
  group: Record<string, unknown>;
  members: Record<string, unknown>[];
  expenses: Record<string, unknown>[];
  shares: Record<string, unknown>[];
  settlements: Record<string, unknown>[];
  /** Lo que contesta cada función de web7_02: un cuerpo (200) o un rechazo `{ rechazo: [estado, mensaje] }`. */
  answer: Record<string, unknown>;
}

async function world(): Promise<World> {
  return {
    group: { group_id: GID, name: "Viaje", currency_code: "PEN", icon_name: "airplane", color_hex: "#FF8800", members_can_invite: false, is_archived: false },
    members: [
      { member_key: "m-ana", user_id: SUB, display_name: "Ana", role: "admin", status: "active" },
      { member_key: "m-beto", user_id: OTHER, display_name: "Beto", role: "member", status: "active" },
      { member_key: "m-caro", user_id: "c", display_name: "Caro", role: "member", status: "active" },
      { member_key: "m-dani", user_id: "d", display_name: "Dani", role: "member", status: "pendingApproval" },
    ],
    expenses: [
      { sync_id: EXP, currency_code: "PEN", amount: "90.0000", expense_description: "Cena", date: "2026-12-10T20:00:00.000Z", paid_by_member_key: await ref("m-ana"), is_opening_balance: false },
    ],
    shares: [
      { sync_id: "s-1", expense_id: EXP, member_key: await ref("m-ana"), amount: "45.0000" },
      { sync_id: "s-2", expense_id: EXP, member_key: await ref("m-beto"), amount: "45.0000" },
    ],
    settlements: [],
    answer: {},
  };
}

interface Call {
  fn: string;
  body: Record<string, unknown>;
}

function stub(w: World): Call[] {
  const calls: Call[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: unknown, init?: RequestInit) => {
      const url = String(input);
      const body = init?.body ? (JSON.parse(String(init.body)) as Record<string, unknown>) : {};
      if (url.includes("/rest/v1/group_members?")) {
        const me = w.members.find((m) => m.user_id === SUB);
        return Response.json(me && me.status === "active" ? [{ group_id: GID, member_key: me.member_key }] : []);
      }
      const fn = url.split("/rpc/")[1] ?? "";
      if (fn === "groups_pull_rows_split_groups") return Response.json([w.group]);
      if (fn === "groups_pull_rows_group_members") return Response.json(w.members);
      if (fn === "groups_pull_rows_split_expenses") return Response.json(w.expenses);
      if (fn === "groups_pull_rows_split_shares") return Response.json(w.shares);
      if (fn === "groups_pull_rows_split_settlements") return Response.json(w.settlements);
      calls.push({ fn, body });
      const a = w.answer[fn];
      if (a && typeof a === "object" && "rechazo" in a) {
        const [status, message] = (a as { rechazo: [number, string] }).rechazo;
        return new Response(JSON.stringify({ code: "P0001", message }), { status });
      }
      return Response.json(a ?? { noop: false });
    }),
  );
  return calls;
}

const defer = vi.fn();
beforeEach(() => {
  fanOut.mockClear();
  defer.mockClear();
});
afterEach(() => vi.unstubAllGlobals());

describe("crear un grupo", () => {
  const input = { id: "SplitGroup-0F8E2C1A-1111-4222-8333-444455556666", name: " Viaje a Cusco ", currency: "PEN", displayName: "Ana" };

  it("llama a web_create_group con los valores de la app por defecto y la llave", async () => {
    const calls = stub(await world());
    const r = await W.createWebGroup(env(), WEB, input);
    expect(r).toEqual({ ok: true, status: "applied", groupId: input.id });
    expect(calls).toHaveLength(1);
    expect(calls[0]!.fn).toBe("web_create_group");
    expect(calls[0]!.body).toEqual({
      p_group_id: input.id,
      p_name: "Viaje a Cusco",
      p_currency_code: "PEN",
      p_icon_name: "person.2.fill",
      p_color_hex: "#8B5CF6",
      p_display_name: "Ana",
      p_key: "enc-key-unit-0123456789",
    });
  });

  it("un reenvío del mismo id es «ya estaba»", async () => {
    const w = await world();
    w.answer.web_create_group = { group_id: input.id, already: true };
    stub(w);
    expect(await W.createWebGroup(env(), WEB, input)).toEqual({ ok: true, status: "already", groupId: input.id });
  });

  it("solo con el rol de la web, y la forma se mira antes de gastar la verificación", async () => {
    const calls = stub(await world());
    expect(await W.createWebGroup(env(), CONNECTOR, input)).toEqual({ ok: false, error: "role" });
    expect(await W.createWebGroup(env(), PHONE, input)).toEqual({ ok: false, error: "role" });
    expect(await W.createWebGroup(env(), WEB, { ...input, id: "SplitGroup-0f8e2c1a-1111-4222-8333-444455556666" })).toMatchObject({ error: "invalid", detail: "id" });
    expect(await W.createWebGroup(env(), WEB, { ...input, name: "  " })).toMatchObject({ error: "invalid", detail: "name" });
    expect(await W.createWebGroup(env(), WEB, { ...input, displayName: "x".repeat(81) })).toMatchObject({ error: "invalid", detail: "displayName" });
    expect(await W.createWebGroup(env(), WEB, { ...input, color: "rojo" })).toMatchObject({ error: "invalid", detail: "color" });
    expect(await W.createWebGroup(env({ WEB_GROUPS_WRITER: "off" }), WEB, input)).toEqual({ ok: false, error: "disabled" });
    expect(calls).toHaveLength(0);
  });

  it("sin web7_02 en la base (PostgREST no encuentra la función) es «apagada», no un fallo", async () => {
    const w = await world();
    w.answer.web_create_group = { rechazo: [404, "Could not find the function"] };
    stub(w);
    expect(await W.createWebGroup(env(), WEB, input)).toEqual({ ok: false, error: "disabled" });
  });
});

describe("añadir una persona", () => {
  const input = { id: "SplitGroup-0F8E2C1A-1111-4222-8333-444455556666", name: " Rosa ", currency: "PEN", color: "#14b8a6", displayName: "Ana" };

  it("crea el grupo de dos con una clave nueva para su sitio", async () => {
    const calls = stub(await world());
    expect(await W.createWebPerson(env(), WEB, input)).toEqual({ ok: true, status: "applied", groupId: input.id });
    expect(calls).toHaveLength(1);
    expect(calls[0]).toEqual({
      fn: "web_create_person",
      body: {
        p_group_id: input.id,
        p_name: "Rosa",
        p_currency_code: "PEN",
        p_color_hex: "#14B8A6",
        p_display_name: "Ana",
        p_person_member_key: expect.stringMatching(/^[0-9a-f]{8}-[0-9a-f-]{27}$/),
        p_key: "enc-key-unit-0123456789",
      },
    });
  });

  it("solo con el rol de la web y con nombre; sin el SQL en la base, apagada", async () => {
    const w = await world();
    w.answer.web_create_person = { rechazo: [404, "Could not find the function"] };
    const calls = stub(w);
    expect(await W.createWebPerson(env(), CONNECTOR, input)).toEqual({ ok: false, error: "role" });
    expect(await W.createWebPerson(env(), PHONE, input)).toEqual({ ok: false, error: "role" });
    expect(await W.createWebPerson(env(), WEB, { ...input, name: "x".repeat(81) })).toMatchObject({ error: "invalid", detail: "name" });
    expect(await W.createWebPerson(env(), WEB, { ...input, id: "SplitGroup-1" })).toMatchObject({ error: "invalid", detail: "id" });
    expect(calls).toHaveLength(0);
    expect(await W.createWebPerson(env(), WEB, input)).toEqual({ ok: false, error: "disabled" });
  });
});

describe("ajustes del grupo", () => {
  it("un administrador cambia nombre y color: solo viaja lo que cambia, por unidad y con un reloj", async () => {
    const calls = stub(await world());
    const r = await W.updateWebGroup(env(), WEB, { groupId: GID, name: "Viaje 2027", color: "#ff8800", icon: "airplane" }, defer, NOW);
    expect(r).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => c.fn)).toEqual(["web_update_group"]);
    const b = calls[0]!.body;
    expect(b.p_fields).toEqual({ name: { name: "Viaje 2027" } });
    expect(Object.keys(b.p_field_hlcs as object)).toEqual(["name"]);
    expect(b.p_row_hlc).toMatch(/^2026-12-18T18:00:00\.000Z-0000-[0-9a-f]{16}$/);
    expect(b.p_key).toBe("enc-key-unit-0123456789");
    expect(fanOut).toHaveBeenCalledTimes(1);
  });

  it("sin cambios no llama a la base", async () => {
    const calls = stub(await world());
    expect(await W.updateWebGroup(env(), WEB, { groupId: GID, name: "Viaje", archived: false }, defer, NOW)).toEqual({ ok: true, status: "already" });
    expect(calls).toHaveLength(0);
  });

  it("quien no administra no ajusta", async () => {
    const w = await world();
    w.members[0]!.role = "member";
    const calls = stub(w);
    expect(await W.updateWebGroup(env(), WEB, { groupId: GID, archived: true }, defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "admin" });
    expect(calls).toHaveLength(0);
  });

  it("archivado: se desarchiva, pero no se renombra", async () => {
    const w = await world();
    w.group.is_archived = true;
    const calls = stub(w);
    expect(await W.updateWebGroup(env(), WEB, { groupId: GID, name: "Otro" }, defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "archived" });
    expect(await W.updateWebGroup(env(), WEB, { groupId: GID, archived: false }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => c.body.p_fields)).toEqual([{ is_archived: { is_archived: false } }]);
  });

  // GRU-29: la regla del iPhone. Archivado no admite nada nuevo; lo que ya tiene se corrige y se borra.
  it("archivado: un pago apuntado se borra, y uno nuevo no entra", async () => {
    const w = await world();
    w.group.is_archived = true;
    w.settlements = [{ sync_id: PAY, is_confirmed: true, date: "2026-12-11T10:00:00.000Z", amount: "10.0000", currency_code: "PEN" }];
    const calls = stub(w);
    expect(await W.deleteWebSettlement(env(), WEB, { groupId: GID, id: PAY }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => c.fn)).toEqual(["web_delete_group_settlement"]);
    expect(await W.approveWebMember(env(), WEB, { groupId: GID, memberKey: "m-dani" })).toMatchObject({ error: "not_allowed", detail: "archived" });
  });
});

describe("editar un gasto", () => {
  const edit = (over: Record<string, unknown> = {}) => ({
    groupId: GID,
    id: EXP,
    editId: EDIT,
    description: "Cena con postre",
    amount: 100,
    currency: "PEN",
    paidBy: "m-beto",
    date: "2026-12-10T20:00:00.000Z",
    participants: ["m-ana", "m-beto", "m-caro"],
    ...over,
  });

  it("manda el gasto con autor y hora de la edición y cuotas que suman el importe", async () => {
    const calls = stub(await world());
    expect(await W.editWebExpense(env(), WEB, edit(), defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => c.fn)).toEqual(["web_update_group_expense"]);
    const b = calls[0]!.body;
    const f = b.p_fields as Record<string, Record<string, unknown>>;
    expect(f.gmoney).toEqual({ amount: 100, currency_code: "PEN" });
    expect(f.paid_by_member_key).toEqual({ paid_by_member_key: await ref("m-beto") });
    expect(f.split_type).toEqual({ split_type: "equal" });
    expect(f.last_edited_by_member_key).toEqual({ last_edited_by_member_key: await ref("m-ana") });
    expect(f.edited_at).toEqual({ edited_at: new Date(NOW).toISOString() });
    expect(f.created_at).toBeUndefined();
    const shares = b.p_shares as { sync_id: string; fields: { gshare: { amount: number; member_key: string; expense_id: string } } }[];
    expect(shares.map((s) => s.fields.gshare.amount)).toEqual([33.34, 33.33, 33.33]);
    expect(shares.every((s) => s.fields.gshare.expense_id === EXP)).toBe(true);
    // Ana y Beto conservan su cuota; Caro, que entra, lleva la que le daría la app.
    expect(shares.map((s) => s.sync_id)).toEqual(["s-1", "s-2", await W.appShareId(EXP, await ref("m-caro"))]);
    expect(fanOut).toHaveBeenCalledTimes(1);
  });

  it("un gasto mal escrito de un grupo archivado se corrige y se borra (GRU-29)", async () => {
    const w = await world();
    w.group.is_archived = true;
    const calls = stub(w);
    expect(await W.editWebExpense(env(), WEB, edit(), defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => c.fn)).toEqual(["web_update_group_expense", "web_delete_group_expense"]);
    // Sin web9_28 la base lo cierra: se dice que aún no se puede, no que falte un permiso.
    w.answer.web_delete_group_expense = { rechazo: [400, "yala_not_authorized"] };
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: false, error: "disabled" });
  });

  it("cuotas exactas: tienen que sumar el importe", async () => {
    const calls = stub(await world());
    const parts = [{ member: "m-ana", amount: 70 }, { member: "m-caro", amount: 30 }];
    expect(await W.editWebExpense(env(), WEB, edit({ participants: undefined, parts }), defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect((calls[0]!.body.p_fields as Record<string, unknown>).split_type).toEqual({ split_type: "exact" });
    expect(await W.editWebExpense(env(), WEB, edit({ participants: undefined, parts: [{ member: "m-ana", amount: 70 }] }), defer, NOW)).toMatchObject({ error: "invalid", detail: "parts" });
    expect(await W.editWebExpense(env(), WEB, edit({ participants: undefined, parts: [{ member: "m-dani", amount: 100 }] }), defer, NOW)).toMatchObject({ error: "invalid", detail: "parts" });
  });

  it("un reenvío del mismo intento es «ya estaba»", async () => {
    const w = await world();
    w.expenses[0] = { ...w.expenses[0], amount: "100.0000", expense_description: "Cena con postre", paid_by_member_key: await ref("m-beto"), split_type: "equal" };
    w.shares = [
      { sync_id: "s-1", expense_id: EXP, member_key: await ref("m-ana"), amount: "33.3400" },
      { sync_id: "s-2", expense_id: EXP, member_key: await ref("m-beto"), amount: "33.3300" },
      { sync_id: await W.appShareId(EXP, await ref("m-caro")), expense_id: EXP, member_key: await ref("m-caro"), amount: "33.3300" },
    ];
    const calls = stub(w);
    expect(await W.editWebExpense(env(), WEB, edit(), defer, NOW)).toEqual({ ok: true, status: "already" });
    expect(calls).toHaveLength(0);
  });

  it("ni el saldo inicial, ni un gasto que no está, ni una divisa que Yala no tiene", async () => {
    const w = await world();
    const calls = stub(w);
    expect(await W.editWebExpense(env(), WEB, edit({ id: PAY }), defer, NOW)).toEqual({ ok: false, error: "not_found" });
    expect(await W.editWebExpense(env(), WEB, edit({ currency: "XXX" }), defer, NOW)).toMatchObject({ error: "invalid", detail: "currency" });
    expect(await W.editWebExpense(env(), WEB, edit({ paidBy: "m-dani" }), defer, NOW)).toMatchObject({ error: "invalid", detail: "paidBy" });
    w.expenses[0]!.is_opening_balance = true;
    expect(await W.editWebExpense(env(), WEB, edit(), defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "opening" });
    expect(calls).toHaveLength(0);
  });

  it("un reloj de otro teléfono más nuevo: la base aborta y la web lo dice como conflicto", async () => {
    const w = await world();
    w.answer.web_update_group_expense = { rechazo: [400, "yala_conflict"] };
    stub(w);
    expect(await W.editWebExpense(env(), WEB, edit(), defer, NOW)).toEqual({ ok: false, error: "conflict" });
    expect(fanOut).not.toHaveBeenCalled();
  });
});

describe("borrar gastos y pagos", () => {
  it("un gasto: su función con el reloj, y aviso al grupo", async () => {
    const calls = stub(await world());
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls).toEqual([{ fn: "web_delete_group_expense", body: { p_group_id: GID, p_expense_id: EXP, p_row_hlc: expect.stringMatching(/^2026-12-18T18:00:00\.000Z-0000-/) } }]);
    expect(fanOut).toHaveBeenCalledTimes(1);
  });

  it("no si un pago confirmado del grupo es de la misma fecha o posterior (regla de la app)", async () => {
    const w = await world();
    w.settlements = [{ sync_id: PAY, is_confirmed: true, date: "2026-12-11T10:00:00.000Z", amount: "10", currency_code: "PEN" }];
    const calls = stub(w);
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "locked" });
    expect(calls).toHaveLength(0);
    // Uno sin confirmar, o anterior al gasto, no lo bloquea.
    w.settlements = [
      { sync_id: PAY, is_confirmed: false, date: "2026-12-11T10:00:00.000Z" },
      { sync_id: EDIT, is_confirmed: true, date: "2026-12-01T10:00:00.000Z" },
    ];
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: true, status: "applied" });
  });

  it("la base también lo bloquea, y su motivo llega igual", async () => {
    const w = await world();
    w.answer.web_delete_group_expense = { rechazo: [400, "yala_expense_locked"] };
    stub(w);
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "locked" });
  });

  it("un gasto que ya no está es «ya estaba»; el saldo inicial no se borra", async () => {
    const w = await world();
    const calls = stub(w);
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: PAY }, defer, NOW)).toEqual({ ok: true, status: "already" });
    w.expenses[0]!.is_opening_balance = true;
    expect(await W.deleteWebExpense(env(), WEB, { groupId: GID, id: EXP }, defer, NOW)).toEqual({ ok: false, error: "not_allowed", detail: "opening" });
    expect(calls).toHaveLength(0);
  });

  it("un pago: cualquier miembro activo", async () => {
    const w = await world();
    w.members[0]!.role = "member";
    w.settlements = [{ sync_id: PAY, is_confirmed: true, date: "2026-12-11T10:00:00.000Z", amount: "10.0000", currency_code: "PEN" }];
    const calls = stub(w);
    expect(await W.deleteWebSettlement(env(), WEB, { groupId: GID, id: PAY }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(calls[0]!.fn).toBe("web_delete_group_settlement");
    expect(calls[0]!.body.p_sync_id).toBe(PAY);
  });
});

describe("miembros", () => {
  it("aprobar una solicitud pendiente (administrador)", async () => {
    const calls = stub(await world());
    expect(await W.approveWebMember(env(), WEB, { groupId: GID, memberKey: "m-dani" })).toEqual({ ok: true, status: "applied" });
    expect(calls).toEqual([{ fn: "web_approve_group_member", body: { p_group_id: GID, p_member_key: "m-dani" } }]);
    expect(await W.approveWebMember(env(), WEB, { groupId: GID, memberKey: "m-beto" })).toEqual({ ok: true, status: "already" });
    expect(await W.approveWebMember(env(), WEB, { groupId: GID, memberKey: "m-zoe" })).toEqual({ ok: false, error: "not_found" });
  });

  it("quitar: no a uno mismo; al dueño lo frena la base", async () => {
    const w = await world();
    const calls = stub(w);
    expect(await W.removeWebMember(env(), WEB, { groupId: GID, memberKey: "m-ana" })).toEqual({ ok: false, error: "not_allowed", detail: "self" });
    expect(calls).toHaveLength(0);
    expect(await W.removeWebMember(env(), WEB, { groupId: GID, memberKey: "m-beto" })).toEqual({ ok: true, status: "applied" });
    w.answer.web_remove_group_member = { rechazo: [400, "yala_cannot_remove_owner"] };
    expect(await W.removeWebMember(env(), WEB, { groupId: GID, memberKey: "m-caro" })).toEqual({ ok: false, error: "not_allowed", detail: "owner" });
  });

  it("un miembro sin administrar no aprueba ni quita", async () => {
    const w = await world();
    w.members[0]!.role = "member";
    const calls = stub(w);
    expect(await W.approveWebMember(env(), WEB, { groupId: GID, memberKey: "m-dani" })).toEqual({ ok: false, error: "not_allowed", detail: "admin" });
    expect(await W.removeWebMember(env(), WEB, { groupId: GID, memberKey: "m-beto" })).toEqual({ ok: false, error: "not_allowed", detail: "admin" });
    expect(calls).toHaveLength(0);
  });

  it("salir, también de un grupo archivado; el dueño no sale", async () => {
    const w = await world();
    w.group.is_archived = true;
    const calls = stub(w);
    expect(await W.leaveWebGroup(env(), WEB, GID)).toEqual({ ok: true, status: "applied" });
    expect(calls).toEqual([{ fn: "web_leave_group", body: { p_group_id: GID } }]);
    w.answer.web_leave_group = { rechazo: [400, "yala_owner_cannot_leave"] };
    expect(await W.leaveWebGroup(env(), WEB, GID)).toEqual({ ok: false, error: "not_allowed", detail: "owner" });
  });

  it("mi nombre en el grupo, con la llave (va cifrado)", async () => {
    const calls = stub(await world());
    expect(await W.renameWebMember(env(), WEB, { groupId: GID, name: "Ana" })).toEqual({ ok: true, status: "already" });
    expect(await W.renameWebMember(env(), WEB, { groupId: GID, name: "  " })).toMatchObject({ error: "invalid", detail: "name" });
    expect(await W.renameWebMember(env(), WEB, { groupId: GID, name: "Anita" })).toEqual({ ok: true, status: "applied" });
    expect(calls).toEqual([{ fn: "web_update_group_member_name", body: { p_group_id: GID, p_display_name: "Anita", p_key: "enc-key-unit-0123456789" } }]);
  });
});

describe("enlaces de invitación", () => {
  it("la lista trae la URL con el formato de la app", async () => {
    const w = await world();
    w.answer.web_list_group_invites = [
      { token: TOKEN, created_at: "2026-12-17T10:00:00Z", expires_at: "2026-12-24T10:00:00Z", uses: 2, max_uses: 20 },
      { token: "no-es-un-token", created_at: "2026-12-17T10:00:00Z" },
    ];
    const calls = stub(w);
    const r = await W.listWebInvites(env(), WEB, GID);
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.invites).toHaveLength(1);
    expect(r.invites[0]).toMatchObject({ token: TOKEN, uses: 2, maxUses: 20, expiresAt: "2026-12-24T10:00:00Z" });
    expect(new URL(r.invites[0]!.url).searchParams.get("t")).toBe(TOKEN);
    expect(calls[0]).toEqual({ fn: "web_list_group_invites", body: { p_group_id: GID } });
  });

  it("revocar: un token bien formado, del grupo, por un administrador", async () => {
    const w = await world();
    const calls = stub(w);
    expect(await W.revokeWebInvite(env(), WEB, { groupId: GID, token: "x" })).toMatchObject({ error: "invalid", detail: "token" });
    expect(await W.revokeWebInvite(env(), WEB, { groupId: GID, token: TOKEN })).toEqual({ ok: true, status: "applied" });
    expect(calls).toEqual([{ fn: "web_revoke_group_invite", body: { p_group_id: GID, p_token: TOKEN } }]);
    w.answer.web_revoke_group_invite = { rechazo: [400, "yala_invalid_invite"] };
    expect(await W.revokeWebInvite(env(), WEB, { groupId: GID, token: TOKEN })).toEqual({ ok: false, error: "not_found" });
    w.members[0]!.role = "member";
    expect(await W.listWebInvites(env(), WEB, GID)).toEqual({ ok: false, error: "not_allowed", detail: "admin" });
  });
});

describe("la entrada no admite otros tokens", () => {
  it("ni el del conector ni el del iPhone llegan a la base en ninguna operación", async () => {
    const calls = stub(await world());
    for (const tok of [CONNECTOR, PHONE, "basura"]) {
      const rs = await Promise.all([
        W.updateWebGroup(env(), tok, { groupId: GID, archived: true }, defer, NOW),
        W.deleteWebExpense(env(), tok, { groupId: GID, id: EXP }, defer, NOW),
        W.deleteWebSettlement(env(), tok, { groupId: GID, id: PAY }, defer, NOW),
        W.approveWebMember(env(), tok, { groupId: GID, memberKey: "m-dani" }),
        W.removeWebMember(env(), tok, { groupId: GID, memberKey: "m-beto" }),
        W.leaveWebGroup(env(), tok, GID),
        W.renameWebMember(env(), tok, { groupId: GID, name: "Otra" }),
        W.listWebInvites(env(), tok, GID),
        W.revokeWebInvite(env(), tok, { groupId: GID, token: TOKEN }),
      ]);
      for (const r of rs) expect(r.ok).toBe(false);
    }
    expect(calls).toHaveLength(0);
  });
});
