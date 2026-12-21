/**
 * El permiso de cierre de la tarjeta del correo acepta solo la sesión (decisión 6C de Jürgen, 21-dic-2026, YAL-643).
 * Con el iPhone bloqueado Yala no lee su llave de App Attest, y en producción (`ENFORCE = enforce`) 0 de 12 tarjetas
 * recibían su permiso. Por gravedad si se rompiera:
 *  - con sesión y sin App Attest, bajo `enforce`, el permiso se registra (el caso de producción);
 *  - sin sesión válida, 401 con el código de siempre; el `user_id` sale del JWT y una cuenta no toca la tarjeta de otra;
 *  - pasado el límite por cuenta (cubo `sub:<user_id>`), 429;
 *  - un sello de App Attest, válido o no, no cambia nada;
 *  - las otras dos rutas de la tarjeta siguen exigiendo App Attest.
 * Aquí la guard es la REAL: solo se finge la verificación del JWT de Supabase (evita el JWKS remoto).
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushResult } from "../../src/push/apns";
import type { DraftPayload } from "../../src/mail/store";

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
const tarjeta = await import("../../src/mail/liveactivityCorreo/tarjeta");
const { issueSessionToken } = await import("../../src/attest/session");
const { makeMailD1 } = await import("../mail.fakeD1");

const DRAFT_ID = "5b1e7a6c-0000-4000-8000-000000000001";
const AHORA = Date.parse("2026-12-17T20:00:00Z");
const INICIO = "aa".repeat(40);
const ACTIVIDAD = "cd".repeat(40);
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
const GASTO: DraftPayload = {
  kind: "expense",
  amount: 25.9,
  currency: "PEN",
  merchant: "PRUEBA TIENDA 123",
  merchant_name: "PRUEBA Tienda",
  date: "2026-12-17",
  bank: "BCP",
  account_last4: "9523",
  suggested_account: "PRUEBA Cuenta",
  suggested_account_confidence: 0.9,
  suggested_subcategory: "PRUEBA Comida",
  suggested_subcategory_confidence: 0.5,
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

async function montar(opts: { agotados?: Set<string> } = {}) {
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
  await guardado.guardarTokenInicio(env, SUB, INICIO, false, PLANTILLA, AHORA);
  const apnsOk = vi.fn(async (): Promise<ApnsPushResult> => ({ delivered: true, status: 200, host: "h", topic: "t" }));
  expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, apnsOk)).toBe(true);
  return { env, sqlite, cubos: limiter.cubos };
}

const tokensActividad = (sqlite: Awaited<ReturnType<typeof montar>>["sqlite"]) =>
  sqlite.prepare("SELECT user_id, token FROM correo_tarjeta_actividad").all() as { user_id: string; token: string }[];

async function post(env: Env, ruta: string, body: unknown, headers: Record<string, string> = {}) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    `/mail/liveactivity/${ruta}`,
    { method: "POST", body: JSON.stringify(body), headers },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

const PERMISO = { draftId: DRAFT_ID, token: ACTIVIDAD, sandbox: false };
const sesion = (jwt = JWT_SUB) => ({ Authorization: `Bearer ${jwt}` });

afterEach(() => {
  vi.restoreAllMocks();
});

describe("actividad-token con solo la sesión", () => {
  it("bajo enforce, con sesión y sin App Attest, registra el permiso de cierre y cuenta en el cubo de la cuenta", async () => {
    const { env, sqlite, cubos } = await montar();
    expect(await post(env, "actividad-token", PERMISO, sesion())).toEqual({ status: 200, json: { ok: true } });
    expect(tokensActividad(sqlite)).toEqual([{ user_id: SUB, token: ACTIVIDAD }]);
    expect(cubos).toEqual([`sub:${SUB}`]);
  });

  it("un sello de App Attest no cambia nada, sea válido o no", async () => {
    const valido = await montar();
    const { token } = await issueSessionToken(valido.env, { keyId: "llave-del-telefono", tier: "free" });
    const conSello = await post(valido.env, "actividad-token", PERMISO, { ...sesion(), "X-Yala-Attest-Session": token });
    expect(conSello).toEqual({ status: 200, json: { ok: true } });
    expect(valido.cubos).toEqual([`sub:${SUB}`]);

    const roto = await montar();
    const conSelloRoto = await post(roto.env, "actividad-token", PERMISO, { ...sesion(), "X-Yala-Attest-Session": "no-es-un-token" });
    expect(conSelloRoto).toEqual({ status: 200, json: { ok: true } });
    expect(tokensActividad(roto.sqlite)).toHaveLength(1);
  });

  it("sin sesión, 401: falta el JWT o no verifica, cada uno con su código", async () => {
    const { env, sqlite, cubos } = await montar();
    const sinJwt = await post(env, "actividad-token", PERMISO);
    expect(sinJwt.status).toBe(401);
    expect((sinJwt.json.error as { type: string }).type).toBe("yala_attest_required");
    const jwtMalo = await post(env, "actividad-token", PERMISO, sesion("jwt-caducado"));
    expect(jwtMalo.status).toBe(401);
    expect((jwtMalo.json.error as { type: string }).type).toBe("yala_attest_invalid");
    expect(tokensActividad(sqlite)).toEqual([]);
    expect(cubos).toEqual([]);
  });

  it("la sesión de otra cuenta no encuentra la tarjeta", async () => {
    const { env, sqlite, cubos } = await montar();
    expect(await post(env, "actividad-token", PERMISO, sesion(JWT_OTRO))).toEqual({ status: 200, json: { ok: false } });
    expect(tokensActividad(sqlite)).toEqual([]);
    expect(cubos).toEqual([`sub:${OTRO}`]);
  });

  it("pasado el límite de la cuenta, 429 y no se registra nada", async () => {
    const { env, sqlite } = await montar({ agotados: new Set([`sub:${SUB}`]) });
    const r = await post(env, "actividad-token", PERMISO, sesion());
    expect(r.status).toBe(429);
    expect((r.json.error as { type: string }).type).toBe("yala_quota_burst");
    expect(tokensActividad(sqlite)).toEqual([]);
  });
});

describe("las otras dos rutas de la tarjeta siguen exigiendo App Attest", () => {
  it("inicio-token y usada, con sesión y sin sello, 401 yala_attest_required bajo enforce", async () => {
    const { env } = await montar();
    const inicio = await post(env, "inicio-token", { token: INICIO, sandbox: false, plantilla: PLANTILLA }, sesion());
    const usada = await post(env, "usada", { draftId: DRAFT_ID, resultado: "guardado" }, sesion());
    for (const r of [inicio, usada]) {
      expect(r.status).toBe(401);
      expect((r.json.error as { type: string }).type).toBe("yala_attest_required");
    }
  });
});
