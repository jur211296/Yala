/**
 * Canales de difusión de APNs (YAL-760): cada llamada es la que documenta Apple (host, puerto, ruta, cabeceras y cuerpo), un
 * fallo nunca lanza, y la ruta de diagnóstico no existe en producción y no deja canales sin borrar.
 */
import { exportPKCS8, generateKeyPair } from "jose";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { _resetJwtCacheForTests } from "../src/push/apns";
import { borrarCanal, canalNoExiste, crearCanal, enviarPorCanal, falloPasajero, leerCanal, listarCanales } from "../src/push/apnsCanales";
import worker from "../src/index";

const CANAL = "dHN0LXNyY2gtY2hubA==";
const SANDBOX = "https://api-manage-broadcast.sandbox.push.apple.com:2195";
const PRODUCCION = "https://api-manage-broadcast.push.apple.com:2196";
const APP = "/1/apps/com.jurgenschmidt.yala.dev";
const AHORA = Date.parse("2026-12-24T20:00:00Z");

let pem = "";
beforeAll(async () => {
  pem = await exportPKCS8((await generateKeyPair("ES256", { extractable: true })).privateKey);
});
beforeEach(() => {
  _resetJwtCacheForTests();
  vi.spyOn(Date, "now").mockReturnValue(AHORA);
});
afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

const makeEnv = (over: Record<string, unknown> = {}) =>
  ({
    ENVIRONMENT: "staging",
    DEV_SHARED_SECRET: "test-dev-secret",
    APNS_AUTH_KEY: pem,
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    ...over,
  }) as unknown as Env;

interface Pedido {
  url: string;
  metodo: string;
  h: Headers;
  cuerpo: unknown;
}

function apns(responde: (p: Pedido) => Response | Promise<Response>) {
  const pedidos: Pedido[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (url: string, init: RequestInit) => {
      const p = { url, metodo: init.method!, h: new Headers(init.headers), cuerpo: init.body ? JSON.parse(String(init.body)) : undefined };
      pedidos.push(p);
      return responde(p);
    }),
  );
  return pedidos;
}

const vacia = (status: number, headers: Record<string, string> = {}) => new Response(null, { status, headers });
const rechazo = (status: number, reason: string) => new Response(JSON.stringify({ reason }), { status });

describe("gestionar canales", () => {
  it("crear: guardado 1 de serie, y el id sale de la cabecera", async () => {
    const p = apns(() => vacia(201, { "apns-channel-id": CANAL, "apns-request-id": "req-1" }));
    expect(await crearCanal(makeEnv(), { sandbox: true })).toEqual({ ok: true, status: 201, canalId: CANAL, requestId: "req-1", host: SANDBOX, ms: 0 });
    expect(p[0]).toMatchObject({ url: `${SANDBOX}${APP}/channels`, metodo: "POST", cuerpo: { "message-storage-policy": 1, "push-type": "LiveActivity" } });
    expect(p[0].h.get("authorization")).toMatch(/^bearer ey/);

    await crearCanal(makeEnv(), { sandbox: false, guardado: 0 });
    expect(p[1]).toMatchObject({ url: `${PRODUCCION}${APP}/channels`, cuerpo: { "message-storage-policy": 0 } });
  });

  it("crear sin id en la respuesta no vale, y un rechazo trae su motivo", async () => {
    apns(() => vacia(201));
    expect(await crearCanal(makeEnv(), { sandbox: true })).toMatchObject({ ok: false, status: 201 });
    apns(() => rechazo(403, "FeatureNotEnabled"));
    expect(await crearCanal(makeEnv(), { sandbox: true })).toMatchObject({ ok: false, status: 403, reason: "FeatureNotEnabled" });
  });

  it("leer y borrar llevan el canal en la cabecera; borrar bien es 204", async () => {
    const p = apns((x) =>
      x.metodo === "GET" ? new Response(JSON.stringify({ "message-storage-policy": 1, "push-type": "LiveActivity" })) : vacia(204),
    );
    expect(await leerCanal(makeEnv(), { sandbox: true, canalId: CANAL })).toMatchObject({ ok: true, guardado: 1, pushType: "LiveActivity" });
    expect(await borrarCanal(makeEnv(), { sandbox: true, canalId: CANAL })).toMatchObject({ ok: true, status: 204 });
    expect(p.map((x) => [x.metodo, x.url, x.h.get("apns-channel-id")])).toEqual([
      ["GET", `${SANDBOX}${APP}/channels`, CANAL],
      ["DELETE", `${SANDBOX}${APP}/channels`, CANAL],
    ]);
  });

  it("listar: una respuesta ilegible no se confunde con «no hay canales»", async () => {
    const p = apns(() => new Response(JSON.stringify({ channels: [CANAL, "b3Rybw=="] })));
    expect(await listarCanales(makeEnv(), { sandbox: true })).toMatchObject({ ok: true, canales: [CANAL, "b3Rybw=="] });
    expect(p[0].url).toBe(`${SANDBOX}${APP}/all-channels`);
    apns(() => new Response(JSON.stringify({ channels: [] })));
    expect((await listarCanales(makeEnv(), { sandbox: true })).canales).toEqual([]);
    apns(() => new Response("no es json"));
    const roto = await listarCanales(makeEnv(), { sandbox: true });
    expect(roto.ok).toBe(false);
    expect(roto.canales).toBeUndefined();
  });

  it("si el Worker no negocia HTTP/2, es fallo de transporte y no lanza", async () => {
    apns(() => Promise.reject(new Error("ALPN")));
    const r = await crearCanal(makeEnv(), { sandbox: true });
    expect(r).toMatchObject({ ok: false, host: SANDBOX });
    expect(r.status).toBeUndefined();
    expect(r.transportError).toContain("ALPN");
  });
});

describe("qué hacer con un fallo", () => {
  const r = (status?: number, reason?: string) => ({ ok: false, status, reason, host: "h", ms: 0 });

  it("solo lo que Apple llama «no existe» da el canal por perdido", () => {
    for (const x of [r(400, "ChannelNotRegistered"), r(400, "BadChannelId"), r(410)]) expect(canalNoExiste(x)).toBe(true);
    for (const x of [r(400, "MissingChannelId"), r(403, "InvalidProviderToken"), r(404, "BadPath"), r(503), r()]) expect(canalNoExiste(x)).toBe(false);
    expect(canalNoExiste({ ...r(200), ok: true })).toBe(false);
  });

  it("se reintenta sin respuesta, con 429 y con 5xx; un rechazo no", () => {
    for (const x of [r(), r(429), r(500), r(503)]) expect(falloPasajero(x)).toBe(true);
    for (const x of [r(400, "ChannelNotRegistered"), r(403)]) expect(falloPasajero(x)).toBe(false);
  });

  it("una llamada que no contesta se corta y cuenta como fallo de transporte", async () => {
    vi.spyOn(AbortSignal, "timeout").mockImplementation(() => AbortSignal.abort(new Error("sin respuesta")));
    vi.stubGlobal("fetch", (_u: string, init: RequestInit) => new Promise((_, no) => (init.signal!.aborted ? no(init.signal!.reason) : undefined)));
    const x = await crearCanal(makeEnv(), { sandbox: true });
    expect(AbortSignal.timeout).toHaveBeenCalledWith(5000);
    expect(x.transportError).toContain("sin respuesta");
    expect(falloPasajero(x)).toBe(true);
  });
});

describe("enviar por canal", () => {
  const end = { sandbox: true, canalId: CANAL, event: "end" as const, contentState: { a: 1 }, timestamp: 1000, dismissalDate: 10 };

  it("un end lleva su contenido, su retiro y las cabeceras que Apple exige", async () => {
    const p = apns(() => vacia(200, { "apns-unique-id": "u-1" }));
    expect(await enviarPorCanal(makeEnv(), { ...end, expirationSeconds: 3600 })).toMatchObject({ ok: true, uniqueId: "u-1" });
    expect(p[0].url).toBe("https://api.sandbox.push.apple.com/4/broadcasts/apps/com.jurgenschmidt.yala.dev");
    expect(p[0].cuerpo).toEqual({ aps: { timestamp: 1000, event: "end", "content-state": { a: 1 }, "dismissal-date": 10 } });
    expect(p[0].h.get("apns-channel-id")).toBe(CANAL);
    expect(p[0].h.get("apns-push-type")).toBe("liveactivity");
    expect(p[0].h.get("apns-priority")).toBe("10");
    expect(p[0].h.get("apns-expiration")).toBe(String(AHORA / 1000 + 3600));
  });

  it("sin ventana no se guarda, y nunca pide más de las 8 h de Apple", async () => {
    const p = apns(() => vacia(200));
    await enviarPorCanal(makeEnv(), end);
    await enviarPorCanal(makeEnv(), { ...end, sandbox: false, expirationSeconds: 24 * 3600, hostAlterno: true });
    expect(p[0].h.get("apns-expiration")).toBe("0");
    expect(p[1].h.get("apns-expiration")).toBe(String(AHORA / 1000 + 8 * 3600));
    expect(p[1].url).toMatch(/^https:\/\/api-broadcast\.push\.apple\.com\/4\/broadcasts\//);
  });
});

describe("la ruta de diagnóstico", () => {
  const post = (env: Env, secreto?: string) =>
    (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
      "/v1/debug/canales",
      { method: "POST", headers: secreto ? { "X-Yala-Dev-Secret": secreto } : {} },
      env,
    );

  /** Un APNs que guarda canales de verdad. */
  function apnsConCanales(falla: (p: Pedido) => Response | null = () => null) {
    const vivos = new Set<string>(["YWplbm8="]);
    const pedidos = apns((p) => {
      const r = falla(p);
      if (r) return r;
      if (p.url.includes("/4/broadcasts/")) return vacia(200);
      if (p.url.endsWith("/all-channels")) return new Response(JSON.stringify({ channels: [...vivos] }));
      if (p.metodo === "POST") {
        vivos.add(CANAL);
        return vacia(201, { "apns-channel-id": CANAL });
      }
      if (p.metodo === "DELETE") {
        vivos.delete(p.h.get("apns-channel-id")!);
        return vacia(204);
      }
      return new Response(JSON.stringify({ "message-storage-policy": 1, "push-type": "LiveActivity" }));
    });
    return { vivos, pedidos };
  }

  it("en producción no existe; fuera, pide el secreto y la llave. Sin eso no llama a Apple", async () => {
    const p = apns(() => vacia(200));
    expect((await post(makeEnv({ ENVIRONMENT: "production" }), "test-dev-secret")).status).toBe(404);
    expect((await post(makeEnv())).status).toBe(401);
    expect((await post(makeEnv(), "otro")).status).toBe(401);
    expect((await post(makeEnv({ APNS_AUTH_KEY: undefined }), "test-dev-secret")).status).toBe(503);
    expect(p).toEqual([]);
  });

  it("recorre todo contra sandbox, prueba los dos hosts y borra solo el canal que creó, sin enseñar ids", async () => {
    const { vivos, pedidos } = apnsConCanales();
    const res = await post(makeEnv(), "test-dev-secret");
    const texto = await res.text();
    expect(res.status).toBe(200);
    expect(JSON.parse(texto)).toMatchObject({
      ok: true,
      crear: { status: 201 },
      leer: { status: 200, guardado: 1 },
      listar: { total: 2, incluyeElNuevo: true },
      enviar: { ok: true, host: "https://api.sandbox.push.apple.com" },
      enviarAlterno: { ok: true, host: "https://api-broadcast.sandbox.push.apple.com" },
      borrar: { status: 204 },
      quedan: 1,
    });
    expect(texto).not.toContain(CANAL);
    expect([...vivos]).toEqual(["YWplbm8="]);
    for (const p of pedidos) expect(p.url).toContain("sandbox");
  });

  it("si el envío falla, el canal se borra igual; si el borrado falla una vez, se repite", async () => {
    let borrados = 0;
    const { vivos } = apnsConCanales((p) => {
      if (p.url.includes("/4/broadcasts/")) return rechazo(400, "BadChannelId");
      if (p.metodo === "DELETE" && ++borrados === 1) return rechazo(503, "ServiceUnavailable");
      return null;
    });
    const r = await (await post(makeEnv(), "test-dev-secret")).json();
    expect(r).toMatchObject({ ok: false, enviar: { reason: "BadChannelId" }, borrar: { status: 204 }, quedan: 1 });
    expect(vivos.has(CANAL)).toBe(false);
  });

  it("si no se puede crear, lo dice y no sigue", async () => {
    const p = apns(() => rechazo(403, "InvalidProviderToken"));
    expect(await (await post(makeEnv(), "test-dev-secret")).json()).toMatchObject({ ok: false, crear: { status: 403, reason: "InvalidProviderToken" } });
    expect(p).toHaveLength(1);
  });
});
