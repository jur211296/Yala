/**
 * La tarjeta (Live Activity) de un gasto del correo del banco, desde el servidor (2.4, YAL-560; pedido de Jürgen del
 * 17-dic: aprobar rápido desde la pantalla bloqueada y, pasados los minutos, el aviso de siempre).
 *
 *  1. **Abrir** (`abrirTarjetaCorreo`, desde `processIncomingMail`): un push `start` a cada token de push-to-start de la
 *     cuenta. La app puede estar cerrada. Si ninguno sale, devuelve `false` y el aviso de siempre va en el acto.
 *  2. **A los 5 minutos sin usarla** (`cerrarTarjetasCorreoVencidas`, el cron de cada minuto): un `end` a cada tarjeta
 *     cuyo token llegó y el aviso de siempre, con la categoría que deja aprobar al mantenerlo pulsado. Una sola vez.
 *  3. **Si se usó** (`POST /mail/liveactivity/usada`): ni cierre ni aviso.
 *
 * La fila se escribe ANTES del push: iOS despierta a la app y su token puede llegar al instante, y si el Worker muere a
 * mitad, el cron manda el aviso igual. Todo depende de `LIVEACTIVITY_CORREO = "on"` y de la llave de APNs. Apagada, no toca
 * KV ni D1. Nunca se loguea el importe, el comercio ni un token.
 */
import type { Env } from "../../env";
import { sendPush } from "../../push/apns";
import { clasificarRespuesta, enviarEventoTarjeta, LIVEACTIVITY_LOTE, LIVEACTIVITY_REINTENTO_MAX_MS, type LiveActivitySender } from "../liveactivity";
import { isBankMailExpense, sendBankMailNotice, type BankMailNoticeResult } from "../notify";
import type { DraftPayload } from "../store";
import { CORREO_TARJETA_VIDA_MS, pushDeInicio, type TokenInicio } from "./contrato";
import {
  actividadesDe,
  borrarFila,
  crearFila,
  filasVencidas,
  guardarActividad,
  listarTokensInicio,
  olvidarActividad,
  olvidarAviso,
  olvidarTokenInicio,
  reclamar,
  soltar,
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
 * `false` (apagada, ingreso, sin token, no cabe, APNs la rechaza o cualquier error): el aviso va ahora. Nunca lanza.
 */
export async function abrirTarjetaCorreo(
  env: Env,
  userId: string,
  draftId: string,
  payload: DraftPayload,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
): Promise<boolean> {
  if (!tarjetaCorreoEncendida(env) || !isBankMailExpense(payload)) return false;
  try {
    const pushes: { t: TokenInicio; req: NonNullable<ReturnType<typeof pushDeInicio>> }[] = [];
    for (const t of await listarTokensInicio(env, userId)) {
      const req = pushDeInicio(draftId, payload, t, now);
      if (req) pushes.push({ t, req });
    }
    if (pushes.length === 0) return false;
    await crearFila(env, userId, draftId, payload, now, now + CORREO_TARJETA_VIDA_MS);
    let abiertas = 0;
    for (const { t, req } of pushes) {
      const resultado = await send(env, req).then(clasificarRespuesta, () => "reintentar" as const);
      if (resultado === "enviado") abiertas++;
      else if (resultado === "token_invalido") await olvidarTokenInicio(env, userId, t.token).catch((e) => fallo("olvidar token", e));
    }
    console.log(`[correo-tarjeta] abrir enviadas=${abiertas} de=${pushes.length}`);
    if (abiertas > 0) return true;
  } catch (err) {
    fallo("abrir", err);
  }
  // Ninguna salió: la fila sobra, porque el aviso va ahora. Si no se pudiera borrar, el cron lo repetiría a los 5 minutos.
  await borrarFila(env, userId, draftId).catch((e) => fallo("borrar fila", e));
  return false;
}

/** Manda el `end` a cada token y olvida los que ya no hacen falta. `true` si alguno queda por reintentar. */
async function cerrarActividades(
  env: Env,
  userId: string,
  draftId: string,
  guardados: string[],
  now: number,
  send: LiveActivitySender,
): Promise<boolean> {
  let pendiente = false;
  for (const guardado of guardados) {
    // Sin estado: iOS deja lo último que enseñaba y la retira en el acto.
    const resultado = await enviarEventoTarjeta(env, { guardado, event: "end", estadoJson: null, retiroEn: now, now }, send);
    if (resultado === "reintentar") pendiente = true;
    else await olvidarActividad(env, userId, draftId, guardado);
  }
  return pendiente;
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

export type AvisoSender = (env: Env, userId: string, draftId: string, payload: DraftPayload) => Promise<BankMailNoticeResult>;

/**
 * El cron de cada minuto: las vencidas sin usar se retiran y mandan su aviso, cada cosa una sola vez (se reclama antes de
 * mandar). Lo pasajero se suelta y se reintenta al minuto siguiente, hasta 30 min después de vencer. Nunca lanza.
 */
export async function cerrarTarjetasCorreoVencidas(
  env: Env,
  now = Date.now(),
  send: LiveActivitySender = sendPush,
  avisar: AvisoSender = (e, u, d, p) => sendBankMailNotice(e, u, d, p, send),
): Promise<ResumenTarjetasCorreo> {
  const resumen: ResumenTarjetasCorreo = { cerradas: 0, avisos: 0, reintentar: 0, sinPermiso: 0 };
  if (!tarjetaCorreoEncendida(env)) return resumen;
  try {
    for (const fila of await filasVencidas(env, now, LIVEACTIVITY_LOTE)) {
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
          } else {
            const pendiente = await cerrarActividades(env, userId, draftId, actividades, now, send);
            if (pendiente && reintenta) {
              await soltar(env, userId, draftId, "cerrada_en");
              resumen.reintentar++;
            } else if (!pendiente) resumen.cerradas++;
          }
        }
      } catch (err) {
        fallo("cerrar", err);
      }
      try {
        if (fila.aviso_en !== null || fila.aviso === null) continue;
        if (!(await reclamar(env, userId, draftId, "aviso_en", now))) continue;
        const r = await avisar(env, userId, draftId, JSON.parse(fila.aviso) as DraftPayload);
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
 * en despertar), se retira en el acto: si no, quedaría en pantalla junto al aviso. Devuelve si sirvió.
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
  if (estado === "cerrada" && (await cerrarActividades(env, userId, draftId, [guardado], now, send))) {
    await soltar(env, userId, draftId, "cerrada_en");
  }
  return true;
}
