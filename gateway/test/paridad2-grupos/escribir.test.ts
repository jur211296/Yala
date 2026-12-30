/**
 * YAL-853 · lo que el gateway deja escribir en un grupo desde la web: los cuatro repartos de la app (GRU-05), la categoría
 * (GRU-07), cualquier moneda de Yala (GRU-09) y confirmar un pago (GRU-06). Unit OFFLINE, con el molde de
 * `web-groups-writer.test.ts`. La base se prueba en `webapp/test/paridad2-grupos/sql`.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";

const SUB = "11111111-2222-3333-4444-555555555555";
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const WEB = `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role: "yala_web" })}.firma`;
vi.mock("../../src/sync/userauth", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../../src/sync/userauth")>()),
  verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === WEB ? { sub: SUB, token } : null)),
}));
const fanOut = vi.fn(async () => {});
vi.mock("../../src/groups/routes", () => ({ fanOutGroupPush: (...a: unknown[]) => fanOut(...(a as [])) }));
const W = await import("../../src/web/groupsWriter");

const GID = "SplitGroup-0000aaaa";
const EXP = "0f8e2c1a-1111-4222-8333-444455556666";
const NUEVO = "0f8e2c1a-1111-4222-8333-444455557777";
const PAGO = "0f8e2c1a-2222-4222-8333-444455556666";
const EDIT = "0f8e2c1a-3333-4222-8333-444455556666";
const NOW = Date.UTC(2026, 11, 29, 18, 0, 0);
const FECHA = "2026-12-28T17:00:00.000Z";
const env = { ENVIRONMENT: "staging", SUPABASE_URL: "https://w.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100", GROUPS_ENC_KEY: "k-0123456789", WEB_GROUPS_READER: "on", WEB_GROUPS_WRITER: "on" } as unknown as Env;
const ref = (k: string) => appMemberRef(GID, k);
type Fila = Record<string, unknown>;
type Llamada = { fn: string; body: { p_fields: Record<string, Fila>; p_shares: { fields: { gshare: { amount: number } } }[]; p_sync_id?: string } };

/** Ana (quien llama) y Bruno, con la cena de S/ 100 al 70 y 30 %. */
async function mundo(o: { gasto?: Fila; pagos?: Fila[]; rechaza?: (c: Llamada) => string | null } = {}): Promise<Llamada[]> {
  const llamadas: Llamada[] = [];
  const filas: Record<string, Fila[]> = {
    split_groups: [{ group_id: GID, name: "Casa", currency_code: "PEN", is_archived: false }],
    group_members: [
      { member_key: "m-ana", user_id: SUB, display_name: "Ana", role: "admin", status: "active" },
      { member_key: "m-bruno", user_id: "b", display_name: "Bruno", role: "member", status: "active" },
      { member_key: "m-carla", user_id: "c", display_name: "Carla", role: "member", status: "active" },
    ],
    split_expenses: [{ sync_id: EXP, currency_code: "PEN", amount: "100.0000", expense_description: "Cena", date: FECHA, paid_by_member_key: await ref("m-ana"), split_type: "percentage", subcategory_name: "Restaurante", ...o.gasto }],
    split_shares: [
      { sync_id: "0f8e2c1a-0001-4222-8333-444455556666", expense_id: EXP, member_key: await ref("m-ana"), amount: "70.0000" },
      { sync_id: "0f8e2c1a-0002-4222-8333-444455556666", expense_id: EXP, member_key: await ref("m-bruno"), amount: "30.0000" },
    ],
    split_settlements: o.pagos ?? [],
  };
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const url = String(input);
    if (url.includes("/rest/v1/group_members?")) return Response.json([{ group_id: GID, member_key: "m-ana" }]);
    const fn = url.split("/rpc/")[1] ?? "";
    if (fn.startsWith("groups_pull_rows_")) return Response.json(filas[fn.slice("groups_pull_rows_".length)]);
    const c = { fn, body: JSON.parse(String(init?.body)) } as Llamada;
    llamadas.push(c);
    const no = o.rechaza?.(c);
    return no ? new Response(JSON.stringify({ code: "P0001", message: no }), { status: 400 }) : Response.json({ noop: false });
  }));
  return llamadas;
}
const partes = (c: Llamada) => c.body.p_shares.map((s) => s.fields.gshare.amount);
const defer = vi.fn();
beforeEach(() => fanOut.mockClear());
afterEach(() => vi.unstubAllGlobals());

describe("un gasto nuevo", () => {
  const cena = { groupId: GID, id: NUEVO, description: "Cena", amount: 100, currency: "PEN", paidBy: "m-ana", date: FECHA };
  const setenta = [{ member: "m-ana", amount: 70 }, { member: "m-bruno", amount: 30 }];

  it("GRU-05: por porcentaje guarda 70 y 30 y su tipo; por partes, el suyo; sin tipo, montos exactos", async () => {
    for (const [split, tipo] of [["percentage", "percentage"], ["shares", "shares"], ["exact", "exact"], [undefined, "exact"]] as const) {
      const ll = await mundo();
      expect(await W.addWebExpense(env, WEB, { ...cena, parts: setenta, split }, defer, NOW)).toEqual({ ok: true, status: "applied" });
      expect(ll[0]!.body.p_fields.split_type).toEqual({ split_type: tipo });
      expect(partes(ll[0]!)).toEqual([70, 30]);
    }
  });

  it("rechaza un tipo que no existe y partes que no suman", async () => {
    const ll = await mundo();
    expect(await W.addWebExpense(env, WEB, { ...cena, parts: setenta, split: "equal" as never }, defer, NOW)).toMatchObject({ error: "invalid", detail: "parts" });
    expect(await W.addWebExpense(env, WEB, { ...cena, parts: [{ member: "m-ana", amount: 60 }], split: "percentage" }, defer, NOW)).toMatchObject({ error: "invalid", detail: "parts" });
    expect(ll).toEqual([]);
  });

  it("GRU-07: lleva su categoría; una más larga que la descripción no entra", async () => {
    const ll = await mundo();
    await W.addWebExpense(env, WEB, { ...cena, participants: ["m-ana", "m-bruno"], category: " Restaurante " }, defer, NOW);
    expect(ll[0]!.body.p_fields.subcategory_name).toEqual({ subcategory_name: "Restaurante" });
    expect(await W.addWebExpense(env, WEB, { ...cena, participants: ["m-ana"], category: "x".repeat(121) }, defer, NOW)).toMatchObject({ error: "invalid", detail: "category" });
  });

  it("GRU-09: US$ 40 en un grupo que solo usaba soles; un código que no es de Yala, no", async () => {
    const ll = await mundo();
    expect(await W.addWebExpense(env, WEB, { ...cena, amount: 40, currency: "USD", participants: ["m-ana", "m-bruno"] }, defer, NOW)).toMatchObject({ ok: true });
    expect(ll[0]!.body.p_fields.gmoney).toEqual({ amount: 40, currency_code: "USD" });
    for (const currency of ["XXX", "usd", "toString"]) {
      expect(await W.addWebExpense(env, WEB, { ...cena, currency, participants: ["m-ana"] }, defer, NOW)).toMatchObject({ error: "invalid", detail: "currency" });
    }
  });

  it("GRU-09: y un pago en dólares", async () => {
    const ll = await mundo();
    expect(await W.addWebSettlement(env, WEB, { groupId: GID, id: NUEVO, from: "m-bruno", to: "m-ana", amount: 10, currency: "USD", date: FECHA }, defer, NOW)).toMatchObject({ ok: true });
    expect(ll[0]!.fn).toBe("web_add_group_settlement");
  });
});

describe("editar un gasto", () => {
  const cena = { groupId: GID, id: EXP, editId: EDIT, description: "Cena", amount: 100, currency: "PEN", paidBy: "m-ana", date: FECHA };
  const de = (a: number, b: number) => [{ member: "m-ana", amount: a }, { member: "m-bruno", amount: b }];

  it("GRU-05: de S/ 100 a S/ 120 quedan 84 y 36, por porcentaje", async () => {
    const ll = await mundo();
    await W.editWebExpense(env, WEB, { ...cena, amount: 120, parts: de(84, 36), split: "percentage" }, defer, NOW);
    expect(partes(ll[0]!)).toEqual([84, 36]);
    expect(ll[0]!.body.p_fields.split_type).toEqual({ split_type: "percentage" });
  });

  it("sin tocar el reparto, su tipo se queda; cambiarlo con los mismos importes sí se guarda", async () => {
    let ll = await mundo();
    await W.editWebExpense(env, WEB, { ...cena, description: "Cena del viernes", parts: de(70, 30) }, defer, NOW);
    expect(ll[0]!.body.p_fields).not.toHaveProperty("split_type");
    ll = await mundo();
    await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), split: "exact" }, defer, NOW);
    expect(ll[0]!.body.p_fields.split_type).toEqual({ split_type: "exact" });
  });

  it("GRU-07: la categoría viaja solo si cambia, y `null` la quita", async () => {
    const ll = await mundo();
    expect(await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), category: "Restaurante" }, defer, NOW)).toEqual({ ok: true, status: "already" });
    await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), category: "Mercado" }, defer, NOW);
    await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), category: null }, defer, NOW);
    expect(ll.map((c) => c.body.p_fields.subcategory_name)).toEqual([{ subcategory_name: "Mercado" }, { subcategory_name: null }]);
    expect(await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), category: "  " }, defer, NOW)).toMatchObject({ error: "invalid", detail: "category" });
  });

  it("sin web9_13, los porcentajes se guardan como montos exactos y la categoría dice que no se pudo", async () => {
    const vieja = (c: Llamada) => (c.body.p_fields.split_type?.split_type === "percentage" || c.body.p_fields.subcategory_name ? "yala_bad_request" : null);
    const ll = await mundo({ rechaza: vieja });
    expect(await W.editWebExpense(env, WEB, { ...cena, amount: 120, parts: de(84, 36), split: "percentage" }, defer, NOW)).toEqual({ ok: true, status: "applied" });
    expect(ll).toHaveLength(2);
    expect(ll[1]!.body.p_fields.split_type).toEqual({ split_type: "exact" });
    expect(partes(ll[1]!)).toEqual([84, 36]);
    const otra = await mundo({ rechaza: vieja });
    expect(await W.editWebExpense(env, WEB, { ...cena, parts: de(70, 30), category: "Mercado" }, defer, NOW)).toEqual({ ok: false, error: "disabled" });
    expect(otra).toHaveLength(1);
  });
});

describe("GRU-06: confirmar un pago", () => {
  const pago = async (de: string, a: string, mas: Fila = {}) => ({ sync_id: PAGO, amount: "50.0000", currency_code: "PEN", date: FECHA, is_confirmed: false, from_member_key: await ref(de), to_member_key: await ref(a), recorded_by_member_key: await ref("m-bruno"), ...mas });
  const confirmar = () => W.confirmWebSettlement(env, WEB, { groupId: GID, id: PAGO }, defer, NOW);

  it("quien lo recibe lo confirma, y los demás reciben el aviso", async () => {
    const ll = await mundo({ pagos: [await pago("m-carla", "m-ana")] });
    expect(await confirmar()).toEqual({ ok: true, status: "applied" });
    expect(ll).toHaveLength(1);
    expect(ll[0]).toMatchObject({ fn: "web_confirm_group_settlement", body: { p_group_id: GID, p_sync_id: PAGO } });
    expect(fanOut).toHaveBeenCalledTimes(1);
  });

  it("quien paga o un tercero no; el que ya está o no existe, tampoco escribe", async () => {
    for (const p of [await pago("m-ana", "m-carla"), await pago("m-bruno", "m-carla")]) {
      const ll = await mundo({ pagos: [p] });
      expect(await confirmar()).toEqual({ ok: false, error: "not_allowed", detail: "receiver" });
      expect(ll).toEqual([]);
    }
    await mundo({ pagos: [await pago("m-carla", "m-ana", { is_confirmed: true })] });
    expect(await confirmar()).toEqual({ ok: true, status: "already" });
    await mundo();
    expect(await confirmar()).toEqual({ ok: false, error: "not_found" });
    expect(fanOut).not.toHaveBeenCalled();
  });
});
