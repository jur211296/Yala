/**
 * La tarjeta (Live Activity) de un gasto del correo del banco, desde el servidor (2.4, YAL-560; pedido de Jürgen del
 * 17-dic: aprobar rápido desde la pantalla bloqueada y, pasados los minutos, el aviso de siempre).
 *
 *  1. **Abrir** (`abrirTarjetaCorreo`, desde `processIncomingMail`): un push `start` a cada token de push-to-start de la
 *     cuenta. La app puede estar cerrada. Si ninguno sale, devuelve `false` y el aviso de siempre va en el acto.
 *  2. **A los 5 minutos sin usarla** (`cerrarTarjetasCorreoVencidas`, el cron de cada minuto): un `end` a cada tarjeta
 *     cuyo token llegó y el aviso de siempre, con la categoría que deja aprobar al mantenerlo pulsado. Una sola vez.
 *  3. **Si se usó** (`POST /mail/liveactivity/usada`): ni cierre ni aviso.
 *  1b. **De noche** (YAL-654): un teléfono dentro de sus horas de silencio (las manda la app con su permiso de inicio) no
 *     recibe la tarjeta, como Apple Pay, que de noche no la abre. Si ninguno la recibe por eso, el aviso va ahora, sin
 *     sonido (`callado`), y el gasto queda en la Bandeja. Un teléfono que no mandó su silencio sigue como antes.
 *     La notificación única de Apple Pay + correo hace lo mismo a la hora en que sale (YAL-666).
 *  4. **Si el registro de Apple Pay del mismo pago llega después** (`retirarApplePayRepetida`, desde
 *     `POST /mail/applepay-pendiente`): la tarjeta de Apple Pay repetida se retira y esta se queda, con su hora de salida.
 *     Su aviso pasa a llevar el identificador de la notificación de respaldo de Apple Pay, para que quede una sola (YAL-661).
 *
 * La fila se escribe ANTES del push: iOS despierta a la app y su token puede llegar al instante, y si el Worker muere a
 * mitad, el cron manda el aviso igual. Todo depende de `LIVEACTIVITY_CORREO = "on"` y de la llave de APNs. Apagada, no toca
 * KV ni D1. Nunca se loguea el importe, el comercio ni un token.
 */
import { conReintentoD1 } from "../../d1-reintento";
import type { Env } from "../../env";
import { sendPush } from "../../push/apns";
import {
  clasificarRespuesta,
  enviarEventoTarjeta,
  LIVEACTIVITY_APPLEPAY_VIDA_MS,
  LIVEACTIVITY_LOTE,
  LIVEACTIVITY_REINTENTO_MAX_MS,
  RETIRO_EN_EL_ACTO_MS,
  type LiveActivitySender,
  type ResultadoEnvio,
} from "../liveactivity";
import { esMismoPago, type MovimientoCorreo, type PagoApplePay } from "../match";
import { isBankMailExpense, sendBankMailNotice, type AvisoUnico, type BankMailNoticeResult } from "../notify";
import type { DraftPayload } from "../store";
import { CORREO_TARJETA_ICONO, CORREO_TARJETA_VIDA_MS, enlaceCorreo, estadoTarjetaCorreo, pushDeInicio, type EstadoTarjetaCorreo } from "./contrato";
import {
  actividadesDe,
  asentarCierre,
  avisoDe,
  borrarFila,
  crearFila,
  enSilencio,
  filasVencidas,
  guardarActividad,
  listarTokensInicio,
  olvidarActividad,
  olvidarAviso,
  olvidarTokenInicio,
  reclamar,
  soltar,
  type TokenInicioConSilencio,
} from "./guardado";

/** La bandera vive en `[vars]` de `wrangler.toml`; no está en `Env`, como `LIVEACTIVITY_PUSH`. */
export function tarjetaCorreoEncendida(env: Env): boolean {
  return (env as Env & { LIVEACTIVITY_CORREO?: string }).LIVEACTIVITY_CORREO === "on" && !!env.APNS_AUTH_KEY && !!env.APNS_KEY_ID;
}

function fallo(donde: string, err: unknown): void {
  console.log(`[correo-tarjeta] ${donde} fallo: ${String(err).slice(0, 80)}`);
}

/**
 * Abre la tarjeta en los teléfonos de la cuenta. `true` si al menos uno la recibió: entonces el aviso espera 5 minutos.
 * También `true` si ninguno la recibió porque todos los que la admiten están en sus horas de silencio (YAL-654): entonces
 * el aviso ya salió aquí, sin sonido (`avisarCallado`). `false` (apagada, ingreso, sin token, no cabe, APNs la rechaza o
 * cualquier error): el aviso va ahora, como siempre. Nunca lanza.
 */
export async function abrirTarjetaCorreo(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
  avisarCallado: AvisoSender = (e, u, d, p) => sendBankMailNotice(e, u, d, p, send, { callado: true }),
): Promise<boolean> {
  if (!tarjetaCorreoEncendida(env) || !isBankMailExpense(payload)) return false;
  let callados = 0;
  try {
    const pushes: { t: TokenInicioConSilencio; req: NonNullable<ReturnType<typeof pushDeInicio>> }[] = [];
    for (const t of await listarTokensInicio(env, userId)) {
      // De noche ese teléfono no abre tarjeta, como Apple Pay.
      if (enSilencio(t.silencio, now)) {
        callados++;
        continue;
      }
      const req = pushDeInicio(draftId, payload, t, now);
      if (req) pushes.push({ t, req });
    }
    if (pushes.length === 0) {
      if (callados === 0) return false;
      // Todos los teléfonos que la abrirían están en silencio: sin tarjeta, el aviso ahora y sin sonar. Si no sale, no se
      // repite con sonido: el gasto ya está en la Bandeja.
      const r = await avisarCallado(env, userId, draftId, payload);
      console.log(`[correo-tarjeta] abrir silencio=${callados} aviso=callado enviados=${r.delivered}`);
      return true;
    }
    await crearFila(env, userId, draftId, payload, now, now + CORREO_TARJETA_VIDA_MS);
    let abiertas = 0;
    for (const { t, req } of pushes) {
      const resultado = await send(env, req).then(clasificarRespuesta, () => "reintentar" as const);
      if (resultado === "enviado") abiertas++;
      else if (resultado === "token_invalido") await olvidarTokenInicio(env, userId, t.token).catch((e) => fallo("olvidar token", e));
    }
    console.log(`[correo-tarjeta] abrir enviadas=${abiertas} de=${pushes.length} silencio=${callados}`);
    if (abiertas > 0) return true;
  } catch (err) {
    fallo("abrir", err);
  }
  // Ninguna salió: la fila sobra, porque el aviso va ahora. Si no se pudiera borrar, el cron lo repetiría a los 5 minutos.
  await borrarFila(env, userId, draftId).catch((e) => fallo("borrar fila", e));
  return false;
}

/**
 * El `content-state` del `end` que retira la tarjeta (YAL-760). Apple lo pide en todo evento, y sin él la tarjeta podía
 * quedarse en pantalla. Es el último que enseñó, rehecho con lo que guarda la fila (`aviso`) y los textos del teléfono: no se
 * guarda otra copia del importe. Si el aviso ya se borró (la tarjeta se usó o el aviso salió), va uno sin datos: iOS la retira
 * en el acto y solo necesita poder leerlo. Lleva siempre los campos obligatorios de `TarjetaVivaEstado`. Nunca lanza.
 */
export async function estadoAlRetirar(env: Env, userId: string, draftId: string, aviso: string | null): Promise<string> {
  let textos: TokenInicioConSilencio["plantilla"] | undefined;
  try {
    textos = (await listarTokensInicio(env, userId))[0]?.plantilla;
    if (textos && aviso) return JSON.stringify(estadoTarjetaCorreo(draftId, leerAviso(aviso).payload, textos));
  } catch (err) {
    fallo("estado al retirar", err);
  }
  const vacio: EstadoTarjetaCorreo = {
    cabecera: textos?.cabecera ?? "Yala",
    icono: CORREO_TARJETA_ICONO,
    tono: "accion",
    titulo: textos?.titulo ?? "",
    cifra: "",
    detalle: "",
    pildoras: [],
    botones: [],
    compacto: "",
    terminado: false,
    enlace: enlaceCorreo(draftId),
    resumenAccesible: textos?.titulo ?? "Yala",
  };
  return JSON.stringify(vacio);
}

/**
 * Manda el `end` a cada token, con su estado y retiro en el acto, y olvida los que ya no hacen falta. `pendiente`: alguno
 * falló por algo pasajero y se reintenta. `enviados`: cuántos aceptó APNs.
 */
export async function cerrarActividades(
  env: Env,
  userId: string,
  draftId: string,
  guardados: string[],
  aviso: string | null,
  now: number,
  send: LiveActivitySender,
): Promise<{ pendiente: boolean; enviados: number }> {
  let pendiente = false;
  let enviados = 0;
  if (guardados.length === 0) return { pendiente, enviados };
  const estadoJson = await estadoAlRetirar(env, userId, draftId, aviso);
  for (const guardado of guardados) {
    const resultado = await enviarEventoTarjeta(env, { guardado, event: "end", estadoJson, retiroEn: now - RETIRO_EN_EL_ACTO_MS, now }, send);
    if (resultado === "enviado") enviados++;
    if (resultado === "reintentar") pendiente = true;
    else await olvidarActividad(env, userId, draftId, guardado);
  }
  return { pendiente, enviados };
}

export interface ResumenTarjetasCorreo {
  /** Vencidas cuyo `end` llegó de verdad a al menos un teléfono (o que APNs dio por terminadas). */
  cerradas: number;
  avisos: number;
  reintentar: number;
  /**
   * Vencidas sin permiso de cierre: nunca llegó el token de push de la tarjeta, así que el servidor no pudo retirarla y
   * puede seguir en pantalla. No suman en `cerradas` (YAL-633). Si el token llega después, `registrarActividad` la retira.
   */
  sinPermiso: number;
}

export type AvisoSender = (
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  unico?: AvisoUnico,
  callado?: boolean,
) => Promise<BankMailNoticeResult>;

// --- La notificación única de Apple Pay + correo (decisión 3B, YAL-649) -------------------------------------------------

/**
 * Cuánto antes de que venza la tarjeta de Apple Pay sale la notificación única. El cron corre cada minuto y la de respaldo
 * del teléfono sale justo al vencer: la del servidor tiene que llegar antes para que la extensión la cancele y suene UNA,
 * con los datos del correo. Si llegara después, la reemplaza sin volver a sonar (lo hace la extensión).
 */
export const AVISO_UNICO_ADELANTO_MS = 60 * 1000;
/** Hasta cuánto antes de confirmarse el pago se busca el borrador del correo que lo confirmó. */
const AVISO_UNICO_BUSQUEDA_MS = 10 * 60 * 1000;
const APPLEPAY_PREFIJO = "applepay:";

/**
 * Lo que se guarda en `correo_tarjeta.aviso` de una notificación única: el borrador del correo y de qué pago es. Lo llevan dos
 * filas distintas: la propia de la notificación única (`draft_id` = uuid del pago, `prepararAvisosUnicos`) y la de una tarjeta
 * del correo que cubrió un Apple Pay tardío (`draft_id` = `mail_draft_id`, `retirarApplePayRepetida`). Las separa
 * `esFilaDeAvisoUnico`: la segunda conserva la hora y las reglas de la tarjeta del correo.
 */
interface AvisoGuardado extends DraftPayload {
  aviso_unico?: { referencia: string; mail_draft_id: string };
}

/** El `draft_id` de la fila de la notificación única: el uuid del pago, el mismo que la app manda a `/usada`. */
export function filaAvisoUnico(referencia: string): string | null {
  const id = referencia.toLowerCase();
  if (!id.startsWith(APPLEPAY_PREFIJO)) return null;
  const uuid = id.slice(APPLEPAY_PREFIJO.length);
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(uuid) ? uuid : null;
}

interface PagoConfirmado {
  user_id: string;
  id: string;
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  paid_at: number;
  utc_offset_min: number | null;
  vence_en: number;
  confirmado_en: number;
}

/** El borrador del correo que confirmó el pago: el más cercano a la confirmación que casa fuerte. */
async function correoDelPago(env: Env, p: PagoConfirmado): Promise<{ id: string; payload: DraftPayload } | null> {
  const res = await env.DB.prepare(
    `SELECT id, created_at, payload FROM mail_drafts
      WHERE user_id = ? AND created_at >= ? AND created_at <= ? ORDER BY created_at DESC LIMIT 20`,
  )
    .bind(p.user_id, Number(p.confirmado_en) - AVISO_UNICO_BUSQUEDA_MS, Number(p.confirmado_en))
    .all<{ id: string; created_at: number; payload: string }>();
  const pago: PagoApplePay = {
    amount: Number(p.amount),
    currency: p.currency,
    merchant: p.merchant,
    last4: p.last4,
    paidAt: Number(p.paid_at),
    utcOffsetMin: Number(p.utc_offset_min ?? 0),
  };
  for (const row of res.results ?? []) {
    let payload: DraftPayload;
    try {
      payload = JSON.parse(row.payload) as DraftPayload;
    } catch {
      continue;
    }
    // Solo un correo del banco: lo de Yala web y de la IA viaja por la misma cola.
    if ((payload as { source?: string }).source || typeof payload.amount !== "number") continue;
    const mov: MovimientoCorreo = {
      kind: payload.kind,
      amount: payload.amount,
      currency: payload.currency,
      merchant: payload.merchant,
      last4: payload.account_last4,
      date: payload.date,
      receivedAt: Number(row.created_at),
    };
    if (esMismoPago(pago, mov)) return { id: row.id, payload };
  }
  return null;
}

/**
 * Deja lista la notificación única de cada pago de Apple Pay que el correo del banco confirmó mientras su tarjeta seguía
 * en pantalla (decisiones 2A y 3B): una fila de `correo_tarjeta` con el uuid del pago, el aviso con los datos del correo y
 * el cierre ya reclamado (no hay tarjeta del correo que cerrar). Así la app puede decir que se usó (`/usada` con ese uuid,
 * decisión 4A) y el cron la manda al vencer. Sin `email.ts`: se mira desde aquí, en cada minuto.
 *
 * No hace nada si el pago no abrió tarjeta (`vence_en` nulo) o si el correo llegó cuando ya se había ido (decisión 5A: el
 * teléfono ya avisó, el gasto se completa en la Bandeja en silencio). Si la app ya se llevó el borrador del correo, la
 * fila queda sin aviso y sale la del teléfono, como hoy. Nunca lanza: devuelve cuántas dejó con aviso.
 */
export async function prepararAvisosUnicos(env: Env, now: number): Promise<number> {
  let listas = 0;
  let pagos: PagoConfirmado[];
  try {
    const res = await env.DB.prepare(
      `SELECT p.user_id, p.id, p.amount, p.currency, p.merchant, p.last4, p.paid_at, p.utc_offset_min, p.vence_en,
              p.confirmado_en
         FROM applepay_pendiente p
        WHERE p.confirmado_en IS NOT NULL AND p.vence_en IS NOT NULL AND p.confirmado_en < p.vence_en
          AND p.vence_en > ? AND p.id LIKE 'applepay:%'
          AND NOT EXISTS (SELECT 1 FROM correo_tarjeta t
                           WHERE t.user_id = p.user_id AND t.draft_id = lower(substr(p.id, ${APPLEPAY_PREFIJO.length + 1})))
        ORDER BY p.vence_en LIMIT ?`,
    )
      .bind(now - LIVEACTIVITY_REINTENTO_MAX_MS, LIVEACTIVITY_LOTE)
      .all<PagoConfirmado>();
    pagos = res.results ?? [];
  } catch (err) {
    // Sin la migración de Apple Pay (o D1 caída): como hoy, sale la del teléfono.
    fallo("unica buscar", err);
    return 0;
  }
  for (const p of pagos) {
    try {
      const fila = filaAvisoUnico(p.id);
      if (!fila) continue;
      const correo = await correoDelPago(env, p);
      const aviso: AvisoGuardado | null =
        correo && isBankMailExpense(correo.payload)
          ? { ...correo.payload, aviso_unico: { referencia: p.id.toLowerCase(), mail_draft_id: correo.id } }
          : null;
      // Sin aviso, la fila nace con el aviso ya reclamado: no hay nada que mandar y el cron no la vuelve a mirar.
      const ins = await env.DB.prepare(
        `INSERT OR IGNORE INTO correo_tarjeta (user_id, draft_id, abierta_en, vence_en, aviso, cerrada_en, aviso_en)
         VALUES (?, ?, ?, ?, ?, ?, ?)`,
      )
        .bind(p.user_id, fila, Number(p.paid_at), Number(p.vence_en), aviso ? JSON.stringify(aviso) : null, now, aviso ? null : now)
        .run();
      if (aviso && (ins.meta?.changes ?? 0) > 0) listas++;
    } catch (err) {
      fallo("unica preparar", err);
    }
  }
  if (listas > 0) console.log(`[correo-tarjeta] unica preparadas=${listas}`);
  return listas;
}

/** ¿Sigue el borrador en la cola del servidor? La app lo borra al llevárselo (`/mail/drafts/ack`). */
async function sigueEnLaCola(env: Env, userId: string, draftId: string): Promise<boolean> {
  const fila = await env.DB.prepare("SELECT 1 AS hay FROM mail_drafts WHERE user_id = ? AND id = ?").bind(userId, draftId).first<{ hay: number }>();
  return fila !== null;
}

/**
 * ¿Están en silencio todos los teléfonos de la cuenta? (YAL-666). El aviso va igual a todos, así que basta uno despierto, o
 * uno que no mandó su horario, para que suene. Sin teléfonos, o si no se pueden leer, `false`: suena, como antes.
 */
async function todosEnSilencio(env: Env, userId: string, now: number): Promise<boolean> {
  try {
    const telefonos = await listarTokensInicio(env, userId);
    return telefonos.length > 0 && telefonos.every((t) => enSilencio(t.silencio, now));
  } catch (err) {
    fallo("silencio", err);
    return false;
  }
}

/** El aviso guardado de una fila: el borrador, y si es una notificación única, de qué pago y qué borrador del correo. */
function leerAviso(aviso: string): { payload: DraftPayload; draftId?: string; unico?: AvisoUnico } {
  const { aviso_unico, ...payload } = JSON.parse(aviso) as AvisoGuardado;
  if (!aviso_unico) return { payload };
  return { payload, draftId: aviso_unico.mail_draft_id, unico: { referencia: aviso_unico.referencia } };
}

/** El `aviso_unico` guardado, o `null` si no lo lleva o el aviso no se puede leer. */
function avisoUnicoDe(aviso: string | null): NonNullable<AvisoGuardado["aviso_unico"]> | null {
  if (!aviso?.includes('"aviso_unico"')) return null;
  try {
    return (JSON.parse(aviso) as AvisoGuardado).aviso_unico ?? null;
  } catch {
    return null;
  }
}

/**
 * ¿Es la fila propia de la notificación única (sin tarjeta del correo detrás)? Solo esa sale antes de vencer y solo esa se calla
 * si la app ya se llevó el correo. La tarjeta del correo que cubrió un Apple Pay tardío (YAL-661) lleva `aviso_unico` con su
 * propio `draft_id`: sale a su hora y siempre, porque el teléfono ya no cuenta con su aviso de Apple Pay.
 */
function esFilaDeAvisoUnico(draftId: string, aviso: string | null): boolean {
  const unico = avisoUnicoDe(aviso);
  return unico !== null && unico.mail_draft_id !== draftId;
}

/**
 * El cron de cada minuto: las vencidas sin usar se retiran y mandan su aviso, cada cosa una sola vez (se reclama antes de
 * mandar). Lo pasajero se suelta y se reintenta al minuto siguiente, hasta 30 min después de vencer. Nunca lanza.
 */
export async function cerrarTarjetasCorreoVencidas(
  env: Env,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
  avisar: AvisoSender = (e, u, d, p, unico, callado) => sendBankMailNotice(e, u, d, p, send, { unico, callado }),
): Promise<ResumenTarjetasCorreo> {
  const resumen: ResumenTarjetasCorreo = { cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 };
  if (!tarjetaCorreoEncendida(env)) return resumen;
  await prepararAvisosUnicos(env, now);
  try {
    // Las notificaciones únicas salen un poco antes de vencer (`AVISO_UNICO_ADELANTO_MS`); sus filas nacen con el cierre
    // reclamado, así que aquí solo cuenta su aviso. Las de la tarjeta del correo, al vencer, como siempre; las usadas en un
    // aparato, en cuanto llegan, para retirarlas de los demás (YAL-651).
    const vencidas = await filasVencidas(env, now + AVISO_UNICO_ADELANTO_MS, LIVEACTIVITY_LOTE);
    for (const fila of vencidas) {
      const unica = esFilaDeAvisoUnico(fila.draft_id, fila.aviso);
      if (!unica && fila.usada_en === null && Number(fila.vence_en) > now) continue;
      const { user_id: userId, draft_id: draftId } = fila;
      const reintenta = now - Number(fila.vence_en) < LIVEACTIVITY_REINTENTO_MAX_MS;
      // Cada fila por su lado: una que falle no deja sin aviso a las demás.
      try {
        if (fila.cerrada_en === null && (await reclamar(env, userId, draftId, "cerrada_en", now))) {
          const actividades = await actividadesDe(env, userId, draftId);
          if (actividades.length === 0) {
            // Sin token de la tarjeta no hay nada que mandar: no es un cierre, y contarlo como tal escondía el fallo. La
            // fila queda reclamada igual, para que un token tardío la retire en el acto (`registrarActividad`).
            resumen.sinPermiso++;
            await asentarCierre(env, userId, draftId, "sin_permiso");
          } else {
            const { pendiente, enviados } = await cerrarActividades(env, userId, draftId, actividades, fila.aviso, now, send);
            if (enviados > 0) await asentarCierre(env, userId, draftId, "enviado");
            if (pendiente && reintenta) {
              await soltar(env, userId, draftId, "cerrada_en");
              resumen.reintentar++;
            } else {
              if (enviados === 0) await asentarCierre(env, userId, draftId, "fallido");
              if (!pendiente) resumen.cerradas++;
            }
          }
        }
      } catch (err) {
        fallo("cerrar", err);
      }
      try {
        if (fila.aviso_en !== null || fila.aviso === null) continue;
        if (!(await reclamar(env, userId, draftId, "aviso_en", now))) continue;
        const leido = leerAviso(fila.aviso);
        // La única no sale si la app ya se llevó el correo de la cola: tocar la tarjeta completada (YAL-647) abre la Bandeja
        // por `inbox/mail/<borrador>`, que no pasa por `/usada`. Entonces suena la del teléfono, como hoy, o ninguna.
        // La de una tarjeta del correo sale siempre, como sin Apple Pay.
        if (unica && !(await sigueEnLaCola(env, userId, leido.draftId ?? draftId))) {
          await olvidarAviso(env, userId, draftId);
          continue;
        }
        const r = leido.unico
          ? await avisar(env, userId, leido.draftId ?? draftId, leido.payload, leido.unico, await todosEnSilencio(env, userId, now))
          : await avisar(env, userId, draftId, leido.payload);
        if (r.delivered === 0 && r.transient && reintenta) {
          await soltar(env, userId, draftId, "aviso_en");
          resumen.reintentar++;
          continue;
        }
        if (r.delivered > 0) resumen.avisos++;
        await olvidarAviso(env, userId, draftId);
      } catch (err) {
        fallo("aviso", err);
      }
    }
  } catch (err) {
    fallo("cron", err);
  }
  if (resumen.cerradas + resumen.avisos + resumen.reintentar + resumen.sinPermiso > 0) {
    console.log(
      `[correo-tarjeta] cron cerradas=${resumen.cerradas} sinPermiso=${resumen.sinPermiso} avisos=${resumen.avisos} reintentar=${resumen.reintentar}`,
    );
  }
  return resumen;
}

/**
 * El token de una tarjeta abierta, para poder retirarla. Si llega cuando el cron ya la dio por cerrada (el teléfono tardó
 * en despertar), se retira en el acto: si no, quedaría en pantalla junto al aviso. Queda asentado como `enviado_tarde`.
 * Devuelve si sirvió.
 */
export async function registrarActividad(
  env: Env,
  userId: string,
  draftId: string,
  guardado: string,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
): Promise<boolean> {
  const estado = await guardarActividad(env, userId, draftId, guardado, now);
  if (estado === "sin_tarjeta") return false;
  if (estado === "cerrada") {
    const { pendiente, enviados } = await cerrarActividades(env, userId, draftId, [guardado], await avisoDe(env, userId, draftId), now, send);
    if (enviados > 0) await asentarCierre(env, userId, draftId, "enviado_tarde");
    if (pendiente) await soltar(env, userId, draftId, "cerrada_en");
  }
  return true;
}

// --- El registro de Apple Pay llega DESPUÉS que el correo (decisiones 1B y 2A de Jürgen, 21-dic-2026; YAL-648) -----------

/** Cuántas filas se miran por lado al buscar la pareja. Más que eso en 5 minutos es raro, y lo que no se mira no se toca. */
const PAREJA_LIMITE = 50;

/** El pago tal como lo guardó `applepay-pendiente.ts`, con lo que hace falta para retirar su tarjeta. */
interface FilaPagoPareja {
  id: string;
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  paid_at: number;
  utc_offset_min: number;
  activity_push_token: string | null;
  estado_vencido: string | null;
  confirmado_en: number | null;
  cerrado_en: number | null;
}

function pagoDe(f: FilaPagoPareja): PagoApplePay {
  return {
    amount: Number(f.amount),
    currency: f.currency,
    merchant: f.merchant,
    last4: f.last4,
    paidAt: Number(f.paid_at),
    utcOffsetMin: Number(f.utc_offset_min ?? 0),
  };
}

/** El movimiento del correo de una tarjeta abierta, desde el `aviso` que guardó al abrirse. `null` si no se puede leer. */
function movimientoDe(aviso: string | null, abiertaEn: number): MovimientoCorreo | null {
  if (!aviso) return null;
  try {
    const p = JSON.parse(aviso) as DraftPayload;
    return {
      kind: p.kind,
      amount: p.amount,
      currency: p.currency,
      merchant: p.merchant,
      last4: p.account_last4,
      date: p.date,
      receivedAt: abiertaEn,
    };
  } catch {
    return null;
  }
}

export type RetiroApplePay =
  | "apagado"
  | "sin_tarjeta_applepay"
  | "sin_pareja"
  | "duda"
  | "ocupado"
  | ResultadoEnvio;

/** ¿La tarjeta de Apple Pay ya no está por culpa de la del correo? Con un token muerto tampoco queda nada que cerrar. */
export function retiroHecho(r: RetiroApplePay): boolean {
  return r === "enviado" || r === "token_invalido";
}

/**
 * La tarjeta del correo cubre el pago de Apple Pay que se acaba de retirar: su aviso saldrá con el identificador de la
 * notificación de respaldo del teléfono, y la extensión del iPhone deja una sola (YAL-661). Se escribe solo si el aviso sigue
 * siendo el que se leyó y nadie lo usó ni lo mandó, y nunca encima de un `aviso_unico` ya puesto. La hora no se toca. Nunca
 * lanza: la tarjeta de Apple Pay ya se retiró y eso no se deshace por no poder apuntarlo.
 */
async function apuntarAvisoUnico(env: Env, userId: string, pagoId: string, draftId: string, aviso: string): Promise<void> {
  try {
    const guardado = JSON.parse(aviso) as AvisoGuardado;
    if (guardado.aviso_unico || !filaAvisoUnico(pagoId)) return;
    const nuevo: AvisoGuardado = { ...guardado, aviso_unico: { referencia: pagoId.toLowerCase(), mail_draft_id: draftId } };
    await conReintentoD1(
      () =>
        env.DB.prepare(
          `UPDATE correo_tarjeta SET aviso = ?
            WHERE user_id = ? AND draft_id = ? AND aviso = ? AND usada_en IS NULL AND aviso_en IS NULL`,
        )
          .bind(JSON.stringify(nuevo), userId, draftId, aviso)
          .run(),
      { etiqueta: "correo-tarjeta-pareja-aviso" },
    );
  } catch (err) {
    fallo("applepay tardio aviso", err);
  }
}

/**
 * ¿La tarjeta del correo ya cubrió este pago en una llamada anterior? iOS puede rotar el token de la tarjeta de Apple Pay y la
 * app repite el registro con el pago ya cerrado (YAL-661). `cerrado_en` solo no basta: también lo pone el cierre de los 5
 * minutos. Deja de saberse cuando el aviso del correo sale o la tarjeta se usa, y entonces ya no hace falta. Nunca lanza.
 */
export async function retiradaPorCorreo(env: Env, userId: string, pagoId: string): Promise<boolean> {
  if (!tarjetaCorreoEncendida(env)) return false;
  try {
    const res = await conReintentoD1(
      () =>
        env.DB.prepare(
          `SELECT draft_id, aviso FROM correo_tarjeta
            WHERE user_id = ? AND usada_en IS NULL AND aviso IS NOT NULL ORDER BY abierta_en DESC LIMIT ?`,
        )
          .bind(userId, PAREJA_LIMITE)
          .all<{ draft_id: string; aviso: string }>(),
      { etiqueta: "correo-tarjeta-pareja-cubierta" },
    );
    const referencia = pagoId.toLowerCase();
    return (res.results ?? []).some((t) => {
      const unico = avisoUnicoDe(t.aviso);
      return unico?.referencia === referencia && unico.mail_draft_id === t.draft_id;
    });
  } catch (err) {
    fallo("applepay cubierta", err);
    return false;
  }
}

/**
 * El registro del pago `pagoId` llega al servidor cuando la tarjeta del correo del mismo pago ya está en pantalla. Si el
 * teléfono abrió además la tarjeta de Apple Pay (su token está guardado), hay dos tarjetas del mismo gasto: se retira la de
 * Apple Pay y se queda la del correo, que ya trae los datos completos y conserva su hora de salida (no se tocan sus 5
 * minutos). Su aviso queda apuntado como notificación única de ese pago (`apuntarAvisoUnico`, YAL-661).
 *
 * Solo con una pareja SIN DUDA: la regla fuerte de siempre (`esMismoPago`), una sola tarjeta del correo viva que case con el
 * pago y un solo pago vivo de la cuenta que case con esa tarjeta. Con cualquier duda, o sin tarjeta de Apple Pay viva, no
 * se toca nada. Uno a uno: el pago se marca `cerrado_en` antes de mandar (el cron de Apple Pay ya no la cierra y la ruta
 * contesta `cierre_por_push: false`); si el push no sale, se desmarca y todo sigue como antes. Un token muerto se olvida.
 * NO se marca `confirmado_en`: eso es «un correo lo calló al llegar», y con él el servidor prepararía otro aviso con los
 * datos del correo (la notificación única, YAL-649) además del de la tarjeta del correo, que es el que queda. Nunca lanza.
 */
export async function retirarApplePayRepetida(
  env: Env,
  userId: string,
  pagoId: string,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
): Promise<RetiroApplePay> {
  // Sin la tarjeta del correo encendida no hay filas que mirar; sin la llave, no hay push.
  if (!tarjetaCorreoEncendida(env)) return "apagado";
  try {
    const pagos =
      (
        await conReintentoD1(
          () =>
            env.DB.prepare(
              `SELECT id, amount, currency, merchant, last4, paid_at, utc_offset_min, activity_push_token, estado_vencido,
                      confirmado_en, cerrado_en
                 FROM applepay_pendiente WHERE user_id = ? AND expires_at > ? ORDER BY paid_at DESC LIMIT ?`,
            )
              .bind(userId, now, PAREJA_LIMITE)
              .all<FilaPagoPareja>(),
          { etiqueta: "correo-tarjeta-pareja-pagos" },
        )
      ).results ?? [];
    const pago = pagos.find((p) => p.id === pagoId);
    // La tarjeta de Apple Pay tiene que estar abierta y viva: token guardado, sin cerrar ni confirmar, dentro de sus 5 minutos.
    if (
      !pago ||
      !pago.activity_push_token ||
      pago.cerrado_en !== null ||
      pago.confirmado_en !== null ||
      !(now < Number(pago.paid_at) + LIVEACTIVITY_APPLEPAY_VIDA_MS)
    ) {
      return "sin_tarjeta_applepay";
    }
    const tarjetas =
      (
        await conReintentoD1(
          () =>
            env.DB.prepare(
              `SELECT draft_id, abierta_en, aviso FROM correo_tarjeta
                WHERE user_id = ? AND vence_en > ? AND usada_en IS NULL AND cerrada_en IS NULL AND aviso_en IS NULL
                ORDER BY abierta_en DESC LIMIT ?`,
            )
              .bind(userId, now, PAREJA_LIMITE)
              .all<{ draft_id: string; abierta_en: number; aviso: string | null }>(),
          { etiqueta: "correo-tarjeta-pareja-tarjetas" },
        )
      ).results ?? [];
    const casan = tarjetas
      .map((tarjeta) => ({ tarjeta, mov: movimientoDe(tarjeta.aviso, Number(tarjeta.abierta_en)) }))
      .filter((c): c is { tarjeta: (typeof tarjetas)[number]; mov: MovimientoCorreo } => c.mov !== null && esMismoPago(pagoDe(pago), c.mov));
    if (casan.length === 0) return "sin_pareja";
    // Duda: dos correos vivos que casan con el pago, u otro pago de la cuenta (confirmado o no) que casa con ese correo.
    if (casan.length > 1 || pagos.some((p) => p.id !== pagoId && esMismoPago(pagoDe(p), casan[0].mov))) {
      console.log("[correo-tarjeta] applepay tardio resultado=duda");
      return "duda";
    }
    const reclamo = await conReintentoD1(
      () =>
        env.DB.prepare(
          `UPDATE applepay_pendiente SET cerrado_en = ?1
            WHERE user_id = ?2 AND id = ?3 AND confirmado_en IS NULL AND cerrado_en IS NULL AND activity_push_token IS NOT NULL`,
        )
          .bind(now, userId, pagoId)
          .run(),
      { etiqueta: "correo-tarjeta-pareja-reclamar" },
    );
    // Otro (un correo, el cron) se adelantó entre la lectura y el reclamo: esa tarjeta ya tiene quien la cierre.
    if ((reclamo.meta?.changes ?? 0) === 0) return "ocupado";
    // Con el estado de vencer que mandó la app, como el cierre de los 5 minutos, y retiro en el acto (YAL-760).
    const resultado = await enviarEventoTarjeta(
      env,
      { guardado: pago.activity_push_token, event: "end", estadoJson: pago.estado_vencido, retiroEn: now - RETIRO_EN_EL_ACTO_MS, now },
      send,
    );
    if (resultado === "token_invalido") {
      await conReintentoD1(
        () => env.DB.prepare("UPDATE applepay_pendiente SET activity_push_token = NULL WHERE user_id = ? AND id = ?").bind(userId, pagoId).run(),
        { etiqueta: "correo-tarjeta-pareja-olvidar" },
      );
    } else if (resultado !== "enviado") {
      // No salió: todo como antes. El cron la cierra al vencer y el correo que llegue después la sigue encontrando.
      await conReintentoD1(
        () =>
          env.DB.prepare("UPDATE applepay_pendiente SET cerrado_en = NULL WHERE user_id = ? AND id = ?")
            .bind(userId, pagoId)
            .run(),
        { etiqueta: "correo-tarjeta-pareja-soltar" },
      );
    }
    const { draft_id: draftId, aviso } = casan[0].tarjeta;
    if (retiroHecho(resultado) && aviso !== null) await apuntarAvisoUnico(env, userId, pagoId, draftId, aviso);
    console.log(`[correo-tarjeta] applepay tardio resultado=${resultado}`);
    return resultado;
  } catch (err) {
    fallo("applepay tardio", err);
    return "reintentar";
  }
}
