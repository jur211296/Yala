/**
 * APNs desde el Worker — spike G0 de Grupos→backend (semilla del módulo real de G8).
 *
 * Objetivo del spike: verificar empíricamente que el `fetch` de Workers negocia el
 * transporte contra APNs (api.push.apple.com exige HTTP/2). Por eso la firma pública
 * separa DIAGNÓSTICO de fallo: si `fetch` RESUELVE, el transporte negoció (status +
 * apns-id + body con el `reason` de APNs); si `fetch` LANZA, es fallo de transporte
 * (el caso "no HTTP/2") y viaja como `transportError` — sendPush NUNCA rechaza.
 *
 * JWT de provider: ES256 con la APNs Auth Key (.p8, PKCS8 PEM). APNs exige tokens de
 * <1h y desaconseja re-firmar más de 1 vez cada 20 min → cache en module scope con
 * TTL 50 min. Cada isolate firma el suyo en cold start: tokens concurrentes válidos
 * del mismo key id son aceptables (la guía de Apple es de cadencia de refresh, no un
 * límite de tokens vivos); a volumen de spike es irrelevante.
 */
import { importPKCS8, SignJWT } from "jose";
import type { Env } from "../env";
import { acceptedBundleIDs } from "../env";

export interface ApnsPushRequest {
  deviceToken: string; // hex de 64 chars
  sandbox: boolean; // true → api.sandbox.push.apple.com (builds con aps-environment=development)
  pushType?: ApnsPushType;
  payload?: Record<string, unknown>;
  /**
   * `apns-priority` (2.4, Live Activity por push). Solo cuenta para `liveactivity`, donde Apple admite 5 (se entrega cuando
   * le conviene al teléfono, no gasta presupuesto) o 10 (en el acto, gasta presupuesto). `background` siempre va a 5 y
   * `alert` a 10, como hasta ahora.
   */
  priority?: 5 | 10;
  /**
   * Segundos que APNs debe guardar el push si el device está inalcanzable. `0` = no reintentar
   * (se descarta al instante), que es lo correcto para un `background` cuyo único fin es
   * despertar a la app: un delta viejo no sirve para nada.
   *
   * Para una ALERTA es justo lo contrario y por eso se parametriza: con `0`, el aviso de que
   * alguien pidió entrar a tu grupo se pierde para siempre si tenías el teléfono apagado. El
   * default de una alerta pasa a 24 h — más allá, un «alguien quiere unirse» ya no es
   * accionable y encima llega descolocado.
   */
  expirationSeconds?: number;
  /**
   * `apns-collapse-id` (2.4, apple-pay-banco-sin-doble-aviso): dos avisos con el mismo id en un mismo teléfono se
   * enseñan como UNO, el último reemplaza al anterior. APNs lo acota a 64 bytes: uno más largo no se manda (la cabecera
   * se omite y el aviso sale igual, sin juntarse).
   */
  collapseId?: string;
}

/** Tope de APNs para `apns-collapse-id`. */
export const APNS_COLLAPSE_ID_MAX_BYTES = 64;

/** La cabecera solo si cabe: un id de más de 64 bytes haría que APNs rechazara el aviso entero. */
export function collapseIdHeader(collapseId: string | undefined): Record<string, string> {
  if (!collapseId) return {};
  if (new TextEncoder().encode(collapseId).length > APNS_COLLAPSE_ID_MAX_BYTES) return {};
  return { "apns-collapse-id": collapseId };
}

/** Tipos de push que manda el gateway. `liveactivity` abre, actualiza o cierra la tarjeta de una Live Activity (2.4). */
export type ApnsPushType = "background" | "alert" | "liveactivity";

/** Sufijo del topic que Apple exige para los push de una Live Activity: `<bundle>.push-type.liveactivity`. */
export const LIVEACTIVITY_TOPIC_SUFFIX = ".push-type.liveactivity";

/** El topic de cada tipo: el bundle id a secas, o con el sufijo de Live Activity. */
export function apnsTopic(bundleId: string, pushType: ApnsPushType): string {
  return pushType === "liveactivity" ? `${bundleId}${LIVEACTIVITY_TOPIC_SUFFIX}` : bundleId;
}

/** `apns-priority`: `background` exige 5 (10 está prohibido), `alert` va a 10 y `liveactivity` a lo que se pida (10 por defecto). */
export function apnsPriority(pushType: ApnsPushType, priority?: 5 | 10): "5" | "10" {
  if (pushType === "background") return "5";
  if (pushType === "liveactivity") return priority === 5 ? "5" : "10";
  return "10";
}

export type LiveActivityEvent = "start" | "update" | "end";

export interface LiveActivityPayloadInput {
  event: LiveActivityEvent;
  /** Segundos unix del cambio. iOS descarta un push con un `timestamp` más viejo que el último que aplicó. */
  timestamp: number;
  /** El `ContentState` de la tarjeta, ya codificado como la app lo decodifica. Apple lo pide en todo evento, también en `end`. */
  contentState?: unknown;
  /** Segundos unix en que iOS retira la tarjeta terminada. Solo con `end`; en el pasado = en el acto (`RETIRO_EN_EL_ACTO_MS`). */
  dismissalDate?: number;
  /** Segundos unix en que la tarjeta pasa a «desactualizada». Opcional. */
  staleDate?: number;
  // --- Solo con `start` (push-to-start). Apple exige `attributes-type`, `attributes` y `alert`. ---
  /** El nombre del tipo `ActivityAttributes` de la app. */
  attributesType?: string;
  /** Los atributos fijos de la tarjeta, codificados como la app los decodifica. */
  attributes?: Record<string, unknown>;
  /** `input-push-token: 1` (iOS 18): iOS da a la app un token para cambiar o cerrar la tarjeta que abre este push. */
  inputPushToken?: boolean;
  /**
   * `input-push-channel` (iOS 18): la tarjeta nace suscrita a ese canal de difusión y escucha por ahí sus cambios y su cierre.
   * Sustituye a `inputPushToken`: una tarjeta lleva un solo tipo de push. Si el id no es un canal válido, iOS no la abre.
   */
  inputPushChannel?: string;
  /** El aviso con que iOS anuncia la tarjeta. Textos ya resueltos. */
  alert?: { title: string; body: string; sound?: string };
}

/**
 * El cuerpo `aps` de un push de Live Activity (Apple, «Starting and updating Live Activities with ActivityKit push
 * notifications»): `timestamp`, `event`, `content-state`, al cerrar `dismissal-date` y, al abrir, el tipo, los atributos, el
 * aviso y `input-push-token` o, si va por canal, `input-push-channel`. Nada fuera de `aps`.
 */
export function liveActivityPayload(input: LiveActivityPayloadInput): Record<string, unknown> {
  const aps: Record<string, unknown> = { timestamp: Math.floor(input.timestamp), event: input.event };
  if (input.contentState !== undefined && input.contentState !== null) aps["content-state"] = input.contentState;
  if (input.event === "end" && input.dismissalDate !== undefined) aps["dismissal-date"] = Math.floor(input.dismissalDate);
  if (input.staleDate !== undefined) aps["stale-date"] = Math.floor(input.staleDate);
  if (input.event === "start") {
    if (input.attributesType !== undefined) aps["attributes-type"] = input.attributesType;
    if (input.attributes !== undefined) aps.attributes = input.attributes;
    if (input.inputPushChannel) aps["input-push-channel"] = input.inputPushChannel;
    else if (input.inputPushToken) aps["input-push-token"] = 1;
    if (input.alert !== undefined) aps.alert = input.alert;
  }
  return { aps };
}

/** Tope de APNs para el cuerpo de un push de Live Activity. */
export const APNS_LIVEACTIVITY_MAX_BYTES = 4096;

export interface ApnsPushResult {
  delivered: boolean; // status === 200
  status?: number; // status HTTP de APNs (ausente si fetch lanzó)
  apnsId?: string; // header apns-id de la respuesta
  body?: string; // cuerpo raw de APNs ({"reason":"BadDeviceToken"} etc.)
  transportError?: string; // fetch lanzó — el caso "no negocia HTTP/2"
  host: string;
  topic: string;
}

/** El .p8 pegado como secret puede llegar con `\n` literales; normalizar a saltos reales. */
function normalizePem(pem: string): string {
  return pem.replace(/\\n/g, "\n").trim();
}

/** Firma el JWT de provider de APNs. Claims: solo iss (team id) + iat; APNs no pide exp. */
export async function signApnsJwt(p8Pem: string, keyId: string, teamId: string): Promise<string> {
  const key = await importPKCS8(normalizePem(p8Pem), "ES256");
  return new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: keyId })
    .setIssuer(teamId)
    .setIssuedAt()
    .sign(key);
}

const JWT_TTL_MS = 50 * 60 * 1000; // <1h que exige APNs, >20min entre re-firmas
let jwtCache: { token: string; issuedAtMs: number; keyId: string } | null = null;

/** Solo para tests (expiry con fake timers). */
export function _resetJwtCacheForTests(): void {
  jwtCache = null;
}

/** El JWT de provider en caché. Lo comparte `apnsCanales.ts`: Apple pide no firmar uno nuevo más de una vez cada 20 min. */
export async function getApnsJwt(env: Env): Promise<string> {
  const now = Date.now();
  if (jwtCache && jwtCache.keyId === env.APNS_KEY_ID && now - jwtCache.issuedAtMs < JWT_TTL_MS) {
    return jwtCache.token;
  }
  // El guard por keyId invalida el cache si se rota la key sin redeploy.
  const token = await signApnsJwt(env.APNS_AUTH_KEY!, env.APNS_KEY_ID!, env.APPLE_TEAM_ID);
  jwtCache = { token, issuedAtMs: now, keyId: env.APNS_KEY_ID! };
  return token;
}

/** Payload default del spike: silent push + contrato de clasificación con el cliente (key top-level "yala"). */
function defaultPayload(): Record<string, unknown> {
  return {
    aps: { "content-available": 1 },
    yala: { kind: "g0-spike", sentAt: new Date().toISOString() },
  };
}

/** Ventana por defecto de una alerta: 24 h. Ver el docblock de `expirationSeconds`. */
const ALERT_EXPIRATION_SECONDS = 24 * 60 * 60;

/**
 * Traduce «cuánto tiempo debe guardarlo APNs» al INSTANTE unix que exige la cabecera.
 *
 * Un `0` explícito se respeta tal cual y NO se convierte en instante: es el valor sentinela de
 * APNs para «no reintentar», y calcularle un timestamp lo rompería.
 */
function apnsExpiration(pushType: ApnsPushType, seconds?: number): number {
  // Una Live Activity sin ventana explícita no se guarda: el cambio de una tarjeta de 5 minutos no sirve más tarde.
  const window = seconds ?? (pushType === "alert" ? ALERT_EXPIRATION_SECONDS : 0);
  if (window <= 0) return 0;
  return Math.floor(Date.now() / 1000) + window;
}

export async function sendPush(env: Env, req: ApnsPushRequest): Promise<ApnsPushResult> {
  const host = req.sandbox ? "https://api.sandbox.push.apple.com" : "https://api.push.apple.com";
  // Para push background y alert el topic es el bundle id sin sufijo; para liveactivity, con `.push-type.liveactivity`.
  // Staging tiene un solo id, pero el parsing tolera lista CSV (mismo helper que attest).
  const pushType = req.pushType ?? "background";
  const topic = apnsTopic(acceptedBundleIDs(env)[0], pushType);
  const jwt = await getApnsJwt(env);

  try {
    const res = await fetch(`${host}/3/device/${req.deviceToken}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${jwt}`,
        "apns-topic": topic,
        "apns-push-type": pushType,
        // background exige priority 5 (10 está prohibido); liveactivity admite 5 o 10.
        "apns-priority": apnsPriority(pushType, req.priority),
        // `apns-expiration` es un INSTANTE unix, no una duración: `0` significa «entrégalo ya o
        // deséchalo». Estuvo clavado en `0` mientras el único push era `background`, donde es lo
        // correcto. Una alerta con `0` se pierde entera si el teléfono está apagado, en avión o sin
        // cobertura — que es justo cuando más falta hace que APNs la guarde.
        "apns-expiration": String(apnsExpiration(pushType, req.expirationSeconds)),
        "content-type": "application/json",
        ...collapseIdHeader(req.collapseId),
      },
      body: JSON.stringify(req.payload ?? defaultPayload()),
    });
    const body = await res.text();
    return {
      delivered: res.status === 200,
      status: res.status,
      apnsId: res.headers.get("apns-id") ?? undefined,
      body: body.length > 0 ? body : undefined,
      host,
      topic,
    };
  } catch (err) {
    // Fallo de TRANSPORTE (probable negociación ALPN/HTTP-2) — el veredicto del spike.
    return { delivered: false, transportError: String(err), host, topic };
  }
}
