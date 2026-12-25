/**
 * El registro de Apple Pay llega al servidor DESPUÉS que el correo del mismo pago (YAL-648; decisiones 1B y 2A de Jürgen del
 * 21-dic-2026). El correo ya abrió su tarjeta y el teléfono abrió la de Apple Pay: hay dos tarjetas del mismo gasto. Lo que
 * fija, por gravedad si se rompiera:
 *  - con la pareja clara, UN `end` a la tarjeta de Apple Pay, que se retira en el acto, y la del correo queda intacta: su
 *    hora de salida, los datos de su aviso y su cierre a los 5 minutos son los de siempre;
 *  - con duda (dos correos, otro pago que casa) o sin pareja, nada se manda ni se marca;
 *  - sin tarjeta de Apple Pay abierta (sin token, vencida, ya cerrada), nada;
 *  - si el push no sale, el pago queda como estaba; un token muerto se olvida;
 *  - con la tarjeta del correo apagada, ni siquiera se lee D1.
 * La ruta se prueba con la guard real (solo se finge el JWT) y APNs de mentira.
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
const { abrirTarjetaCorreo, cerrarTarjetasCorreoVencidas, retirarApplePayRepetida } = await import(
  "../../src/mail/liveactivityCorreo/tarjeta"
);
const { cerrarTarjetasVencidas } = await import("../../src/mail/liveactivity");
const { parseApplePayPendiente, registrarPagoApplePay } = await import("../../src/mail/applepay-pendiente");
const { guardarTokenInicio } = await import("../../src/mail/liveactivityCorreo/guardado");
const { parsePlantilla } = await import("../../src/mail/liveactivityCorreo/contrato");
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

const ID_PAGO = "applepay:5b1e7a6c-0000-4000-8000-000000000648";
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
    SUPABASE_URL: "https://tardio.local",
    JWT_SIGNING_SECRET: "secreto-de-prueba-tardio",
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

const aps = (i: number) => (apns.enviados[i].payload as { aps: Record<string, unknown> }).aps;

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

describe("la ruta: el registro de Apple Pay llega con la tarjeta del correo abierta", () => {
  it("retira la de Apple Pay con un solo `end` y deja la del correo con su hora de salida", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const antes = filaCorreo(m);

    const r = await post(m.env, pagoConTarjeta());
    expect(r).toEqual({ status: 200, json: { registered: true, expired: false, cierre_por_push: false, retirada_por_correo: true } });

    expect(apns.enviados).toHaveLength(1);
    expect(apns.enviados[0].deviceToken).toBe(TOKEN_APPLEPAY);
    expect(apns.enviados[0].pushType).toBe("liveactivity");
    expect(aps(0).event).toBe("end");
    // Con el estado de vencer de la app y una fecha de retiro en el pasado: iOS la retira en el acto (YAL-760).
    expect(aps(0)["content-state"]).toEqual(ESTADO);
    expect(Math.abs(Number(aps(0)["dismissal-date"]) - (Math.floor(Date.now() / 1000) - 3600))).toBeLessThanOrEqual(2);

    // La tarjeta del correo, intacta: no se reinician sus 5 minutos. A su aviso solo se le apunta de qué pago es (YAL-661).
    const aviso = { ...JSON.parse(antes.aviso!), aviso_unico: { referencia: ID_PAGO, mail_draft_id: "borrador-1" } };
    expect(filaCorreo(m)).toEqual({ ...antes, aviso: JSON.stringify(aviso) });
    expect(antes.vence_en).toBe(CORREO_LLEGA + VIDA);
    // Cerrado, pero NO confirmado: «confirmado» es «un correo lo calló al llegar» y prepararía otro aviso (YAL-649).
    const pago = filaPago(m);
    expect(pago.confirmado_en).toBeNull();
    expect(pago.cerrado_en).not.toBeNull();
    // Sin importe, comercio ni token en el log.
    expect(logs.join("\n")).not.toMatch(/55|Granja|abab/i);
  });

  it("a los 5 minutos del correo, su aviso sale una vez y la de Apple Pay no recibe otro cierre", async () => {
    const m = montar({ push: true });
    await abrirCorreo(m, "borrador-1");
    await post(m.env, pagoConTarjeta());
    apns.enviados.length = 0;
    const avisos: string[] = [];
    const despues = CORREO_LLEGA + VIDA + 1_000;
    const resumen = await cerrarTarjetasCorreoVencidas(m.env, despues, async (_e, req) => {
      apns.enviados.push(req);
      return apns.respuesta;
    }, async (_e, _u, d) => {
      avisos.push(d);
      return { delivered: 1, transient: false } as never;
    });
    expect(avisos).toEqual(["borrador-1"]);
    expect(resumen.avisos).toBe(1);
    // Ni una fila de notificación única para ese pago (YAL-649): el único aviso es el de la tarjeta del correo.
    expect((m.sqlite.prepare("SELECT COUNT(*) AS n FROM correo_tarjeta").get() as { n: number }).n).toBe(1);
    // El cron de Apple Pay no la vuelve a cerrar: ya está cerrada.
    expect((await cerrarTarjetasVencidas(m.env, despues, async (_e, req) => {
      apns.enviados.push(req);
      return apns.respuesta;
    })).enviadas).toBe(0);
    expect(apns.enviados.every((req) => req.deviceToken !== TOKEN_APPLEPAY)).toBe(true);
  });

  it("sin token de la tarjeta de Apple Pay en el cuerpo, no se toca nada", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const { activity_push_token: _t, activity_push_sandbox: _s, ...sinToken } = pagoConTarjeta();
    expect((await post(m.env, sinToken)).json).toEqual({ registered: true, expired: false });
    expect(apns.enviados).toHaveLength(0);
    expect(filaPago(m).confirmado_en).toBeNull();
  });

  it("sin tarjeta del correo, la ruta sigue como siempre", async () => {
    const m = montar({ push: true });
    const r = await post(m.env, pagoConTarjeta());
    expect(r.json).toEqual({ registered: true, expired: false, cierre_por_push: true });
    expect(apns.enviados).toHaveLength(0);
    expect(filaPago(m)).toEqual({ activity_push_token: TOKEN_APPLEPAY, confirmado_en: null, cerrado_en: null });
  });
});

/** Registra el pago sin pasar por la ruta y llama a la retirada con un APNs de mentira propio. */
async function retirar(m: Montaje, pago = pagoConTarjeta(), ahora = Date.now()) {
  await registrarPagoApplePay(m.env, SUB, parseApplePayPendiente(pago)!, ahora);
  const enviados: ApnsPushRequest[] = [];
  const r = await retirarApplePayRepetida(m.env, SUB, String(pago.id), ahora, async (_e, req) => {
    enviados.push(req);
    return apns.respuesta;
  });
  return { r, enviados };
}

describe("con duda o sin pareja, no se toca ninguna", () => {
  it("dos tarjetas del correo vivas que casan con el pago: duda", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await abrirCorreo(m, "borrador-2", {}, CORREO_LLEGA + 1_000);
    const { r, enviados } = await retirar(m);
    expect(r).toBe("duda");
    expect(enviados).toHaveLength(0);
    expect(filaPago(m)).toEqual({ activity_push_token: TOKEN_APPLEPAY, confirmado_en: null, cerrado_en: null });
  });

  it("otro pago de la cuenta que también casa con ese correo: duda", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await registrarPagoApplePay(
      m.env,
      SUB,
      parseApplePayPendiente({ ...pagoConTarjeta(), id: "applepay:otro", paid_at: PAGADO - 1_000 })!,
      Date.now(),
    );
    const { r, enviados } = await retirar(m);
    expect(r).toBe("duda");
    expect(enviados).toHaveLength(0);
  });

  it("un correo de otro importe no es pareja", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1", { amount: 56 });
    const { r, enviados } = await retirar(m);
    expect(r).toBe("sin_pareja");
    expect(enviados).toHaveLength(0);
  });

  it("los últimos 4 que se contradicen no son pareja", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    const { r } = await retirar(m, pagoConTarjeta({ last4: "1111" }));
    expect(r).toBe("sin_pareja");
  });

  it("la tarjeta del correo ya usada, o ya vencida, no cuenta", async () => {
    const usada = montar();
    await abrirCorreo(usada, "borrador-1");
    usada.sqlite.prepare("UPDATE correo_tarjeta SET usada_en = ?").run(Date.now());
    expect((await retirar(usada)).r).toBe("sin_pareja");

    const vencida = montar();
    await abrirCorreo(vencida, "borrador-1", {}, Date.now() - VIDA - 1_000);
    expect((await retirar(vencida)).r).toBe("sin_pareja");
  });
});

describe("sin tarjeta de Apple Pay viva, nada", () => {
  it("pasados los 5 minutos desde el pago", async () => {
    const m = montar();
    const pagado = Date.now() - VIDA - 1_000;
    await abrirCorreo(m, "borrador-1", {}, Date.now() - 1_000);
    const { r, enviados } = await retirar(m, pagoConTarjeta({ paid_at: pagado, vence_en: pagado + VIDA }));
    expect(r).toBe("sin_tarjeta_applepay");
    expect(enviados).toHaveLength(0);
  });

  it("ya cerrada o ya confirmada por otro correo", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    await registrarPagoApplePay(m.env, SUB, parseApplePayPendiente(pagoConTarjeta())!, Date.now());
    m.sqlite.prepare("UPDATE applepay_pendiente SET confirmado_en = ?").run(Date.now());
    const { r, enviados } = await retirar(m);
    expect(r).toBe("sin_tarjeta_applepay");
    expect(enviados).toHaveLength(0);
  });
});

describe("cuando el push no sale", () => {
  it("algo pasajero: el pago queda como estaba, para el cron y para el correo que llegue", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    apns.respuesta = { delivered: false, status: 503, host: "h", topic: "t" };
    const { r, enviados } = await retirar(m);
    expect(r).toBe("reintentar");
    expect(enviados).toHaveLength(1);
    expect(filaPago(m)).toEqual({ activity_push_token: TOKEN_APPLEPAY, confirmado_en: null, cerrado_en: null });
  });

  it("un token muerto se olvida y el pago queda cerrado", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    apns.respuesta = { delivered: false, status: 410, body: JSON.stringify({ reason: "Unregistered" }), host: "h", topic: "t" };
    const { r } = await retirar(m);
    expect(r).toBe("token_invalido");
    const pago = filaPago(m);
    expect(pago.activity_push_token).toBeNull();
    expect(pago.cerrado_en).not.toBeNull();
  });

  it("un segundo intento no manda otro `end`: el primero ya reclamó la tarjeta", async () => {
    const m = montar();
    await abrirCorreo(m, "borrador-1");
    expect((await retirar(m)).r).toBe("enviado");
    const segundo = await retirar(m);
    expect(segundo.r).toBe("sin_tarjeta_applepay");
    expect(segundo.enviados).toHaveLength(0);
  });
});

describe("con la tarjeta del correo apagada", () => {
  it("no lee D1 ni manda nada", async () => {
    const m = montar({ correo: false });
    const prepare = vi.spyOn(m.env.DB, "prepare");
    const r = await retirarApplePayRepetida(m.env, SUB, ID_PAGO, Date.now(), async () => {
      throw new Error("no debería mandar");
    });
    expect(r).toBe("apagado");
    expect(prepare).not.toHaveBeenCalled();
  });
});
