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
import type { ToolContext } from "../../../shared-core/src/toolCore";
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
 * Las rutas de IA, por dirección exacta (`/api/ia/…`). Vacío en la parte 6: la puerta queda conectada y las partes 7 a 9
 * añaden aquí las suyas.
 */
export const RUTAS_DE_IA: MapaDeIA = new Map<string, RutaDeIA>([]);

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
