/**
 * YAL-850 · pasar un registro tuyo a un grupo desde la web: lo que el gateway arma y cómo dice que no se pudo. Las reglas de qué
 * registro se puede pasar viven en la base (`webapp/test/paridad2-registros-acciones/sql/correr.sh`).
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";

const SUB = "11111111-2222-3333-4444-555555555555";
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const WEB = `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role: "yala_web" })}.firma`;
vi.mock("../../src/sync/userauth", async (original) => ({ ...(await original<typeof import("../../src/sync/userauth")>()), verifyUserToken: vi.fn(async (_e: Env, token: string) => (token === WEB ? { sub: SUB, token } : null)) }));
const fanOut = vi.fn(async () => {});
vi.mock("../../src/groups/routes", () => ({ fanOutGroupPush: (...a: unknown[]) => fanOut(...(a as [])) }));
const { moveWebRecord } = await import("../../src/web/groupsWriter");

const GID = "SplitGroup-0000aaaa";
const GASTO = "0f8e2c1a-1111-4222-8333-444455556666";
const REGISTRO = "0f8e2c1a-3333-4222-8333-444455556666";
const NOW = Date.UTC(2026, 11, 29, 18, 0, 0);
const env = { ENVIRONMENT: "staging", SUPABASE_URL: "https://web-writer.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100", GROUPS_ENC_KEY: "enc-key-unit-0123456789", WEB_GROUPS_READER: "on", WEB_GROUPS_WRITER: "on" } as unknown as Env;

type Cuerpo = Record<string, any>;
function base(respuesta: () => Response, gastos: object[] = []): Cuerpo[] {
  const llamadas: Cuerpo[] = [];
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: "m-ana" }]);
    const fn = url.split("/rpc/")[1];
    if (fn === "groups_pull_rows_split_groups") return Response.json([{ group_id: GID, name: "Viaje", currency_code: "PEN", is_archived: false }]);
    if (fn === "groups_pull_rows_group_members") return Response.json([{ member_key: "m-ana", user_id: SUB, display_name: "Ana", status: "active" }, { member_key: "m-beto", user_id: "b", display_name: "Beto", status: "active" }]);
    if (fn === "groups_pull_rows_split_expenses") return Response.json(gastos);
    if (fn?.startsWith("groups_pull_rows_")) return Response.json([]);
    llamadas.push({ fn, ...(JSON.parse(String(init?.body)) as object) });
    return respuesta();
  }));
  return llamadas;
}
const pedir = (over: object = {}) =>
  moveWebRecord(env, WEB, { groupId: GID, id: GASTO, record: REGISTRO, description: "Cena", category: "Restaurantes", amount: 90, currency: "PEN", date: "2026-12-10T17:00:00.123Z", participants: ["m-ana", "m-beto"], ...over }, vi.fn(), NOW);
const bien = () => Response.json({ op: "upsert", noop: false, loan: true });
const mal = (message: string, status = 400) => () => Response.json({ code: "P0001", message }, { status });

beforeEach(() => fanOut.mockClear());
afterEach(() => vi.unstubAllGlobals());

describe("pasar un registro a un grupo (REG-19)", () => {
  it("el gasto y el enlace del registro viajan en una sola llamada, pagado por quien lo pasa", async () => {
    const llamadas = base(bien);
    expect(await pedir()).toEqual({ ok: true, status: "applied" });
    expect(llamadas).toHaveLength(1);
    const l = llamadas[0]!;
    expect(l).toMatchObject({ fn: "web_move_record_to_group", p_group_id: GID, p_expense_id: GASTO, p_record_id: REGISTRO });
    expect(l.p_loan_id).toMatch(/^[0-9a-f-]{36}$/);
    expect(l.p_fields.gmoney).toEqual({ amount: 90, currency_code: "PEN" });
    expect(l.p_fields.date.date).toBe("2026-12-10T17:00:00.123Z");
    expect(l.p_fields.paid_by_member_key.paid_by_member_key).toBe(await appMemberRef(GID, "m-ana"));
    expect(l.p_fields.subcategory_name.subcategory_name).toBe("Restaurantes");
    expect(l.p_shares.map((s: Cuerpo) => s.fields.gshare.amount)).toEqual([45, 45]);
    expect(fanOut).toHaveBeenCalledTimes(1);
  });

  it("un registro en otra moneda que la del grupo también pasa, como en la app", async () => {
    const llamadas = base(bien);
    expect(await pedir({ currency: "USD" })).toEqual({ ok: true, status: "applied" });
    expect(llamadas[0]!.p_fields.gmoney.currency_code).toBe("USD");
  });

  it("que el gasto ya esté no basta: lo decide la base, que mira si el registro es el suyo", async () => {
    const llamadas = base(() => Response.json({ op: "upsert", noop: true, reason: "exists" }), [{ sync_id: GASTO, currency_code: "PEN" }]);
    expect(await pedir()).toEqual({ ok: true, status: "already" });
    expect(llamadas).toHaveLength(1);
    expect(fanOut).not.toHaveBeenCalled();
  });

  it("dice por qué no se pudo", async () => {
    for (const [respuesta, error] of [
      [mal("yala_not_allowed"), { error: "not_allowed", detail: "record" }],
      [mal("yala_not_found"), { error: "not_found" }],
      [mal("yala_conflict"), { error: "conflict" }],
      [mal("yala_bad_request"), { error: "invalid", detail: "record" }],
      [mal("no existe la función", 404), { error: "disabled" }],
      [mal("caída", 500), { error: "upstream" }],
    ] as const) {
      base(respuesta);
      expect(await pedir()).toEqual({ ok: false, ...error });
    }
  });

  it("sin un registro válido no llega a la base", async () => {
    const llamadas = base(bien);
    expect(await pedir({ record: "x" })).toEqual({ ok: false, error: "invalid", detail: "record" });
    expect(await pedir({ participants: ["m-ana", "m-otro"] })).toMatchObject({ ok: false, detail: "participants" });
    expect(llamadas).toHaveLength(0);
  });
});
