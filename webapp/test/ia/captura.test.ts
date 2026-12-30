/**
 * IA de Yala web, parte 8 (YAL-580): apuntar con IA por texto, foto o boleta y voz. Sin red: el binding `GATEWAY_WEB_AI`
 * es un stub que contesta como el gateway y apunta cada llamada. Cero llamadas a proveedores.
 *
 * Lo que fija: las tres rutas (`/api/ia/captura/texto|foto|voz`), lo que viaja al gateway (tarea, prompt con el catálogo
 * por nombre, imagen, audio con su formato), los topes y tipos (texto, MIME y bytes de la foto, formato y tamaño del audio,
 * multipart), la voz como `voice.transcribe` → `text.parse` en ese orden, la normalización de varias propuestas a ids del
 * catálogo (con la red contra la cuenta inventada), los errores de plan y cupo, y lo que la página hace con cada uno.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import {
  CAPTURA_TEXTO_MAX,
  FOTO_MAX_BYTES,
  PROPUESTAS_MAX,
  VOZ_MAX_BYTES,
  cuentaDePropuesta,
  fechaDePropuesta,
  leerCapturaDeFoto,
  propuestasDeFoto,
  propuestasDeTexto,
  tipoDeVoz,
  type AIGatewayBinding,
  type CatalogoDeCaptura,
  type Propuesta as PropuestaWorker,
  type RespuestaDeCaptura as RespuestaWorker,
  type WebAIResult,
  type WebChatInput,
  type WebTranscriptionInput,
} from "../../src/worker/ia";
import { ApiError, estadoDeCaptura, type Propuesta as PropuestaPagina, type RespuestaDeCaptura as RespuestaPagina } from "../../src/client/app/api";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

// ─── Los tipos de la página son espejo de los del Worker (comprobado en compilación) ───────────────────────────
const _a: PropuestaPagina = {} as PropuestaWorker;
const _b: PropuestaWorker = {} as PropuestaPagina;
const _c: RespuestaPagina = {} as RespuestaWorker;
const _d: RespuestaWorker = {} as RespuestaPagina;
void [_a, _b, _c, _d];

type Llamada = { tipo: "chat"; input: WebChatInput } | { tipo: "audio"; input: WebTranscriptionInput };

const chat = (content: string): WebAIResult => ({ ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content } }] } });

const C_BCP = "11111111-1111-4111-8111-111111111111";
const C_YAPE = "22222222-2222-4222-8222-222222222222";
const C_ARCH = "33333333-3333-4333-8333-333333333333";
const S_SUPER = "44444444-4444-4444-8444-444444444444";
const S_RESTA = "55555555-5555-4555-8555-555555555555";
const S_SUELDO = "66666666-6666-4666-8666-666666666666";
const S_TAXI = "77777777-7777-4777-8777-777777777777";
const T_VIAJE = "88888888-8888-4888-8888-888888888888";

/** Lo que el modelo contesta a `text.parse` en el caso normal: dos gastos, uno con yape y la etiqueta viaje. */
const TEXTO_OK = JSON.stringify({
  transactions: [
    {
      amount: 25,
      date: "2027-01-14",
      note: "Pardos",
      isExpense: true,
      subcategoryHint: "restaurantes",
      tagHints: ["Viaje"],
      currencyHint: null,
      paymentHint: "yape",
      account: "Yape",
      confidence: { amount: 1, date: 1, merchant: 0.9, subcategory: 0.85, tags: 1 },
    },
    {
      amount: 12.5,
      date: "2027-02-01",
      note: "taxi",
      isExpense: true,
      subcategoryHint: "Taxi",
      tagHints: [],
      currencyHint: "usd",
      paymentHint: null,
      account: "BCP Soles",
      confidence: { amount: 1, date: 0.5, merchant: 0.5, subcategory: 0.85, tags: 0 },
    },
  ],
});

interface Opciones {
  kind?: "complete" | "groups_only";
  chat?: (i: WebChatInput) => WebAIResult;
  transcribir?: (i: WebTranscriptionInput) => WebAIResult;
}

async function montar(opts: Opciones = {}) {
  const supabase = await FakeSupabase.create();
  const llamadas: Llamada[] = [];
  const binding: AIGatewayBinding = {
    runChatTask: async (_t, input) => {
      llamadas.push({ tipo: "chat", input });
      if (opts.chat) return opts.chat(input);
      if (input.task === "photo.read")
        return chat(JSON.stringify({ imageType: "receipt", transactions: [{ amount: -45.5, date: "2027-01-15", merchant: "Wong", note: null, currency: "PEN", payment: null, account: null, merchantKind: "supermarket" }] }));
      return chat(TEXTO_OK);
    },
    runTranscriptionTask: async (_t, input) => {
      llamadas.push({ tipo: "audio", input });
      return opts.transcribir ? opts.transcribir(input) : { ok: true, status: 200, body: { text: "25 en Pardos con yape" } };
    },
  };
  const env = makeEnv({ GATEWAY_WEB_AI: binding });
  const clock = { now: Date.parse("2027-01-15T20:00:00Z") / 1000 };
  supabase.now = () => clock.now;
  const app = createApp({
    fetcher: supabase.fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana = supabase.darPermisoIA(supabase.addUser({ email: "ana@yala.test", kind: opts.kind ?? "complete" }));
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  supabase.seed("accounts", ana, [
    { sync_id: C_BCP, name: "BCP Soles", currency_code: "PEN", type: "Cuenta corriente", is_archived: false },
    { sync_id: C_YAPE, name: "Yape", currency_code: "PEN", type: "Billetera", is_archived: false },
    { sync_id: C_ARCH, name: "Vieja", currency_code: "USD", type: "Ahorro", is_archived: true },
  ]);
  supabase.seed("categories", ana, [
    { sync_id: "c1", name: "Comida", is_income: false, is_visible: true, sort_order: 0 },
    { sync_id: "c2", name: "Ingresos", is_income: true, is_visible: true, sort_order: 1 },
    { sync_id: "c3", name: "Transporte", is_income: false, is_visible: true, sort_order: 2 },
  ]);
  supabase.seed("subcategories", ana, [
    { sync_id: S_SUPER, name: "Supermercado", category_ref: "c1", is_visible: true, sort_order: 0 },
    { sync_id: S_RESTA, name: "Restaurantes", category_ref: "c1", is_visible: true, sort_order: 1 },
    { sync_id: S_SUELDO, name: "Sueldo", category_ref: "c2", is_visible: true, sort_order: 0 },
    { sync_id: S_TAXI, name: "Taxi", category_ref: "c3", is_visible: true, sort_order: 0 },
  ]);
  supabase.seed("tags", ana, [{ sync_id: T_VIAJE, name: "Viaje" }]);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = typeof body === "string" ? body : JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

/** Una nota de voz como la manda la página: `multipart/form-data` con el audio y el idioma. */
async function postVoz(b: Browser, bytes: Uint8Array, tipo = "audio/webm;codecs=opus", campos: Record<string, string> = { idioma: "es-PE", zona: "America/Lima" }) {
  const form = new FormData();
  form.append("audio", new Blob([bytes as Uint8Array<ArrayBuffer>], { type: tipo }), "nota.webm");
  for (const [k, v] of Object.entries(campos)) form.append(k, v);
  const r = new Response(form);
  const cuerpo = new Uint8Array(await r.arrayBuffer());
  return b.request("/api/ia/captura/voz", {
    method: "POST",
    body: cuerpo,
    headers: { "Content-Type": r.headers.get("Content-Type") ?? "", "Content-Length": String(cuerpo.byteLength), Origin: BASE },
  });
}

const JPEG = (extra = 8) => `data:image/jpeg;base64,${Buffer.from([0xff, 0xd8, 0xff, 0xe0, ...new Array(extra).fill(1)]).toString("base64")}`;
const PNG = `data:image/png;base64,${Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0]).toString("base64")}`;

const sistemaDe = (l: Llamada) => ((l.input as WebChatInput).body.messages as { role: string; content: unknown }[])[0]!.content as string;

// ─── Texto ──────────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/ia/captura/texto", () => {
  it("lee la frase con text.parse y el catálogo por nombre, y devuelve varias propuestas con ids", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/captura/texto", { texto: "  25 en Pardos con yape #viaje y 12.50 dólares de taxi  ", idioma: "es-PE", zona: "Europe/Madrid" });
    expect(res.status).toBe(200);
    const body = (await res.json()) as RespuestaWorker;
    expect(llamadas).toHaveLength(1);
    const l = llamadas[0]!;
    expect(l.tipo).toBe("chat");
    expect((l.input as WebChatInput).task).toBe("text.parse");
    // La zona del iPhone manda sobre la del navegador.
    expect((l.input as WebChatInput).timeZone).toBe("America/Lima");
    const msgs = (l.input as WebChatInput).body.messages as { role: string; content: string }[];
    expect(msgs.map((m) => m.role)).toEqual(["system", "user"]);
    expect(msgs[1]!.content).toBe("25 en Pardos con yape #viaje y 12.50 dólares de taxi");
    const sistema = msgs[0]!.content;
    expect(sistema).toContain("Supermercado, Restaurantes, Taxi");
    expect(sistema).toContain("Sueldo");
    expect(sistema).toContain("Etiquetas del usuario: Viaje");
    expect(sistema).toContain("- Yape (PEN, Billetera)");
    expect(sistema).toContain("hoy, 2027-01-15");
    expect(sistema).toContain("La divisa principal del usuario es PEN");
    // Lo archivado no se propone, y nunca viajan ids ni saldos.
    expect(sistema).not.toContain("Vieja");
    expect(sistema).not.toContain(C_BCP);

    expect(body).toEqual({
      origen: "texto",
      etiquetas: { [T_VIAJE]: "Viaje" },
      repetidos: { lectura: 0, bandeja: 0 },
      propuestas: [
        { tipo: "gasto", importe: 25, divisa: null, fecha: "2027-01-14", descripcion: "Pardos", cuenta: C_YAPE, cuentaPor: { motivo: "nombre", detalle: "yape" }, pago: "yape", subcategoria: S_RESTA, etiquetas: [T_VIAJE], etiquetasNuevas: [] },
        // Fecha futura → hoy; divisa en minúsculas → normalizada; «BCP Soles» no está en la frase → sin cuenta.
        { tipo: "gasto", importe: 12.5, divisa: "USD", fecha: "2027-01-15", descripcion: "taxi", cuenta: null, cuentaPor: null, pago: null, subcategoria: S_TAXI, etiquetas: [], etiquetasNuevas: [] },
      ],
    });
  });

  it.each([
    ["vacío", { texto: "   " }],
    ["pasado de tope", { texto: "x".repeat(CAPTURA_TEXTO_MAX + 1) }],
    ["sin texto", { idioma: "es" }],
    ["sin forma", "no es json"],
  ])("400 entrada con un texto %s, sin llamar al gateway", async (_, cuerpo) => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/captura/texto", cuerpo);
    expect([res.status, await res.json()]).toEqual([400, { error: "entrada" }]);
    expect(llamadas).toEqual([]);
  });

  it("una respuesta del modelo que no es JSON es 503, no una lista vacía", async () => {
    const { browser } = await montar({ chat: () => chat("no sé") });
    const res = await post(browser, "/api/ia/captura/texto", { texto: "25 almuerzo" });
    expect(res.status).toBe(503);
  });

  it("403 de plan y prueba agotada, y 429 de cupo, llegan como en el chat", async () => {
    const pro = await montar({ chat: () => ({ ok: false, error: "pro_required", detail: "trial" }) });
    const r1 = await post(pro.browser, "/api/ia/captura/texto", { texto: "25 almuerzo" });
    expect([r1.status, await r1.json()]).toEqual([403, { error: "requiere_pro", motivo: "prueba_agotada" }]);
    const dia = await montar({ chat: () => ({ ok: false, error: "rate", detail: "daily" }) });
    const r2 = await post(dia.browser, "/api/ia/captura/texto", { texto: "25 almuerzo" });
    expect([r2.status, await r2.json()]).toEqual([429, { error: "limite", motivo: "dia" }]);
    const rafaga = await montar({ chat: () => ({ ok: false, error: "rate", detail: "burst" }) });
    const r3 = await post(rafaga.browser, "/api/ia/captura/texto", { texto: "25 almuerzo" });
    expect(r3.status).toBe(429);
    expect(r3.headers.get("Retry-After")).toBe("60");
  });

  it("una cuenta «solo Grupos» no apunta con IA: 409 sin llamar al gateway", async () => {
    const { browser, llamadas } = await montar({ kind: "groups_only" });
    const res = await post(browser, "/api/ia/captura/texto", { texto: "25 almuerzo" });
    expect(res.status).toBe(409);
    expect(llamadas).toEqual([]);
  });
});

// ─── Foto ───────────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/ia/captura/foto", () => {
  it("manda la imagen a photo.read y propone el gasto con la subcategoría del tipo de comercio", async () => {
    const { browser, llamadas } = await montar();
    const imagen = JPEG();
    const res = await post(browser, "/api/ia/captura/foto", { imagen, idioma: "es" });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      origen: "foto",
      etiquetas: {},
      repetidos: { lectura: 0, bandeja: 0 },
      propuestas: [
        { tipo: "gasto", importe: 45.5, divisa: "PEN", fecha: "2027-01-15", descripcion: "Wong", cuenta: null, cuentaPor: null, pago: null, subcategoria: S_SUPER, etiquetas: [], etiquetasNuevas: [] },
      ],
    });
    const l = llamadas[0]!.input as WebChatInput;
    expect(l.task).toBe("photo.read");
    const user = (l.body.messages as { role: string; content: unknown }[])[1]!;
    expect(user.content).toEqual([{ type: "image_url", image_url: { url: imagen, detail: "high" } }]);
    expect(sistemaDe(llamadas[0]!)).toContain("- BCP Soles (PEN, Cuenta corriente)");
    expect(sistemaDe(llamadas[0]!)).toContain('"$" alone → null');
  });

  it("acepta PNG; rechaza GIF, una cabecera que no casa con el tipo y lo que no es base64, sin llamar al gateway", async () => {
    const ok = await montar();
    expect((await post(ok.browser, "/api/ia/captura/foto", { imagen: PNG })).status).toBe(200);
    for (const imagen of [
      `data:image/gif;base64,${Buffer.from("GIF89a....").toString("base64")}`,
      PNG.replace("image/png", "image/jpeg"),
      "data:image/jpeg;base64,***",
      "https://example.com/foto.jpg",
    ]) {
      const { browser, llamadas } = await montar();
      const res = await post(browser, "/api/ia/captura/foto", { imagen });
      expect([res.status, await res.json()]).toEqual([400, { error: "entrada" }]);
      expect(llamadas).toEqual([]);
    }
  });

  it(`más de ${FOTO_MAX_BYTES / 1024 / 1024} MB es 413 sin llamar al gateway`, async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/ia/captura/foto", { imagen: JPEG(FOTO_MAX_BYTES) });
    expect(res.status).toBe(413);
    expect(llamadas).toEqual([]);
  });

  it("leerCapturaDeFoto: la talla se mide en bytes decodificados", () => {
    expect(leerCapturaDeFoto({ imagen: JPEG(FOTO_MAX_BYTES - 4) })).toMatchObject({ ok: true, bytes: FOTO_MAX_BYTES });
    expect(leerCapturaDeFoto({ imagen: JPEG(FOTO_MAX_BYTES - 3) })).toEqual({ ok: false, motivo: "grande" });
  });

  it("una foto que no es financiera no propone nada", async () => {
    const { browser } = await montar({ chat: () => chat(JSON.stringify({ imageType: "unknown", transactions: [] })) });
    const res = await post(browser, "/api/ia/captura/foto", { imagen: JPEG() });
    expect((await res.json()) as RespuestaWorker).toMatchObject({ origen: "foto", propuestas: [] });
  });
});

// ─── Voz ────────────────────────────────────────────────────────────────────────────────────────────────────────

describe("/api/ia/captura/voz", () => {
  it("transcribe y lee la nota, en ese orden, y devuelve lo que entendió", async () => {
    const { browser, llamadas } = await montar();
    const res = await postVoz(browser, new Uint8Array([1, 2, 3]));
    expect(res.status).toBe(200);
    const body = (await res.json()) as RespuestaWorker;
    expect(llamadas.map((l) => (l.tipo === "audio" ? l.input.task : (l.input as WebChatInput).task))).toEqual(["voice.transcribe", "text.parse"]);
    const audio = llamadas[0]!.input as WebTranscriptionInput;
    expect([...new Uint8Array(audio.audio)]).toEqual([1, 2, 3]);
    expect(audio).toMatchObject({ mimeType: "audio/webm;codecs=opus", filename: "nota.webm", language: "es" });
    expect(audio.prompt).toContain("Restaurantes");
    expect(audio.prompt).toContain("Yape");
    expect(((llamadas[1]!.input as WebChatInput).body.messages as { content: string }[])[1]!.content).toBe("25 en Pardos con yape");
    expect(body.transcripcion).toBe("25 en Pardos con yape");
    expect(body.propuestas).toHaveLength(2);
    expect(body.propuestas[0]!.cuenta).toBe(C_YAPE);
  });

  it("el audio crudo (`audio/*`) también vale, con la extensión de su formato", async () => {
    const { browser, llamadas } = await montar();
    const res = await browser.request("/api/ia/captura/voz", {
      method: "POST",
      body: new Uint8Array([9]),
      headers: { "Content-Type": "audio/mp4", "Content-Length": "1", Origin: BASE },
    });
    expect(res.status).toBe(200);
    expect(llamadas[0]!.input).toMatchObject({ filename: "nota.m4a", language: "es" });
  });

  it("sin palabras no gasta la lectura: no llama a text.parse", async () => {
    const { browser, llamadas } = await montar({ transcribir: () => ({ ok: true, status: 200, body: { text: "  " } }) });
    const res = await postVoz(browser, new Uint8Array([1]));
    expect(await res.json()).toEqual({ origen: "voz", repetidos: { lectura: 0, bandeja: 0 }, propuestas: [], transcripcion: "", etiquetas: {} });
    expect(llamadas).toHaveLength(1);
  });

  it("un formato que la transcripción no acepta es 400 sin llamar al gateway", async () => {
    const { browser, llamadas } = await montar();
    const res = await postVoz(browser, new Uint8Array([1]), "audio/x-desconocido");
    expect([res.status, await res.json()]).toEqual([400, { error: "entrada" }]);
    expect(llamadas).toEqual([]);
  });

  it("multipart sin el campo audio, o con un campo de texto largo, es 400", async () => {
    const { browser, llamadas } = await montar();
    const form = new FormData();
    form.append("idioma", "es");
    const r = new Response(form);
    const cuerpo = new Uint8Array(await r.arrayBuffer());
    const res = await browser.request("/api/ia/captura/voz", {
      method: "POST",
      body: cuerpo,
      headers: { "Content-Type": r.headers.get("Content-Type") ?? "", "Content-Length": String(cuerpo.byteLength), Origin: BASE },
    });
    expect(res.status).toBe(400);
    const largo = await postVoz(browser, new Uint8Array([1]), "audio/webm", { idioma: "x".repeat(500) });
    expect(largo.status).toBe(400);
    expect(llamadas).toEqual([]);
  });

  it(`más de ${VOZ_MAX_BYTES / 1024 / 1024} MB de audio es 413`, async () => {
    const { browser, llamadas } = await montar();
    const res = await postVoz(browser, new Uint8Array(VOZ_MAX_BYTES + 1));
    expect(res.status).toBe(413);
    expect(llamadas).toEqual([]);
  });

  it("la prueba agotada al transcribir es 403 y no se intenta leer", async () => {
    const { browser, llamadas } = await montar({ transcribir: () => ({ ok: false, error: "pro_required", detail: "trial" }) });
    const res = await postVoz(browser, new Uint8Array([1]));
    expect(res.status).toBe(403);
    expect(llamadas).toHaveLength(1);
  });

  it("tipoDeVoz: el tipo base de los formatos aceptados", () => {
    expect(tipoDeVoz("audio/webm;codecs=opus")).toBe("audio/webm");
    expect(tipoDeVoz("AUDIO/MPEG")).toBe("audio/mpeg");
    expect(tipoDeVoz("audio/x-desconocido")).toBeNull();
  });
});

// ─── La normalización ───────────────────────────────────────────────────────────────────────────────────────────

const CATALOGO: CatalogoDeCaptura = {
  cuentas: [
    { id: C_BCP, nombre: "BCP Soles", divisa: "PEN", tipo: null },
    { id: C_YAPE, nombre: "Yape", divisa: "PEN", tipo: null },
  ],
  subcategorias: [
    { id: S_SUPER, nombre: "Supermercado", esIngreso: false },
    { id: S_SUELDO, nombre: "Sueldo", esIngreso: true },
  ],
  etiquetas: [{ id: T_VIAJE, nombre: "Viaje" }],
  divisa: "PEN",
  zona: "America/Lima",
};

describe("la normalización de propuestas", () => {
  it("la cuenta de la IA solo vale si existe y su nombre está escrito en el pago o la frase", () => {
    expect(cuentaDePropuesta("bcp soles", ["pagué con mi BCP"], CATALOGO)).toBe(C_BCP);
    expect(cuentaDePropuesta("BCP Soles", ["almuerzo"], CATALOGO)).toBeNull();
    expect(cuentaDePropuesta("Interbank", ["interbank"], CATALOGO)).toBeNull();
    expect(cuentaDePropuesta(null, ["yape"], CATALOGO)).toBeNull();
  });

  it("un ingreso busca su subcategoría entre las de ingreso, no entre las de gasto", () => {
    const [p] = propuestasDeTexto({ transactions: [{ amount: 3000, isExpense: false, note: "", subcategoryHint: "sueldo", date: "2027-01-01" }] }, "me pagaron 3000", CATALOGO, "2027-01-15");
    expect(p).toMatchObject({ tipo: "ingreso", importe: 3000, subcategoria: S_SUELDO, descripcion: "" });
    const [q] = propuestasDeTexto({ transactions: [{ amount: 30, isExpense: true, note: "x", subcategoryHint: "Sueldo" }] }, "", CATALOGO, "2027-01-15");
    expect(q!.subcategoria).toBeNull();
  });

  it("descarta lo que no tiene ni importe ni descripción, y corta en el tope", () => {
    const muchas = Array.from({ length: PROPUESTAS_MAX + 5 }, (_, i) => ({ amount: i + 1, note: `n${i}`, isExpense: true }));
    expect(propuestasDeTexto({ transactions: [{ amount: null, note: "" }, ...muchas] }, "", CATALOGO, "2027-01-15")).toHaveLength(PROPUESTAS_MAX);
    expect(propuestasDeTexto({ transactions: "no" }, "", CATALOGO, "2027-01-15")).toEqual([]);
  });

  it("la foto: el signo dice el tipo, el importe va en positivo y una divisa que la app no tiene se queda en null", () => {
    const ps = propuestasDeFoto(
      { imageType: "list", transactions: [{ amount: -10, merchant: " Tambo ", currency: "XXX" }, { amount: 200, merchant: null, note: "Transferencia", currency: "pen" }] },
      CATALOGO,
      "2027-01-15",
    );
    expect(ps).toEqual([
      { tipo: "gasto", importe: 10, divisa: null, fecha: "2027-01-15", descripcion: "Tambo", cuenta: null, cuentaPor: null, pago: null, subcategoria: null, etiquetas: [], etiquetasNuevas: [] },
      { tipo: "ingreso", importe: 200, divisa: "PEN", fecha: "2027-01-15", descripcion: "Transferencia", cuenta: null, cuentaPor: null, pago: null, subcategoria: null, etiquetas: [], etiquetasNuevas: [] },
    ]);
  });

  it("fechaDePropuesta: válida y no futura; si no, hoy", () => {
    expect(fechaDePropuesta("2027-01-10", "2027-01-15")).toBe("2027-01-10");
    expect(fechaDePropuesta("2027-02-30", "2027-01-15")).toBe("2027-01-15");
    expect(fechaDePropuesta("2027-03-01", "2027-01-15")).toBe("2027-01-15");
    expect(fechaDePropuesta(null, "2027-01-15")).toBe("2027-01-15");
  });
});

// ─── Lo que la página enseña ────────────────────────────────────────────────────────────────────────────────────

describe("estadoDeCaptura", () => {
  it("traduce cada error a su aviso", () => {
    expect(estadoDeCaptura(new ApiError(403, { error: "requiere_pro", motivo: "plan" }))).toBe("pro");
    expect(estadoDeCaptura(new ApiError(403, { error: "requiere_pro", motivo: "prueba_agotada" }))).toBe("prueba");
    expect(estadoDeCaptura(new ApiError(429, { error: "limite", motivo: "dia" }))).toBe("dia");
    expect(estadoDeCaptura(new ApiError(429, { error: "limite", motivo: "rafaga" }))).toBe("rafaga");
    expect(estadoDeCaptura(new ApiError(413, { error: "demasiado_grande" }))).toBe("grande");
    expect(estadoDeCaptura(new ApiError(400, { error: "entrada" }))).toBe("formato");
    expect(estadoDeCaptura(new ApiError(503, { error: "ia_no_disponible" }))).toBe("no_disponible");
    expect(estadoDeCaptura(new Error("red"))).toBe("no_disponible");
  });
});
