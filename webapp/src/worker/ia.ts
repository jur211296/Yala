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
import { loadPrefs, TOOL_CORES, type ToolContext } from "../../../shared-core/src/toolCore";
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
export type CuerpoDeIA = { tipo: "json"; valor: unknown } | { tipo: "audio"; bytes: Uint8Array; mimeType: string };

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
  /** Qué cuerpo acepta. `audio`: `Content-Type: audio/*`, los bytes tal cual. */
  cuerpo: "json" | "audio";
  /** Tope del cuerpo en bytes (el JSON general de la web es de 4 KB y no basta para una foto o una nota). */
  maxBytes: number;
  manejar: (p: PeticionDeIA) => Promise<RespuestaDeIA>;
}

export type MapaDeIA = ReadonlyMap<string, RutaDeIA>;

/**
 * Las rutas de IA, por dirección exacta (`/api/ia/…`). La parte 6 dejó la puerta; cada parte siguiente añade aquí las suyas
 * (parte 7: el chat de Yala IA y sus preguntas sugeridas, al final del fichero).
 */
export const RUTAS_DE_IA: MapaDeIA = new Map<string, RutaDeIA>([
  ["/api/ia/chat", { alcance: "completa", cuerpo: "json", maxBytes: 32 * 1024, manejar: (p) => manejarChat(p) }],
  ["/api/ia/sugerencias", { alcance: "completa", cuerpo: "json", maxBytes: 1024, manejar: (p) => manejarSugerencias(p) }],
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
  if (!AUDIO_RE.test(tipo)) return null;
  const bytes = new Uint8Array(await request.arrayBuffer());
  if (bytes.byteLength > ruta.maxBytes) return "grande";
  if (bytes.byteLength === 0) return null;
  return { tipo: "audio", bytes, mimeType: tipo };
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
