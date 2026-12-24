/**
 * Conciliador con IA (2.4, YAL-712): `statement.match`.
 *
 * Fija el contrato de la tarea: cubo `inbox` (gratis con cupo, sin gastar las fotos de prueba) y sin depender del
 * interruptor `BANDEJA_IA`; sale a la fila de la tabla con JSON estricto; y la app y el gateway nombran igual la tarea, los
 * campos y los motivos. El arnés es el de `ai.presupuestos-ia.test.ts`. Datos inventados.
 */
import { readFileSync } from "node:fs";
import { beforeEach, afterEach, describe, expect, it, vi } from "vitest";
import app from "../src/index";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../src/rate_limiter";
import { STATEMENT_MATCH_REASONS, STATEMENT_MATCH_SCHEMA } from "../src/ai/schemas";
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

const MATCH = {
  model: "gpt-4.1-mini",
  messages: [
    { role: "system", content: "conciliar" },
    { role: "user", content: "- b2 | 2026-11-11 Wed | -52.00 | RAPPI*1187 | Rappi\n- l0-y3 | 2026-11-10 Tue | -48.50 | Trattoria Luna | Restaurantes | -" },
  ],
};
const TASK = { "X-Yala-Task": "statement.match" };

async function errorType(res: Response): Promise<string> {
  return ((await res.json()) as { error: { type: string } }).error.type;
}

describe("statement.match · casar cobros del banco con registros de Yala", () => {
  it("Free y Pro: pasa sin `BANDEJA_IA`, gasta del cubo inbox y sale a la fila con JSON estricto y su tope", async () => {
    for (const tier of ["free", "pro"] as const) expect((await chat(MATCH, TASK, tier)).status).toBe(200);
    expect(checks.map((c) => c.category)).toEqual(["inbox", "inbox"]);
    const body = sent[0]?.json as Record<string, any>;
    const route = ROUTES["statement.match"];
    if (route.mode !== "managed") throw new Error("statement.match tiene que ser managed");
    expect(body.model).toBe(route.model);
    expect(body.response_format).toMatchObject({ type: "json_schema", json_schema: { name: "statement_match", strict: true } });
    expect(body.max_completion_tokens).toBe(route.params.maxOutputTokens);
  });

  it("no gasta las fotos de prueba de quien usa su conciliación de regalo", async () => {
    await chat(MATCH, TASK, "free");
    expect(stores.get("unit-device")?.trial?.vision ?? 0).toBe(0);
  });

  it("si el proveedor falla, devuelve el uso y el error llega a la app (que sigue sin la IA)", async () => {
    upstreamStatus = 500;
    expect((await chat(MATCH, TASK)).status).toBeGreaterThanOrEqual(500);
    expect(stores.get("unit-device")?.counts.inbox ?? 0).toBe(0);
  });

  it("una categoría declarada que no casa (visión) → 400, sin llamar", async () => {
    const res = await chat(MATCH, { ...TASK, "X-Yala-Category": "vision" });
    expect(res.status).toBe(400);
    expect(await errorType(res)).toBe("yala_task_mismatch");
    expect(sent).toHaveLength(0);
  });

  it("un cuerpo de más de 64 KB → 413, sin llamar: solo caben sobrantes", async () => {
    const grande = { ...MATCH, messages: [{ role: "user", content: "x".repeat(65 * 1024) }] };
    expect((await chat(grande, TASK)).status).toBe(413);
    expect(sent).toHaveLength(0);
  });

  it("el esquema: todo obligatorio y cerrado; la IA solo devuelve ids, confianza y un motivo de la lista", () => {
    const par = STATEMENT_MATCH_SCHEMA.schema.properties.pairs.items;
    expect([...par.required].sort()).toEqual(["bank_id", "confidence", "reason", "yala_id"]);
    expect([...par.required].sort()).toEqual(Object.keys(par.properties).sort());
    expect(par.additionalProperties).toBe(false);
    expect(par.properties.reason.enum).toEqual([...STATEMENT_MATCH_REASONS]);
    const route = ROUTES["statement.match"];
    if (route.mode === "managed") {
      expect(route.provider).toBe("openai");
      expect(route.params.jsonSchema).toBe(STATEMENT_MATCH_SCHEMA);
    }
  });

  it("la app nombra igual la tarea, los campos y los motivos", () => {
    const leer = (ruta: string) => readFileSync(new URL(`../../${ruta}`, import.meta.url), "utf8");
    expect(leer("Yala/App/Services/ProxyClientFactory.swift")).toContain('case statementMatch = "statement.match"');
    expect(TASKS["statement.match"].category).toBe("inbox");
    const logica = leer("Yala/App/Logic/Conciliador/ConciliadorIA.swift");
    for (const campo of ['"bank_id"', '"yala_id"']) expect(logica).toContain(campo);
    for (const motivo of STATEMENT_MATCH_REASONS) expect(logica).toContain(`- ${motivo}:`);
  });
});
