/**
 * Capa de IA liviana de la Bandeja (2.3.1): `inbox.enrich`.
 *
 * Fija el contrato: detrás del interruptor `BANDEJA_IA` (apagado, 403 `yala_feature_off` sin cuota ni modelo), cubo
 * propio `inbox` gratis para los dos planes con cupo diario (Free 40, Pro 200) y JSON estricto con el esquema que
 * decodifica la app. El arnés es el de `ai.receipt-split.test.ts` (limitador real con un Durable Object falso).
 */
import { beforeEach, afterEach, describe, expect, it, vi } from "vitest";
import app from "../src/index";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../src/rate_limiter";
import { INBOX_ENRICH_SCHEMA } from "../src/ai/schemas";
import { ROUTES } from "../src/ai/routes";

const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;
const SECRET = "jwt-secret-unit-session2";

type Stored = Parameters<typeof applyCheck>[0];
let stores: Map<string, Stored>;
let checks: CheckRequest[];
let now: number;
let upstreamStatus: number;
let sent: { url: string; json: Record<string, unknown> | null }[];

function makeEnv(bandeja: string | null = "on", enforce = "enforce"): Env {
  return {
    ENVIRONMENT: "staging",
    ...(bandeja === null ? {} : { BANDEJA_IA: bandeja }),
    ENFORCE: enforce,
    JWT_SIGNING_SECRET: SECRET,
    OPENAI_API_KEY: "sk-unit-openai",
    RATE_LIMITER: {
      idFromName: (name: string) => name,
      get: (id: string) => ({
        fetch: async (_url: string, init?: RequestInit) => {
          const req = JSON.parse(String(init?.body ?? "{}")) as CheckRequest | RefundRequest;
          const stored = stores.get(id) ?? { day: new Date(now).toISOString().slice(0, 10), counts: {}, burst: [] };
          stores.set(id, stored);
          if (req.op === "refund") {
            applyRefund(stored, req, now);
            return Response.json({ ok: true });
          }
          checks.push(req);
          // La ráfaga no es lo que se prueba aquí: cada llamada avanza un minuto.
          now += 61_000;
          return Response.json(applyCheck(stored, req, now));
        },
      }),
    },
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
  sent = [];
  now = Date.parse("2026-10-07T15:00:00Z");
  upstreamStatus = 200;
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.stubGlobal(
    "fetch",
    vi.fn(async (input: unknown, init?: RequestInit) => {
      const url = typeof input === "string" ? input : (input as Request).url;
      let json: Record<string, unknown> | null = null;
      if (typeof init?.body === "string") json = JSON.parse(init.body);
      else if (init?.body instanceof Uint8Array) {
        try {
          json = JSON.parse(new TextDecoder().decode(init.body));
        } catch {
          json = null;
        }
      }
      sent.push({ url, json });
      if (upstreamStatus !== 200) return new Response(JSON.stringify({ error: { type: "server_error", code: null } }), { status: upstreamStatus, headers: { "content-type": "application/json" } });
      if (url.includes("/audio/transcriptions")) return new Response(JSON.stringify({ text: "taxi doce" }), { status: 200, headers: { "content-type": "application/json" } });
      return new Response(JSON.stringify(CHAT_OK), { status: 200, headers: { "content-type": "application/json" } });
    }),
  );
});

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

async function bearer(tier: "pro" | "free", keyId = "unit-device"): Promise<string> {
  const { token } = await issueSessionToken(makeEnv(), { keyId, tier });
  return `Bearer ${token}`;
}

async function chat(body: unknown, headers: Record<string, string>, tier: "pro" | "free" = "free", env = makeEnv()): Promise<Response> {
  return await app.fetch(
    new Request("https://gw.local/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: await bearer(tier), "Content-Type": "application/json", ...headers },
      body: typeof body === "string" ? body : JSON.stringify(body),
    }),
    env,
    NOOP_CTX,
  );
}

const ENRICH = {
  model: "gpt-4.1-mini",
  messages: [
    { role: "system", content: "bandeja" },
    { role: "user", content: "Cargo: Apple Pay · APPLE.COM/BILL · -14.80 USD" },
  ],
};

async function errorType(res: Response): Promise<string> {
  return ((await res.json()) as { error: { type: string } }).error.type;
}

describe("inbox.enrich · la capa de IA liviana de la Bandeja", () => {
  it("con el interruptor apagado (o ausente) → 403 yala_feature_off, sin gastar ni llamar al modelo", async () => {
    for (const value of ["off", null, "ON"]) {
      const res = await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" }, "free", makeEnv(value));
      expect(res.status, `BANDEJA_IA=${String(value)}`).toBe(403);
      expect(await errorType(res)).toBe("yala_feature_off");
    }
    expect(checks).toHaveLength(0);
    expect(sent).toHaveLength(0);
  });

  it("encendida: Free pasa, gasta del cubo inbox y sale a gpt-6-luna con JSON estricto y tope", async () => {
    expect((await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" })).status).toBe(200);
    expect(checks.map((c) => c.category)).toEqual(["inbox"]);
    const body = sent[0]?.json as Record<string, any>;
    expect(body.model).toBe("gpt-6-luna");
    expect(body.response_format).toMatchObject({ type: "json_schema", json_schema: { name: "inbox_enrich", strict: true } });
    expect(body.max_completion_tokens).toBe(600);
  });

  it("no gasta las 5 notas de prueba de personal: Free sin Pro sigue con su cupo de voz entero", async () => {
    await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" });
    expect(stores.get("unit-device")?.trial?.voice ?? 0).toBe(0);
  });

  it("Free: 40 al día; el 41.º es 429 de cupo diario", async () => {
    for (let i = 0; i < 40; i++) expect((await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" })).status).toBe(200);
    const extra = await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" });
    expect(extra.status).toBe(429);
    expect(await errorType(extra)).toBe("yala_quota_daily");
  });

  it("Pro: 200 al día", async () => {
    for (let i = 0; i < 200; i++) expect((await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" }, "pro")).status).toBe(200);
    expect((await chat(ENRICH, { "X-Yala-Task": "inbox.enrich" }, "pro")).status).toBe(429);
  });

  it("una categoría declarada que no casa (voz) → 400", async () => {
    const res = await chat(ENRICH, { "X-Yala-Task": "inbox.enrich", "X-Yala-Category": "voice" });
    expect(res.status).toBe(400);
    expect(await errorType(res)).toBe("yala_task_mismatch");
  });

  it("el esquema y la fila: todos los campos obligatorios y nullables, OpenAI (el proveedor que nombra la política)", () => {
    const schema = INBOX_ENRICH_SCHEMA.schema;
    expect([...schema.required].sort()).toEqual(Object.keys(schema.properties).sort());
    const route = ROUTES["inbox.enrich"];
    expect(route.mode).toBe("managed");
    if (route.mode === "managed") expect(route.provider).toBe("openai");
  });
});
