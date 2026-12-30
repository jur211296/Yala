/**
 * El plan gratis contado en la cuenta (YAL-860), el mismo en el iPhone y en la web: la prueba de voz y fotos (AJU-07) y la
 * conciliación del mes (AJU-08). Unit OFFLINE: el limitador y la D1 son los reales en memoria, el JWT y el proveedor, de mentira.
 */
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import { issueSessionToken } from "../../src/attest/session";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../../src/rate_limiter";

const ANA = "11111111-2222-3333-4444-555555555555";
const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/=+$/, "");
const jwt = (role: string) => `${b64({ alg: "ES256" })}.${b64({ sub: ANA, role })}.firma`;
const APP = jwt("authenticated");
const WEB = jwt("yala_web");

vi.mock("../../src/sync/userauth", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../../src/sync/userauth")>()),
  verifyUserToken: vi.fn(async (_env: Env, token: string) => ([APP, WEB].includes(token) ? { sub: ANA, token } : null)),
}));
const { default: app } = await import("../../src/index");
const { runWebChatTask } = await import("../../src/web/aiGateway");
const { default: worker, WebAIGateway } = await import("../../src/worker").then((m) => m as unknown as { default: unknown; WebAIGateway: new (ctx: unknown, env: Env) => { proCampaigns(): Promise<unknown[]> } });
void worker;

const CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;
type Stored = Parameters<typeof applyCheck>[0];
let stores: Map<string, Stored>;
let now: number;
let falla: boolean;
let db: DatabaseSync;

function env(over: Record<string, unknown> = {}): Env {
  return {
    ENVIRONMENT: "staging", ENFORCE: "enforce", WEB_AI_GATEWAY: "on", JWT_SIGNING_SECRET: "jwt-secret-plan-gratis", OPENAI_API_KEY: "sk-unit",
    SUPABASE_URL: "https://plan.local", SUPABASE_ANON_KEY: "anon",
    DB: {
      prepare: (sql: string) => {
        const s = db.prepare(sql);
        return { bind: (...v: never[]) => ({ first: async () => s.get(...v) ?? null, run: async () => s.run(...v) }) };
      },
    },
    RATE_LIMITER: {
      idFromName: (n: string) => n,
      get: (id: string) => ({
        fetch: async (_u: string, init?: RequestInit) => {
          const req = JSON.parse(String(init?.body)) as CheckRequest | RefundRequest;
          const st = stores.get(id) ?? { day: "2027-01-15", counts: {}, burst: [] };
          stores.set(id, st);
          if (req.op === "refund") {
            applyRefund(st, req, now);
            return Response.json({ ok: true });
          }
          now += 61_000; // la ráfaga no es lo que se prueba aquí
          return Response.json(applyCheck(st, req, now));
        },
      }),
    },
    ...over,
  } as unknown as Env;
}

const CHAT_OK = { id: "x", object: "chat.completion", created: 1, model: "m", choices: [{ index: 0, message: { role: "assistant", content: "{}" }, finish_reason: "stop" }], usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 } };

beforeEach(() => {
  stores = new Map();
  now = Date.parse("2027-01-15T15:00:00Z");
  falla = false;
  db = new DatabaseSync(":memory:");
  for (const m of ["0002_account_entitlements", "0011_conciliador_web_uso"]) db.exec(readFileSync(new URL(`../../migrations/${m}.sql`, import.meta.url), "utf8"));
  vi.useFakeTimers({ now, toFake: ["Date"] });
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.stubGlobal("fetch", vi.fn(async (u: unknown) => {
    if (falla) return Response.json({ error: { type: "server_error" } }, { status: 500 });
    return String(u).includes("/audio/") ? Response.json({ text: "taxi doce" }) : Response.json(CHAT_OK);
  }));
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const FOTO = { model: "gpt-4.1-nano", messages: [{ role: "user", content: [{ type: "image_url", image_url: { url: "data:image/jpeg;base64,AAAA" } }] }] };
const PAGINA = { model: "gpt-4.1-nano", messages: [{ role: "system", content: "You are a financial transaction extractor. Analyze images and extract transaction data." }, { role: "user", content: "01/01 MERCADO 10.00" }] };

async function chat(o: { tarea?: string; categoria?: string; cuerpo?: object; telefono?: string; usuario?: string; tier?: "free" | "pro" } = {}): Promise<[number, string | undefined, string?]> {
  const e = env();
  const { token } = await issueSessionToken(e, { keyId: o.telefono ?? "iphone-a", tier: o.tier ?? "free" });
  const r = await app.fetch(new Request("https://gw.local/v1/chat/completions", {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", "X-Yala-Task": o.tarea ?? "photo.read", "X-Yala-Category": o.categoria ?? "vision", ...(o.usuario ? { "X-Yala-User-Token": o.usuario } : {}) },
    body: JSON.stringify(o.cuerpo ?? FOTO),
  }), e, CTX);
  const { error } = (await r.json()) as { error?: { type: string; param: string | null } };
  return error?.param ? [r.status, error.type, error.param] : [r.status, error?.type];
}
const enLaWeb = () => runWebChatTask(env(), WEB, { task: "photo.read", body: { messages: FOTO.messages } });
const prueba = (cubo: string) => stores.get(cubo)?.trial ?? {};

describe("AJU-07 · cinco fotos y cinco notas por cuenta", () => {
  it("la primera foto de una cuenta gratis se lee desde el iPhone y desde la web, y las dos cuentan juntas", async () => {
    expect((await chat({ usuario: APP }))[0]).toBe(200);
    expect((await enLaWeb()).ok).toBe(true);
    expect(prueba(`sub:${ANA}`)).toEqual({ vision: 2 });
    expect(prueba("iphone-a")).toEqual({});
  });

  it("la sexta no pasa en ninguno de los dos, ni desde otro teléfono con la misma cuenta", async () => {
    for (let i = 0; i < 3; i++) expect((await chat({ usuario: APP }))[0]).toBe(200);
    for (let i = 0; i < 2; i++) expect((await enLaWeb()).ok).toBe(true);
    expect(await chat({ usuario: APP })).toEqual([403, "yala_trial_exhausted", "account"]);
    expect(await chat({ usuario: APP, telefono: "iphone-b" })).toEqual([403, "yala_trial_exhausted", "account"]);
    expect(await enLaWeb()).toMatchObject({ ok: false, error: "pro_required", detail: "trial" });
  });

  it("si el proveedor falla, el uso vuelve a la cuenta", async () => {
    falla = true;
    expect((await chat({ usuario: APP }))[0]).toBe(500);
    expect(prueba(`sub:${ANA}`)).toEqual({ vision: 0 });
  });

  it("sin cuenta (iCloud o una versión anterior) o con un token que no vale, cuenta en el teléfono", async () => {
    await chat();
    await chat({ usuario: "falso" });
    expect(prueba("iphone-a")).toEqual({ vision: 2 });
    for (let i = 0; i < 3; i++) await chat();
    expect(await chat({ usuario: "falso" }), "la que se acabó es la del teléfono").toEqual([403, "yala_trial_exhausted", "device"]);
    expect(stores.has(`sub:${ANA}`)).toBe(false);
  });

  it("con Pro no se mueve nada de cubo", async () => {
    await chat({ usuario: APP, tier: "pro" });
    expect(stores.get("iphone-a")!.counts).toEqual({ vision: 1 });
    expect(stores.has(`sub:${ANA}`)).toBe(false);
  });

  it("una nota dictada gasta una, aunque sean dos llamadas", async () => {
    const e = env();
    const { token } = await issueSessionToken(e, { keyId: "iphone-a", tier: "free" });
    const form = new FormData();
    form.append("file", new Blob([new Uint8Array(8)], { type: "audio/m4a" }), "nota.m4a");
    form.append("model", "whisper-1");
    const r = await app.fetch(new Request("https://gw.local/v1/audio/transcriptions", { method: "POST", headers: { Authorization: `Bearer ${token}`, "X-Yala-Task": "voice.transcribe", "X-Yala-Category": "voice", "X-Yala-User-Token": APP }, body: form }), e, CTX);
    expect(r.status).toBe(200);
    expect((await chat({ tarea: "text.parse", categoria: "voice", cuerpo: { model: "gpt-4.1-mini", messages: [{ role: "user", content: "taxi doce" }] }, usuario: APP }))[0]).toBe(200);
    expect(prueba(`sub:${ANA}`)).toEqual({ voice: 1 });
  });
});

describe("las páginas de un estado de cuenta no se comen la prueba de fotos", () => {
  it("sin Pro van a su propio cupo del día; con Pro, al de las fotos, como antes", async () => {
    for (let i = 0; i < 6; i++) expect((await chat({ tarea: "statement.read", cuerpo: PAGINA }))[0]).toBe(200);
    expect(stores.get("iphone-a")).toMatchObject({ counts: { statement: 6 } });
    expect(prueba("iphone-a")).toEqual({});
    await chat({ tarea: "statement.read", cuerpo: PAGINA, tier: "pro", telefono: "iphone-pro" });
    expect(stores.get("iphone-pro")!.counts).toEqual({ vision: 1 });
  });
});

describe("AJU-08 · una conciliación gratis al mes, la misma en los dos", () => {
  const CUENTA = "AAAAAAAA-0000-4000-8000-000000000001";
  async function pedir(cuerpo: unknown, e: Env = env(), jwtDe: string | null = APP): Promise<[number, Record<string, unknown>]> {
    const r = await app.fetch(new Request("https://gw.local/account/conciliacion", { method: "POST", headers: { "Content-Type": "application/json", ...(jwtDe ? { Authorization: `Bearer ${jwtDe}` } : {}) }, body: JSON.stringify(cuerpo) }), e, CTX);
    return [r.status, (await r.json()) as Record<string, unknown>];
  }
  const gastar = (periodo: string, cuenta = CUENTA) => pedir({ zona: "America/Lima", gastar: { cuenta, periodo } });

  it("el ejemplo del ticket: una en enero, y en febrero hay otra", async () => {
    expect(await pedir({ zona: "America/Lima" })).toEqual([200, { estado: "libre", clave: null, mes: "2027-01", vuelve: "2027-02-01" }]);
    const clave = `${CUENTA.toLowerCase()}|2026-12-01`;
    expect(await gastar("2026-12-01")).toEqual([200, { estado: "usada", clave, mes: "2027-01", vuelve: "2027-02-01" }]);
    // Otra distinta en enero: la gastada sigue siendo la primera.
    expect((await gastar("2026-11-01"))[1]).toMatchObject({ estado: "usada", clave });
    vi.setSystemTime(Date.parse("2027-02-03T15:00:00Z"));
    expect((await pedir({ zona: "America/Lima" }))[1]).toMatchObject({ estado: "libre", mes: "2027-02", vuelve: "2027-03-01" });
    expect((await gastar("2027-01-01"))[1]).toMatchObject({ estado: "usada", clave: `${CUENTA.toLowerCase()}|2027-01-01` });
  });

  it("la que se gastó en la web la ve el iPhone: es la misma fila", async () => {
    db.prepare("INSERT INTO conciliador_web_uso VALUES (?, '2027-01', 'otra|2026-12-01', 0)").run(ANA);
    expect((await pedir({ zona: "America/Lima" }))[1]).toMatchObject({ estado: "usada", clave: "otra|2026-12-01" });
  });

  it("el mes es el de la persona, no el del servidor", async () => {
    vi.setSystemTime(Date.parse("2027-02-01T03:00:00Z"));
    expect((await pedir({ zona: "America/Lima" }))[1].mes).toBe("2027-01");
    expect((await pedir({ zona: "Asia/Tokyo" }))[1].mes).toBe("2027-02");
  });

  it("con Pro no se gasta; con la D1 caída se dice, para que cuente el teléfono", async () => {
    db.prepare("INSERT INTO account_entitlements (user_id, entitlement_product, entitlement_expires_at, original_transaction_id, bound_via, created_at, updated_at) VALUES (?, 'com.yala.pro.yearly', ?, '1', 'jwt', 0, 0)").run(ANA, now + 86_400_000);
    expect((await gastar("2026-12-01"))[1].estado).toBe("pro");
    expect(db.prepare("SELECT count(*) AS n FROM conciliador_web_uso").get()).toEqual({ n: 0 });
    db.exec("DELETE FROM account_entitlements; DROP TABLE conciliador_web_uso");
    expect((await gastar("2026-12-01"))[1].estado).toBe("sin_conteo");
  });

  it("sin sesión, 401; con un cuerpo que no vale, 400, y no gasta", async () => {
    expect((await pedir({ zona: "America/Lima" }, env(), null))[0]).toBe(401);
    for (const mal of [null, {}, { zona: "Marte/Base" }, { zona: "America/Lima", gastar: { cuenta: "x", periodo: "2026-12-01" } }, { zona: "America/Lima", gastar: { cuenta: CUENTA, periodo: "diciembre" } }]) expect((await pedir(mal))[0], JSON.stringify(mal)).toBe(400);
    expect(db.prepare("SELECT count(*) AS n FROM conciliador_web_uso").get()).toEqual({ n: 0 });
  });
});

it("AJU-09 · la web pide las campañas de Yala Pro publicadas, y sin ninguna no hay oferta", async () => {
  expect(await new WebAIGateway({}, env({ PRO_OFFER_CAMPAIGNS: "[]" })).proCampaigns()).toEqual([]);
});
