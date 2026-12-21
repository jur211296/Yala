/**
 * El permiso de inicio de la tarjeta del correo y el registro de Apple Pay aceptan solo la sesión (decisión 6C de
 * Jürgen, 21-dic-2026, YAL-644). Con el iPhone bloqueado Yala no lee su llave de App Attest, y bajo `ENFORCE = enforce`
 * el registro de Apple Pay no llegaba: el correo del banco del mismo pago abría otra tarjeta. Por gravedad si se rompiera:
 *  - con sesión y sin App Attest, bajo `enforce`, cada ruta guarda lo suyo y cuenta en el cubo de la cuenta;
 *  - un sello de App Attest, válido o no, no cambia nada;
 *  - sin sesión válida, 401 con el código de siempre, y no se guarda nada;
 *  - el `user_id` sale del JWT: lo registrado queda en la cuenta de la sesión, nunca en la del cuerpo;
 *  - pasado el límite por cuenta (cubo `sub:<user_id>`), 429 y no se guarda nada;
 *  - `usada` sigue exigiendo App Attest.
 * Aquí la guard es la REAL: solo se finge la verificación del JWT de Supabase (evita el JWKS remoto).
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTRO = "99999999-2222-3333-4444-555555555555";
const JWT_SUB = "jwt-de-la-cuenta";
const JWT_OTRO = "jwt-de-otra-cuenta";

vi.mock("../../src/sync/userauth", async (orig) => {
  const actual = await orig<typeof import("../../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) =>
      token === JWT_SUB ? { sub: SUB, token } : token === JWT_OTRO ? { sub: OTRO, token } : null,
    ),
  };
});

const { default: worker } = await import("../../src/index");
const guardado = await import("../../src/mail/liveactivityCorreo/guardado");
const { issueSessionToken } = await import("../../src/attest/session");
const { makeMailD1 } = await import("../mail.fakeD1");

const INICIO = "aa".repeat(40);
const PLANTILLA = {
  cabecera: "Yala · Correo del banco",
  titulo: "Registramos tu gasto",
  guardar: "Guardar",
  guardarAccesible: "Guardar el gasto",
  editar: "Editar",
  editarAccesible: "Editar, abre el gasto en la Bandeja",
  aprobarEnYala: "Aprobar en Yala",
  elegirEnYala: "Elige en Yala",
  resumenAccesible: "Registramos tu gasto de {monto} en {comercio}",
  avisoTitulo: "Nuevo gasto",
  avisoCuerpo: "{monto} en {comercio}",
  mascota: true,
};

function makeKV() {
  const store = new Map<string, { value: string; metadata: unknown }>();
  return {
    get: async (k: string) => store.get(k)?.value ?? null,
    put: async (k: string, value: string, o?: { metadata?: unknown }) => void store.set(k, { value, metadata: o?.metadata }),
    delete: async (k: string) => void store.delete(k),
    list: async ({ prefix, limit }: { prefix: string; limit?: number }) => ({
      keys: [...store.keys()]
        .filter((k) => k.startsWith(prefix))
        .sort()
        .slice(0, limit ?? 1000)
        .map((name) => ({ name, metadata: store.get(name)!.metadata })),
    }),
  };
}

/** Durable Object de mentira: apunta qué cubo se consultó y deja pasar mientras el cubo no esté agotado. */
function fakeLimiter(agotados: Set<string> = new Set()) {
  const cubos: string[] = [];
  const ns = {
    idFromName: (name: string) => name,
    get: (bucket: string) => ({
      fetch: async () => {
        cubos.push(bucket);
        return agotados.has(bucket) ? Response.json({ allowed: false, reason: "burst" }) : Response.json({ allowed: true, reason: null });
      },
    }),
  };
  return { ns, cubos };
}

function montar(opts: { agotados?: Set<string> } = {}) {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", "0010_correo_tarjeta.sql"]);
  const limiter = fakeLimiter(opts.agotados);
  const env = {
    DB: db,
    KV: makeKV(),
    ENFORCE: "enforce",
    ENVIRONMENT: "production",
    SUPABASE_URL: "https://solo-sesion.local",
    JWT_SIGNING_SECRET: "secreto-de-prueba-solo-sesion",
    RATE_LIMITER: limiter.ns,
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala",
    LIVEACTIVITY_CORREO: "on",
  } as unknown as Env;
  return { env, sqlite, cubos: limiter.cubos };
}

type Montaje = ReturnType<typeof montar>;

const pagos = (sqlite: Montaje["sqlite"]) =>
  sqlite.prepare("SELECT user_id, id FROM applepay_pendiente").all() as { user_id: string; id: string }[];
const inicios = async (env: Env, userId = SUB) => (await guardado.listarTokensInicio(env, userId)).length;

async function post(env: Env, ruta: string, body: unknown, headers: Record<string, string> = {}) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    ruta,
    { method: "POST", body: JSON.stringify(body), headers },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

const INICIO_TOKEN = "/mail/liveactivity/inicio-token";
const APPLEPAY = "/mail/applepay-pendiente";
const CUERPO_INICIO = { token: INICIO, sandbox: false, plantilla: PLANTILLA };
const ID_PAGO = "applepay:5b1e7a6c-0000-4000-8000-000000000001";
const pago = () => ({
  id: ID_PAGO,
  amount: -25.9,
  currency: "PEN",
  merchant: "PRUEBA Tienda",
  last4: null,
  paid_at: Date.now(),
  utc_offset_min: -300,
});
const sesion = (jwt = JWT_SUB) => ({ Authorization: `Bearer ${jwt}` });

afterEach(() => {
  vi.restoreAllMocks();
});

describe("inicio-token con solo la sesión", () => {
  it("bajo enforce, con sesión y sin App Attest, guarda el token y cuenta en el cubo de la cuenta", async () => {
    const { env, cubos } = montar();
    expect(await post(env, INICIO_TOKEN, CUERPO_INICIO, sesion())).toEqual({ status: 200, json: { ok: true, encendido: true } });
    expect(await inicios(env)).toBe(1);
    expect(cubos).toEqual([`sub:${SUB}`]);
  });

  it("un sello de App Attest no cambia nada, sea válido o no", async () => {
    const valido = montar();
    const { token } = await issueSessionToken(valido.env, { keyId: "llave-del-telefono", tier: "free" });
    const conSello = await post(valido.env, INICIO_TOKEN, CUERPO_INICIO, { ...sesion(), "X-Yala-Attest-Session": token });
    expect(conSello.status).toBe(200);
    expect(valido.cubos).toEqual([`sub:${SUB}`]);

    const roto = montar();
    const conSelloRoto = await post(roto.env, INICIO_TOKEN, CUERPO_INICIO, { ...sesion(), "X-Yala-Attest-Session": "no-es-un-token" });
    expect(conSelloRoto.status).toBe(200);
    expect(await inicios(roto.env)).toBe(1);
  });

  it("sin sesión, 401: falta el JWT o no verifica, cada uno con su código", async () => {
    const { env, cubos } = montar();
    const sinJwt = await post(env, INICIO_TOKEN, CUERPO_INICIO);
    expect(sinJwt.status).toBe(401);
    expect((sinJwt.json.error as { type: string }).type).toBe("yala_attest_required");
    const jwtMalo = await post(env, INICIO_TOKEN, CUERPO_INICIO, sesion("jwt-caducado"));
    expect(jwtMalo.status).toBe(401);
    expect((jwtMalo.json.error as { type: string }).type).toBe("yala_attest_invalid");
    expect(await inicios(env)).toBe(0);
    expect(cubos).toEqual([]);
  });

  it("el token queda en la cuenta de la sesión, aunque el cuerpo traiga otra", async () => {
    const { env } = montar();
    expect((await post(env, INICIO_TOKEN, { ...CUERPO_INICIO, user_id: SUB }, sesion(JWT_OTRO))).status).toBe(200);
    expect(await inicios(env, OTRO)).toBe(1);
    expect(await inicios(env, SUB)).toBe(0);
  });

  it("pasado el límite de la cuenta, 429 y no se guarda nada", async () => {
    const { env } = montar({ agotados: new Set([`sub:${SUB}`]) });
    const r = await post(env, INICIO_TOKEN, CUERPO_INICIO, sesion());
    expect(r.status).toBe(429);
    expect((r.json.error as { type: string }).type).toBe("yala_quota_burst");
    expect(await inicios(env)).toBe(0);
  });
});

describe("applepay-pendiente con solo la sesión", () => {
  it("bajo enforce, con sesión y sin App Attest, registra el pago y cuenta en el cubo de la cuenta", async () => {
    const { env, sqlite, cubos } = montar();
    expect(await post(env, APPLEPAY, pago(), sesion())).toEqual({ status: 200, json: { registered: true, expired: false } });
    expect(pagos(sqlite)).toEqual([{ user_id: SUB, id: ID_PAGO }]);
    expect(cubos).toEqual([`sub:${SUB}`]);
  });

  it("un sello de App Attest no cambia nada, sea válido o no", async () => {
    const valido = montar();
    const { token } = await issueSessionToken(valido.env, { keyId: "llave-del-telefono", tier: "free" });
    const conSello = await post(valido.env, APPLEPAY, pago(), { ...sesion(), "X-Yala-Attest-Session": token });
    expect(conSello.status).toBe(200);
    expect(valido.cubos).toEqual([`sub:${SUB}`]);

    const roto = montar();
    const conSelloRoto = await post(roto.env, APPLEPAY, pago(), { ...sesion(), "X-Yala-Attest-Session": "no-es-un-token" });
    expect(conSelloRoto.status).toBe(200);
    expect(pagos(roto.sqlite)).toHaveLength(1);
  });

  it("sin sesión, 401: falta el JWT o no verifica, cada uno con su código", async () => {
    const { env, sqlite, cubos } = montar();
    const sinJwt = await post(env, APPLEPAY, pago());
    expect(sinJwt.status).toBe(401);
    expect((sinJwt.json.error as { type: string }).type).toBe("yala_attest_required");
    const jwtMalo = await post(env, APPLEPAY, pago(), sesion("jwt-caducado"));
    expect(jwtMalo.status).toBe(401);
    expect((jwtMalo.json.error as { type: string }).type).toBe("yala_attest_invalid");
    expect(pagos(sqlite)).toEqual([]);
    expect(cubos).toEqual([]);
  });

  it("el pago queda en la cuenta de la sesión, aunque el cuerpo traiga otra", async () => {
    const { env, sqlite } = montar();
    expect((await post(env, APPLEPAY, { ...pago(), user_id: SUB }, sesion(JWT_OTRO))).status).toBe(200);
    expect(pagos(sqlite)).toEqual([{ user_id: OTRO, id: ID_PAGO }]);
  });

  it("pasado el límite de la cuenta, 429 y no se registra nada", async () => {
    const { env, sqlite } = montar({ agotados: new Set([`sub:${SUB}`]) });
    const r = await post(env, APPLEPAY, pago(), sesion());
    expect(r.status).toBe(429);
    expect((r.json.error as { type: string }).type).toBe("yala_quota_burst");
    expect(pagos(sqlite)).toEqual([]);
  });
});

describe("usada no cambia", () => {
  it("con sesión y sin sello, 401 yala_attest_required bajo enforce, sin tocar el cubo", async () => {
    const { env, cubos } = montar();
    const cuerpo = { draftId: "5b1e7a6c-0000-4000-8000-000000000001", resultado: "guardado" };
    const r = await post(env, "/mail/liveactivity/usada", cuerpo, sesion());
    expect(r.status).toBe(401);
    expect((r.json.error as { type: string }).type).toBe("yala_attest_required");
    expect(cubos).toEqual([]);
  });
});
