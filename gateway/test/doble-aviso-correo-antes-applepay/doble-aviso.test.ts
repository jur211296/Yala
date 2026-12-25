/**
 * El correo del banco llega ANTES que el registro de Apple Pay del mismo pago (YAL-661; caso real del 24-dic-2026: sonaron
 * dos avisos seguidos). El servidor ya retiraba la tarjeta de Apple Pay (YAL-648); lo que fija aquí, por gravedad:
 *  - el aviso del correo SALE, una vez y a su hora, aunque la app ya se haya llevado el borrador de la cola;
 *  - sale con el identificador de la notificación de respaldo de Apple Pay, para que quede una sola en el teléfono;
 *  - la ruta le dice al teléfono `retirada_por_correo: true`, también si repite el registro al rotar el token;
 *  - con duda, sin pareja o si el push no salió, nada cambia; el orden normal (Apple Pay primero) tampoco.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";

const SUB = "11111111-2222-3333-4444-555555555555";
const JWT_SUB = "jwt-de-la-cuenta";

vi.mock("../../src/sync/userauth", async (orig) => {
  const actual = await orig<typeof import("../../src/sync/userauth")>();
  return { ...actual, verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === JWT_SUB ? { sub: SUB, token } : null)) };
});

// APNs de mentira para todo el módulo: la ruta usa el `sendPush` real por defecto.
const apns = vi.hoisted(() => ({
  enviados: [] as ApnsPushRequest[],
  respuesta: { delivered: true, status: 200, host: "h", topic: "t" } as ApnsPushResult,
}));
vi.mock("../../src/push/apns", async (orig) => {
  const actual = await orig<typeof import("../../src/push/apns")>();
  return {
    ...actual,
    sendPush: vi.fn(async (_env: Env, req: ApnsPushRequest) => {
      apns.enviados.push(req);
      return apns.respuesta;
    }),
  };
});

const { default: worker } = await import("../../src/index");
const { abrirTarjetaCorreo, AVISO_UNICO_ADELANTO_MS, cerrarTarjetasCorreoVencidas } = await import(
  "../../src/mail/liveactivityCorreo/tarjeta"
);
const { parseApplePayPendiente, registrarPagoApplePay } = await import("../../src/mail/applepay-pendiente");
const { guardarTokenInicio } = await import("../../src/mail/liveactivityCorreo/guardado");
const { parsePlantilla } = await import("../../src/mail/liveactivityCorreo/contrato");
const { rememberMailPushToken } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const TOKEN_APPLEPAY = "ab".repeat(32);
const TOKEN_INICIO = "cd".repeat(32);
const VIDA = 5 * 60 * 1000;
const PAGADO = Date.now() - 30_000;
const CORREO_LLEGA = PAGADO + 10_000;

const PLANTILLA = parsePlantilla({
  cabecera: "PRUEBA Gasto del banco",
  titulo: "PRUEBA Gasto por aprobar",
  guardar: "PRUEBA Guardar",
  guardarAccesible: "PRUEBA Guardar el gasto",
  editar: "PRUEBA Editar",
  editarAccesible: "PRUEBA Editar el gasto",
  aprobarEnYala: "PRUEBA Aprobar en Yala",
  elegirEnYala: "PRUEBA Elige en Yala",
  resumenAccesible: "PRUEBA Gasto de {monto} en {comercio}",
  avisoTitulo: "PRUEBA Nuevo gasto",
  avisoCuerpo: "PRUEBA {monto} en {comercio}",
  mascota: true,
  monedaPrincipal: "PEN",
  localeNumeros: "es-PE",
})!;

const ESTADO = { cabecera: "PRUEBA Yala · Apple Pay", icono: "applelogo", titulo: "PRUEBA Gasto", cifra: "S/ 55.00", botones: [] };

const ID_PAGO = "applepay:5b1e7a6c-0000-4000-8000-000000000661";
const pagoConTarjeta = (cambios: Record<string, unknown> = {}) => ({
  id: ID_PAGO,
  amount: -55,
  currency: "PEN",
  merchant: "Granja Azul S.a. Sc",
  last4: null,
  paid_at: PAGADO,
  utc_offset_min: -300,
  activity_push_token: TOKEN_APPLEPAY,
  activity_push_sandbox: false,
  estado_confirmado: ESTADO,
  estado_vencido: ESTADO,
  vence_en: PAGADO + VIDA,
  ...cambios,
});

const movimiento = (cambios: Record<string, unknown> = {}) => ({
  kind: "expense" as const,
  amount: 55,
  currency: "PEN",
  merchant: "GRANJA AZUL S.A. SC",
  merchant_name: "Granja Azul",
  date: null,
  bank: "BCP",
  account_last4: "9523",
  account_kind: "credit_card" as const,
  suggested_subcategory: null,
  suggested_subcategory_confidence: 0,
  suggested_account: null,
  suggested_account_confidence: 0,
  ...cambios,
});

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

function montar(opts: { correo?: boolean; push?: boolean } = {}) {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", "0010_correo_tarjeta.sql"]);
  const limiter = {
    idFromName: (name: string) => name,
    get: () => ({ fetch: async () => Response.json({ allowed: true, reason: null }) }),
  };
  const env = {
    DB: db,
    KV: makeKV(),
    ENFORCE: "enforce",
    ENVIRONMENT: "production",
    SUPABASE_URL: "https://doble-aviso.local",
    JWT_SIGNING_SECRET: "secreto-de-prueba-doble-aviso",
    RATE_LIMITER: limiter,
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala",
    LIVEACTIVITY_CORREO: opts.correo === false ? "off" : "on",
    LIVEACTIVITY_PUSH: opts.push ? "on" : "off",
  } as unknown as Env;
  return { env, sqlite };
}

type Montaje = ReturnType<typeof montar>;

/** El correo abre su tarjeta (con el push de inicio que sale bien) y se borra lo que mandó, para mirar solo lo de después. */
async function abrirCorreo(m: Montaje, draftId: string, cambios: Record<string, unknown> = {}, cuando = CORREO_LLEGA) {
  await guardarTokenInicio(m.env, SUB, TOKEN_INICIO, false, PLANTILLA, PAGADO - 60_000);
  const ok = await abrirTarjetaCorreo(m.env, SUB, draftId, movimiento(cambios), cuando, async () => ({
    delivered: true,
    status: 200,
    host: "h",
    topic: "t",
  }));
  expect(ok).toBe(true);
}

const filaCorreo = (m: Montaje, draftId = "borrador-1") =>
  m.sqlite.prepare("SELECT abierta_en, vence_en, aviso, cerrada_en, aviso_en, usada_en FROM correo_tarjeta WHERE draft_id = ?").get(draftId) as {
    abierta_en: number;
    vence_en: number;
    aviso: string | null;
    cerrada_en: number | null;
    aviso_en: number | null;
    usada_en: number | null;
  };
const filaPago = (m: Montaje, id = ID_PAGO) =>
  m.sqlite.prepare("SELECT activity_push_token, confirmado_en, cerrado_en FROM applepay_pendiente WHERE id = ?").get(id) as {
    activity_push_token: string | null;
    confirmado_en: number | null;
    cerrado_en: number | null;
  };

async function post(env: Env, body: unknown) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    "/mail/applepay-pendiente",
    { method: "POST", body: JSON.stringify(body), headers: { Authorization: `Bearer ${JWT_SUB}` } },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

let logs: string[] = [];
beforeEach(() => {
  apns.enviados.length = 0;
  apns.respuesta = { delivered: true, status: 200, host: "h", topic: "t" };
  logs = [];
  vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => {
    logs.push(a.map(String).join(" "));
  });
});
afterEach(() => {
  vi.restoreAllMocks();
});

const TOKEN_AVISO = "ef".repeat(32);
const TOKEN_ROTADO = "12".repeat(32);
const RESPALDO = `draft-${ID_PAGO}`;
const VENCE_CORREO = CORREO_LLEGA + VIDA;
const avisoDe = (m: Montaje, draftId = "borrador-1") => JSON.parse(filaCorreo(m, draftId).aviso!) as Record<string, unknown>;

/** Corre el cron a esa hora con el aviso de verdad y devuelve las notificaciones que salieron (sin los `end`). */
async function cron(m: Montaje, ahora: number) {
  await rememberMailPushToken(m.env, SUB, TOKEN_AVISO, "ios");
  const enviados: ApnsPushRequest[] = [];
  const resumen = await cerrarTarjetasCorreoVencidas(m.env, ahora, async (_e, req) => {
    enviados.push(req);
    return { delivered: true, status: 200, host: "h", topic: "t" };
  });
  return { resumen, avisos: enviados.filter((r) => r.pushType !== "liveactivity") };
}
const yala = (r: ApnsPushRequest) => (r.payload as { yala: Record<string, unknown> }).yala;

describe("correo antes que Apple Pay: un solo aviso", () => {
  it("la tarjeta del correo queda apuntada como la única de ese pago, con sus datos y su hora", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const { aviso: avisoAntes, ...restoAntes } = filaCorreo(m);
    const r = await post(m.env, pagoConTarjeta());
    expect(r.json).toEqual({ registered: true, expired: false, cierre_por_push: false, retirada_por_correo: true });
    const { aviso, ...resto } = filaCorreo(m);
    expect(resto).toEqual(restoAntes);
    expect(JSON.parse(aviso!)).toEqual({
      ...JSON.parse(avisoAntes!),
      aviso_unico: { referencia: ID_PAGO, mail_draft_id: "borrador-1" },
    });
    expect(filaPago(m).confirmado_en).toBeNull();
  });

  it("el cron no lo adelanta, y a su hora manda UNO con el identificador del respaldo y los datos del correo", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await post(m.env, pagoConTarjeta());

    // La fila propia de la notificación única sale antes de vencer; la tarjeta del correo, no.
    const temprano = await cron(m, VENCE_CORREO - AVISO_UNICO_ADELANTO_MS / 2);
    expect(temprano.avisos).toHaveLength(0);
    expect(filaCorreo(m).cerrada_en).toBeNull();

    // Sin borrador en `mail_drafts`: la app ya se lo llevó. El aviso sale igual, o el gasto dependería del respaldo.
    const { avisos, resumen } = await cron(m, VENCE_CORREO + 1_000);
    expect(avisos).toHaveLength(1);
    expect(resumen.avisos).toBe(1);
    expect(avisos[0].collapseId).toBe(RESPALDO);
    expect(yala(avisos[0])).toMatchObject({ mailDraftId: "borrador-1", reemplaza: RESPALDO });
    expect(JSON.stringify(avisos[0].payload)).toContain("Granja Azul");
    // Va con sonido: la extensión lo deja sonar si el respaldo del teléfono sigue pendiente.
    expect((avisos[0].payload as { aps: Record<string, unknown> }).aps.sound).toBe("default");
    expect((await cron(m, VENCE_CORREO + 61_000)).avisos).toHaveLength(0);
  });

  it("si la tarjeta del correo se usa, no sale ningún aviso", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await post(m.env, pagoConTarjeta());
    m.sqlite.prepare("UPDATE correo_tarjeta SET usada_en = ?, aviso = NULL").run(Date.now());
    expect((await cron(m, VENCE_CORREO + 1_000)).avisos).toHaveLength(0);
  });

  it("al rotar el token, la ruta lo repite sin mandar otro cierre ni tocar el aviso", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await post(m.env, pagoConTarjeta());
    const antes = filaCorreo(m);
    const r = await post(m.env, pagoConTarjeta({ activity_push_token: TOKEN_ROTADO }));
    expect(r.json).toEqual({ registered: true, expired: false, cierre_por_push: false, retirada_por_correo: true });
    expect(apns.enviados).toHaveLength(1);
    expect(filaCorreo(m)).toEqual(antes);
  });

  it("con el token ya muerto, también: no queda tarjeta de Apple Pay y el aviso es el del correo", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    apns.respuesta = { delivered: false, status: 410, body: JSON.stringify({ reason: "Unregistered" }), host: "h", topic: "t" };
    expect((await post(m.env, pagoConTarjeta())).json.retirada_por_correo).toBe(true);
    expect(avisoDe(m).aviso_unico).toEqual({ referencia: ID_PAGO, mail_draft_id: "borrador-1" });
  });

  it("no pisa un `aviso_unico` que ya estaba", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const puesto = { ...avisoDe(m), aviso_unico: { referencia: "applepay:otro", mail_draft_id: "borrador-1" } };
    m.sqlite.prepare("UPDATE correo_tarjeta SET aviso = ?").run(JSON.stringify(puesto));
    await post(m.env, pagoConTarjeta());
    expect(avisoDe(m)).toEqual(puesto);
  });
});

describe("sin retirada, todo como antes", () => {
  const sinCambios = async (m: Montaje, pago = pagoConTarjeta()) => {
    const antes = m.sqlite.prepare("SELECT * FROM correo_tarjeta ORDER BY draft_id").all();
    const r = await post(m.env, pago);
    expect(r.json).not.toHaveProperty("retirada_por_correo");
    expect(m.sqlite.prepare("SELECT * FROM correo_tarjeta ORDER BY draft_id").all()).toEqual(antes);
  };

  it("con duda entre dos correos", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await abrirCorreo(m, "borrador-2", {}, CORREO_LLEGA + 1_000);
    await sinCambios(m);
  });

  it("con otro pago que también casa", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const otro = { ...pagoConTarjeta(), id: "applepay:otro", paid_at: PAGADO - 1_000 };
    await registrarPagoApplePay(m.env, SUB, parseApplePayPendiente(otro)!, Date.now());
    await sinCambios(m);
  });

  it("sin pareja", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1", { amount: 56 });
    await sinCambios(m);
  });

  it("si el push de retirada no salió", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    apns.respuesta = { delivered: false, status: 503, host: "h", topic: "t" };
    await sinCambios(m);
  });

  it("un pago que cerró el cron de los 5 minutos no cuenta como retirado por el correo", async () => {
    const m = montar();
    await registrarPagoApplePay(m.env, SUB, parseApplePayPendiente(pagoConTarjeta())!, Date.now());
    m.sqlite.prepare("UPDATE applepay_pendiente SET cerrado_en = ?").run(Date.now());
    await sinCambios(m);
  });

  it("en el orden normal, la notificación única sigue saliendo antes de vencer y la ruta no dice nada nuevo", async () => {
    const m = montar();
    const uuid = ID_PAGO.slice("applepay:".length);
    await registrarPagoApplePay(m.env, SUB, parseApplePayPendiente(pagoConTarjeta())!, Date.now());
    m.sqlite.prepare("UPDATE applepay_pendiente SET confirmado_en = ?").run(PAGADO + 5_000);
    m.sqlite
      .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
      .run("borrador-1", SUB, PAGADO + 5_000, JSON.stringify(movimiento()));
    const { avisos } = await cron(m, PAGADO + VIDA - AVISO_UNICO_ADELANTO_MS / 2);
    expect(avisos).toHaveLength(1);
    expect(avisos[0].collapseId).toBe(RESPALDO);
    expect(m.sqlite.prepare("SELECT draft_id FROM correo_tarjeta").all()).toEqual([{ draft_id: uuid }]);
    expect((await post(m.env, pagoConTarjeta())).json).not.toHaveProperty("retirada_por_correo");
  });
});
