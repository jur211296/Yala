/**
 * YAL-857 · los préstamos con personas que el gateway deja escribir desde la web: «Le presté», «Me prestó» y la fecha para
 * devolver. Unit OFFLINE, con el molde de `paridad2-grupos/escribir.test.ts`. La base se prueba en
 * `webapp/test/paridad2-prestamos-personas/sql`.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";

const SUB = "11111111-2222-3333-4444-555555555555";
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const WEB = `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role: "yala_web" })}.firma`;
vi.mock("../../src/sync/userauth", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../../src/sync/userauth")>()),
  verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === WEB ? { sub: SUB, token } : null)),
}));
vi.mock("../../src/groups/routes", () => ({ fanOutGroupPush: async () => {} }));
const W = await import("../../src/web/groupsWriter");

const GID = "SplitGroup-0000aaaa";
const PRESTAMO = "0f8e2c1a-2222-4222-8333-444455556666";
const NUEVO = "0f8e2c1a-1111-4222-8333-444455557777";
const NOW = Date.UTC(2026, 11, 29, 18, 0, 0);
const FECHA = "2026-12-28T17:00:00.000Z";
const DEVUELVE = "2027-01-15T17:00:00.000Z";
const env = { ENVIRONMENT: "staging", SUPABASE_URL: "https://w.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100", GROUPS_ENC_KEY: "k-0123456789", WEB_GROUPS_READER: "on", WEB_GROUPS_WRITER: "on" } as unknown as Env;
type Fila = Record<string, unknown>;
type Llamada = { fn: string; body: { p_fields: Record<string, Fila>; p_due_date?: string | null } };

/** Ana (quien llama) y Diego en su grupo de dos. */
async function mundo(o: { persona?: boolean; pago?: Fila; respuesta?: () => Response } = {}): Promise<Llamada[]> {
  const llamadas: Llamada[] = [];
  const filas: Record<string, Fila[]> = {
    split_groups: [{ group_id: GID, name: "Diego", currency_code: "PEN", is_archived: false, is_person: o.persona ?? true }],
    group_members: [
      { member_key: "m-ana", user_id: SUB, display_name: "Ana", role: "admin", status: "active" },
      { member_key: "m-diego", user_id: null, display_name: "Diego", role: "member", status: "active" },
      { member_key: "m-rosa", user_id: null, display_name: "Rosa", role: "member", status: "active" },
    ],
    split_expenses: [],
    split_shares: [],
    split_settlements: [{ sync_id: PRESTAMO, from_member_key: await appMemberRef(GID, "m-ana"), to_member_key: await appMemberRef(GID, "m-diego"), amount: "500.0000", currency_code: "PEN", date: FECHA, is_confirmed: true, is_loan: true, loan_due_date: null, ...o.pago }],
  };
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: "m-ana" }]);
    const fn = url.split("/rpc/")[1] ?? "";
    if (fn.startsWith("groups_pull_rows_")) return Response.json(filas[fn.slice("groups_pull_rows_".length)]);
    llamadas.push({ fn, body: JSON.parse(String(init?.body)) });
    return o.respuesta?.() ?? Response.json({ noop: false });
  }));
  return llamadas;
}
const defer = vi.fn();
afterEach(() => vi.unstubAllGlobals());

describe("apuntar un préstamo", () => {
  const leDi = { groupId: GID, id: NUEVO, from: "m-ana", to: "m-diego", amount: 500, currency: "PEN", date: FECHA };

  it("«Le presté» y «Me prestó»: un pago confirmado con su marca y su fecha", async () => {
    const ll = await mundo();
    expect(await W.addWebLoan(env, WEB, { ...leDi, dueDate: DEVUELVE, note: "Para el pasaje" }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(await W.addWebLoan(env, WEB, { ...leDi, from: "m-diego", to: "m-ana" }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(ll.map((c) => c.fn)).toEqual(["web_add_group_settlement", "web_add_group_settlement"]);
    const [a, b] = ll.map((c) => c.body.p_fields);
    expect(a).toMatchObject({ is_loan: { is_loan: true }, loan_due_date: { loan_due_date: DEVUELVE }, is_confirmed: { is_confirmed: true }, note: { note: "Para el pasaje" } });
    expect(a!.from_member_key).toEqual({ from_member_key: await appMemberRef(GID, "m-ana") });
    expect(b).toMatchObject({ is_loan: { is_loan: true }, loan_due_date: { loan_due_date: null } });
    expect(b!.from_member_key).toEqual({ from_member_key: await appMemberRef(GID, "m-diego") });
  });

  it("un abono es un pago normal: no lleva la marca", async () => {
    const ll = await mundo();
    await W.addWebSettlement(env, WEB, { ...leDi, from: "m-diego", to: "m-ana", amount: 200 }, defer, NOW);
    expect(ll[0]!.body.p_fields).not.toHaveProperty("is_loan");
  });

  it("solo entre tú y la persona, y en su grupo de dos", async () => {
    const enGrupo = await mundo({ persona: false });
    expect(await W.addWebLoan(env, WEB, leDi, defer, NOW)).toMatchObject({ error: "not_allowed", detail: "person" });
    expect(enGrupo).toEqual([]);
    const ajeno = await mundo();
    expect(await W.addWebLoan(env, WEB, { ...leDi, from: "m-rosa" }, defer, NOW)).toMatchObject({ error: "not_allowed", detail: "person" });
    expect(ajeno).toEqual([]);
  });

  it("la fecha para devolver no va antes del préstamo", async () => {
    const ll = await mundo();
    for (const dueDate of ["2026-12-01T17:00:00.000Z", "mañana", "2200-01-01T00:00:00.000Z"]) {
      expect(await W.addWebLoan(env, WEB, { ...leDi, dueDate }, defer, NOW)).toMatchObject({ error: "invalid", detail: "dueDate" });
    }
    expect(ll).toEqual([]);
  });
});

describe("mover la fecha", () => {
  const mover = { groupId: GID, id: PRESTAMO, dueDate: DEVUELVE as string | null };

  it("quien prestó la cambia o la quita", async () => {
    const ll = await mundo();
    expect(await W.updateWebLoanDate(env, WEB, mover, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(await W.updateWebLoanDate(env, WEB, { ...mover, dueDate: null }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(ll.map((c) => [c.fn, c.body.p_due_date])).toEqual([["web_update_group_loan_date", DEVUELVE], ["web_update_group_loan_date", null]]);
  });

  it("a quien le prestaron, no; un pago normal, tampoco; uno que no está, no existe", async () => {
    let ll = await mundo({ pago: { from_member_key: await appMemberRef(GID, "m-diego"), to_member_key: await appMemberRef(GID, "m-ana") } });
    expect(await W.updateWebLoanDate(env, WEB, mover, defer, NOW)).toMatchObject({ error: "not_allowed", detail: "lender" });
    expect(ll).toEqual([]);
    ll = await mundo({ pago: { is_loan: false } });
    expect(await W.updateWebLoanDate(env, WEB, mover, defer, NOW)).toMatchObject({ error: "not_allowed", detail: "lender" });
    expect(await W.updateWebLoanDate(env, WEB, { ...mover, id: NUEVO }, defer, NOW)).toMatchObject({ error: "not_found" });
    expect(ll).toEqual([]);
  });

  it("sin web9_16 en la base, escritura apagada", async () => {
    await mundo({ respuesta: () => Response.json({ code: "PGRST202" }, { status: 404 }) });
    expect(await W.updateWebLoanDate(env, WEB, mover, defer, NOW)).toMatchObject({ error: "disabled" });
  });
});
