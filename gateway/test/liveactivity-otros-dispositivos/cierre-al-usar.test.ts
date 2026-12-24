/**
 * Usar la tarjeta del correo en un aparato la retira también de los demás (YAL-651, caso borde H13 de la auditoría de Live
 * Activities). El servidor abre la tarjeta en todos los aparatos de la cuenta; hasta esta pieza, «Guardar» o «Editar» en
 * uno olvidaba los tokens de cierre sin mandar el cierre, y la tarjeta seguía en la pantalla de los otros. Por gravedad:
 *  - dos aparatos con la tarjeta del mismo gasto: se usa en uno y sale el `end` con retiro inmediato a los dos tokens;
 *  - lo pasajero queda guardado y lo termina el cron de cada minuto, sin el aviso (la tarjeta se usó);
 *  - el `end` al aparato que la usó es inocuo: si APNs lo da por terminado (410), el token se olvida y no se reintenta;
 *  - si la tarjeta ya estaba usada o su aviso ya salió, no se manda nada;
 *  - por la ruta: `POST /mail/liveactivity/usada` deja la tarjeta usada y su cierre en marcha.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";
import type { DraftPayload } from "../../src/mail/store";

const SUB = "11111111-2222-3333-4444-555555555555";

vi.mock("../../src/groups/routes", async (orig) => ({
  ...(await orig<typeof import("../../src/groups/routes")>()),
  requireUserAndAttest: async () => ({ sub: SUB, userJWT: "jwt-test" }),
}));

const { default: worker } = await import("../../src/index");
const guardado = await import("../../src/mail/liveactivityCorreo/guardado");
const tarjeta = await import("../../src/mail/liveactivityCorreo/tarjeta");
const rutas = await import("../../src/mail/liveactivityCorreo/rutas");
const { estadoTarjetaCorreo } = await import("../../src/mail/liveactivityCorreo/contrato");
const { rememberMailPushToken } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const DRAFT_ID = "5b1e7a6c-0000-4000-8000-000000000001";
const AHORA = Date.parse("2026-12-17T20:00:00Z");
const MIN = 60 * 1000;
const INICIO_A = "aa".repeat(40);
const INICIO_B = "bb".repeat(40);
/** La tarjeta del aparato que la usa y la del otro aparato de la misma cuenta. */
const ESTE = "cd".repeat(40);
const OTRO_APARATO = "ce".repeat(40);
const AVISO_TOKEN = "ef".repeat(32);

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

function respuesta(status: number, reason?: string): ApnsPushResult {
  return { delivered: status === 200, status, body: reason ? JSON.stringify({ reason }) : undefined, host: "h", topic: "t" };
}

/** Un APNs de mentira: contesta por token (o 200) y apunta lo que se mandó. */
function apnsFalso(porToken: Record<string, ApnsPushResult | (() => ApnsPushResult)> = {}) {
  const enviados: ApnsPushRequest[] = [];
  const send = vi.fn(async (_env: Env, req: ApnsPushRequest) => {
    enviados.push(req);
    const r = porToken[req.deviceToken] ?? respuesta(200);
    return typeof r === "function" ? r() : r;
  });
  const evento = (r: ApnsPushRequest) => (r.pushType === "alert" ? "aviso" : (r.payload as { aps: { event: string } }).aps.event);
  return {
    send,
    eventos: () => enviados.map(evento),
    porToken: () => enviados.map((r) => [r.deviceToken, evento(r)]),
    aps: (i: number) => (enviados[i].payload as { aps: Record<string, unknown> }).aps,
  };
}

/** Una cuenta con dos aparatos: la tarjeta del mismo gasto abierta en los dos, con su permiso de cierre. */
async function dosAparatos() {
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
    LIVEACTIVITY_CORREO: "on",
  } as unknown as Env;
  await guardado.guardarTokenInicio(env, SUB, INICIO_A, false, PLANTILLA, AHORA);
  await guardado.guardarTokenInicio(env, SUB, INICIO_B, false, PLANTILLA, AHORA);
  await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
  const apertura = apnsFalso();
  expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, apertura.send)).toBe(true);
  expect(apertura.eventos()).toEqual(["start", "start"]);
  expect(await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ESTE, AHORA, apnsFalso().send)).toBe(true);
  expect(await tarjeta.registrarActividad(env, SUB, DRAFT_ID, OTRO_APARATO, AHORA, apnsFalso().send)).toBe(true);
  return { env, sqlite };
}

type Sqlite = Awaited<ReturnType<typeof dosAparatos>>["sqlite"];
const fila = (sqlite: Sqlite) => sqlite.prepare("SELECT * FROM correo_tarjeta").get() as Record<string, unknown>;
const tokens = (sqlite: Sqlite) =>
  sqlite.prepare("SELECT token FROM correo_tarjeta_actividad ORDER BY token").all().map((r) => (r as { token: string }).token);

afterEach(() => {
  vi.restoreAllMocks();
});

describe("usar la tarjeta en un aparato la retira de los demás", () => {
  it("dos tokens del mismo gasto: se usa en uno y sale el end, con retiro inmediato, a los dos", async () => {
    const { env, sqlite } = await dosAparatos();
    const a = apnsFalso();
    expect(await rutas.usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, a.send)).toBe(true);
    expect(a.porToken().sort()).toEqual([
      [ESTE, "end"],
      [OTRO_APARATO, "end"],
    ]);
    // Retiro en el acto: la fecha de retiro queda claramente en el pasado y va con lo último que enseñaba (YAL-760).
    for (const i of [0, 1]) {
      expect(a.aps(i)["dismissal-date"]).toBe((AHORA + MIN) / 1000 - 3600);
      expect(a.aps(i)["content-state"]).toEqual(estadoTarjetaCorreo(DRAFT_ID, GASTO, PLANTILLA));
    }
    expect(tokens(sqlite)).toEqual([]);
    expect(fila(sqlite)).toMatchObject({ usada_en: AHORA + MIN, resultado: "guardado", aviso: null });

    // A los 5 minutos no queda nada que mandar: ni otro cierre ni el aviso.
    const cron = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 6 * MIN, cron.send);
    expect(cron.send).not.toHaveBeenCalled();
  });

  it("editar también la retira del otro aparato", async () => {
    const { env, sqlite } = await dosAparatos();
    const a = apnsFalso();
    expect(await rutas.usarTarjeta(env, SUB, DRAFT_ID, "editado", AHORA + MIN, a.send)).toBe(true);
    expect(a.eventos()).toEqual(["end", "end"]);
    expect(fila(sqlite)).toMatchObject({ resultado: "editado" });
  });

  it("lo pasajero lo termina el cron de cada minuto, sin aviso y sin repetir lo que ya salió", async () => {
    const { env, sqlite } = await dosAparatos();
    let caido = respuesta(503);
    const a = apnsFalso({ [OTRO_APARATO]: () => caido });
    expect(await rutas.usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, a.send)).toBe(true);
    expect(tokens(sqlite)).toEqual([OTRO_APARATO]);

    // Antes de vencer, el minuto siguiente ya lo reintenta; sigue caído y queda para el otro.
    const b = apnsFalso({ [OTRO_APARATO]: () => caido });
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 2 * MIN, b.send)).toMatchObject({ reintentar: 1, avisos: 0 });
    expect(b.porToken()).toEqual([[OTRO_APARATO, "end"]]);

    caido = respuesta(200);
    const c = apnsFalso({ [OTRO_APARATO]: () => caido });
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 3 * MIN, c.send)).toMatchObject({ cerradas: 1, avisos: 0, reintentar: 0 });
    expect(c.porToken()).toEqual([[OTRO_APARATO, "end"]]);
    expect(tokens(sqlite)).toEqual([]);

    // Ya no queda nada: ni cierre ni aviso, tampoco al vencer.
    const d = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 6 * MIN, d.send);
    expect(d.send).not.toHaveBeenCalled();
  });

  it("si el cierre sigue fallando, el reintento acaba a los 30 minutos de vencer", async () => {
    const { env, sqlite } = await dosAparatos();
    const caido = apnsFalso({ [OTRO_APARATO]: respuesta(503) });
    await rutas.usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, caido.send);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 40 * MIN, caido.send);
    const despues = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 41 * MIN, despues.send);
    expect(despues.send).not.toHaveBeenCalled();
    expect(caido.eventos().filter((e) => e === "aviso")).toEqual([]);
    expect(fila(sqlite).cerrada_en).not.toBeNull();
  });

  it("el end al aparato que ya la cerró él mismo es inocuo: APNs la da por terminada y su token se olvida", async () => {
    const { env, sqlite } = await dosAparatos();
    const a = apnsFalso({ [ESTE]: respuesta(410, "Unregistered") });
    expect(await rutas.usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, a.send)).toBe(true);
    expect(tokens(sqlite)).toEqual([]);
    const cron = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 2 * MIN, cron.send);
    expect(cron.send).not.toHaveBeenCalled();
  });

  it("usada dos veces, o después del aviso: no manda nada", async () => {
    const { env } = await dosAparatos();
    await rutas.usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, apnsFalso().send);
    const otraVez = apnsFalso();
    expect(await rutas.usarTarjeta(env, SUB, DRAFT_ID, "editado", AHORA + 2 * MIN, otraVez.send)).toBe(false);
    expect(otraVez.send).not.toHaveBeenCalled();

    const vencida = await dosAparatos();
    await tarjeta.cerrarTarjetasCorreoVencidas(vencida.env, AHORA + 5 * MIN, apnsFalso().send);
    const tarde = apnsFalso();
    expect(await rutas.usarTarjeta(vencida.env, SUB, DRAFT_ID, "guardado", AHORA + 6 * MIN, tarde.send)).toBe(false);
    expect(tarde.send).not.toHaveBeenCalled();
  });

  it("por la ruta: usada deja la tarjeta usada y lo que no salió lo cierra el cron en los dos aparatos", async () => {
    const { env, sqlite } = await dosAparatos();
    // Aquí la llave de APNs es de mentira: el envío real falla como algo pasajero y los dos tokens quedan para el cron.
    const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
      "/mail/liveactivity/usada",
      { method: "POST", body: JSON.stringify({ draftId: DRAFT_ID, resultado: "guardado" }) },
      env,
    );
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true });
    expect(fila(sqlite)).toMatchObject({ resultado: "guardado", aviso: null });
    expect(tokens(sqlite)).toEqual([ESTE, OTRO_APARATO]);

    const cron = apnsFalso();
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, Date.now() + MIN, cron.send)).toMatchObject({ cerradas: 1, avisos: 0 });
    expect(cron.porToken().sort()).toEqual([
      [ESTE, "end"],
      [OTRO_APARATO, "end"],
    ]);
    expect(tokens(sqlite)).toEqual([]);
  });
});
