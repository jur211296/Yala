/**
 * La IA para Yala web (parte 6 de 9, YAL-578): la entrada interna `WebAIGateway` (src/worker.ts) llama a esto con el token
 * de la sesión web. No tiene ruta pública: solo se alcanza por el service binding `GATEWAY_WEB_AI` del Worker de la web.
 *
 * Lo que sustituye a App Attest y a StoreKit, que un navegador no puede dar (mismo molde que `groupsWriter.ts`):
 * - Solo un token `yala_web` (web3_02) pasa. Uno `authenticated` (el de la app) se saltaría App Attest; uno
 *   `yala_mcp_reader` es del conector. Con otro rol se responde `role` y la web renueva el token una vez.
 * - El plan sale de la CUENTA, no del dispositivo: `account_entitlements` del D1 del gateway, la misma fila que escribe
 *   `POST /account/entitlement` desde el iPhone (`sync/entitlement.ts`). Sin fila viva, Free.
 * - La cuota es la de la cuenta: cubo `sub:<user_id>` (`accountQuotaBucket`) con la política de siempre (`policy.ts`), y
 *   se aplica SIEMPRE, también con `ENFORCE = "observe"` (staging): sin App Attest, el límite es parte de lo que lo
 *   sustituye, y aquí cada llamada cuesta dinero.
 * - Una lista CERRADA de tareas (`WEB_AI_TASKS`), siempre nombradas: la web no deduce ni manda modelo. Lo demás es
 *   `invalid` sin gastar cuota.
 *
 * El trabajo de verdad (forma, tope de cuerpo, proveedor, reembolso si el proveedor falla, la nota de voz que no se cobra
 * dos veces, el registro de uso) es el núcleo de `/v1/*` (`ai/handler.ts`): las rutas del iPhone no cambian.
 *
 * Interruptor: `WEB_AI_GATEWAY = "on"` (wrangler). Apagado, todo responde `disabled` sin tocar nada.
 */
import type { Env } from "../env";
import type { SessionClaims, Tier } from "../attest/session";
import { verifyUserToken } from "../sync/userauth";
import { getAccountEntitlementConReintento, isAccountProActive } from "../db";
import { accountQuotaBucket, isProviderFailure } from "../ratelimit";
import { runAudioTranscription, runChatCompletion } from "../ai/handler";
import { TASK_HEADER, TASKS, type TaskId } from "../ai/tasks";
import { TIME_ZONE_HEADER, USER_TOKEN_HEADER } from "../ai/explore";

export const WEB_AI_ROLE = "yala_web";

/** Las tareas que la web puede pedir. Ni las de solo versiones viejas, ni la Bandeja (`inbox.enrich`), ni las internas. */
export const WEB_AI_TASKS = [
  "chat.explore",
  "chat.suggestions",
  "photo.read",
  // YAL-868: las fotos y las páginas escaneadas al conciliar con el banco.
  "statement.read",
  "voice.transcribe",
  "text.parse",
  "receipt.photo",
  "receipt.transcribe",
  "receipt.voice",
  "insights.cards",
  "insights.cashflow",
  "insights.deviation",
  "trends.summary",
  "insights.ants",
  "budgets.suggest",
] as const satisfies readonly TaskId[];

export type WebAITask = (typeof WEB_AI_TASKS)[number];
const ALLOWED: ReadonlySet<TaskId> = new Set<TaskId>(WEB_AI_TASKS);

export type WebAIError = "disabled" | "token" | "role" | "pro_required" | "rate" | "too_large" | "invalid" | "upstream";

/**
 * `ok`: lo que contestó el proveedor, ya decodificado (un `chat.completion` o `{ text }`). Error: el motivo; `detail`
 * afina sin contenido del usuario (`trial`, `daily`/`burst`, `task`, el código del gateway o el estado del proveedor).
 */
export type WebAIResult = { ok: true; status: number; body: unknown } | { ok: false; error: WebAIError; detail?: string };

export interface WebChatInput {
  /** Una de `WEB_AI_TASKS` con `endpoint: "chat"`. */
  task: string;
  /** El cuerpo de chat con forma OpenAI (`messages`, y lo que la fila deje pasar). La fila elige modelo y parámetros. */
  body: Record<string, unknown>;
  /** IANA de la persona, para `chat.explore` («hoy», «este mes»). */
  timeZone?: string;
}

export interface WebTranscriptionInput {
  /** `voice.transcribe` o `receipt.transcribe`. */
  task: string;
  audio: ArrayBuffer | Uint8Array;
  /** `audio/webm`, `audio/mp4`… lo que grabó el navegador. */
  mimeType: string;
  filename?: string;
  /** ISO 639-1 (o `zh-cn`…), como manda la app. */
  language?: string;
  /** Términos de la persona, uno por línea (comercios, subcategorías), como manda la app. */
  prompt?: string;
}

type Failure = { ok: false; error: WebAIError; detail?: string };

function decodeClaims(token: string): Record<string, unknown> | null {
  const part = token.split(".")[1];
  if (!part) return null;
  try {
    const b64 = part.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(part.length / 4) * 4, "=");
    return JSON.parse(atob(b64)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

type Opened = { claims: SessionClaims; token: string; env: Env };

/** Interruptor, tarea, firma, rol y plan: todo lo que se decide antes de tocar la cuota. */
async function open(env: Env, token: unknown, task: string, endpoint: "chat" | "transcription"): Promise<Opened | Failure> {
  if (env.WEB_AI_GATEWAY !== "on") return { ok: false, error: "disabled" };
  if (!ALLOWED.has(task as TaskId) || TASKS[task as TaskId].endpoint !== endpoint) return { ok: false, error: "invalid", detail: "task" };
  if (typeof token !== "string" || !token) return { ok: false, error: "token" };

  // Verificar ANTES de leer el claim: un `role` sin firma no vale nada.
  const user = await verifyUserToken(env, token);
  if (!user) return { ok: false, error: "token" };
  if (decodeClaims(token)?.role !== WEB_AI_ROLE) return { ok: false, error: "role" };

  let tier: Tier;
  try {
    tier = isAccountProActive(await getAccountEntitlementConReintento(env, user.sub)) ? "pro" : "free";
  } catch (err) {
    console.log(`[web-ai] plan ilegible: ${String(err).slice(0, 120)}`);
    return { ok: false, error: "upstream", detail: "entitlement" };
  }
  // La cuota de la web se aplica siempre (ver arriba): el núcleo lee `ENFORCE` del env que recibe.
  return { claims: { keyId: accountQuotaBucket(user.sub), tier }, token, env: { ...env, ENFORCE: "enforce" } };
}

/** De la respuesta del núcleo (sobre de error propio o del proveedor) al resultado que entiende la web. */
export async function toWebResult(resp: Response): Promise<WebAIResult> {
  const text = await resp.text();
  let json: unknown = null;
  try {
    json = JSON.parse(text);
  } catch {
    json = null;
  }
  if (resp.status >= 200 && resp.status < 300) {
    return json === null ? { ok: false, error: "upstream", detail: "body" } : { ok: true, status: resp.status, body: json };
  }
  const raw = (json as { error?: { type?: unknown } } | null)?.error?.type;
  const type = typeof raw === "string" ? raw : "";
  switch (type) {
    case "yala_pro_required":
      return { ok: false, error: "pro_required" };
    case "yala_trial_exhausted":
      return { ok: false, error: "pro_required", detail: "trial" };
    case "yala_quota_daily":
      return { ok: false, error: "rate", detail: "daily" };
    case "yala_quota_burst":
      return { ok: false, error: "rate", detail: "burst" };
    case "yala_too_large":
      return { ok: false, error: "too_large" };
    case "yala_feature_off":
      return { ok: false, error: "disabled" };
    case "yala_bad_request":
    case "yala_bad_input":
    case "yala_task_mismatch":
    case "yala_model_not_allowed":
      return { ok: false, error: "invalid", detail: type };
  }
  // Un fallo del proveedor (el núcleo ya devolvió el uso) o del gateway: pasajero.
  if (isProviderFailure(resp.status) || resp.status >= 500) return { ok: false, error: "upstream", detail: String(resp.status) };
  // Un 4xx del proveedor: la petición no le gustó. Gasta, como en la app.
  return { ok: false, error: "invalid", detail: `provider_${resp.status}` };
}

/** Una línea por llamada para `wrangler tail`: tarea y resultado. NUNCA contenido de la persona. */
function logOutcome(task: string, r: WebAIResult): WebAIResult {
  console.log(JSON.stringify({ evt: "web_ai", task: task.slice(0, 40), ok: r.ok, ...(r.ok ? {} : { error: r.error, detail: r.detail ?? "" }) }));
  return r;
}

const taskOf = (input: unknown) => {
  const t = (input as { task?: unknown } | null)?.task;
  return typeof t === "string" ? t : "";
};

/** Una tarea de chat (`chat.explore`, `photo.read`, `insights.*`…) en nombre de la persona de la sesión web. */
export async function runWebChatTask(env: Env, token: unknown, input: WebChatInput): Promise<WebAIResult> {
  const task = taskOf(input);
  const opened = await open(env, token, task, "chat");
  if ("ok" in opened) return logOutcome(task, opened);
  const body = input.body;
  if (!body || typeof body !== "object" || Array.isArray(body) || !Array.isArray((body as { messages?: unknown }).messages)) {
    return logOutcome(task, { ok: false, error: "invalid", detail: "body" });
  }
  const bytes = new TextEncoder().encode(JSON.stringify(body));
  const headers = new Headers({ "content-type": "application/json", [TASK_HEADER]: task });
  // `chat.explore` lee las tablas de la persona con su propio token (RLS), nunca con `service_role`.
  if (task === "chat.explore") headers.set(USER_TOKEN_HEADER, opened.token);
  if (typeof input.timeZone === "string" && input.timeZone) headers.set(TIME_ZONE_HEADER, input.timeZone.slice(0, 64));
  return logOutcome(task, await toWebResult(await runChatCompletion(opened.env, opened.claims, headers, bytes, { onlyTasks: ALLOWED })));
}

/** Una transcripción (`voice.transcribe`, `receipt.transcribe`). El multipart lo arma el gateway, con el modelo de siempre. */
export async function runWebTranscriptionTask(env: Env, token: unknown, input: WebTranscriptionInput): Promise<WebAIResult> {
  const task = taskOf(input);
  const opened = await open(env, token, task, "transcription");
  if ("ok" in opened) return logOutcome(task, opened);
  const audio = input.audio instanceof Uint8Array ? input.audio : input.audio instanceof ArrayBuffer ? new Uint8Array(input.audio) : null;
  if (!audio || audio.byteLength === 0) return logOutcome(task, { ok: false, error: "invalid", detail: "audio" });
  const mime = typeof input.mimeType === "string" && /^audio\/[a-z0-9.+-]+(;[^\r\n]*)?$/i.test(input.mimeType) ? input.mimeType : "";
  if (!mime) return logOutcome(task, { ok: false, error: "invalid", detail: "mime" });
  const info = TASKS[task as WebAITask];
  // Antes de armar el multipart (el núcleo vuelve a comprobar el tope con el cuerpo entero).
  if (audio.byteLength > info.maxBodyBytes) return logOutcome(task, { ok: false, error: "too_large" });

  const form = new FormData();
  const filename = typeof input.filename === "string" && /^[\w.-]{1,64}$/.test(input.filename) ? input.filename : "nota";
  form.append("file", new Blob([audio], { type: mime }), filename);
  // El núcleo solo acepta `whisper-1` en el multipart (`resolveTranscriptionTask`); el modelo real lo pone la fila.
  form.append("model", info.legacyModel);
  if (typeof input.language === "string" && input.language) form.append("language", input.language.slice(0, 16));
  if (typeof input.prompt === "string" && input.prompt) form.append("prompt", input.prompt.slice(0, 4000));
  const encoded = new Response(form);
  const bytes = new Uint8Array(await encoded.arrayBuffer());
  const headers = new Headers({ "content-type": encoded.headers.get("content-type") ?? "", [TASK_HEADER]: task });
  return logOutcome(task, await toWebResult(await runAudioTranscription(opened.env, opened.claims, headers, bytes, { onlyTasks: ALLOWED })));
}
