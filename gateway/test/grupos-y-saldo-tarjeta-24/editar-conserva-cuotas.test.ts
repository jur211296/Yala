/**
 * Yala web edita un gasto de grupo a la vez que otra persona (YAL-748): cada persona conserva la fila de su cuota, como en la
 * app, así que un iPhone que editó sin conexión escribe en las mismas y no quedan dos juegos. Unit OFFLINE, molde de
 * `web-groups-writer.test.ts`. El comportamiento de la base (`web8_03`) lo prueba
 * `webapp/test/paridad/sql/grupos_gestion.sh`; el de la app, `YalaTests/GruposYSaldoTarjeta24/RepartosEditadosALaVezTests`.
 */
import { createHash } from "node:crypto";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";

const SUB = "11111111-2222-3333-4444-555555555555";
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const WEB = `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role: "yala_web" })}.firma`;

vi.mock("../../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../../src/sync/userauth")>();
  return { ...actual, verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === WEB ? { sub: SUB, token } : null)) };
});
const fanOut = vi.fn(async () => {});
vi.mock("../../src/groups/routes", () => ({ fanOutGroupPush: (...a: unknown[]) => fanOut(...(a as [])) }));

const W = await import("../../src/web/groupsWriter");

const GID = "SplitGroup-0000aaaa";
const EXP = "0f8e2c1a-1111-4222-8333-444455556666";
const EDIT = "0f8e2c1a-3333-4222-8333-444455556666";
const NOW = Date.UTC(2026, 11, 24, 18, 0, 0);
const ref = (key: string) => appMemberRef(GID, key);
const env = {
  ENVIRONMENT: "staging",
  SUPABASE_URL: "https://web-writer.local",
  SUPABASE_ANON_KEY: "anon",
  GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
  GROUPS_ENC_KEY: "enc-key-unit-0123456789",
  WEB_GROUPS_READER: "on",
  WEB_GROUPS_WRITER: "on",
} as unknown as Env;

interface Cuota { sync_id: string; member_key: string; amount: number }
interface Mundo { expense: Record<string, unknown>; shares: Record<string, unknown>[]; sinWeb8_03?: boolean }

async function mundo(): Promise<Mundo> {
  return {
    expense: { sync_id: EXP, currency_code: "PEN", amount: "90.0000", expense_description: "Cena", date: "2026-12-10T20:00:00.000Z", paid_by_member_key: await ref("m-ana"), split_type: "equal", is_opening_balance: false },
    shares: [
      { sync_id: "00000000-0000-4000-8000-00000000000a", expense_id: EXP, member_key: await ref("m-ana"), amount: "45.0000" },
      { sync_id: "00000000-0000-4000-8000-00000000000b", expense_id: EXP, member_key: await ref("m-beto"), amount: "45.0000" },
      { sync_id: "00000000-0000-4000-8000-0000000000ff", expense_id: "0f8e2c1a-9999-4222-8333-444455556666", member_key: await ref("m-caro"), amount: "5.0000" },
    ],
  };
}

/** PostgREST de mentira: aplica la edición como `web_update_group_expense`, con las reglas del id de web8_03 o las de antes. */
function base(m: Mundo): Cuota[][] {
  const intentos: Cuota[][] = [];
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    const body = init?.body ? (JSON.parse(String(init.body)) as Record<string, unknown>) : {};
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: "m-ana" }]);
    const fn = url.split("/rpc/")[1] ?? "";
    if (fn === "groups_pull_rows_split_groups") return Response.json([{ group_id: GID, name: "Viaje", currency_code: "PEN", is_archived: false }]);
    if (fn === "groups_pull_rows_group_members") return Response.json(["m-ana", "m-beto", "m-caro"].map((k) => ({ member_key: k, user_id: k === "m-ana" ? SUB : k, display_name: k, role: "member", status: "active" })));
    if (fn === "groups_pull_rows_split_expenses") return Response.json([m.expense]);
    if (fn === "groups_pull_rows_split_shares") return Response.json(m.shares);
    if (fn === "groups_pull_rows_split_settlements") return Response.json([]);
    if (fn !== "web_update_group_expense") throw new Error(`llamada inesperada: ${fn}`);
    const cuotas = (body.p_shares as { sync_id: string; fields: { gshare: Omit<Cuota, "sync_id"> } }[]).map((s) => ({ sync_id: s.sync_id, ...s.fields.gshare }));
    intentos.push(cuotas);
    const mal = cuotas.some((c) => m.shares.some((s) => s.sync_id === c.sync_id && (m.sinWeb8_03 || s.expense_id !== EXP || s.member_key !== c.member_key)));
    if (mal) return new Response(JSON.stringify({ code: "P0001", message: "yala_bad_request" }), { status: 400 });
    const f = body.p_fields as Record<string, Record<string, unknown>>;
    m.expense = { ...m.expense, ...f.gmoney, ...f.expense_description, ...f.date, ...f.paid_by_member_key, ...f.split_type };
    m.shares = [...m.shares.filter((s) => s.expense_id !== EXP), ...cuotas.map((c) => ({ ...c }))];
    return Response.json({ noop: false });
  }));
  return intentos;
}

const defer = vi.fn();
const editar = (over: Record<string, unknown> = {}) =>
  W.editWebExpense(env, WEB, {
    groupId: GID, id: EXP, editId: EDIT, description: "Cena", amount: 90, currency: "PEN", paidBy: "m-ana", date: "2026-12-10T20:00:00.000Z",
    parts: [{ member: "m-ana", amount: 60 }, { member: "m-beto", amount: 30 }], ...over,
  } as unknown as Parameters<typeof W.editWebExpense>[2], defer, NOW);

beforeEach(() => fanOut.mockClear());
afterEach(() => vi.unstubAllGlobals());

describe("editar un gasto desde la web conserva la cuota de cada persona", () => {
  it("las dos cuotas siguen en su fila, con el importe nuevo", async () => {
    const intentos = base(await mundo());
    expect(await editar()).toEqual({ ok: true, status: "applied" });
    expect(intentos).toHaveLength(1);
    expect(intentos[0]!.map((c) => [c.sync_id.slice(-1), c.amount])).toEqual([["a", 60], ["b", 30]]);
  });

  it("quien entra lleva el id que le daría la app, y quien sale pierde el suyo", async () => {
    const m = await mundo();
    const intentos = base(m);
    expect(await editar({ parts: [{ member: "m-ana", amount: 50 }, { member: "m-caro", amount: 40 }] })).toEqual({ ok: true, status: "applied" });
    // `GroupUserIdentityService.deterministicUUID(namespace: "SplitShare", name: "<GASTO>:<miembro>")`.
    const h = createHash("sha256").update(`SplitShare:${EXP.toUpperCase()}:${await ref("m-caro")}`).digest("hex");
    const deLaApp = `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`;
    expect(intentos[0]!.map((c) => c.sync_id)).toEqual(["00000000-0000-4000-8000-00000000000a", deLaApp]);
    expect(m.shares.filter((s) => s.expense_id === EXP)).toHaveLength(2);
  });

  it("el id de quien entra es el de la app: el mismo valor fijo en `RepartosEditadosALaVezTests`", async () => {
    expect(await W.appShareId("0f8e2c1a-1111-4222-8333-444455556666", "AAAAAAAA-0000-4000-8000-000000000001")).toBe("7992de9b-5c81-f08e-6688-9061db8f0d1b");
  });

  it("con dos cuotas de la misma persona se queda la de menor id, y la otra se va", async () => {
    const m = await mundo();
    m.shares.unshift({ sync_id: "00000000-0000-4000-8000-00000000000c", expense_id: EXP, member_key: await ref("m-ana"), amount: "45.0000" });
    const intentos = base(m);
    expect(await editar()).toEqual({ ok: true, status: "applied" });
    expect(intentos[0]!.map((c) => c.sync_id.slice(-1))).toEqual(["a", "b"]);
    expect(m.shares.filter((s) => s.expense_id === EXP).reduce((t, s) => t + Number(s.amount), 0)).toBe(90);
  });

  it("un reenvío es «ya estaba»; otra edición sobre las mismas cuotas, no", async () => {
    const intentos = base(await mundo());
    await editar();
    expect(await editar()).toEqual({ ok: true, status: "already" });
    expect(intentos).toHaveLength(1);
    expect(await editar({ description: "Cena con postre" })).toEqual({ ok: true, status: "applied" });
    expect(await editar({ description: "Cena con postre", paidBy: "m-beto" })).toEqual({ ok: true, status: "applied" });
    expect(await editar({ description: "Cena con postre", paidBy: "m-beto", parts: [{ member: "m-ana", amount: 45 }, { member: "m-beto", amount: 45 }] })).toEqual({ ok: true, status: "applied" });
    expect(intentos).toHaveLength(4);
  });

  it("con la base sin web8_03 reintenta con cuotas nuevas, y el gasto se guarda igual", async () => {
    const m = await mundo();
    m.sinWeb8_03 = true;
    const intentos = base(m);
    expect(await editar()).toEqual({ ok: true, status: "applied" });
    expect(intentos).toHaveLength(2);
    expect(intentos[1]!.map((c) => c.sync_id)).toEqual([await W.shareId(`${EXP}|edit|${EDIT}`, "m-ana"), await W.shareId(`${EXP}|edit|${EDIT}`, "m-beto")]);
    expect(fanOut).toHaveBeenCalledTimes(1);
  });
});
