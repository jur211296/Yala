/**
 * Una sola notificación por gasto cuando hubo Apple Pay y correo del banco (2.4, decisión 3B, YAL-649). Por gravedad si
 * se rompiera:
 *  - con Apple Pay y correo, sale UNA notificación del servidor, con los datos del correo, con el mismo identificador que
 *    la de respaldo del teléfono (para que la extensión la cancele o la reemplace) y antes de que la del teléfono salga;
 *  - si se tocó o guardó la tarjeta (`/usada` con el uuid del pago), no sale ninguna (decisión 4A);
 *  - con una sola fuente, o con el correo cuando la tarjeta ya se fue (decisión 5A), el servidor no manda nada nuevo;
 *  - sin importes, comercios ni tokens en los logs.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";
import type { DraftPayload } from "../../src/mail/store";

const SUB = "11111111-2222-3333-4444-555555555555";
const guard = { sub: SUB };

vi.mock("../../src/groups/routes", async (orig) => ({
  ...(await orig<typeof import("../../src/groups/routes")>()),
  requireUserAndAttest: async () => ({ sub: guard.sub, userJWT: "jwt-test" }),
}));

const { default: worker } = await import("../../src/index");
const tarjeta = await import("../../src/mail/liveactivityCorreo/tarjeta");
const notify = await import("../../src/mail/notify");
const { rememberMailPushToken } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const PAGO_UUID = "0a1b2c3d-0000-4000-8000-00000000abcd";
const REFERENCIA = `applepay:${PAGO_UUID}`;
const IDENTIFICADOR = `draft-applepay:${PAGO_UUID}`;
const MAIL_DRAFT = "5b1e7a6c-0000-4000-8000-000000000001";
const AVISO_TOKEN = "ef".repeat(32);
const MIN = 60 * 1000;
const PAGO = Date.parse("2026-12-21T15:00:00Z");
const VENCE = PAGO + 5 * MIN;

const CORREO: DraftPayload = {
  kind: "expense",
  amount: 25.9,
  currency: "PEN",
  merchant: "PRUEBA TIENDA 123",
  merchant_name: "PRUEBA Tienda",
  date: "2026-12-21",
  bank: "BCP",
  account_last4: "9523",
  suggested_account: "PRUEBA Cuenta",
  suggested_account_confidence: 0.9,
  suggested_subcategory: "PRUEBA Comida",
  suggested_subcategory_confidence: 0.8,
};

function makeKV() {
  const store = new Map<string, { value: string; metadata: unknown }>();
  return {
    get: async (k: string) => store.get(k)?.value ?? null,
    put: async (k: string, value: string, o?: { metadata?: unknown }) => void store.set(k, { value, metadata: o?.metadata }),
    delete: async (k: string) => void store.delete(k),
    list: async ({ prefix }: { prefix: string }) => ({
      keys: [...store.keys()].filter((k) => k.startsWith(prefix)).map((name) => ({ name, metadata: store.get(name)!.metadata })),
    }),
  };
}

function makeEnv(opts: { encendida?: boolean } = {}) {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", "0010_correo_tarjeta.sql"]);
  const env = {
    DB: db,
    KV: makeKV(),
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    LIVEACTIVITY_CORREO: opts.encendida === false ? "off" : "on",
  } as unknown as Env;
  return { env, sqlite };
}

type Sqlite = ReturnType<typeof makeEnv>["sqlite"];

/** El pago de Apple Pay como lo deja `/mail/applepay-pendiente` con su tarjeta abierta (`vence_en`). */
function pagoApplePay(sqlite: Sqlite, o: { confirmadoEn?: number | null; venceEn?: number | null } = {}) {
  const confirmado = o.confirmadoEn === undefined ? PAGO + MIN : o.confirmadoEn;
  const vence = o.venceEn === undefined ? VENCE : o.venceEn;
  sqlite
    .prepare(
      `INSERT INTO applepay_pendiente (user_id, id, amount, currency, merchant, last4, paid_at, utc_offset_min, created_at,
         expires_at, confirmado_en, vence_en) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    )
    .run(SUB, REFERENCIA, -25.9, "PEN", "PRUEBA TIENDA", "9523", PAGO, -300, PAGO, PAGO + 6 * 60 * MIN, confirmado, vence);
}

/** El borrador del correo, guardado en la cola cuando llegó (la misma hora con que se confirmó el pago). */
function correoEnLaCola(sqlite: Sqlite, creadoEn = PAGO + MIN, payload: DraftPayload = CORREO) {
  sqlite
    .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
    .run(MAIL_DRAFT, SUB, creadoEn, JSON.stringify(payload));
}

function apnsFalso() {
  const enviados: ApnsPushRequest[] = [];
  const send = vi.fn(async (_env: Env, req: ApnsPushRequest): Promise<ApnsPushResult> => {
    enviados.push(req);
    return { delivered: true, status: 200, host: "h", topic: "t" };
  });
  return { send, enviados };
}

async function usada(env: Env, draftId: string) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    "/mail/liveactivity/usada",
    { method: "POST", body: JSON.stringify({ draftId, resultado: "guardado" }) },
    env,
  );
  return (await res.json()) as { ok: boolean };
}

async function listo(o: Parameters<typeof makeEnv>[0] = {}) {
  const m = makeEnv(o);
  await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
  pagoApplePay(m.sqlite);
  correoEnLaCola(m.sqlite);
  return m;
}

let logs: string[] = [];
beforeEach(() => {
  guard.sub = SUB;
  logs = [];
  vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => {
    logs.push(a.map(String).join(" "));
  });
});
afterEach(() => {
  for (const l of logs) expect(l).not.toMatch(/25\.90?|PRUEBA|0a1b2c3d|(?:ef){5}/);
  vi.restoreAllMocks();
  vi.useRealTimers();
});

describe("Apple Pay y correo: una sola notificación, del servidor", () => {
  it("sale una vez, justo antes de que salga la del teléfono, con su mismo identificador y los datos del correo", async () => {
    const { env } = await listo();
    const a = apnsFalso();
    // Al llegar el correo todavía no toca.
    await tarjeta.cerrarTarjetasCorreoVencidas(env, PAGO + 2 * MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();

    const t = VENCE - tarjeta.AVISO_UNICO_ADELANTO_MS;
    expect((await tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send)).avisos).toBe(1);
    expect(a.enviados).toHaveLength(1);
    const req = a.enviados[0];
    expect(req).toMatchObject({ deviceToken: AVISO_TOKEN, pushType: "alert", collapseId: IDENTIFICADOR });
    expect(req.payload).toEqual(notify.bankMailPushPayload(MAIL_DRAFT, CORREO, { unico: { referencia: REFERENCIA } }));

    // Ni una segunda vez, ni al vencer, ni después.
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + 10 * MIN, a.send);
    expect(a.send).toHaveBeenCalledTimes(1);
  });

  it("el cuerpo: monto y nombre limpio del correo, la cuenta y la categoría debajo, sin «ya está unido» ni aprobar", () => {
    const p = notify.bankMailPushPayload(MAIL_DRAFT, CORREO, { unico: { referencia: REFERENCIA.toUpperCase() } }) as {
      aps: Record<string, unknown> & { alert: Record<string, unknown> };
      yala: Record<string, unknown>;
      deepLink: string;
    } & Record<string, unknown>;
    expect(p.aps.alert).toEqual({
      "title-loc-key": "notifications.bankMail.title",
      "loc-key": "notifications.bankMail.expense",
      "loc-args": ["S/ 25.90", "PRUEBA Tienda"],
      subtitle: "PRUEBA Cuenta · PRUEBA Comida",
    });
    expect(p.aps).toMatchObject({ sound: "default", "mutable-content": 1, "thread-id": "bank-mail" });
    // Sin la categoría que deja aprobar al mantenerla pulsada (1B) y sin `match` (la extensión la cambiaría a «unido»).
    expect(p.aps.category).toBeUndefined();
    expect(p.yala).toEqual({ kind: "bank-mail", mailDraftId: MAIL_DRAFT, reemplaza: IDENTIFICADOR });
    // La limpieza de la app la reconoce como la del pago, igual que la del teléfono.
    expect(p["yala.pendingId"]).toBe(REFERENCIA);
    expect(p.deepLink).toBe(`inbox/mail/${MAIL_DRAFT}`);
    expect(notify.avisoUnicoIdentificador(REFERENCIA.toUpperCase())).toBe(IDENTIFICADOR);
    expect(IDENTIFICADOR.length).toBeLessThanOrEqual(64);
  });

  it("sin cuenta ni categoría de fiar, sin subtítulo", () => {
    const flojo = { ...CORREO, suggested_account_confidence: 0.2, suggested_subcategory: null };
    const p = notify.bankMailPushPayload(MAIL_DRAFT, flojo, { unico: { referencia: REFERENCIA } }) as { aps: { alert: Record<string, unknown> } };
    expect(p.aps.alert.subtitle).toBeUndefined();
  });

  it("guardada o tocada (`/usada` con el uuid del pago): no sale ninguna", async () => {
    vi.useFakeTimers({ now: PAGO + 3 * MIN });
    const { env, sqlite } = await listo();
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, PAGO + 2 * MIN, a.send);
    expect(await usada(env, PAGO_UUID.toUpperCase())).toEqual({ ok: true });
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();
    expect(sqlite.prepare("SELECT aviso, usada_en FROM correo_tarjeta").get()).toEqual({ aviso: null, usada_en: PAGO + 3 * MIN });
  });

  it("si la app ya se llevó el correo de la cola, el servidor no manda nada (sale la del teléfono, como hoy) y no lo vuelve a mirar", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    pagoApplePay(sqlite);
    const a = apnsFalso();
    expect(await tarjeta.prepararAvisosUnicos(env, PAGO + 2 * MIN)).toBe(0);
    expect(sqlite.prepare("SELECT aviso, aviso_en FROM correo_tarjeta").get()).toEqual({ aviso: null, aviso_en: PAGO + 2 * MIN });
    correoEnLaCola(sqlite);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    expect(a.send).not.toHaveBeenCalled();
  });

  it("tocar la tarjeta completada abre la Bandeja y la app se lleva el correo: la única ya no sale", async () => {
    const { env, sqlite } = await listo();
    const a = apnsFalso();
    await tarjeta.prepararAvisosUnicos(env, PAGO + 2 * MIN);
    sqlite.prepare("DELETE FROM mail_drafts WHERE id = ?").run(MAIL_DRAFT);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE - tarjeta.AVISO_UNICO_ADELANTO_MS, a.send);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();
    expect(sqlite.prepare("SELECT aviso FROM correo_tarjeta").get()).toEqual({ aviso: null });
  });

  it("un correo que no casa con el pago no da su notificación", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    pagoApplePay(sqlite);
    correoEnLaCola(sqlite, PAGO + MIN, { ...CORREO, amount: 99 });
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    expect(a.send).not.toHaveBeenCalled();
  });

  it("con la bandera de la tarjeta del correo apagada, nada nuevo: sale la del teléfono", async () => {
    const { env, sqlite } = await listo({ encendida: false });
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    expect(a.send).not.toHaveBeenCalled();
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM correo_tarjeta").get()).toEqual({ n: 0 });
  });

  it("dos crons a la vez mandan una sola", async () => {
    const { env } = await listo();
    const a = apnsFalso();
    const t = VENCE - tarjeta.AVISO_UNICO_ADELANTO_MS;
    await Promise.all([tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send), tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send)]);
    expect(a.send).toHaveBeenCalledTimes(1);
  });
});

describe("con una sola fuente, o tarde, como hoy", () => {
  it("solo Apple Pay (ningún correo lo confirmó): el servidor no manda nada", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    pagoApplePay(sqlite, { confirmadoEn: null });
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();
  });

  it("el correo llegó cuando la tarjeta de Apple Pay ya se había ido (5A): nada, el gasto se completa en la Bandeja", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    pagoApplePay(sqlite, { confirmadoEn: VENCE + MIN });
    correoEnLaCola(sqlite, VENCE + MIN);
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + 2 * MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();
  });

  it("Apple Pay sin tarjeta (sin `vence_en`): su notificación ya salió en el acto, el servidor no manda otra", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    pagoApplePay(sqlite, { venceEn: null });
    correoEnLaCola(sqlite);
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE + MIN, a.send);
    expect(a.send).not.toHaveBeenCalled();
  });

  it("solo correo: su tarjeta avisa al vencer, no antes, con el aviso de siempre", async () => {
    const { env, sqlite } = makeEnv();
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    sqlite
      .prepare("INSERT INTO correo_tarjeta (user_id, draft_id, abierta_en, vence_en, aviso) VALUES (?, ?, ?, ?, ?)")
      .run(SUB, MAIL_DRAFT, PAGO, VENCE, JSON.stringify(CORREO));
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE - 30 * 1000, a.send);
    expect(a.send).not.toHaveBeenCalled();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, VENCE, a.send);
    expect(a.enviados).toHaveLength(1);
    expect(a.enviados[0].payload).toEqual(notify.bankMailPushPayload(MAIL_DRAFT, CORREO));
    expect(a.enviados[0].collapseId).toBe(await notify.bankMailCollapseId(CORREO));
  });

  it("sin la tabla de Apple Pay (migración sin aplicar) el cron sigue como hoy", async () => {
    const { db } = makeMailD1([], ["0010_correo_tarjeta.sql"]);
    const env = { ...makeEnv().env, DB: db } as Env;
    expect(await tarjeta.prepararAvisosUnicos(env, VENCE)).toBe(0);
  });
});

describe("la fila de la notificación única", () => {
  it("es el uuid del pago en minúsculas, el que la app manda a `/usada`", () => {
    expect(tarjeta.filaAvisoUnico(REFERENCIA.toUpperCase())).toBe(PAGO_UUID);
    expect(tarjeta.filaAvisoUnico("otra:" + PAGO_UUID)).toBeNull();
    expect(tarjeta.filaAvisoUnico("applepay:no-es-uuid")).toBeNull();
  });
});
