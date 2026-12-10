/**
 * Presupuestos y avisos con IA (2.4, lote 3): `budgets.suggest`.
 *
 * Fija el contrato de la tarea nueva: es de Pro (cubo `insights`; Free recibe 403 sin gastar ni llamar al modelo), sale a
 * la fila de la tabla con JSON estricto y el esquema que decodifica la app (`PresupuestosIARespuesta`), y el nombre es el
 * mismo que el `ProxyTask` de la app. El arnés es el de `ai.bandeja-ia.test.ts` (limitador real con un Durable Object
 * falso).
 */
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { beforeEach, afterEach, describe, expect, it, vi } from "vitest";
import app from "../src/index";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../src/rate_limiter";
import { BUDGETS_SUGGEST_SCHEMA } from "../src/ai/schemas";
import { ROUTES } from "../src/ai/routes";
import { TASKS } from "../src/ai/tasks";

const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;
const SECRET = "jwt-secret-unit-session2";

type Stored = Parameters<typeof applyCheck>[0];
let stores: Map<string, Stored>;
let checks: CheckRequest[];
let now: number;
let upstreamStatus: number;
let sent: { url: string; json: Record<string, unknown> | null }[];

function makeEnv(enforce = "enforce"): Env {
  return {
    ENVIRONMENT: "staging",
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

const SUGGEST = {
  model: "gpt-4.1-mini",
  messages: [
    { role: "system", content: "presupuestos" },
    { role: "user", content: '{"candidates":[{"id":"a1","kind":"adjust","name":"Comida fuera","amount":1050}]}' },
  ],
};

async function errorType(res: Response): Promise<string> {
  return ((await res.json()) as { error: { type: string } }).error.type;
}

describe("budgets.suggest · sugerencias de presupuestos de la IA (Pro)", () => {
  it("Pro: pasa, gasta del cubo insights y sale a la fila con JSON estricto y su tope", async () => {
    expect((await chat(SUGGEST, { "X-Yala-Task": "budgets.suggest" }, "pro")).status).toBe(200);
    expect(checks.map((c) => c.category)).toEqual(["insights"]);
    const body = sent[0]?.json as Record<string, any>;
    const route = ROUTES["budgets.suggest"];
    expect(route.mode).toBe("managed");
    if (route.mode === "managed") expect(body.model).toBe(route.model);
    expect(body.response_format).toMatchObject({ type: "json_schema", json_schema: { name: "budgets_suggest", strict: true } });
    expect(body.max_completion_tokens).toBe(900);
  });

  it("Free: 403 yala_pro_required, sin gastar cuota ni llamar al modelo (P1: la IA es Pro)", async () => {
    const res = await chat(SUGGEST, { "X-Yala-Task": "budgets.suggest" }, "free");
    expect(res.status).toBe(403);
    expect(await errorType(res)).toBe("yala_pro_required");
    expect(sent).toHaveLength(0);
  });

  it("una categoría declarada que no casa (voz) → 400, sin llamar", async () => {
    const res = await chat(SUGGEST, { "X-Yala-Task": "budgets.suggest", "X-Yala-Category": "voice" }, "pro");
    expect(res.status).toBe(400);
    expect(await errorType(res)).toBe("yala_task_mismatch");
    expect(sent).toHaveLength(0);
  });

  it("la tarea: cubo insights, siempre con cabecera, tope de cuerpo de 128 KB", () => {
    const task = TASKS["budgets.suggest"];
    expect(task.category).toBe("insights");
    expect("deducedOnly" in task).toBe(false);
    expect(task.maxBodyBytes).toBe(128 * 1024);
  });

  it("el esquema: todo obligatorio, la IA solo devuelve ids y razones (ninguna cifra propia)", () => {
    const schema = BUDGETS_SUGGEST_SCHEMA.schema;
    expect([...schema.required].sort()).toEqual(Object.keys(schema.properties).sort());
    const item = schema.properties.suggestions.items;
    expect([...item.required].sort()).toEqual(["id", "reason"]);
    expect(Object.keys(item.properties).sort()).toEqual(["id", "reason"]);
    const route = ROUTES["budgets.suggest"];
    if (route.mode === "managed") {
      expect(route.provider).toBe("openai");
      expect(route.params.jsonSchema).toBe(BUDGETS_SUGGEST_SCHEMA);
      expect(route.params.strictSchema).toBe(true);
    }
  });

  it("la app nombra la tarea igual (ProxyTask) y su prompt vive en InsightsLLMService", () => {
    const root = resolve(__dirname, "../..");
    const factory = readFileSync(resolve(root, "Yala/App/Services/ProxyClientFactory.swift"), "utf8");
    expect(factory).toContain('case budgetsSuggest = "budgets.suggest"');
    const service = readFileSync(resolve(root, "Yala/Services/InsightsLLMService.swift"), "utf8");
    expect(service).toContain("ProxyClientFactory.makeOpenAI(task: .budgetsSuggest)");
    expect(service).toContain("static func budgetSuggestionsSystemPrompt(");
  });
});
