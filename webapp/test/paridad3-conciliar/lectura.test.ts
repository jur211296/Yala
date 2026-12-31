/**
 * CTA-09: las fotos y los PDF escaneados de un estado de cuenta los lee la IA. Con el permiso de la cuenta, con su cupo, página a página
 * y sin guardar nada. La IA es un doble; Supabase, el de `fakes.ts`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { lecturaDePagina, REGLAS_DE_CUOTAS, type AIGatewayBinding, type WebAIResult, type WebChatInput } from "../../src/worker/ia";
import { makeReaderVerifier } from "../../src/worker/verify";
import { filasDeLaLectura } from "../../src/client/app/conciliadorCuotas";
import { esEscaneo } from "../../src/client/app/estadoDeCuentaPdf";
import { aLienzo, juntarPaginas, leerFotos, type LecturaDePagina } from "../../src/client/app/lecturaConIA";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

const PERIODO = { desde: "2026-11-01", hasta: "2026-11-30" };
const JPEG = `data:image/jpeg;base64,${Buffer.from([0xff, 0xd8, 0xff, 0xe0, ...new Array(200).fill(1)]).toString("base64")}`;
const PAGINA = {
  imageType: "list",
  confidence: { amount: 1, date: 1, merchant: 1 },
  transactions: [
    { amount: -55, date: "2026-11-06", merchant: "Wong", note: "WONG BENAVIDES", currency: "PEN" },
    { amount: 0, date: "2026-11-07", merchant: "Nada" },
    { amount: -20, date: "ayer", merchant: "Tambo", note: "" },
  ],
  installments: [{ purchaseDate: "2026-09-14", merchant: "Hiraoka", originalAmount: 1200, current: 2, total: 6, principal: 200, interest: 12.5, monthlyAmount: 212.5, currency: "PEN" }],
};

async function montar(prefs: Record<string, string>, r: WebAIResult = { ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content: JSON.stringify(PAGINA) } }] } }) {
  const sb = await FakeSupabase.create();
  const llamadas: WebChatInput[] = [];
  const ia = { runChatTask: async (_t: string, l: WebChatInput) => (llamadas.push(l), r), runTranscriptionTask: async () => ({ ok: false, error: "invalid" }) } as unknown as AIGatewayBinding;
  const env = makeEnv({ GATEWAY_WEB_AI: ia });
  const ahora = Date.parse("2027-01-15T20:00:00Z");
  sb.now = () => ahora / 1000;
  const ana = sb.addUser({ email: "ana@yala.test", kind: "complete" });
  sb.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...prefs }).map(([key, value]) => ({ key, value })));
  const app = createApp({ fetcher: sb.fetcher, verify: makeReaderVerifier(env, sb.jwks), appVerify: makeAppVerifier(env, sb.jwks), nowSec: () => ahora / 1000, nowMs: () => ahora });
  const b = new Browser((req: Request) => app.fetch(req, env));
  const to = new URL((await b.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } })).headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", sb.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await b.request(back.toString());
  const raw = JSON.stringify({ imagen: JPEG, zona: "America/Lima" });
  const res = await b.request("/api/ia/estado-de-cuenta", { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(raw.length), Origin: BASE } });
  return { status: res.status, cuerpo: (await res.json()) as Record<string, unknown>, llamadas };
}

describe("la ruta del estado de cuenta", () => {
  it("sin el permiso de la cuenta no sale nada hacia la IA", async () => {
    const r = await montar({});
    expect(r.status).toBe(403);
    expect(r.llamadas).toEqual([]);
  });

  it("con permiso, pide la tarea del estado de cuenta (su cupo propio) y devuelve los movimientos y la tabla de cuotas", async () => {
    const r = await montar({ aiDataConsentAccepted: "true" });
    expect(r.status).toBe(200);
    expect(r.llamadas.map((l) => l.task)).toEqual(["statement.read"]);
    expect(r.cuerpo).toEqual({
      movimientos: [
        { dia: "2026-11-06", monto: -55, nombre: "Wong", crudo: "WONG BENAVIDES", moneda: "PEN" },
        { dia: null, monto: -20, nombre: "Tambo", crudo: "Tambo", moneda: null },
      ],
      cuotas: [{ fechaCompra: "2026-09-14", comercio: "Hiraoka", original: 1200, numero: 2, de: 6, capital: 200, interes: 12.5, delMes: 212.5, moneda: "PEN" }],
    });
  });

  it("las reglas de la tabla de cuotas son las del iPhone, letra por letra", () => {
    const swift = readFileSync(new URL("../../../Yala/App/Services/ImageVision/ImageVisionService.swift", import.meta.url), "utf8");
    const suyas = /static let installmentRules = """\n([\s\S]*?)\n    """/.exec(swift)![1]!;
    expect(REGLAS_DE_CUOTAS).toBe(suyas.replace(/^ {4}/gm, "").replace(/\\\n/g, ""));
  });

  it("una respuesta que no es una lectura no pasa por buena", () => {
    expect([lecturaDePagina("hola"), lecturaDePagina({})]).toEqual([null, null]);
    expect(lecturaDePagina({ imageType: "unknown", transactions: PAGINA.transactions })).toEqual({ movimientos: [], cuotas: [] });
  });
});

describe("de las páginas a las filas del banco", () => {
  const pagina = (o: Partial<LecturaDePagina>): LecturaDePagina => ({ movimientos: [], cuotas: [], ...o });
  const mov = (dia: string | null, monto: number, nombre: string, moneda: string | null = null) => ({ dia, monto, nombre, crudo: nombre, moneda });

  it("lee todas; con una caída, las demás siguen, y volver a leer pide solo esa", async () => {
    const pedidas: string[] = [];
    let falla = true;
    const leer = async (f: string) => {
      pedidas.push(f);
      if (f === "b" && falla) throw new Error("x");
      return pagina({ movimientos: [mov("2026-11-02", -1, f)] });
    };
    const opciones = { fotos: ["a", "b", "c", null], leer, error: () => "no_disponible", corta: () => false };
    const primera = await leerFotos(opciones);
    expect(primera.map((p) => p.ok)).toEqual([true, false, true, false]);
    falla = false;
    const segunda = await leerFotos({ ...opciones, antes: primera });
    expect(segunda.map((p) => p.ok)).toEqual([true, true, true, false]);
    expect(pedidas).toEqual(["a", "b", "c", "b"]);
  });

  it("sin cupo no se piden las que faltan", async () => {
    let n = 0;
    const r = await leerFotos({ fotos: ["1", "2", "3", "4", "5", "6"], leer: async () => (n++, Promise.reject(new Error("dia"))), error: () => "dia", corta: (e) => e === "dia" });
    expect(n).toBeLessThanOrEqual(3);
    expect(r).toHaveLength(6);
    expect(r.every((p) => !p.ok && p.error === "dia")).toBe(true);
  });

  it("la moneda que el documento escribe una vez vale para todo; con dos, no se inventa", () => {
    const una = juntarPaginas([{ ok: true, lectura: pagina({ movimientos: [mov("2026-11-02", -1, "a", "USD")] }) }, { ok: true, lectura: pagina({ movimientos: [mov("2026-11-03", -2, "b")] }) }]);
    expect(una.movimientos.map((m) => m.moneda)).toEqual(["USD", "USD"]);
    const dos = juntarPaginas([{ ok: true, lectura: pagina({ movimientos: [mov(null, -1, "a", "USD"), mov(null, -1, "b", "PEN"), mov(null, -1, "c")] }) }]);
    expect(dos.movimientos.map((m) => m.moneda)).toEqual(["USD", "PEN", null]);
  });

  it("la cuota que está en los movimientos y en la tabla entra una vez, con lo que dice la tabla", () => {
    const l = lecturaDePagina({ ...PAGINA, transactions: [{ amount: -212.5, date: "2026-11-10", merchant: "Hiraoka", note: "HIRAOKA CUOTA 02/06" }] })!;
    const filas = filasDeLaLectura(l.movimientos, l.cuotas, PERIODO, true);
    expect(filas).toHaveLength(1);
    expect(filas[0]).toMatchObject({ monto: -212.5, cuota: { numero: 2, de: 6, montoOriginal: 1200, interes: 12.5 } });
  });
});

describe("una página escaneada, como foto", () => {
  const punto = ([a, b, c, d, e, f]: number[], x: number, y: number) => [a! * x + c! * y + e!, b! * x + d! * y + f!].map((v) => Math.round(v) + 0);
  it.each([
    // La esquina de arriba a la izquierda de la hoja queda donde la enseña cada giro.
    [0, [100, 200], [0, 0]],
    [90, [200, 100], [200, 0]],
    [180, [100, 200], [100, 200]],
    [270, [200, 100], [0, 100]],
  ] as const)("con giro %i", (giro, [ancho, alto], esquina) => {
    const l = aLienzo({ caja: [10, 20, 110, 220], giro }, 200);
    expect([l.ancho, l.alto]).toEqual([ancho, alto]);
    expect(punto(l.matriz, 10, 220)).toEqual(esquina);
  });

  it("un logo no es un escaneo", () => {
    const con = (w: number, h: number) => ({ numero: 1, caja: [0, 0, 600, 800] as [number, number, number, number], giro: 0 as const, imagenes: [{ matriz: [w, 0, 0, h, 0, 0] as [number, number, number, number, number, number] }], sinAbrir: [] });
    expect([esEscaneo(con(600, 800)), esEscaneo(con(120, 40))]).toEqual([true, false]);
    // Una imagen que no se puede abrir también cuenta: esa página falta, no está vacía.
    expect(esEscaneo({ caja: [0, 0, 600, 800], imagenes: [], sinAbrir: [[600, 0, 0, 800, 0, 0]] })).toBe(true);
  });
});
