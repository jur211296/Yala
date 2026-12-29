/**
 * Ofertas de Yala Pro (YAL-786): campañas en `/config` y firma de la oferta promocional. Unit OFFLINE: llave de prueba
 * generada aquí, sesión de App Attest acuñada con el secreto del env y el `RateLimiter` de verdad sobre memoria.
 */
import { readFileSync } from "node:fs";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { decodeProtectedHeader, exportPKCS8, generateKeyPair, jwtVerify } from "jose";
import app from "../src/index";
import type { Env } from "../src/env";
import { issueSessionToken } from "../src/attest/session";
import { campanaVigente, campanasPublicadas, leerCampanas } from "../src/ofertasPro/campanas";
import { LIMITE_FIRMAS } from "../src/ofertasPro/ruta";
import { RateLimiter } from "../src/rate_limiter";

const HOY = new Date("2027-01-03T12:00:00Z");
const CAMPANA = {
  id: "prueba-ano-nuevo",
  title: { es: "Oferta de prueba", en: "Test offer" },
  productId: "com.yala.pro.yearly",
  offerId: "oferta.prueba",
  audience: ["hadPro", "hasPro"],
  moments: ["proPage", "panelNotice"],
  startsOn: "2027-01-01",
  endsOn: "2027-01-06",
  frequencyCap: { maxTimes: 1, perDays: 3 },
};
const { privateKey, publicKey } = await generateKeyPair("ES256", { extractable: true });
const PEM = await exportPKCS8(privateKey);

function limitador() {
  const cubos = new Map<string, RateLimiter>();
  return {
    idFromName: (n: string) => n,
    get(n: string) {
      let l = cubos.get(n);
      if (!l) {
        const m = new Map<string, unknown>();
        const storage = {
          get: async (k: string) => structuredClone(m.get(k)),
          put: async (k: string, v: unknown) => void m.set(k, structuredClone(v)),
        };
        l = new RateLimiter({ storage } as unknown as DurableObjectState, {} as Env);
        cubos.set(n, l);
      }
      const actual = l;
      return { fetch: (url: string, init: RequestInit) => actual.fetch(new Request(url, init)) };
    },
  };
}

function entorno(extra: Partial<Env> = {}): Env {
  return {
    ENVIRONMENT: "staging",
    ENFORCE: "observe",
    APPLE_BUNDLE_IDS: "com.jurgenschmidt.yala.dev",
    JWT_SIGNING_SECRET: "secreto-de-prueba",
    RATE_LIMITER: limitador(),
    PRO_OFFER_CAMPAIGNS: JSON.stringify([CAMPANA]),
    IAP_KEY_ID: "TESTIAPKEY",
    IAP_ISSUER_ID: "57246542-96fe-1a63-e053-0824d011072a",
    IAP_AUTH_KEY: PEM,
    ...extra,
  } as unknown as Env;
}

const PEDIDO = { campaignId: CAMPANA.id, transactionId: "2000000123456789" };

async function pedir(env: Env, body: unknown = PEDIDO, token?: string | null): Promise<Response> {
  const t = token === undefined ? (await issueSessionToken(env, { keyId: "telefono-1", tier: "free" })).token : token;
  return app.request(
    "/v1/pro/offer-signature",
    {
      method: "POST",
      headers: { "content-type": "application/json", ...(t ? { Authorization: `Bearer ${t}` } : {}) },
      body: typeof body === "string" ? body : JSON.stringify(body),
    },
    env,
  );
}

async function error(res: Response): Promise<{ status: number; type: string; code: string }> {
  const { error: e } = (await res.json()) as { error: { type: string; code: string } };
  return { status: res.status, type: e.type, code: e.code };
}

async function publicadas(env: Partial<Env>): Promise<unknown[]> {
  const res = await app.request("/config", { method: "GET" }, env as Env);
  return ((await res.json()) as { pro: { campaigns: unknown[] } }).pro.campaigns;
}

beforeEach(() => void vi.useFakeTimers({ now: HOY, toFake: ["Date"] }));
afterEach(() => void vi.useRealTimers());

describe("POST /v1/pro/offer-signature", () => {
  it("firma la oferta de la campaña con el formato de Apple, verificable con la llave pública", async () => {
    const res = await pedir(entorno());
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe("no-store");
    const { jws, ...resto } = (await res.json()) as { jws: string };
    expect(resto).toEqual({ campaignId: CAMPANA.id, productId: CAMPANA.productId, offerId: CAMPANA.offerId });
    expect(decodeProtectedHeader(jws)).toEqual({ alg: "ES256", kid: "TESTIAPKEY", typ: "JWT" });
    const { payload } = await jwtVerify(jws, publicKey);
    // `toEqual` sobre todo el cuerpo: Apple rechaza la petición si lleva `exp`.
    expect(payload).toEqual({
      iss: "57246542-96fe-1a63-e053-0824d011072a",
      iat: Math.floor(HOY.getTime() / 1000),
      aud: "promotional-offer",
      bid: "com.jurgenschmidt.yala.dev",
      nonce: expect.stringMatching(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/),
      productId: CAMPANA.productId,
      offerIdentifier: CAMPANA.offerId,
      transactionId: PEDIDO.transactionId,
    });
  });

  it("cada firma lleva un nonce distinto", async () => {
    const env = entorno();
    const nonce = async () => (await jwtVerify(((await (await pedir(env)).json()) as { jws: string }).jws, publicKey)).payload.nonce;
    expect(await nonce()).not.toBe(await nonce());
  });

  it("el producto y la oferta salen de la campaña, no de lo que mande la app", async () => {
    const res = await pedir(entorno(), { ...PEDIDO, productId: "com.yala.pro.monthly", offerId: "otra" });
    const { payload } = await jwtVerify(((await res.json()) as { jws: string }).jws, publicKey);
    expect(payload).toMatchObject({ productId: CAMPANA.productId, offerIdentifier: CAMPANA.offerId });
  });

  it("sin sesión de App Attest, o con una inválida, 401 también en observe", async () => {
    expect(await error(await pedir(entorno(), PEDIDO, null))).toMatchObject({ status: 401, type: "yala_attest_required" });
    expect(await error(await pedir(entorno(), PEDIDO, "basura"))).toMatchObject({ status: 401, type: "yala_attest_invalid" });
  });

  it("fuera de campaña no firma: id desconocido, sin campañas, terminada o sin empezar", async () => {
    const cerrada = { status: 403, type: "yala_feature_off", code: "pro_campaign_not_active" };
    expect(await error(await pedir(entorno(), { ...PEDIDO, campaignId: "otra" }))).toEqual(cerrada);
    expect(await error(await pedir(entorno({ PRO_OFFER_CAMPAIGNS: "[]" })))).toEqual(cerrada);
    vi.setSystemTime(new Date("2027-01-07T12:00:00Z"));
    expect(await error(await pedir(entorno()))).toEqual(cerrada);
    vi.setSystemTime(new Date("2026-12-31T09:59:59Z"));
    expect(await error(await pedir(entorno()))).toEqual(cerrada);
  });

  it("sin llave, a medias o mal pegada: 503 «no disponible», y el resto del gateway sigue", async () => {
    const no = { status: 503, type: "yala_unavailable", code: "pro_offers_not_configured" };
    expect(await error(await pedir(entorno({ IAP_AUTH_KEY: undefined })))).toEqual(no);
    expect(await error(await pedir(entorno({ IAP_KEY_ID: "" })))).toEqual(no);
    expect(await error(await pedir(entorno({ IAP_ISSUER_ID: "" })))).toEqual(no);
    expect(await error(await pedir(entorno({ IAP_AUTH_KEY: "no es una llave" })))).toEqual(no);
    expect(await publicadas(entorno({ IAP_AUTH_KEY: undefined }))).toHaveLength(1);
  });

  it("acepta la llave pegada con \\n literales", async () => {
    expect((await pedir(entorno({ IAP_AUTH_KEY: PEM.replace(/\n/g, "\\n") }))).status).toBe(200);
  });

  it("cuerpo inválido: 400", async () => {
    for (const body of ["{", "null", {}, { campaignId: CAMPANA.id }, { ...PEDIDO, transactionId: 12 }, { ...PEDIDO, transactionId: "1; x" }]) {
      expect(await error(await pedir(entorno(), body))).toMatchObject({ status: 400, type: "yala_bad_request" });
    }
  });

  it("límite por dispositivo, aplicado también en observe", async () => {
    const env = entorno();
    for (let i = 0; i < LIMITE_FIRMAS.burstPerMin; i++) expect((await pedir(env)).status).toBe(200);
    expect(await error(await pedir(env))).toMatchObject({ status: 429, type: "yala_quota_burst" });
    const { token } = await issueSessionToken(env, { keyId: "telefono-2", tier: "free" });
    expect((await pedir(env, PEDIDO, token)).status).toBe(200);
  });
});

describe("GET /config · pro.campaigns", () => {
  it("publica la campaña con los campos del contrato y nada más", async () => {
    expect(await publicadas({ PRO_OFFER_CAMPAIGNS: JSON.stringify([{ ...CAMPANA, notaInterna: "x" }]) })).toEqual([CAMPANA]);
  });

  it("calla la programada hasta 24 h antes, la publica y retira la terminada", async () => {
    const env = { PRO_OFFER_CAMPAIGNS: JSON.stringify([CAMPANA]) };
    vi.setSystemTime(new Date("2026-12-20T00:00:00Z"));
    expect(await publicadas(env)).toEqual([]);
    vi.setSystemTime(new Date("2026-12-30T10:00:00Z"));
    expect(await publicadas(env)).toHaveLength(1);
    vi.setSystemTime(new Date("2027-01-07T12:00:00Z"));
    expect(await publicadas(env)).toEqual([]);
  });

  it("sin la var, vacía o rota: ninguna, y /config responde", async () => {
    for (const raw of [undefined, "", "[]", "{", "{}", "null"]) expect(await publicadas({ PRO_OFFER_CAMPAIGNS: raw })).toEqual([]);
  });
});

describe("leerCampanas", () => {
  it("no admite campaña para quien nunca tuvo Pro, ni mezclada con otro público", () => {
    for (const audience of [["neverPro"], ["hadPro", "neverPro"], [], undefined]) {
      const { campanas, descartadas } = leerCampanas(JSON.stringify([{ ...CAMPANA, audience }]));
      expect(campanas).toEqual([]);
      expect(descartadas).toEqual(["campaña 0: audience"]);
    }
  });

  it("descarta entera la que tenga un campo mal y conserva las demás", () => {
    const malas: [string, object][] = [
      ["id", { id: "con espacio" }],
      ["title", { title: { es: "Solo español" } }],
      ["title", { title: { es: "Hola", en: " " } }],
      ["productId", { productId: "com.yala.pro.lifetime" }],
      ["offerId", { offerId: "" }],
      ["moments", { moments: ["splash"] }],
      ["startsOn", { startsOn: "2027-02-30" }],
      ["endsOn", { endsOn: "2027-01-06T00:00:00Z" }],
      ["endsOn", { endsOn: "2026-12-31" }],
      ["frequencyCap", { frequencyCap: undefined }],
      ["frequencyCap", { frequencyCap: { maxTimes: 0, perDays: 3 } }],
    ];
    for (const [campo, cambio] of malas) {
      const { campanas, descartadas } = leerCampanas(JSON.stringify([{ ...CAMPANA, id: "mala", ...cambio }, CAMPANA]));
      expect(descartadas, campo).toEqual([`campaña 0: ${campo}`]);
      expect(campanas.map((c) => c.id)).toEqual([CAMPANA.id]);
    }
    expect(leerCampanas(JSON.stringify([CAMPANA, CAMPANA])).descartadas).toEqual(["campaña 1: id repetido"]);
  });

  it("vigente desde que es startsOn en UTC+14 hasta que acaba endsOn en UTC-12", () => {
    const raw = JSON.stringify([CAMPANA]);
    const en = (iso: string) => campanaVigente(raw, CAMPANA.id, Date.parse(iso)) !== null;
    expect(en("2026-12-31T09:59:59Z")).toBe(false);
    expect(en("2026-12-31T10:00:00Z")).toBe(true);
    expect(en("2027-01-07T11:59:59Z")).toBe(true);
    expect(en("2027-01-07T12:00:00Z")).toBe(false);
  });

  // CAMPANA: del 2027-01-01 al 2027-01-06. En UTC+14 empieza el 31-dic a las 10:00Z; en UTC-12 acaba el 7-ene a las 12:00Z.
  it("/config la publica desde 24 h antes de que empiece en UTC+14 hasta que acaba en UTC-12", () => {
    const raw = JSON.stringify([CAMPANA]);
    const publicada = (iso: string) => campanasPublicadas(raw, Date.parse(iso)).length === 1;
    expect(publicada("2026-12-01T00:00:00Z"), "fuera de la ventana").toBe(false);
    expect(publicada("2026-12-30T09:59:59.999Z"), "un instante antes de la ventana").toBe(false);
    expect(publicada("2026-12-30T10:00:00Z"), "justo en el límite").toBe(true);
    expect(publicada("2026-12-31T10:00:00Z"), "recién empezada en UTC+14").toBe(true);
    expect(publicada("2027-01-03T00:00:00Z"), "vigente").toBe(true);
    expect(publicada("2027-01-07T11:59:59.999Z"), "última hora en UTC-12").toBe(true);
    expect(publicada("2027-01-07T12:00:00Z"), "terminada en todo el mundo").toBe(false);
  });

  it("publicada con antelación, aún no se puede usar", () => {
    const raw = JSON.stringify([CAMPANA]);
    const enLaVentana = Date.parse("2026-12-30T12:00:00Z");
    expect(campanasPublicadas(raw, enLaVentana)).toHaveLength(1);
    expect(campanaVigente(raw, CAMPANA.id, enLaVentana)).toBeNull();
  });

  it("de varias, solo salen la vigente y la que empieza en menos de 24 h", () => {
    const con = (id: string, startsOn: string, endsOn: string) => ({ ...CAMPANA, id, startsOn, endsOn });
    const raw = JSON.stringify([
      con("terminada", "2026-12-01", "2026-12-05"),
      con("vigente", "2026-12-28", "2026-12-31"),
      con("manana", "2027-01-01", "2027-01-06"),
      con("lejana", "2027-01-02", "2027-01-06"),
    ]);
    expect(campanasPublicadas(raw, Date.parse("2026-12-30T10:00:00Z")).map((c) => c.id)).toEqual(["vigente", "manana"]);
  });
});

/** Lo que se despliega, no el parser: mismo motivo que los percents de `config.test.ts`. */
describe("wrangler.toml · campañas de fábrica", () => {
  const TOML = readFileSync(new URL("../wrangler.toml", import.meta.url), "utf8");
  const valor = (seccion: string) => {
    const desde = TOML.indexOf(`\n[${seccion}]\n`);
    const cuerpo = TOML.slice(desde + 1).split(/\n\[/)[0] ?? "";
    return desde < 0 ? undefined : cuerpo.match(/^PRO_OFFER_CAMPAIGNS\s*=\s*('''|')([\s\S]*?)\1/m)?.[2];
  };

  it.each(["vars", "env.production.vars"])("[%s]: ninguna campaña. Publicar una rompe este test a propósito", (seccion) => {
    expect(valor(seccion)).toBe("[]");
  });

  it.each(["vars", "env.production.vars"])("[%s]: nada descartado y dentro de los 5 KB por variable de Cloudflare", (seccion) => {
    const raw = valor(seccion)!;
    expect(leerCampanas(raw).descartadas).toEqual([]);
    expect(new TextEncoder().encode(raw).length).toBeLessThanOrEqual(5000);
  });
});
