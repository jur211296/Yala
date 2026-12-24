/**
 * La tarjeta de Apple Pay (Live Activity) desde el servidor (2.4, pieza 2b; decisión de Jürgen del 12-dic: el doble aviso
 * y el cierre de la tarjeta se resuelven en el servidor).
 *
 * El intent de Apple Pay abre la tarjeta con `pushType: .token` y, si iOS le da el token de esa actividad a tiempo, lo
 * registra en `POST /mail/applepay-pendiente` (el mismo `id` que la pieza 2a) junto con dos estados de la tarjeta que la
 * app ya tradujo (`estado_confirmado`, `estado_vencido`) y `vence_en`. El servidor no traduce ni inventa texto: manda esos
 * estados tal cual, como `content-state`.
 *
 *  - **El banco confirma el pago** (`processIncomingMail` → `cerrarTarjetaConfirmada`): un `end` con `estado_confirmado` y
 *    retiro a los 2 minutos. Un solo push: un `end` con contenido cambia la tarjeta y la cierra a la vez.
 *  - **El correo llega con la tarjeta viva** (`actualizarTarjetaApplePay`, decisiones 1B y 2A del 21-dic-2026): si el
 *    correo casa con el pago dentro de los 5 minutos desde el pago, un `update` (sin terminarla) con los datos del correo
 *    y un solo botón, «Aprobar en Yala». **No depende de la bandera**: basta el token guardado y la llave de APNs. Si sale,
 *    el `end` de «el banco lo confirmó» ya no se manda; si no sale, todo sigue como antes. Pasados los 5 minutos no se
 *    manda nada y la Bandeja une el gasto en silencio (decisión 5A).
 *  - **Nadie la tocó en 5 minutos** (el cron de cada minuto → `cerrarTarjetasVencidas`): un `end` con `estado_vencido` y
 *    retiro en el acto. La notificación de siempre la programa el teléfono (sigue igual).
 *
 * **Lo demás depende de la bandera `LIVEACTIVITY_PUSH = "on"`** (`wrangler.toml`), que Dan enciende junto con el cron. Con
 * ella apagada la ruta contesta `cierre_por_push: false` y la app da la tarjeta por terminada en el acto, con su retiro a
 * los 5 minutos, como antes de esta pieza; el cron no toca D1. Así una app nueva frente a un Worker sin el cron nunca deja
 * una tarjeta viva que nadie va a cerrar.
 *
 * Idempotente y a prueba de reintentos: cada cierre se reclama con `cerrado_en` (UPDATE … WHERE cerrado_en IS NULL) antes
 * de mandar; un fallo pasajero lo suelta para que el minuto siguiente lo reintente, hasta 30 min después de vencer. Un
 * token que APNs rechaza (`BadDeviceToken`, `Unregistered`, 410) se borra. Nunca se loguea ni el importe ni el comercio
 * ni el token.
 */
import { conReintentoD1 } from "../d1-reintento";
import type { Env } from "../env";
import {
  APNS_LIVEACTIVITY_MAX_BYTES,
  liveActivityPayload,
  sendPush,
  type ApnsPushRequest,
  type ApnsPushResult,
  type LiveActivityEvent,
} from "../push/apns";

export type LiveActivitySender = (env: Env, req: ApnsPushRequest) => Promise<ApnsPushResult>;

/** La bandera vive en `[vars]` de `wrangler.toml`; no está en `Env` para no tocar el tipo compartido. */
type EnvLiveActivity = Env & { LIVEACTIVITY_PUSH?: string };

/** Lo que la tarjeta enseña «el banco lo confirmó» antes de retirarse. */
export const LIVEACTIVITY_CONFIRMADO_VISIBLE_MS = 2 * 60 * 1000;
/** Un cierre que falla por algo pasajero se reintenta en cada minuto hasta esto después de vencer. */
export const LIVEACTIVITY_REINTENTO_MAX_MS = 30 * 60 * 1000;
/** Cierres por minuto, como mucho. */
export const LIVEACTIVITY_LOTE = 100;
/**
 * Cuánto antes de ahora va la `dismissal-date` de un cierre que retira la tarjeta en el acto (YAL-760). Apple pide una fecha
 * en el pasado; «ahora» puede quedar en el futuro para un teléfono con el reloj algo atrasado.
 */
export const RETIRO_EN_EL_ACTO_MS = 60 * 60 * 1000;
/** Cuánto guarda APNs un cierre si el teléfono no está alcanzable. */
const END_EXPIRATION_S = 60 * 60;

/** Prefijo con que se guarda un token de APNs sandbox (builds de desarrollo). Sin prefijo, producción. */
export const SANDBOX_PREFIX = "sandbox:";

/** ¿Está encendido el cierre por push en este Worker? Bandera más la llave de APNs. */
export function cierrePorPushEncendido(env: Env): boolean {
  return (env as EnvLiveActivity).LIVEACTIVITY_PUSH === "on" && !!env.APNS_AUTH_KEY && !!env.APNS_KEY_ID;
}

/** Cómo se guarda el token en `activity_push_token`: en minúsculas y, si es de sandbox, con su prefijo. */
export function guardarToken(token: string, sandbox: boolean): string {
  const hex = token.toLowerCase();
  return sandbox ? `${SANDBOX_PREFIX}${hex}` : hex;
}

/** Lo contrario de `guardarToken`. `null` si lo guardado no es un token válido. */
export function leerToken(guardado: string | null | undefined): { token: string; sandbox: boolean } | null {
  if (!guardado) return null;
  const sandbox = guardado.startsWith(SANDBOX_PREFIX);
  const token = sandbox ? guardado.slice(SANDBOX_PREFIX.length) : guardado;
  return /^[0-9a-f]{8,400}$/.test(token) ? { token, sandbox } : null;
}

/** El desenlace de un push, sin datos: lo que decide qué se hace con la fila. */
export type ResultadoEnvio = "enviado" | "token_invalido" | "reintentar" | "descartado";

function apnsReason(body: string | undefined): string | undefined {
  if (!body) return undefined;
  try {
    const parsed = JSON.parse(body) as { reason?: unknown };
    return typeof parsed.reason === "string" ? parsed.reason : undefined;
  } catch {
    return undefined;
  }
}

/** La respuesta de APNs en una de cuatro. 410 y los motivos de token muerto borran el token. */
export function clasificarRespuesta(r: ApnsPushResult): ResultadoEnvio {
  if (r.delivered) return "enviado";
  if (r.transportError !== undefined || r.status === undefined) return "reintentar";
  const reason = apnsReason(r.body);
  if (r.status === 410 || reason === "BadDeviceToken" || reason === "Unregistered" || reason === "ExpiredToken") {
    return "token_invalido";
  }
  if (r.status === 429 || r.status >= 500) return "reintentar";
  return "descartado";
}

export interface EventoTarjeta {
  /** `activity_push_token` tal como está en D1. */
  guardado: string | null;
  event: LiveActivityEvent;
  /** El estado de la tarjeta en JSON, tal como lo mandó la app. */
  estadoJson: string | null;
  /** epoch ms en que iOS retira la tarjeta (solo `end`). */
  retiroEn?: number;
  /**
   * Solo `update`: epoch ms hasta el que la tarjeta sigue viva. Va como `stale-date` y acota cuánto guarda APNs el push: un
   * teléfono que vuelve a tener red después no recibe una tarjeta que ya se fue. Sin él, 5 minutos como antes.
   */
  vigenteHasta?: number;
  now: number;
}

function contenido(estadoJson: string | null): unknown {
  if (!estadoJson) return undefined;
  try {
    return JSON.parse(estadoJson);
  } catch {
    return undefined;
  }
}

function bytes(payload: unknown): number {
  return new TextEncoder().encode(JSON.stringify(payload)).length;
}

/** El push exacto de un evento, o `null` si no se puede mandar (token inválido o un `update` demasiado grande). */
export function pushDeTarjeta(ev: EventoTarjeta): ApnsPushRequest | null {
  const token = leerToken(ev.guardado);
  if (!token) return null;
  const base = {
    event: ev.event,
    timestamp: Math.floor(ev.now / 1000),
    dismissalDate: ev.event === "end" && ev.retiroEn !== undefined ? Math.floor(ev.retiroEn / 1000) : undefined,
    staleDate: ev.event === "update" && ev.vigenteHasta !== undefined ? Math.floor(ev.vigenteHasta / 1000) : undefined,
  };
  let payload = liveActivityPayload({ ...base, contentState: contenido(ev.estadoJson) });
  if (bytes(payload) > APNS_LIVEACTIVITY_MAX_BYTES) {
    // Un `update` sin contenido no sirve; un `end` sin contenido sí cierra la tarjeta con lo último que enseñaba.
    if (ev.event !== "end") return null;
    payload = liveActivityPayload(base);
  }
  return {
    deviceToken: token.token,
    sandbox: token.sandbox,
    pushType: "liveactivity",
    priority: 10,
    payload,
    expirationSeconds:
      ev.event === "end"
        ? END_EXPIRATION_S
        : ev.vigenteHasta !== undefined
          ? Math.max(1, Math.ceil((ev.vigenteHasta - ev.now) / 1000))
          : 5 * 60,
  };
}

/** Manda el evento. Nunca lanza. */
export async function enviarEventoTarjeta(env: Env, ev: EventoTarjeta, send: LiveActivitySender = sendPush): Promise<ResultadoEnvio> {
  if (!leerToken(ev.guardado)) return "token_invalido";
  const req = pushDeTarjeta(ev);
  if (!req) return "descartado";
  try {
    return clasificarRespuesta(await send(env, req));
  } catch {
    return "reintentar";
  }
}

function d1<T>(etiqueta: string, fn: () => Promise<T>): Promise<T> {
  return conReintentoD1(fn, { etiqueta: `liveactivity-${etiqueta}` });
}

/** Reclama el cierre de una fila: solo uno lo consigue. */
async function reclamar(env: Env, userId: string, id: string, now: number): Promise<boolean> {
  const r = await d1("claim", () =>
    env.DB.prepare(
      `UPDATE applepay_pendiente SET cerrado_en = ?
        WHERE user_id = ? AND id = ? AND cerrado_en IS NULL AND activity_push_token IS NOT NULL`,
    )
      .bind(now, userId, id)
      .run(),
  );
  return (r.meta?.changes ?? 0) > 0;
}

/** Lo que se hace con la fila según el desenlace. `soltar`: el cierre se reintentará. */
async function asentar(env: Env, userId: string, id: string, resultado: ResultadoEnvio, soltar: boolean): Promise<void> {
  if (resultado === "token_invalido") {
    await d1("forget-token", () =>
      env.DB.prepare("UPDATE applepay_pendiente SET activity_push_token = NULL WHERE user_id = ? AND id = ?").bind(userId, id).run(),
    );
  } else if (resultado === "reintentar" && soltar) {
    await d1("release", () =>
      env.DB.prepare("UPDATE applepay_pendiente SET cerrado_en = NULL WHERE user_id = ? AND id = ?").bind(userId, id).run(),
    );
  }
}

export type CierreConfirmado = ResultadoEnvio | "sin_tarjeta" | "apagado";

/**
 * El banco confirmó el pago `pagoId`: si su tarjeta sigue viva y tiene token, pasa a «el banco lo confirmó» y se retira a
 * los 2 minutos. Sin token (la app no lo registró, o la tarjeta ya se cerró) no manda nada, como en la pieza 2a. Si el
 * envío falla por algo pasajero, la fila se suelta y el cron la cierra al vencer. Nunca lanza.
 */
export async function cerrarTarjetaConfirmada(
  env: Env,
  userId: string,
  pagoId: string,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
): Promise<CierreConfirmado> {
  if (!cierrePorPushEncendido(env)) return "apagado";
  try {
    const fila = await d1("confirmed-read", () =>
      env.DB.prepare(
        `SELECT activity_push_token, estado_confirmado FROM applepay_pendiente
          WHERE user_id = ? AND id = ? AND activity_push_token IS NOT NULL AND cerrado_en IS NULL`,
      )
        .bind(userId, pagoId)
        .first<{ activity_push_token: string; estado_confirmado: string | null }>(),
    );
    if (!fila || !(await reclamar(env, userId, pagoId, now))) return "sin_tarjeta";
    const resultado = await enviarEventoTarjeta(
      env,
      {
        guardado: fila.activity_push_token,
        event: "end",
        estadoJson: fila.estado_confirmado,
        retiroEn: now + LIVEACTIVITY_CONFIRMADO_VISIBLE_MS,
        now,
      },
      send,
    );
    await asentar(env, userId, pagoId, resultado, true);
    console.log(`[liveactivity] confirmado resultado=${resultado}`);
    return resultado;
  } catch (err) {
    console.log(`[liveactivity] confirmado fallo: ${String(err).slice(0, 80)}`);
    return "reintentar";
  }
}

// --- El correo completa la tarjeta de Apple Pay (decisiones 1B, 2A y 5A de Jürgen, 21-dic-2026; YAL-647) ---------------

/** La tarjeta de Apple Pay vive 5 minutos desde el pago (decisión 2A; `LiveActivities24Logica.vidaSinUsar`). */
export const LIVEACTIVITY_APPLEPAY_VIDA_MS = 5 * 60 * 1000;

/** Lo que el correo aporta a la tarjeta, ya formateado y con los textos de la plantilla del teléfono. */
export interface DatosDelCorreo {
  cifra: string;
  /** El nombre limpio del comercio. Vacío: se queda el de la tarjeta. */
  detalle: string;
  compacto: string;
  /** `yala://inbox/mail/<borrador>`: «Aprobar en Yala» abre el gasto en la Bandeja, que lo une al de Apple Pay. */
  enlace: string;
  cuenta: string | null;
  categoria: string | null;
  aprobarEnYala: string;
  elegirEnYala: string;
  resumenAccesible: string;
}

/**
 * La tarjeta de Apple Pay completada con el correo: parte de `estado_confirmado` (la cabecera, el icono y el título «el
 * banco lo confirmó» que la app ya tradujo) y cambia los datos por los del correo. Un solo botón, «Aprobar en Yala»
 * (decisión 1B). Con `unida` (YAL-660) la extensión pone sus textos de tarjeta unida; el servidor no traduce.
 * `null` si el estado guardado no es un `TarjetaVivaEstado` legible: entonces no se manda nada.
 */
export function estadoApplePayCompletado(estadoConfirmadoJson: string | null, d: DatosDelCorreo): Record<string, unknown> | null {
  const base = contenido(estadoConfirmadoJson);
  if (!base || typeof base !== "object" || Array.isArray(base)) return null;
  const b = base as Record<string, unknown>;
  if (typeof b.cabecera !== "string" || typeof b.icono !== "string" || typeof b.titulo !== "string") return null;
  const pildoras: { texto: string; tono?: "saber" }[] = [];
  if (d.cuenta) pildoras.push({ texto: d.cuenta });
  if (d.categoria) pildoras.push({ texto: d.categoria });
  if (!d.cuenta || !d.categoria) pildoras.push({ texto: d.elegirEnYala, tono: "saber" });
  return {
    ...b,
    tono: "accion",
    cifra: d.cifra,
    detalle: d.detalle.length > 0 ? d.detalle : typeof b.detalle === "string" ? b.detalle : "",
    pildoras,
    botones: [{ titulo: d.aprobarEnYala, accion: "abrir", principal: true, enlace: d.enlace, etiquetaAccesible: d.aprobarEnYala }],
    compacto: d.compacto,
    terminado: false,
    enlace: d.enlace,
    resumenAccesible: d.resumenAccesible,
    unida: true,
  };
}

export type TarjetaCompletada = ResultadoEnvio | "apagado" | "sin_tarjeta" | "vencida" | "sin_textos";

/**
 * El correo del banco casó con el pago `pagoId`: si su tarjeta sigue dentro de sus 5 minutos desde el pago y la app
 * registró su token, se ACTUALIZA (`update`, sin terminarla) con los datos del correo. No depende de `LIVEACTIVITY_PUSH`:
 * solo del token guardado y de la llave de APNs. La tarjeta se sigue yendo a los 5 minutos del pago, como hoy: este push
 * no la cierra ni reclama `cerrado_en`.
 *
 * `datos` se pide solo si hay tarjeta viva: lee la plantilla del teléfono. `null` (sin plantilla) = no se cambia el texto
 * y no se manda nada. Sin token, vencida o cualquier error: no se manda nada y quien llama sigue como hoy. Nunca lanza.
 */
export async function actualizarTarjetaApplePay(
  env: Env,
  userId: string,
  pagoId: string,
  datos: () => Promise<DatosDelCorreo | null>,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
): Promise<TarjetaCompletada> {
  if (!env.APNS_AUTH_KEY || !env.APNS_KEY_ID) return "apagado";
  try {
    const fila = await d1("complete-read", () =>
      env.DB.prepare(
        `SELECT activity_push_token, estado_confirmado, paid_at FROM applepay_pendiente
          WHERE user_id = ? AND id = ? AND activity_push_token IS NOT NULL AND cerrado_en IS NULL`,
      )
        .bind(userId, pagoId)
        .first<{ activity_push_token: string; estado_confirmado: string | null; paid_at: number }>(),
    );
    if (!fila) return "sin_tarjeta";
    const finDeVida = Number(fila.paid_at) + LIVEACTIVITY_APPLEPAY_VIDA_MS;
    if (!(now < finDeVida)) {
      console.log("[liveactivity] completar resultado=vencida");
      return "vencida";
    }
    const d = await datos();
    const estado = d ? estadoApplePayCompletado(fila.estado_confirmado, d) : null;
    if (!estado) {
      console.log("[liveactivity] completar resultado=sin_textos");
      return "sin_textos";
    }
    const resultado = await enviarEventoTarjeta(
      env,
      { guardado: fila.activity_push_token, event: "update", estadoJson: JSON.stringify(estado), vigenteHasta: finDeVida, now },
      send,
    );
    // Un token muerto se olvida; lo demás no toca la fila: el cierre de los 5 minutos sigue siendo el de siempre.
    await asentar(env, userId, pagoId, resultado, false);
    console.log(`[liveactivity] completar resultado=${resultado}`);
    return resultado;
  } catch (err) {
    console.log(`[liveactivity] completar fallo: ${String(err).slice(0, 80)}`);
    return "reintentar";
  }
}

export interface ResumenCron {
  enviadas: number;
  invalidas: number;
  reintentar: number;
  descartadas: number;
}

interface FilaVencida {
  user_id: string;
  id: string;
  activity_push_token: string;
  estado_vencido: string | null;
  vence_en: number;
}

/**
 * El cron de cada minuto: cierra las tarjetas vencidas (`vence_en` pasado), con token y sin `cerrado_en`, con un `end`
 * que lleva `estado_vencido` y las retira en el acto. Con la bandera apagada no toca D1. Nunca lanza.
 */
export async function cerrarTarjetasVencidas(env: Env, now = Date.now(), send: LiveActivitySender = sendPush): Promise<ResumenCron> {
  const resumen: ResumenCron = { enviadas: 0, invalidas: 0, reintentar: 0, descartadas: 0 };
  if (!cierrePorPushEncendido(env)) return resumen;
  try {
    const res = await d1("due", () =>
      env.DB.prepare(
        `SELECT user_id, id, activity_push_token, estado_vencido, vence_en FROM applepay_pendiente
          WHERE activity_push_token IS NOT NULL AND cerrado_en IS NULL AND vence_en IS NOT NULL AND vence_en <= ?
          ORDER BY vence_en LIMIT ?`,
      )
        .bind(now, LIVEACTIVITY_LOTE)
        .all<FilaVencida>(),
    );
    for (const fila of res.results ?? []) {
      if (!(await reclamar(env, fila.user_id, fila.id, now))) continue;
      const resultado = await enviarEventoTarjeta(
        env,
        { guardado: fila.activity_push_token, event: "end", estadoJson: fila.estado_vencido, retiroEn: now - RETIRO_EN_EL_ACTO_MS, now },
        send,
      );
      const soltar = now - Number(fila.vence_en) < LIVEACTIVITY_REINTENTO_MAX_MS;
      await asentar(env, fila.user_id, fila.id, resultado, soltar);
      if (resultado === "enviado") resumen.enviadas++;
      else if (resultado === "token_invalido") resumen.invalidas++;
      else if (resultado === "reintentar") resumen.reintentar++;
      else resumen.descartadas++;
    }
  } catch (err) {
    console.log(`[liveactivity] cron fallo: ${String(err).slice(0, 80)}`);
  }
  if (resumen.enviadas + resumen.invalidas + resumen.reintentar + resumen.descartadas > 0) {
    console.log(
      `[liveactivity] cron enviadas=${resumen.enviadas} invalidas=${resumen.invalidas} reintentar=${resumen.reintentar} descartadas=${resumen.descartadas}`,
    );
  }
  return resumen;
}

/**
 * ¿Cerrará el servidor esta tarjeta por push? Lo contesta la ruta a la app tras registrar el token: solo con la bandera
 * encendida, el token, el estado de vencer y `vence_en` guardados, y la fila sin confirmar ni cerrar. Si el banco ya
 * confirmó antes de que llegara el token, la app la cierra sola (el aviso del banco ya se calló en la pieza 2a).
 */
export async function cierrePorPushListo(env: Env, userId: string, id: string): Promise<boolean> {
  if (!cierrePorPushEncendido(env)) return false;
  const fila = await d1("ready", () =>
    env.DB.prepare(
      `SELECT 1 AS ok FROM applepay_pendiente
        WHERE user_id = ? AND id = ? AND activity_push_token IS NOT NULL AND estado_vencido IS NOT NULL
          AND vence_en IS NOT NULL AND confirmado_en IS NULL AND cerrado_en IS NULL`,
    )
      .bind(userId, id)
      .first<{ ok: number }>(),
  );
  return fila !== null;
}
