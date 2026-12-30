import type { Context } from "hono";
import type { Env } from "../env";
import type { SessionClaims } from "../attest/session";
import { requireSession } from "../auth";
import { jsonError } from "../errors";
import { bandejaIAEnabled } from "../config";
import { gateAIRequest, isProviderFailure, refundQuota } from "../ratelimit";
import type { Category } from "../policy";
import { ADAPTERS } from "./providers";
import { OPENAI_BASE, openAIFinishReason, openAIUsage } from "./providers/openai";
import { sendTranscription } from "./providers/transcription";
import type { OpenAIChatBody, ProviderKeys, Usage } from "./providers/types";
import { type ChatBody, FINGERPRINTS, multipartField, resolveChatTask, resolveTranscriptionTask, systemText } from "./resolve";
import { PASSTHROUGH_MAX_OUTPUT_TOKENS, routeFor } from "./routes";
import { recordUsage, usageRecord, usageSink } from "./usage";
import { TASKS, TASK_HEADER, type TaskId, type TaskInfo } from "./tasks";
import { gateExplore, TIME_ZONE_HEADER, USER_TOKEN_HEADER, type ExploreGate } from "./explore";
import { quotaFor } from "./cuotaDeCuenta";
import { runExplore, type ExploreStats } from "./explore/loop";

type Ctx = Context<{ Bindings: Env }>;

// `voice` entra el 2026-10-07: el parser de voz (TranscriptionParserService) manda `X-Yala-Category: voice` a
// esta ruta, y sin `voice` en la lista caía al cubo `chat`, que en free no existe → 403 «requiere Pro» en
// cada nota de voz de la prueba gratuita desde el 2026-06-15. Decisión de Jürgen: arreglarlo ya; la cuota
// nueva (una nota = un uso) llega con la sesión 2.
const CHAT_CATEGORIES: readonly Category[] = ["chat", "vision", "voice", "insights", "suggestions", "receipt", "inbox"];

/**
 * La categoría que DECLARA el cliente en `X-Yala-Category`, si es una de las de la ruta; si no, `null`.
 * Sin cabecera de tarea decide el cubo, como antes de la tabla; con ella, solo tiene que casar (resolve.ts).
 */
function declaredCategory(headers: Headers, allowed: readonly Category[]): Category | null {
  const h = headers.get("X-Yala-Category");
  return h && (allowed as readonly string[]).includes(h) ? (h as Category) : null;
}

/** ¿El cuerpo trae al menos una imagen? (`photo.read` la exige.) */
export function hasImagePart(body: ChatBody): boolean {
  const messages = Array.isArray(body.messages) ? body.messages : [];
  return messages.some(
    (m) => Array.isArray((m as { content?: unknown })?.content) && ((m as { content: unknown[] }).content).some((p) => (p as { type?: unknown })?.type === "image_url"),
  );
}

/** Tope de cuerpo y forma mínima de la tarea, ANTES de la cuota: lo que se rechaza no gasta. */
function shapeError(info: TaskInfo, task: TaskId, size: number, body: ChatBody | null): Response | null {
  if (size > info.maxBodyBytes) {
    return jsonError("yala_too_large", `La petición de ${task} pesa ${size} bytes (tope ${info.maxBodyBytes}).`, 413);
  }
  if (info.requiresImage && body && !hasImagePart(body)) {
    return jsonError("yala_bad_request", `La tarea ${task} necesita una imagen.`, 400);
  }
  if (info.textOnlyMaxBytes !== undefined && body && !hasImagePart(body)) {
    if (!systemText(body).startsWith(FINGERPRINTS["photo.read"])) {
      return jsonError("yala_bad_request", `La tarea ${task} sin imagen solo lee páginas de un estado de cuenta.`, 400);
    }
    if (size > info.textOnlyMaxBytes) {
      return jsonError("yala_too_large", `El texto de ${task} pesa ${size} bytes (tope ${info.textOnlyMaxBytes}).`, 413);
    }
  }
  return null;
}

/** Headers hacia OpenAI en passthrough: los mismos que antes de la tabla (content-type, accept, clave). */
function upstreamHeaders(incoming: Headers, openaiKey: string): Headers {
  const h = new Headers();
  const ct = incoming.get("content-type");
  if (ct) h.set("content-type", ct);
  const accept = incoming.get("accept");
  if (accept) h.set("accept", accept);
  h.set("authorization", `Bearer ${openaiKey}`);
  return h;
}

function providerKeys(env: Env): ProviderKeys {
  return { openai: env.OPENAI_API_KEY, gemini: env.GEMINI_API_KEY, anthropic: env.ANTHROPIC_API_KEY, xai: env.XAI_API_KEY };
}

/**
 * Una línea por petición para `wrangler tail`: tarea, cómo se resolvió, proveedor y modelo, estado,
 * milisegundos y tokens. NUNCA contenido del usuario. Y el mismo dato, sin los campos de diagnóstico, al registro
 * de uso (`usage.ts`), que sí se guarda.
 */
function logRoute(env: Env, entry: {
  task: TaskId;
  how: string;
  headerUnknown: boolean;
  category: Category;
  /** Cómo contó en la cuota: `trial` / `daily`, `note` (leyó una nota abierta), `refunded` (se devolvió). */
  quota: string;
  provider: string;
  requested: string | null;
  model: string | null;
  status: number;
  ms: number;
  usage: Usage | null;
  /** `finish_reason` del proveedor (`length` = cortada por el tope). `null` si no hubo respuesta del modelo. */
  finishReason: string | null;
  attempts: number;
  /** Solo `chat.explore`: por qué salió con o sin herramientas y, con ellas, qué hizo. Nombres, nunca argumentos. */
  explore?: { gate: ExploreGate["mode"]; tzAssumed?: boolean; stats?: ExploreStats };
}): void {
  console.log(
    JSON.stringify({
      evt: "ai_route",
      task: entry.task,
      how: entry.how,
      ...(entry.headerUnknown ? { headerUnknown: true } : {}),
      category: entry.category,
      quota: entry.quota,
      provider: entry.provider,
      requested: entry.requested,
      model: entry.model,
      status: entry.status,
      ms: entry.ms,
      in: entry.usage?.inputTokens ?? null,
      cached: entry.usage?.cachedInputTokens ?? null,
      out: entry.usage?.outputTokens ?? null,
      reasoning: entry.usage?.reasoningTokens ?? null,
      finish: entry.finishReason,
      attempts: entry.attempts,
      ...(entry.explore
        ? {
            explore: entry.explore.gate,
            ...(entry.explore.tzAssumed ? { exploreTzAssumed: true } : {}),
            ...(entry.explore.stats
              ? {
                  rounds: entry.explore.stats.rounds,
                  tools: entry.explore.stats.tools,
                  toolChars: entry.explore.stats.resultChars,
                  toolErrors: entry.explore.stats.toolErrors,
                  forcedFinal: entry.explore.stats.forcedFinal,
                  ...(entry.explore.stats.fellBack ? { fellBack: true } : {}),
                }
              : {}),
          }
        : {}),
    }),
  );
  recordUsage(
    usageSink(env),
    usageRecord({
      task: entry.task,
      category: entry.category,
      provider: entry.provider,
      model: entry.model,
      status: entry.status,
      finishReason: entry.finishReason,
      usage: entry.usage,
      ms: entry.ms,
      attempts: entry.attempts,
    }),
  );
}

/** Un valor que manda el cliente, recortado para el log. */
export function clip(value: string, max = 64): string {
  return value.length > max ? `${value.slice(0, max)}…` : value;
}

/** `type/code` del sobre de error de OpenAI (o del nuestro), sin el mensaje. */
function upstreamErrorKind(body: string): string {
  try {
    const e = (JSON.parse(body) as { error?: { type?: unknown; code?: unknown } }).error;
    return `${String(e?.type ?? "?")}/${String(e?.code ?? "?")}`;
  } catch {
    return "sin-json";
  }
}

function safeJsonParse(bytes: Uint8Array): unknown {
  try {
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return null;
  }
}

const WS = new Set([0x20, 0x09, 0x0a, 0x0d]);

/**
 * Tope de salida de una fila passthrough (2026-11-04). Si el cuerpo ya trae `max_tokens` o `max_completion_tokens`,
 * sale intacto. Si no, se antepone `"max_completion_tokens":N,` justo detrás de la `{` de apertura: el resto de bytes
 * sale exactamente como lo mandó la app.
 */
export function withPassthroughCap(bytes: Uint8Array, body: ChatBody, cap: number = PASSTHROUGH_MAX_OUTPUT_TOKENS): Uint8Array {
  const b = body as Record<string, unknown>;
  if (b.max_tokens !== undefined || b.max_completion_tokens !== undefined) return bytes;
  let i = bytes[0] === 0xef && bytes[1] === 0xbb && bytes[2] === 0xbf ? 3 : 0;
  while (i < bytes.length && WS.has(bytes[i])) i++;
  if (bytes[i] !== 0x7b) return bytes; // no puede pasar: el cuerpo ya se parseó como objeto
  let j = i + 1;
  while (j < bytes.length && WS.has(bytes[j])) j++;
  const field = new TextEncoder().encode(`"max_completion_tokens":${cap}${bytes[j] === 0x7d ? "" : ","}`);
  const out = new Uint8Array(bytes.length + field.length);
  out.set(bytes.subarray(0, i + 1), 0);
  out.set(field, i + 1);
  out.set(bytes.subarray(i + 1), i + 1 + field.length);
  return out;
}

/** Reenvía los bytes de la app a OpenAI tal cual y devuelve su respuesta tal cual. */
async function passthrough(env: Env, incoming: Headers, path: string, bytes: Uint8Array): Promise<{ resp: Response; usage: Usage | null; model: string | null; finishReason: string | null }> {
  let upstream: Response;
  try {
    upstream = await fetch(`${OPENAI_BASE}${path}`, {
      method: "POST",
      headers: upstreamHeaders(incoming, env.OPENAI_API_KEY),
      body: bytes,
    });
  } catch (err) {
    console.log(`[gw-ai] red hacia OpenAI en ${path}: ${String(err).slice(0, 120)}`);
    return { resp: jsonError("yala_upstream_error", "El proveedor de IA no respondió.", 502), usage: null, model: null, finishReason: null };
  }
  const out = new Uint8Array(await upstream.arrayBuffer());
  const json = upstream.headers.get("content-type")?.includes("json") ? (safeJsonParse(out) as { model?: string } | null) : null;
  return {
    resp: new Response(out, { status: upstream.status, statusText: upstream.statusText, headers: upstream.headers }),
    usage: openAIUsage(json),
    model: json?.model ?? null,
    finishReason: openAIFinishReason(json),
  };
}

function quotaLabel(ticket: { counted: string | null } | null, refunded: boolean): string {
  if (refunded) return "refunded";
  if (!ticket) return "none";
  return ticket.counted ?? "note";
}

/**
 * Opciones de quien llama al núcleo sin pasar por una ruta `/v1/*` (Yala web, `src/web/aiGateway.ts`). La ruta del iPhone
 * no pasa ninguna: su comportamiento es el de siempre.
 */
export interface AIRunOptions {
  /**
   * Las únicas tareas que se aceptan, y solo nombradas en `X-Yala-Task` (nunca deducidas). Lo demás es 400
   * `yala_bad_request` ANTES de la cuota: lo que se rechaza no gasta.
   */
  readonly onlyTasks?: ReadonlySet<TaskId>;
}

/** Con `onlyTasks`, ¿la tarea resuelta queda fuera? Devuelve el 400, o `null` si pasa. */
function outsideAllowed(opts: AIRunOptions | undefined, task: TaskId, how: string): Response | null {
  if (!opts?.onlyTasks) return null;
  if (how === "header" && opts.onlyTasks.has(task)) return null;
  return jsonError("yala_bad_request", `La tarea ${task} no está disponible por esta entrada.`, 400);
}

export async function handleChatCompletions(c: Ctx): Promise<Response> {
  const claims = await requireSession(c);
  if (claims instanceof Response) return claims;
  const bytes = new Uint8Array(await c.req.arrayBuffer());
  return runChatCompletion(c.env, claims, c.req.raw.headers, bytes);
}

/**
 * El núcleo de `/v1/chat/completions`, ya con la sesión resuelta: tarea, forma, cuota, proveedor, reembolso y registro de
 * uso. Lo comparten la ruta del iPhone (con App Attest) y la entrada interna de Yala web (`src/web/aiGateway.ts`), que
 * llega con las cabeceras que arma ella misma.
 */
export async function runChatCompletion(env: Env, claims: SessionClaims, headers: Headers, bytes: Uint8Array, opts?: AIRunOptions): Promise<Response> {
  const declared = declaredCategory(headers, CHAT_CATEGORIES);

  const body = safeJsonParse(bytes) as ChatBody | null;
  if (!body || typeof body !== "object" || !Array.isArray(body.messages)) {
    return jsonError("yala_bad_request", "Cuerpo de chat inválido.", 400);
  }

  const res = resolveChatTask(headers.get(TASK_HEADER), declared, body);
  if (!res.ok) return jsonError(res.code, res.message, res.status);
  const outside = outsideAllowed(opts, res.task, res.how);
  if (outside) return outside;
  const info: TaskInfo = TASKS[res.task];
  const category = res.category;
  const shape = shapeError(info, res.task, bytes.length, body);
  if (shape) return shape;

  // La capa de IA liviana de la Bandeja, apagada: ni cuota ni modelo. La app ya no la pide con `ai.bandejaIA` en false;
  // esto corta además a una app con la config vieja en caché.
  if (res.task === "inbox.enrich" && !bandejaIAEnabled(env.BANDEJA_IA)) {
    return jsonError("yala_feature_off", "La Bandeja con IA no está encendida.", 403);
  }

  const route = routeFor(res.task, res.how === "header");
  if (route.mode === "transcription") {
    return jsonError("yala_unavailable", `La tarea ${res.task} no va por el chat.`, 503);
  }
  const requested = typeof body.model === "string" ? body.model : null;
  // Antes de la cuota: una petición que se va a rechazar no gasta del cubo del usuario.
  if (route.mode === "passthrough" && (!requested || !route.allowedModels.includes(requested))) {
    return jsonError("yala_model_not_allowed", `La tarea ${res.task} no acepta el modelo ${clip(requested ?? "(vacío)")}.`, 400);
  }

  // Yala IA en modo nube: ¿esta pregunta tiene herramientas? Si no (flag apagado, sin usuario), sale como `chat.answer`.
  const explore =
    res.task === "chat.explore"
      ? await gateExplore(env, { userToken: headers.get(USER_TOKEN_HEADER), timeZone: headers.get(TIME_ZONE_HEADER) })
      : null;

  const quota = await quotaFor(env, claims, category, info, headers.get(USER_TOKEN_HEADER));
  const gate = await gateAIRequest(env, quota.claims, quota.category, info.notePairing);
  if (gate.blocked) return gate.blocked;
  const started = Date.now();

  if (explore?.mode === "tools" && route.mode === "managed") {
    // Una pregunta = un uso de la cuota `chat`, haga las llamadas que haga (topes por pregunta en `explore/loop.ts`).
    const result = await runExplore(body as OpenAIChatBody, route, {
      openaiKey: env.OPENAI_API_KEY,
      toolContext: explore.toolContext,
      timeZone: explore.timeZone,
    });
    const refunded = isProviderFailure(result.status);
    if (refunded) await refundQuota(env, quota.claims, quota.category, gate.ticket);
    logRoute(env, {
      task: res.task,
      how: res.how,
      headerUnknown: res.headerUnknown,
      category,
      quota: quotaLabel(gate.ticket, refunded),
      provider: route.provider,
      requested,
      model: result.model ?? route.model,
      status: result.status,
      ms: Date.now() - started,
      usage: result.usage,
      finishReason: result.finishReason ?? null,
      attempts: result.attempts,
      explore: { gate: "tools", tzAssumed: explore.timeZoneAssumed, stats: result.stats },
    });
    if (result.status >= 400) console.log(`[gw-ai] ${res.task} ${route.provider} ${result.status} ${upstreamErrorKind(result.body)}`);
    return new Response(result.body, { status: result.status, headers: { "content-type": "application/json" } });
  }

  if (route.mode === "passthrough") {
    const { resp, usage, model, finishReason } = await passthrough(env, headers, "/chat/completions", withPassthroughCap(bytes, body));
    const refunded = isProviderFailure(resp.status);
    if (refunded) await refundQuota(env, quota.claims, quota.category, gate.ticket);
    logRoute(env, { task: res.task, how: res.how, headerUnknown: res.headerUnknown, category, quota: quotaLabel(gate.ticket, refunded), provider: "openai", requested, model, status: resp.status, ms: Date.now() - started, usage, finishReason, attempts: 1 });
    return resp;
  }

  const result = await ADAPTERS[route.provider].send(body as OpenAIChatBody, route, { keys: providerKeys(env) });
  const refunded = isProviderFailure(result.status);
  if (refunded) await refundQuota(env, quota.claims, quota.category, gate.ticket);
  logRoute(env, {
    task: res.task,
    how: res.how,
    headerUnknown: res.headerUnknown,
    category,
    quota: quotaLabel(gate.ticket, refunded),
    provider: route.provider,
    requested,
    model: result.model ?? route.model,
    status: result.status,
    ms: Date.now() - started,
    usage: result.usage,
    finishReason: result.finishReason ?? null,
    attempts: result.attempts,
    ...(explore ? { explore: { gate: explore.mode } } : {}),
  });
  // Solo el tipo y el código del error del proveedor: su mensaje podría citar el contenido de la petición.
  if (result.status >= 400) console.log(`[gw-ai] ${res.task} ${route.provider} ${result.status} ${upstreamErrorKind(result.body)}`);
  return new Response(result.body, { status: result.status, headers: { "content-type": "application/json" } });
}

export async function handleAudioTranscriptions(c: Ctx): Promise<Response> {
  const claims = await requireSession(c);
  if (claims instanceof Response) return claims;
  const bytes = new Uint8Array(await c.req.arrayBuffer());
  return runAudioTranscription(c.env, claims, c.req.raw.headers, bytes);
}

/** El núcleo de `/v1/audio/transcriptions`, ya con la sesión resuelta (ver `runChatCompletion`). */
export async function runAudioTranscription(env: Env, claims: SessionClaims, headers: Headers, bytes: Uint8Array, opts?: AIRunOptions): Promise<Response> {
  const declared = declaredCategory(headers, ["voice", "receipt"]);

  const model = multipartField(bytes, headers.get("content-type") ?? null, "model");
  const res = resolveTranscriptionTask(headers.get(TASK_HEADER), declared, model);
  if (!res.ok) return jsonError(res.code, res.message, res.status);
  const outside = outsideAllowed(opts, res.task, res.how);
  if (outside) return outside;
  const info: TaskInfo = TASKS[res.task];
  const category = res.category;
  const shape = shapeError(info, res.task, bytes.length, null);
  if (shape) return shape;

  const route = routeFor(res.task, res.how === "header");
  if (route.mode === "managed") {
    return jsonError("yala_unavailable", "La transcripción no admite una fila de chat.", 503);
  }
  if (route.mode === "transcription" && route.provider !== "openai") {
    // Defensa: el adaptador de transcripción de hoy solo habla con OpenAI. Otro proveedor entra con el suyo.
    return jsonError("yala_unavailable", `La transcripción con ${route.provider} no está disponible en esta versión del gateway.`, 503);
  }
  const quota = await quotaFor(env, claims, category, info, headers.get(USER_TOKEN_HEADER));
  const gate = await gateAIRequest(env, quota.claims, quota.category, info.notePairing);
  if (gate.blocked) return gate.blocked;
  const started = Date.now();

  if (route.mode === "transcription") {
    const result = await sendTranscription(bytes, headers.get("content-type") ?? "", route, env.OPENAI_API_KEY);
    const refunded = isProviderFailure(result.status);
    if (refunded) await refundQuota(env, quota.claims, quota.category, gate.ticket);
    logRoute(env, { task: res.task, how: res.how, headerUnknown: res.headerUnknown, category, quota: quotaLabel(gate.ticket, refunded), provider: route.provider, requested: model, model: route.model, status: result.status, ms: Date.now() - started, usage: null, finishReason: null, attempts: 1 });
    if (result.status >= 400) console.log(`[gw-ai] ${res.task} ${route.provider} ${result.status} ${upstreamErrorKind(result.body)}`);
    return new Response(result.body, { status: result.status, headers: { "content-type": "application/json" } });
  }

  const { resp } = await passthrough(env, headers, "/audio/transcriptions", bytes);
  const refunded = isProviderFailure(resp.status);
  if (refunded) await refundQuota(env, quota.claims, quota.category, gate.ticket);
  logRoute(env, { task: res.task, how: res.how, headerUnknown: res.headerUnknown, category, quota: quotaLabel(gate.ticket, refunded), provider: "openai", requested: model, model, status: resp.status, ms: Date.now() - started, usage: null, finishReason: null, attempts: 1 });
  return resp;
}
