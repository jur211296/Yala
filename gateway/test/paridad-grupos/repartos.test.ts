/**
 * Lo que el gateway guarda de un gasto de grupo hecho o corregido en Yala web, para que los repartos no cambien (YAL-824):
 * el céntimo que sobra va a quien lo pone la app (GRU-01), corregir la descripción no recalcula las partes (GRU-03) y quien
 * salió del grupo conserva la suya (GRU-04). Unit OFFLINE, molde de `editar-conserva-cuotas.test.ts`. Lo que admite la base lo
 * prueba `webapp/test/paridad/sql/grupos_gestion.sh` (web9_04); la página, `webapp/test/paridad-grupos/`.
 */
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

const GID = "SplitGroup-0000bbbb";
const EXP = "0f8e2c1a-1111-4222-8333-444455556666";
const NOW = Date.UTC(2026, 11, 29, 18, 0, 0);
const DIA = "2026-12-10T20:00:00.000Z";
const env = {
  ENVIRONMENT: "staging", SUPABASE_URL: "https://web-writer.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
  GROUPS_ENC_KEY: "enc-key-unit-0123456789", WEB_GROUPS_READER: "on", WEB_GROUPS_WRITER: "on",
} as unknown as Env;
const NOMBRE: Record<string, string> = { "m-1": "Carla", "m-2": "bruno", "m-3": "Ana", "m-4": "Diego" };
const [CARLA, BRUNO, ANA, DIEGO] = ["m-1", "m-2", "m-3", "m-4"] as const;
const ref = (key: string) => appMemberRef(GID, key);

interface Envio { fields: Record<string, Record<string, unknown>>; partes: Record<string, number>; ids: string[] }
interface Gasto { importe: number; paga: string; partes: [string, number][]; tipo?: string }

/** El grupo (eres Carla), con un gasto si se pasa, y lo que llega a la base. `rechaza`: la base sin web9_04. */
async function base(estados: Record<string, string> = {}, gasto?: Gasto, rechaza = false): Promise<Envio[]> {
  const envios: Envio[] = [];
  const nombre = new Map(await Promise.all(Object.keys(NOMBRE).map(async (k) => [await ref(k), NOMBRE[k]!] as const)));
  const expenses = gasto ? [{ sync_id: EXP, currency_code: "PEN", amount: gasto.importe.toFixed(4), expense_description: "Taxi", date: DIA, paid_by_member_key: await ref(gasto.paga), split_type: gasto.tipo ?? "equal", is_opening_balance: false }] : [];
  const shares = await Promise.all((gasto?.partes ?? []).map(async ([k, x], i) => ({ sync_id: `00000000-0000-4000-8000-00000000000${i}`, expense_id: EXP, member_key: await ref(k), amount: x.toFixed(4) })));
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: CARLA }]);
    const fn = url.split("/rpc/")[1] ?? "";
    if (fn === "groups_pull_rows_split_groups") return Response.json([{ group_id: GID, name: "Viaje", currency_code: "PEN", is_archived: false }]);
    if (fn === "groups_pull_rows_group_members") return Response.json(Object.keys(NOMBRE).map((k) => ({ member_key: k, user_id: k === CARLA ? SUB : k, display_name: NOMBRE[k], role: "member", status: estados[k] ?? "active" })));
    if (fn === "groups_pull_rows_split_expenses") return Response.json(expenses);
    if (fn === "groups_pull_rows_split_shares") return Response.json(shares);
    if (fn === "groups_pull_rows_split_settlements") return Response.json([]);
    if (fn !== "web_update_group_expense" && fn !== "web_add_group_expense") throw new Error(`llamada inesperada: ${fn}`);
    const b = JSON.parse(String(init?.body)) as { p_fields: Envio["fields"]; p_shares: { sync_id: string; fields: { gshare: { member_key: string; amount: number } } }[] };
    envios.push({ fields: b.p_fields, ids: b.p_shares.map((s) => s.sync_id), partes: Object.fromEntries(b.p_shares.map((s) => [nombre.get(s.fields.gshare.member_key)!, s.fields.gshare.amount])) });
    if (rechaza) return new Response(JSON.stringify({ code: "P0001", message: "yala_bad_request" }), { status: 400 });
    return Response.json({ noop: false });
  }));
  return envios;
}

const defer = vi.fn();
const anadir = (over: Record<string, unknown>) =>
  W.addWebExpense(env, WEB, { groupId: GID, id: EXP, description: "Taxi", amount: 10, currency: "PEN", paidBy: CARLA, date: DIA, ...over } as unknown as Parameters<typeof W.addWebExpense>[2], defer, NOW);
const editar = (over: Record<string, unknown>) =>
  W.editWebExpense(env, WEB, { groupId: GID, id: EXP, editId: "0f8e2c1a-3333-4222-8333-444455556666", description: "Taxi aeropuerto", amount: 10, currency: "PEN", paidBy: CARLA, date: DIA, ...over } as unknown as Parameters<typeof W.editWebExpense>[2], defer, NOW);

beforeEach(() => fanOut.mockClear());
afterEach(() => vi.unstubAllGlobals());

const taxi: Gasto = { importe: 10, paga: CARLA, partes: [[ANA, 3.34], [BRUNO, 3.33], [CARLA, 3.33]] };
const hotel: Gasto = { importe: 90, paga: ANA, partes: [[ANA, 30], [BRUNO, 30], [CARLA, 30]] };

describe("GRU-01 · el céntimo que sobra, a quien lo pone la app", () => {
  it("S/ 10.00 entre tres, lo mande como lo mande la página: 3.34 para Ana", async () => {
    for (const participants of [[CARLA, ANA, BRUNO], [CARLA, BRUNO, ANA], [ANA, BRUNO, CARLA]]) {
      const envios = await base();
      expect(await anadir({ participants })).toEqual({ ok: true, status: "applied" });
      expect(envios[0]!.partes).toEqual({ Ana: 3.34, bruno: 3.33, Carla: 3.33 });
    }
  });

  it("y al cambiar el importe de un gasto", async () => {
    const envios = await base({}, taxi);
    expect(await editar({ amount: 20, participants: [CARLA, ANA, BRUNO] })).toEqual({ ok: true, status: "applied" });
    expect(envios[0]!.partes).toEqual({ Ana: 6.67, bruno: 6.67, Carla: 6.66 });
    expect(envios[0]!.fields.split_type).toEqual({ split_type: "equal" });
  });
});

describe("GRU-03 · corregir la descripción no recalcula el reparto", () => {
  // El céntimo lo tiene Bruno: ninguna regla de orden lo volvería a poner ahí.
  const raro: Gasto = { ...taxi, partes: [[ANA, 3.33], [BRUNO, 3.34], [CARLA, 3.33]] };
  const partes = { Ana: 3.33, bruno: 3.34, Carla: 3.33 };

  it("mande la página las partes o, como la de antes, los participantes", async () => {
    for (const over of [{ parts: raro.partes.map(([member, amount]) => ({ member, amount })) }, { participants: [CARLA, ANA, BRUNO] }]) {
      const envios = await base({}, raro);
      expect(await editar(over)).toEqual({ ok: true, status: "applied" });
      expect(envios[0]!.partes).toEqual(partes);
      expect(envios[0]!.fields.expense_description).toEqual({ expense_description: "Taxi aeropuerto" });
      // El tipo de reparto no viaja: sigue el que tenía.
      expect(envios[0]!.fields).not.toHaveProperty("split_type");
      expect(await editar({ ...over, description: "Taxi" })).toEqual({ ok: true, status: "already" });
    }
  });

  it("un reparto por porcentajes sigue siéndolo, con quien tiene 0 incluido", async () => {
    const envios = await base({}, { importe: 10, paga: CARLA, tipo: "percentage", partes: [[ANA, 7.5], [BRUNO, 2.5], [CARLA, 0]] });
    expect(await editar({ parts: [{ member: ANA, amount: 7.5 }, { member: BRUNO, amount: 2.5 }] })).toEqual({ ok: true, status: "applied" });
    expect(envios[0]!.partes).toEqual({ Ana: 7.5, bruno: 2.5, Carla: 0 });
    expect(envios[0]!.fields).not.toHaveProperty("split_type");
  });

  it("partes con más de dos decimales se quedan como estaban", async () => {
    const envios = await base({}, { ...taxi, partes: [[ANA, 3.3333], [BRUNO, 3.3333], [CARLA, 3.3334]] });
    expect(await editar({ participants: [ANA, BRUNO, CARLA] })).toEqual({ ok: true, status: "applied" });
    expect(envios[0]!.partes).toEqual({ Ana: 3.3333, bruno: 3.3333, Carla: 3.3334 });
  });

  it("sí se recalcula si cambia quién participa, si las guardadas no cuadran o si se pasa a partes iguales", async () => {
    let envios = await base({}, raro);
    await editar({ participants: [ANA, BRUNO] });
    expect(envios[0]!.partes).toEqual({ Ana: 5, bruno: 5 });
    envios = await base({}, { ...raro, partes: [[ANA, 3], [BRUNO, 3], [CARLA, 3]] });
    await editar({ participants: [CARLA, ANA, BRUNO] });
    expect(envios[0]!.partes).toEqual({ Ana: 3.34, bruno: 3.33, Carla: 3.33 });
    envios = await base({}, { ...raro, tipo: "exact", partes: [[ANA, 8], [BRUNO, 1], [CARLA, 1]] });
    await editar({ participants: [CARLA, ANA, BRUNO] });
    expect(envios[0]!.partes).toEqual({ Ana: 3.34, bruno: 3.33, Carla: 3.33 });
    expect(envios[0]!.fields.split_type).toEqual({ split_type: "equal" });
  });
});

describe("GRU-04 · quien salió conserva su parte", () => {
  it("Hotel de 90 entre tres y Ana, que lo pagó, sale: se corrige el nombre y siguen 30, 30 y 30", async () => {
    for (const estado of ["left", "removed"]) {
      const envios = await base({ [ANA]: estado }, hotel);
      expect(await editar({ description: "Hotel Paracas", amount: 90, paidBy: ANA, parts: [ANA, BRUNO, CARLA].map((member) => ({ member, amount: 30 })) })).toEqual({ ok: true, status: "applied" });
      expect(envios[0]!.partes).toEqual({ Ana: 30, bruno: 30, Carla: 30 });
      expect(envios[0]!.fields.paid_by_member_key).toEqual({ paid_by_member_key: await ref(ANA) });
    }
  });

  it("quien salió y no estaba en el gasto no entra ni paga, y en un gasto nuevo tampoco", async () => {
    const envios = await base({ [DIEGO]: "left" }, hotel);
    expect(await editar({ amount: 90, participants: [ANA, DIEGO] })).toEqual({ ok: false, error: "invalid", detail: "participants" });
    expect(await editar({ amount: 90, parts: [{ member: DIEGO, amount: 90 }] })).toEqual({ ok: false, error: "invalid", detail: "parts" });
    expect(await editar({ amount: 90, paidBy: DIEGO, participants: [ANA] })).toEqual({ ok: false, error: "invalid", detail: "paidBy" });
    await base({ [ANA]: "left" });
    expect(await anadir({ participants: [ANA, CARLA] })).toEqual({ ok: false, error: "invalid", detail: "participants" });
    expect(envios).toHaveLength(0);
  });

  it("con la base sin web9_04 da error y no avisa a nadie", async () => {
    await base({ [ANA]: "left" }, hotel, true);
    expect(await editar({ amount: 90, participants: [ANA, BRUNO, CARLA] })).toEqual({ ok: false, error: "invalid", detail: "id" });
    expect(fanOut).not.toHaveBeenCalled();
  });
});
