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
 *  4. **Si el registro de Apple Pay del mismo pago llega después** (`retirarApplePayRepetida`, desde
 *     `POST /mail/applepay-pendiente`): la tarjeta de Apple Pay repetida se retira y esta se queda, con su hora de salida.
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
  type LiveActivitySender,
  type ResultadoEnvio,
} from "../liveactivity";
import { esMismoPago, type MovimientoCorreo, type PagoApplePay } from "../match";
import { isBankMailExpense, sendBankMailNotice, type BankMailNoticeResult } from "../notify";
import type { DraftPayload } from "../store";
import { CORREO_TARJETA_VIDA_MS, pushDeInicio } from "./contrato";
import {
  actividadesDe,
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

/**
 * El registro del pago `pagoId` llega al servidor cuando la tarjeta del correo del mismo pago ya está en pantalla. Si el
 * teléfono abrió además la tarjeta de Apple Pay (su token está guardado), hay dos tarjetas del mismo gasto: se retira la de
 * Apple Pay y se queda la del correo, que ya trae los datos completos y conserva su hora de salida (no se tocan sus 5
 * minutos ni su aviso).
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
              `SELECT id, amount, currency, merchant, last4, paid_at, utc_offset_min, activity_push_token, confirmado_en, cerrado_en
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
      .map((t) => movimientoDe(t.aviso, Number(t.abierta_en)))
      .filter((m): m is MovimientoCorreo => m !== null && esMismoPago(pagoDe(pago), m));
    if (casan.length === 0) return "sin_pareja";
    // Duda: dos correos vivos que casan con el pago, u otro pago de la cuenta (confirmado o no) que casa con ese correo.
    if (casan.length > 1 || pagos.some((p) => p.id !== pagoId && esMismoPago(pagoDe(p), casan[0]))) {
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
    // Sin estado: iOS deja lo último que enseñaba y la retira en el acto.
    const resultado = await enviarEventoTarjeta(
      env,
      { guardado: pago.activity_push_token, event: "end", estadoJson: null, retiroEn: now, now },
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
    console.log(`[correo-tarjeta] applepay tardio resultado=${resultado}`);
    return resultado;
  } catch (err) {
    fallo("applepay tardio", err);
    return "reintentar";
  }
}
