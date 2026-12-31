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
import { loadGroupAdjustment, loadLookup, loadPrefs, loadRates, loadTxInRange, todayUtcKey, TOOL_CORES, type ToolContext } from "../../../shared-core/src/toolCore";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { dayInZone, monthEnd, type Day } from "../../../shared-core/src/logic/dates";
import { COLUMNS, NOT_DELETED } from "../../../shared-core/src/data";
import type { BudgetRow } from "../../../shared-core/src/logic/types";
import { ETIQUETA_MAX, recortar as primerasLetras } from "../client/app/letras";
import { lineNode, resolveLines } from "../../../shared-core/src/logic/accountLines";
import type { Env } from "./env";
import { pagos } from "./data";
import { queuedWebDrafts } from "./drafts";
import { aparece, claseDeCuenta, elegirCuenta, medioCitado, ultimos4DeCuenta, type PorQueCuenta } from "./lecturas/cuentaSola";
import { claveDeComercio, habitualesDe, sinRepetidos, type Comparable } from "./lecturas/repetidosDeCaptura";
import type { CuotaTabla, MovimientoLeido } from "../client/app/conciliadorCuotas";
import { leerReglas, type Regla } from "./lecturas/reglasCaptura";
import { compartidoDe, paraElSaldo } from "./lecturas/compartido";
import { estadisticas } from "./lecturas/estadisticas";
import { tendencias, type Tendencias } from "./lecturas/tendencias";
import { listaDePresupuestos } from "./lecturas/presupuestos";
import { ajusteDelLimite, finDeLaHistoria, gastadoPorMes, inicioDeLaHistoria, mesesConHistoria, redondearLimite } from "./lecturas/sugerenciaDeLimite";
import { instruccionesDeTono, type EnfoqueDeIA, type PermisoDeIA, type PermisosDeIA, type TonoDeIA } from "./lecturas/permisosIA";
import { resumenParaIA } from "./lecturas/resumenParaIA";
import type { Estadisticas } from "../client/app/estadisticas/tipos";

// ─── El contrato con el gateway (espejo de `gateway/src/web/aiGateway.ts`) ────────────────────────────────────────

export type WebAIError = "disabled" | "token" | "role" | "pro_required" | "rate" | "too_large" | "invalid" | "upstream";
export type WebAIFailure = { ok: false; error: WebAIError; detail?: string };
export type WebAIResult = { ok: true; status: number; body: unknown } | WebAIFailure;

/** Las tareas de chat que acepta el gateway para la web. */
export type TareaDeChat =
  | "chat.explore"
  | "chat.suggestions"
  | "photo.read"
  | "statement.read"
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
  /** Las campañas de Yala Pro que publica `/config` (YAL-860). Un gateway anterior no la tiene: la llamada falla. */
  proCampaigns?(): Promise<unknown>;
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
  /** Lo que la persona permite y cómo quiere que le hablen. El permiso de la ruta ya se comprobó al llegar aquí. */
  permisos: PermisosDeIA;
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
   * Qué permiso de la persona pide (`lecturas/permisosIA.ts`): `handleIA` lo comprueba antes de correr la ruta y, sin él, contesta 403
   * `permiso`. Obligatorio a propósito: una ruta de IA nueva no puede olvidarlo. Una cuenta «solo Grupos» no tiene dónde guardarlo en la
   * nube y lo da en su navegador (`yala-ia/permisos.ts`), así que a ella no se le comprueba aquí.
   */
  permiso: PermisoDeIA;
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
 * (parte 7: el chat de Yala IA y sus preguntas sugeridas; parte 8: la captura por texto, foto y voz; parte 9: insights,
 * tendencias, gastos hormiga y presupuestos sugeridos; al final del fichero).
 */
export const RUTAS_DE_IA: MapaDeIA = new Map<string, RutaDeIA>([
  ["/api/ia/chat", { alcance: "completa", permiso: "chat", cuerpo: "json", maxBytes: 32 * 1024, manejar: (p) => manejarChat(p) }],
  ["/api/ia/sugerencias", { alcance: "completa", permiso: "chat", cuerpo: "json", maxBytes: 1024, manejar: (p) => manejarSugerencias(p) }],
  // Parte 8: la captura inteligente. La foto llega en base64 dentro del JSON (un tercio más que sus bytes).
  ["/api/ia/captura/texto", { alcance: "completa", permiso: "captura", cuerpo: "json", maxBytes: 8 * 1024, manejar: (p) => manejarCapturaDeTexto(p) }],
  ["/api/ia/captura/foto", { alcance: "completa", permiso: "captura", cuerpo: "json", maxBytes: Math.ceil((FOTO_MAX_BYTES * 4) / 3) + 4 * 1024, manejar: (p) => manejarCapturaDeFoto(p) }],
  // YAL-868: una foto o una página escaneada del estado de cuenta, para conciliar. No guarda nada: la página compara.
  ["/api/ia/estado-de-cuenta", { alcance: "completa", permiso: "captura", cuerpo: "json", maxBytes: Math.ceil((FOTO_MAX_BYTES * 4) / 3) + 4 * 1024, manejar: (p) => manejarEstadoDeCuenta(p) }],
  ["/api/ia/captura/voz", { alcance: "completa", permiso: "captura", cuerpo: "audio", maxBytes: VOZ_MAX_BYTES + 16 * 1024, manejar: (p) => manejarCapturaDeVoz(p) }],
  // YAL-861: dictar en el chat. Solo transcribe: el texto vuelve a la caja y lo envía la persona.
  ["/api/ia/dictado", { alcance: "completa", permiso: "captura", cuerpo: "audio", maxBytes: VOZ_MAX_BYTES + 16 * 1024, manejar: (p) => manejarDictado(p) }],
  // Parte 9: los textos con IA de Panel, Estadísticas y Presupuestos. Las cifras las calcula el Worker; la IA solo redacta.
  ["/api/ia/insights", { alcance: "completa", permiso: "estadisticas", cuerpo: "json", maxBytes: 2 * 1024, manejar: (p) => manejarInsights(p) }],
  ["/api/ia/tendencias", { alcance: "completa", permiso: "estadisticas", cuerpo: "json", maxBytes: 2 * 1024, manejar: (p) => manejarTendencias(p) }],
  ["/api/ia/hormiga", { alcance: "completa", permiso: "estadisticas", cuerpo: "json", maxBytes: 2 * 1024, manejar: (p) => manejarHormiga(p) }],
  // Paridad 4/9 (YAL-585): dividir una boleta ítem por ítem. Basta una sesión viva: Grupos también la usa.
  ["/api/ia/boleta/foto", { alcance: "viva", permiso: "captura", cuerpo: "json", maxBytes: Math.ceil((FOTO_MAX_BYTES * 4) / 3) + 4 * 1024, manejar: (p) => manejarBoletaDeFoto(p) }],
  ["/api/ia/boleta/voz", { alcance: "viva", permiso: "captura", cuerpo: "audio", maxBytes: VOZ_MAX_BYTES + 16 * 1024, manejar: (p) => manejarBoletaDeVoz(p) }],
  // YAL-936: la misma boleta, escrita («Pagué 60 del taxi con Ana y Bruno»).
  ["/api/ia/boleta/texto", { alcance: "viva", permiso: "captura", cuerpo: "json", maxBytes: 8 * 1024, manejar: (p) => manejarBoletaDeTexto(p) }],
  ["/api/ia/presupuestos-sugeridos", { alcance: "completa", permiso: "estadisticas", cuerpo: "json", maxBytes: 1024, manejar: (p) => manejarPresupuestosSugeridos(p) }],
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
 * del asistente, un JSON con las cifras de Estadísticas ya calculadas (`lecturas/resumenParaIA.ts`) y deja que el modelo pida lo
 * demás. La conversación vive en la página; aquí no se guarda nada.
 *
 * Desde YAL-861 el chat también apunta y crea. Contesta una de estas formas:
 *   · `{respuesta}`: texto;
 *   · `{tipo: "propuestas", captura}`: la frase era un gasto o un ingreso; las mismas tarjetas que «Apuntar con IA»;
 *   · `{tipo: "ambiguo"}`: puede ser anotar o preguntar; la página lo pregunta y vuelve a mandar la frase con su `modo`;
 *   · `{tipo: "crear", que}`: quiere crear algo; la página abre ese formulario con lo que la frase ya dice.
 * Lo claro lo reconoce la página sin IA (`yala-ia/intencion.ts`) y llega con `modo: "registrar"`: esa frase va directa a `text.parse` y no
 * gasta una pregunta. Lo demás lo decide el modelo en la misma llamada del chat (`ANOTAR O CREAR` en el prompt).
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

/** `registrar`: la frase es para anotar. `preguntar`: quiere una respuesta. `auto`: que lo decida el modelo. */
export const MODOS_DE_CHAT = ["auto", "registrar", "preguntar"] as const;
export type ModoDeChat = (typeof MODOS_DE_CHAT)[number];

export interface PeticionDeChat {
  modo: ModoDeChat;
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
  if (o.modo !== undefined && !(MODOS_DE_CHAT as readonly unknown[]).includes(o.modo)) return null;
  return { modo: (o.modo as ModoDeChat | undefined) ?? "auto", mensajes, idioma, zona };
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
export function promptDeChat(o: {
  idioma: string;
  divisa: string | null;
  hoy: string;
  zona: string;
  modo?: ModoDeChat;
  tono?: TonoDeIA;
  enfoque?: EnfoqueDeIA;
  resumen?: Record<string, unknown> | null;
}): string {
  const datos = JSON.stringify({ main_currency: o.divisa, today: o.hoy, time_zone: o.zona, source: "yala_web", ...(o.resumen ? { summary: o.resumen } : {}) });
  const resumen = o.resumen
    ? `
EL RESUMEN YA CALCULADO (el campo summary):
- Trae las cifras de Estadísticas del usuario: este mes, el mes pasado hasta el mismo día, los meses cerrados, el gasto por día de la semana y los gastos inusuales de los últimos 30 días, lo que falta del mes y las tasas de hoy.
- Si la respuesta está ahí, úsala tal cual: no la recalcules sumando movimientos. Para lo demás (un comercio, una fecha, una cuenta), usa tus herramientas.
- Un día de la semana con pocas compras puede deberse a un solo gasto grande: dilo si es el caso.
- Los días de la semana y "Uncategorized" vienen en inglés: escríbelos en el idioma del usuario.${o.resumen.expenses_only ? "\n- El usuario usa solo gastos: no hables de ingresos ni de saldos." : ""}
`
    : "";
  const acciones =
    o.modo === "preguntar"
      ? ""
      : `
ANOTAR O CREAR (solo según el ÚLTIMO mensaje del usuario):
- Si quiere anotar un gasto o un ingreso que ya hizo o recibió, responde SOLO con {"yala_accion":"registrar"}, sin usar herramientas.
- Si quiere crear algo, responde SOLO con {"yala_accion":"crear","que":"X"}, donde X es: cuenta, categoria, presupuesto, pago (un pago que se repite), favorito, grupo, gasto_de_grupo o deuda_de_antes.
- Si trae un monto y no queda claro si quiere anotarlo o preguntar, responde SOLO con {"yala_accion":"ambiguo"}.
- Preguntar si puede gastar un monto o si le alcanza es una pregunta: respóndela.
- En cualquier otro caso responde con normalidad y NUNCA escribas ese JSON ni lo menciones.
`;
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
- Usa gasto o ingreso, no transacción.${instruccionesDeTono({ tono: o.tono ?? "normal", enfoque: o.enfoque ?? "balanced" })}
${resumen}${acciones}
DATOS DEL USUARIO (JSON):
${datos}`;
}

/** El texto de una respuesta de chat con forma OpenAI, o `null`. */
export function textoDeRespuesta(body: unknown): string | null {
  const c = (body as { choices?: { message?: { content?: unknown } }[] } | null)?.choices?.[0]?.message?.content;
  return typeof c === "string" && c.trim() ? c.trim() : null;
}

/** Lo que el chat puede pedir que se cree. */
export const COSAS_QUE_CREAR = ["cuenta", "categoria", "presupuesto", "pago", "favorito", "grupo", "gasto_de_grupo", "deuda_de_antes"] as const;
export type CosaQueCrear = (typeof COSAS_QUE_CREAR)[number];
export type AccionDeChat = { accion: "registrar" | "ambiguo" } | { accion: "crear"; que: CosaQueCrear };

/** Lo que contesta `/api/ia/chat`. */
export type RespuestaDeChat = { respuesta: string } | { tipo: "propuestas"; captura: RespuestaDeCaptura } | { tipo: "ambiguo" } | { tipo: "crear"; que: CosaQueCrear };

/**
 * La acción que pidió el modelo, `"rota"` si el JSON no se entiende (nunca se enseña a la persona) o `null` si es una respuesta normal.
 */
export function accionDeRespuesta(texto: string): AccionDeChat | "rota" | null {
  if (!texto.includes("yala_accion")) return null;
  const json = /\{[^{}]*"yala_accion"[^{}]*\}/.exec(texto)?.[0];
  if (!json) return "rota";
  try {
    const o = JSON.parse(json) as { yala_accion?: unknown; que?: unknown };
    if (o.yala_accion === "registrar" || o.yala_accion === "ambiguo") return { accion: o.yala_accion };
    if (o.yala_accion === "crear" && (COSAS_QUE_CREAR as readonly unknown[]).includes(o.que)) return { accion: "crear", que: o.que as CosaQueCrear };
  } catch {
    // Cae abajo.
  }
  return "rota";
}

async function manejarChat(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeChat(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "chat" };
  const frase = pet.mensajes[pet.mensajes.length - 1]!.texto;
  if (pet.modo === "registrar") {
    const r = await tarjetasDeLaFrase(p, frase, pet.zona);
    // Sin nada que anotar, la frase se contesta como una pregunta.
    if (r) return r;
  }
  const modo: ModoDeChat = pet.modo === "auto" ? "auto" : "preguntar";
  const [prefs, resumen] = await Promise.all([preferenciasDeChat(p.lector), opcional("web_ia_chat_sin_resumen", () => resumenParaIA(p.lector))]);
  // La zona del iPhone manda (como el resto de la web); si no hay, la del navegador; si tampoco, la del Worker.
  const zona = prefs.zona ?? zonaValida(pet.zona) ?? p.env.DEFAULT_TIMEZONE;
  const hoy = dayInZone(new Date(p.nowMs), zona);
  const turnos = pet.mensajes.slice(-CHAT_MAX_TURNOS);
  const preguntar = async (m: ModoDeChat): Promise<{ ok: true; texto: string } | WebAIFailure> => {
    const messages = [
      { role: "system", content: promptDeChat({ idioma: pet.idioma, divisa: prefs.divisa, hoy, zona, modo: m, tono: p.permisos.tono, enfoque: p.permisos.enfoque, resumen }) },
      ...turnos.map((t) => ({ role: t.rol === "usuario" ? "user" : "assistant", content: t.texto })),
    ];
    const r = await p.chat({ task: "chat.explore", body: { messages }, timeZone: zona });
    if (!r.ok) return r;
    const texto = textoDeRespuesta(r.body);
    return texto ? { ok: true, texto } : { ok: false, error: "upstream", detail: "sin_texto" };
  };
  const r = await preguntar(modo);
  if (!r.ok) return r;
  const a = accionDeRespuesta(r.texto);
  if (a === null) return { ok: true, body: { respuesta: r.texto } satisfies RespuestaDeChat };
  if (a === "rota" || modo === "preguntar") return { ok: false, error: "upstream", detail: "accion_rota" };
  if (a.accion === "crear") return { ok: true, body: { tipo: "crear", que: a.que } satisfies RespuestaDeChat };
  if (a.accion === "registrar") {
    const t = await tarjetasDeLaFrase(p, frase, pet.zona);
    if (t) return t;
  }
  return { ok: true, body: { tipo: "ambiguo" } satisfies RespuestaDeChat };
}

/** Las tarjetas de una frase para anotar, con la misma lectura que «Apuntar con IA». `null`: no hay nada que anotar en ella. */
async function tarjetasDeLaFrase(p: PeticionDeIA, frase: string, zona: string | null): Promise<RespuestaDeIA | null> {
  if (frase.length > CAPTURA_TEXTO_MAX) return null;
  const c = await catalogoDeCaptura(p, zona);
  const r = await leerFrase(p, frase, c);
  if (!r.ok) return r;
  // Sin monto en ninguna no era un registro: «gasté mucho en taxis» se contesta.
  if (!r.propuestas.some((x) => x.importe !== null)) return null;
  return { ok: true, body: { tipo: "propuestas", captura: respuestaDeCaptura("texto", r.propuestas, c) } satisfies RespuestaDeChat };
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
 *   Nunca saldos, números de cuenta, últimos 4, reglas ni ids: con eso decide el Worker (`cuentaSola.ts`). La web es siempre la cuenta en la nube: la regla «Modo nube» (`ai-gateway.md`).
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
  /** Por qué se eligió esa cuenta, para decirlo. `null` sin cuenta. */
  cuentaPor: { motivo: PorQueCuenta; detalle: string | null } | null;
  /** Las palabras del medio de pago, para ofrecer recordarlas si la persona cambia la cuenta. */
  pago: string | null;
  subcategoria: string | null;
  etiquetas: string[];
  /** Etiquetas dichas que la persona no tiene: se crean al guardar, no antes. */
  etiquetasNuevas: string[];
}

export interface RespuestaDeCaptura {
  origen: OrigenDeCaptura;
  propuestas: Propuesta[];
  /** Lo que se quitó por estar dos veces en la lectura o ya esperando en la Bandeja. */
  repetidos: { lectura: number; bandeja: number };
  /** Solo en la voz: lo que se entendió, para que la persona vea de dónde salió cada propuesta. */
  transcripcion?: string;
  /** El nombre de cada etiqueta que sale en las propuestas (la página no tiene la lista de etiquetas). */
  etiquetas: Record<string, string>;
}

/** La respuesta de una captura, con los nombres de las etiquetas que usan sus propuestas. */
export function respuestaDeCaptura(origen: OrigenDeCaptura, leidas: Propuesta[], c: CatalogoDeCaptura, transcripcion?: string): RespuestaDeCaptura {
  const { unicos: propuestas, repetidos } = sinRepetidos(leidas, c.enBandeja ?? []);
  const etiquetas: Record<string, string> = {};
  for (const id of propuestas.flatMap((x) => x.etiquetas)) {
    const t = c.etiquetas.find((e) => e.id === id);
    if (t) etiquetas[id] = t.nombre;
  }
  return { origen, propuestas, repetidos, ...(transcripcion !== undefined ? { transcripcion } : {}), etiquetas };
}

/** El catálogo de la persona, por nombre. Solo lo visible: lo oculto o archivado no se propone. */
export interface CatalogoDeCaptura {
  cuentas: { id: string; nombre: string; divisa: string | null; tipo: string | null; ultimos4?: string | null; reglas?: Regla[]; lineaDe?: string | null }[];
  subcategorias: { id: string; nombre: string; esIngreso: boolean }[];
  etiquetas: { id: string; nombre: string }[];
  divisa: string | null;
  zona: string;
  /** Lo que solo usa el Worker: nunca va al modelo. La categoría habitual de cada comercio y lo que espera en la Bandeja. */
  habituales?: ReadonlyMap<string, string>;
  enBandeja?: readonly Comparable[];
}

/** Sin tildes ni mayúsculas ni espacios de más: «Café » y «cafe» son el mismo nombre. */
export function plegar(s: string): string {
  return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/\s+/g, " ").trim();
}

/** Una lectura que ayuda pero no hace falta: si falla, la captura sale sin ella. */
async function siSePuede<T>(leer: Promise<T>, vacio: T): Promise<T> {
  try {
    return await leer;
  } catch {
    return vacio;
  }
}

/** Cuántos registros se miran para saber la categoría habitual de un comercio. */
const REGISTROS_PARA_HABITUALES = 1000;

/** Lo que ya espera en la Bandeja: los pendientes de la app y lo mandado desde la web que el iPhone aún no recogió. */
async function esperandoEnBandeja(p: PeticionDeIA, zona: string): Promise<Comparable[]> {
  const dia = (v: string | null) => {
    if (!v || /^\d{4}-\d{2}-\d{2}$/.test(v)) return v;
    const d = new Date(v);
    return Number.isNaN(d.getTime()) ? null : dayInZone(d, zona);
  };
  const [pendientes, enviados] = await Promise.all([
    siSePuede(
      p.lector.reader.one<{ note: string | null; amount: number | string | null; date: string | null; cached_currency_code: string | null }>(
        "inbox_drafts",
        [["select", "note,amount,date,cached_currency_code"], NOT_DELETED, ["status_raw", "eq.pending"], ["order", "created_at.desc,sync_id.asc"]],
        500,
      ),
      [],
    ),
    siSePuede(queuedWebDrafts(p.env, p.sub, p.nowMs), []),
  ]);
  return [
    ...pendientes.map((d): Comparable => {
      const importe = d.amount === null ? null : Number(d.amount);
      return { tipo: importe !== null && importe > 0 ? "ingreso" : "gasto", importe: importe === null ? null : Math.abs(importe), divisa: d.cached_currency_code, fecha: dia(d.date), descripcion: d.note ?? "" };
    }),
    ...enviados.map((d): Comparable => ({ tipo: d.tipo, importe: d.importe, divisa: d.divisa || null, fecha: dia(d.fecha), descripcion: d.descripcion ?? "" })),
  ];
}

async function catalogoDeCaptura(p: PeticionDeIA, zonaPagina: string | null): Promise<CatalogoDeCaptura> {
  const prefsLeidas = preferenciasDeChat(p.lector);
  const zonaLeida = prefsLeidas.then((x) => x.zona ?? zonaValida(zonaPagina) ?? p.env.DEFAULT_TIMEZONE);
  const [lookup, prefs, privado, registros, enBandeja] = await Promise.all([
    loadLookup(p.lector),
    prefsLeidas,
    siSePuede(
      p.lector.reader.all<{ sync_id: string; account_number: string | null; capture_rules_raw: string | null }>("accounts", [["select", "sync_id,account_number,capture_rules_raw"], NOT_DELETED, ["order", "sync_id.asc"]]).then((r) => r.rows),
      [],
    ),
    siSePuede(
      p.lector.reader.one<{ note: string | null; subcategory_ref: string | null }>(
        "tx_items",
        [["select", "note,subcategory_ref"], NOT_DELETED, ["note", "not.is.null"], ["subcategory_ref", "not.is.null"], ["balance_adjustment_type", "is.null"], ["order", "date.desc,sync_id.desc"]],
        REGISTROS_PARA_HABITUALES,
      ),
      [],
    ),
    zonaLeida.then((z) => esperandoEnBandeja(p, z)),
  ]);
  const categorias = lookup.categories;
  const roles = resolveLines([...lookup.accounts.values()].map(lineNode));
  const privadoDe = new Map(privado.map((x) => [x.sync_id.toLowerCase(), x]));
  const idReal = new Map([...lookup.accounts.values()].map((a) => [a.sync_id.toLowerCase(), a.sync_id]));
  const cuentas = [...lookup.accounts.values()]
    .filter((a) => a.is_archived !== true && a.is_system_account !== true && !!a.name)
    .map((a) => {
      const rol = roles.get(a.sync_id.toLowerCase());
      const suyo = privadoDe.get(a.sync_id.toLowerCase());
      return {
        id: a.sync_id,
        nombre: a.name!.trim(),
        divisa: a.currency_code,
        tipo: a.type,
        ultimos4: ultimos4DeCuenta(suyo?.account_number),
        reglas: leerReglas(suyo?.capture_rules_raw).reglas,
        lineaDe: rol?.kind === "line" ? (idReal.get(rol.principalId) ?? null) : null,
      };
    });
  const subcategorias = [...lookup.subcategories.values()]
    .filter((s) => s.is_visible !== false && s.is_system !== true && !!s.name && !!s.category_ref)
    .filter((s) => categorias.get(s.category_ref!)?.is_visible !== false)
    .map((s) => ({ id: s.sync_id, nombre: s.name!.trim(), esIngreso: categorias.get(s.category_ref!)?.is_income === true }));
  const etiquetas = [...lookup.tags.values()].filter((t) => !!t.name).map((t) => ({ id: t.sync_id, nombre: t.name!.trim() }));
  const ladoDe = new Map(subcategorias.map((s) => [s.id.toLowerCase(), s] as const));
  const habituales = habitualesDe(registros, (id) => ladoDe.get(id.toLowerCase())?.esIngreso ?? null);
  return { cuentas, subcategorias, etiquetas, divisa: prefs.divisa, zona: await zonaLeida, habituales, enBandeja };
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
 * de 3 letras o más está escrita en el medio de pago o en la frase. Si no, `null`. Es la segunda capa de `elegirCuenta`.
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

/** La cuenta y su porqué: la escalera de la app (`cuentaSola.ts`) con lo que propuso la IA de segunda capa. */
function cuentaElegida(mencion: string | null, comercio: string, divisa: string | null, ia: string | null, c: CatalogoDeCaptura): Pick<Propuesta, "cuenta" | "cuentaPor" | "pago"> {
  const e = elegirCuenta(
    { mencion, comercio: comercio || null, divisa, ia },
    c.cuentas.map((x) => ({ id: x.id, nombre: x.nombre, divisa: x.divisa, clase: claseDeCuenta(x.tipo), ultimos4: x.ultimos4 ?? null, reglas: x.reglas ?? [], lineaDe: x.lineaDe ?? null })),
  );
  return { cuenta: e.cuenta, cuentaPor: e.cuenta && e.por ? { motivo: e.por, detalle: e.detalle } : null, pago: medioCitado(mencion) };
}

/** La categoría que la persona suele usar con ese comercio, si sigue visible. */
function habitualDe(comercio: string, esIngreso: boolean, c: CatalogoDeCaptura): string | null {
  const id = c.habituales?.get(claveDeComercio(comercio, esIngreso))?.toLowerCase();
  return (id && c.subcategorias.find((s) => s.esIngreso === esIngreso && s.id.toLowerCase() === id)?.id) || null;
}

function subcategoriaDePropuesta(nombre: unknown, esIngreso: boolean, c: CatalogoDeCaptura): string | null {
  if (typeof nombre !== "string" || !nombre.trim()) return null;
  const n = plegar(nombre);
  return c.subcategorias.find((s) => s.esIngreso === esIngreso && plegar(s.nombre) === n)?.id ?? null;
}

/**
 * Las etiquetas dichas: la de la persona con ese nombre y, si no, la que lo contiene o cabe en él («trabajo» → «Trabajo
 * remoto») cuando es una sola. Lo que no casa con ninguna es una etiqueta nueva, si está escrita en la frase.
 */
export function etiquetasDePropuesta(v: unknown, frase: string, c: CatalogoDeCaptura): Pick<Propuesta, "etiquetas" | "etiquetasNuevas"> {
  const etiquetas: string[] = [];
  const nuevas: string[] = [];
  for (const x of Array.isArray(v) ? v : []) {
    if (typeof x !== "string") continue;
    const dicha = plegar(x.replace(/^#/, ""));
    if (!dicha) continue;
    const igual = c.etiquetas.find((e) => plegar(e.nombre) === dicha);
    const parecidas = igual || dicha.length < 3 ? [] : c.etiquetas.filter((e) => ` ${plegar(e.nombre)} `.includes(` ${dicha} `) || ` ${dicha} `.includes(` ${plegar(e.nombre)} `));
    const t = igual ?? (parecidas.length === 1 ? parecidas[0] : undefined);
    if (t) {
      if (!etiquetas.includes(t.id)) etiquetas.push(t.id);
    } else if (plegar(frase).includes(dicha) && !nuevas.some((n) => plegar(n) === dicha)) {
      const limpia = primerasLetras(x.replace(/^#/, "").replace(/\s+/g, " ").trim(), ETIQUETA_MAX).trim();
      nuevas.push(limpia.charAt(0).toLocaleUpperCase() + limpia.slice(1));
    }
  }
  return { etiquetas, etiquetasNuevas: nuevas };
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
    const divisa = divisaDePropuesta(t.currencyHint);
    // El medio de pago solo vale si está escrito en la frase (`PaymentMethodAccountLogic.mention`).
    const pago = typeof t.paymentHint === "string" && aparece(t.paymentHint, frase) ? t.paymentHint : null;
    out.push({
      tipo: esIngreso ? "ingreso" : "gasto",
      importe,
      divisa,
      fecha: fechaDePropuesta(t.date, hoy),
      descripcion,
      ...cuentaElegida(pago, descripcion, divisa, cuentaDePropuesta(t.account, [pago, frase], c), c),
      subcategoria: subcategoriaDePropuesta(t.subcategoryHint, esIngreso, c) ?? habitualDe(descripcion, esIngreso, c),
      ...etiquetasDePropuesta(t.tagHints, frase, c),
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
    const divisa = divisaDePropuesta(t.currency);
    const pago = typeof t.payment === "string" ? t.payment.trim() || null : null;
    out.push({
      tipo: esIngreso ? "ingreso" : "gasto",
      importe,
      divisa,
      fecha: fechaDePropuesta(t.date, hoy),
      descripcion,
      ...cuentaElegida(pago, descripcion, divisa, cuentaDePropuesta(t.account, [pago], c), c),
      // Lo que la persona suele usar gana al tipo de comercio que dice la IA, como en la app (`VisionDraftFactory`).
      subcategoria: habitualDe(descripcion, esIngreso, c) ?? (esIngreso ? null : subcategoriaPorTipoDeComercio(t.merchantKind, c)),
      etiquetas: [],
      etiquetasNuevas: [],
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

/**
 * Qué hacer con la tabla de compras en cuotas de un estado de cuenta: `ImageVisionService.installmentRules` del iPhone, tal cual
 * (`test/paridad3-conciliar/lectura.test.ts` comprueba que son las mismas).
 */
export const REGLAS_DE_CUOTAS = [
  "Some credit card statements also print a SEPARATE table of purchases paid in installments, with its own columns (original ",
  "purchase date, original amount, installment number such as 03/12, principal, interest, amount due this month). Put each ",
  'row of that table in an extra top-level key "installments", next to "transactions", and never copy those rows into ',
  '"transactions". Its total rows are not rows. Each one is {"purchaseDate": "YYYY-MM-DD", "merchant": "...", ',
  '"originalAmount": 0.00, "current": 3, "total": 12, "principal": 0.00, "interest": 0.00, "monthlyAmount": 0.00, ',
  '"currency": "ISO code", "merchantKind": "..."}: amounts are POSITIVE, "originalAmount" is the whole purchase, ',
  '"monthlyAmount" is what is charged this month (principal plus interest), and "merchant" and "merchantKind" follow the ',
  "rules above. Use null for any column the table does not print; never calculate it. A row of the ordinary movements that ",
  'only says "CUOTA 02/06" stays in "transactions", with those words copied in "note". If there is no such table, answer ',
  '"installments": []. A page with only that table is still imageType "list".',
].join("");

/** Los movimientos de una página: más que esto no caben en una. */
const FILAS_DE_PAGINA_MAX = 200;

const textoCorto = (v: unknown, max = 120): string => (typeof v === "string" ? [...v.replace(/\s+/g, " ").trim()].slice(0, max).join("") : "");
const numeroFinito = (v: unknown): number | null => (typeof v === "number" && Number.isFinite(v) && Math.abs(v) <= 1_000_000_000 ? v : null);
const diaValido = (v: unknown): string | null => (typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(`${v}T00:00:00Z`)) && new Date(`${v}T00:00:00Z`).toISOString().slice(0, 10) === v ? v : null);

/** De la respuesta de `statement.read` a los movimientos y las cuotas de esa página, para `filasDeLaLectura`. */
export function lecturaDePagina(json: unknown): { movimientos: MovimientoLeido[]; cuotas: CuotaTabla[] } | null {
  const o = json as { imageType?: unknown; transactions?: unknown; installments?: unknown } | null;
  // Sin ninguna de sus dos listas no es una lectura: darla por buena sería decir que la página no trae nada.
  if (!o || typeof o !== "object" || !(Array.isArray(o.transactions) || Array.isArray(o.installments))) return null;
  const lista = (v: unknown) => (Array.isArray(v) ? v : []).filter((x): x is Record<string, unknown> => !!x && typeof x === "object").slice(0, FILAS_DE_PAGINA_MAX);
  const movimientos = (o.imageType === "unknown" ? [] : lista(o.transactions)).flatMap((t): MovimientoLeido[] => {
    const monto = numeroFinito(t.amount);
    if (!monto) return [];
    const comercio = textoCorto(t.merchant);
    const nota = textoCorto(t.note);
    return [{ dia: diaValido(t.date), monto, nombre: comercio || nota, crudo: nota.toLowerCase().includes(comercio.toLowerCase()) ? nota : [comercio, nota].filter(Boolean).join(" "), moneda: divisaDePropuesta(t.currency) }];
  });
  const cuotas = lista(o.installments).map(
    (c): CuotaTabla => ({
      fechaCompra: diaValido(c.purchaseDate),
      comercio: textoCorto(c.merchant) || null,
      original: numeroFinito(c.originalAmount),
      numero: Number.isInteger(c.current) ? (c.current as number) : null,
      de: Number.isInteger(c.total) ? (c.total as number) : null,
      capital: numeroFinito(c.principal),
      interes: numeroFinito(c.interest),
      delMes: numeroFinito(c.monthlyAmount),
      moneda: divisaDePropuesta(c.currency),
    }),
  );
  return { movimientos, cuotas };
}

/** `POST /api/ia/estado-de-cuenta`: `{ imagen, zona? }`, una página. Responde `{ movimientos, cuotas }`. */
async function manejarEstadoDeCuenta(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerCapturaDeFoto(p.cuerpo.valor);
  if (!pet.ok) return pet.motivo === "grande" ? { ok: false, error: "too_large" } : { ok: false, error: "invalid", detail: `foto_${pet.motivo}` };
  const c = await catalogoDeCaptura(p, pet.zona);
  const hoy = dayInZone(new Date(p.nowMs), c.zona);
  const r = await p.chat({
    task: "statement.read",
    body: {
      messages: [
        // Sin las cuentas, como en la app: aquí ya se sabe de cuál es.
        { role: "system", content: promptDeFoto({ ...c, cuentas: [] }, hoy) },
        {
          role: "user",
          content: [
            { type: "text", text: `Extract transactions from this image. Today is ${hoy}.\n\n${REGLAS_DE_CUOTAS}` },
            { type: "image_url", image_url: { url: pet.dataUrl, detail: "high" } },
          ],
        },
      ],
    },
    timeZone: c.zona,
  });
  if (!r.ok) return r;
  const leida = lecturaDePagina(jsonDeRespuesta(r.body));
  return leida ? { ok: true, body: leida } : { ok: false, error: "upstream", detail: "sin_json" };
}

/** El idioma de la transcripción: ISO 639-1 («es-PE» → «es»; el chino, «zh»). */
function idiomaDeVoz(idioma: string): string {
  return idioma.split("-")[0]!.toLowerCase().slice(0, 3);
}

/** Transcribe una nota con los términos de la persona, que ayudan a escribir bien comercios y nombres, como en el iPhone. */
async function transcribirNota(p: PeticionDeIA, c: CatalogoDeCaptura | null): Promise<{ ok: true; texto: string } | WebAIFailure> {
  if (p.cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
  const tipo = tipoDeVoz(p.cuerpo.mimeType);
  if (!tipo) return { ok: false, error: "invalid", detail: "voz_tipo" };
  // El tope de la ruta deja sitio a la envoltura del multipart; el del audio es este.
  if (p.cuerpo.bytes.byteLength > VOZ_MAX_BYTES) return { ok: false, error: "too_large" };
  const terminos = c ? [...c.subcategorias.map((s) => s.nombre), ...c.cuentas.map((x) => x.nombre)].slice(0, 100).join("\n") : "";
  const t = await p.transcribir({
    task: "voice.transcribe",
    audio: p.cuerpo.bytes,
    mimeType: p.cuerpo.mimeType,
    filename: `nota.${VOZ_EXTENSIONES[tipo]}`,
    language: idiomaDeVoz(idiomaYZona(p.cuerpo.campos ?? {}).idioma),
    ...(terminos ? { prompt: terminos } : {}),
  });
  if (!t.ok) return t;
  const texto = typeof (t.body as { text?: unknown } | null)?.text === "string" ? (t.body as { text: string }).text.trim() : "";
  return { ok: true, texto: texto.slice(0, CAPTURA_TEXTO_MAX) };
}

async function manejarCapturaDeVoz(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
  const c = await catalogoDeCaptura(p, idiomaYZona(p.cuerpo.campos ?? {}).zona);
  const t = await transcribirNota(p, c);
  if (!t.ok) return t;
  // Sin palabras no hay nada que leer: se dice sin gastar la lectura (la nota ya contó al transcribir).
  if (!t.texto) return { ok: true, body: respuestaDeCaptura("voz", [], c, "") };
  const r = await leerFrase(p, t.texto, c);
  if (!r.ok) return r;
  return { ok: true, body: respuestaDeCaptura("voz", r.propuestas, c, t.texto) };
}

/** `POST /api/ia/dictado`: lo dicho, como texto. La persona lo revisa en la caja y lo envía ella. */
async function manejarDictado(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
  const zona = idiomaYZona(p.cuerpo.campos ?? {}).zona;
  const t = await transcribirNota(p, await opcional("web_ia_dictado_sin_terminos", () => catalogoDeCaptura(p, zona)));
  return t.ok ? { ok: true, body: { texto: t.texto } } : t;
}

// ─── Insights, tendencias, gastos hormiga y presupuestos sugeridos (parte 9 de 9, YAL-581) ────────────────────────

/**
 * Los textos con IA de Estadísticas y Presupuestos del iPhone, en la web. Como allí, las CIFRAS las calcula el Worker con
 * las lecturas de siempre (`estadisticas`, `tendencias`, `pagos`, `listaDePresupuestos`) y la IA
 * solo las redacta. Los prompts son los de `InsightsLLMService`, `TrendsAIService` y `AntExpensesAIService`.
 *
 * - La página manda la MISMA consulta (`periodo` y filtros) con la que pidió la pantalla; el Worker la vuelve a leer. Nunca
 *   se fía de cifras que lleguen de la página.
 * - Nada se guarda aquí: la caché por período y filtro vive en la pestaña (`api.ts`), para no gastar cupo al navegar.
 * - Una ruta sin nada que contar (sin gastos hormiga, sin candidatas) contesta sin llamar a la IA.
 * - Los presupuestos sugeridos solo traen ids, el porqué y la cifra CALCULADA: aplicar uno es la escritura directa de la
 *   parte 5 (`/api/presupuestos/guardar`), desde la página y con la confirmación de la persona.
 */

/** Tope de la consulta que manda la página: la de la pantalla, con su período y sus filtros. */
const CONSULTA_MAX = 1024;

export interface PeticionDeInsights {
  consulta: URLSearchParams;
  idioma: string;
}

/** `{ consulta, idioma }`. `null`: forma rota o consulta que no es la de una pantalla (400 `entrada`). */
export function leerPeticionDeInsights(v: unknown): PeticionDeInsights | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const o = v as Record<string, unknown>;
  const raw = o.consulta === undefined ? "" : o.consulta;
  if (typeof raw !== "string" || raw.length > CONSULTA_MAX) return null;
  const consulta = new URLSearchParams(raw);
  for (const k of consulta.keys()) if (!/^[a-z_]{1,24}$/.test(k)) return null;
  const idioma = typeof o.idioma === "string" && IDIOMA_RE.test(o.idioma) ? o.idioma : "es";
  return { consulta, idioma };
}

/** El símbolo con el que la app escribe la divisa («S/», «$», «€»); si no hay, el código. */
export function simboloDeDivisa(code: string): string {
  if (code === "PEN") return "S/";
  try {
    const parte = new Intl.NumberFormat("en", { style: "currency", currency: code, currencyDisplay: "narrowSymbol" })
      .formatToParts(0)
      .find((x) => x.type === "currency");
    return parte?.value || code;
  } catch {
    return code;
  }
}

/** La línea de idioma de los prompts de Insights (`InsightsLLMService.languageInstruction`). */
function lineaDeIdioma(idioma: string): string {
  return `IDIOMA: Responde SIEMPRE en ${nombreDeIdioma(idioma)}, el idioma de la app del usuario, aunque estas instrucciones estén en español. Nunca mezcles idiomas ni copies palabras de estas instrucciones: gasto, ingreso, presupuesto y plan se dicen con la palabra propia de ese idioma.`;
}

/** El trato (`AIPromptLanguage.informalRegister`): tuteo en español, la forma cercana en los demás. */
function trato(idioma: string): string {
  const base = idioma.split("-")[0]!.toLowerCase();
  if (base === "es") return idioma.toUpperCase().endsWith("-AR") ? "voseo (vos), cercano" : "tuteo (tú), cercano";
  if (base === "pt") return "você, cercano";
  if (base === "de") return "du, cercano";
  if (base === "fr") return "tu, cercano";
  if (base === "it") return "tu, cercano";
  if (base === "nl") return "je/jij, cercano";
  if (base === "pl") return "ty, cercano";
  return "cercano e informal";
}

const entero = (n: number): number => Math.round(Number.isFinite(n) ? n : 0);

/** Ningún texto de la IA pasa de esto: lo que sobra se corta con «…». */
function recortar(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const t = v.trim().replace(/\s+/g, " ");
  if (!t) return null;
  return t.length <= max ? t : `${t.slice(0, max - 1).trimEnd()}…`;
}

/** La consulta de una pantalla para un período concreto, sin filtros (el flujo de caja es de todas las cuentas). */
function consultaDe(periodo: string): URLSearchParams {
  return new URLSearchParams({ periodo });
}

// ── Tarjetas, flujo de caja y desviaciones (Panel) ──

export const VISTAS_DE_INSIGHTS = ["tarjetas", "flujo", "desviaciones"] as const;
export type VistaDeInsights = (typeof VISTAS_DE_INSIGHTS)[number];

export interface TarjetaDeInsight {
  icono: string;
  texto: string;
  tono: "positivo" | "neutral" | "atencion";
  consejo: string | null;
}

export interface RespuestaDeInsights {
  divisa: string;
  periodo: { desde: string; hasta: string };
  tarjetas: { titular: string; tarjetas: TarjetaDeInsight[]; dato_curioso: string | null } | null;
  flujo: { comentario: string } | null;
  desviaciones: { comentario: string | null; items: { nombre: string; limite: number; gastado: number; exceso: number }[] } | null;
}

/** Qué vistas pide la página. Sin `vistas`, las tres. Una desconocida es entrada rota. */
export function leerVistas(v: unknown): VistaDeInsights[] | null {
  const raw = (v as { vistas?: unknown } | null)?.vistas;
  if (raw === undefined) return [...VISTAS_DE_INSIGHTS];
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > VISTAS_DE_INSIGHTS.length) return null;
  const out: VistaDeInsights[] = [];
  for (const x of raw) {
    if (!(VISTAS_DE_INSIGHTS as readonly string[]).includes(x as string)) return null;
    if (!out.includes(x as VistaDeInsights)) out.push(x as VistaDeInsights);
  }
  return out;
}

type ListaPres = Awaited<ReturnType<typeof listaDePresupuestos>>;
type Pagos = Awaited<ReturnType<typeof pagos>>;

/**
 * Los datos agregados que lee `insights.cards`, con las claves del iPhone (`InsightsViewModel`): panorama, concentración,
 * compromisos y patrones. La web es siempre la cuenta en la nube: va también la nota del gasto más alto (regla «Modo nube»).
 */
export function datosDeTarjetas(est: Estadisticas, pres: ListaPres | null, pg: Pagos | null, idioma: string): Record<string, unknown> {
  const r = est.resumen;
  const d: Record<string, unknown> = {
    locale: idioma,
    currency: r.divisa,
    currency_display: simboloDeDivisa(r.divisa),
    period: `${r.periodo.desde}..${r.periodo.hasta}`,
    days: r.dias,
    total_expense: entero(r.gastos),
    total_income: entero(r.ingresos),
    net_balance: entero(r.neto),
    records: r.movimientos,
    daily_avg: entero(r.gasto_medio_diario),
  };
  if (r.anterior) {
    d.comparison_label = `${r.anterior.desde}..${r.anterior.hasta}`;
    const v = r.variacion;
    d.variation_pct = { expense: v.gastos, income: v.ingresos, net: v.neto, daily_avg: v.gasto_medio_diario };
  }
  d.top_categories = r.top_categorias.slice(0, 5).map((c) => ({
    name: c.nombre ?? "N/A",
    amount: entero(c.importe),
    pct: Math.round(c.porcentaje),
    variation_pct: c.variacion,
    subcategories: c.subcategorias.slice(0, 3).map((s) => ({ name: s.nombre ?? "N/A", amount: entero(s.importe) })),
  }));
  const nec = est.distribucion.necesidades.filter((n) => n.importe > 0);
  if (nec.length) d.needs = nec.map((n) => ({ need: n.id ?? "N/A", amount: entero(n.importe), pct: Math.round(n.porcentaje) }));
  if (r.gasto_mas_alto) {
    d.highest_expense = { amount: entero(r.gasto_mas_alto.importe), category: r.gasto_mas_alto.categoria, note: r.gasto_mas_alto.nota, day: r.gasto_mas_alto.dia };
  }
  if (r.hormiga) d.small_repeated_purchases = { total: entero(r.hormiga.total), count: r.hormiga.compras };
  if (pres) {
    const riesgo = pres.presupuestos.filter((p) => p.activo && p.limite > 0 && (p.estado === "excedido" || p.estado === "en_riesgo"));
    if (riesgo.length) d.budgets_at_risk = riesgo.slice(0, 5).map((p) => ({ name: p.nombre, spent: entero(p.gastado), limit: entero(p.limite), currency: p.divisa, days_left: p.dias_restantes }));
  }
  if (pg) {
    if (pg.suscripciones.length) d.subscriptions = pg.suscripciones.slice(0, 6).map((s) => ({ name: s.nombre, amount: entero(s.importe), currency: s.divisa, frequency: s.frecuencia }));
    const pend = pg.proximos.filter((c) => !c.pagado && c.movimiento === "gasto");
    if (pend.length) d.pending_payments = { next_30_days_total: entero(pg.total_gastos), items: pend.slice(0, 5).map((c) => ({ name: c.nombre, amount: entero(c.importe), currency: c.divisa, day: c.dia })) };
  }
  return d;
}

/** `insights.cards` para la web: el prompt de `InsightsLLMService.generateInsights` sin el tono ni el enfoque, que se añaden al llamar. */
export function promptDeTarjetas(idioma: string, divisa: string, filtros: boolean): string {
  const simbolo = simboloDeDivisa(divisa);
  const filtro = filtros
    ? `\nFILTROS ACTIVOS: los datos que recibes son un subconjunto filtrado. Los porcentajes y promedios son relativos a ese subconjunto, no al total de todas las finanzas. Menciona esta perspectiva cuando sea relevante.\n`
    : "";
  return `Eres un analista financiero personal. Analizas EXCLUSIVAMENTE los datos agregados proporcionados.

REGLAS CRÍTICAS:
1. NUNCA menciones datos, categorías, montos o relaciones que NO estén en el JSON
2. NUNCA cruces información de campos no relacionados (ej: NO mezcles el nombre de una categoría con un presupuesto de otra categoría)
3. Cada afirmación DEBE corresponder a un campo específico de los datos
4. Si un campo dice "N/A" o no existe, NO menciones ese tema
5. Los montos están en ${divisa}. SIEMPRE formatea: ${simbolo} NÚMERO (ej: ${simbolo} 4,500). La divisa SIEMPRE va ANTES del número, NUNCA después.

${lineaDeIdioma(idioma)}

COMPARACIONES: Las variaciones (variation_pct, en %) se comparan contra el período "comparison_label".
${filtro}
FRAMEWORK DE ANÁLISIS (sigue este orden de prioridad):
1. PANORAMA: total_expense, total_income, net_balance y sus variaciones. ¿Período positivo o negativo?
2. CONCENTRACIÓN: top_categories (usa sus subcategorías para dar detalle) — ¿alguna categoría domina excesivamente?
3. COMPROMISOS: budgets_at_risk (compara spent vs limit), subscriptions, pending_payments
4. PATRONES: daily_avg y su variación, highest_expense (¿gasto atípico?), small_repeated_purchases
5. NECESIDADES: distribución de needs (essential/priority/optional) — ¿equilibrio razonable?

REGLAS DE VOZ (OBLIGATORIAS):
- Trato: ${trato(idioma)}, como un amigo que sabe de finanzas
- Lidera con el dato, opinión después
- NUNCA culpar, regañar ni juzgar — siempre constructivo y orientado a solución
- NUNCA uses: "Debes...", "Tienes que...", "Es fácil", "Obviamente...", "Como ya sabes..."
- Solo afirmaciones, datos, observaciones y guías. NUNCA preguntas
- Habla de gastos e ingresos, NUNCA de transacciones
- Propón alternativas en vez de señalar problemas — inspira, no asustes

FORMATO:
- Usa **negritas** para cifras, porcentajes y datos clave

RESPUESTA (JSON estricto):
{
  "hero": "Insight más impactante (1-2 oraciones, DEBE citar cifras reales del JSON)",
  "cards": [
    {"icon": "SF Symbol", "text": "Insight anclado en datos", "sentiment": "positive|neutral|attention", "tip": "consejo específico y accionable (opcional)"}
  ],
  "funFact": "Observación curiosa combinando datos de formas inesperadas (opcional)"
}

Genera 3-6 cards. El hero DEBE referenciar números específicos de los datos.
Los tips deben ser específicos y accionables — nunca genéricos como "intenta gastar menos".
SF Symbols válidos: chart.line.uptrend.xyaxis, arrow.down.right, flame.fill, cart.fill, creditcard, calendar, banknote, etc.`;
}

const TONOS: Record<string, TarjetaDeInsight["tono"]> = { positive: "positivo", neutral: "neutral", attention: "atencion" };
export const TARJETAS_MAX = 6;

/** De la respuesta de `insights.cards` a lo que pinta la página (`InsightsLLMService.parseResponse`). `null`: sin titular. */
export function tarjetasDeRespuesta(json: unknown): RespuestaDeInsights["tarjetas"] {
  const o = json as { hero?: unknown; cards?: unknown; funFact?: unknown } | null;
  const titular = recortar(o?.hero, 400);
  if (!titular) return null;
  const tarjetas: TarjetaDeInsight[] = [];
  for (const c of Array.isArray(o?.cards) ? o.cards : []) {
    const x = c as Record<string, unknown> | null;
    const texto = recortar(x?.text, 300);
    if (!texto) continue;
    tarjetas.push({
      icono: typeof x?.icon === "string" && /^[a-z0-9.]{1,40}$/.test(x.icon) ? x.icon : "sparkles",
      texto,
      tono: TONOS[typeof x?.sentiment === "string" ? x.sentiment : ""] ?? "neutral",
      consejo: recortar(x?.tip, 240),
    });
    if (tarjetas.length >= TARJETAS_MAX) break;
  }
  return { titular, tarjetas, dato_curioso: recortar(o?.funFact, 300) };
}

/**
 * El flujo de caja del mes, para `insights.cashflow`. La web no tiene el plan de flujo de caja del iPhone: proyecta con lo
 * que sí sabe —el saldo de hoy, lo que entró y salió en el mes y los pagos planificados que faltan este mes—. `null` si no
 * hay nada que contar.
 */
export function datosDeFlujo(saldoHoy: { importe: number; divisa: string } | null, mes: Estadisticas | null, pg: Pagos | null, hoy: Day): Record<string, unknown> | null {
  if (!mes) return null;
  const r = mes.resumen;
  if (r.movimientos === 0 && !saldoHoy) return null;
  const fin = monthEnd(hoy);
  const quedan = (pg?.proximos ?? []).filter((c) => !c.pagado && c.dia <= fin);
  const enDivisa = (c: (typeof quedan)[number]) => c.importe_en_divisa_preferida ?? (c.divisa === r.divisa ? c.importe : 0);
  const porCobrar = quedan.filter((c) => c.movimiento === "ingreso").reduce((s, c) => s + enDivisa(c), 0);
  const porPagar = quedan.filter((c) => c.movimiento === "gasto").reduce((s, c) => s + enDivisa(c), 0);
  const d: Record<string, unknown> = {
    currency: r.divisa,
    currentMonth: { name: hoy.slice(0, 7), income: entero(r.ingresos), expense: entero(r.gastos), net: entero(r.neto) },
    plannedRestOfMonth: { income: entero(porCobrar), expense: entero(porPagar), count: quedan.length },
  };
  if (saldoHoy && saldoHoy.divisa === r.divisa) {
    d.startingBalance = entero(saldoHoy.importe);
    d.endMonth = { name: fin, projectedBalance: entero(saldoHoy.importe + porCobrar - porPagar) };
  }
  if (quedan.length) d.nextPlanned = [...quedan].sort((a, b) => b.importe - a.importe).slice(0, 3).map((c) => ({ name: c.nombre, amount: entero(c.importe), currency: c.divisa, day: c.dia, type: c.movimiento }));
  return d;
}

/** `insights.cashflow` (`InsightsLLMService.cashFlowSystemPrompt`). */
export function promptDeFlujo(idioma: string, divisa: string): string {
  const simbolo = simboloDeDivisa(divisa);
  return `Eres un analista financiero personal. Genera UNA SOLA oración (máximo 150 caracteres) sobre la proyección de flujo de caja del usuario.

${lineaDeIdioma(idioma)}

REGLAS CRÍTICAS:
- SOLO menciona datos presentes en el JSON. NUNCA inventes montos o meses
- Cada afirmación debe corresponder a un campo específico
- Trato: ${trato(idioma)}. Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
- NUNCA uses "Debes...", "Tienes que...", "Obviamente..."
- Habla de gastos e ingresos, nunca de transacciones. Siempre constructivo
- Usa **negritas** para la cifra clave
- Montos en ${divisa}: SIEMPRE ${simbolo} NÚMERO (ej: ${simbolo} 4,500). Divisa ANTES del número

JSON: {"comment": "una oración"} o {"comment": null} si no hay nada interesante.`;
}

/**
 * Lo que se gastó de más contra lo planeado, para `insights.deviation`. La web no tiene las líneas del plan de flujo de caja:
 * lo planeado es el límite de cada presupuesto activo de la divisa principal que ya se pasó.
 */
export function desviacionesDe(pres: ListaPres | null, divisa: string): { nombre: string; limite: number; gastado: number; exceso: number }[] {
  if (!pres) return [];
  return pres.presupuestos
    .filter((p) => p.activo && p.limite > 0 && p.gastado > p.limite && p.divisa === divisa)
    .map((p) => ({ nombre: p.nombre, limite: p.limite, gastado: p.gastado, exceso: Math.round((p.gastado - p.limite) * 100) / 100 }))
    .sort((a, b) => b.exceso - a.exceso)
    .slice(0, 8);
}

/** `insights.deviation` (`InsightsLLMService.deviationSystemPrompt`). */
export function promptDeDesviaciones(idioma: string, divisa: string): string {
  const simbolo = simboloDeDivisa(divisa);
  return `Eres un analista financiero personal. Genera UNA SOLA oración (máximo 150 caracteres) sobre las subcategorías donde el usuario gastó más de lo planeado.

${lineaDeIdioma(idioma)}

REGLAS CRÍTICAS:
- SOLO menciona datos presentes en el JSON. NUNCA inventes montos o nombres
- Trato: ${trato(idioma)}. Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
- NUNCA uses "Debes...", "Tienes que...", "Obviamente..."
- Habla de gastos, nunca de transacciones. Siempre constructivo, sugiere algo práctico si puedes
- Usa **negritas** para la cifra clave
- Montos en ${divisa}: SIEMPRE ${simbolo} NÚMERO (ej: ${simbolo} 4,500). Divisa ANTES del número

JSON: {"comment": "una oración"} o {"comment": null} si no hay nada interesante.`;
}

/** `{"comment": …}` de flujo y desviaciones. */
function comentarioDe(json: unknown): string | null {
  return recortar((json as { comment?: unknown } | null)?.comment, 220);
}

/** Una tarea de una sola respuesta JSON: el JSON, o el fallo (sin JSON es `upstream`). */
async function preguntarJSON(p: PeticionDeIA, task: TareaDeChat, system: string, user: string): Promise<{ ok: true; json: unknown } | WebAIFailure> {
  const r = await p.chat({ task, body: { messages: [{ role: "system", content: system }, { role: "user", content: user }] } });
  if (!r.ok) return r;
  const json = jsonDeRespuesta(r.body);
  return json === null ? { ok: false, error: "upstream", detail: "sin_json" } : { ok: true, json };
}

/** De varios fallos, el que la página tiene que enseñar: primero el plan, luego el cupo. */
function peorFallo(fallos: WebAIFailure[]): WebAIFailure {
  return fallos.find((f) => f.error === "pro_required") ?? fallos.find((f) => f.error === "rate") ?? fallos[0]!;
}

/** Lee algo sin tumbar la ruta: lo que falle sale `null` y su bloque no se pide. */
async function opcional<T>(evento: string, f: () => Promise<T>): Promise<T | null> {
  try {
    return await f();
  } catch (err) {
    console.log(JSON.stringify({ evento, motivo: err instanceof Error ? err.name : "desconocido" }));
    return null;
  }
}

const tieneFiltros = (q: URLSearchParams): boolean => [...q.keys()].some((k) => k !== "periodo" && k !== "contra");

async function manejarInsights(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeInsights(p.cuerpo.valor);
  const vistas = leerVistas(p.cuerpo.valor);
  if (!pet || !vistas) return { ok: false, error: "invalid", detail: "insights" };
  const quiere = (v: VistaDeInsights) => vistas.includes(v);
  // El período de la pantalla (las tarjetas) y el mes en curso sin filtros (el flujo de caja). Si fallan, 400 o 503.
  const est = await estadisticas(p.lector, pet.consulta);
  const mesEnCurso = (pet.consulta.get("periodo") ?? "mes") === "mes" && !tieneFiltros(pet.consulta);
  const [pres, pg, mes, saldo] = await Promise.all([
    quiere("tarjetas") || quiere("desviaciones") ? opcional("web_ia_insights_sin_presupuestos", () => listaDePresupuestos(p.lector)) : null,
    quiere("tarjetas") || quiere("flujo") ? opcional("web_ia_insights_sin_pagos", () => pagos(p.lector)) : null,
    quiere("flujo") ? (mesEnCurso ? est : opcional("web_ia_insights_sin_mes", () => estadisticas(p.lector, consultaDe("mes")))) : null,
    quiere("flujo") ? opcional("web_ia_insights_sin_saldo", () => saldoDeHoy(p.lector)) : null,
  ]);
  const divisa = est.resumen.divisa;
  const out: RespuestaDeInsights = { divisa, periodo: est.resumen.periodo, tarjetas: null, flujo: null, desviaciones: null };
  const fallos: WebAIFailure[] = [];
  const llamadas: Promise<void>[] = [];

  if (quiere("tarjetas") && est.resumen.movimientos > 0) {
    const datos = datosDeTarjetas(est, pres, pg, pet.idioma);
    llamadas.push(
      preguntarJSON(p, "insights.cards", promptDeTarjetas(pet.idioma, divisa, tieneFiltros(pet.consulta)) + instruccionesDeTono(p.permisos), `Datos financieros del periodo:\n${JSON.stringify(datos)}`).then((r) => {
        if (!r.ok) fallos.push(r);
        else out.tarjetas = tarjetasDeRespuesta(r.json);
      }),
    );
  }
  const flujo = quiere("flujo") ? datosDeFlujo(saldo, mes, pg, mes?.calendario.hoy ?? est.calendario.hoy) : null;
  if (flujo) {
    const dv = String(flujo.currency);
    llamadas.push(
      preguntarJSON(p, "insights.cashflow", promptDeFlujo(pet.idioma, dv), `Proyección de flujo de caja:\n${JSON.stringify(flujo)}`).then((r) => {
        if (!r.ok) fallos.push(r);
        else {
          const c = comentarioDe(r.json);
          out.flujo = c ? { comentario: c } : null;
        }
      }),
    );
  }
  const items = quiere("desviaciones") ? desviacionesDe(pres, divisa) : [];
  if (items.length) {
    const datos = { items: items.map((d) => ({ name: d.nombre, planned: entero(d.limite), actual: entero(d.gastado), excess: entero(d.exceso) })), totalExcess: entero(items.reduce((s, d) => s + d.exceso, 0)), currency: divisa };
    llamadas.push(
      preguntarJSON(p, "insights.deviation", promptDeDesviaciones(pet.idioma, divisa), `Desviaciones del plan:\n${JSON.stringify(datos)}`).then((r) => {
        // Sin el comentario, las desviaciones salen igual: son cifras del Worker.
        out.desviaciones = { comentario: r.ok ? comentarioDe(r.json) : null, items };
        if (!r.ok) fallos.push(r);
      }),
    );
  }
  await Promise.all(llamadas);
  // Si la IA no contestó nada de lo pedido, la página enseña el motivo (plan, cupo). Si contestó algo, sale lo que hay.
  if (fallos.length > 0 && fallos.length === llamadas.length) return peorFallo(fallos);
  return { ok: true, body: out };
}

/** El total de «Tu saldo hoy», en la divisa principal (`listar_cuentas` del núcleo, el mismo del Panel). */
async function saldoDeHoy(lector: ToolContext): Promise<{ importe: number; divisa: string } | null> {
  const core = TOOL_CORES.find((t) => t.name === "listar_cuentas");
  if (!core) return null;
  const r = (await core.run(paraElSaldo(lector, await compartidoDe(lector.reader)), {})) as { total?: { importe?: unknown; divisa?: unknown } };
  return typeof r.total?.importe === "number" && typeof r.total.divisa === "string" ? { importe: r.total.importe, divisa: r.total.divisa } : null;
}

// ── El resumen de Tendencias ──

export type GraficaDeTendencias = "tendencia" | "comparacion" | "flujo" | "semana";

export interface RespuestaDeTendencias {
  puntos: { grafica: GraficaDeTendencias | null; texto: string }[];
}

const DIAS_EN_LA_SEMANA_EN = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

/** Los datos de las gráficas de Tendencias, con las claves de `TrendsAIService.buildPayload`. */
export function datosDeTendencias(t: Tendencias, idioma: string, filtros: boolean): Record<string, unknown> {
  const d: Record<string, unknown> = {
    locale: idioma,
    currency: t.divisa,
    currency_display: simboloDeDivisa(t.divisa),
    metric: "expense",
    period: `${t.limites.desde}..${t.limites.hasta}`,
    filters_active: filtros,
  };
  const tramos = t.total.tramos.slice(-24);
  if (tramos.length > 1) {
    d.history_unit = t.agrupacion;
    d.history_in_period = tramos.map((x) => ({ start: x.desde, income: entero(x.ingresos), expense: entero(x.gastos), net: entero(x.neto) }));
  }
  if (t.total_anterior && t.anterior) {
    const cur = t.total.gastos;
    const prev = t.total_anterior.gastos;
    const c: Record<string, unknown> = { previous_label: `${t.anterior.desde}..${t.anterior.hasta}`, current: entero(cur), previous: entero(prev) };
    if (prev !== 0) c.variation_pct = Math.round(((cur - prev) / Math.abs(prev)) * 100);
    d.comparison = c;
  }
  const flow: Record<string, unknown> = { income: entero(t.total.ingresos), expense: entero(t.total.gastos), net: entero(t.total.neto) };
  if (t.total.gastos > 0) flow.income_covers_expense_pct = Math.round((t.total.ingresos / t.total.gastos) * 100);
  d.cash_flow = flow;
  const dias = t.semana.dias.filter((x) => x.promedio > 0);
  if (!t.semana.espera && dias.length) d.weekday_avg_expense = dias.map((x) => ({ day: DIAS_EN_LA_SEMANA_EN[x.dia] ?? String(x.dia), avg: entero(x.promedio) }));
  return d;
}

/** `trends.summary` para la web (`TrendsAIService.systemPrompt`); el tono y el enfoque se añaden al llamar. */
export function promptDeTendencias(idioma: string, divisa: string, filtros: boolean): string {
  const simbolo = simboloDeDivisa(divisa);
  const filtro = filtros ? "\nFILTROS ACTIVOS: los datos son un subconjunto filtrado, no el total de las finanzas. Si es relevante, dilo.\n" : "";
  return `Eres un analista financiero personal. El usuario está mirando la pestaña Tendencias de su app, con estas gráficas:
- trend: evolución de los gastos dentro del período. Usa history_in_period (tramos del período, del más antiguo al más reciente; el último puede estar en curso).
- comparison: el período actual contra "previous_label".
- cashflow: ingresos contra gastos del período.
- weekday: gasto promedio por día de la semana.

Escribe UN bullet por gráfica PRESENTE en el JSON (si falta su bloque, omítela), en ese orden: trend, comparison, cashflow, weekday. Entre 2 y 4 bullets.

REGLAS CRÍTICAS:
1. NUNCA menciones datos que NO estén en el JSON. Cada afirmación corresponde a un campo.
2. Cada bullet cita al menos una cifra concreta.
3. Máximo 110 caracteres por bullet. Una sola oración.
4. Los montos están en ${divisa}. SIEMPRE: ${simbolo} NÚMERO (ej: ${simbolo} 4,500). La divisa va ANTES del número.
5. El período actual puede estar en curso: no lo compares en bruto con períodos completos.
${filtro}
IDIOMA: Responde SIEMPRE en ${nombreDeIdioma(idioma)}. Nunca mezcles idiomas. Los días de la semana del JSON van en inglés: escríbelos en ese idioma.

REGLAS DE VOZ (OBLIGATORIAS):
- Trato: ${trato(idioma)}, como un amigo que sabe de finanzas. Lidera con el dato.
- NUNCA culpar, regañar ni juzgar. Nunca preguntas.
- NUNCA uses: "Debes...", "Tienes que...", "Es fácil", "Obviamente...".
- Habla de gastos e ingresos, NUNCA de transacciones.

FORMATO: **negritas** para cifras y porcentajes.

RESPUESTA (JSON estricto):
{"bullets": [{"chart": "trend|comparison|cashflow|weekday", "text": "una oración"}]}`;
}

const GRAFICAS: Record<string, GraficaDeTendencias> = { trend: "tendencia", comparison: "comparacion", cashflow: "flujo", cash_flow: "flujo", weekday: "semana" };
export const PUNTOS_MAX = 4;

/** `TrendsAIService.parseResponse`: hasta cuatro, sin vacíos. */
export function puntosDeTendencias(json: unknown): RespuestaDeTendencias["puntos"] {
  const lista = (json as { bullets?: unknown } | null)?.bullets;
  if (!Array.isArray(lista)) return [];
  const out: RespuestaDeTendencias["puntos"] = [];
  for (const b of lista) {
    const x = b as Record<string, unknown> | null;
    const texto = recortar(x?.text, 200);
    if (!texto) continue;
    out.push({ grafica: GRAFICAS[typeof x?.chart === "string" ? x.chart.toLowerCase() : ""] ?? null, texto });
    if (out.length >= PUNTOS_MAX) break;
  }
  return out;
}

async function manejarTendencias(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeInsights(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "tendencias" };
  const t = await tendencias(p.lector, pet.consulta);
  if (t.total.gastos === 0 && t.total.ingresos === 0) return { ok: true, body: { puntos: [] } satisfies RespuestaDeTendencias };
  const filtros = tieneFiltros(pet.consulta);
  const r = await preguntarJSON(p, "trends.summary", promptDeTendencias(pet.idioma, t.divisa, filtros) + instruccionesDeTono(p.permisos), `Datos de las gráficas de Tendencias:\n${JSON.stringify(datosDeTendencias(t, pet.idioma, filtros))}`);
  if (!r.ok) return r;
  const puntos = puntosDeTendencias(r.json);
  if (puntos.length === 0) return { ok: false, error: "upstream", detail: "sin_puntos" };
  return { ok: true, body: { puntos } satisfies RespuestaDeTendencias };
}

// ── Gastos hormiga ──

/** Grupos que viajan como mucho (`AntExpensesAILogic.candidateLimit`). */
export const HORMIGA_GRUPOS_MAX = 40;
const CONSEJO_HORMIGA_MAX = 140;

export interface RespuestaDeHormiga {
  consejo: string | null;
  /** Los grupos que la IA dice que son el mismo comercio escrito de otra forma, ya sumados. */
  uniones: { nombres: string[]; veces: number; total: number }[];
}

type Hormiga = NonNullable<Estadisticas["resumen"]["hormiga"]>;

/** Los datos de `insights.ants` (`AntExpensesAILogic.payload`), con ids `g1`, `g2`… en el orden de la pantalla. */
export function datosDeHormiga(h: Hormiga, divisa: string, idioma: string, periodo: string): Record<string, unknown> {
  return {
    currency: divisa,
    currency_display: simboloDeDivisa(divisa),
    locale: idioma,
    period: periodo,
    small_purchase_max: entero(h.tope),
    min_repeats: 3,
    ant_total: entero(h.total),
    ant_count: h.compras,
    groups: h.grupos.slice(0, HORMIGA_GRUPOS_MAX).map((g, i) => ({ id: `g${i + 1}`, name: g.nombre, count: g.veces, total: entero(g.total) })),
  };
}

/** `insights.ants` (`AntExpensesAIService.systemPrompt`). */
export function promptDeHormiga(idioma: string, divisa: string): string {
  const simbolo = simboloDeDivisa(divisa);
  return `Eres un analista de finanzas personales. Recibes las compras pequeñas de un período, agrupadas por cómo las describió el usuario: cada grupo tiene un id, el nombre tal como lo escribió, cuántas veces y cuánto sumó.

Tareas:
1. JUNTAR: indica qué grupos son el MISMO comercio o la misma compra escrita de otra forma (mayúsculas, abreviaturas, sufijos como "coffee" o "SAC", errores de tipeo, la sucursal). Solo si estás seguro. Dos comercios distintos del mismo tipo (dos cafeterías distintas) NO se juntan. Un grupo va en una sola unión.
2. CONSEJO: UNA oración (máximo 140 caracteres) sobre el patrón más útil de estas compras pequeñas: qué se repite más o cuánto suman juntas. O null si no hay nada útil.

${lineaDeIdioma(idioma)}

REGLAS CRÍTICAS:
- Usa SOLO los ids del JSON. Nunca inventes ids, nombres, montos ni comercios
- Las cifras del consejo salen del JSON (sumando grupos si los juntaste)
- Trato: ${trato(idioma)}. Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
- NUNCA uses "Debes...", "Tienes que...", "Obviamente..."
- Habla de compras o gastos, nunca de transacciones
- Usa **negritas** para la cifra clave
- Montos en ${divisa}: SIEMPRE ${simbolo} NÚMERO (ej: ${simbolo} 120). Divisa ANTES del número

JSON: {"merges": [{"ids": ["g1", "g4"]}], "tip": "una oración"}. Sin uniones: "merges": [].`;
}

/**
 * `AntExpensesAILogic.insight`: solo ids que se mandaron, cada grupo en una unión como mucho y al menos dos por unión. Las
 * cifras se suman aquí, nunca las pone la IA.
 */
export function hormigaDeRespuesta(json: unknown, h: Hormiga): RespuestaDeHormiga {
  const o = json as { merges?: unknown; tip?: unknown } | null;
  const grupos = h.grupos.slice(0, HORMIGA_GRUPOS_MAX);
  const usados = new Set<number>();
  const uniones: RespuestaDeHormiga["uniones"] = [];
  for (const m of Array.isArray(o?.merges) ? o.merges : []) {
    const ids = (m as { ids?: unknown } | null)?.ids;
    if (!Array.isArray(ids)) continue;
    const idx: number[] = [];
    for (const id of ids) {
      const n = typeof id === "string" && /^g\d{1,3}$/.test(id) ? Number(id.slice(1)) - 1 : -1;
      if (n >= 0 && n < grupos.length && !usados.has(n) && !idx.includes(n)) idx.push(n);
    }
    if (idx.length < 2) continue;
    idx.forEach((n) => usados.add(n));
    const gs = idx.map((n) => grupos[n]!);
    uniones.push({ nombres: gs.map((g) => g.nombre), veces: gs.reduce((s, g) => s + g.veces, 0), total: Math.round(gs.reduce((s, g) => s + g.total, 0) * 100) / 100 });
  }
  return { consejo: recortar(o?.tip, CONSEJO_HORMIGA_MAX), uniones };
}

async function manejarHormiga(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeInsights(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "hormiga" };
  const est = await estadisticas(p.lector, pet.consulta);
  const h = est.resumen.hormiga;
  if (!h || h.grupos.length === 0) return { ok: true, body: { consejo: null, uniones: [] } satisfies RespuestaDeHormiga };
  const periodo = `${est.resumen.periodo.desde}..${est.resumen.periodo.hasta}`;
  const r = await preguntarJSON(p, "insights.ants", promptDeHormiga(pet.idioma, est.resumen.divisa), `Compras pequeñas del período:\n${JSON.stringify(datosDeHormiga(h, est.resumen.divisa, pet.idioma, periodo))}`);
  if (!r.ok) return r;
  return { ok: true, body: hormigaDeRespuesta(r.json, h) };
}

// ── Presupuestos sugeridos ──

/** `PresupuestosIACandidatas`: nuevos como mucho y peso mínimo de un nuevo. */
export const NUEVOS_MAX = 3;
export const PESO_MINIMO_NUEVO = 0.05;
export const SUGERIDOS_MAX = 5;

export interface Candidata {
  /** `a-<id del presupuesto>` o `n-<id de la subcategoría>`: lo que devuelve la IA. */
  id: string;
  clase: "ajuste" | "nuevo";
  nombre: string;
  /** El límite que se propone, redondeado (`SugerenciaDeLimite.redondear`). */
  monto: number;
  limite_actual: number | null;
  divisa: string;
  /** Lo gastado en cada mes completo, del más viejo al más reciente. */
  totales: number[];
  presupuesto: string | null;
  subcategoria: string | null;
}

export interface SugerenciaDePresupuesto extends Candidata {
  porque: string;
}

export interface RespuestaDePresupuestosSugeridos {
  sugerencias: SugerenciaDePresupuesto[];
  consejo: string | null;
  /** Por qué no hay sugerencias, si no hay: poca historia, o nada que proponer. */
  vacio: "poca_historia" | "nada" | null;
}

/** El ajuste de un presupuesto mensual (`PresupuestosIACandidatas.ajuste`): 2 meses completos y más del 10 % de diferencia. */
export function candidataDeAjuste(id: string, nombre: string, limite: number, divisa: string, totales: readonly number[]): Candidata | null {
  const monto = ajusteDelLimite(limite, totales);
  if (monto === null) return null;
  return { id: `a-${id}`, clase: "ajuste", nombre, monto, limite_actual: limite, divisa, totales: totales.map((t) => Math.round(t * 100) / 100), presupuesto: id, subcategoria: null };
}

/**
 * Los nuevos (`PresupuestosIACandidatas.nuevos`): subcategorías de gasto sin presupuesto que se repiten (todos los meses con
 * uno o dos de historia; al menos 2 con más) y pesan al menos el 5 % del gasto típico del mes. Las 3 que más pesan.
 */
export function candidatasNuevas(gastos: readonly { id: string; nombre: string; totales: number[] }[], gastoTipico: number, divisa: string): Candidata[] {
  return gastos
    .flatMap((g) => {
      const meses = g.totales.length;
      if (meses < 1) return [];
      const conGasto = g.totales.filter((t) => t > 0).length;
      if (conGasto < Math.min(meses, 2)) return [];
      const tipico = g.totales.reduce((s, t) => s + t, 0) / meses;
      if (tipico <= 0 || (gastoTipico > 0 && tipico < PESO_MINIMO_NUEVO * gastoTipico)) return [];
      const c: Candidata = { id: `n-${g.id}`, clase: "nuevo", nombre: g.nombre, monto: redondearLimite(tipico), limite_actual: null, divisa, totales: g.totales.map((t) => Math.round(t * 100) / 100), presupuesto: null, subcategoria: g.id };
      return [{ c, tipico }];
    })
    .sort((a, b) => b.tipico - a.tipico)
    .slice(0, NUEVOS_MAX)
    .map((x) => x.c);
}

/** Un mes entero como período de la web (`desde_hasta`). */
export const periodoDelMes = (mes: Day): string => `${mes}_${monthEnd(mes)}`;

/** Las candidatas de la persona, leídas de la nube. `meses`: cuántos meses completos con registros hay (`mesesConHistoria`). */
export async function candidatasDePresupuesto(lector: ToolContext): Promise<{ candidatas: Candidata[]; meses: number; divisa: string }> {
  const lista = await listaDePresupuestos(lector);
  const { hoy, zona_horaria: tz } = lista;
  const hoyUtc = todayUtcKey(lector);
  const [txs, filas, lookup, tasas] = await Promise.all([
    loadTxInRange(lector, inicioDeLaHistoria(hoy), finDeLaHistoria(hoy), tz),
    lector.reader.all<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED]),
    loadLookup(lector),
    loadRates(lector, hoyUtc),
  ]);
  const meses = mesesConHistoria(txs.rows, hoy, tz);
  const utiles = await Promise.all(meses.map((m) => estadisticas(lector, consultaDe(periodoDelMes(m)))));
  const divisa = utiles[utiles.length - 1]?.resumen.divisa ?? "USD";

  // Ajustes: los presupuestos mensuales activos de la divisa principal, con lo gastado en cada mes. Con una regla no se
  // propone nada: el límite ya sale de lo que gana o gasta.
  const mensuales = lista.presupuestos.filter((p) => p.activo && p.limite > 0 && p.periodo.tipo === "mensual" && p.divisa === divisa && !p.regla);
  const ajustes: Candidata[] = [];
  if (meses.length >= 2 && mensuales.length > 0) {
    const groups = await loadGroupAdjustment(lector, txs.rows, lookup, tasas);
    const porId = new Map(filas.rows.map((f) => [f.sync_id, f]));
    for (const p of mensuales) {
      const b = porId.get(p.id);
      if (!b) continue;
      const { totales } = gastadoPorMes(b, txs.rows, meses, lookup, { todayUtc: hoyUtc, tz, rates: tasas, groups });
      const c = candidataDeAjuste(p.id, p.nombre, p.limite, p.divisa, totales);
      if (c) ajustes.push(c);
    }
  }

  // Nuevos: las subcategorías de gasto sin presupuesto activo que las cubra.
  const cubiertas = new Set(filas.rows.filter((f) => f.is_active !== false).flatMap((f) => (f.subcategory_ids ?? []).map((s) => s.toLowerCase())));
  const porSub = new Map<string, { id: string; nombre: string; totales: number[] }>();
  utiles.forEach((e, i) => {
    for (const s of e.distribucion.subcategorias) {
      // Un mes en que devolvieron más de lo gastado entra en negativo, como en la app (`PresupuestosIADatos`).
      if (!s.id || !s.nombre || s.importe === 0 || cubiertas.has(s.id.toLowerCase())) continue;
      const g = porSub.get(s.id) ?? { id: s.id, nombre: s.nombre, totales: utiles.map(() => 0) };
      g.totales[i] = (g.totales[i] ?? 0) + s.importe;
      porSub.set(s.id, g);
    }
  });
  const gastoTipico = utiles.length ? utiles.reduce((s, e) => s + e.resumen.gastos, 0) / utiles.length : 0;
  const nuevos = candidatasNuevas([...porSub.values()], gastoTipico, divisa);
  return { candidatas: [...ajustes, ...nuevos], meses: meses.length, divisa };
}

/** `budgets.suggest` (`InsightsLLMService.budgetSuggestionsSystemPrompt`). */
export function promptDePresupuestos(idioma: string, divisa: string): string {
  const simbolo = simboloDeDivisa(divisa);
  return `Eres el asistente de presupuestos de una app de finanzas personales. Recibes candidatas ya calculadas: ajustes del límite de un presupuesto ("adjust") y presupuestos nuevos para una subcategoría sin presupuesto ("new"), cada una con su id, su cifra propuesta (amount), el límite de hoy (currentLimit, solo en ajustes) y lo gastado en cada mes completo (monthlyTotals, del más viejo al más reciente).

${lineaDeIdioma(idioma)}

TAREA:
- Elige las candidatas que de verdad ayudan (como mucho ${SUGERIDOS_MAX}), en orden de importancia. Puedes no elegir ninguna.
- Para cada una, UNA frase (máximo 110 caracteres) con el porqué, apoyada en monthlyTotals.

REGLAS CRÍTICAS:
- Usa SOLO ids que aparecen en la entrada. NUNCA inventes ids, montos ni nombres
- NUNCA propongas otra cifra: la cifra de cada candidata es la que se usará
- Trato: ${trato(idioma)}. Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
- Montos en ${divisa}: SIEMPRE ${simbolo} NÚMERO (ej: ${simbolo} 1,050). Divisa ANTES del número
- "advice": una frase de consejero (máximo 140 caracteres) sobre el conjunto, o null

JSON: {"suggestions": [{"id": "id de la entrada", "reason": "una frase"}], "advice": "una frase" o null}`;
}

/** Lo que viaja (`PresupuestosIAPeticion.armar`): ids, nombres, cifras redondeadas. */
export function peticionDePresupuestos(cs: readonly Candidata[], idioma: string, divisa: string): Record<string, unknown> {
  return {
    language: idioma,
    currency: divisa,
    candidates: cs.map((c) => ({
      id: c.id,
      kind: c.clase === "ajuste" ? "adjust" : "new",
      name: c.nombre,
      amount: entero(c.monto),
      ...(c.limite_actual !== null ? { currentLimit: entero(c.limite_actual) } : {}),
      monthlyTotals: c.totales.map(entero),
    })),
  };
}

/** `PresupuestosIARespuestaLogica.sugerencias`: descarta ids que no se mandaron, repetidos y porqués vacíos. */
export function sugerenciasDePresupuestos(json: unknown, cs: readonly Candidata[]): { sugerencias: SugerenciaDePresupuesto[]; consejo: string | null } {
  const o = json as { suggestions?: unknown; advice?: unknown } | null;
  const porId = new Map(cs.map((c) => [c.id, c]));
  const vistas = new Set<string>();
  const sugerencias: SugerenciaDePresupuesto[] = [];
  for (const s of Array.isArray(o?.suggestions) ? o.suggestions : []) {
    const x = s as { id?: unknown; reason?: unknown } | null;
    const id = typeof x?.id === "string" ? x.id : "";
    const c = porId.get(id);
    const porque = recortar(x?.reason, 160);
    if (!c || !porque || vistas.has(id)) continue;
    vistas.add(id);
    sugerencias.push({ ...c, porque });
    if (sugerencias.length >= SUGERIDOS_MAX) break;
  }
  return { sugerencias, consejo: recortar(o?.advice, 180) };
}

async function manejarPresupuestosSugeridos(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerPeticionDeInsights(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "presupuestos" };
  const { candidatas, meses, divisa } = await candidatasDePresupuesto(p.lector);
  if (candidatas.length === 0) {
    return { ok: true, body: { sugerencias: [], consejo: null, vacio: meses < 1 ? "poca_historia" : "nada" } satisfies RespuestaDePresupuestosSugeridos };
  }
  const r = await preguntarJSON(p, "budgets.suggest", promptDePresupuestos(pet.idioma, divisa), JSON.stringify(peticionDePresupuestos(candidatas, pet.idioma, divisa)));
  if (!r.ok) return r;
  const { sugerencias, consejo } = sugerenciasDePresupuestos(r.json, candidatas);
  return { ok: true, body: { sugerencias, consejo, vacio: sugerencias.length ? null : "nada" } satisfies RespuestaDePresupuestosSugeridos };
}

// ─── Dividir una boleta (paridad 4/9, YAL-585) ────────────────────────────────────────────────────────────────────

/**
 * `POST /api/ia/boleta/foto`, `/voz` y `/texto`: leen una boleta para dividirla ítem por ítem, como
 * `ReceiptSplitService` de la app. Las tres devuelven las LÍNEAS (descripción, importe, tipo) y, por línea, los NOMBRES tal
 * como se escribieron o dijeron en la frase (`@me` quien habla, `@all` todos). Nada se guarda aquí, y la lista de personas
 * no viaja: quién es quién lo decide la página (`personasDeLinea` en `DividirBoleta.tsx`), como `ReceiptPeopleMatcher`.
 *
 * - La foto va a `receipt.photo` con la frase opcional de quién comió qué (gasta foto).
 * - La voz gasta UN uso: `receipt.transcribe` abre la nota (`notePairing: "grant"`) y `receipt.voice` la lee dentro de los
 *   10 minutos siguientes sin gastar otra (`"consume"`), con el mismo cubo de la cuenta. Siempre en ese orden.
 * - Lo escrito va directo a `receipt.voice`, como una nota ya transcrita (`readNote` de la app). Sin una nota abierta, el
 *   gateway cuenta un uso normal (`applyCheck` en `gateway/src/rate_limiter.ts`): gasta uno, igual que la foto o la voz.
 * - Una cuenta «solo Grupos» también divide boletas: la ruta pide una sesión viva, no la nube completa, y no lee catálogo.
 *   La divisa principal llega de la página (la del grupo o la de la persona) solo para decidir qué es un «$» suelto.
 */
export const FRASE_BOLETA_MAX = 500;
/** Cuántas líneas devuelve una boleta: más es un extracto, no una cuenta de restaurante. */
export const LINEAS_BOLETA_MAX = 60;

export type TipoDeLineaIA = "item" | "tip" | "tax" | "service" | "discount";
export interface LineaLeida {
  descripcion: string;
  /** En positivo. */
  importe: number;
  tipo: TipoDeLineaIA;
  /** Los nombres como se dijeron; `@me` quien habla, `@all` todos. */
  personas: string[];
  /** En propina, servicio o impuesto: cómo lo dijo la frase, o `null`. */
  reparto: "igual" | "proporcional" | null;
}

export interface RespuestaDeBoleta {
  origen: "foto" | "voz" | "texto";
  comercio: string | null;
  divisa: string | null;
  totalImpreso: number | null;
  lineas: LineaLeida[];
  /** Solo en la voz: lo que se entendió. */
  transcripcion?: string;
}

const DOLAR_PRINCIPAL = ["USD", "MXN", "COP", "ARS", "CLP", "CAD", "AUD", "UYU", "NZD", "SGD", "HKD"];

/** El prompt de `ReceiptSplitService.systemPrompt`, con la regla del «$» según la divisa principal. */
export function promptDeBoleta(divisa: string | null): string {
  const dolar =
    divisa && DOLAR_PRINCIPAL.includes(divisa)
      ? `"${divisa}" (the user's main currency is written with $)`
      : `null (a "$" alone does not say which dollar it is)`;
  const principal = divisa ? `The user's main currency is ${divisa}; use it ONLY to choose between currencies that share a name or symbol.` : "";
  return `You split a restaurant or shop receipt among friends. You get the receipt (a photo, or a dictated note that lists what was ordered) and, optionally, a sentence saying how to split it. The sentence may be typed or dictated, and it can be about anything on the receipt, not only food: drinks, products, fees, a tip.

Return every line of the receipt:
- description: the item as printed or said, short. Keep its language. Include the quantity if it is printed ("2 Pisco sour").
- amount: the LINE TOTAL as a positive number (quantity × unit price), never negative, no currency symbol.
- kind: "item" for food, drinks, products and anything else that was bought; "tip" for tip or propina; "service" for service charge or cubierto; "tax" for taxes printed APART from the items (IGV, VAT, IVA, sales tax); "discount" for discounts and promotions (amount positive). Do NOT add a tax line when the tax is already included in the item prices (a receipt that only says "includes IGV" has no tax line). Never return the subtotal or the total as a line.
- people: who pays this line, copying the names EXACTLY as written or said in the sentence ("Ana", "Luis"). Use "@me" for the speaker ("yo", "me", "mine", "I", "eu", "ich"…). Use "@all" when the sentence says everyone shares it ("todos", "entre todos", "everyone"). Several names = shared by them. Empty when the sentence says nothing about that line. Never invent a name that is not in the sentence; copy a name as written even if it looks misspelled or mistranscribed. A name goes with the line it is said with, and "entre todos" goes only with the lines it is said with, even without a comma: "Nero pagó el ceviche y la chicha entre todos" is ceviche ["Nero"] and chicha ["@all"]. Never put a name and "@all" on the same line.
- Tip, service, tax and discount lines: people is ["@all"] when the sentence asks to add or share that charge, the names when the sentence says only they pay it, and empty when the sentence says nothing about it. When the sentence asks for a tip or service charge that is not printed ("add a 10% tip", "propina 20"), add it as its own line: amount is the money (a percentage is of the items' total), kind "tip" or "service", and people ["@all"] or the names.
- chargeSplit: for tip, service and tax lines, how the sentence says to split that charge: "equal" when it says equal parts ("a partes iguales", "por igual", "equally", "evenly"), "proportional" when it says by what each one consumed ("según lo que consumió cada uno", "proporcional", "proportionally"). null when the sentence does not say how, and always null for item and discount lines. A charge split equally among everyone still has people ["@all"].

merchant: the place as printed, or null. printedTotal: the total printed on the receipt, or null.
currency: an ISO 4217 code from symbols or words, or null. "S/" → "PEN", "€" → "EUR", "US$" → "USD", "R$" → "BRL", "$" alone → ${dolar}.
${principal}

If the image or the note is not a receipt or has no amounts, return lines empty.

Respond ONLY with valid JSON:
{"merchant": "La Lucha", "currency": "PEN", "printedTotal": 91.0, "lines": [
  {"description": "Pizza familiar", "amount": 40.0, "kind": "item", "people": ["Luis", "@me"], "chargeSplit": null},
  {"description": "Lomo saltado", "amount": 35.0, "kind": "item", "people": ["Ana"], "chargeSplit": null},
  {"description": "2 Chicha morada", "amount": 16.0, "kind": "item", "people": [], "chargeSplit": null}
]}`;
}

/** El texto de usuario de la foto, como `ReceiptSplitService.userText`. */
export function textoDeBoleta(frase: string): string {
  const f = frase.trim();
  return f ? `Split this receipt. How to split it: ${f}` : "Split this receipt. Nobody said how to split it.";
}

const DIVISA_RE = /^[A-Z]{3}$/;

/** La divisa principal que manda la página, o `null`. */
function divisaDeBoleta(v: unknown): string | null {
  return typeof v === "string" && DIVISA_RE.test(v.trim().toUpperCase()) ? v.trim().toUpperCase() : null;
}

/** `{ imagen, frase?, divisa?, idioma?, zona? }`: la foto como la de la captura, y la frase de quién comió qué. */
export function leerBoletaDeFoto(v: unknown):
  | {
      ok: true;
      dataUrl: string;
      frase: string;
      divisa: string | null;
      zona: string | null;
    }
  | { ok: false; motivo: "forma" | "tipo" | "grande" | "frase" } {
  const foto = leerCapturaDeFoto(v);
  if (!foto.ok) return foto;
  const o = v as Record<string, unknown>;
  if (o.frase !== undefined && o.frase !== null && typeof o.frase !== "string") return { ok: false, motivo: "frase" };
  const frase = typeof o.frase === "string" ? o.frase.replace(/\s+/g, " ").trim() : "";
  if (frase.length > FRASE_BOLETA_MAX) return { ok: false, motivo: "frase" };
  return {
    ok: true,
    dataUrl: foto.dataUrl,
    frase,
    divisa: divisaDeBoleta(o.divisa),
    zona: foto.zona,
  };
}

const TIPOS_IA: readonly string[] = ["item", "tip", "tax", "service", "discount"];

/**
 * De la respuesta (`RECEIPT_SPLIT_SCHEMA`) a la boleta, como `ReceiptSplitService.decode` y `ReceiptSplitDraftLogic.draft`:
 * fuera las líneas sin importe; un consumo en negativo es un descuento; un tipo desconocido, consumo. Sin ningún consumo no
 * hay boleta (lista vacía).
 */
export function boletaDeRespuesta(json: unknown, origen: RespuestaDeBoleta["origen"]): RespuestaDeBoleta {
  const o = (json ?? {}) as Record<string, unknown>;
  const comercio = typeof o.merchant === "string" && o.merchant.trim() ? o.merchant.trim().slice(0, 80) : null;
  const divisa = divisaDeBoleta(o.currency);
  const totalImpreso =
    typeof o.printedTotal === "number" && Number.isFinite(o.printedTotal) && o.printedTotal > 0 ? Math.round(o.printedTotal * 100) / 100 : null;
  const lineas: LineaLeida[] = [];
  for (const raw of Array.isArray(o.lines) ? o.lines : []) {
    if (lineas.length >= LINEAS_BOLETA_MAX) break;
    if (!raw || typeof raw !== "object") continue;
    const l = raw as Record<string, unknown>;
    if (typeof l.amount !== "number" || !Number.isFinite(l.amount) || Math.abs(l.amount) < 0.005) continue;
    let tipo = (TIPOS_IA.includes(String(l.kind)) ? l.kind : "item") as TipoDeLineaIA;
    if (tipo === "item" && l.amount < 0) tipo = "discount";
    const personas = Array.isArray(l.people)
      ? [
          ...new Set(
            l.people
              .filter((x): x is string => typeof x === "string")
              .map((x) => x.trim().slice(0, 60))
              .filter(Boolean),
          ),
        ].slice(0, 20)
      : [];
    const cargo = tipo === "tip" || tipo === "service" || tipo === "tax";
    const reparto = cargo && l.chargeSplit === "equal" ? "igual" : cargo && l.chargeSplit === "proportional" ? "proporcional" : null;
    lineas.push({
      descripcion: (typeof l.description === "string" ? l.description : "").replace(/\s+/g, " ").trim().slice(0, 120),
      importe: Math.round(Math.abs(l.amount) * 100) / 100,
      tipo,
      personas,
      reparto,
    });
  }
  const conConsumo = lineas.some((l) => l.tipo === "item");
  return {
    origen,
    comercio,
    divisa,
    totalImpreso,
    lineas: conConsumo ? lineas : [],
  };
}

async function manejarBoletaDeFoto(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerBoletaDeFoto(p.cuerpo.valor);
  if (!pet.ok) return pet.motivo === "grande" ? { ok: false, error: "too_large" } : { ok: false, error: "invalid", detail: `boleta_${pet.motivo}` };
  const r = await p.chat({
    task: "receipt.photo",
    body: {
      messages: [
        { role: "system", content: promptDeBoleta(pet.divisa) },
        {
          role: "user",
          content: [
            { type: "text", text: textoDeBoleta(pet.frase) },
            {
              type: "image_url",
              image_url: { url: pet.dataUrl, detail: "auto" },
            },
          ],
        },
      ],
    },
    ...(pet.zona ? { timeZone: pet.zona } : {}),
  });
  if (!r.ok) return r;
  const json = jsonDeRespuesta(r.body);
  if (json === null) return { ok: false, error: "upstream", detail: "sin_json" };
  return { ok: true, body: boletaDeRespuesta(json, "foto") };
}

async function manejarBoletaDeVoz(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "audio") return { ok: false, error: "invalid" };
  const tipo = tipoDeVoz(p.cuerpo.mimeType);
  if (!tipo) return { ok: false, error: "invalid", detail: "voz_tipo" };
  if (p.cuerpo.bytes.byteLength > VOZ_MAX_BYTES) return { ok: false, error: "too_large" };
  const campos = p.cuerpo.campos ?? {};
  const { idioma, zona } = idiomaYZona(campos);
  const divisa = divisaDeBoleta(campos.divisa);
  const t = await p.transcribir({
    task: "receipt.transcribe",
    audio: p.cuerpo.bytes,
    mimeType: p.cuerpo.mimeType,
    filename: `nota.${VOZ_EXTENSIONES[tipo]}`,
    language: idiomaDeVoz(idioma),
  });
  if (!t.ok) return t;
  const texto = typeof (t.body as { text?: unknown } | null)?.text === "string" ? (t.body as { text: string }).text.trim().slice(0, CAPTURA_TEXTO_MAX) : "";
  // Sin palabras no hay nada que leer: se dice sin pedir la lectura (la nota ya contó al transcribir).
  if (!texto)
    return {
      ok: true,
      body: { ...boletaDeRespuesta(null, "voz"), transcripcion: "" },
    };
  return leerNotaDeBoleta(p, texto, divisa, zona, "voz");
}

/** `{ texto, divisa?, zona? }`: la frase escrita, con el tope de la captura. */
async function manejarBoletaDeTexto(p: PeticionDeIA): Promise<RespuestaDeIA> {
  if (p.cuerpo.tipo !== "json") return { ok: false, error: "invalid" };
  const pet = leerCapturaDeTexto(p.cuerpo.valor);
  if (!pet) return { ok: false, error: "invalid", detail: "boleta_texto" };
  return leerNotaDeBoleta(p, pet.texto, divisaDeBoleta((p.cuerpo.valor as Record<string, unknown>).divisa), pet.zona, "texto");
}

/** Una nota ya en palabras, dictada o escrita, leída como boleta (`ReceiptSplitService.readNote`). */
async function leerNotaDeBoleta(p: PeticionDeIA, texto: string, divisa: string | null, zona: string | null, origen: "voz" | "texto"): Promise<RespuestaDeIA> {
  const r = await p.chat({
    task: "receipt.voice",
    body: {
      messages: [
        { role: "system", content: promptDeBoleta(divisa) },
        { role: "user", content: `Dictated note:\n${texto}` },
      ],
    },
    ...(zona ? { timeZone: zona } : {}),
  });
  if (!r.ok) return r;
  const json = jsonDeRespuesta(r.body);
  if (json === null) return { ok: false, error: "upstream", detail: "sin_json" };
  return {
    ok: true,
    body: { ...boletaDeRespuesta(json, origen), ...(origen === "voz" ? { transcripcion: texto } : {}) },
  };
}
