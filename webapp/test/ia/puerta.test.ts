/**
 * IA de Yala web, parte 6 (YAL-578): la puerta del Worker. Sin red ni gateway: el binding `GATEWAY_WEB_AI` es un stub que
 * contesta como `WebAIGateway` (solo el rol `yala_web` pasa) y apunta cada llamada. Cero llamadas a proveedores.
 *
 * Lo que fija: el despachador de `ia.ts` (rutas por dirección exacta, alcance viva/completa, `Origin`), el cuerpo con el
 * tope de cada ruta (JSON o audio), la renovación UNA vez del token de antes de web3_02 y su guardado, el mapeo de errores
 * a HTTP (`pro_required` 403, `rate` 429, `too_large` 413, `invalid` 400, `disabled`/`upstream` 503) y los bindings
 * declarados en los dos entornos.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import {
  conRenovacionIA,
  respuestaDeErrorIA,
  RUTAS_DE_IA,
  type AIGatewayBinding,
  type MapaDeIA,
  type RutaDeIA,
  type WebAIResult,
  type WebChatInput,
  type WebTranscriptionInput,
} from "../../src/worker/ia";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

type Llamada = { tipo: "chat" | "audio"; role: string; input: WebChatInput | WebTranscriptionInput };

function rolDe(token: string): string {
  return (JSON.parse(atob(token.split(".")[1]!.replace(/-/g, "+").replace(/_/g, "/"))) as { role: string }).role;
}

/** Pregunta con un texto (JSON) y devuelve lo que contestó el gateway. */
const PREGUNTA: RutaDeIA = {
  alcance: "completa",
  permiso: "chat",
  cuerpo: "json",
  maxBytes: 64 * 1024,
  async manejar({ cuerpo, chat }) {
    if (cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
    const texto = (cuerpo.valor as { texto?: unknown }).texto;
    if (typeof texto !== "string") return { ok: false, error: "invalid" };
    const r = await chat({ task: "insights.cards", body: { messages: [{ role: "user", content: texto }] } });
    return r.ok ? { ok: true, body: { respuesta: r.body } } : r;
  },
};

/** Una nota de voz de un recibo (Grupos): basta la sesión. */
const NOTA: RutaDeIA = {
  alcance: "viva",
  permiso: "chat",
  cuerpo: "audio",
  maxBytes: 1024,
  async manejar({ cuerpo, transcribir }) {
    if (cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
    const r = await transcribir({ task: "receipt.transcribe", audio: cuerpo.bytes, mimeType: cuerpo.mimeType, language: "es" });
    return r.ok ? { ok: true, status: 201, body: r.body } : r;
  },
};

/** Dos llamadas en la misma petición: la renovación se comparte. */
const DOBLE: RutaDeIA = {
  alcance: "completa",
  permiso: "chat",
  cuerpo: "json",
  maxBytes: 1024,
  async manejar({ chat }) {
    const a = await chat({ task: "insights.cards", body: { messages: [] } });
    const b = await chat({ task: "trends.summary", body: { messages: [] } });
    return a.ok && b.ok ? { ok: true, body: { dos: true } } : !a.ok ? a : (b as { ok: false; error: "invalid" });
  },
};

const ROMPE: RutaDeIA = {
  alcance: "completa",
  permiso: "chat",
  cuerpo: "json",
  maxBytes: 1024,
  async manejar() {
    throw new TypeError("boom");
  },
};

const MAPA: MapaDeIA = new Map([
  ["/api/ia/prueba", PREGUNTA],
  ["/api/ia/nota", NOTA],
  ["/api/ia/doble", DOBLE],
  ["/api/ia/rompe", ROMPE],
]);

interface Opciones {
  kind?: "complete" | "groups_only";
  oldRole?: boolean;
  sinBinding?: boolean;
  /** Lo que contesta el gateway a un token `yala_web` (por defecto, ok). */
  responder?: (l: Llamada) => WebAIResult;
  lanza?: boolean;
}

async function montar(opts: Opciones = {}) {
  const supabase = await FakeSupabase.create();
  const llamadas: Llamada[] = [];
  const contestar = async (l: Llamada): Promise<WebAIResult> => {
    llamadas.push(l);
    if (opts.lanza) throw new Error("binding caído");
    if (l.role !== "yala_web") return { ok: false, error: "role" };
    return opts.responder?.(l) ?? { ok: true, status: 200, body: { eco: l.input.task } };
  };
  const binding: AIGatewayBinding = {
    runChatTask: (token, input) => contestar({ tipo: "chat", role: rolDe(token), input }),
    runTranscriptionTask: (token, input) => contestar({ tipo: "audio", role: rolDe(token), input }),
  };
  const env = makeEnv(opts.sinBinding ? {} : { GATEWAY_WEB_AI: binding });
  const clock = { now: 1_800_000_000 };
  supabase.now = () => clock.now;
  supabase.oldWebRole = opts.oldRole === true;
  const app = createApp({
    fetcher: supabase.fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    ia: MAPA,
  });
  const call = (req: Request) => app.fetch(req, env);
  const browser = new Browser(call);
  const ana: TestUser = supabase.darPermisoIA(supabase.addUser({ email: "ana@yala.test", kind: opts.kind ?? "complete" }));
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { supabase, browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown, headers: Record<string, string> = {}) {
  const raw = typeof body === "string" ? body : JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE, ...headers },
  });
}

async function postAudio(b: Browser, path: string, bytes: Uint8Array, tipo = "audio/webm;codecs=opus") {
  return b.request(path, {
    method: "POST",
    body: new Blob([bytes as Uint8Array<ArrayBuffer>]),
    headers: { "Content-Type": tipo, "Content-Length": String(bytes.byteLength), Origin: BASE },
  });
}

describe("ia.ts · la puerta conectada", () => {
  it("las rutas propias las añaden las partes 7 a 9 (la 7: el chat y sus sugerencias; la 8: la captura; la 9: los análisis) el dictado del chat (YAL-861), el estado de cuenta (YAL-868) y la boleta escrita (YAL-936)", () => {
    expect([...RUTAS_DE_IA.keys()]).toEqual([
      "/api/ia/chat",
      "/api/ia/sugerencias",
      "/api/ia/captura/texto",
      "/api/ia/captura/foto",
      "/api/ia/estado-de-cuenta",
      "/api/ia/captura/voz",
      "/api/ia/dictado",
      "/api/ia/insights",
      "/api/ia/tendencias",
      "/api/ia/hormiga",
      "/api/ia/boleta/foto",
      "/api/ia/boleta/voz",
      "/api/ia/boleta/texto",
      "/api/ia/presupuestos-sugeridos",
    ]);
  });

  it("una dirección de IA que no está en el mapa es 404", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/no-existe", { texto: "hola" });
    expect([res.status, await res.json()]).toEqual([404, { error: "no_existe" }]);
    expect(llamadas).toEqual([]);
  });

  it("una ruta registrada pregunta con el token de la sesión (rol yala_web) y devuelve lo del gateway", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/prueba", { texto: "¿cuánto gasté?" });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ respuesta: { eco: "insights.cards" } });
    expect(llamadas).toHaveLength(1);
    expect(llamadas[0]).toMatchObject({ tipo: "chat", role: "yala_web", input: { task: "insights.cards" } });
  });

  it("sin sesión, 401; desde otro origen, 403; con GET, 404 (solo POST)", async () => {
    const { browser, llamadas } = await montar();
    const otro = await post(browser, "/api/ia/prueba", { texto: "x" }, { Origin: "https://malo.test" });
    expect(otro.status).toBe(403);
    const get = await browser.request("/api/ia/prueba");
    expect(get.status).toBe(404);
    expect(llamadas).toEqual([]);
    const { browser: nuevo } = await montar();
    nuevo.jar.clear();
    const sin = await post(nuevo, "/api/ia/prueba", { texto: "x" });
    expect(sin.status).toBe(401);
  });

  it("alcance: una cuenta «solo Grupos» recibe 409 en una ruta `completa` y entra en una `viva`", async () => {
    const { browser, llamadas } = await montar({ kind: "groups_only" });
    const res = await post(browser, "/api/ia/prueba", { texto: "x" });
    expect([res.status, await res.json()]).toEqual([409, { error: "solo_grupos" }]);
    expect(llamadas).toEqual([]);
    const nota = await postAudio(browser, "/api/ia/nota", new Uint8Array([1, 2, 3]));
    expect(nota.status).toBe(201);
  });

  it("sin el binding `GATEWAY_WEB_AI`: 503 ia_no_disponible y lo demás sigue", async () => {
    const { browser } = await montar({ sinBinding: true });
    const res = await post(browser, "/api/ia/prueba", { texto: "x" });
    expect([res.status, await res.json()]).toEqual([503, { error: "ia_no_disponible" }]);
    expect((await browser.request("/api/me")).status).toBe(200);
  });

  it("un throw del binding o de la ruta es 503, nunca un 500", async () => {
    const { browser } = await montar({ lanza: true });
    const res = await post(browser, "/api/ia/prueba", { texto: "x" });
    expect([res.status, await res.json()]).toEqual([503, { error: "ia_no_disponible" }]);
    const { browser: b2 } = await montar();
    const rota = await post(b2, "/api/ia/rompe", {});
    expect([rota.status, await rota.json()]).toEqual([503, { error: "ia_no_disponible" }]);
  });
});

describe("ia.ts · el cuerpo con el tope de cada ruta", () => {
  it("audio: los bytes y el tipo del navegador llegan tal cual a la transcripción", async () => {
    const { browser, llamadas } = await montar();
    const res = await postAudio(browser, "/api/ia/nota", new Uint8Array([7, 8, 9]), "audio/mp4");
    expect(res.status).toBe(201);
    const input = llamadas[0]!.input as WebTranscriptionInput;
    expect(llamadas[0]!.tipo).toBe("audio");
    expect([...new Uint8Array(input.audio)]).toEqual([7, 8, 9]);
    expect(input).toMatchObject({ task: "receipt.transcribe", mimeType: "audio/mp4", language: "es" });
  });

  it("pasar el tope es 413 sin llamar al gateway; un cuerpo que no es del tipo es 400", async () => {
    const { browser, llamadas } = await montar();
    expect((await postAudio(browser, "/api/ia/nota", new Uint8Array(1025))).status).toBe(413);
    expect((await postAudio(browser, "/api/ia/nota", new Uint8Array([1]), "text/plain")).status).toBe(400);
    expect((await postAudio(browser, "/api/ia/nota", new Uint8Array(0))).status).toBe(400);
    expect((await post(browser, "/api/ia/nota", { x: 1 })).status).toBe(400);
    expect((await post(browser, "/api/ia/prueba", "{no es json")).status).toBe(400);
    expect((await post(browser, "/api/ia/doble", { relleno: "x".repeat(2000) })).status).toBe(413);
    expect(llamadas).toEqual([]);
  });

  it("el tope de la ruta deja pasar más que el JSON general de 4 KB", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/prueba", { texto: "x".repeat(20 * 1024) });
    expect(res.status).toBe(200);
    expect(llamadas).toHaveLength(1);
  });
});

describe("ia.ts · renovación del token de antes de web3_02", () => {
  it("se renueva UNA vez y se repite; la cookie sigue valiendo con el token nuevo", async () => {
    const { browser, llamadas, supabase } = await montar({ oldRole: true });
    supabase.oldWebRole = false; // el hook ya da `yala_web` al renovar
    const res = await post(browser, "/api/ia/prueba", { texto: "x" });
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => l.role)).toEqual(["yala_mcp_reader", "yala_web"]);
    expect((await post(browser, "/api/ia/prueba", { texto: "y" })).status).toBe(200);
    expect(llamadas.map((l) => l.role)).toEqual(["yala_mcp_reader", "yala_web", "yala_web"]);
  });

  it("dos llamadas en una petición comparten la renovación: la segunda ya sale con el token nuevo", async () => {
    const { browser, llamadas, supabase } = await montar({ oldRole: true });
    supabase.oldWebRole = false;
    const res = await post(browser, "/api/ia/doble", {});
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => l.role)).toEqual(["yala_mcp_reader", "yala_web", "yala_web"]);
  });

  it("si al renovar sigue sin el rol, no insiste: 503 ia_no_disponible", async () => {
    const { browser, llamadas } = await montar({ oldRole: true });
    const res = await post(browser, "/api/ia/prueba", { texto: "x" });
    expect([res.status, await res.json()]).toEqual([503, { error: "ia_no_disponible" }]);
    expect(llamadas).toHaveLength(2);
  });

  it("conRenovacionIA no renueva ante otro error", async () => {
    let renovaciones = 0;
    const r = await conRenovacionIA(() => "t", async () => ({ ok: false, error: "rate" }), async () => (renovaciones++, "nuevo"));
    expect(r).toEqual({ ok: false, error: "rate" });
    expect(renovaciones).toBe(0);
  });
});

describe("ia.ts · errores del gateway a HTTP", () => {
  const casos: [WebAIResult, number, Record<string, unknown>, string | null][] = [
    [{ ok: false, error: "pro_required" }, 403, { error: "requiere_pro", motivo: "plan" }, null],
    [{ ok: false, error: "pro_required", detail: "trial" }, 403, { error: "requiere_pro", motivo: "prueba_agotada" }, null],
    [{ ok: false, error: "rate", detail: "daily" }, 429, { error: "limite", motivo: "dia" }, null],
    [{ ok: false, error: "rate", detail: "burst" }, 429, { error: "limite", motivo: "rafaga" }, "60"],
    [{ ok: false, error: "too_large" }, 413, { error: "demasiado_grande" }, null],
    [{ ok: false, error: "invalid", detail: "task" }, 400, { error: "entrada" }, null],
    [{ ok: false, error: "disabled" }, 503, { error: "ia_apagada" }, null],
    [{ ok: false, error: "upstream", detail: "500" }, 503, { error: "ia_no_disponible" }, "30"],
  ];

  for (const [resultado, status, body, retry] of casos) {
    it(`${!resultado.ok ? resultado.error : ""}${!resultado.ok && resultado.detail ? `/${resultado.detail}` : ""} → ${status}`, async () => {
      const { browser } = await montar({ responder: () => resultado });
      const res = await post(browser, "/api/ia/prueba", { texto: "x" });
      expect([res.status, await res.json()]).toEqual([status, body]);
      expect(res.headers.get("Retry-After")).toBe(retry);
    });
  }

  it("`token` del gateway (la sesión ya se comprobó viva) no cierra la sesión: 503", () => {
    expect(respuestaDeErrorIA({ error: "token" }).status).toBe(503);
  });
});

describe("wrangler.toml · el binding en los dos entornos", () => {
  const toml = readFileSync(new URL("../../wrangler.toml", import.meta.url), "utf8");
  const bloques = toml.split(/\n(?=\[)/).filter((b) => /binding\s*=\s*"GATEWAY_WEB_AI"/.test(b));

  it("staging y producción apuntan a `WebAIGateway` de su gateway", () => {
    expect(bloques).toHaveLength(2);
    const staging = bloques.find((b) => b.startsWith("[[services]]"));
    const prod = bloques.find((b) => b.startsWith("[[env.production.services]]"));
    expect(staging).toMatch(/service\s*=\s*"yala-gateway-staging"/);
    expect(staging).toMatch(/entrypoint\s*=\s*"WebAIGateway"/);
    expect(prod).toMatch(/service\s*=\s*"yala-gateway-production"/);
    expect(prod).toMatch(/entrypoint\s*=\s*"WebAIGateway"/);
  });
});
