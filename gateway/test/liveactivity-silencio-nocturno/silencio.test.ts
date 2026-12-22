/**
 * La tarjeta del correo del banco respeta el silencio de noche del teléfono (caso borde H14 de la auditoría de Live
 * Activities, YAL-654). Apple Pay de noche no abre tarjeta; la del correo la abría el servidor, que no conocía el silencio.
 * Por gravedad si se rompiera:
 *  - de noche no sale la tarjeta y el aviso llega en el acto, sin sonar (pasivo), con el gasto en la Bandeja;
 *  - de día, o con una app que no manda su horario, todo exactamente como hoy;
 *  - con dos teléfonos, el que duerme no recibe la tarjeta y el despierto sí;
 *  - la regla de los bordes es la de la app (`Silencio24.contiene`): 22:00 sí, 7:00 no, en el huso del teléfono;
 *  - un horario ilegible no rechaza el token: ese teléfono sigue como hoy.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";
import type { DraftPayload } from "../../src/mail/store";

const SUB = "11111111-2222-3333-4444-555555555555";

vi.mock("../../src/sync/account", async (orig) => ({
  ...(await orig<typeof import("../../src/sync/account")>()),
  requireUser: async () => ({ sub: SUB, userJWT: "jwt-test" }),
}));

const { default: worker } = await import("../../src/index");
const guardado = await import("../../src/mail/liveactivityCorreo/guardado");
const tarjeta = await import("../../src/mail/liveactivityCorreo/tarjeta");
const { processIncomingMail } = await import("../../src/mail/email");
const { BANK_MAIL_EXPENSE_CATEGORY, bankMailPushPayload, sendBankMailNotice } = await import("../../src/mail/notify");
const { getOrCreateAddress, rememberMailPushToken } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const DRAFT_ID = "5b1e7a6c-0000-4000-8000-000000000001";
const MIN = 60 * 1000;
/** Lima es UTC-5 todo el año: 20:00Z son las 15:00 y 04:00Z las 23:00. */
const DIA = Date.parse("2026-12-17T20:00:00Z");
const NOCHE = Date.parse("2026-12-18T04:00:00Z");
const lima = (hhmm: string, dia = "2026-12-18") => Date.parse(`${dia}T${hhmm}:00-05:00`);
const INICIO_A = "aa".repeat(40);
const INICIO_B = "bb".repeat(40);
const AVISO_TOKEN = "ef".repeat(32);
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
  suggested_subcategory_confidence: 0.9,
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
  const aps = (i: number) => (enviados[i].payload as { aps: Record<string, unknown> }).aps;
  return { send, enviados, aps, eventos: () => enviados.map(evento) };
}

async function post(env: Env, ruta: string, body: unknown) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    `/mail/liveactivity/${ruta}`,
    { method: "POST", body: JSON.stringify(body) },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

/** Registra un teléfono por la ruta real, como lo hace la app; `silencio` undefined = una app anterior. */
async function registrar(env: Env, token: string, silencio?: unknown) {
  const r = await post(env, "inicio-token", { token, sandbox: false, plantilla: PLANTILLA, ...(silencio === undefined ? {} : { silencio }) });
  expect(r.status).toBe(200);
}

async function montar(silencio?: unknown) {
  const m = makeEnv();
  await registrar(m.env, INICIO_A, silencio);
  await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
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
  for (const l of logs) expect(l).not.toMatch(/25\.90|PRUEBA|aaaaaaaa|bbbbbbbb|(?:ef){5}/);
  vi.restoreAllMocks();
});

describe("el horario que manda la app", () => {
  it("se lee con los nombres de la app y se rechaza lo que no se entiende", () => {
    expect(guardado.parseSilencio(SILENCIO_LIMA)).toEqual({ d: 1320, h: 420, z: "America/Lima" });
    expect(guardado.parseSilencio(undefined)).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, encendido: false })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, huso: "Marte/Olympus" })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, huso: "" })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, hasta: 22 * 60 })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, desde: 1440 })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, desde: 22.5 })).toBeNull();
    expect(guardado.parseSilencio({ ...SILENCIO_LIMA, desde: "1320" })).toBeNull();
    expect(guardado.parseSilencio([SILENCIO_LIMA])).toBeNull();
  });

  it("los bordes son los de Silencio24.contiene: 21:59 no, 22:00 sí, 6:59 sí, 7:00 no", () => {
    const s = guardado.parseSilencio(SILENCIO_LIMA)!;
    expect(guardado.enSilencio(s, lima("21:59", "2026-12-17"))).toBe(false);
    expect(guardado.enSilencio(s, lima("22:00", "2026-12-17"))).toBe(true);
    expect(guardado.enSilencio(s, lima("00:00"))).toBe(true);
    expect(guardado.enSilencio(s, lima("06:59"))).toBe(true);
    expect(guardado.enSilencio(s, lima("07:00"))).toBe(false);
    expect(guardado.enSilencio(s, DIA)).toBe(false);
    expect(guardado.enSilencio(null, NOCHE)).toBe(false);
  });

  it("un horario que no cruza la medianoche, y en el huso del teléfono, no en el del servidor", () => {
    const siesta = guardado.parseSilencio({ encendido: true, desde: 13 * 60, hasta: 15 * 60, huso: "America/Lima" })!;
    expect(guardado.enSilencio(siesta, lima("13:00"))).toBe(true);
    expect(guardado.enSilencio(siesta, lima("15:00"))).toBe(false);
    // Las 23:00 de Lima son las 05:00 de Madrid: fuera del silencio de un teléfono que vive en Madrid.
    const madrid = guardado.parseSilencio({ ...SILENCIO_LIMA, huso: "Europe/Madrid" })!;
    expect(guardado.enSilencio(madrid, NOCHE)).toBe(true);
    expect(guardado.enSilencio(madrid, lima("08:00"))).toBe(false);
    expect(guardado.enSilencio(madrid, lima("17:00"))).toBe(true);
  });

  it("inicio-token lo guarda junto al token; sin él, o ilegible, guarda el token como antes", async () => {
    const { env, store } = makeEnv();
    await registrar(env, INICIO_A, SILENCIO_LIMA);
    await registrar(env, INICIO_B, { encendido: true, desde: "x" });
    const meta = (t: string) => store.get(`latinicio:${SUB}:${t}`)!.metadata as Record<string, unknown>;
    expect(meta(INICIO_A).s).toEqual({ d: 1320, h: 420, z: "America/Lima" });
    expect(meta(INICIO_B).s).toBeUndefined();
    const tokens = await guardado.listarTokensInicio(env, SUB);
    expect(tokens.find((t) => t.token === INICIO_A)?.silencio).toEqual({ d: 1320, h: 420, z: "America/Lima" });
    expect(tokens.find((t) => t.token === INICIO_B)?.silencio).toBeUndefined();
  });
});

describe("un gasto del correo de noche", () => {
  it("no abre la tarjeta: el aviso sale en el acto, sin sonar, y el gasto queda en la Bandeja", async () => {
    const { env, a, sqlite } = await montar(SILENCIO_LIMA);
    expect(await llega(env, a, NOCHE)).toBe("draft");
    expect(a.eventos()).toEqual(["aviso"]);
    const aps = a.aps(0);
    expect(aps["interruption-level"]).toBe("passive");
    expect(aps).not.toHaveProperty("sound");
    // Lo demás del aviso, como siempre: su categoría para aprobarlo y el texto.
    expect(aps).toMatchObject({ category: BANK_MAIL_EXPENSE_CATEGORY, "mutable-content": 1, "thread-id": "bank-mail" });
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get()).toEqual({ n: 1 });
    // Sin tarjeta no hay fila: el cron no manda un segundo aviso a los 5 minutos.
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM correo_tarjeta").get()).toEqual({ n: 0 });
    await tarjeta.cerrarTarjetasCorreoVencidas(env, NOCHE + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("si el aviso callado no sale, no se repite con sonido", async () => {
    const { env, sqlite } = await montar(SILENCIO_LIMA);
    const a = apnsFalso({ [AVISO_TOKEN]: respuesta(500) });
    await llega(env, a, NOCHE);
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0)["interruption-level"]).toBe("passive");
    expect(sqlite.prepare("SELECT COUNT(*) AS n FROM mail_drafts").get()).toEqual({ n: 1 });
  });

  it("con dos teléfonos, el que duerme no la recibe y el despierto sí (y el aviso espera sus 5 minutos)", async () => {
    const { env, a } = await montar(SILENCIO_LIMA);
    await registrar(env, INICIO_B, { ...SILENCIO_LIMA, huso: "Europe/Madrid" });
    // 08:00 de Lima: el de Lima ya salió del silencio y el de Madrid (14:00) también → los dos.
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, lima("08:00"), a.send)).toBe(true);
    expect(a.enviados.map((r) => r.deviceToken).sort()).toEqual([INICIO_A, INICIO_B]);
    // 23:00 de Lima (05:00 en Madrid): los dos duermen. 17:00 de Lima (23:00 en Madrid): solo el de Lima.
    const b = apnsFalso();
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, "5b1e7a6c-0000-4000-8000-000000000002", GASTO, lima("17:00"), b.send)).toBe(true);
    expect(b.eventos()).toEqual(["start"]);
    expect(b.enviados[0].deviceToken).toBe(INICIO_A);
  });
});

describe("la notificación única de Apple Pay y correo (YAL-666)", () => {
  /** Un pago de Apple Pay que el correo confirmó al minuto, con su tarjeta en pantalla, y el cron en cada minuto. */
  async function unica(horarios: unknown[], pago: number) {
    const { env, sqlite } = makeEnv();
    for (const [i, h] of horarios.entries()) await registrar(env, [INICIO_A, INICIO_B][i], h);
    await rememberMailPushToken(env, SUB, AVISO_TOKEN, "ios-prod");
    sqlite
      .prepare(
        `INSERT INTO applepay_pendiente (user_id, id, amount, currency, merchant, last4, paid_at, utc_offset_min, created_at,
           expires_at, confirmado_en, vence_en) VALUES (?, ?, -25.9, 'PEN', 'PRUEBA TIENDA', '9523', ?, -300, ?, ?, ?, ?)`,
      )
      .run(SUB, "applepay:0a1b2c3d-0000-4000-8000-00000000abcd", pago, pago, pago + 360 * MIN, pago + MIN, pago + 5 * MIN);
    sqlite
      .prepare("INSERT INTO mail_drafts (id, user_id, created_at, payload) VALUES (?, ?, ?, ?)")
      .run(DRAFT_ID, SUB, pago + MIN, JSON.stringify({ ...GASTO, date: "2026-12-18" }));
    const a = apnsFalso();
    for (let m = 1; m <= 8; m++) await tarjeta.cerrarTarjetasCorreoVencidas(env, pago + m * MIN, a.send);
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.enviados[0].collapseId).toBe("draft-applepay:0a1b2c3d-0000-4000-8000-00000000abcd");
    return a.aps(0);
  }
  const suena = (aps: Record<string, unknown>) => {
    expect(aps.sound).toBe("default");
    expect(aps).not.toHaveProperty("interruption-level");
  };
  const calla = (aps: Record<string, unknown>) => {
    expect(aps["interruption-level"]).toBe("passive");
    expect(aps).not.toHaveProperty("sound");
  };

  it("a las 2:00 del teléfono sale una sola, pasiva y sin sonido; a las 12:00 suena", async () => {
    calla(await unica([SILENCIO_LIMA], lima("02:00")));
    suena(await unica([SILENCIO_LIMA], lima("12:00")));
  });

  it("cuenta la hora en que sale, no la del pago", async () => {
    calla(await unica([SILENCIO_LIMA], lima("21:58")));
    suena(await unica([SILENCIO_LIMA], lima("06:58")));
  });

  it("con dos teléfonos, solo calla si los dos duermen", async () => {
    calla(await unica([SILENCIO_LIMA, SILENCIO_LIMA], lima("02:00")));
    // Las 02:00 de Lima son las 08:00 de Madrid.
    suena(await unica([SILENCIO_LIMA, { ...SILENCIO_LIMA, huso: "Europe/Madrid" }], lima("02:00")));
  });

  it("sin horario, o sin teléfono que lo mande, suena como hoy", async () => {
    suena(await unica([undefined], lima("02:00")));
    suena(await unica([], lima("02:00")));
  });
});

describe("todo lo demás, como hoy", () => {
  it("de día la tarjeta sale y el aviso espera los 5 minutos, con sonido", async () => {
    const { env, a } = await montar(SILENCIO_LIMA);
    await llega(env, a, DIA);
    expect(a.eventos()).toEqual(["start"]);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, DIA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["start", "aviso"]);
    expect(a.aps(1).sound).toBe("default");
    expect(a.aps(1)).not.toHaveProperty("interruption-level");
  });

  it("una app que no manda su horario abre la tarjeta también de noche", async () => {
    const { env, a } = await montar();
    await llega(env, a, NOCHE);
    expect(a.eventos()).toEqual(["start"]);
  });

  it("con el silencio apagado en la app, la tarjeta sale de noche", async () => {
    const { env, a } = await montar({ ...SILENCIO_LIMA, encendido: false });
    await llega(env, a, NOCHE);
    expect(a.eventos()).toEqual(["start"]);
  });

  it("sin ningún teléfono que la admita, el aviso de hoy, con sonido", async () => {
    const m = makeEnv();
    await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
    const a = apnsFalso();
    await llega(m.env, a, NOCHE);
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0).sound).toBe("default");
  });

  it("el aviso por defecto no cambia: suena y no lleva nivel", () => {
    const aps = (bankMailPushPayload(DRAFT_ID, GASTO) as { aps: Record<string, unknown> }).aps;
    expect(aps.sound).toBe("default");
    expect(aps).not.toHaveProperty("interruption-level");
  });
});
