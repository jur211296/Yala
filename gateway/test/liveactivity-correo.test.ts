/**
 * La tarjeta (Live Activity) de un gasto del correo del banco, desde el servidor (2.4, YAL-560). Por gravedad si se rompiera:
 *  - nadie se queda sin aviso: si la tarjeta no se abre (apagada, sin token, no cabe, APNs la rechaza), el aviso va en el acto;
 *    si se abre y nadie la usa, a los 5 minutos se retira y el aviso sale UNA vez; si se usa, no sale;
 *  - el push de inicio es exactamente el del contrato con la app: un campo de menos y iOS no puede leerlo;
 *  - los ingresos, lo que ya avisó Apple Pay y el segundo correo del mismo pago siguen igual que antes;
 *  - cada cuenta solo toca lo suyo, y nada de importes, comercios ni tokens en los logs.
 */
import { readFileSync } from "node:fs";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import type { ApnsPushRequest, ApnsPushResult } from "../src/push/apns";
import type { CanalesApns, EnvioPorCanal } from "../src/push/apnsCanales";
import type { DraftPayload } from "../src/mail/store";

const SUB = "11111111-2222-3333-4444-555555555555";
const OTRO = "99999999-2222-3333-4444-555555555555";
const guard = { sub: SUB };

vi.mock("../src/groups/routes", async (orig) => ({
  ...(await orig<typeof import("../src/groups/routes")>()),
  requireUserAndAttest: async () => ({ sub: guard.sub, userJWT: "jwt-test" }),
}));
// `actividad-token` va solo con la sesión (YAL-643); su guard real se prueba en test/liveactivity-correo-solo-sesion/.
vi.mock("../src/sync/account", async (orig) => ({
  ...(await orig<typeof import("../src/sync/account")>()),
  requireUser: async () => ({ sub: guard.sub, userJWT: "jwt-test" }),
}));

const { default: worker } = await import("../src/index");
const contrato = await import("../src/mail/liveactivityCorreo/contrato");
const guardado = await import("../src/mail/liveactivityCorreo/guardado");
const tarjeta = await import("../src/mail/liveactivityCorreo/tarjeta");
const { usarTarjeta } = await import("../src/mail/liveactivityCorreo/rutas");
const { processIncomingMail } = await import("../src/mail/email");
const { BANK_MAIL_EXPENSE_CATEGORY, bankMailPushPayload } = await import("../src/mail/notify");
const { deleteMailData, getOrCreateAddress, rememberMailPushToken } = await import("../src/mail/store");
const { makeMailD1 } = await import("./mail.fakeD1");

const DRAFT_ID = "5b1e7a6c-0000-4000-8000-000000000001";
const AHORA = Date.parse("2026-12-17T20:00:00Z");
const MIN = 60 * 1000;
const INICIO_A = "aa".repeat(40);
const INICIO_B = "bb".repeat(40);
const ACTIVIDAD = "cd".repeat(40);
const ACTIVIDAD_2 = "ce".repeat(40);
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
  suggested_account: "PRUEBA Cuenta",
  suggested_account_confidence: 0.9,
  suggested_subcategory: "PRUEBA Comida",
  suggested_subcategory_confidence: 0.5,
};

function makeKV() {
  const store = new Map<string, { value: string; metadata: unknown; ttl?: number }>();
  const kv = {
    get: vi.fn(async (k: string) => store.get(k)?.value ?? null),
    put: vi.fn(async (k: string, value: string, o?: { metadata?: unknown; expirationTtl?: number }) => {
      store.set(k, { value, metadata: o?.metadata, ttl: o?.expirationTtl });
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
  return { kv, store };
}

function makeEnv(opts: { encendida?: boolean; migrada?: boolean; llave?: boolean; canales?: boolean } = {}) {
  const { encendida = true, migrada = true, llave = true, canales = true } = opts;
  const { db, sqlite } = makeMailD1([], ["0009_applepay_pendiente.sql", ...(migrada ? ["0010_correo_tarjeta.sql", ...(canales ? ["0012_correo_tarjeta_canal.sql"] : [])] : [])]);
  const { kv, store } = makeKV();
  const env = {
    DB: db,
    KV: kv,
    ENFORCE: "observe",
    OPENAI_API_KEY: "sk-test",
    APNS_AUTH_KEY: llave ? "pem" : undefined,
    APNS_KEY_ID: "7H6BUZWKKS",
    APPLE_TEAM_ID: "3WKFFVD66J",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    LIVEACTIVITY_CORREO: encendida ? "on" : "off",
  } as unknown as Env;
  return { env, sqlite, store, kv };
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
  const aps = (i: number) => (enviados[i].payload as { aps: Record<string, unknown> }).aps;
  const evento = (r: ApnsPushRequest) => (r.pushType === "alert" ? "aviso" : (r.payload as { aps: { event: string } }).aps.event);
  return { send, enviados, aps, eventos: () => enviados.map(evento) };
}

async function post(env: Env, ruta: string, body: unknown) {
  const res = await (worker as unknown as { request: (p: string, i: RequestInit, e: Env) => Promise<Response> }).request(
    `/mail/liveactivity/${ruta}`,
    { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) },
    env,
  );
  return { status: res.status, json: (await res.json()) as Record<string, unknown> };
}

const registrarInicio = (env: Env, token = INICIO_A, sub = SUB, plantilla = PLANTILLA) =>
  guardado.guardarTokenInicio(env, sub, token, false, plantilla, AHORA);

async function conTarjetaAbierta(opts?: Parameters<typeof makeEnv>[0]) {
  const m = makeEnv(opts);
  await registrarInicio(m.env);
  await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
  expect(await tarjeta.abrirTarjetaCorreo(m.env, SUB, DRAFT_ID, GASTO, AHORA, apnsFalso().send)).toBe(true);
  return m;
}

const fila = (sqlite: ReturnType<typeof makeEnv>["sqlite"]) =>
  sqlite.prepare("SELECT * FROM correo_tarjeta").get() as Record<string, unknown> | undefined;
const tokensActividad = (sqlite: ReturnType<typeof makeEnv>["sqlite"]) =>
  sqlite.prepare("SELECT token FROM correo_tarjeta_actividad ORDER BY token").all().map((r) => (r as { token: string }).token);

let logs: string[] = [];
beforeEach(() => {
  guard.sub = SUB;
  logs = [];
  vi.spyOn(console, "log").mockImplementation((...a: unknown[]) => {
    logs.push(a.map(String).join(" "));
  });
});
afterEach(() => {
  // En CADA prueba: ni el importe, ni el comercio, ni la cuenta, ni un token (el aviso de siempre ya apuntaba los 8 primeros caracteres del suyo: más, no).
  for (const l of logs) expect(l).not.toMatch(/25\.90|PRUEBA|aaaaaaaa|bbbbbbbb|cdcdcdcd|cececece|(?:ef){5}/);
  vi.restoreAllMocks();
  vi.useRealTimers();
});

describe("el push que abre la tarjeta", () => {
  it("es exactamente el del contrato", () => {
    const req = contrato.pushDeInicio(DRAFT_ID, GASTO, { token: INICIO_A, sandbox: true, plantilla: PLANTILLA }, AHORA)!;
    const enlace = `yala://inbox/mail/${DRAFT_ID}`;
    expect(req).toEqual({
      deviceToken: INICIO_A,
      sandbox: true,
      pushType: "liveactivity",
      priority: 10,
      expirationSeconds: 300,
      payload: {
        aps: {
          timestamp: AHORA / 1000,
          event: "start",
          "stale-date": AHORA / 1000 + 300,
          "attributes-type": "TarjetaBancoCorreoAtributos",
          attributes: { referencia: `mail:${DRAFT_ID}`, mascota: true, seVaEn: AHORA / 1000 + 300 },
          "input-push-token": 1,
          alert: { title: "Nuevo gasto", body: "S/ 25.90 en PRUEBA Tienda", sound: "default" },
          "content-state": {
            cabecera: "Yala · Correo del banco",
            icono: "creditcard.fill",
            tono: "accion",
            titulo: "Registramos tu gasto",
            cifra: "S/ 25.90",
            detalle: "PRUEBA Tienda",
            pildoras: [{ texto: "PRUEBA Cuenta" }, { texto: "PRUEBA Comida" }],
            botones: [
              { titulo: "Editar", accion: "abrir", principal: false, enlace, etiquetaAccesible: "Editar, abre el gasto en la Bandeja" },
              { titulo: "Guardar", accion: "guardarCorreo", principal: true, enlace: `mail:${DRAFT_ID}`, etiquetaAccesible: "Guardar el gasto" },
            ],
            compacto: "PEN 25.90",
            terminado: false,
            enlace,
            resumenAccesible: "Registramos tu gasto de S/ 25.90 en PRUEBA Tienda",
          },
        },
      },
    });
  });

  it("trae todos los campos obligatorios de TarjetaVivaEstado y ningún nombre que la app no tenga", () => {
    const swift = readFileSync(new URL("../../Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift", import.meta.url), "utf8");
    const campos = (tipo: string) => {
      const bloque = swift.split(`nonisolated struct ${tipo}:`)[1].split("\n}")[0];
      const todos = [...bloque.matchAll(/^ {4}var (\w+): ([\w[\]]+\??)/gm)].map((m) => ({ nombre: m[1], opcional: m[2].endsWith("?") }));
      expect(todos.length).toBeGreaterThan(1);
      return todos;
    };
    const revisar = (tipo: string, valor: object) => {
      const def = campos(tipo);
      for (const c of def.filter((x) => !x.opcional)) expect(valor, `${tipo}.${c.nombre}`).toHaveProperty(c.nombre);
      for (const k of Object.keys(valor)) expect(def.map((c) => c.nombre), tipo).toContain(k);
    };
    for (const p of [GASTO, { ...GASTO, suggested_account: null }]) {
      const estado = contrato.estadoTarjetaCorreo(DRAFT_ID, p, PLANTILLA);
      revisar("TarjetaVivaEstado", estado);
      estado.botones.forEach((b) => revisar("TarjetaVivaBoton", b));
      estado.pildoras.forEach((x) => revisar("TarjetaVivaPildora", x));
    }
  });

  it("sin cuenta de fiar solo ofrece «Aprobar en Yala», con una sola píldora «Elige en Yala»", () => {
    const enlace = `yala://inbox/mail/${DRAFT_ID}`;
    const soloAprobar = [{ titulo: "Aprobar en Yala", accion: "abrir", principal: true, enlace, etiquetaAccesible: "Aprobar en Yala" }];
    const elige = { texto: "Elige en Yala", tono: "saber" };
    const dudosa = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, suggested_account_confidence: 0.49 }, PLANTILLA);
    expect(dudosa.botones).toEqual(soloAprobar);
    expect(dudosa.pildoras).toEqual([{ texto: "PRUEBA Comida" }, elige]);
    const nada = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, suggested_account: null, suggested_subcategory: undefined }, PLANTILLA);
    expect(nada.botones).toEqual(soloAprobar);
    expect(nada.pildoras).toEqual([elige]);
    // Con cuenta y sin categoría: se puede guardar, y la píldora dice que falta elegir.
    const sinCategoria = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, suggested_subcategory: null }, PLANTILLA);
    expect(sinCategoria.botones.map((b) => b.accion)).toEqual(["abrir", "guardarCorreo"]);
    expect(sinCategoria.pildoras).toEqual([{ texto: "PRUEBA Cuenta" }, elige]);
  });

  it("llena los huecos tal cual, y sin comercio deja solo el monto", () => {
    expect(contrato.llenar("{monto} · {comercio} · {monto}", "US$ 5.00", "A$&B {monto}")).toBe("US$ 5.00 · A$&B {monto} · US$ 5.00");
    expect(contrato.llenar("{monto} en {comercio}", "S/ 5.00", "")).toBe("S/ 5.00");
    expect(contrato.llenar("Gasto de {monto}", "S/ 5.00", "")).toBe("Gasto de S/ 5.00");
  });

  it("el monto corto sigue la regla de la isla", () => {
    expect(contrato.montoCompacto(42.9, "PEN", "PEN")).toBe("42.90");
    expect(contrato.montoCompacto(-1254.5, "PEN", "PEN")).toBe("1,255");
    expect(contrato.montoCompacto(999.995, "USD", "PEN")).toBe("USD 1,000");
    expect(contrato.montoCompacto(42.9, "USD")).toBe("USD 42.90");
    expect(contrato.montoCompacto(42.9, null, "PEN")).toBe("42.90");
  });
});

/**
 * YAL-600: el monto de la tarjeta y de la isla con los separadores de la región del iPhone, como Apple Pay. La app manda
 * `localeNumeros` (`Locale.current.identifier`); sus pruebas gemelas, con los mismos casos, están en
 * `YalaTests/LiveActivityCorreoBanco/MontoRegion/`. es-ES no agrupa los miles con cuatro cifras (CLDR: dos cifras mínimas).
 */
describe("el monto según la región del iPhone", () => {
  const conRegion = (localeNumeros: unknown) => contrato.parsePlantilla({ ...PLANTILLA, monedaPrincipal: "EUR", localeNumeros });

  it("la plantilla guarda la región en BCP 47, y sin ella o ilegible no guarda nada", () => {
    expect(conRegion("de_DE")?.localeNumeros).toBe("de-DE");
    expect(conRegion("es-ES")?.localeNumeros).toBe("es-ES");
    // La región de Ajustes de iOS distinta del idioma: Apple Pay formatea con la región.
    expect(conRegion("en_US@rg=dezzzz")?.localeNumeros).toBe("en-DE");
    expect(conRegion("es_419")?.localeNumeros).toBe("es-419");
    expect(conRegion("es")?.localeNumeros).toBe("es");
    for (const malo of ["", "1234", "x".repeat(80), 42, null, "__"]) {
      const p = conRegion(malo);
      expect(p).not.toBeNull();
      expect(p?.localeNumeros).toBeUndefined();
    }
    expect(contrato.parsePlantilla(PLANTILLA)?.localeNumeros).toBeUndefined();
  });

  it("paridad con la app: los mismos casos que MontoRegion", () => {
    expect(contrato.montoCompacto(1254.9, "EUR", "EUR", "es-ES")).toBe("1255");
    expect(contrato.montoCompacto(12480, "EUR", "EUR", "es-ES")).toBe("12.480");
    expect(contrato.montoCompacto(954.5, "EUR", "EUR", "de-DE")).toBe("954,50");
    expect(contrato.montoCompacto(1254.9, "EUR", "EUR", "de-DE")).toBe("1.255");
    expect(contrato.montoCompacto(1254.9, "USD", "EUR", "de-DE")).toBe("USD 1.255");
    expect(contrato.montoCompacto(1254.9, "PEN", "PEN", "es-PE")).toBe("1,255");
    expect(contrato.montoCompacto(1254.9, "EUR", "EUR", "en-US")).toBe("1,255");
  });

  it("la cifra grande y la isla cambian juntas: nunca «€ 1,254.90» arriba y «1.255» en la isla", () => {
    const p = conRegion("de_DE");
    expect(p).not.toBeNull();
    const estado = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, amount: 1254.9, currency: "EUR" }, p!);
    expect(estado.cifra).toBe("€ 1.254,90");
    expect(estado.compacto).toBe("1.255");
    expect(estado.resumenAccesible).toContain("€ 1.254,90");
    const push = contrato.pushDeInicio(DRAFT_ID, { ...GASTO, amount: 1254.9, currency: "EUR" },
      { token: INICIO_A, sandbox: true, plantilla: p! }, AHORA);
    expect(JSON.stringify(push?.payload)).toContain("€ 1.254,90 en PRUEBA Tienda");
  });

  it("sin región, todo como antes (builds que no la mandan)", () => {
    const estado = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, amount: 1254.9, currency: "PEN" }, contrato.parsePlantilla({ ...PLANTILLA, monedaPrincipal: "PEN" })!);
    expect(estado.cifra).toBe("S/ 1,254.90");
    expect(estado.compacto).toBe("1,255");
  });

  it("sin moneda, la isla enseña la cifra entera, como Apple Pay cuando no sabe la moneda", () => {
    expect(contrato.montoCompacto(1254.9, null, "EUR", "de-DE")).toBe("1.254,90");
    const estado = contrato.estadoTarjetaCorreo(DRAFT_ID, { ...GASTO, amount: 1254.9, currency: null }, conRegion("de_DE")!);
    expect(estado.compacto).toBe(estado.cifra);
  });
});

describe("abrir", () => {
  it("manda el start a cada teléfono, con sus textos, y deja la fila con su vencimiento", async () => {
    const { env, sqlite } = makeEnv();
    await registrarInicio(env, INICIO_A);
    await guardado.guardarTokenInicio(env, SUB, INICIO_B, true, { ...PLANTILLA, guardar: "Save", mascota: false }, AHORA);
    const a = apnsFalso();
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send)).toBe(true);
    expect(a.enviados.map((r) => [r.deviceToken, r.sandbox])).toEqual([[INICIO_A, false], [INICIO_B, true]]);
    expect(a.aps(1).attributes).toEqual({ referencia: `mail:${DRAFT_ID}`, mascota: false, seVaEn: AHORA / 1000 + 300 });
    expect(JSON.stringify(a.aps(1))).toContain('"titulo":"Save"');
    expect(fila(sqlite)).toMatchObject({ user_id: SUB, draft_id: DRAFT_ID, abierta_en: AHORA, vence_en: AHORA + 5 * MIN, usada_en: null });
  });

  it("la fila ya existe cuando sale el push: el token de la tarjeta puede llegar al instante", async () => {
    const { env } = makeEnv();
    await registrarInicio(env);
    let guardada: boolean | undefined;
    await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, async () => {
      guardada = await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
      return respuesta(200);
    });
    expect(guardada).toBe(true);
  });

  it("apagada o sin la llave de APNs no toca ni KV ni D1", async () => {
    for (const opts of [{ encendida: false }, { llave: false }]) {
      const { env, kv } = makeEnv(opts);
      const prepare = vi.spyOn(env.DB, "prepare");
      const a = apnsFalso();
      expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send)).toBe(false);
      expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA, a.send)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 });
      expect(prepare).not.toHaveBeenCalled();
      expect(kv.list).not.toHaveBeenCalled();
      expect(a.send).not.toHaveBeenCalled();
    }
  });

  it("un token muerto se borra; si otro teléfono la abrió, vale", async () => {
    for (const muerta of [respuesta(410, "Unregistered"), respuesta(400, "BadDeviceToken"), respuesta(410)]) {
      const { env } = makeEnv();
      await registrarInicio(env, INICIO_A);
      await registrarInicio(env, INICIO_B);
      expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, apnsFalso({ [INICIO_A]: muerta }).send)).toBe(true);
      expect((await guardado.listarTokensInicio(env, SUB)).map((t) => t.token)).toEqual([INICIO_B]);
    }
  });

  it("si ninguno sale, no queda fila (el aviso va ahora y no se repite) y un fallo pasajero no borra el token", async () => {
    const { env, sqlite } = makeEnv();
    await registrarInicio(env);
    for (const r of [respuesta(503), respuesta(429), respuesta(400, "BadMessageId")]) {
      expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, apnsFalso({ [INICIO_A]: r }).send)).toBe(false);
      expect(fila(sqlite)).toBeUndefined();
    }
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, () => Promise.reject(new Error("red")))).toBe(false);
    expect(fila(sqlite)).toBeUndefined();
    expect(await guardado.listarTokensInicio(env, SUB)).toHaveLength(1);
  });

  it("sin token, con un ingreso, sin la migración o si no cabe en 4 KB: no abre", async () => {
    const a = apnsFalso();
    const { env } = makeEnv();
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send)).toBe(false);
    await registrarInicio(env);
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, { ...GASTO, kind: "income" }, AHORA, a.send)).toBe(false);
    const sinMigrar = makeEnv({ migrada: false });
    await registrarInicio(sinMigrar.env);
    expect(await tarjeta.abrirTarjetaCorreo(sinMigrar.env, SUB, DRAFT_ID, GASTO, AHORA, a.send)).toBe(false);

    const enorme = Object.fromEntries(Object.entries(PLANTILLA).map(([k, v]) => [k, typeof v === "string" ? "語".repeat(300) : v]));
    expect(contrato.parsePlantilla(enorme)).not.toBeNull();
    const grande = makeEnv();
    await registrarInicio(grande.env, INICIO_A, SUB, enorme as typeof PLANTILLA);
    expect(await tarjeta.abrirTarjetaCorreo(grande.env, SUB, DRAFT_ID, GASTO, AHORA, a.send)).toBe(false);
    expect(fila(grande.sqlite)).toBeUndefined();
    expect(a.send).not.toHaveBeenCalled();
  });

  it("limpia lo de más de un día al abrir otra", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    const otro = DRAFT_ID.replace(/1$/, "2");
    await tarjeta.abrirTarjetaCorreo(env, SUB, otro, GASTO, AHORA + 25 * 60 * MIN, apnsFalso().send);
    expect(sqlite.prepare("SELECT draft_id FROM correo_tarjeta").all()).toEqual([{ draft_id: otro }]);
    expect(tokensActividad(sqlite)).toEqual([]);
  });
});

describe("a los 5 minutos", () => {
  it("se retira y sale el aviso de siempre con su categoría, una sola vez", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD_2, AHORA, apnsFalso().send);
    const a = apnsFalso();
    expect((await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN - 1, a.send)).avisos).toBe(0);
    expect(a.send).not.toHaveBeenCalled();

    const t = AHORA + 5 * MIN;
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0 });
    expect(a.eventos()).toEqual(["end", "end", "aviso"]);
    expect(a.enviados.slice(0, 2).map((r) => r.deviceToken).sort()).toEqual([ACTIVIDAD, ACTIVIDAD_2]);
    // Con lo último que enseñaba y una fecha de retiro claramente en el pasado: iOS la retira en el acto (YAL-760).
    for (const i of [0, 1]) {
      expect(a.aps(i)).toEqual({
        timestamp: t / 1000,
        event: "end",
        "content-state": contrato.estadoTarjetaCorreo(DRAFT_ID, GASTO, PLANTILLA),
        "dismissal-date": t / 1000 - 3600,
      });
    }
    expect(a.enviados[2]).toMatchObject({ deviceToken: AVISO_TOKEN, sandbox: false, payload: bankMailPushPayload(DRAFT_ID, GASTO) });
    expect(a.aps(2)).toMatchObject({ category: "yala.avisos24.correoBanco", "mutable-content": 1, "thread-id": "bank-mail" });

    await tarjeta.cerrarTarjetasCorreoVencidas(env, t + MIN, a.send);
    expect(a.send).toHaveBeenCalledTimes(3);
    // Con el aviso fuera, el servidor ya no guarda el importe ni el comercio de la tarjeta.
    expect(fila(sqlite)).toMatchObject({ aviso: null, cerrada_en: t, aviso_en: t });
    expect(tokensActividad(sqlite)).toEqual([]);
  });

  it("dos crons a la vez mandan un solo aviso", async () => {
    const { env } = await conTarjetaAbierta();
    const a = apnsFalso();
    const t = AHORA + 5 * MIN;
    await Promise.all([tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send), tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send)]);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("el aviso sale aunque la app ya se haya llevado el borrador de la cola y aunque nunca llegara el token", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    sqlite.exec("DELETE FROM mail_drafts");
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 6 * MIN, a.send);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("usada: sin aviso, y la tarjeta se retira también de los otros aparatos (YAL-651)", async () => {
    vi.useFakeTimers({ now: AHORA + MIN });
    for (const resultado of ["guardado", "editado"]) {
      const { env, sqlite } = await conTarjetaAbierta();
      await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
      expect(await post(env, "usada", { draftId: DRAFT_ID.toUpperCase(), resultado })).toEqual({ status: 200, json: { ok: true } });
      expect(fila(sqlite)).toMatchObject({ usada_en: AHORA + MIN, resultado, aviso: null });
      // La llave de APNs de este test es de mentira: el cierre de la ruta falla como algo pasajero y lo termina el cron,
      // sin aviso. El cierre a todos los aparatos lo fija test/liveactivity-otros-dispositivos/.
      expect(tokensActividad(sqlite)).toEqual([ACTIVIDAD]);
      const a = apnsFalso();
      await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 6 * MIN, a.send);
      expect(a.eventos()).toEqual(["end"]);
      expect(tokensActividad(sqlite)).toEqual([]);
      // Repetirlo no cambia nada.
      expect((await post(env, "usada", { draftId: DRAFT_ID, resultado: "editado" })).json).toEqual({ ok: false });
      expect(fila(sqlite)).toMatchObject({ resultado });
    }
  });

  it("tocarla mientras se retira también evita el aviso", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, async (e, req) => {
      await guardado.marcarUsada(env, SUB, DRAFT_ID, "guardado", AHORA + 5 * MIN);
      return a.send(e, req);
    });
    expect(a.eventos()).toEqual(["end"]);
  });

  it("usada después del aviso: no hace nada", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, apnsFalso().send);
    expect((await post(env, "usada", { draftId: DRAFT_ID, resultado: "guardado" })).json).toEqual({ ok: false });
    expect(fila(sqlite)).toMatchObject({ usada_en: null });
  });

  it("lo pasajero se reintenta cada uno por su lado, hasta 30 minutos", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    let caido = respuesta(503);
    const a = apnsFalso({ [ACTIVIDAD]: () => caido, [AVISO_TOKEN]: () => respuesta(200) });
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, a.send)).toEqual({ cerradas: 0, avisos: 1, reintentar: 1, sinPermiso: 0 });
    caido = respuesta(200);
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 6 * MIN, a.send)).toEqual({ cerradas: 1, avisos: 0, reintentar: 0, sinPermiso: 0 });
    expect(a.eventos()).toEqual(["end", "aviso", "end"]);
    expect(tokensActividad(sqlite)).toEqual([]);

    const b = await conTarjetaAbierta();
    const roto = apnsFalso({ [AVISO_TOKEN]: respuesta(503) });
    expect((await tarjeta.cerrarTarjetasCorreoVencidas(b.env, AHORA + 5 * MIN, roto.send)).reintentar).toBe(1);
    expect(fila(b.sqlite)).toMatchObject({ aviso_en: null });
    expect((await tarjeta.cerrarTarjetasCorreoVencidas(b.env, AHORA + 35 * MIN, roto.send)).reintentar).toBe(0);
    await tarjeta.cerrarTarjetasCorreoVencidas(b.env, AHORA + 36 * MIN, roto.send);
    expect(roto.send).toHaveBeenCalledTimes(2);
    expect(fila(b.sqlite)).toMatchObject({ aviso: null });
  });

  it("sin ningún teléfono a quien avisar no reintenta", async () => {
    const { env } = await conTarjetaAbierta();
    await env.KV.delete(`pushtok:${SUB}:${AVISO_TOKEN}`);
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, apnsFalso().send)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 1 });
  });

  it("sin permiso de cierre (nunca llegó el token de la tarjeta) no cuenta como cerrada: va a su contador y a su registro", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    const log = vi.spyOn(console, "log").mockImplementation(() => undefined);
    const a = apnsFalso();
    const t = AHORA + 5 * MIN;
    try {
      expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, t, a.send)).toEqual({ cerradas: 0, avisos: 1, reintentar: 0, sinPermiso: 1 });
      // El aviso de respaldo sale igual que con permiso: mismo token, mismo cuerpo, misma categoría.
      expect(a.eventos()).toEqual(["aviso"]);
      expect(a.enviados[0]).toMatchObject({ deviceToken: AVISO_TOKEN, sandbox: false, payload: bankMailPushPayload(DRAFT_ID, GASTO) });
      expect(a.aps(0)).toMatchObject({ category: "yala.avisos24.correoBanco", "mutable-content": 1, "thread-id": "bank-mail" });
      const linea = log.mock.calls.map((c) => String(c[0])).find((l) => l.startsWith("[correo-tarjeta] cron "));
      expect(linea).toBe("[correo-tarjeta] cron cerradas=0 sinPermiso=1 avisos=1 reintentar=0");
      // Ni importe, ni comercio, ni token en el registro.
      for (const c of log.mock.calls) expect(String(c[0])).not.toMatch(new RegExp(`${AVISO_TOKEN}|${ACTIVIDAD}`));
    } finally {
      log.mockRestore();
    }
    // Una sola vez: el minuto siguiente no la vuelve a contar.
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, t + MIN, a.send)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 });
    expect(fila(sqlite)).toMatchObject({ cerrada_en: t, aviso_en: t, aviso: null });

    // Con permiso, en el mismo cron: una cerrada y una sin permiso, cada una en lo suyo.
    const b = await conTarjetaAbierta();
    const otro = DRAFT_ID.replace(/1$/, "2");
    await tarjeta.abrirTarjetaCorreo(b.env, SUB, otro, GASTO, AHORA, apnsFalso().send);
    await tarjeta.registrarActividad(b.env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(b.env, t, apnsFalso().send)).toMatchObject({ cerradas: 1, sinPermiso: 1, avisos: 2 });
  });

  it("una fila rota no deja sin aviso a las demás", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    sqlite.exec(`INSERT INTO correo_tarjeta (user_id, draft_id, abierta_en, vence_en, aviso) VALUES ('x', 'y', 0, 1, '{roto')`);
    const a = apnsFalso();
    expect((await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, a.send)).avisos).toBe(1);
  });

  it("el cron del Worker la lleva, junto a la de Apple Pay", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await env.KV.delete(`pushtok:${SUB}:${AVISO_TOKEN}`);
    const espera: Promise<unknown>[] = [];
    const ctx = { waitUntil: (p: Promise<unknown>) => espera.push(p), passThroughOnException: () => undefined };
    await (worker as unknown as { scheduled: (c: unknown, e: Env, x: unknown) => unknown }).scheduled(
      { scheduledTime: AHORA + 5 * MIN, cron: "* * * * *", noRetry: () => undefined },
      env,
      ctx,
    );
    await Promise.all(espera);
    expect(fila(sqlite)).toMatchObject({ cerrada_en: AHORA + 5 * MIN, aviso_en: AHORA + 5 * MIN });
  });
});

describe("el token de la tarjeta", () => {
  it("si llega cuando ya se cerró, la retira en el acto; si ya se usó, nada", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, apnsFalso().send);
    const a = apnsFalso();
    expect(await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA + 6 * MIN, a.send)).toBe(true);
    expect(a.eventos()).toEqual(["end"]);
    expect(tokensActividad(sqlite)).toEqual([]);

    // Si ese cierre falla por algo pasajero, lo termina el cron sin repetir el aviso.
    expect(await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA + 6 * MIN, apnsFalso({ [ACTIVIDAD]: respuesta(503) }).send)).toBe(true);
    const b = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 7 * MIN, b.send);
    expect(b.eventos()).toEqual(["end"]);

    const c = await conTarjetaAbierta();
    await guardado.marcarUsada(c.env, SUB, DRAFT_ID, "guardado", AHORA);
    const d = apnsFalso();
    expect(await tarjeta.registrarActividad(c.env, SUB, DRAFT_ID, ACTIVIDAD, AHORA + MIN, d.send)).toBe(false);
    expect(d.send).not.toHaveBeenCalled();
    expect(tokensActividad(c.sqlite)).toEqual([]);
  });

  it("una cuenta no toca la tarjeta de otra", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    guard.sub = OTRO;
    expect((await post(env, "actividad-token", { draftId: DRAFT_ID, token: ACTIVIDAD, sandbox: false })).json).toEqual({ ok: false });
    expect((await post(env, "usada", { draftId: DRAFT_ID, resultado: "guardado" })).json).toEqual({ ok: false });
    expect(fila(sqlite)).toMatchObject({ usada_en: null });
    expect(tokensActividad(sqlite)).toEqual([]);
  });

  it("se guarda en minúsculas y, si es de un build de desarrollo, con su prefijo", async () => {
    const { env, sqlite } = await conTarjetaAbierta();
    expect((await post(env, "actividad-token", { draftId: DRAFT_ID, token: ACTIVIDAD.toUpperCase(), sandbox: true })).json).toEqual({ ok: true });
    expect(tokensActividad(sqlite)).toEqual([`sandbox:${ACTIVIDAD}`]);
  });
});

describe("el canal y el resultado del cierre (YAL-760)", () => {
  const vence = AHORA + 5 * MIN;
  const cierre = (env: Env) => guardado.cierreDe(env, SUB, DRAFT_ID);

  it("el canal se guarda, se lee y se olvida, sin tocar el de otra cuenta", async () => {
    const { env } = await conTarjetaAbierta();
    expect(await guardado.canalDe(env, SUB, DRAFT_ID)).toBeNull();
    expect(await guardado.guardarCanal(env, OTRO, DRAFT_ID, "b3Rybw==")).toBe(false);
    expect(await guardado.guardarCanal(env, SUB, DRAFT_ID, "dHN0LXNyY2gtY2hubA==")).toBe(true);
    expect(await guardado.canalDe(env, SUB, DRAFT_ID)).toBe("dHN0LXNyY2gtY2hubA==");
    expect(await guardado.canalDe(env, OTRO, DRAFT_ID)).toBeNull();
    await guardado.olvidarCanal(env, SUB, DRAFT_ID);
    expect(await guardado.canalDe(env, SUB, DRAFT_ID)).toBeNull();
  });

  it("con permiso y el end enviado: enviado", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    expect(await cierre(env)).toBeNull();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence, apnsFalso().send);
    expect(await cierre(env)).toBe("enviado");
    // Otro teléfono que llega tarde no cambia que esta se cerró a tiempo.
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD_2, vence + MIN, apnsFalso().send);
    expect(await cierre(env)).toBe("enviado");
  });

  it("sin permiso: sin_permiso; si llega después y la retira, enviado_tarde, con un estado legible y sin importe", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence, apnsFalso().send);
    expect(await cierre(env)).toBe("sin_permiso");
    const a = apnsFalso();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, vence + MIN, a.send);
    expect(await cierre(env)).toBe("enviado_tarde");
    // El aviso ya salió y con él se fue el importe: el estado lleva todos los campos obligatorios, pero ningún dato.
    const estado = a.aps(0)["content-state"] as Record<string, unknown>;
    expect(Object.keys(estado).sort()).toEqual(Object.keys(contrato.estadoTarjetaCorreo(DRAFT_ID, GASTO, PLANTILLA)).sort());
    expect(estado).toMatchObject({ cabecera: PLANTILLA.cabecera, cifra: "", detalle: "", compacto: "", pildoras: [], botones: [] });
    expect(a.aps(0)["dismissal-date"]).toBe((vence + MIN) / 1000 - 3600);
  });

  it("si el permiso tardío falla por algo pasajero y lo termina el cron, sigue contando como tarde", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence, apnsFalso().send);
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, vence + MIN, apnsFalso({ [ACTIVIDAD]: respuesta(503) }).send);
    expect(await cierre(env)).toBe("sin_permiso");
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence + 2 * MIN, apnsFalso().send);
    expect(await cierre(env)).toBe("enviado_tarde");
  });

  it("el cron que asienta sin_permiso a la vez que llega el permiso no pisa lo que hizo el permiso", async () => {
    const { env } = await conTarjetaAbierta();
    await guardado.asentarCierre(env, SUB, DRAFT_ID, "enviado_tarde");
    await guardado.asentarCierre(env, SUB, DRAFT_ID, "sin_permiso");
    expect(await cierre(env)).toBe("enviado_tarde");
  });

  it("con permiso pero APNs lo rechaza: fallido; mientras se reintenta, nada", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence, apnsFalso({ [ACTIVIDAD]: respuesta(503) }).send);
    expect(await cierre(env)).toBeNull();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, vence + MIN, apnsFalso({ [ACTIVIDAD]: respuesta(410, "Unregistered") }).send);
    expect(await cierre(env)).toBe("fallido");
  });

  it("una usada no cuenta como cierre, aunque el cron termine de retirarla de otro teléfono", async () => {
    const { env } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    await guardado.marcarUsada(env, SUB, DRAFT_ID, "guardado", AHORA + MIN);
    const a = apnsFalso();
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 2 * MIN, a.send);
    expect(a.eventos()).toEqual(["end"]);
    expect(await cierre(env)).toBeNull();
  });

  it("sin la migración 0012 aplicada, el cierre y el aviso salen igual", async () => {
    const { env } = await conTarjetaAbierta({ canales: false });
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    const a = apnsFalso();
    expect(await tarjeta.cerrarTarjetasCorreoVencidas(env, vence, a.send)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0 });
    expect(a.eventos()).toEqual(["end", "aviso"]);
  });

  it("sin los textos del teléfono, el estado sigue siendo legible", async () => {
    const { env } = makeEnv();
    const estado = JSON.parse(await tarjeta.estadoAlRetirar(env, SUB, DRAFT_ID, JSON.stringify(GASTO))) as Record<string, unknown>;
    expect(Object.keys(estado).sort()).toEqual(Object.keys(contrato.estadoTarjetaCorreo(DRAFT_ID, GASTO, PLANTILLA)).sort());
    expect(estado).toMatchObject({ cabecera: "Yala", cifra: "" });
  });
});

describe("por canal de difusión (YAL-761)", () => {
  const vence = AHORA + 5 * MIN;
  const CANAL = "dHN0LXNyY2gtY2hubA==";
  const OK = { ok: true, status: 200, host: "h", ms: 1 };
  const mal = (status: number | undefined, reason?: string) => ({ ok: false, status, reason, host: "h", ms: 1, ...(status ? {} : { transportError: "x" }) });
  type R = ReturnType<typeof mal> | typeof OK;

  /** Un Apple de mentira que guarda sus canales por entorno, y apunta los `end` que recibe. */
  function apple(falla: { crear?: () => R | null; enviar?: () => R | null; borrar?: () => R | null; listar?: () => R | null } = {}) {
    const vivos = { sandbox: new Set<string>(), produccion: new Set<string>() };
    const de = (sandbox: boolean) => (sandbox ? vivos.sandbox : vivos.produccion);
    const ends: EnvioPorCanal[] = [];
    let n = 0;
    const canales: CanalesApns = {
      crear: vi.fn(async (_e, o) => {
        const f = falla.crear?.();
        if (f) return f;
        const canalId = n++ === 0 ? CANAL : `${CANAL}${n}`;
        de(o.sandbox).add(canalId);
        return { ...OK, status: 201, canalId };
      }),
      enviar: vi.fn(async (_e, e) => {
        ends.push(e);
        return falla.enviar?.() ?? (de(e.sandbox).has(e.canalId) ? OK : mal(400, "ChannelNotRegistered"));
      }),
      borrar: vi.fn(async (_e, o) => {
        const f = falla.borrar?.();
        if (f) return f;
        return de(o.sandbox).delete(o.canalId) ? { ...OK, status: 204 } : mal(400, "ChannelNotRegistered");
      }),
      listar: vi.fn(async (_e, o) => falla.listar?.() ?? { ...OK, canales: [...de(o.sandbox)] }),
    };
    return { canales, vivos, ends };
  }

  function conCanal(opts?: Parameters<typeof makeEnv>[0]) {
    const m = makeEnv(opts);
    (m.env as unknown as Record<string, string>).LIVEACTIVITY_CORREO_CANAL = "on";
    return m;
  }

  async function abierta(ap = apple(), opts?: Parameters<typeof makeEnv>[0]) {
    const m = conCanal(opts);
    await registrarInicio(m.env);
    await registrarInicio(m.env, INICIO_B);
    await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
    const a = apnsFalso();
    expect(await tarjeta.abrirTarjetaCorreo(m.env, SUB, DRAFT_ID, GASTO, AHORA, a.send, undefined, ap.canales)).toBe(true);
    return { ...m, ...ap, a };
  }
  const cron = (env: Env, now: number, a: ReturnType<typeof apnsFalso>, canales: CanalesApns) =>
    tarjeta.cerrarTarjetasCorreoVencidas(env, now, a.send, undefined, canales);

  it("apagada, el push de inicio es byte a byte el de siempre y no se llama a los canales", async () => {
    const pedir = async (bandera?: string) => {
      const { env } = makeEnv();
      if (bandera) (env as unknown as Record<string, string>).LIVEACTIVITY_CORREO_CANAL = bandera;
      await registrarInicio(env);
      const a = apnsFalso();
      const ap = apple();
      await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send, undefined, ap.canales);
      expect(ap.canales.crear).not.toHaveBeenCalled();
      return JSON.stringify(a.enviados);
    };
    const hoy = await pedir();
    expect(hoy).toContain('"input-push-token":1');
    expect(await pedir("off")).toBe(hoy);
    expect(await pedir("si")).toBe(hoy);
  });

  it("encendida: crea un canal con guardado 1, lo anota antes de abrir, y cada teléfono nace suscrito a él y sin token", async () => {
    const { env } = conCanal();
    await registrarInicio(env);
    await registrarInicio(env, INICIO_B);
    const ap = apple();
    const a = apnsFalso();
    const anotados: (string | null)[] = [];
    const send = async (e: Env, r: ApnsPushRequest) => {
      anotados.push(await guardado.canalDe(env, SUB, DRAFT_ID));
      return a.send(e, r);
    };
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, send, undefined, ap.canales)).toBe(true);
    expect(ap.canales.crear).toHaveBeenCalledTimes(1);
    expect(ap.canales.crear).toHaveBeenCalledWith(env, { sandbox: false, guardado: 1 });
    expect(anotados).toEqual([CANAL, CANAL]);
    const deHoy = contrato.pushDeInicio(DRAFT_ID, GASTO, { token: INICIO_A, sandbox: false, plantilla: PLANTILLA }, AHORA)!;
    const { "input-push-token": _token, ...resto } = (deHoy.payload as { aps: Record<string, unknown> }).aps;
    for (const i of [0, 1]) expect(a.aps(i)).toEqual({ ...resto, "input-push-channel": CANAL });
    // El id no va al registro.
    expect(logs.join("\n")).toContain("porCanal=2");
    expect(logs.join("\n")).not.toContain(CANAL);
  });

  it("si el canal no se puede crear o anotar, la tarjeta se abre con el token, como hoy", async () => {
    for (const r of [mal(400, "CannotCreateChannelConfig"), mal(400, "FeatureNotEnabled"), mal(503), mal(undefined)]) {
      const { a, env, canales } = await abierta(apple({ crear: () => r }));
      expect(a.aps(0)["input-push-token"]).toBe(1);
      expect(a.aps(0)).not.toHaveProperty("input-push-channel");
      expect(await guardado.canalDe(env, SUB, DRAFT_ID)).toBeNull();
      // Y se cierra como hoy.
      await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
      const b = apnsFalso();
      expect(await cron(env, vence, b, canales)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0 });
      expect(b.eventos()).toEqual(["end", "aviso"]);
      expect(canales.enviar).not.toHaveBeenCalled();
    }
    // Sin la migración 0012 no hay dónde anotarlo: el canal recién creado se borra.
    const sin = await abierta(apple(), { canales: false });
    expect(sin.a.aps(0)["input-push-token"]).toBe(1);
    expect(sin.vivos.produccion.size).toBe(0);
  });

  it("si ningún teléfono la abre, el canal se borra y no queda fila", async () => {
    const { env, sqlite } = conCanal();
    await registrarInicio(env);
    const ap = apple();
    const a = apnsFalso({ [INICIO_A]: respuesta(410, "Unregistered") });
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send, undefined, ap.canales)).toBe(false);
    expect(ap.vivos.produccion.size).toBe(0);
    expect(fila(sqlite)).toBeUndefined();
  });

  it("a los 5 minutos: un solo end al canal sin ningún token, el aviso una vez, y el canal borrado", async () => {
    const { env, sqlite, canales, vivos, ends } = await abierta();
    const a = apnsFalso();
    expect(await cron(env, vence - 1, a, canales)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0, canales: 1 });
    expect(ends).toEqual([]);

    expect(await cron(env, vence, a, canales)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0 });
    expect(a.eventos()).toEqual(["aviso"]);
    expect(ends).toEqual([
      {
        canalId: CANAL,
        sandbox: false,
        event: "end",
        contentState: contrato.estadoTarjetaCorreo(DRAFT_ID, GASTO, PLANTILLA),
        timestamp: vence / 1000,
        dismissalDate: vence / 1000 - 3600,
        expirationSeconds: 8 * 3600,
      },
    ]);
    expect(vivos.produccion.size).toBe(0);
    expect(fila(sqlite)).toMatchObject({ canal_id: null, cierre: "enviado", cerrada_en: vence });

    // Nada se repite ni se cuenta dos veces.
    expect(await cron(env, vence + MIN, a, canales)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 });
    expect(ends).toHaveLength(1);
    expect(a.eventos()).toEqual(["aviso"]);
  });

  it("dos crons a la vez, o el cron y quien la usa, mandan un solo end", async () => {
    const x = await abierta();
    const a = apnsFalso();
    const [r1, r2] = await Promise.all([cron(x.env, vence, a, x.canales), cron(x.env, vence, a, x.canales)]);
    expect(x.ends).toHaveLength(1);
    expect(r1.cerradas + r2.cerradas).toBe(1);

    const y = await abierta();
    await Promise.all([cron(y.env, vence, a, y.canales), usarTarjeta(y.env, SUB, DRAFT_ID, "guardado", vence, a.send, y.canales)]);
    expect(y.ends).toHaveLength(1);
    expect(y.vivos.produccion.size).toBe(0);
  });

  it("al guardarla desde un teléfono: un end al canal en el acto, sin aviso después", async () => {
    const { env, sqlite, canales, vivos, ends } = await abierta();
    const a = apnsFalso();
    expect(await usarTarjeta(env, SUB, DRAFT_ID, "guardado", AHORA + MIN, a.send, canales)).toBe(true);
    expect(ends).toHaveLength(1);
    expect(ends[0]).toMatchObject({ event: "end", dismissalDate: (AHORA + MIN) / 1000 - 3600 });
    expect(vivos.produccion.size).toBe(0);
    await cron(env, vence, a, canales);
    expect(ends).toHaveLength(1);
    expect(a.eventos()).toEqual([]);
    expect(fila(sqlite)).toMatchObject({ canal_id: null, cierre: null, resultado: "guardado" });
  });

  it("si el end falla por algo pasajero, el cron lo reintenta: también en una ya usada, que no tiene ningún token", async () => {
    let caido: R | null = mal(503);
    const x = await abierta(apple({ enviar: () => caido }));
    const a = apnsFalso();
    expect(await cron(x.env, vence, a, x.canales)).toEqual({ cerradas: 0, avisos: 1, reintentar: 1, sinPermiso: 0, canales: 1 });
    expect(x.vivos.produccion.size).toBe(1);
    expect(fila(x.sqlite)).toMatchObject({ cierre: null, cerrada_en: null, canal_id: CANAL });
    caido = null;
    expect(await cron(x.env, vence + MIN, a, x.canales)).toEqual({ cerradas: 1, avisos: 0, reintentar: 0, sinPermiso: 0 });
    expect(fila(x.sqlite)).toMatchObject({ cierre: "enviado", canal_id: null });

    caido = mal(undefined);
    const y = await abierta(apple({ enviar: () => caido }));
    const b = apnsFalso();
    await usarTarjeta(y.env, SUB, DRAFT_ID, "editado", AHORA + MIN, b.send, y.canales);
    expect(y.vivos.produccion.size).toBe(1);
    caido = null;
    await cron(y.env, AHORA + 2 * MIN, b, y.canales);
    expect(y.ends).toHaveLength(2);
    expect(y.vivos.produccion.size).toBe(0);
    expect(b.eventos()).toEqual([]);
  });

  it("pasados 30 minutos deja de reintentar, queda fallido y el canal se limpia", async () => {
    const { env, sqlite, canales, vivos } = await abierta(apple({ enviar: () => mal(503) }));
    const a = apnsFalso();
    await cron(env, vence, a, canales);
    const tarde = vence + 30 * MIN;
    expect(await cron(env, tarde, a, canales)).toMatchObject({ reintentar: 0, canales: 1 });
    expect(fila(sqlite)).toMatchObject({ cierre: "fallido", cerrada_en: tarde });
    await cron(env, tarde + 5 * MIN, a, canales);
    expect(canales.enviar).toHaveBeenCalledTimes(2);
    expect(vivos.produccion.size).toBe(0);
  });

  it("si el canal ya no existe, se da por terminada sin reintentar", async () => {
    const { env, sqlite, canales, vivos } = await abierta();
    vivos.produccion.clear();
    const a = apnsFalso();
    expect(await cron(env, vence, a, canales)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0 });
    expect(fila(sqlite)).toMatchObject({ canal_id: null, cierre: "fallido" });
    await cron(env, vence + MIN, a, canales);
    expect(canales.enviar).toHaveBeenCalledTimes(1);
  });

  it("un canal que no se pudo borrar se reintenta, sin repetir el end, y se ve en el registro", async () => {
    let roto = true;
    const { env, canales, vivos, ends } = await abierta(apple({ borrar: () => (roto ? mal(503) : null) }));
    const a = apnsFalso();
    expect(await cron(env, vence, a, canales)).toEqual({ cerradas: 1, avisos: 1, reintentar: 0, sinPermiso: 0, canales: 1 });
    expect(logs.some((l) => l.endsWith("reintentar=0 canales=1"))).toBe(true);
    roto = false;
    // Antes del margen no se toca: otro Worker podría estar a mitad de un cierre.
    await cron(env, vence + 4 * MIN, a, canales);
    expect(vivos.produccion.size).toBe(1);
    // También con la bandera ya apagada: es un canal de antes.
    (env as unknown as Record<string, string>).LIVEACTIVITY_CORREO_CANAL = "off";
    expect(await cron(env, vence + 5 * MIN, a, canales)).toEqual({ cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 });
    expect(vivos.produccion.size).toBe(0);
    expect(ends).toHaveLength(1);
  });

  it("la limpieza no borra el canal de una tarjeta que se está cerrando", async () => {
    const { env, canales, vivos } = await abierta();
    await guardado.reclamar(env, SUB, DRAFT_ID, "cerrada_en", vence);
    await cron(env, vence, apnsFalso(), canales);
    expect(canales.borrar).not.toHaveBeenCalled();
    expect(vivos.produccion.size).toBe(1);
  });

  it("si la bandera se apaga con la tarjeta abierta, se cierra igual por su canal", async () => {
    const { env, canales, ends } = await abierta();
    (env as unknown as Record<string, string>).LIVEACTIVITY_CORREO_CANAL = "off";
    expect(await cron(env, vence, apnsFalso(), canales)).toMatchObject({ cerradas: 1, sinPermiso: 0 });
    expect(ends).toHaveLength(1);
  });

  it("una cuenta con un build de desarrollo y uno de la tienda: el canal es de producción y el otro va por token", async () => {
    const { env, sqlite } = conCanal();
    await registrarInicio(env, INICIO_A);
    await guardado.guardarTokenInicio(env, SUB, INICIO_B, true, PLANTILLA, AHORA);
    const ap = apple();
    const a = apnsFalso();
    await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send, undefined, ap.canales);
    expect(a.aps(0)["input-push-channel"]).toBe(CANAL);
    expect(a.aps(1)["input-push-token"]).toBe(1);
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, guardado.canalParaGuardar({ canalId: ACTIVIDAD, sandbox: true }), AHORA, a.send);
    const b = apnsFalso();
    expect(await cron(env, vence, b, ap.canales)).toMatchObject({ cerradas: 1 });
    expect(ap.ends).toHaveLength(1);
    expect(b.enviados[0]).toMatchObject({ deviceToken: ACTIVIDAD, sandbox: true });
    expect(fila(sqlite)).toMatchObject({ cierre: "enviado" });
  });

  it("solo builds de desarrollo: el canal es de sandbox, y se cierra y se borra en sandbox", async () => {
    const { env, sqlite } = conCanal();
    await guardado.guardarTokenInicio(env, SUB, INICIO_A, true, PLANTILLA, AHORA);
    const ap = apple();
    await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, apnsFalso().send, undefined, ap.canales);
    expect(fila(sqlite)).toMatchObject({ canal_id: `sandbox:${CANAL}` });
    await cron(env, vence, apnsFalso(), ap.canales);
    expect(ap.ends[0]).toMatchObject({ canalId: CANAL, sandbox: true });
    expect(ap.vivos.sandbox.size).toBe(0);
  });

  it("si solo la abrió un teléfono con token, el canal sin nadie se borra y no cuenta como cierre", async () => {
    const { env, sqlite } = conCanal();
    await registrarInicio(env, INICIO_A);
    await guardado.guardarTokenInicio(env, SUB, INICIO_B, true, PLANTILLA, AHORA);
    const ap = apple();
    const a = apnsFalso({ [INICIO_A]: respuesta(400, "BadDeviceToken") });
    expect(await tarjeta.abrirTarjetaCorreo(env, SUB, DRAFT_ID, GASTO, AHORA, a.send, undefined, ap.canales)).toBe(true);
    expect(ap.vivos.produccion.size).toBe(0);
    expect(await cron(env, vence, apnsFalso(), ap.canales)).toMatchObject({ cerradas: 0, sinPermiso: 1 });
    expect(fila(sqlite)).toMatchObject({ cierre: "sin_permiso" });
  });

  describe("la limpieza diaria", () => {
    const HORA = Date.parse("2026-12-18T09:17:00Z");
    const diaria = (env: Env, canales: CanalesApns, now = HORA, esperar = async () => {}) =>
      tarjeta.limpiarCanalesHuerfanos(env, now, canales, esperar);

    it("borra solo los que no son de ninguna tarjeta, en los dos entornos", async () => {
      const { env, canales, vivos } = await abierta();
      vivos.produccion.add("aHVlcmZhbm8=");
      // El mismo id en el otro entorno es otro canal.
      vivos.sandbox.add(CANAL);
      expect(await diaria(env, canales)).toBe(2);
      expect([...vivos.produccion]).toEqual([CANAL]);
      expect([...vivos.sandbox]).toEqual([]);
    });

    it("corre una vez al día y solo con la bandera encendida", async () => {
      const { env, canales } = await abierta();
      let veces = 0;
      for (let m = 0; m < 24 * 60; m++) if ((await diaria(env, canales, HORA + m * MIN)) !== null) veces++;
      expect(veces).toBe(1);
      (env as unknown as Record<string, string>).LIVEACTIVITY_CORREO_CANAL = "off";
      expect(await diaria(env, canales)).toBeNull();
    });

    it("no toca el canal de una tarjeta que se abre mientras corre", async () => {
      const { env, canales, vivos } = await abierta();
      const otro = DRAFT_ID.replace(/1$/, "2");
      vivos.produccion.add("bnVldm8=");
      await guardado.crearFila(env, SUB, otro, GASTO, AHORA, vence);
      // Apple ya lo lista; se anota en D1 un instante después.
      expect(await diaria(env, canales, HORA, async () => void (await guardado.guardarCanal(env, SUB, otro, "bnVldm8=")))).toBe(0);
      expect(vivos.produccion.size).toBe(2);
    });

    it("si la lista o D1 no se pueden leer, no borra nada", async () => {
      const x = await abierta(apple({ listar: () => mal(503) }));
      expect(await diaria(x.env, x.canales)).toBe(0);
      const y = await abierta();
      y.sqlite.exec("DROP TABLE correo_tarjeta");
      expect(await diaria(y.env, y.canales)).toBe(0);
      expect(x.canales.borrar).not.toHaveBeenCalled();
      expect(y.canales.borrar).not.toHaveBeenCalled();
    });

    it("si Apple frena, para y sigue otro día", async () => {
      const { env, canales, vivos } = await abierta(apple({ borrar: () => mal(429, "TooManyRequests") }));
      for (const c of ["YQ==", "Yg==", "Yw=="]) vivos.produccion.add(c);
      expect(await diaria(env, canales)).toBe(0);
      expect(canales.borrar).toHaveBeenCalledTimes(1);
    });
  });
});

describe("las rutas", () => {
  it("inicio-token guarda el token con su plantilla 60 días y dice si está encendida", async () => {
    const { env, store } = makeEnv();
    const body = { token: INICIO_A.toUpperCase(), sandbox: true, plantilla: { ...PLANTILLA, sobra: "x", monedaPrincipal: "pen" } };
    expect(await post(env, "inicio-token", body)).toEqual({ status: 200, json: { ok: true, encendido: true } });
    expect([...store.entries()].map(([k, v]) => [k, v.ttl])).toEqual([[`latinicio:${SUB}:${INICIO_A}`, 60 * 24 * 3600]]);
    expect(await guardado.listarTokensInicio(env, SUB)).toEqual([
      { token: INICIO_A, sandbox: true, plantilla: { ...PLANTILLA, monedaPrincipal: "PEN" } },
    ]);
    const apagada = makeEnv({ encendida: false });
    expect((await post(apagada.env, "inicio-token", body)).json).toEqual({ ok: true, encendido: false });
    expect(apagada.store.size).toBe(1);
  });

  it("como mucho 10 tokens por cuenta: se van los más viejos, no los de otra", async () => {
    const { env } = makeEnv();
    await registrarInicio(env, INICIO_B, OTRO);
    // El primero va el último en orden alfabético: lo que manda es la fecha.
    for (let i = 0; i < 12; i++) await guardado.guardarTokenInicio(env, SUB, `${(99 - i).toString()}`.repeat(10), false, PLANTILLA, AHORA + i);
    const quedan = (await guardado.listarTokensInicio(env, SUB)).map((t) => t.token.slice(0, 2));
    expect(quedan).toEqual(["88", "89", "90", "91", "92", "93", "94", "95", "96", "97"]);
    expect(await guardado.listarTokensInicio(env, OTRO)).toHaveLength(1);
  });

  it("rechaza cuerpos inválidos o enormes", async () => {
    const { env, store } = makeEnv();
    const bien = { token: INICIO_A, sandbox: false, plantilla: PLANTILLA };
    const malos: [string, unknown, number][] = [
      ["inicio-token", "{", 400],
      ["inicio-token", [], 400],
      ["inicio-token", { ...bien, token: "zz" }, 400],
      ["inicio-token", { ...bien, sandbox: "no" }, 400],
      ["inicio-token", { ...bien, plantilla: undefined }, 400],
      ["inicio-token", { ...bien, plantilla: { ...PLANTILLA, titulo: "" } }, 400],
      ["inicio-token", { ...bien, plantilla: { ...PLANTILLA, titulo: "x".repeat(301) } }, 400],
      ["inicio-token", { ...bien, plantilla: { ...PLANTILLA, mascota: 1 } }, 400],
      ["inicio-token", { ...bien, relleno: "x".repeat(17_000) }, 413],
      ["actividad-token", { draftId: "x", token: ACTIVIDAD, sandbox: false }, 400],
      ["actividad-token", { draftId: DRAFT_ID, token: ACTIVIDAD }, 400],
      ["usada", { draftId: DRAFT_ID, resultado: "otro" }, 400],
      ["usada", { resultado: "guardado" }, 400],
    ];
    for (const [ruta, body, status] of malos) expect((await post(env, ruta, body)).status, JSON.stringify(body).slice(0, 60)).toBe(status);
    expect(store.size).toBe(0);
  });

  it("con la bandera apagada, las otras dos no tocan D1 (la migración puede no estar)", async () => {
    const { env } = makeEnv({ encendida: false, migrada: false });
    expect(await post(env, "actividad-token", { draftId: DRAFT_ID, token: ACTIVIDAD, sandbox: false })).toEqual({ status: 200, json: { ok: false } });
    expect(await post(env, "usada", { draftId: DRAFT_ID, resultado: "guardado" })).toEqual({ status: 200, json: { ok: false } });
  });

  it("borrar la cuenta se lleva las tarjetas y los tokens, y sin la migración no se cae", async () => {
    const { env, sqlite, store } = await conTarjetaAbierta();
    await tarjeta.registrarActividad(env, SUB, DRAFT_ID, ACTIVIDAD, AHORA, apnsFalso().send);
    await registrarInicio(env, INICIO_B, OTRO);
    await deleteMailData(env, SUB);
    expect(fila(sqlite)).toBeUndefined();
    expect(tokensActividad(sqlite)).toEqual([]);
    expect([...store.keys()]).toEqual([`latinicio:${OTRO}:${INICIO_B}`]);
    const viejo = makeEnv({ migrada: false });
    await registrarInicio(viejo.env);
    await deleteMailData(viejo.env, SUB);
    expect(viejo.store.size).toBe(0);
  });
});

describe("el correo del banco de punta a punta", () => {
  const LECTURA = {
    isTransaction: true,
    kind: "expense" as "expense" | "income",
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
  };

  async function llega(env: Env, a: ReturnType<typeof apnsFalso>, o: { kind?: "expense" | "income"; id?: string; applePay?: string } = {}) {
    const { sendBankMailNotice } = await import("../src/mail/notify");
    const { address } = { address: await getOrCreateAddress(env, SUB) };
    const texto = `From: banco@example.com\r\nMessage-ID: <${o.id ?? "1"}@example.com>\r\nSubject: Aviso\r\n\r\nConsumo`;
    const raw = new TextEncoder().encode(texto);
    return processIncomingMail(
      { to: `auto+${address.code}@yalainbox.com`, rawSize: raw.length, raw: async () => raw.buffer as ArrayBuffer, setReject: () => undefined },
      env,
      {
        now: () => AHORA,
        context: async () => null,
        read: async () => ({ ok: true, reading: { ...LECTURA, kind: o.kind ?? "expense" } }) as never,
        ...(o.applePay ? { applePay: async () => o.applePay!, liveActivity: async () => undefined } : {}),
        tarjeta: (e, u, d, p, n) => tarjeta.abrirTarjetaCorreo(e, u, d, p, n, a.send),
        notify: async (e, u, d, p) => (await sendBankMailNotice(e, u, d, p, a.send)).delivered,
      },
    );
  }

  async function montar(opts?: Parameters<typeof makeEnv>[0]) {
    const m = makeEnv(opts);
    await registrarInicio(m.env);
    await rememberMailPushToken(m.env, SUB, AVISO_TOKEN, "ios-prod");
    return { ...m, a: apnsFalso() };
  }

  it("gasto: la tarjeta ahora, el aviso solo a los 5 minutos", async () => {
    const { env, a, sqlite } = await montar();
    expect(await llega(env, a)).toBe("draft");
    expect(a.eventos()).toEqual(["start"]);
    expect(sqlite.prepare("SELECT id FROM mail_drafts").get()).toEqual({ id: fila(sqlite)!.draft_id });
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["start", "aviso"]);
  });

  it("bandera apagada: el aviso de hoy en el acto, con la categoría", async () => {
    const { env, a } = await montar({ encendida: false, migrada: false });
    await llega(env, a);
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0)).toMatchObject({ category: BANK_MAIL_EXPENSE_CATEGORY, "mutable-content": 1 });
  });

  it("APNs rechaza el start: el aviso en el acto y ninguno más tarde", async () => {
    const { env } = await montar();
    const a = apnsFalso({ [INICIO_A]: respuesta(410, "Unregistered") });
    await llega(env, a);
    await tarjeta.cerrarTarjetasCorreoVencidas(env, AHORA + 5 * MIN, a.send);
    expect(a.eventos()).toEqual(["start", "aviso"]);
  });

  it("ingreso: el aviso de hoy, sin categoría ni sugerencia", async () => {
    const { env, a } = await montar();
    await llega(env, a, { kind: "income" });
    expect(a.eventos()).toEqual(["aviso"]);
    expect(a.aps(0)).not.toHaveProperty("category");
    expect((a.enviados[0].payload as { yala: object }).yala).not.toHaveProperty("sugerencia");
  });

  it("ya avisado por Apple Pay, o segundo correo del mismo pago: ni tarjeta ni aviso", async () => {
    const { env, a } = await montar();
    await llega(env, a, { applePay: "applepay:x" });
    expect(a.eventos()).toEqual([]);
    const otro = await montar();
    await llega(otro.env, otro.a, { id: "1" });
    await llega(otro.env, otro.a, { id: "2" });
    expect(otro.a.eventos()).toEqual(["start"]);
  });
});

describe("el aviso del gasto", () => {
  it("lleva la cuenta y la categoría de fiar para la ficha, y el resto igual que antes", () => {
    const p = bankMailPushPayload(DRAFT_ID, { ...GASTO, suggested_subcategory_confidence: 0.4 }) as { aps: object; yala: Record<string, unknown> };
    expect(p.yala.sugerencia).toEqual({ cuenta: "PRUEBA Cuenta", categoria: null });
    expect(Object.keys(p.aps).sort()).toEqual(["alert", "category", "content-available", "mutable-content", "sound", "thread-id"]);
    expect(Object.keys(p.yala).sort()).toEqual(["kind", "mailDraftId", "match", "sugerencia"]);
  });
});

describe("wrangler.toml", () => {
  // Nació apagada; se encendió en staging y producción con el despliegue del 18-dic-2026 y el repo lo refleja (YAL-629).
  // La de Apple Pay por push sigue apagada: encender una no enciende la otra.
  // La de canales entra apagada en los dos: en staging falta medirla (`/v1/debug/canales`) y en producción, la QA (YAL-761).
  it("encendida en los dos entornos, la de Apple Pay y la de canales siguen apagadas, y los dos tienen el cron de cada minuto", () => {
    const toml = readFileSync(new URL("../wrangler.toml", import.meta.url), "utf8");
    const seccion = (nombre: string) => toml.split(`\n[${nombre}]\n`)[1].split(/\n\[/)[0];
    for (const s of ["vars", "env.production.vars"]) {
      expect(seccion(s)).toMatch(/^LIVEACTIVITY_CORREO = "on"$/m);
      expect(seccion(s)).toMatch(/^LIVEACTIVITY_PUSH = "off"$/m);
      expect(seccion(s)).toMatch(/^LIVEACTIVITY_CORREO_CANAL = "off"$/m);
    }
    for (const s of ["triggers", "env.production.triggers"]) expect(seccion(s)).toContain('crons = ["* * * * *"]');
  });
});
