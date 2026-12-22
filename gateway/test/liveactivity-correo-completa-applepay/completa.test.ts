/**
 * El correo del banco completa la tarjeta de Apple Pay en vez de abrir otra (YAL-647; decisiones 1B, 2A y 5A de Jürgen del
 * 21-dic-2026). Lo que fija, por gravedad si se rompiera:
 *  - con la tarjeta de Apple Pay dentro de sus 5 minutos desde el pago y su token guardado, el correo del mismo pago manda
 *    UN `update` a esa tarjeta, con los datos del correo y solo «Aprobar en Yala», y no abre la tarjeta del correo ni avisa;
 *  - no depende de `LIVEACTIVITY_PUSH`: sale igual con la bandera apagada (producción) y, encendida, ya no va el `end`;
 *  - pasados los 5 minutos desde el pago, ni tarjeta ni aviso: el borrador queda en la cola (decisión 5A);
 *  - sin token, sin plantilla o con cualquier error, nada se manda y todo sigue como hoy;
 *  - los textos son los de la plantilla del teléfono y del estado que la app ya tradujo: el servidor no escribe ninguno.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../../src/push/apns";

const la = await import("../../src/mail/liveactivity");
const { parseApplePayPendiente, registrarPagoApplePay } = await import("../../src/mail/applepay-pendiente");
const { processIncomingMail, completarTarjetaApplePay } = await import("../../src/mail/email");
const { abrirTarjetaCorreo } = await import("../../src/mail/liveactivityCorreo/tarjeta");
const { guardarTokenInicio } = await import("../../src/mail/liveactivityCorreo/guardado");
const { parsePlantilla } = await import("../../src/mail/liveactivityCorreo/contrato");
const { getOrCreateAddress } = await import("../../src/mail/store");
const { makeMailD1 } = await import("../mail.fakeD1");

const SUB = "11111111-2222-3333-4444-555555555555";
const TOKEN_APPLEPAY = "ab".repeat(32);
const TOKEN_INICIO = "cd".repeat(32);
const PAGADO = Date.parse("2026-12-21T13:16:00Z");
const VIDA = 5 * 60 * 1000;

// El estado que la app ya tradujo (`LiveActivities24ApplePay.estadoConfirmado`): cabecera, icono y título se quedan.
const CONFIRMADO = {
  cabecera: "PRUEBA Yala · Apple Pay",
  icono: "applelogo",
  tono: "accion",
  titulo: "PRUEBA El banco lo confirmó",
  cifra: "S/ 55.00",
  detalle: "Granja Azul S.a. Sc",
  pildoras: [{ texto: "PRUEBA Falta la cuenta", tono: "saber" }],
  botones: [{ titulo: "PRUEBA Guardar", accion: "guardarApplePay", principal: true, enlace: "applepay:x", etiquetaAccesible: "g" }],
  compacto: "S/ 55.00",
  terminado: false,
  enlace: "yala://applepay/x",
  resumenAccesible: "PRUEBA El banco lo confirmó, S/ 55.00",
};
const VENCIDO = { ...CONFIRMADO, botones: [] };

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

const PAGO = {
  id: "applepay:5b1e7a6c-0000-4000-8000-000000000647",
  amount: -55,
  currency: "PEN",
  merchant: "Granja Azul S.a. Sc",
  last4: null,
  paid_at: PAGADO,
  utc_offset_min: -300,
};
const PAGO_CON_TARJETA = {
  ...PAGO,
  activity_push_token: TOKEN_APPLEPAY,
  activity_push_sandbox: false,
  estado_confirmado: CONFIRMADO,
  estado_vencido: VENCIDO,
  vence_en: PAGADO + VIDA,
};

function makeKV() {
  const store = new Map<string, { value: string; metadata: unknown }>();
  return {
    get: vi.fn(async (k: string) => store.get(k)?.value ?? null),
    put: vi.fn(async (k: string, value: string, o?: { metadata?: unknown }) => {
      store.set(k, { value, metadata: o?.metadata });
    }),
    delete: vi.fn(async (k: string) => {
      store.delete(k);
    }),
    list: vi.fn(async ({ prefix, limit }: { prefix: string; limit?: number }) => ({
      keys: [...store.keys()]
        .filter((k) => k.startsWith(prefix))
        .sort()
        .slice(0, limit ?? 1000)
        .map((name) => ({ name, metadata: store.get(name)!.metadata })),
    })),
  };
}

function makeEnv(opts: { push?: boolean; llave?: boolean } = {}) {
  const { push = false, llave = true } = opts;
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", "0010_correo_tarjeta.sql"]);
  const env = {
    DB: db,
    KV: makeKV(),
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: llave ? "pem" : undefined,
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    // Como en producción: `LIVEACTIVITY_PUSH` apagada salvo que el caso la encienda. La tarjeta del correo, encendida, para
    // que se vea que NO se abre.
    LIVEACTIVITY_PUSH: push ? "on" : "off",
    LIVEACTIVITY_CORREO: "on",
  } as unknown as Env;
  return { env, sqlite };
}

function respuesta(status: number, reason?: string): ApnsPushResult {
  return { delivered: status === 200, status, body: reason ? JSON.stringify({ reason }) : undefined, host: "h", topic: "t" };
}

function apnsFalso(r: ApnsPushResult | (() => ApnsPushResult) = respuesta(200)) {
  const enviados: ApnsPushRequest[] = [];
  const send = vi.fn(async (_env: Env, req: ApnsPushRequest) => {
    enviados.push(req);
    return typeof r === "function" ? r() : r;
  });
  const aps = (i: number) => (enviados[i].payload as { aps: Record<string, unknown> }).aps;
  return { send, enviados, aps };
}

function rawMail(id: string): ArrayBuffer {
  const text = [
    "From: BCP <notificaciones@notificacionesbcp.com.pe>",
    "To: yo@gmail.com",
    "Subject: Realizaste un consumo con tu Tarjeta de Crédito BCP",
    `Message-ID: <${id}@example.test>`,
    "MIME-Version: 1.0",
    "Content-Type: text/plain; charset=utf-8",
    "",
    "Realizaste un consumo de S/ 55.00 con tu Tarjeta de Crédito BCP en GRANJA AZUL S.A. SC.",
  ].join("\r\n");
  return new TextEncoder().encode(text).buffer as ArrayBuffer;
}

const lectura = (conSugerencias: boolean) => ({
  ok: true as const,
  usage: null,
  reading: {
    isTransaction: true,
    kind: "expense" as const,
    amount: 55,
    currency: "PEN",
    merchant: "GRANJA AZUL S.A. SC",
    merchantName: "Granja Azul",
    date: "2026-12-21",
    bank: "BCP",
    accountLast4: "9523",
    accountKind: "credit_card" as const,
    subcategory: conSugerencias ? "PRUEBA Restaurantes" : null,
    subcategoryConfidence: conSugerencias ? 0.9 : 0,
    account: conSugerencias ? "PRUEBA BCP Crédito" : null,
    accountConfidence: conSugerencias ? 0.9 : 0,
  },
});

interface Caso {
  push?: boolean;
  llave?: boolean;
  pago?: Record<string, unknown>;
  plantilla?: boolean;
  llegada?: number;
  conSugerencias?: boolean;
  apns?: ApnsPushResult | (() => ApnsPushResult);
}

let correos = 0;

/** Registra el pago de Apple Pay, guarda (o no) la plantilla del teléfono y procesa el correo del mismo pago. */
async function correo(c: Caso = {}) {
  const { env, sqlite } = makeEnv({ push: c.push, llave: c.llave });
  const row = await getOrCreateAddress(env, SUB);
  await registrarPagoApplePay(env, SUB, parseApplePayPendiente(c.pago ?? PAGO_CON_TARJETA)!, PAGADO + 2_000);
  if (c.plantilla !== false) await guardarTokenInicio(env, SUB, TOKEN_INICIO, false, PLANTILLA, PAGADO);
  const apns = apnsFalso(c.apns);
  const notify = vi.fn(async () => 1);
  const llegada = c.llegada ?? PAGADO + 60_000;
  const raw = rawMail(`bcp-${++correos}`);
  const outcome = await processIncomingMail(
    { to: `auto+${row.code}@yalainbox.com`, rawSize: raw.byteLength, raw: async () => raw, setReject: () => undefined },
    env,
    {
      read: async () => lectura(c.conSugerencias ?? true),
      context: async () => null,
      notify,
      completarApplePay: (e, u, p, d, pl, now) => completarTarjetaApplePay(e, u, p, d, pl, now, apns.send),
      liveActivity: (e, u, id, now) => la.cerrarTarjetaConfirmada(e, u, id, now, apns.send),
      tarjeta: (e, u, d, pl, now) => abrirTarjetaCorreo(e, u, d, pl, now, apns.send),
      now: () => llegada,
    },
  );
  const draftId = (sqlite.prepare("SELECT id FROM mail_drafts").get() as { id: string } | undefined)?.id;
  const tarjetasCorreo = (sqlite.prepare("SELECT COUNT(*) AS n FROM correo_tarjeta").get() as { n: number }).n;
  const fila = sqlite.prepare("SELECT activity_push_token, confirmado_en, cerrado_en FROM applepay_pendiente").get() as {
    activity_push_token: string | null;
    confirmado_en: number | null;
    cerrado_en: number | null;
  };
  return { outcome, notify, llegada, draftId, tarjetasCorreo, fila, ...apns };
}

let logs: string[] = [];
beforeEach(() => {
  logs = [];
  vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => {
    logs.push(a.map(String).join(" "));
  });
});
afterEach(() => {
  vi.restoreAllMocks();
});

describe("el correo llega con la tarjeta de Apple Pay viva (decisiones 1B y 2A)", () => {
  it("con LIVEACTIVITY_PUSH apagada: un update a la MISMA tarjeta, con los datos del correo y solo «Aprobar en Yala»", async () => {
    const r = await correo();
    expect(r.outcome).toBe("draft");
    expect(r.draftId).toBeTruthy();
    // Un solo push, a la tarjeta de Apple Pay: ni `start` al token del correo, ni aviso, ni `end`.
    expect(r.enviados).toHaveLength(1);
    expect(r.enviados[0]).toMatchObject({ deviceToken: TOKEN_APPLEPAY, sandbox: false, pushType: "liveactivity", priority: 10 });
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);

    const aps = r.aps(0);
    expect(aps.event).toBe("update");
    expect(aps["dismissal-date"]).toBeUndefined();
    // Los 5 minutos cuentan desde el pago, no desde el correo: la tarjeta se va cuando se iba.
    expect(aps["stale-date"]).toBe((PAGADO + VIDA) / 1000);
    expect(r.enviados[0].expirationSeconds).toBe((PAGADO + VIDA - r.llegada) / 1000);

    const estado = aps["content-state"] as Record<string, unknown>;
    expect(estado).toMatchObject({
      // Lo que la app ya tradujo para la tarjeta de Apple Pay se queda.
      cabecera: CONFIRMADO.cabecera,
      icono: CONFIRMADO.icono,
      titulo: CONFIRMADO.titulo,
      tono: "accion",
      terminado: false,
      // Lo del correo: nombre limpio, cuenta y categoría.
      detalle: "Granja Azul",
      pildoras: [{ texto: "PRUEBA BCP Crédito" }, { texto: "PRUEBA Restaurantes" }],
      enlace: `yala://inbox/mail/${r.draftId}`,
      compacto: "55.00",
      // La marca con que la extensión pone los textos de la tarjeta unida (YAL-660).
      unida: true,
    });
    expect(estado.botones).toEqual([
      {
        titulo: "PRUEBA Aprobar en Yala",
        accion: "abrir",
        principal: true,
        enlace: `yala://inbox/mail/${r.draftId}`,
        etiquetaAccesible: "PRUEBA Aprobar en Yala",
      },
    ]);
    expect(String(estado.cifra)).toContain("55.00");
    expect(String(estado.resumenAccesible)).toMatch(/^PRUEBA Gasto de .*55\.00 en Granja Azul$/);

    // El update no cierra la tarjeta: el cierre de los 5 minutos sigue siendo el de siempre.
    expect(r.fila).toMatchObject({ activity_push_token: TOKEN_APPLEPAY, cerrado_en: null });
    expect(r.fila.confirmado_en).toBe(r.llegada);
    // Nada de importes, comercios ni tokens en los logs.
    expect(logs.join("\n")).not.toMatch(/55|Granja|abab|cdcd/i);
    expect(logs).toContain("[liveactivity] completar resultado=enviado");
  });

  it("sin cuenta ni categoría fiables: una sola píldora «Elige en Yala» y el mismo botón", async () => {
    const r = await correo({ conSugerencias: false });
    const estado = r.aps(0)["content-state"] as Record<string, unknown>;
    expect(estado.pildoras).toEqual([{ texto: "PRUEBA Elige en Yala", tono: "saber" }]);
    expect((estado.botones as unknown[]).length).toBe(1);
  });

  it("con LIVEACTIVITY_PUSH encendida: el update sustituye al end de «el banco lo confirmó»", async () => {
    const r = await correo({ push: true });
    expect(r.enviados.map((e) => (e.payload as { aps: { event: string } }).aps.event)).toEqual(["update"]);
    expect(r.fila.cerrado_en).toBeNull();
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
  });
});

describe("el correo llega cuando la tarjeta de Apple Pay ya se fue (decisión 5A)", () => {
  it.each([
    ["justo a los 5 minutos", PAGADO + VIDA],
    ["a los 6 minutos", PAGADO + 6 * 60_000],
  ])("%s: ni tarjeta ni aviso, y el borrador queda en la cola", async (_n, llegada) => {
    const r = await correo({ llegada });
    expect(r.outcome).toBe("draft");
    expect(r.draftId).toBeTruthy();
    expect(r.enviados).toHaveLength(0);
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
    expect(logs).toContain("[liveactivity] completar resultado=vencida");
  });
});

describe("sin lo necesario, todo como hoy", () => {
  it("sin token de la tarjeta de Apple Pay: no se manda nada y no se abre la del correo", async () => {
    const r = await correo({ pago: PAGO });
    expect(r.enviados).toHaveLength(0);
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
  });

  it("sin plantilla del teléfono: el texto no cambia y no sale nada (con la bandera apagada)", async () => {
    const r = await correo({ plantilla: false });
    expect(r.enviados).toHaveLength(0);
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
    expect(logs).toContain("[liveactivity] completar resultado=sin_textos");
  });

  it("sin plantilla y con LIVEACTIVITY_PUSH encendida: el end de «el banco lo confirmó» de siempre", async () => {
    const r = await correo({ plantilla: false, push: true });
    const aps = r.aps(0);
    expect(r.enviados).toHaveLength(1);
    expect(aps.event).toBe("end");
    expect(aps["content-state"]).toEqual(CONFIRMADO);
    expect(r.fila.cerrado_en).toBe(r.llegada);
  });

  it("sin la llave de APNs: nada", async () => {
    const r = await correo({ llave: false });
    expect(r.enviados).toHaveLength(0);
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
  });

  it("APNs da el token por muerto: se olvida, sin aviso ni otra tarjeta", async () => {
    const r = await correo({ apns: respuesta(410, "Unregistered") });
    expect(r.enviados).toHaveLength(1);
    expect(r.fila.activity_push_token).toBeNull();
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
  });

  it("APNs caído con la bandera encendida: el end de siempre lo intenta, como hoy", async () => {
    const r = await correo({ push: true, apns: respuesta(503, "ServiceUnavailable") });
    expect(r.enviados.map((e) => (e.payload as { aps: { event: string } }).aps.event)).toEqual(["update", "end"]);
    expect(r.notify).not.toHaveBeenCalled();
  });

  it("un send que lanza no rompe el correo", async () => {
    const r = await correo({
      apns: () => {
        throw new Error("red");
      },
    });
    expect(r.outcome).toBe("draft");
    expect(r.notify).not.toHaveBeenCalled();
    expect(r.tarjetasCorreo).toBe(0);
  });
});

describe("el estado completado (puro)", () => {
  const datos = {
    cifra: "S/ 55.00",
    detalle: "",
    compacto: "55.00",
    enlace: "yala://inbox/mail/d1",
    cuenta: "PRUEBA BCP Crédito",
    categoria: null,
    aprobarEnYala: "PRUEBA Aprobar en Yala",
    elegirEnYala: "PRUEBA Elige en Yala",
    resumenAccesible: "r",
  };

  it("sin comercio en el correo se queda el detalle de la tarjeta; con cuenta y sin categoría, más «Elige en Yala»", () => {
    const e = la.estadoApplePayCompletado(JSON.stringify(CONFIRMADO), datos)!;
    expect(e.detalle).toBe(CONFIRMADO.detalle);
    expect(e.pildoras).toEqual([{ texto: "PRUEBA BCP Crédito" }, { texto: "PRUEBA Elige en Yala", tono: "saber" }]);
  });

  it.each([
    ["sin estado", null],
    ["ilegible", "{no"],
    ["sin cabecera", JSON.stringify({ ...CONFIRMADO, cabecera: undefined })],
    ["una lista", "[]"],
  ])("%s → null (no se manda nada)", (_n, json) => {
    expect(la.estadoApplePayCompletado(json, datos)).toBeNull();
  });

  it("el push de update lleva stale-date y caduca con la tarjeta", () => {
    const now = PAGADO + 90_000;
    const req = la.pushDeTarjeta({ guardado: TOKEN_APPLEPAY, event: "update", estadoJson: "{}", vigenteHasta: PAGADO + VIDA, now })!;
    expect(req.payload).toEqual({ aps: { timestamp: now / 1000, event: "update", "content-state": {}, "stale-date": (PAGADO + VIDA) / 1000 } });
    expect(req.expirationSeconds).toBe(210);
  });
});
