/**
 * Canales de difusión de APNs (iOS 18) para Live Activities: crear, leer, listar y borrar canales, y mandar un `update` o un
 * `end` a todos los teléfonos suscritos a uno (2.4, YAL-760). Diseño y mediciones:
 * `docs/propuestas/live-activity-canales-ios18/propuesta.md`. La tarjeta del correo del banco se abre y se cierra por aquí
 * con `LIVEACTIVITY_CORREO_CANAL = "on"` (YAL-761, `src/mail/liveactivityCorreo/tarjeta.ts`).
 *
 * Mismo criterio que `sendPush`: ninguna función lanza. Si `fetch` RESUELVE, viajan el status y el `reason` de APNs; si
 * LANZA, es fallo de transporte (`transportError`), que es lo que se vería si el Worker no negociara HTTP/2 en 2195 o 2196.
 * Una llamada que no contesta se corta a los `TECHO_LLAMADA_MS`: la tarjeta espera a que se cree su canal para abrirse.
 * El JWT es el de `apns.ts`: Apple acepta la misma llave `.p8`. Nunca se loguea un id de canal.
 */
import type { Context } from "hono";
import { acceptedBundleIDs, allowsDevBypass, type Env } from "../env";
import { jsonError } from "../errors";
import { getApnsJwt, liveActivityPayload } from "./apns";

/** Gestión de canales. Los de sandbox y los de producción son distintos y no se comparten. */
export function hostDeGestion(sandbox: boolean): string {
  return sandbox ? "https://api-manage-broadcast.sandbox.push.apple.com:2195" : "https://api-manage-broadcast.push.apple.com:2196";
}

/**
 * Envío por canal. La tabla de Apple dice este host y su ejemplo, `api-broadcast.…`. Medido el 24-dic-2026: los dos nombres
 * son alias del mismo servidor en sandbox y contestan igual, así que se usa el de siempre.
 */
export function hostDeEnvio(sandbox: boolean): string {
  return sandbox ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com";
}

/** El otro host de la documentación. Solo lo usa la ruta de diagnóstico, para compararlos con la llave de verdad. */
export function hostDeEnvioAlterno(sandbox: boolean): string {
  return sandbox ? "https://api-broadcast.sandbox.push.apple.com" : "https://api-broadcast.push.apple.com";
}

/**
 * `1`: APNs guarda el último mensaje hasta 8 h para el teléfono sin red. `0`: no guarda nada y admite más envíos. No se puede
 * cambiar después de crear el canal.
 */
export type GuardadoCanal = 0 | 1;

/** Cuánto guarda APNs un mensaje de un canal con guardado `1`, como mucho. */
export const CANAL_GUARDADO_MAX_S = 8 * 60 * 60;

/** Cuánto se espera a APNs en cada llamada. Pasado, cuenta como fallo de transporte. */
export const TECHO_LLAMADA_MS = 5_000;
/** Listar puede traer hasta 10.000 ids y nadie espera por ello. */
const TECHO_LISTAR_MS = 30_000;

export interface RespuestaCanal {
  ok: boolean;
  /** Ausente si `fetch` lanzó. */
  status?: number;
  /** El `reason` de APNs cuando rechaza. */
  reason?: string;
  requestId?: string;
  transportError?: string;
  host: string;
  /** Lo que tardó la llamada, en ms. */
  ms: number;
}

interface Llamada {
  host: string;
  ruta: string;
  metodo: "GET" | "POST" | "DELETE";
  /** El status con que Apple dice que salió bien: 201 al crear, 204 al borrar, 200 lo demás. */
  esperado: number;
  cabeceras?: Record<string, string>;
  cuerpo?: unknown;
  techoMs?: number;
}

async function llamar(env: Env, l: Llamada): Promise<{ r: RespuestaCanal; headers?: Headers; json?: Record<string, unknown> }> {
  const inicio = Date.now();
  try {
    const jwt = await getApnsJwt(env);
    const res = await fetch(`${l.host}${l.ruta}`, {
      method: l.metodo,
      headers: {
        authorization: `bearer ${jwt}`,
        ...(l.cuerpo !== undefined ? { "content-type": "application/json" } : {}),
        ...l.cabeceras,
      },
      ...(l.cuerpo !== undefined ? { body: JSON.stringify(l.cuerpo) } : {}),
      signal: AbortSignal.timeout(l.techoMs ?? TECHO_LLAMADA_MS),
    });
    const json = objeto(await res.text());
    const r: RespuestaCanal = { ok: res.status === l.esperado, status: res.status, host: l.host, ms: Date.now() - inicio };
    if (typeof json?.reason === "string") r.reason = json.reason;
    const requestId = res.headers.get("apns-request-id");
    if (requestId) r.requestId = requestId;
    return { r, headers: res.headers, json };
  } catch (err) {
    return { r: { ok: false, transportError: String(err), host: l.host, ms: Date.now() - inicio } };
  }
}

function objeto(texto: string): Record<string, unknown> | undefined {
  try {
    const v: unknown = JSON.parse(texto);
    return v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : undefined;
  } catch {
    return undefined;
  }
}

/** APNs dice que ese canal no existe (borrado, o un id que no vale): ni reintentar ni borrar sirve de nada. */
export function canalNoExiste(r: RespuestaCanal): boolean {
  return !r.ok && (r.status === 410 || r.reason === "ChannelNotRegistered" || r.reason === "BadChannelId");
}

/** ¿Es un fallo pasajero? La misma regla que `clasificarRespuesta` para los envíos por token: sin respuesta, 429 o 5xx. */
export function falloPasajero(r: RespuestaCanal): boolean {
  return !r.ok && (r.status === undefined || r.status === 429 || r.status >= 500);
}

/** El mismo bundle que usa `sendPush`; en la ruta va a secas, sin el sufijo de Live Activity. */
function rutaDeApp(env: Env, fin: "channels" | "all-channels"): string {
  return `/1/apps/${acceptedBundleIDs(env)[0]}/${fin}`;
}

/** Crea un canal. `ok` solo si además llegó su id: un canal sin id no sirve para nada. */
export async function crearCanal(
  env: Env,
  o: { sandbox: boolean; guardado?: GuardadoCanal },
): Promise<RespuestaCanal & { canalId?: string }> {
  const { r, headers } = await llamar(env, {
    host: hostDeGestion(o.sandbox),
    ruta: rutaDeApp(env, "channels"),
    metodo: "POST",
    esperado: 201,
    cuerpo: { "message-storage-policy": o.guardado ?? 1, "push-type": "LiveActivity" },
  });
  const canalId = headers?.get("apns-channel-id") ?? undefined;
  return canalId ? { ...r, canalId } : { ...r, ok: false };
}

export async function leerCanal(
  env: Env,
  o: { sandbox: boolean; canalId: string },
): Promise<RespuestaCanal & { guardado?: number; pushType?: string }> {
  const { r, json } = await llamar(env, {
    host: hostDeGestion(o.sandbox),
    ruta: rutaDeApp(env, "channels"),
    metodo: "GET",
    esperado: 200,
    cabeceras: { "apns-channel-id": o.canalId },
  });
  return {
    ...r,
    ...(typeof json?.["message-storage-policy"] === "number" ? { guardado: json["message-storage-policy"] } : {}),
    ...(typeof json?.["push-type"] === "string" ? { pushType: json["push-type"] } : {}),
  };
}

/** Borra un canal. No se deshace, y APNs aún puede entregar lo que tuviera guardado. */
export async function borrarCanal(env: Env, o: { sandbox: boolean; canalId: string }): Promise<RespuestaCanal> {
  const { r } = await llamar(env, {
    host: hostDeGestion(o.sandbox),
    ruta: rutaDeApp(env, "channels"),
    metodo: "DELETE",
    esperado: 204,
    cabeceras: { "apns-channel-id": o.canalId },
  });
  return r;
}

/** Todos los canales de la app en ese entorno. Sin `canales`, la respuesta no se pudo leer: no es una lista vacía. */
export async function listarCanales(env: Env, o: { sandbox: boolean }): Promise<RespuestaCanal & { canales?: string[] }> {
  const { r, json } = await llamar(env, {
    host: hostDeGestion(o.sandbox),
    ruta: rutaDeApp(env, "all-channels"),
    metodo: "GET",
    esperado: 200,
    techoMs: TECHO_LISTAR_MS,
  });
  if (!r.ok) return r;
  const lista = json?.channels;
  if (!Array.isArray(lista)) return { ...r, ok: false };
  return { ...r, canales: lista.filter((c): c is string => typeof c === "string") };
}

export interface EnvioPorCanal {
  sandbox: boolean;
  canalId: string;
  /** Un canal no abre tarjetas: Apple solo admite `update` y `end`. */
  event: "update" | "end";
  /** Apple pide `content-state` en todo evento, también al cerrar. */
  contentState: unknown;
  /** Segundos unix del cambio. */
  timestamp: number;
  /** Segundos unix en que iOS retira la tarjeta. Solo con `end`; en el pasado, en el acto. */
  dismissalDate?: number;
  staleDate?: number;
  priority?: 1 | 5 | 10;
  /**
   * Segundos que APNs guarda el mensaje. Sin él, `0`. En un canal con guardado `0`, cualquier valor que no sea cero hace que
   * APNs lo rechace.
   */
  expirationSeconds?: number;
  /** Solo diagnóstico: el otro host de la documentación. */
  hostAlterno?: boolean;
}

export async function enviarPorCanal(env: Env, e: EnvioPorCanal): Promise<RespuestaCanal & { uniqueId?: string }> {
  const guardar = Math.min(e.expirationSeconds ?? 0, CANAL_GUARDADO_MAX_S);
  const { r, headers } = await llamar(env, {
    host: e.hostAlterno ? hostDeEnvioAlterno(e.sandbox) : hostDeEnvio(e.sandbox),
    ruta: `/4/broadcasts/apps/${acceptedBundleIDs(env)[0]}`,
    metodo: "POST",
    esperado: 200,
    cabeceras: {
      "apns-channel-id": e.canalId,
      "apns-push-type": "liveactivity",
      "apns-priority": String(e.priority ?? 10),
      // Un INSTANTE unix, no una duración; `0` es «no lo guardes».
      "apns-expiration": String(guardar > 0 ? Math.floor(Date.now() / 1000) + guardar : 0),
    },
    cuerpo: liveActivityPayload({
      event: e.event,
      timestamp: e.timestamp,
      contentState: e.contentState,
      dismissalDate: e.dismissalDate,
      staleDate: e.staleDate,
    }),
  });
  const uniqueId = headers?.get("apns-unique-id");
  return uniqueId ? { ...r, uniqueId } : r;
}

/** Las cuatro llamadas que usa una tarjeta. Se inyectan en los tests. */
export interface CanalesApns {
  crear: typeof crearCanal;
  enviar: typeof enviarPorCanal;
  borrar: typeof borrarCanal;
  listar: typeof listarCanales;
}

export const CANALES_APNS: CanalesApns = { crear: crearCanal, enviar: enviarPorCanal, borrar: borrarCanal, listar: listarCanales };

// --- La ruta de diagnóstico (solo fuera de producción) --------------------------------------------------------------------

export interface DiagnosticoCanales {
  /** Todo respondió lo que Apple documenta y no quedó ningún canal de la prueba. */
  ok: boolean;
  crear: RespuestaCanal;
  leer?: RespuestaCanal & { guardado?: number; pushType?: string };
  /** Cuántos canales hay y si el recién creado está entre ellos. Sin ids. */
  listar?: RespuestaCanal & { total?: number; incluyeElNuevo?: boolean };
  enviar?: RespuestaCanal;
  enviarAlterno?: RespuestaCanal;
  borrar?: RespuestaCanal;
  /** Los canales que quedan después de borrar el de la prueba. */
  quedan?: number;
}

/**
 * El recorrido entero contra APNs: crea un canal, lo lee, lista, manda un `end` por los dos hosts y lo borra. El canal nace
 * sin suscriptores, así que ningún teléfono recibe nada. El borrado va pase lo que pase en medio, porque aquí nadie lanza.
 */
export async function diagnosticarCanales(env: Env, sandbox: boolean, now = Date.now()): Promise<DiagnosticoCanales> {
  const { canalId, ...crear } = await crearCanal(env, { sandbox });
  if (!canalId) return { ok: false, crear };
  const leer = await leerCanal(env, { sandbox, canalId });
  const { canales, ...lista } = await listarCanales(env, { sandbox });
  const listar = { ...lista, ...(canales ? { total: canales.length, incluyeElNuevo: canales.includes(canalId) } : {}) };
  const end = {
    sandbox,
    canalId,
    event: "end" as const,
    contentState: {},
    timestamp: now / 1000,
    dismissalDate: now / 1000 - 3600,
    expirationSeconds: 60,
  };
  const enviar = await enviarPorCanal(env, end);
  const enviarAlterno = await enviarPorCanal(env, { ...end, hostAlterno: true });
  let borrar = await borrarCanal(env, { sandbox, canalId });
  if (!borrar.ok) borrar = await borrarCanal(env, { sandbox, canalId });
  const quedan = (await listarCanales(env, { sandbox })).canales?.length;
  return {
    ok: leer.ok && listar.incluyeElNuevo === true && enviar.ok && borrar.ok,
    crear,
    leer,
    listar,
    enviar,
    enviarAlterno,
    borrar,
    ...(quedan !== undefined ? { quedan } : {}),
  };
}

/**
 * `POST /v1/debug/canales`: mide la gestión y el envío por canal desde el Worker. Mismo control de acceso que
 * `/v1/debug/push`: 404 en producción, `X-Yala-Dev-Secret` fuera de ella y 503 sin la llave de APNs. Siempre contra sandbox:
 * los canales de producción no se tocan para probar. Un fallo de APNs va en el cuerpo 200, como diagnóstico.
 */
export async function handleDebugCanales(c: Context<{ Bindings: Env }>): Promise<Response> {
  if (!allowsDevBypass(c.env)) return jsonError("yala_bad_request", "no disponible", 404);
  const secret = c.req.header("X-Yala-Dev-Secret");
  if (!secret || secret !== c.env.DEV_SHARED_SECRET) return jsonError("yala_attest_invalid", "dev secret inválido", 401);
  if (!c.env.APNS_AUTH_KEY || !c.env.APNS_KEY_ID) return jsonError("yala_unavailable", "APNs not configured", 503);
  return c.json(await diagnosticarCanales(c.env, true));
}
