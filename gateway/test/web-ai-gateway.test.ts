/**
 * Yala web IA (parte 6, YAL-578) · la entrada interna `WebAIGateway` (`src/web/aiGateway.ts`). Unit OFFLINE: se mockea
 * `verifyUserToken`, el plan de la cuenta sale de un D1 falso y el proveedor es un `fetch` stub. Cero llamadas pagas.
 * El limitador es el real con un Durable Object falso (arnés de `ai.receipt-split.test.ts`).
 *
 * Lo que fija: solo el rol `yala_web` entra (el del iPhone y el del conector no); el plan sale de la CUENTA; la cuota va
 * al cubo `sub:<id>` y se aplica también en `observe`; un fallo del proveedor devuelve el uso; la nota de voz cuenta una
 * vez; solo pasan las 14 tareas de la lista y sin gastar; y las rutas `/v1/*` del iPhone siguen exigiendo su sesión de
 * App Attest y su propio cubo.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../src/rate_limiter";
import { routeFor } from "../src/ai/routes";
import { TASKS, isHeaderTask } from "../src/ai/tasks";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTHER = "99999999-2222-3333-4444-555555555555";

function jwt(sub: string, role: string): string {
  const b64 = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${b64({ alg: "ES256" })}.${b64({ sub, role })}.firma`;
}
const WEB = jwt(SUB, "yala_web");
const WEB_OTHER = jwt(OTHER, "yala_web");
const CONNECTOR = jwt(SUB, "yala_mcp_reader");
const PHONE = jwt(SUB, "authenticated");
const SIGNED: Record<string, string> = { [WEB]: SUB, [WEB_OTHER]: OTHER, [CONNECTOR]: SUB, [PHONE]: SUB };

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (SIGNED[token] ? { sub: SIGNED[token], token } : null)),
  };
});

const { runWebChatTask, runWebTranscriptionTask, toWebResult, WEB_AI_TASKS } = await import("../src/web/aiGateway");
const { default: app } = await import("../src/index");

const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;
const SECRET = "jwt-secret-unit-web-ai";

type Stored = Parameters<typeof applyCheck>[0];
let stores: Map<string, Stored>;
let checks: { bucket: string; req: CheckRequest }[];
let refunds: string[];
let now: number;
let upstreamStatus: number;
let sent: { url: string; body: unknown }[];
/** `user_id` → vence (ms) del derecho Pro de la cuenta. */
let proUntil: Map<string, number>;

function makeEnv(over: Partial<Record<string, unknown>> = {}): Env {
  return {
    ENVIRONMENT: "staging",
    ENFORCE: "observe",
    WEB_AI_GATEWAY: "on",
    JWT_SIGNING_SECRET: SECRET,
    OPENAI_API_KEY: "sk-unit-openai",
    SUPABASE_URL: "https://web-ai.local",
    SUPABASE_ANON_KEY: "anon",
    DB: {
      prepare: () => ({
        bind: (userId: string) => ({
          first: async () => (proUntil.has(userId) ? { user_id: userId, entitlement_expires_at: proUntil.get(userId) } : null),
        }),
      }),
    },
    RATE_LIMITER: {
      idFromName: (name: string) => name,
      get: (id: string) => ({
        fetch: async (_url: string, init?: RequestInit) => {
          const req = JSON.parse(String(init?.body ?? "{}")) as CheckRequest | RefundRequest;
          const stored = stores.get(id) ?? { day: new Date(now).toISOString().slice(0, 10), counts: {}, burst: [] };
          stores.set(id, stored);
          if (req.op === "refund") {
            refunds.push(id);
            applyRefund(stored, req, now);
            return Response.json({ ok: true });
          }
          checks.push({ bucket: id, req });
          now += 61_000; // la ráfaga no es lo que se prueba aquí
          return Response.json(applyCheck(stored, req, now));
        },
      }),
    },
    ...over,
  } as unknown as Env;
}

const CHAT_OK = {
  id: "x",
  object: "chat.completion",
  created: 1,
  model: "upstream",
  choices: [{ index: 0, message: { role: "assistant", content: "{}" }, finish_reason: "stop" }],
  usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 },
};

beforeEach(() => {
  stores = new Map();
  checks = [];
  refunds = [];
  sent = [];
  proUntil = new Map();
  now = Date.parse("2026-12-17T15:00:00Z");
  upstreamStatus = 200;
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: unknown, init?: RequestInit) => {
      const url = typeof input === "string" ? input : (input as Request).url;
      let body: unknown = init?.body ?? null;
      if (typeof body === "string") body = JSON.parse(body);
      sent.push({ url, body });
      if (upstreamStatus !== 200) {
        return new Response(JSON.stringify({ error: { type: "server_error", code: null } }), { status: upstreamStatus, headers: { "content-type": "application/json" } });
      }
      if (url.includes("/audio/transcriptions")) return new Response(JSON.stringify({ text: "taxi doce" }), { status: 200, headers: { "content-type": "application/json" } });
      return new Response(JSON.stringify(CHAT_OK), { status: 200, headers: { "content-type": "application/json" } });
    }),
  );
});

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const TEXT = { messages: [{ role: "user", content: "taxi doce" }] };
const PHOTO = { messages: [{ role: "user", content: [{ type: "image_url", image_url: { url: "data:image/jpeg;base64,AAAA" } }] }] };
const providerCalls = () => sent.filter((s) => s.url.includes("openai")).length;
const pro = (sub = SUB) => proUntil.set(sub, now + 30 * 24 * 3600 * 1000);

describe("WebAIGateway · quién entra", () => {
  it("apagado sin `WEB_AI_GATEWAY = on`: disabled, sin cuota ni proveedor", async () => {
    pro();
    for (const v of [undefined, "off", "ON"]) {
      const r = await runWebChatTask(makeEnv({ WEB_AI_GATEWAY: v }), WEB, { task: "insights.cards", body: TEXT });
      expect(r).toEqual({ ok: false, error: "disabled" });
    }
    expect(checks).toEqual([]);
    expect(providerCalls()).toBe(0);
  });

  it("un token sin firma válida es `token`", async () => {
    expect(await runWebChatTask(makeEnv(), "no.es.jwt", { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "token" });
    expect(await runWebChatTask(makeEnv(), "", { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "token" });
    expect(await runWebChatTask(makeEnv(), 42 as unknown as string, { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "token" });
  });

  it("solo el rol `yala_web`: el del iPhone y el del conector responden `role` (la web renueva una vez)", async () => {
    pro();
    for (const t of [PHONE, CONNECTOR]) {
      expect(await runWebChatTask(makeEnv(), t, { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "role" });
    }
    expect(checks).toEqual([]);
    expect(providerCalls()).toBe(0);
  });
});

describe("WebAIGateway · plan de la cuenta y cuota compartida", () => {
  it("Free: chat e insights piden Pro sin gastar ni llamar al proveedor", async () => {
    for (const task of ["chat.explore", "insights.cards", "trends.summary", "budgets.suggest", "chat.suggestions"]) {
      expect(await runWebChatTask(makeEnv(), WEB, { task, body: TEXT })).toEqual({ ok: false, error: "pro_required" });
    }
    expect(providerCalls()).toBe(0);
  });

  it("Pro (derecho vivo de la cuenta): contesta el proveedor y cuenta en `sub:<id>`", async () => {
    pro();
    const r = await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: TEXT });
    expect(r).toEqual({ ok: true, status: 200, body: CHAT_OK });
    expect(checks.map((c) => c.bucket)).toEqual([`sub:${SUB}`]);
    expect(checks[0].req.category).toBe("insights");
    expect(providerCalls()).toBe(1);
  });

  it("un Pro vencido es Free", async () => {
    proUntil.set(SUB, now - 1000);
    expect(await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "pro_required" });
  });

  it("D1 ilegible: `upstream`, sin cuota", async () => {
    const env = makeEnv({ DB: { prepare: () => { throw new Error("D1_ERROR: boom"); } } });
    const r = await runWebChatTask(env, WEB, { task: "insights.cards", body: TEXT });
    expect(r).toEqual({ ok: false, error: "upstream", detail: "entitlement" });
    expect(checks).toEqual([]);
  });

  it("la cuota se aplica también con ENFORCE=observe: 5 fotos de prueba por CUENTA, compartidas entre sesiones", async () => {
    const env = makeEnv({ ENFORCE: "observe" });
    for (let i = 0; i < 5; i++) {
      const r = await runWebChatTask(env, WEB, { task: "photo.read", body: PHOTO });
      expect(r.ok, `foto ${i + 1}`).toBe(true);
    }
    // Otra sesión web de la MISMA cuenta usa el mismo cubo.
    expect(await runWebChatTask(env, WEB, { task: "photo.read", body: PHOTO })).toEqual({ ok: false, error: "pro_required", detail: "trial" });
    // Otra cuenta tiene el suyo.
    expect((await runWebChatTask(env, WEB_OTHER, { task: "photo.read", body: PHOTO })).ok).toBe(true);
    expect(new Set(checks.map((c) => c.bucket))).toEqual(new Set([`sub:${SUB}`, `sub:${OTHER}`]));
    expect(providerCalls()).toBe(6);
  });

  it("un fallo del proveedor devuelve el uso: cinco 500 seguidos no agotan la prueba", async () => {
    const env = makeEnv();
    upstreamStatus = 500;
    for (let i = 0; i < 5; i++) {
      expect(await runWebChatTask(env, WEB, { task: "photo.read", body: PHOTO })).toEqual({ ok: false, error: "upstream", detail: "500" });
    }
    expect(refunds).toEqual(Array(5).fill(`sub:${SUB}`));
    upstreamStatus = 200;
    for (let i = 0; i < 5; i++) expect((await runWebChatTask(env, WEB, { task: "photo.read", body: PHOTO })).ok).toBe(true);
    expect((await runWebChatTask(env, WEB, { task: "photo.read", body: PHOTO })).ok).toBe(false);
  });

  it("un 429 del proveedor es `upstream` (y se devuelve); un 400 suyo es `invalid` y gasta", async () => {
    pro();
    upstreamStatus = 429;
    expect(await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "upstream", detail: "429" });
    expect(refunds).toEqual([`sub:${SUB}`]);
    upstreamStatus = 400;
    expect(await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: TEXT })).toEqual({ ok: false, error: "invalid", detail: "provider_400" });
    expect(refunds).toHaveLength(1);
  });

  it("la nota de voz cuenta UNA vez: transcribir y leerla después no gasta otra", async () => {
    const env = makeEnv();
    for (let i = 0; i < 5; i++) {
      const t = await runWebTranscriptionTask(env, WEB, { task: "voice.transcribe", audio: new Uint8Array([1, 2, 3]), mimeType: "audio/webm" });
      expect(t).toEqual({ ok: true, status: 200, body: { text: "taxi doce" } });
      expect((await runWebChatTask(env, WEB, { task: "text.parse", body: TEXT })).ok, `nota ${i + 1}`).toBe(true);
    }
    const sixth = await runWebTranscriptionTask(env, WEB, { task: "voice.transcribe", audio: new Uint8Array([1]), mimeType: "audio/webm" });
    expect(sixth).toEqual({ ok: false, error: "pro_required", detail: "trial" });
  });

  it("la transcripción arma el multipart en el gateway con el audio de la web", async () => {
    const r = await runWebTranscriptionTask(makeEnv(), WEB, { task: "receipt.transcribe", audio: new TextEncoder().encode("AUDIO").buffer as ArrayBuffer, mimeType: "audio/mp4", language: "es" });
    expect(r.ok).toBe(true);
    const call = sent.find((s) => s.url.includes("/audio/transcriptions"));
    expect(call?.body).toBeInstanceOf(FormData);
    const form = call?.body as FormData;
    const file = form.get("file") as unknown as File;
    expect(await file.text()).toBe("AUDIO");
    expect(checks[0]).toMatchObject({ bucket: `sub:${SUB}`, req: { category: "receipt" } });
  });
});

describe("WebAIGateway · lista cerrada de tareas", () => {
  it("las 14 tareas existen, se nombran por cabecera y ninguna es passthrough", () => {
    expect(WEB_AI_TASKS).toHaveLength(14);
    for (const t of WEB_AI_TASKS) {
      expect(isHeaderTask(t), t).toBe(true);
      expect(routeFor(t, true).mode, t).not.toBe("passthrough");
    }
  });

  it("fuera de la lista o por la ruta equivocada: `invalid` sin cuota ni proveedor", async () => {
    pro();
    for (const task of ["chat.answer", "chat.intent", "chat.rewrite", "inbox.enrich", "insights.hero", "legacy.passthrough", "nada.de.nada", "voice.transcribe"]) {
      expect(await runWebChatTask(makeEnv(), WEB, { task, body: TEXT }), task).toEqual({ ok: false, error: "invalid", detail: "task" });
    }
    for (const task of ["text.parse", "photo.read", ""]) {
      expect(await runWebTranscriptionTask(makeEnv(), WEB, { task, audio: new Uint8Array([1]), mimeType: "audio/webm" }), task).toEqual({ ok: false, error: "invalid", detail: "task" });
    }
    expect(checks).toEqual([]);
    expect(providerCalls()).toBe(0);
  });

  it("forma: sin `messages`, foto sin imagen, audio vacío o sin tipo — `invalid` sin gastar", async () => {
    pro();
    expect(await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: { prompt: "x" } })).toEqual({ ok: false, error: "invalid", detail: "body" });
    expect(await runWebChatTask(makeEnv(), WEB, { task: "photo.read", body: TEXT })).toEqual({ ok: false, error: "invalid", detail: "yala_bad_request" });
    expect(await runWebTranscriptionTask(makeEnv(), WEB, { task: "voice.transcribe", audio: new Uint8Array(), mimeType: "audio/webm" })).toEqual({ ok: false, error: "invalid", detail: "audio" });
    expect(await runWebTranscriptionTask(makeEnv(), WEB, { task: "voice.transcribe", audio: new Uint8Array([1]), mimeType: "text/html" })).toEqual({ ok: false, error: "invalid", detail: "mime" });
    expect(checks).toEqual([]);
  });

  it("el tope de cuerpo de la tarea: `too_large` sin gastar", async () => {
    pro();
    const big = { messages: [{ role: "user", content: "x".repeat(TASKS["insights.cards"].maxBodyBytes + 1) }] };
    expect(await runWebChatTask(makeEnv(), WEB, { task: "insights.cards", body: big })).toEqual({ ok: false, error: "too_large" });
    expect(checks).toEqual([]);
  });

  it("toWebResult traduce el resto de sobres del núcleo", async () => {
    const env = (type: string, status: number) => new Response(JSON.stringify({ error: { type } }), { status });
    expect(await toWebResult(env("yala_quota_daily", 429))).toEqual({ ok: false, error: "rate", detail: "daily" });
    expect(await toWebResult(env("yala_quota_burst", 429))).toEqual({ ok: false, error: "rate", detail: "burst" });
    expect(await toWebResult(env("yala_feature_off", 403))).toEqual({ ok: false, error: "disabled" });
    expect(await toWebResult(env("yala_upstream_error", 502))).toEqual({ ok: false, error: "upstream", detail: "502" });
    expect(await toWebResult(new Response("no-json", { status: 200 }))).toEqual({ ok: false, error: "upstream", detail: "body" });
  });
});

describe("Las rutas `/v1/*` del iPhone siguen intactas", () => {
  async function iphoneChat(authorization: string | null, env = makeEnv({ ENFORCE: "enforce" })): Promise<Response> {
    return app.fetch(
      new Request("https://gw.local/v1/chat/completions", {
        method: "POST",
        headers: { ...(authorization ? { Authorization: authorization } : {}), "Content-Type": "application/json", "X-Yala-Task": "insights.cards" },
        body: JSON.stringify(TEXT),
      }),
      env,
      NOOP_CTX,
    );
  }

  it("sin sesión de App Attest: 401 yala_attest_required", async () => {
    const r = await iphoneChat(null);
    expect(r.status).toBe(401);
    expect(((await r.json()) as { error: { type: string } }).error.type).toBe("yala_attest_required");
  });

  it("el token de la web no sirve como sesión del iPhone: 401 yala_attest_invalid", async () => {
    const r = await iphoneChat(`Bearer ${WEB}`);
    expect(r.status).toBe(401);
    expect(((await r.json()) as { error: { type: string } }).error.type).toBe("yala_attest_invalid");
    expect(providerCalls()).toBe(0);
  });

  it("con su sesión: el plan lo da la sesión y el cubo es el del dispositivo, no el de la cuenta", async () => {
    const { token } = await issueSessionToken(makeEnv(), { keyId: "unit-device", tier: "pro" });
    const r = await iphoneChat(`Bearer ${token}`);
    expect(r.status).toBe(200);
    expect(checks.map((c) => c.bucket)).toEqual(["unit-device"]);
  });

  it("y en observe el iPhone sigue sin bloquear (la cuota forzada es solo de la web)", async () => {
    const env = makeEnv({ ENFORCE: "observe" });
    const { token } = await issueSessionToken(env, { keyId: "unit-device", tier: "free" });
    for (let i = 0; i < 7; i++) {
      const r = await app.fetch(
        new Request("https://gw.local/v1/chat/completions", {
          method: "POST",
          headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", "X-Yala-Task": "photo.read" },
          body: JSON.stringify(PHOTO),
        }),
        env,
        NOOP_CTX,
      );
      expect(r.status, `foto ${i + 1}`).toBe(200);
    }
  });
});
