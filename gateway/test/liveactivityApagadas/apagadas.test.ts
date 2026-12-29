/**
 * Con las Live Activities apagadas en Ajustes de iOS, el gasto del correo del banco avisa en el acto (YAL-819). APNs acepta
 * el `start` de un teléfono que las tiene apagadas y iOS no enseña nada: el aviso llegaba a los 5 minutos, por el cron.
 * Por gravedad si se rompiera:
 *  - nadie se queda sin aviso, ni con el envío fallando;
 *  - apagadas → aviso en el acto y ningún `start`, también si quedaba un token de inicio viejo del mismo teléfono;
 *  - dos teléfonos → la tarjeta al que las tiene y el aviso al otro, una sola vez a cada uno;
 *  - de noche, el aviso sigue sin sonar;
 *  - una app que no manda el estado, igual que antes, y al volver a encenderlas vuelve la tarjeta;
 *  - `tokenAviso` no es un destino: solo elige entre los teléfonos ya registrados.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";

const SUB = "11111111-2222-3333-4444-555555555555";

vi.mock("../../src/sync/account", async (orig) => ({
  ...(await orig<typeof import("../../src/sync/account")>()),
  requireUser: async () => ({ sub: SUB, userJWT: "jwt-test" }),
}));

const { default: worker } = await import("../../src/index");
const guardado = await import("../../src/mail/liveactivityCorreo/guardado");
const tarjeta = await import("../../src/mail/liveactivityCorreo/tarjeta");
const { processIncomingMail } = await import("../../src/mail/email");
const { BANK_MAIL_EXPENSE_CATEGORY, sendBankMailNotice } = await import("../../src/mail/notify");
const { getOrCreateAddress, rememberMailPushToken } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const MIN = 60 * 1000;
/** Lima es UTC-5 todo el año: 20:00Z son las 15:00 y 04:00Z las 23:00. */
const DIA = Date.parse("2026-12-17T20:00:00Z");
const NOCHE = Date.parse("2026-12-18T04:00:00Z");
const INICIO_A = "aa".repeat(40);
const INICIO_B = "bb".repeat(40);
const AVISO_A = "ef".repeat(32);
const AVISO_B = "cd".repeat(32);
const SILENCIO_LIMA = { encendido: true, desde: 22 * 60, hasta: 7 * 60, huso: "America/Lima" };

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
  const kv = {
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
  return { kv, store };
}

function makeEnv() {
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", "0010_correo_tarjeta.sql"]);
  const { kv, store } = makeKV();
  const env = {
    DB: db,
    KV: kv,
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: "pem",
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    LIVEACTIVITY_CORREO: "on",
  } as unknown as Env;
  return { env, sqlite, store };
}

function respuesta(status: number): ApnsPushResult {
  return { delivered: status === 200, status, host: "h", topic: "t" };
}

function apnsFalso(porToken: Record<string, ApnsPushResult> = {}) {
  const enviados: ApnsPushRequest[] = [];
  const send = vi.fn(async (_env: Env, req: ApnsPushRequest) => {
    enviados.push(req);
    return porToken[req.deviceToken] ?? respuesta(200);
  });
  const evento = (r: ApnsPushRequest) => (r.pushType === "alert" ? "aviso" : (r.payload as { aps: { event: string } }).aps.event);
  const a = (t: string) => enviados.filter((r) => r.deviceToken === t).map(evento);
  const aps = (i: number) => (enviados[i].payload as { aps: Record<string, unknown> }).aps;
  return { send, enviados, a, aps, eventos: () => enviados.map(evento) };
}

async function post(env: Env, ruta: string, body: unknown) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    `/mail/liveactivity/${ruta}`,
    { method: "POST", body: JSON.stringify(body) },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

/** Un teléfono: su token de inicio y el de notificaciones. */
interface Telefono {
  inicio: string;
  aviso: string;
}
const A: Telefono = { inicio: INICIO_A, aviso: AVISO_A };
const B: Telefono = { inicio: INICIO_B, aviso: AVISO_B };

/** Lo que manda la app por la ruta real. `extra` vacío = una app anterior a YAL-819. */
async function registrar(env: Env, t: Telefono, extra: Record<string, unknown> = {}) {
  const r = await post(env, "inicio-token", { token: t.inicio, sandbox: false, plantilla: PLANTILLA, silencio: SILENCIO_LIMA, ...extra });
  expect(r).toMatchObject({ status: 200, json: { ok: true } });
}
const encender = (env: Env, t: Telefono) => registrar(env, t, { activas: true, tokenAviso: t.aviso });
const apagar = (env: Env, t: Telefono) => registrar(env, t, { activas: false, tokenAviso: t.aviso });

async function montar(...telefonos: Telefono[]) {
  const m = makeEnv();
  for (const t of telefonos) await rememberMailPushToken(m.env, SUB, t.aviso, "ios-prod");
  return { ...m, a: apnsFalso() };
}

/** El correo llega de verdad (`processIncomingMail`), con el APNs falso para la tarjeta y para el aviso. */
async function llega(env: Env, a: ReturnType<typeof apnsFalso>, ahora: number) {
  const address = await getOrCreateAddress(env, SUB);
  const raw = new TextEncoder().encode(`From: banco@example.com\r\nMessage-ID: <1@example.com>\r\nSubject: Aviso\r\n\r\nConsumo`);
  return processIncomingMail(
    { to: `auto+${address.code}@yalainbox.com`, rawSize: raw.length, raw: async () => raw.buffer as ArrayBuffer, setReject: () => undefined },
    env,
    {
      now: () => ahora,
      context: async () => null,
      read: async () =>
        ({
          ok: true,
          reading: {
            isTransaction: true,
            kind: "expense",
            amount: 25.9,
            currency: "PEN",
            merchant: "PRUEBA TIENDA 123",
            merchantName: "PRUEBA Tienda",
            date: "2026-12-17",
            bank: "BCP",
            accountLast4: "9523",
            accountKind: null,
            subcategory: "PRUEBA Comida",
            subcategoryConfidence: 0.9,
            account: "PRUEBA Cuenta",
            accountConfidence: 0.9,
          },
        }) as never,
      tarjeta: (e, u, d, p, n) => tarjeta.abrirTarjetaCorreo(e, u, d, p, n, a.send),
      notify: async (e, u, d, p) => (await sendBankMailNotice(e, u, d, p, a.send)).delivered,
    },
  );
}

let logs: string[] = [];
beforeEach(() => {
  logs = [];
  vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => void logs.push(a.map(String).join(" ")));
});
afterEach(() => {
  // Ni el importe, ni el comercio, ni un token en los logs.
  for (const l of logs) expect(l).not.toMatch(/25\.90|PRUEBA|aaaaaaaa|bbbbbbbb|(?:ef){5}|(?:cd){5}/);
  vi.restoreAllMocks();
});

const entradas = (store: Map<string, unknown>) => [...store.keys()].filter((k) => k.startsWith("latinicio:")).map((k) => k.split(":")[2]);

describe("un teléfono con las Live Activities apagadas", () => {
  it("el aviso de siempre sale en el acto, sin `start`, y el cron no lo repite", async () => {
    const { env, a, sqlite } = await montar(A);
    await encender(env, A);
    await apagar(env, A);
    expect(await llega(env, a, DIA)).toBe("draft");
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0)).toMatchObject({ category: BANK_MAIL_EXPENSE_CATEGORY, sound: "default" });
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM correo_tarjeta").get()).toEqual({ n: 0 });
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("de noche, en el acto y sin sonar", async () => {
    const { env, a } = await montar(A);
    await apagar(env, A);
    await llega(env, a, NOCHE);
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0)["interruption-level"]).toBe("passive");
    expect(a.aps(0)).not.toHaveProperty("sound");
  });

  it("vale también si iOS ya no da el token de inicio, y se lleva los viejos de ese teléfono", async () => {
    const { env, a, store } = await montar(A);
    await encender(env, A);
    await encender(env, { ...A, inicio: "ab".repeat(40) });
    await registrar(env, A, { activas: false, tokenAviso: AVISO_A.toUpperCase(), token: undefined });
    expect(entradas(store)).toEqual([AVISO_A]);
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("sin token de notificaciones, marca el de inicio", async () => {
    const { env, a } = await montar(A);
    await registrar(env, A);
    await registrar(env, A, { activas: false });
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("al volver a encenderlas, vuelve la tarjeta y el aviso espera sus 5 minutos", async () => {
    const { env, a, store } = await montar(A);
    await apagar(env, A);
    await apagar(env, A);
    await encender(env, A);
    expect(entradas(store)).toEqual([INICIO_A]);
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["start"]);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["start", "aviso"]);
  });
});

describe("dos teléfonos, uno apagado", () => {
  async function mixto() {
    const m = await montar(A, B);
    await encender(m.env, A);
    await apagar(m.env, B);
    return m;
  }

  it("cada uno recibe lo suyo en el acto, y a los 5 minutos el aviso va solo al de la tarjeta", async () => {
    const { env, a, sqlite } = await mixto();
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["start", "aviso"]);
    expect(a.enviados.map((r) => r.deviceToken)).toEqual([INICIO_A, AVISO_B]);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.a(AVISO_A)).toEqual(["aviso"]);
    expect(a.a(AVISO_B)).toEqual(["aviso"]);
    // El aviso, con los teléfonos apuntados, se borra al salir, como siempre.
    expect(sqlite.prepare("SELECT aviso FROM correo_tarjeta").get()).toEqual({ aviso: null });
  });

  it("si el aviso en el acto falla, ese teléfono entra en el de los 5 minutos", async () => {
    const { env } = await mixto();
    const falla = apnsFalso({ [AVISO_B]: respuesta(500) });
    await llega(env, falla, DIA);
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.enviados.map((r) => r.deviceToken).sort()).toEqual([AVISO_A, AVISO_B].sort());
  });

  it("si la tarjeta del otro no sale, un solo aviso a cada uno", async () => {
    const { env } = await mixto();
    const a = apnsFalso({ [INICIO_A]: respuesta(500) });
    await llega(env, a, DIA);
    expect(a.a(AVISO_A)).toEqual(["aviso"]);
    expect(a.a(AVISO_B)).toEqual(["aviso"]);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.a(AVISO_B)).toEqual(["aviso"]);
  });

  it("el apagado que duerme lo recibe sin sonar", async () => {
    const { env, a } = await montar(A, B);
    await registrar(env, A, { activas: true, tokenAviso: AVISO_A, silencio: { ...SILENCIO_LIMA, encendido: false } });
    await apagar(env, B);
    await llega(env, a, NOCHE);
    expect(a.eventos()).toEqual(["start", "aviso"]);
    expect(a.aps(1)["interruption-level"]).toBe("passive");
  });

  it("los dos apagados: un aviso a cada uno, en el acto", async () => {
    const { env, a } = await montar(A, B);
    await apagar(env, A);
    await apagar(env, B);
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["aviso", "aviso"]);
  });
});

describe("compatibilidad y seguridad", () => {
  it("una app que no manda el estado sigue como antes: tarjeta, y el aviso a los 5 minutos", async () => {
    const { env, a, store } = await montar(A);
    await registrar(env, A);
    expect((store.get(`latinicio:${SUB}:${INICIO_A}`) as { metadata: object }).metadata).not.toHaveProperty("off");
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["start"]);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["start", "aviso"]);
  });

  it("un `tokenAviso` que la cuenta no registró no recibe nada", async () => {
    const { env, a } = await montar(A);
    await encender(env, A);
    await apagar(env, B);
    await llega(env, a, DIA);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.a(AVISO_B)).toEqual([]);
    expect(a.a(AVISO_A)).toEqual(["aviso"]);
  });

  it("encendidas exige el token de inicio; un `tokenAviso` ilegible no rechaza el registro", async () => {
    const { env } = await montar(A);
    const cuerpo = { sandbox: false, plantilla: PLANTILLA };
    expect((await post(env, "inicio-token", { ...cuerpo, tokenAviso: AVISO_A })).status).toBe(400);
    expect((await post(env, "inicio-token", { ...cuerpo, activas: false })).status).toBe(400);
    await registrar(env, A, { tokenAviso: "no-es-hex" });
    expect((await guardado.listarTokensInicio(env, SUB))[0].tokenAviso).toBeUndefined();
  });
});
