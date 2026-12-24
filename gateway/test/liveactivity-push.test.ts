/**
 * Live Activity de Apple Pay por push (2.4, pieza 2b). Lo que fija, por gravedad si se rompiera:
 *  - con la bandera apagada nada cambia: la ruta contesta `cierre_por_push: false`, el correo no manda push y el cron no
 *    toca D1 (la app retira la tarjeta sola, como antes de esta pieza);
 *  - el correo del mismo pago cambia la MISMA tarjeta a «confirmado» con un `end` y retiro a 2 min, sin notificación;
 *  - el cron cierra las vencidas con `estado_vencido` y retiro en el acto, una sola vez, y reintenta lo pasajero;
 *  - un token que APNs da por muerto se borra; el token que llega tarde o rota reemplaza al anterior;
 *  - las cabeceras y el cuerpo exactos que pide Apple; nada de importes, comercios ni tokens en los logs.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { Hono } from "hono";
import type { Env } from "../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../src/push/apns";

const SUB = "11111111-2222-3333-4444-555555555555";
const guard = { sub: SUB };

vi.mock("../src/groups/routes", async (orig) => ({
  ...(await orig<typeof import("../src/groups/routes")>()),
  requireUserAndAttest: async () => ({ sub: guard.sub, userJWT: "jwt-test" }),
}));
// `applepay-pendiente` va solo con la sesión (YAL-644); su guard real se prueba en test/liveactivity-inicio-applepay-solo-sesion/.
vi.mock("../src/sync/account", async (orig) => ({
  ...(await orig<typeof import("../src/sync/account")>()),
  requireUser: async () => ({ sub: guard.sub, userJWT: "jwt-test" }),
}));

const apns = await import("../src/push/apns");
const la = await import("../src/mail/liveactivity");
const { handleApplePayPendiente, parseApplePayPendiente, registrarPagoApplePay } = await import("../src/mail/applepay-pendiente");
const { processIncomingMail } = await import("../src/mail/email");
const { getOrCreateAddress } = await import("../src/mail/store");
const { makeMailD1 } = await import("./mail.fakeD1");

const TOKEN = "ab".repeat(32);
const PAGADO = Date.parse("2026-12-12T13:05:00Z");
const VENCE = PAGADO + 5 * 60 * 1000;
const CONFIRMADO = { titulo: "El banco lo confirmó", cifra: "S/ 954.00", botones: [] };
const VENCIDO = { titulo: "Pago con Apple Pay", cifra: "S/ 954.00", botones: [] };
const BODY = {
  id: "applepay:5b1e7a6c-0000-4000-8000-000000000001",
  amount: -954,
  currency: "PEN",
  merchant: "El Pv Miraflores",
  last4: null,
  paid_at: PAGADO,
  utc_offset_min: -300,
};
const CON_TARJETA = {
  ...BODY,
  activity_push_token: TOKEN.toUpperCase(),
  activity_push_sandbox: false,
  estado_confirmado: CONFIRMADO,
  estado_vencido: VENCIDO,
  vence_en: VENCE,
};

function makeEnv(encendido = true) {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql"]);
  const env = {
    DB: db,
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    LIVEACTIVITY_PUSH: encendido ? "on" : "off",
  } as unknown as Env;
  return { env, sqlite };
}

function respuesta(status: number, reason?: string): ApnsPushResult {
  return {
    delivered: status === 200,
    status,
    body: reason ? JSON.stringify({ reason }) : undefined,
    host: "https://api.push.apple.com",
    topic: "x",
  };
}

function sender(...resultados: ApnsPushResult[]) {
  const enviados: ApnsPushRequest[] = [];
  const send = vi.fn(async (_env: Env, req: ApnsPushRequest) => {
    enviados.push(req);
    return resultados.length > 1 ? resultados.shift()! : (resultados[0] ?? respuesta(200));
  });
  return { send, enviados };
}

async function post(env: Env, body: unknown) {
  const a = new Hono<{ Bindings: Env }>();
  a.post("/mail/applepay-pendiente", handleApplePayPendiente);
  const res = await a.request("/mail/applepay-pendiente", { method: "POST", body: JSON.stringify(body) }, env);
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

function fila(sqlite: ReturnType<typeof makeEnv>["sqlite"]) {
  return sqlite.prepare("SELECT activity_push_token, confirmado_en, cerrado_en FROM applepay_pendiente").get() as {
    activity_push_token: string | null;
    confirmado_en: number | null;
    cerrado_en: number | null;
  };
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
  vi.restoreAllMocks();
});

// --- APNs: cabeceras y cuerpo -----------------------------------------------------------------------------------------

describe("APNs para Live Activity", () => {
  it("topic con el sufijo, prioridad y cuerpo aps de Apple", () => {
    expect(apns.apnsTopic("com.jurgenschmidt.yala", "liveactivity")).toBe("com.jurgenschmidt.yala.push-type.liveactivity");
    expect(apns.apnsTopic("com.jurgenschmidt.yala", "alert")).toBe("com.jurgenschmidt.yala");
    expect(apns.apnsPriority("liveactivity")).toBe("10");
    expect(apns.apnsPriority("liveactivity", 5)).toBe("5");
    expect(apns.apnsPriority("background", 10)).toBe("5");
    expect(apns.apnsPriority("alert", 5)).toBe("10");
    expect(apns.liveActivityPayload({ event: "end", timestamp: 1000.9, contentState: { a: 1 }, dismissalDate: 1120.2 })).toEqual({
      aps: { timestamp: 1000, event: "end", "content-state": { a: 1 }, "dismissal-date": 1120 },
    });
    // `dismissal-date` solo va con `end`.
    expect(apns.liveActivityPayload({ event: "update", timestamp: 1, contentState: {}, dismissalDate: 2 })).toEqual({
      aps: { timestamp: 1, event: "update", "content-state": {} },
    });
  });

  it("sendPush manda las cabeceras exactas de liveactivity, en sandbox y en producción", async () => {
    const { generateKeyPair, exportPKCS8 } = await import("jose");
    const { privateKey } = await generateKeyPair("ES256", { extractable: true });
    const pem = await exportPKCS8(privateKey);
    apns._resetJwtCacheForTests();
    const llamadas: { url: string; headers: Record<string, string>; body: string }[] = [];
    vi.spyOn(globalThis, "fetch").mockImplementation(async (url, init) => {
      llamadas.push({ url: String(url), headers: init!.headers as Record<string, string>, body: String(init!.body) });
      return new Response("", { status: 200, headers: { "apns-id": "id-1" } });
    });
    const env = { APNS_AUTH_KEY: pem, APNS_KEY_ID: "7H6BUZWKKS", APPLE_TEAM_ID: "3WKFFVD66J", APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala" } as unknown as Env;
    const now = Date.parse("2026-12-12T13:10:00Z");
    vi.spyOn(Date, "now").mockReturnValue(now);
    const payload = apns.liveActivityPayload({ event: "end", timestamp: now / 1000, dismissalDate: now / 1000 });
    const r1 = await apns.sendPush(env, { deviceToken: TOKEN, sandbox: false, pushType: "liveactivity", priority: 10, payload, expirationSeconds: 3600 });
    const r2 = await apns.sendPush(env, { deviceToken: TOKEN, sandbox: true, pushType: "liveactivity", priority: 5, payload });
    expect(r1.delivered && r2.delivered).toBe(true);
    expect(llamadas[0].url).toBe(`https://api.push.apple.com/3/device/${TOKEN}`);
    expect(llamadas[1].url).toBe(`https://api.sandbox.push.apple.com/3/device/${TOKEN}`);
    expect(llamadas[0].headers).toMatchObject({
      "apns-topic": "com.jurgenschmidt.yala.push-type.liveactivity",
      "apns-push-type": "liveactivity",
      "apns-priority": "10",
      "apns-expiration": String(now / 1000 + 3600),
      "content-type": "application/json",
    });
    expect(llamadas[1].headers).toMatchObject({ "apns-priority": "5", "apns-expiration": "0" });
    expect(JSON.parse(llamadas[0].body)).toEqual(payload);
  });
});

// --- La tabla de eventos ----------------------------------------------------------------------------------------------

describe("la tabla de eventos", () => {
  it.each([
    ["entregado", respuesta(200), "enviado"],
    ["token mal formado para APNs", respuesta(400, "BadDeviceToken"), "token_invalido"],
    ["actividad que ya no existe", respuesta(410, "Unregistered"), "token_invalido"],
    ["token caducado", respuesta(410, "ExpiredToken"), "token_invalido"],
    ["demasiados envíos", respuesta(429, "TooManyRequests"), "reintentar"],
    ["APNs caído", respuesta(503, "ServiceUnavailable"), "reintentar"],
    ["cuerpo rechazado", respuesta(400, "BadRequest"), "descartado"],
    ["sin transporte", { delivered: false, transportError: "ALPN", host: "h", topic: "t" }, "reintentar"],
  ] as const)("%s → %s", (_n, r, esperado) => {
    expect(la.clasificarRespuesta(r as ApnsPushResult)).toBe(esperado);
  });

  it("update, end y vencido: el push exacto", () => {
    const now = PAGADO + 60_000;
    const update = la.pushDeTarjeta({ guardado: TOKEN, event: "update", estadoJson: JSON.stringify(CONFIRMADO), now })!;
    expect(update).toMatchObject({ deviceToken: TOKEN, sandbox: false, pushType: "liveactivity", priority: 10, expirationSeconds: 300 });
    expect(update.payload).toEqual({ aps: { timestamp: now / 1000, event: "update", "content-state": CONFIRMADO } });

    const end = la.pushDeTarjeta({
      guardado: `sandbox:${TOKEN}`,
      event: "end",
      estadoJson: JSON.stringify(CONFIRMADO),
      retiroEn: now + la.LIVEACTIVITY_CONFIRMADO_VISIBLE_MS,
      now,
    })!;
    expect(end).toMatchObject({ deviceToken: TOKEN, sandbox: true, expirationSeconds: 3600 });
    expect(end.payload).toEqual({
      aps: { timestamp: now / 1000, event: "end", "content-state": CONFIRMADO, "dismissal-date": now / 1000 + 120 },
    });

    const vencido = la.pushDeTarjeta({ guardado: TOKEN, event: "end", estadoJson: JSON.stringify(VENCIDO), retiroEn: now, now })!;
    expect(vencido.payload).toEqual({ aps: { timestamp: now / 1000, event: "end", "content-state": VENCIDO, "dismissal-date": now / 1000 } });
  });

  it("un estado demasiado grande: el end sale sin contenido y el update no sale", () => {
    const enorme = JSON.stringify({ texto: "x".repeat(5000) });
    const end = la.pushDeTarjeta({ guardado: TOKEN, event: "end", estadoJson: enorme, retiroEn: 1000, now: 1000 })!;
    expect(end.payload).toEqual({ aps: { timestamp: 1, event: "end", "dismissal-date": 1 } });
    expect(la.pushDeTarjeta({ guardado: TOKEN, event: "update", estadoJson: enorme, now: 1000 })).toBeNull();
  });

  it("el token se guarda con su entorno y se lee igual", () => {
    expect(la.guardarToken("ABCDEF01", true)).toBe("sandbox:abcdef01");
    expect(la.leerToken("sandbox:abcdef01")).toEqual({ token: "abcdef01", sandbox: true });
    expect(la.leerToken("abcdef01")).toEqual({ token: "abcdef01", sandbox: false });
    expect(la.leerToken("sandbox:")).toBeNull();
    expect(la.leerToken(null)).toBeNull();
  });
});

// --- La ruta ----------------------------------------------------------------------------------------------------------

describe("POST /mail/applepay-pendiente con la tarjeta", () => {
  it("con la bandera encendida y todo guardado, contesta que el servidor la cerrará", async () => {
    const { env, sqlite } = makeEnv();
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    const r = await post(env, CON_TARJETA);
    expect(r.json).toEqual({ registered: true, expired: false, cierre_por_push: true });
    expect(fila(sqlite).activity_push_token).toBe(TOKEN);
  });

  it("el token de un build de desarrollo se guarda como sandbox", async () => {
    const { env, sqlite } = makeEnv();
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    await post(env, { ...CON_TARJETA, activity_push_sandbox: true });
    expect(fila(sqlite).activity_push_token).toBe(`sandbox:${TOKEN}`);
  });

  it("un activity_push_sandbox que no es booleano es un 400", async () => {
    const { env } = makeEnv();
    expect(parseApplePayPendiente({ ...CON_TARJETA, activity_push_sandbox: "si" })).toBeNull();
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    expect((await post(env, { ...CON_TARJETA, activity_push_sandbox: "si" })).status).toBe(400);
  });

  it.each([
    ["bandera apagada", false, CON_TARJETA],
    ["sin token (el registro de la pieza 2a)", true, BODY],
    ["sin el estado de vencer", true, { ...CON_TARJETA, estado_vencido: null }],
    ["sin vence_en", true, { ...CON_TARJETA, vence_en: null }],
  ] as const)("%s: contesta que no, y la app la retira sola", async (_n, encendido, body) => {
    const { env } = makeEnv(encendido);
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    // Sin token la clave ni viene (la respuesta de la pieza 2a no cambia); la app la lee como `false`.
    expect((await post(env, body)).json.cierre_por_push ?? false).toBe(false);
  });

  it("sin la llave de APNs, aunque la bandera diga on, contesta que no", async () => {
    const { env } = makeEnv();
    (env as unknown as Record<string, unknown>).APNS_AUTH_KEY = undefined;
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    expect((await post(env, CON_TARJETA)).json.cierre_por_push).toBe(false);
  });

  it("si el banco ya confirmó antes de que llegara el token, contesta que no", async () => {
    const { env, sqlite } = makeEnv();
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    await post(env, BODY);
    sqlite.prepare("UPDATE applepay_pendiente SET confirmado_en = ?").run(PAGADO + 1_000);
    expect((await post(env, CON_TARJETA)).json.cierre_por_push).toBe(false);
  });

  it("el token que llega tarde completa el registro de la 2a, y el que rota reemplaza al anterior", async () => {
    const { env, sqlite } = makeEnv();
    vi.spyOn(Date, "now").mockReturnValue(PAGADO + 2_000);
    expect((await post(env, BODY)).json).toEqual({ registered: true, expired: false });
    expect(fila(sqlite).activity_push_token).toBeNull();
    expect((await post(env, CON_TARJETA)).json.cierre_por_push).toBe(true);
    const otro = "cd".repeat(32);
    await post(env, { ...CON_TARJETA, activity_push_token: otro });
    expect(fila(sqlite).activity_push_token).toBe(otro);
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM applepay_pendiente").get() as { n: number }).n).toBe(1);
  });
});

// --- El correo del banco ----------------------------------------------------------------------------------------------

function rawMail(id: string): ArrayBuffer {
  const text = [
    "From: BCP <notificaciones@notificacionesbcp.com.pe>",
    "To: yo@gmail.com",
    "Subject: Realizaste un consumo con tu Tarjeta de Crédito BCP",
    `Message-ID: <${id}@example.test>`,
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "",
    "Realizaste un consumo de S/ 954.00 con tu Tarjeta de Crédito BCP en EL PV MIRAFLORES.",
  ].join("\r\n");
  return new TextEncoder().encode(text).buffer as ArrayBuffer;
}

const lectura = () => ({
  ok: true as const,
  usage: null,
  reading: {
    isTransaction: true,
    kind: "expense" as const,
    amount: 954,
    currency: "PEN",
    merchant: "EL PV MIRAFLORES",
    merchantName: "El PV",
    date: "2026-12-12",
    bank: "BCP",
    accountLast4: "9523",
    accountKind: "credit_card" as const,
    subcategory: null,
    subcategoryConfidence: 0,
    account: null,
    accountConfidence: 0,
  },
});

async function correo(encendido: boolean, body: Record<string, unknown>, ...resultados: ApnsPushResult[]) {
  const { env, sqlite } = makeEnv(encendido);
  const row = await getOrCreateAddress(env, SUB);
  await registrarPagoApplePay(env, SUB, parseApplePayPendiente(body)!, PAGADO + 2_000);
  const { send, enviados } = sender(...resultados);
  const notify = vi.fn(async () => 1);
  const raw = rawMail("bcp-1");
  const llegada = PAGADO + 60_000;
  const outcome = await processIncomingMail(
    { to: `auto+${row.code}@yalainbox.com`, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined },
    env,
    {
      read: async () => lectura(),
      context: async () => null,
      notify,
      liveActivity: (e, u, id, now) => la.cerrarTarjetaConfirmada(e, u, id, now, send),
      now: () => llegada,
    },
  );
  return { env, sqlite, outcome, notify, enviados, llegada, send };
}

describe("el correo del mismo pago con la tarjeta en pantalla", () => {
  it("la misma tarjeta pasa a «confirmado» con un end a 2 min, sin notificación, y queda cerrada", async () => {
    const { sqlite, outcome, notify, enviados, llegada } = await correo(true, CON_TARJETA);
    expect(outcome).toBe("draft");
    expect(notify).not.toHaveBeenCalled();
    expect(enviados).toHaveLength(1);
    expect(enviados[0].payload).toEqual({
      aps: { timestamp: llegada / 1000, event: "end", "content-state": CONFIRMADO, "dismissal-date": llegada / 1000 + 120 },
    });
    expect(fila(sqlite)).toMatchObject({ confirmado_en: llegada, cerrado_en: llegada });
  });

  it("sin token no manda nada, como en la pieza 2a", async () => {
    const { outcome, notify, enviados } = await correo(true, BODY);
    expect(outcome).toBe("draft");
    expect(notify).not.toHaveBeenCalled();
    expect(enviados).toHaveLength(0);
  });

  it("con la bandera apagada no manda nada", async () => {
    const { enviados, sqlite } = await correo(false, CON_TARJETA);
    expect(enviados).toHaveLength(0);
    expect(fila(sqlite).cerrado_en).toBeNull();
  });

  it("un fallo pasajero suelta la fila para que el cron la cierre al vencer", async () => {
    const { sqlite, env, llegada } = await correo(true, CON_TARJETA, respuesta(503));
    expect(fila(sqlite).cerrado_en).toBeNull();
    const { send, enviados } = sender(respuesta(200));
    expect((await la.cerrarTarjetasVencidas(env, VENCE + 1_000, send)).enviadas).toBe(1);
    expect(enviados[0].payload).toMatchObject({ aps: { event: "end", "content-state": VENCIDO } });
    expect(llegada).toBeLessThan(VENCE);
  });

  it("un token muerto se borra y el cron ya no lo intenta", async () => {
    const { sqlite, env } = await correo(true, CON_TARJETA, respuesta(410, "Unregistered"));
    expect(fila(sqlite).activity_push_token).toBeNull();
    const { send } = sender();
    expect(await la.cerrarTarjetasVencidas(env, VENCE + 1_000, send)).toEqual({ enviadas: 0, invalidas: 0, reintentar: 0, descartadas: 0 });
    expect(send).not.toHaveBeenCalled();
  });

  it("si el push lanza, el correo sigue sin avisar y deja su borrador", async () => {
    const { env, sqlite } = makeEnv();
    const row = await getOrCreateAddress(env, SUB);
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(CON_TARJETA)!, PAGADO + 2_000);
    const notify = vi.fn(async () => 1);
    const raw = rawMail("bcp-2");
    const outcome = await processIncomingMail(
      { to: `auto+${row.code}@yalainbox.com`, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined },
      env,
      {
        read: async () => lectura(),
        context: async () => null,
        notify,
        liveActivity: (e, u, id, now) =>
          la.cerrarTarjetaConfirmada(e, u, id, now, async () => {
            throw new Error("red");
          }),
        now: () => PAGADO + 60_000,
      },
    );
    expect(outcome).toBe("draft");
    expect(notify).not.toHaveBeenCalled();
    expect((sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get() as { n: number }).n).toBe(1);
  });
});

// --- El cron, con el reloj en la mano ---------------------------------------------------------------------------------

describe("el cron de cada minuto", () => {
  async function registrada(encendido = true, body: Record<string, unknown> = CON_TARJETA) {
    const made = makeEnv(encendido);
    await registrarPagoApplePay(made.env, SUB, parseApplePayPendiente(body)!, PAGADO + 2_000);
    return made;
  }

  it("antes de vencer no hace nada; al vencer cierra con el estado de vencer y en el acto", async () => {
    const { env, sqlite } = await registrada();
    const { send, enviados } = sender(respuesta(200));
    expect((await la.cerrarTarjetasVencidas(env, VENCE - 1, send)).enviadas).toBe(0);
    expect(send).not.toHaveBeenCalled();
    expect((await la.cerrarTarjetasVencidas(env, VENCE + 30_000, send)).enviadas).toBe(1);
    expect(enviados[0]).toMatchObject({ deviceToken: TOKEN, sandbox: false, pushType: "liveactivity" });
    expect(enviados[0].payload).toEqual({
      aps: { timestamp: (VENCE + 30_000) / 1000, event: "end", "content-state": VENCIDO, "dismissal-date": (VENCE + 30_000 - la.RETIRO_EN_EL_ACTO_MS) / 1000 },
    });
    expect(fila(sqlite).cerrado_en).toBe(VENCE + 30_000);
  });

  it("es idempotente: el minuto siguiente no la vuelve a cerrar", async () => {
    const { env } = await registrada();
    const { send } = sender(respuesta(200));
    await la.cerrarTarjetasVencidas(env, VENCE + 1, send);
    await la.cerrarTarjetasVencidas(env, VENCE + 60_001, send);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("dos corridas a la vez cierran una sola vez", async () => {
    const { env } = await registrada();
    const { send } = sender(respuesta(200));
    await Promise.all([la.cerrarTarjetasVencidas(env, VENCE + 1, send), la.cerrarTarjetasVencidas(env, VENCE + 1, send)]);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("lo pasajero se reintenta cada minuto hasta 30 min después de vencer, y ahí se deja", async () => {
    const { env, sqlite } = await registrada();
    const { send } = sender(respuesta(503));
    expect((await la.cerrarTarjetasVencidas(env, VENCE + 1, send)).reintentar).toBe(1);
    expect(fila(sqlite).cerrado_en).toBeNull();
    expect((await la.cerrarTarjetasVencidas(env, VENCE + 60_001, send)).reintentar).toBe(1);
    const tarde = VENCE + la.LIVEACTIVITY_REINTENTO_MAX_MS + 1;
    expect((await la.cerrarTarjetasVencidas(env, tarde, send)).reintentar).toBe(1);
    expect(fila(sqlite).cerrado_en).toBe(tarde);
    await la.cerrarTarjetasVencidas(env, tarde + 60_000, send);
    expect(send).toHaveBeenCalledTimes(3);
  });

  it.each([
    ["BadDeviceToken", respuesta(400, "BadDeviceToken")],
    ["Unregistered", respuesta(410, "Unregistered")],
  ])("un token inválido (%s) se borra y no se reintenta", async (_n, r) => {
    const { env, sqlite } = await registrada();
    const { send } = sender(r);
    expect((await la.cerrarTarjetasVencidas(env, VENCE + 1, send)).invalidas).toBe(1);
    expect(fila(sqlite).activity_push_token).toBeNull();
    await la.cerrarTarjetasVencidas(env, VENCE + 60_001, send);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("la confirmada no se vuelve a cerrar al vencer", async () => {
    const { env } = await registrada();
    const { send } = sender(respuesta(200));
    expect(await la.cerrarTarjetaConfirmada(env, SUB, CON_TARJETA.id, PAGADO + 60_000, send)).toBe("enviado");
    await la.cerrarTarjetasVencidas(env, VENCE + 1, send);
    expect(send).toHaveBeenCalledTimes(1);
  });

  it("sin token (la tarjeta se retiró sola en el teléfono) no hay nada que cerrar", async () => {
    const { env } = await registrada(true, BODY);
    const { send } = sender();
    await la.cerrarTarjetasVencidas(env, VENCE + 1, send);
    expect(send).not.toHaveBeenCalled();
  });

  it("con la bandera apagada no toca D1", async () => {
    const env = { DB: { prepare: vi.fn() }, LIVEACTIVITY_PUSH: "off", APNS_AUTH_KEY: "pem", APNS_KEY_ID: "k" } as unknown as Env;
    const { send } = sender();
    await la.cerrarTarjetasVencidas(env, VENCE + 1, send);
    expect((env.DB.prepare as unknown as ReturnType<typeof vi.fn>)).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });

  it("con D1 caída no lanza", async () => {
    const env = {
      DB: { prepare: () => { throw new Error("D1_ERROR: caída"); } },
      LIVEACTIVITY_PUSH: "on",
      APNS_AUTH_KEY: "pem",
      APNS_KEY_ID: "k",
    } as unknown as Env;
    await expect(la.cerrarTarjetasVencidas(env, VENCE + 1, sender().send)).resolves.toEqual({
      enviadas: 0,
      invalidas: 0,
      reintentar: 0,
      descartadas: 0,
    });
  });

  it("el Worker expone scheduled y llama al cron con la hora programada", async () => {
    vi.resetModules();
    const spy = vi.fn(async () => ({ enviadas: 0, invalidas: 0, reintentar: 0, descartadas: 0 }));
    vi.doMock("../src/mail/liveactivity", async (orig) => ({ ...(await orig<typeof la>()), cerrarTarjetasVencidas: spy }));
    const mod = await import("../src/index");
    const worker = mod.default as unknown as { scheduled: (c: unknown, e: unknown, x: unknown) => unknown };
    const esperas: Promise<unknown>[] = [];
    await worker.scheduled({ scheduledTime: VENCE, cron: "* * * * *" }, { ENVIRONMENT: "staging" }, {
      waitUntil: (p: Promise<unknown>) => esperas.push(p),
      passThroughOnException: () => undefined,
    });
    await Promise.all(esperas);
    expect(spy).toHaveBeenCalledWith(expect.anything(), VENCE);
    vi.doUnmock("../src/mail/liveactivity");
  });
});

// --- Lo que no se loguea ----------------------------------------------------------------------------------------------

describe("los logs", () => {
  it("ni importes ni comercios ni el token", async () => {
    await correo(true, CON_TARJETA, respuesta(410, "Unregistered"));
    const { env } = makeEnv();
    await registrarPagoApplePay(env, SUB, parseApplePayPendiente(CON_TARJETA)!, PAGADO + 2_000);
    await la.cerrarTarjetasVencidas(env, VENCE + 1, sender(respuesta(200)).send);
    const todo = logs.join("\n");
    expect(todo).toContain("[liveactivity]");
    for (const prohibido of ["954", "Miraflores", "MIRAFLORES", TOKEN, TOKEN.slice(0, 8), "El banco lo confirmó"]) {
      expect(todo).not.toContain(prohibido);
    }
  });
});
