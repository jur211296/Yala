/**
 * La IA de Yala web (parte 6 de 9, YAL-578): la puerta. Las rutas de IA (`POST /api/ia/…`) viven en `RUTAS_DE_IA`, y
 * `app.ts` mira aquí después de sus propios POST, igual que mira `rutasEscritura.ts` para la escritura directa.
 *
 * Quién corre la IA de verdad: el gateway, por la entrada interna `WebAIGateway` (service binding `GATEWAY_WEB_AI`,
 * `gateway/src/web/aiGateway.ts`). Allí viven las claves de los proveedores, la lista cerrada de tareas, el plan de la
 * CUENTA (Pro/Free) y su cuota (`sub:<id>`, la misma para todas las sesiones web de la cuenta). La web solo arma la
 * petición de la tarea y traduce la respuesta; nunca elige modelo ni ve una clave.
 *
 * Para añadir una ruta de IA (partes 7 a 9): escribe el manejador en su fichero y añade UNA línea a `RUTAS_DE_IA`. No hay
 * que tocar `app.ts`: la sesión viva (o la cuenta completa, si la ruta lo pide), el `Origin`, el cuerpo (JSON o audio, con
 * el tope de la ruta), la renovación del token de antes de web3_02 y su guardado, los errores y las cabeceras ya están.
 *
 * El token que pasa es el de la sesión, con el rol de la web (`yala_web`). Uno emitido antes de web3_02 lleva el de solo
 * lectura: el gateway responde `role` y se renueva UNA vez por petición (aunque la ruta haga varias llamadas).
 */
import { loadLookup, loadPrefs, TOOL_CORES, type ToolContext } from "../../../shared-core/src/toolCore";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { dayInZone } from "../../../shared-core/src/logic/dates";
import type { Env } from "./env";

// ─── El contrato con el gateway (espejo de `gateway/src/web/aiGateway.ts`) ────────────────────────────────────────

export type WebAIError = "disabled" | "token" | "role" | "pro_required" | "rate" | "too_large" | "invalid" | "upstream";
export type WebAIFailure = { ok: false; error: WebAIError; detail?: string };
export type WebAIResult = { ok: true; status: number; body: unknown } | WebAIFailure;

/** Las tareas de chat que acepta el gateway para la web. */
export type TareaDeChat =
  | "chat.explore"
  | "chat.suggestions"
  | "photo.read"
  | "text.parse"
  | "receipt.photo"
  | "receipt.voice"
  | "insights.cards"
  | "insights.cashflow"
  | "insights.deviation"
  | "trends.summary"
  | "insights.ants"
  | "budgets.suggest";
export type TareaDeTranscripcion = "voice.transcribe" | "receipt.transcribe";

export interface WebChatInput {
  task: TareaDeChat;
  /** Cuerpo de chat con forma OpenAI (`messages`…). Modelo y parámetros los pone la fila del gateway. */
  body: Record<string, unknown>;
  timeZone?: string;
}

export interface WebTranscriptionInput {
  task: TareaDeTranscripcion;
  audio: ArrayBuffer | Uint8Array;
  mimeType: string;
  filename?: string;
  language?: string;
  prompt?: string;
}

/** El service binding al gateway (entrada `WebAIGateway`). */
export interface AIGatewayBinding {
  runChatTask(token: string, input: WebChatInput): Promise<WebAIResult>;
  runTranscriptionTask(token: string, input: WebTranscriptionInput): Promise<WebAIResult>;
}

// ─── Lo que ve una ruta de IA ─────────────────────────────────────────────────────────────────────────────────────

/** El cuerpo que llega a la ruta: JSON sin validar, o el audio que grabó el navegador. */
export type CuerpoDeIA =
  | { tipo: "json"; valor: unknown }
  /** `campos`: los textos que acompañan al audio cuando llega como `multipart/form-data` (idioma, zona…). */
  | { tipo: "audio"; bytes: Uint8Array; mimeType: string; campos?: Record<string, string> };

export interface PeticionDeIA {
  cuerpo: CuerpoDeIA;
  /** El id de la persona. */
  sub: string;
  nowMs: number;
  env: Env;
  /** El lector de la nube, por si la ruta necesita armar contexto antes de preguntar. */
  lector: ToolContext;
  /** Una tarea de chat con el token de la sesión (renovado una vez si hace falta). */
  chat: (input: WebChatInput) => Promise<WebAIResult>;
  /** Una transcripción con el token de la sesión (renovado una vez si hace falta). */
  transcribir: (input: WebTranscriptionInput) => Promise<WebAIResult>;
}

export type RespuestaDeIA = { ok: true; status?: number; body: unknown } | WebAIFailure;

export interface RutaDeIA {
  /** `viva`: basta una sesión (Grupos: repartir un recibo). `completa`: pide la nube completa (una «solo Grupos» → 409). */
  alcance: "viva" | "completa";
  /**
   * Qué cuerpo acepta. `audio`: `Content-Type: audio/*` con los bytes tal cual, o `multipart/form-data` con el fichero en
   * el campo `audio` y textos cortos al lado (la captura por voz, parte 8).
   */
  cuerpo: "json" | "audio";
  /** Tope del cuerpo en bytes (el JSON general de la web es de 4 KB y no basta para una foto o una nota). */
  maxBytes: number;
  manejar: (p: PeticionDeIA) => Promise<RespuestaDeIA>;
}

export type MapaDeIA = ReadonlyMap<string, RutaDeIA>;

/** Topes de la captura (parte 8). La foto llega ya reducida por el navegador (lado mayor 1536, el `maxEdge` de `photo.read`). */
export const CAPTURA_TEXTO_MAX = 1000;
export const FOTO_MAX_BYTES = 4 * 1024 * 1024;
export const FOTO_TIPOS = ["image/jpeg", "image/png", "image/webp"] as const;
export const VOZ_MAX_BYTES = 10 * 1024 * 1024;

/**
 * Las rutas de IA, por dirección exacta (`/api/ia/…`). La parte 6 dejó la puerta; cada parte siguiente añade aquí las suyas
 * (parte 7: el chat de Yala IA y sus preguntas sugeridas; parte 8: la captura por texto, foto y voz; al final del fichero).
 */
export const RUTAS_DE_IA: MapaDeIA = new Map<string, RutaDeIA>([
  ["/api/ia/chat", { alcance: "completa", cuerpo: "json", maxBytes: 32 * 1024, manejar: (p) => manejarChat(p) }],
  ["/api/ia/sugerencias", { alcance: "completa", cuerpo: "json", maxBytes: 1024, manejar: (p) => manejarSugerencias(p) }],
  // Parte 8: la captura inteligente. La foto llega en base64 dentro del JSON (un tercio más que sus bytes).
  ["/api/ia/captura/texto", { alcance: "completa", cuerpo: "json", maxBytes: 8 * 1024, manejar: (p) => manejarCapturaDeTexto(p) }],
  ["/api/ia/captura/foto", { alcance: "completa", cuerpo: "json", maxBytes: Math.ceil((FOTO_MAX_BYTES * 4) / 3) + 4 * 1024, manejar: (p) => manejarCapturaDeFoto(p) }],
  ["/api/ia/captura/voz", { alcance: "completa", cuerpo: "audio", maxBytes: VOZ_MAX_BYTES + 16 * 1024, manejar: (p) => manejarCapturaDeVoz(p) }],
]);

export function rutaDeIA(path: string, rutas: MapaDeIA = RUTAS_DE_IA): RutaDeIA | undefined {
  return rutas.get(path);
}

// ─── Llamar al gateway ────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Llama con el token actual; si el gateway responde `role` (token de antes de web3_02), pide uno nuevo a `renovar` y
 * repite UNA vez. `renovar` devuelve `null` si ya renovó en esta petición o no pudo: entonces no se insiste.
 */
export async function conRenovacionIA(
  tokenActual: () => string,
  llamar: (token: string) => Promise<WebAIResult>,
  renovar: () => Promise<string | null>,
): Promise<WebAIResult> {
  const r = await llamar(tokenActual());
  if (r.ok || r.error !== "role") return r;
  const nuevo = await renovar();
  if (!nuevo) return r;
  return llamar(nuevo);
}

/**
 * Un cliente para una petición: las dos llamadas con renovación compartida. Un throw del binding (gateway caído, sin la
 * entrada desplegada) se vuelve `upstream`: un throw se saltaría el guardado de los tokens renovados en `withLive`.
 */
export function clienteIA(
  binding: AIGatewayBinding,
  tokenActual: () => string,
  renovar: () => Promise<string | null>,
): Pick<PeticionDeIA, "chat" | "transcribir"> {
  const seguro = async (llamar: () => Promise<WebAIResult>): Promise<WebAIResult> => {
    try {
      return await llamar();
    } catch (err) {
      console.log(JSON.stringify({ evento: "web_ia_binding_error", motivo: err instanceof Error ? err.name : "desconocido" }));
      return { ok: false, error: "upstream", detail: "binding" };
    }
  };
  return {
    chat: (input) => conRenovacionIA(tokenActual, (t) => seguro(() => binding.runChatTask(t, input)), renovar),
    transcribir: (input) => conRenovacionIA(tokenActual, (t) => seguro(() => binding.runTranscriptionTask(t, input)), renovar),
  };
}

// ─── El cuerpo de la petición ─────────────────────────────────────────────────────────────────────────────────────

const AUDIO_RE = /^audio\/[a-z0-9.+-]+(;[^\r\n]*)?$/i;

/** El cuerpo según la ruta. `null`: no es del tipo, no dice su tamaño o pasa del tope (413 si solo es el tope). */
export async function leerCuerpoDeIA(request: Request, ruta: RutaDeIA): Promise<CuerpoDeIA | "grande" | null> {
  const raw = request.headers.get("Content-Length");
  const len = raw === null ? NaN : Number(raw);
  if (!Number.isFinite(len) || len < 0) return null;
  if (len > ruta.maxBytes) return "grande";
  const tipo = request.headers.get("Content-Type") ?? "";
  if (ruta.cuerpo === "json") {
    if (!tipo.startsWith("application/json")) return null;
    const texto = await request.text();
    if (new TextEncoder().encode(texto).byteLength > ruta.maxBytes) return "grande";
    try {
      return { tipo: "json", valor: JSON.parse(texto) as unknown };
    } catch {
      return null;
    }
  }
  if (/^multipart\/form-data;/i.test(tipo)) return leerAudioMultipart(request, ruta);
  if (!AUDIO_RE.test(tipo)) return null;
  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.byteLength > ruta.maxBytes) return "grande";
  if (bytes.byteLength === 0) return null;
  return { tipo: "audio", bytes, mimeType: tipo };
}

/** Cuántos textos acompañan al audio y su largo: lo justo para el idioma y la zona. */
const CAMPOS_MAX = 8;
const CAMPO_MAX_TEXTO = 200;

/** El audio de un `multipart/form-data`: el fichero `audio` (con su tipo `audio/*`) y los textos cortos que lo acompañan. */
async function leerAudioMultipart(request: Request, ruta: RutaDeIA): Promise<CuerpoDeIA | "grande" | null> {
  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return null;
  }
  let archivo: Blob | null = null;
  const campos: Record<string, string> = {};
  let n = 0;
  let roto = false;
  form.forEach((valor, clave) => {
    if (typeof valor === "string") {
      if (++n > CAMPOS_MAX || valor.length > CAMPO_MAX_TEXTO) roto = true;
      else campos[clave] = valor;
    } else if (clave === "audio" && !archivo) {
      archivo = valor as Blob;
    }
  });
  if (roto) return null;
  const audio = archivo as Blob | null;
  if (!audio) return null;
  const mimeType = audio.type || "";
  if (!AUDIO_RE.test(mimeType)) return null;
  const bytes = new Uint8Array(await audio.arrayBuffer());
  if (bytes.byteLength > ruta.maxBytes) return "grande";
  if (bytes.byteLength === 0) return null;
  return { tipo: "audio", bytes, mimeType, campos };
}

// ─── La respuesta a la página ─────────────────────────────────────────────────────────────────────────────────────

/** Del error del gateway a la respuesta de la web: estado HTTP, cuerpo y, si toca, `Retry-After`. */
export function respuestaDeErrorIA(e: { error: WebAIError; detail?: string }): { status: number; body: Record<string, unknown>; retryAfter?: number } {
  switch (e.error) {
    case "pro_required":
      return { status: 403, body: { error: "requiere_pro", motivo: e.detail === "trial" ? "prueba_agotada" : "plan" } };
    case "rate":
      return e.detail === "burst"
        ? { status: 429, body: { error: "limite", motivo: "rafaga" }, retryAfter: 60 }
        : { status: 429, body: { error: "limite", motivo: "dia" } };
    case "too_large":
      return { status: 413, body: { error: "demasiado_grande" } };
    case "invalid":
      return { status: 400, body: { error: "entrada" } };
    case "disabled":
      return { status: 503, body: { error: "ia_apagada" } };
    default:
      // `upstream`, y también `token`/`role` tras renovar: la sesión ya se comprobó viva, así que es el gateway.
      return { status: 503, body: { error: "ia_no_disponible" }, retryAfter: 30 };
  }
}

// ─── El chat de Yala IA (parte 7 de 9, YAL-579) ───────────────────────────────────────────────────────────────────

/**
 * `POST /api/ia/chat` pregunta a `chat.explore`: en modo nube el gateway le da al modelo herramientas que leen las tablas
 * de la persona con su propio token. La web no arma el JSON grande del iPhone (`FullFinancialContext`): manda las reglas
 * del asistente, un JSON corto (divisa, hoy, zona) y deja que el modelo pida lo demás. La conversación vive en la página
 * (memoria de la pestaña); aquí no se guarda nada.
 *
 * `POST /api/ia/sugerencias` pide a `chat.suggestions` preguntas sobre las categorías de la persona. Si no hay categorías,
 * o la IA falla o se queda sin cupo, responde `origen: "local"` con la lista vacía y la página pone las suyas, traducidas.
 * Solo el plan (403) se devuelve tal cual: así la página enseña el aviso de Pro sin gastar una pregunta.
 */

/** Cuántos turnos viajan al modelo (los de antes se quedan en la página) y los topes de cada uno. */
export const CHAT_MAX_TURNOS = 12;
export const CHAT_MAX_TEXTO = 2000;
/** Cuántos mensajes acepta la petición antes de recortar: más es una página rota o un abuso. */
const CHAT_MAX_MENSAJES = 60;

export type RolDeChat = "usuario" | "yala";
export interface MensajeDeChat {
  rol: RolDeChat;
  texto: string;
}

export interface PeticionDeChat {
  mensajes: MensajeDeChat[];
  idioma: string;
  zona: string | null;
}

const IDIOMA_RE = /^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}$/;
const ZONA_RE = /^[A-Za-z0-9_+\-/]{1,64}$/;

/** El cuerpo de `/api/ia/chat`, validado. `null`: forma rota, vacío o pasado de tope (400 `entrada`). */
export function leerPeticionDeChat(v: unknown): PeticionDeChat | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const o = v as Record<string, unknown>;
  if (!Array.isArray(o.mensajes) || o.mensajes.length === 0 || o.mensajes.length > CHAT_MAX_MENSAJES) return null;
  const mensajes: MensajeDeChat[] = [];
  for (const m of o.mensajes) {
    if (!m || typeof m !== "object") return null;
    const { rol, texto } = m as Record<string, unknown>;
    if ((rol !== "usuario" && rol !== "yala") || typeof texto !== "string") return null;
    const limpio = texto.trim();
    if (!limpio || limpio.length > CHAT_MAX_TEXTO) return null;
    mensajes.push({ rol, texto: limpio });
  }
  // La última es la pregunta nueva: siempre de la persona.
  if (mensajes[mensajes.length - 1]!.rol !== "usuario") return null;
  const idioma = typeof o.idioma === "string" && IDIOMA_RE.test(o.idioma) ? o.idioma : "es";
  const zona = typeof o.zona === "string" && ZONA_RE.test(o.zona) ? o.zona : null;
  return { mensajes, idioma, zona };
}

/** La zona válida de la página, o `null`. */
function zonaValida(z: string | null): string | null {
  if (!z) return null;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: z });
    return z;
  } catch {
    return null;
  }
}

/** El idioma por su nombre en inglés, como lo entiende mejor el modelo («Spanish (es-PE)»). */
function nombreDeIdioma(tag: string): string {
  try {
    const n = new Intl.DisplayNames(["en"], { type: "language" }).of(tag);
    return n && n !== tag ? `${n} (${tag})` : tag;
  } catch {
    return tag;
  }
}

/** Divisa y zona guardadas por el iPhone; si no se pueden leer, sin ellas (el modelo las pide con sus herramientas). */
async function preferenciasDeChat(lector: ToolContext): Promise<{ divisa: string | null; zona: string | null }> {
  try {
    const prefs = await loadPrefs(lector);
    return { divisa: prefs.get("defaultCurrencyCode") ?? null, zona: zonaValida(prefs.get("timeZoneIdentifier") ?? null) };
  } catch (err) {
    console.log(JSON.stringify({ evento: "web_ia_prefs_no_leidas", motivo: err instanceof Error ? err.name : "desconocido" }));
    return { divisa: null, zona: null };
  }
}

/**
 * Las reglas del asistente para la web: las del iPhone (`ChatAssistantService`) que no dependen de su JSON grande. Los
 * datos llegan por las herramientas de `chat.explore`, que el gateway explica detrás de este mensaje.
 */
export function promptDeChat(o: { idioma: string; divisa: string | null; hoy: string; zona: string }): string {
  const datos = JSON.stringify({ main_currency: o.divisa, today: o.hoy, time_zone: o.zona, source: "yala_web" });
  return `Eres el asistente financiero de Yala. Ayudas al usuario a entender sus finanzas respondiendo preguntas sobre gastos, ingresos, presupuestos, cuentas, patrones y proyecciones.

REGLAS CRÍTICAS:
1. SOLO usa los datos del JSON "DATOS DEL USUARIO" y lo que devuelvan tus herramientas. NUNCA inventes cifras ni nombres de categorías, presupuestos o comercios.
2. Si no encuentras el dato, dilo honestamente.
3. Responde en el idioma del usuario: ${nombreDeIdioma(o.idioma)}.
4. Usa la divisa de cada cifra con su código o símbolo delante del monto.
5. Negritas para cifras importantes.
6. Máximo 3-4 oraciones, o una lista corta si enumeras. Sé conciso pero informativo.
7. Si mencionas variaciones o comparaciones, aclara qué cantidad cambió, contra qué periodo y si subió o bajó. NUNCA digas solo un porcentaje.
8. NUNCA des consejos de inversión ni recomendaciones de productos financieros.
9. Si la pregunta NO es sobre finanzas personales, responde amablemente que solo puedes ayudar con temas financieros.
10. Usa los nombres EXACTOS de categorías, subcategorías, presupuestos y comercios tal como aparecen en los datos.
11. Los comercios vienen en MAYÚSCULAS: escríbelos con mayúscula inicial.

MANEJO DE CONTEXTO MULTI-TURNO:
- Si la pregunta nueva no se relaciona con los turnos anteriores, ignora el contexto previo.
- Si la pregunta es ambigua y hay varios temas en los últimos turnos, pide una aclaración breve.

BRAND VOICE:
- Cercano pero respetuoso. NUNCA regañar, juzgar o culpar al usuario por gastar.
- Lidera con el dato, opinión después.
- Usa gasto o ingreso, no transacción.

DATOS DEL USUARIO (JSON):
${datos}`;
}

/** El texto de una respuesta de chat con forma OpenAI, o `null`. */
export function textoDeRespuesta(body: unknown): string | null {
  const c = (body as { choices?: { message?: { content?: unknown } }[] } | null)?.choices?.[0]?.message?.content;
  return typeof c === "string" && c.trim() ? c.trim() : null;
}

async function manejarChat(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeChat(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "chat" };
  const prefs = await preferenciasDeChat(p.lector);
  // La zona del iPhone manda (como el resto de la web); si no hay, la del navegador; si tampoco, la del Worker.
  const zona = prefs.zona ?? zonaValida(pet.zona) ?? p.env.DEFAULT_TIMEZONE;
  const hoy = dayInZone(new Date(p.nowMs), zona);
  const turnos = pet.mensajes.slice(-CHAT_MAX_TURNOS);
  const messages = [
    { role: "system", content: promptDeChat({ idioma: pet.idioma, divisa: prefs.divisa, hoy, zona }) },
    ...turnos.map((m) => ({ role: m.rol === "usuario" ? "user" : "assistant", content: m.texto })),
  ];
  const r = await p.chat({ task: "chat.explore", body: { messages }, timeZone: zona });
  if (!r.ok) return r;
  const texto = textoDeRespuesta(r.body);
  if (!texto) return { ok: false, error: "upstream", detail: "sin_texto" };
  return { ok: true, body: { respuesta: texto } };
}

/** Cuántas sugerencias enseña la página y su tope de largo (el del iPhone). */
export const SUGERENCIAS_MAX = 6;
const SUGERENCIA_MAX_TEXTO = 80;

/** Las sugerencias de una respuesta de `chat.suggestions`: textos limpios, sin repetir, como mucho `SUGERENCIAS_MAX`. */
export function sugerenciasDeRespuesta(body: unknown): string[] {
  const texto = textoDeRespuesta(body);
  if (!texto) return [];
  let json: unknown;
  try {
    json = JSON.parse(texto);
  } catch {
    return [];
  }
  const lista = (json as { suggestions?: unknown } | null)?.suggestions;
  if (!Array.isArray(lista)) return [];
  const out: string[] = [];
  for (const s of lista) {
    const t = typeof (s as { text?: unknown } | null)?.text === "string" ? (s as { text: string }).text.trim() : "";
    if (t && t.length <= SUGERENCIA_MAX_TEXTO && !out.includes(t)) out.push(t);
    if (out.length >= SUGERENCIAS_MAX) break;
  }
  return out;
}

const LOCAL = { sugerencias: [] as string[], origen: "local" as const };

async function manejarSugerencias(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const v = p.cuerpo.valor as { idioma?: unknown } | null;
  const idioma = v && typeof v === "object" && typeof v.idioma === "string" && IDIOMA_RE.test(v.idioma) ? v.idioma : "es";
  // Los nombres que hacen las preguntas concretas. Sin ellos, las de la página: una genérica de la IA no aporta nada.
  let categorias: string[] = [];
  let subcategorias: string[] = [];
  try {
    const listar = TOOL_CORES.find((t) => t.name === "listar_categorias");
    const r = listar ? ((await listar.run(p.lector, {})) as { categorias?: { nombre: string; es_ingreso: boolean; subcategorias?: { nombre: string }[] }[] }) : {};
    const gasto = (r.categorias ?? []).filter((c) => !c.es_ingreso);
    categorias = gasto.map((c) => c.nombre).slice(0, 12);
    subcategorias = gasto.flatMap((c) => (c.subcategorias ?? []).map((s) => s.nombre)).slice(0, 20);
  } catch (err) {
    console.log(JSON.stringify({ evento: "web_ia_sugerencias_sin_categorias", motivo: err instanceof Error ? err.name : "desconocido" }));
  }
  if (categorias.length === 0) return { ok: true, body: LOCAL };
  const lengua = nombreDeIdioma(idioma);
  const system = `You generate personalized chat conversation starters for a personal finance app.

CRITICAL RULES:
- WRITE EVERY suggestion in the user's language: ${lengua}. Do NOT translate user data names. Do NOT mix languages.
- Output STRICT JSON: { "suggestions": [{ "text": "…", "icon": "<sf-symbol>" }, ...] }
- Generate exactly ${SUGERENCIAS_MAX} suggestions.
- Each text ≤ ${SUGERENCIA_MAX_TEXTO} chars, phrased as a question the user could ask the assistant.
- Be SPECIFIC to the user's data: cite categories provided in the user message. Avoid generic questions.
- Mix topics: spending breakdown, budgets, comparisons, trends, recurring payments.
- Tone: warm and close, 2nd person. Brand voice: never scold.
- Allowed icons: chart.bar, chart.pie, chart.line.uptrend.xyaxis, calendar, creditcard, storefront, dollarsign.circle, sparkles.`;
  const partes = [`Top categories: ${categorias.join(", ")}`];
  if (subcategorias.length) partes.push(`Subcategories: ${subcategorias.join(", ")}`);
  partes.push(`Remember: write every suggestion in ${lengua}.`);
  const r = await p.chat({ task: "chat.suggestions", body: { messages: [{ role: "system", content: system }, { role: "user", content: partes.join("\n") }] } });
  if (!r.ok) {
    if (r.error === "pro_required") return r;
    console.log(JSON.stringify({ evento: "web_ia_sugerencias_locales", motivo: r.error }));
    return { ok: true, body: LOCAL };
  }
  const sugerencias = sugerenciasDeRespuesta(r.body);
  return { ok: true, body: sugerencias.length ? { sugerencias, origen: "ia" } : LOCAL };
}

// ─── La captura inteligente (parte 8 de 9, YAL-580) ───────────────────────────────────────────────────────────────

/**
 * Apuntar con IA desde la web, como en el iPhone: una frase (`text.parse`), una foto o boleta (`photo.read`) o una nota de
 * voz (`voice.transcribe` → `text.parse`). Las tres rutas devuelven la misma lista de PROPUESTAS: nada se guarda aquí. La
 * página las enseña editables y guarda las que la persona confirme con `/api/movimientos/crear`, como un registro a mano.
 *
 * - La nota de voz gasta UN uso: el gateway abre la nota al transcribir (`notePairing: "grant"`) y la lectura de los 10
 *   minutos siguientes la cierra sin gastar (`"consume"`). El cubo es el de la CUENTA (`sub:<id>`), el mismo en las dos
 *   llamadas, así que no hay que mandar nada más.
 * - El catálogo viaja como en el iPhone: los NOMBRES de subcategorías, cuentas (con su divisa y su tipo) y etiquetas.
 *   Nunca saldos, números ni ids. La web es siempre la cuenta en la nube: la regla «Modo nube» (`ai-gateway.md`).
 * - El modelo solo COPIA nombres; los ids los pone el Worker contra el catálogo. Un nombre que no existe se descarta. La
 *   cuenta de la IA vale solo si una palabra de su nombre está escrita en el medio de pago o en la frase (la red contra
 *   la invención de `CuentaSolaAlLeer.cuentaDeIA`).
 */

/** Los topes de la captura (`CAPTURA_TEXTO_MAX`, `FOTO_MAX_BYTES`, `VOZ_MAX_BYTES`) van junto a `RUTAS_DE_IA`. */
/** Los formatos que acepta la transcripción, con la extensión que la nombra (el proveedor decide el formato por ella). */
const VOZ_EXTENSIONES: Readonly<Record<string, string>> = {
  "audio/webm": "webm",
  "audio/ogg": "ogg",
  "audio/mp4": "m4a",
  "audio/x-m4a": "m4a",
  "audio/m4a": "m4a",
  "audio/aac": "m4a",
  "audio/mpeg": "mp3",
  "audio/mp3": "mp3",
  "audio/wav": "wav",
  "audio/x-wav": "wav",
  "audio/wave": "wav",
  "audio/flac": "flac",
};
/** Cuántas propuestas devuelve una captura: más es un extracto entero, que se revisa mejor en el iPhone. */
export const PROPUESTAS_MAX = 20;

export type OrigenDeCaptura = "texto" | "foto" | "voz";

/** Lo que la página revisa antes de guardar. El importe va en positivo (el signo lo pone el tipo), o `null` si no se leyó. */
export interface Propuesta {
  tipo: "gasto" | "ingreso";
  importe: number | null;
  /** ISO 4217 de la lista de la app, o `null` (la de la cuenta). */
  divisa: string | null;
  /** «AAAA-MM-DD». */
  fecha: string;
  descripcion: string;
  /** Ids del catálogo de la persona, o `null`. */
  cuenta: string | null;
  subcategoria: string | null;
  etiquetas: string[];
}

export interface RespuestaDeCaptura {
  origen: OrigenDeCaptura;
  propuestas: Propuesta[];
  /** Solo en la voz: lo que se entendió, para que la persona vea de dónde salió cada propuesta. */
  transcripcion?: string;
  /** El nombre de cada etiqueta que sale en las propuestas (la página no tiene la lista de etiquetas). */
  etiquetas: Record<string, string>;
}

/** La respuesta de una captura, con los nombres de las etiquetas que usan sus propuestas. */
export function respuestaDeCaptura(origen: OrigenDeCaptura, propuestas: Propuesta[], c: CatalogoDeCaptura, transcripcion?: string): RespuestaDeCaptura {
  const etiquetas: Record<string, string> = {};
  for (const id of propuestas.flatMap((x) => x.etiquetas)) {
    const t = c.etiquetas.find((e) => e.id === id);
    if (t) etiquetas[id] = t.nombre;
  }
  return { origen, propuestas, ...(transcripcion !== undefined ? { transcripcion } : {}), etiquetas };
}

/** El catálogo de la persona, por nombre. Solo lo visible: lo oculto o archivado no se propone. */
export interface CatalogoDeCaptura {
  cuentas: { id: string; nombre: string; divisa: string | null; tipo: string | null }[];
  subcategorias: { id: string; nombre: string; esIngreso: boolean }[];
  etiquetas: { id: string; nombre: string }[];
  divisa: string | null;
  zona: string;
}

/** Sin tildes ni mayúsculas ni espacios de más: «Café » y «cafe» son el mismo nombre. */
export function plegar(s: string): string {
  return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/\s+/g, " ").trim();
}

async function catalogoDeCaptura(p: PeticionDeIA, zonaPagina: string | null): Promise<CatalogoDeCaptura> {
  const [lookup, prefs] = await Promise.all([loadLookup(p.lector), preferenciasDeChat(p.lector)]);
  const categorias = lookup.categories;
  const cuentas = [...lookup.accounts.values()]
    .filter((a) => a.is_archived !== true && a.is_system_account !== true && !!a.name)
    .map((a) => ({ id: a.sync_id, nombre: a.name!.trim(), divisa: a.currency_code, tipo: a.type }));
  const subcategorias = [...lookup.subcategories.values()]
    .filter((s) => s.is_visible !== false && s.is_system !== true && !!s.name && !!s.category_ref)
    .filter((s) => categorias.get(s.category_ref!)?.is_visible !== false)
    .map((s) => ({ id: s.sync_id, nombre: s.name!.trim(), esIngreso: categorias.get(s.category_ref!)?.is_income === true }));
  const etiquetas = [...lookup.tags.values()].filter((t) => !!t.name).map((t) => ({ id: t.sync_id, nombre: t.name!.trim() }));
  const zona = prefs.zona ?? zonaValida(zonaPagina) ?? p.env.DEFAULT_TIMEZONE;
  return { cuentas, subcategorias, etiquetas, divisa: prefs.divisa, zona };
}

/** Lo común de las tres peticiones: idioma y zona de la página. */
function idiomaYZona(o: Record<string, unknown>): { idioma: string; zona: string | null } {
  const idioma = typeof o.idioma === "string" && IDIOMA_RE.test(o.idioma) ? o.idioma : "es";
  const zona = typeof o.zona === "string" && ZONA_RE.test(o.zona) ? o.zona : null;
  return { idioma, zona };
}

/** `POST /api/ia/captura/texto`: `{ texto, idioma?, zona? }`. `null`: forma rota, vacío o pasado de tope. */
export function leerCapturaDeTexto(v: unknown): { texto: string; idioma: string; zona: string | null } | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const o = v as Record<string, unknown>;
  if (typeof o.texto !== "string") return null;
  const texto = o.texto.trim();
  if (!texto || texto.length > CAPTURA_TEXTO_MAX) return null;
  return { texto, ...idiomaYZona(o) };
}

const DATA_URL_RE = /^data:(image\/[a-z0-9.+-]+);base64,([A-Za-z0-9+/]+={0,2})$/;

/** Los primeros bytes de cada formato aceptado: el tipo que dice la página tiene que ser el del fichero. */
function firmaDeImagen(bytes: Uint8Array): (typeof FOTO_TIPOS)[number] | null {
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) return "image/jpeg";
  if (bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) return "image/png";
  const asc = (a: number, b: number) => String.fromCharCode(...bytes.slice(a, b));
  if (asc(0, 4) === "RIFF" && asc(8, 12) === "WEBP") return "image/webp";
  return null;
}

/**
 * `POST /api/ia/captura/foto`: `{ imagen: "data:image/jpeg;base64,…", idioma?, zona? }`. Error: `forma` (no es una
 * imagen en base64), `tipo` (no es JPEG, PNG ni WebP, o los bytes no lo son) o `grande` (más de `FOTO_MAX_BYTES`).
 */
export function leerCapturaDeFoto(
  v: unknown,
): { ok: true; dataUrl: string; tipo: string; bytes: number; idioma: string; zona: string | null } | { ok: false; motivo: "forma" | "tipo" | "grande" } {
  if (!v || typeof v !== "object" || Array.isArray(v)) return { ok: false, motivo: "forma" };
  const o = v as Record<string, unknown>;
  if (typeof o.imagen !== "string") return { ok: false, motivo: "forma" };
  const m = DATA_URL_RE.exec(o.imagen);
  if (!m) return { ok: false, motivo: "forma" };
  const tipo = m[1]!.toLowerCase();
  if (!(FOTO_TIPOS as readonly string[]).includes(tipo)) return { ok: false, motivo: "tipo" };
  const b64 = m[2]!;
  const relleno = b64.endsWith("==") ? 2 : b64.endsWith("=") ? 1 : 0;
  const bytes = Math.floor((b64.length * 3) / 4) - relleno;
  if (bytes > FOTO_MAX_BYTES) return { ok: false, motivo: "grande" };
  let cabecera: Uint8Array;
  try {
    cabecera = Uint8Array.from(atob(b64.slice(0, 24)), (c) => c.charCodeAt(0));
  } catch {
    return { ok: false, motivo: "forma" };
  }
  if (firmaDeImagen(cabecera) !== tipo) return { ok: false, motivo: "tipo" };
  return { ok: true, dataUrl: o.imagen, tipo, bytes, ...idiomaYZona(o) };
}

/** El tipo base de un audio («audio/webm;codecs=opus» → «audio/webm») si la transcripción lo acepta, o `null`. */
export function tipoDeVoz(mime: string): string | null {
  const base = mime.split(";")[0]!.trim().toLowerCase();
  return VOZ_EXTENSIONES[base] ? base : null;
}

// ── Los prompts ──

const DIAS_EN = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

/** «Hoy», «ayer» y el día de la semana, en el calendario de la persona. */
export function contextoDeFecha(hoy: string): { hoy: string; ayer: string; texto: string } {
  const d = new Date(`${hoy}T12:00:00Z`);
  const ayer = new Date(d.getTime() - 86_400_000).toISOString().slice(0, 10);
  return {
    hoy,
    ayer,
    texto: `Contexto de fecha: hoy es ${DIAS_EN[d.getUTCDay()]} ${hoy} (YYYY-MM-DD); ayer fue ${ayer}. Un día de la semana sin más ("el lunes") es el más reciente que no sea posterior a hoy.`,
  };
}

/** La divisa principal y las de las cuentas, para desempatar símbolos y nombres compartidos («dólares», «pesos»). */
function lineaDeDivisas(c: CatalogoDeCaptura): string {
  const deCuentas = [...new Set(c.cuentas.map((x) => x.divisa).filter((d): d is string => !!d))];
  if (!c.divisa && deCuentas.length === 0) return "No se conoce la divisa del usuario.";
  return `La divisa principal del usuario es ${c.divisa ?? deCuentas[0]} y sus cuentas usan ${deCuentas.length ? deCuentas.join(", ") : c.divisa}. Úsalo SOLO para elegir entre divisas que comparten nombre o símbolo.`;
}

/** Las cuentas del usuario como las lee el modelo: nombre, divisa y tipo. Nunca saldos ni números. */
function listaDeCuentas(c: CatalogoDeCaptura): string {
  if (c.cuentas.length === 0) return "";
  return `\n\nCuentas del usuario (copia el nombre EXACTO en "account" solo si el medio de pago la nombra):\n${c.cuentas
    .map((x) => `- ${x.nombre} (${[x.divisa, x.tipo].filter(Boolean).join(", ")})`)
    .join("\n")}`;
}

/**
 * Las reglas de `text.parse` para la web: las de `TranscriptionParserService.buildSystemPrompt` del iPhone, con la lista de
 * cuentas al final (como el chat) y las etiquetas del usuario. El esquema lo impone la fila del gateway (`TEXT_PARSE_SCHEMA`).
 */
export function promptDeTexto(c: CatalogoDeCaptura, hoy: string): string {
  const f = contextoDeFecha(hoy);
  const gasto = c.subcategorias.filter((s) => !s.esIngreso).map((s) => s.nombre);
  const ingreso = c.subcategorias.filter((s) => s.esIngreso).map((s) => s.nombre);
  const etiquetas = c.etiquetas.map((t) => t.nombre);
  return `Eres un parser de gastos para una app de finanzas personales.
Extrae información de la frase del usuario y devuelve SOLO JSON con el esquema de abajo.

IMPORTANTE - Múltiples transacciones:
- Si el usuario menciona más de una transacción ("50 en café y 100 en uber"), extrae CADA una por separado en "transactions"
- Conjunciones como "y", "además", "también", "luego" suelen separar transacciones
- Pero un número de una o dos cifras que sigue a un importe con "y", "e", "con" o "and", sin concepto propio, son los céntimos de ESE importe: "28 euros e 30" → 28.30, "5 con 50" → 5.50. Solo es otro movimiento si lleva su propio concepto

${f.texto}

Regla de fecha (la única):
- "date" SIEMPRE es una fecha "YYYY-MM-DD", nunca null. Sin mención de fecha → hoy, ${f.hoy}
- confidence.date: 1.0 si el usuario dijo la fecha; 0.5 si no la dijo y usas hoy

Reglas de monto:
- Extrae el número mencionado: "cincuenta" = 50, "cien" = 100, "mil" = 1000
- "23,45" y "23.45" son 23.45; "1.850", "1,850" y "1 850" son 1850
- "k" multiplica por 1000 ("20k" = 20000); 万 son 10 000
- Jerga: "luca(s)" en Perú es un sol y en Chile, Argentina o Colombia son mil pesos; decide por la divisa principal del usuario
- Si no hay monto claro, usa null

Reglas de tipo:
- Por defecto asume gasto (isExpense: true)
- Si menciona "ingreso", "cobré", "me pagaron", "recibí" (o lo mismo en otro idioma) → isExpense: false

Reglas de subcategoría (MUY IMPORTANTE):
- DEBES elegir ÚNICAMENTE de las subcategorías del usuario, con el nombre exacto; infiere por contexto ("Uber" es transporte, "Netflix" es streaming)
- Solo usa null si realmente no hay ninguna que aplique

Subcategorías de GASTO disponibles:
${gasto.length ? gasto.join(", ") : "No hay subcategorías de gasto definidas"}

Subcategorías de INGRESO disponibles:
${ingreso.length ? ingreso.join(", ") : "No hay subcategorías de ingreso definidas"}

Reglas de etiquetas/tags:
- Si dice "etiqueta X", "tag X", "con la etiqueta X" → extrae X; puede haber varias. Sin mención explícita → []
- Etiquetas del usuario: ${etiquetas.length ? etiquetas.join(", ") : "ninguna"}. Si X se parece a una, escribe la del usuario

Reglas de moneda (siempre un código ISO 4217 o null):
- ${lineaDeDivisas(c)}
- "soles", "S/" → "PEN"; "euros", "€" → "EUR"; "reais", "R$" → "BRL"; "yenes", "円" → "JPY"; "yuanes", "元", "块" → "CNY"; "złoty", "zł" → "PLN"; "US$", "dólares americanos" → "USD"; "£" → "GBP"
- Con el país dicho, la de ese país: "pesos mexicanos" → "MXN", "pesos colombianos" → "COP", "pesos argentinos" → "ARS", "pesos chilenos" → "CLP"
- "dólares" o "pesos" sin país: la divisa principal si es de esa familia; si no, la de una cuenta de esa familia; si no, "USD" para dólares y null para pesos
- "$" a secas → null. Cualquier otro código ISO 4217 dicho → ese código. Sin moneda → null

Reglas de medio de pago ("paymentHint"):
- Si dice con qué pagó o en qué cuenta, copia esas palabras tal cual: "25 almuerzo yape" → "yape", "con mi BCP" → "BCP"
- Si no lo dice → null. Nunca lo deduzcas del comercio

Reglas de cuenta ("account"):
- Solo si al final viene la lista de cuentas: copia exacto el nombre de la cuenta que nombra el medio de pago
- Sin lista, sin medio de pago o si no estás seguro → null

Reglas de nota:
- La nota es el comercio o el detalle; NUNCA repite la subcategoría inferida
- Con comercio: note = el comercio ("almorcé en Pardos" → "Pardos"); sin comercio: el detalle; si solo nombra la subcategoría: ""

Ejemplo:
Input: "30 en almuerzo y 15 en taxi ayer con yape"
Output: {"transactions":[{"amount":30,"date":"${f.ayer}","note":"almuerzo","isExpense":true,"subcategoryHint":null,"tagHints":[],"currencyHint":null,"paymentHint":"yape","account":null,"confidence":{"amount":1.0,"date":1.0,"merchant":0.5,"subcategory":0.0,"tags":0.0}},{"amount":15,"date":"${f.ayer}","note":"taxi","isExpense":true,"subcategoryHint":null,"tagHints":[],"currencyHint":null,"paymentHint":"yape","account":null,"confidence":{"amount":1.0,"date":1.0,"merchant":0.5,"subcategory":0.0,"tags":0.0}}]}${listaDeCuentas(c)}`;
}

/** Las reglas de `photo.read` para la web: las de `ImageVisionService.systemPrompt` del iPhone. */
export function promptDeFoto(c: CatalogoDeCaptura, hoy: string): string {
  const f = contextoDeFecha(hoy);
  const dolar = c.divisa && ["USD", "MXN", "COP", "ARS", "CLP", "CAD", "AUD", "UYU", "NZD", "SGD", "HKD"].includes(c.divisa)
    ? `"${c.divisa}" (the user's main currency is written with $)`
    : `null (a "$" alone does not say which dollar it is)`;
  const cuentas = c.cuentas.length
    ? `\n\nThe user's accounts (copy the exact name into "account" only if the payment words point to one):\n${c.cuentas.map((x) => `- ${x.nombre} (${[x.divisa, x.tipo].filter(Boolean).join(", ")})`).join("\n")}`
    : "";
  return `You are a financial transaction extractor. Analyze images and extract transaction data.

Image types:
- "single": One transaction (bank alert, notification)
- "list": Multiple transactions (bank history, statement)
- "receipt": Photo of a receipt (extract TOTAL only)
- "unknown": Cannot identify as financial

Rules:
- Merchant: the shop, service or person. If you recognize the business, write its known trade name instead of the legal company name or a terminal code. Never the bank, the wallet (Yape, Plin) or the card.
- MerchantKind: what the merchant sells, from your general knowledge of that business. Exactly one of: ${PHOTO_MERCHANT_KINDS.join(", ")}. null if you do not know.
- Note: null, unless a short detail helps to know where the money went (branch, city). Never the bank's template text, operation numbers or card digits.
- Amounts: No currency symbol, expenses are NEGATIVE, income is POSITIVE
- Dates: ALWAYS convert to YYYY-MM-DD format. ${f.texto.replace("Contexto de fecha: hoy es", "Today is").replace("; ayer fue", "; yesterday was").replace(/\. Un día.*$/, ".")} A day and month without year is in the current year.
- Currency (ISO 4217 or null): "US$" → "USD"; "$" alone → ${dolar}; "€" → "EUR"; "S/" → "PEN"; "£" → "GBP"; "R$" → "BRL"; "zł" → "PLN"; "MX$" → "MXN"; any other ISO code written → that code; none → null
- ${lineaDeDivisas(c)}
- Payment: the words that say how it was paid, copied exactly as printed (card or account name, wallet, "cash", masked digits). null if the image does not say it.
- Account: only if the user's accounts are listed, the name of the one account the payment words point to, copied exactly. null otherwise. Never invent one.

Respond ONLY with valid JSON (no markdown, no explanation):
{
  "imageType": "single",
  "transactions": [{"amount": -45.50, "date": "${f.hoy}", "merchant": "Starbucks", "note": null, "currency": null, "payment": null, "account": null, "merchantKind": "restaurant"}],
  "confidence": {"overall": 0.95, "imageType": 0.90}
}${cuentas}`;
}

/** Los tipos de comercio de la foto (`VisionMerchantKind`, `gateway/src/ai/routes.ts`). */
const PHOTO_MERCHANT_KINDS = [
  "supermarket", "restaurant", "delivery", "bar", "nightlife", "pharmacy", "health", "beauty", "personal_care",
  "clothing", "electronics", "home", "gifts", "fuel", "parking", "vehicle_service", "rideshare", "public_transport",
  "travel", "streaming", "software", "phone_internet", "utilities", "fitness", "sports", "education", "entertainment",
  "hobbies", "pet_store", "vet", "insurance", "bank_fee", "taxes", "rent",
] as const;

/**
 * Del tipo de comercio de la foto a una subcategoría de la persona, por palabras de su nombre (en los idiomas de la app).
 * Es una sugerencia: solo los tipos sin duda, y la primera subcategoría de gasto que case. El iPhone hace lo mismo con su
 * banco de comercios (`VisionMerchantKind.fromCatalog`); la web no lo tiene y se queda con lo que no admite duda.
 */
const PALABRAS_POR_TIPO: Readonly<Record<string, readonly string[]>> = {
  supermarket: ["supermerc", "supermark", "supermarch", "mercado", "groceries", "lebensmittel"],
  restaurant: ["restaur", "ristorant", "comida fuera", "eating out"],
  delivery: ["delivery", "domicilio", "lieferdienst"],
  bar: ["bar", "cafe", "cafeteria", "coffee"],
  pharmacy: ["farmacia", "pharmac", "apotheke", "farmacie", "drug"],
  fuel: ["gasolina", "combustible", "fuel", "gas station", "tanken", "carburant", "benzin"],
  parking: ["estacionamiento", "parking", "parken", "parcheggi"],
  rideshare: ["taxi", "uber", "rideshare"],
  public_transport: ["transporte publico", "public transport", "bus", "metro"],
  streaming: ["streaming", "suscripcion", "subscription"],
  phone_internet: ["internet", "telefono", "phone", "movil"],
  utilities: ["servicios", "utilities", "luz", "agua"],
  fitness: ["gimnasio", "gym", "fitness"],
  clothing: ["ropa", "clothing", "vestuario", "kleidung"],
  pet_store: ["mascota", "pet"],
  rent: ["alquiler", "rent", "arriendo", "miete"],
};

export function subcategoriaPorTipoDeComercio(tipo: unknown, c: CatalogoDeCaptura): string | null {
  if (typeof tipo !== "string") return null;
  const palabras = PALABRAS_POR_TIPO[tipo];
  if (!palabras) return null;
  const s = c.subcategorias.find((x) => !x.esIngreso && palabras.some((p) => ` ${plegar(x.nombre)} `.includes(p.length <= 3 ? ` ${p} ` : p)));
  return s?.id ?? null;
}

// ── La normalización ──

const FECHA_RE = /^\d{4}-\d{2}-\d{2}$/;

/** Una fecha válida y no posterior a hoy; si no, hoy (como «hoy si no la dijo» del iPhone). */
export function fechaDePropuesta(v: unknown, hoy: string): string {
  if (typeof v !== "string" || !FECHA_RE.test(v)) return hoy;
  const d = new Date(`${v}T12:00:00Z`);
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== v) return hoy;
  return v > hoy ? hoy : v;
}

function divisaDePropuesta(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const d = v.trim().toUpperCase();
  return /^[A-Z]{3}$/.test(d) && d in STATIC_RATES_PER_USD ? d : null;
}

function importeDePropuesta(v: unknown): number | null {
  const n = typeof v === "number" ? v : typeof v === "string" ? Number(v.replace(",", ".")) : NaN;
  if (!Number.isFinite(n) || n === 0) return null;
  const a = Math.round(Math.abs(n) * 100) / 100;
  return a > 0 && a < 1e12 ? a : null;
}

/**
 * La cuenta que propone la IA: existe en el catálogo (nombre exacto, sin tildes ni mayúsculas) y una palabra de su nombre
 * de 3 letras o más está escrita en el medio de pago o en la frase. Si no, `null`: la página pone la de siempre.
 */
export function cuentaDePropuesta(nombre: unknown, pistas: (string | null | undefined)[], c: CatalogoDeCaptura): string | null {
  if (typeof nombre !== "string" || !nombre.trim()) return null;
  const n = plegar(nombre);
  const cuenta = c.cuentas.find((x) => plegar(x.nombre) === n);
  if (!cuenta) return null;
  const texto = ` ${plegar(pistas.filter((x): x is string => typeof x === "string").join(" "))} `;
  const palabras = plegar(cuenta.nombre).split(/[^\p{L}\p{N}]+/u).filter((w) => w.length >= 3);
  return palabras.some((w) => texto.includes(w)) ? cuenta.id : null;
}

function subcategoriaDePropuesta(nombre: unknown, esIngreso: boolean, c: CatalogoDeCaptura): string | null {
  if (typeof nombre !== "string" || !nombre.trim()) return null;
  const n = plegar(nombre);
  return c.subcategorias.find((s) => s.esIngreso === esIngreso && plegar(s.nombre) === n)?.id ?? null;
}

function etiquetasDePropuesta(v: unknown, c: CatalogoDeCaptura): string[] {
  if (!Array.isArray(v)) return [];
  const out: string[] = [];
  for (const x of v) {
    if (typeof x !== "string") continue;
    const t = c.etiquetas.find((e) => plegar(e.nombre) === plegar(x));
    if (t && !out.includes(t.id)) out.push(t.id);
  }
  return out;
}

function descripcionDePropuesta(...vs: unknown[]): string {
  for (const v of vs) if (typeof v === "string" && v.trim()) return v.trim().replace(/\s+/g, " ").slice(0, 120);
  return "";
}

/** El JSON de una respuesta de chat (forma OpenAI), sin el envoltorio de markdown que a veces pone el modelo. */
export function jsonDeRespuesta(body: unknown): unknown {
  const texto = textoDeRespuesta(body);
  if (!texto) return null;
  const limpio = texto.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "");
  try {
    return JSON.parse(limpio);
  } catch {
    return null;
  }
}

/** De la respuesta de `text.parse` (`TEXT_PARSE_SCHEMA`) a propuestas. Sin importe ni nota no hay nada que proponer. */
export function propuestasDeTexto(json: unknown, frase: string, c: CatalogoDeCaptura, hoy: string): Propuesta[] {
  const lista = (json as { transactions?: unknown } | null)?.transactions;
  if (!Array.isArray(lista)) return [];
  const out: Propuesta[] = [];
  for (const raw of lista) {
    if (out.length >= PROPUESTAS_MAX) break;
    if (!raw || typeof raw !== "object") continue;
    const t = raw as Record<string, unknown>;
    const importe = importeDePropuesta(t.amount);
    const descripcion = descripcionDePropuesta(t.note);
    if (importe === null && !descripcion) continue;
    const esIngreso = t.isExpense === false;
    out.push({
      tipo: esIngreso ? "ingreso" : "gasto",
      importe,
      divisa: divisaDePropuesta(t.currencyHint),
      fecha: fechaDePropuesta(t.date, hoy),
      descripcion,
      cuenta: cuentaDePropuesta(t.account, [typeof t.paymentHint === "string" ? t.paymentHint : null, frase], c),
      subcategoria: subcategoriaDePropuesta(t.subcategoryHint, esIngreso, c),
      etiquetas: etiquetasDePropuesta(t.tagHints, c),
    });
  }
  return out;
}

/** De la respuesta de `photo.read` (`PHOTO_SCHEMA`) a propuestas: el signo dice el tipo (negativo, gasto). */
export function propuestasDeFoto(json: unknown, c: CatalogoDeCaptura, hoy: string): Propuesta[] {
  const o = json as { imageType?: unknown; transactions?: unknown } | null;
  if (!o || o.imageType === "unknown" || !Array.isArray(o.transactions)) return [];
  const out: Propuesta[] = [];
  for (const raw of o.transactions) {
    if (out.length >= PROPUESTAS_MAX) break;
    if (!raw || typeof raw !== "object") continue;
    const t = raw as Record<string, unknown>;
    const importe = importeDePropuesta(t.amount);
    const descripcion = descripcionDePropuesta(t.merchant, t.note);
    if (importe === null && !descripcion) continue;
    const esIngreso = typeof t.amount === "number" && t.amount > 0;
    out.push({
      tipo: esIngreso ? "ingreso" : "gasto",
      importe,
      divisa: divisaDePropuesta(t.currency),
      fecha: fechaDePropuesta(t.date, hoy),
      descripcion,
      cuenta: cuentaDePropuesta(t.account, [typeof t.payment === "string" ? t.payment : null], c),
      subcategoria: esIngreso ? null : subcategoriaPorTipoDeComercio(t.merchantKind, c),
      etiquetas: [],
    });
  }
  return out;
}

// ── Las rutas ──

/** Lee una frase con `text.parse` contra el catálogo. La usan el texto y la voz. */
async function leerFrase(p: PeticionDeIA, frase: string, c: CatalogoDeCaptura): Promise<{ ok: true; propuestas: Propuesta[] } | WebAIFailure> {
  const hoy = dayInZone(new Date(p.nowMs), c.zona);
  const r = await p.chat({
    task: "text.parse",
    body: { messages: [{ role: "system", content: promptDeTexto(c, hoy) }, { role: "user", content: frase }] },
    timeZone: c.zona,
  });
  if (!r.ok) return r;
  const json = jsonDeRespuesta(r.body);
  if (json === null) return { ok: false, error: "upstream", detail: "sin_json" };
  return { ok: true, propuestas: propuestasDeTexto(json, frase, c, hoy) };
}

async function manejarCapturaDeTexto(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerCapturaDeTexto(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "texto" };
  const c = await catalogoDeCaptura(p, pet.zona);
  const r = await leerFrase(p, pet.texto, c);
  if (!r.ok) return r;
  return { ok: true, body: respuestaDeCaptura("texto", r.propuestas, c) };
}

async function manejarCapturaDeFoto(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerCapturaDeFoto(p.cuerpo.valor);
  if (!pet.ok) return pet.motivo === "grande" ? { ok: false, error: "too_large" } : { ok: false, error: "invalid", detail: `foto_${pet.motivo}` };
  const c = await catalogoDeCaptura(p, pet.zona);
  const hoy = dayInZone(new Date(p.nowMs), c.zona);
  const r = await p.chat({
    task: "photo.read",
    body: {
      messages: [
        { role: "system", content: promptDeFoto(c, hoy) },
        { role: "user", content: [{ type: "image_url", image_url: { url: pet.dataUrl, detail: "high" } }] },
      ],
    },
    timeZone: c.zona,
  });
  if (!r.ok) return r;
  const json = jsonDeRespuesta(r.body);
  if (json === null) return { ok: false, error: "upstream", detail: "sin_json" };
  return { ok: true, body: respuestaDeCaptura("foto", propuestasDeFoto(json, c, hoy), c) };
}

/** El idioma de la transcripción: ISO 639-1 («es-PE» → «es»; el chino, «zh»). */
function idiomaDeVoz(idioma: string): string {
  return idioma.split("-")[0]!.toLowerCase().slice(0, 3);
}

async function manejarCapturaDeVoz(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
  const tipo = tipoDeVoz(p.cuerpo.mimeType);
  if (!tipo) return { ok: false, error: "invalid", detail: "voz_tipo" };
  // El tope de la ruta deja sitio a la envoltura del multipart; el del audio es este.
  if (p.cuerpo.bytes.byteLength > VOZ_MAX_BYTES) return { ok: false, error: "too_large" };
  const { idioma, zona } = idiomaYZona(p.cuerpo.campos ?? {});
  const c = await catalogoDeCaptura(p, zona);
  // Los términos de la persona ayudan a escribir bien comercios y nombres, como en el iPhone.
  const terminos = [...c.subcategorias.map((s) => s.nombre), ...c.cuentas.map((x) => x.nombre)].slice(0, 100).join("\n");
  const t = await p.transcribir({
    task: "voice.transcribe",
    audio: p.cuerpo.bytes,
    mimeType: p.cuerpo.mimeType,
    filename: `nota.${VOZ_EXTENSIONES[tipo]}`,
    language: idiomaDeVoz(idioma),
    ...(terminos ? { prompt: terminos } : {}),
  });
  if (!t.ok) return t;
  const texto = typeof (t.body as { text?: unknown } | null)?.text === "string" ? (t.body as { text: string }).text.trim() : "";
  // Sin palabras no hay nada que leer: se dice sin gastar la lectura (la nota ya contó al transcribir).
  if (!texto) return { ok: true, body: respuestaDeCaptura("voz", [], c, "") };
  const r = await leerFrase(p, texto.slice(0, CAPTURA_TEXTO_MAX), c);
  if (!r.ok) return r;
  return { ok: true, body: respuestaDeCaptura("voz", r.propuestas, c, texto.slice(0, CAPTURA_TEXTO_MAX)) };
}
