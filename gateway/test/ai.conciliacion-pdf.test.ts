/**
 * Una página de un estado de cuenta (2.4, YAL-707): `statement.read`.
 *
 * Fija el contrato con la app: la página viaja como TEXTO (el PDF lo trae) o como imagen (escaneada), cuenta en el cubo de
 * visión como una foto, sale con el modelo y las reglas de `photo.read`, 12 000 tokens de salida y un reintento. Y lo que
 * no cambia: `photo.read` sigue pidiendo imagen, con su tope y sin reintento, y un gateway que no conoce la tarea lee la
 * imagen igual. Todos los movimientos son inventados.
 */
import { readFileSync } from "node:fs";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import app from "../src/index";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { resolveChatTask } from "../src/ai/resolve";
import { ROUTES, type ManagedRoute } from "../src/ai/routes";
import { TASKS } from "../src/ai/tasks";
import { applyCheck, applyRefund, type CheckRequest, type RefundRequest } from "../src/rate_limiter";

const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;
const SYSTEM = "You are a financial transaction extractor. Analyze images and extract transaction data.";
const STATEMENT = { "X-Yala-Task": "statement.read", "X-Yala-Category": "vision" };

type Stored = Parameters<typeof applyCheck>[0];
let stores: Map<string, Stored>;
let checks: CheckRequest[];
let refunds: number;
/** Estados que va devolviendo el proveedor; el último se repite. `0` = fallo de red. */
let upstream: number[];
let sent: Record<string, any>[];

function makeEnv(): Env {
  return {
    ENVIRONMENT: "staging",
    ENFORCE: "enforce",
    JWT_SIGNING_SECRET: "jwt-secret-unit-statement",
    OPENAI_API_KEY: "sk-unit-openai",
    RATE_LIMITER: {
      idFromName: (name: string) => name,
      get: (id: string) => ({
        fetch: async (_url: string, init?: RequestInit) => {
          const req = JSON.parse(String(init?.body ?? "{}")) as CheckRequest | RefundRequest;
          const now = Date.parse("2026-12-22T15:00:00Z");
          const stored = stores.get(id) ?? { day: "2026-12-22", counts: {}, burst: [] };
          stores.set(id, stored);
          if (req.op === "refund") {
            refunds += 1;
            applyRefund(stored, req, now);
            return Response.json({ ok: true });
          }
          checks.push(req);
          return Response.json(applyCheck(stored, req, now));
        },
      }),
    },
  } as unknown as Env;
}

beforeEach(() => {
  stores = new Map();
  checks = [];
  refunds = 0;
  upstream = [200];
  sent = [];
  vi.spyOn(console, "log").mockImplementation(() => {});
  vi.stubGlobal(
    "fetch",
    vi.fn(async (_input: unknown, init?: RequestInit) => {
      const status = upstream[Math.min(sent.length, upstream.length - 1)];
      sent.push(JSON.parse(String(init?.body)));
      if (status === 0) throw new TypeError("network");
      const body =
        status === 200
          ? { id: "x", object: "chat.completion", created: 1, model: "m", choices: [{ index: 0, message: { role: "assistant", content: "{}" }, finish_reason: "stop" }], usage: { prompt_tokens: 1, completion_tokens: 1, total_tokens: 2 } }
          : { error: { type: "server_error", code: null } };
      return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
    }),
  );
});

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

async function chat(body: unknown, headers: Record<string, string>, tier: "pro" | "free" = "pro"): Promise<Response> {
  const env = makeEnv();
  const { token } = await issueSessionToken(env, { keyId: "unit-device", tier });
  return await app.fetch(
    new Request("https://gw.local/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json", ...headers },
      body: JSON.stringify(body),
    }),
    env,
    NOOP_CTX,
  );
}

const rows = Array.from({ length: 62 }, (_, i) => `${String((i % 28) + 1).padStart(2, "0")}/11   COMERCIO PRUEBA ${i}   ${i + 10}.50`).join("\n");
const TEXT_PAGE = { model: "gpt-4.1-nano", messages: [{ role: "system", content: SYSTEM }, { role: "user", content: rows }] };
const IMAGE_PAGE = {
  model: "gpt-4.1-nano",
  messages: [
    { role: "system", content: SYSTEM },
    { role: "user", content: [{ type: "text", text: "Extract transactions." }, { type: "image_url", image_url: { url: "data:image/jpeg;base64,AAAA", detail: "auto" } }] },
  ],
};

const errorType = async (res: Response) => ((await res.json()) as { error: { type: string } }).error.type;

describe("statement.read · una página de un estado de cuenta", () => {
  it("texto sin imagen: pasa, gasta un uso de visión y el texto llega entero al modelo", async () => {
    expect((await chat(TEXT_PAGE, STATEMENT)).status).toBe(200);
    expect(checks.map((c) => c.category)).toEqual(["vision"]);
    expect(sent).toHaveLength(1);
    expect(sent[0].messages).toEqual(TEXT_PAGE.messages);
    expect(sent[0].max_completion_tokens).toBe(12000);
    expect(sent[0].response_format).toEqual({ type: "json_object" });
  });

  it("página escaneada: la imagen pasa por la misma tarea, con el detalle de la fila", async () => {
    expect((await chat(IMAGE_PAGE, STATEMENT)).status).toBe(200);
    expect(sent[0].messages[1].content[1].image_url).toEqual({ url: "data:image/jpeg;base64,AAAA", detail: "high" });
    expect(sent[0].max_completion_tokens).toBe(12000);
  });

  it("mismo modelo, esfuerzo y lado mayor que photo.read (el esquema añade las cuotas: ai.conciliacion-cuotas)", () => {
    const statement = ROUTES["statement.read"] as ManagedRoute;
    const photo = ROUTES["photo.read"] as ManagedRoute;
    const comun = (r: ManagedRoute) => ({ ...r, retries: 0, params: { ...r.params, maxOutputTokens: 0, jsonSchema: undefined } });
    expect(comun(statement)).toEqual(comun(photo));
  });

  it.each([[0], [429], [503]])("un fallo pasajero (%i) se reintenta una vez y no gasta dos usos", async (first) => {
    upstream = [first, 200];
    expect((await chat(TEXT_PAGE, STATEMENT)).status).toBe(200);
    expect(sent).toHaveLength(2);
    expect(checks).toHaveLength(1);
    expect(refunds).toBe(0);
  });

  it("si el reintento también falla, no hay tercero y el uso se devuelve", async () => {
    upstream = [503];
    expect((await chat(TEXT_PAGE, STATEMENT)).status).toBe(503);
    expect(sent).toHaveLength(2);
    expect(refunds).toBe(1);
  });

  it("sin imagen y con otro prompt → 400 sin gastar: el cubo de visión no sirve para chatear", async () => {
    const res = await chat({ ...TEXT_PAGE, messages: [{ role: "user", content: "¿cuánto gasté este mes?" }] }, STATEMENT);
    expect(res.status).toBe(400);
    expect(await errorType(res)).toBe("yala_bad_request");
    expect(checks).toHaveLength(0);
    expect(sent).toHaveLength(0);
  });

  it("un texto fuera de tamaño → 413 sin gastar", async () => {
    const huge = { ...TEXT_PAGE, messages: [TEXT_PAGE.messages[0], { role: "user", content: "x".repeat(300 * 1024) }] };
    expect((await chat(huge, STATEMENT)).status).toBe(413);
    expect(checks).toHaveLength(0);
  });
});

describe("lo que no cambia", () => {
  it("photo.read: sin imagen sigue siendo 400; con ella, 6000 tokens y sin reintento", async () => {
    expect((await chat(TEXT_PAGE, { "X-Yala-Task": "photo.read" })).status).toBe(400);
    expect(sent).toHaveLength(0);
    upstream = [503, 200];
    expect((await chat(IMAGE_PAGE, { "X-Yala-Task": "photo.read" })).status).toBe(503);
    expect(sent).toHaveLength(1);
    expect(sent[0].max_completion_tokens).toBe(6000);
  });

  it("un gateway que no conoce la tarea la deduce como photo.read: la imagen se lee igual", () => {
    expect(resolveChatTask("statement.unknown", "vision", IMAGE_PAGE)).toMatchObject({ ok: true, task: "photo.read", headerUnknown: true });
  });

  it("la app pide esta tarea con el mismo nombre", () => {
    const swift = readFileSync(new URL("../../Yala/App/Services/ProxyClientFactory.swift", import.meta.url), "utf8");
    expect(swift).toContain('case statementRead = "statement.read"');
    expect(TASKS["statement.read"].category).toBe("vision");
  });
});
