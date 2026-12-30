/**
 * Yala web · `WebGroupsWriter.deleteAccount` (YAL-859). Unit OFFLINE, molde de `web.groupsWriter.test.ts`: `verifyUserToken`
 * mockeado y `fetch` de Supabase stubbeado.
 *
 * Lo que fija: solo el rol de la web elimina, y con el interruptor puesto; una sola llamada a la base, con la llave; lo de Cloudflare
 * se limpia DESPUÉS y solo si se borró, igual que desde el iPhone; las fotos se borran con el token de la persona y solo las suyas;
 * y ni las fotos ni la limpieza convierten en fallo una cuenta ya eliminada.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";

const SUB = "11111111-2222-3333-4444-555555555555";
function jwt(role: string): string {
  const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${b64({ alg: "ES256" })}.${b64({ sub: SUB, role })}.firma`;
}
const WEB = jwt("yala_web");
const PHONE = jwt("authenticated");
const CONNECTOR = jwt("yala_mcp_reader");

vi.mock("../src/sync/userauth", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../src/sync/userauth")>()),
  verifyUserToken: vi.fn(async (_env: Env, token: string) => ([WEB, PHONE, CONNECTOR].includes(token) ? { sub: SUB, token } : null)),
}));
vi.mock("../src/groups/routes", () => ({ fanOutGroupPush: vi.fn() }));

const { deleteWebAccount } = await import("../src/web/accountDelete");

function fakeDB() {
  const statements: { sql: string; params: unknown[] }[] = [];
  const prepare = (sql: string) => {
    const e = { sql, params: [] as unknown[] };
    const s = { bind: (...p: unknown[]) => ((e.params = p), s), run: async () => (statements.push(e), { success: true }), first: async () => (statements.push(e), null) };
    return s;
  };
  return { statements, db: { prepare, batch: async (l: { run: () => Promise<unknown> }[]) => { for (const s of l) await s.run(); return []; } } };
}

function env(db: unknown, over: Record<string, unknown> = {}): Env {
  return {
    ENVIRONMENT: "staging", SUPABASE_URL: "https://web-del.local", SUPABASE_ANON_KEY: "anon", GROUPS_BACKEND_ROLLOUT_PERCENT: "100",
    GROUPS_ENC_KEY: "llave", WEB_GROUPS_WRITER: "on", DB: db, ...over,
  } as unknown as Env;
}

interface Call { method: string; path: string; auth: string | null; body: Record<string, unknown> }
type Reply = Response | "red";

/** `rpc`: lo que contesta la base, por turnos (el último se repite). `logos`: lo que hay en la carpeta, o el estado con que falla. */
function stub(rpc: (() => Reply)[], logos: { name: string; id: string | null }[] | number = []): Call[] {
  const calls: Call[] = [];
  let n = 0;
  vi.stubGlobal("fetch", vi.fn(async (input: unknown, init?: RequestInit) => {
    const path = String(input).replace("https://web-del.local", "");
    calls.push({ method: init?.method ?? "GET", path, auth: new Headers(init?.headers).get("Authorization"), body: JSON.parse(String(init?.body ?? "{}")) as Record<string, unknown> });
    if (path === "/rest/v1/rpc/web_delete_account") {
      const r = rpc[Math.min(n++, rpc.length - 1)]!();
      if (r === "red") throw new Error("sin red");
      return r;
    }
    if (path === "/storage/v1/object/list/scheduled-payment-logos") return typeof logos === "number" ? new Response("no", { status: logos }) : Response.json(logos);
    if (path === "/storage/v1/object/scheduled-payment-logos") return Response.json([]);
    throw new Error(`fetch inesperado: ${path}`);
  }));
  return calls;
}
const done = () => Response.json({ deleted: true });
const refused = (status: number, message: string) => () => Response.json({ code: "P0001", message }, { status });

afterEach(() => vi.unstubAllGlobals());

describe("WebGroupsWriter · deleteAccount", () => {
  it("elimina con una sola llamada, con la llave, y limpia lo de Cloudflare de esa cuenta", async () => {
    const { db, statements } = fakeDB();
    const calls = stub([done], [{ name: "a.jpg", id: "1" }, { name: "carpeta", id: null }, { name: "b.jpg", id: "2" }]);
    expect(await deleteWebAccount(env(db), WEB)).toEqual({ ok: true, status: "applied" });
    expect(calls.map((c) => `${c.method} ${c.path}`)).toEqual([
      "POST /rest/v1/rpc/web_delete_account",
      "POST /storage/v1/object/list/scheduled-payment-logos",
      "DELETE /storage/v1/object/scheduled-payment-logos",
    ]);
    expect(calls[0]!.body).toEqual({ p_key: "llave" });
    expect(calls[2]!.body).toEqual({ prefixes: [`${SUB}/a.jpg`, `${SUB}/b.jpg`] });
    expect(new Set(calls.map((c) => c.auth))).toEqual(new Set([`Bearer ${WEB}`]));
    expect(statements.some((s) => /DELETE FROM account_entitlements/.test(s.sql) && s.params[0] === SUB)).toBe(true);
    // La conciliación gratis del mes (migración 0011) también es de la cuenta.
    expect(statements.some((s) => /DELETE FROM conciliador_web_uso/.test(s.sql) && s.params[0] === SUB)).toBe(true);
    expect(statements.some((s) => /attest_keys/i.test(s.sql))).toBe(false);
  });

  it("solo el rol de la web: ni el del iPhone, ni el del conector, ni un token que no vale", async () => {
    const calls = stub([done]);
    const { db } = fakeDB();
    expect(await deleteWebAccount(env(db), PHONE)).toEqual({ ok: false, error: "role" });
    expect(await deleteWebAccount(env(db), CONNECTOR)).toEqual({ ok: false, error: "role" });
    expect(await deleteWebAccount(env(db), "otro")).toEqual({ ok: false, error: "token" });
    expect(await deleteWebAccount(env(db, { WEB_GROUPS_WRITER: "off" }), WEB)).toEqual({ ok: false, error: "disabled" });
    expect(await deleteWebAccount(env(db, { GROUPS_ENC_KEY: undefined }), WEB)).toEqual({ ok: false, error: "no_key" });
    expect(calls).toEqual([]);
  });

  it("si la base no la elimina, no se limpia nada", async () => {
    const cases: [() => Response, string, number][] = [
      [refused(404, "Could not find the function"), "disabled", 1],
      [refused(400, "yala_conflict"), "conflict", 1],
      [refused(400, "yala_not_authorized"), "role", 1],
      [refused(500, "roto"), "upstream", 2],
    ];
    for (const [reply, error, times] of cases) {
      const { db, statements } = fakeDB();
      const calls = stub([reply]);
      expect(await deleteWebAccount(env(db), WEB)).toEqual({ ok: false, error });
      expect(calls).toHaveLength(times);
      expect(statements).toEqual([]);
    }
  });

  it("si la respuesta se pierde, la repite una vez y termina la limpieza", async () => {
    const { db, statements } = fakeDB();
    const calls = stub([() => "red", done]);
    expect(await deleteWebAccount(env(db), WEB)).toEqual({ ok: true, status: "applied" });
    expect(calls.filter((c) => c.path.includes("web_delete_account"))).toHaveLength(2);
    expect(statements.length).toBeGreaterThan(0);
  });

  it("un fallo con las fotos o con la limpieza no dice que la cuenta sigue", async () => {
    stub([done], 403);
    expect(await deleteWebAccount(env(fakeDB().db), WEB)).toEqual({ ok: true, status: "applied" });
    stub([done]);
    const broken = { prepare: () => { throw new Error("D1 caído"); }, batch: async () => { throw new Error("D1 caído"); } };
    expect(await deleteWebAccount(env(broken), WEB)).toEqual({ ok: true, status: "applied" });
  });
});
