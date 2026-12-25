/**
 * El pago de Apple Pay que Yala ya conoce, para que el correo del banco del mismo pago no avise otra vez (2.4,
 * apple-pay-banco-sin-doble-aviso; decisión de Jürgen del 12-dic: el doble aviso se resuelve en el servidor).
 *
 *   POST /mail/applepay-pendiente → la app (el intent de Apple Pay) registra el pago. El `user_id` sale del JWT.
 *                                   Idempotente por `id`.
 *
 * Guard: solo la sesión de la cuenta (`requireUser`: JWT de usuario + límite por cuenta en el cubo
 * `accountQuotaBucket(sub)`, 429 al pasarse bajo `enforce`), decisión 6C de Jürgen del 21-dic-2026 (YAL-644). El intent
 * de Apple Pay corre a menudo con el iPhone bloqueado: Yala no puede leer su llave de App Attest, `enforce` rechazaba el
 * registro y el correo del banco abría otra tarjeta. Si llega el sello de App Attest se acepta igual: no se mira.
 * RIESGO ACEPTADO por Jürgen: alguien con la sesión robada de una cuenta podría registrar pagos falsos para callar los
 * avisos del banco de esa cuenta. No lee nada ni toca otra cuenta.
 *
 * Al llegar el correo del banco, `processIncomingMail` (`email.ts`) deja el borrador en la cola como siempre y después
 * llama a `confirmarPagoApplePay`: si un pago de la cuenta casa con la regla FUERTE (`match.ts`), se marca
 * `confirmado_en` y el aviso del banco no sale. Cualquier error o duda: el aviso sale como hoy. Si la tarjeta de ese pago
 * sigue en sus 5 minutos y tiene token, el correo la completa con sus datos (`actualizarTarjetaApplePay`, YAL-647).
 *
 * El orden contrario —el correo abrió su tarjeta y el registro llega después, con la tarjeta de Apple Pay abierta— lo
 * resuelve la ruta al registrar el token: retira la de Apple Pay repetida y deja la del correo (`retirarApplePayRepetida`,
 * YAL-648). Con duda sobre la pareja no toca ninguna.
 *
 * Mínimo de datos (`migrations/0009_applepay_pendiente.sql`): importe, moneda, comercio recortado, últimos 4, hora y huso.
 * Vive 6 h. Nunca se loguea el importe ni el comercio. Se borra con la cuenta (`borrarPagosApplePay`, desde
 * `deleteMailData`).
 *
 * Las columnas de la pieza 2b (token de la Live Activity, estados JSON, `vence_en`, `cerrado_en`) se aceptan y se guardan
 * tal cual, sin interpretar los estados: las usa el push que actualiza y cierra la tarjeta (`liveactivity.ts`). El token
 * de un build de desarrollo (`activity_push_sandbox: true`) se guarda con el prefijo `sandbox:`. La respuesta dice si el
 * servidor cerrará la tarjeta por push (`cierre_por_push`); si no, la app la da por terminada en el acto. Y si la tarjeta del
 * correo del mismo gasto la retiró, en esta llamada o en una anterior, lo dice con `retirada_por_correo: true` (YAL-661): el
 * aviso del gasto es el del correo y el teléfono no hace sonar el suyo. Ausente es `false`. Solo en la llamada con token: el
 * registro sin él sale antes de que haya tarjeta que retirar, y no retira nada.
 */
import type { Context } from "hono";
import { conReintentoD1 } from "../d1-reintento";
import type { Env } from "../env";
import { jsonError } from "../errors";
import { requireUser } from "../sync/account";
import { cierrePorPushListo, guardarToken } from "./liveactivity";
import { retiradaPorCorreo, retirarApplePayRepetida, retiroHecho } from "./liveactivityCorreo/tarjeta";
import { esMismoPago, normalizedLast4, strongTimeGap, type MovimientoCorreo, type PagoApplePay } from "./match";

type Ctx = Context<{ Bindings: Env }>;

/** La ventana fuerte del emparejador (`InboxMatchLogic.strongTimeWindow`): después, el pago ya no calla nada. */
export const APPLEPAY_PENDIENTE_TTL_MS = 6 * 3600 * 1000;
/** Un reloj del teléfono adelantado no puede dejar un pago vivo más de la cuenta. */
export const APPLEPAY_FUTURE_SKEW_MS = 5 * 60 * 1000;
export const APPLEPAY_MERCHANT_MAX = 40;
/**
 * Dos pagos que casan con un correo a la misma distancia del emparejador se distinguen por la hora de llegada del correo.
 * Si esas dos distancias difieren en menos de esto, el correo no se une con ninguno (YAL-652): el banco tarda de segundos
 * a minutos en avisar, y menos de un minuto de diferencia no dice de cuál de los dos pagos es.
 */
export const APPLEPAY_EMPATE_LLEGADA_MS = 60 * 1000;
const BODY_MAX_BYTES = 16 * 1024;
const ESTADO_MAX_CHARS = 4096;
const ID_RE = /^[A-Za-z0-9:_-]{1,100}$/;
const CURRENCY_RE = /^[A-Z]{3}$/;
const ACTIVITY_TOKEN_RE = /^[0-9a-fA-F]{8,400}$/;

/** El cuerpo ya validado. */
export interface ApplePayPendienteBody {
  id: string;
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  paidAt: number;
  utcOffsetMin: number;
  activityPushToken: string | null;
  estadoConfirmado: string | null;
  estadoVencido: string | null;
  venceEn: number | null;
}

function optionalJson(value: unknown): string | null | undefined {
  if (value === undefined || value === null) return null;
  const text = JSON.stringify(value);
  return text.length <= ESTADO_MAX_CHARS ? text : undefined;
}

/** Valida el cuerpo. `null` = inválido (400). No interpreta los campos de la pieza 2b, solo acota su tamaño. */
export function parseApplePayPendiente(raw: unknown): ApplePayPendienteBody | null {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const r = raw as Record<string, unknown>;
  if (typeof r.id !== "string" || !ID_RE.test(r.id)) return null;
  if (typeof r.amount !== "number" || !Number.isFinite(r.amount) || r.amount === 0 || Math.abs(r.amount) >= 1e9) return null;
  let currency: string | null = null;
  if (r.currency !== undefined && r.currency !== null) {
    if (typeof r.currency !== "string") return null;
    const upper = r.currency.trim().toUpperCase();
    if (!CURRENCY_RE.test(upper)) return null;
    currency = upper;
  }
  let merchant: string | null = null;
  if (r.merchant !== undefined && r.merchant !== null) {
    if (typeof r.merchant !== "string") return null;
    const clean = r.merchant.replace(/\s+/g, " ").trim().slice(0, APPLEPAY_MERCHANT_MAX);
    merchant = clean.length > 0 ? clean : null;
  }
  let last4: string | null = null;
  if (r.last4 !== undefined && r.last4 !== null) {
    if (typeof r.last4 !== "string" || r.last4.length > 40) return null;
    last4 = normalizedLast4(r.last4);
  }
  if (typeof r.paid_at !== "number" || !Number.isFinite(r.paid_at) || r.paid_at <= 0) return null;
  const offset = r.utc_offset_min ?? 0;
  if (typeof offset !== "number" || !Number.isInteger(offset) || Math.abs(offset) > 14 * 60) return null;

  let activityPushToken: string | null = null;
  if (r.activity_push_token !== undefined && r.activity_push_token !== null) {
    if (typeof r.activity_push_token !== "string" || !ACTIVITY_TOKEN_RE.test(r.activity_push_token)) return null;
    if (r.activity_push_sandbox !== undefined && r.activity_push_sandbox !== null && typeof r.activity_push_sandbox !== "boolean") {
      return null;
    }
    activityPushToken = guardarToken(r.activity_push_token, r.activity_push_sandbox === true);
  }
  const estadoConfirmado = optionalJson(r.estado_confirmado);
  const estadoVencido = optionalJson(r.estado_vencido);
  if (estadoConfirmado === undefined || estadoVencido === undefined) return null;
  let venceEn: number | null = null;
  if (r.vence_en !== undefined && r.vence_en !== null) {
    if (typeof r.vence_en !== "number" || !Number.isFinite(r.vence_en) || r.vence_en <= 0) return null;
    venceEn = Math.floor(r.vence_en);
  }
  return {
    id: r.id,
    amount: r.amount,
    currency,
    merchant,
    last4,
    paidAt: Math.floor(r.paid_at),
    utcOffsetMin: offset,
    activityPushToken,
    estadoConfirmado,
    estadoVencido,
    venceEn,
  };
}

function d1<T>(etiqueta: string, fn: () => Promise<T>): Promise<T> {
  return conReintentoD1(fn, { etiqueta: `applepay-${etiqueta}` });
}

/** Borra lo caducado de todas las cuentas (índice por `expires_at`). Lo llaman el registro y la búsqueda. */
async function limpiarCaducados(env: Env, now: number): Promise<void> {
  await d1("expire", () => env.DB.prepare("DELETE FROM applepay_pendiente WHERE expires_at <= ?").bind(now).run());
}

export type RegistroApplePay = "registered" | "expired";

/**
 * Guarda el pago. Idempotente por (`user_id`, `id`): repetirlo no cambia el pago ni lo revive; los campos de la pieza 2b,
 * si llegan, se completan (un registro posterior puede traer el token de la actividad). Un pago de hace más de 6 h no se
 * guarda (`expired`): la app lo deja de reintentar.
 */
export async function registrarPagoApplePay(
  env: Env,
  userId: string,
  body: ApplePayPendienteBody,
  now = Date.now(),
): Promise<RegistroApplePay> {
  const paidAt = Math.min(body.paidAt, now + APPLEPAY_FUTURE_SKEW_MS);
  const expiresAt = paidAt + APPLEPAY_PENDIENTE_TTL_MS;
  await limpiarCaducados(env, now);
  if (expiresAt <= now) return "expired";
  await d1("insert", () =>
    env.DB.prepare(
      `INSERT INTO applepay_pendiente
         (user_id, id, amount, currency, merchant, last4, paid_at, utc_offset_min, created_at, expires_at,
          activity_push_token, estado_confirmado, estado_vencido, vence_en)
       VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14)
       ON CONFLICT (user_id, id) DO UPDATE SET
         activity_push_token = COALESCE(excluded.activity_push_token, applepay_pendiente.activity_push_token),
         estado_confirmado   = COALESCE(excluded.estado_confirmado, applepay_pendiente.estado_confirmado),
         estado_vencido      = COALESCE(excluded.estado_vencido, applepay_pendiente.estado_vencido),
         vence_en            = COALESCE(excluded.vence_en, applepay_pendiente.vence_en)`,
    )
      .bind(
        userId,
        body.id,
        body.amount,
        body.currency,
        body.merchant,
        body.last4,
        paidAt,
        body.utcOffsetMin,
        now,
        expiresAt,
        body.activityPushToken,
        body.estadoConfirmado,
        body.estadoVencido,
        body.venceEn,
      )
      .run(),
  );
  return "registered";
}

interface FilaPago {
  id: string;
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  paid_at: number;
  utc_offset_min: number;
}

/**
 * Busca un pago de Apple Pay de la cuenta, vivo y sin confirmar, que case FUERTE con el movimiento del correo. Si lo hay
 * (el más cercano en el tiempo), lo marca `confirmado_en` —solo si nadie lo marcó antes: uno a uno— y devuelve su id.
 * `null` = no hay, o algo falló (la tabla sin migrar, D1 caída): el aviso sale como hoy. Nunca lanza.
 *
 * Dos pagos iguales, cada uno con su correo (YAL-652): cada correo se queda con el pago sin confirmar más cercano, y un
 * pago ya confirmado no vuelve a unirse (un correo de más no encuentra pareja y sigue su camino). Si los dos mejores
 * candidatos quedan igual de cerca —distancia del emparejador y de llegada a menos de `APPLEPAY_EMPATE_LLEGADA_MS` en las
 * dos—, es duda: el correo no se une con ninguno y se ve en la Bandeja.
 */
export async function confirmarPagoApplePay(
  env: Env,
  userId: string,
  mov: MovimientoCorreo,
  now = Date.now(),
): Promise<string | null> {
  try {
    await limpiarCaducados(env, now);
    const res = await d1("candidates", () =>
      env.DB.prepare(
        `SELECT id, amount, currency, merchant, last4, paid_at, utc_offset_min
           FROM applepay_pendiente
          WHERE user_id = ? AND confirmado_en IS NULL AND expires_at > ?
          ORDER BY paid_at DESC LIMIT 50`,
      )
        .bind(userId, now)
        .all<FilaPago>(),
    );
    const candidatos = (res.results ?? [])
      .map((row) => {
        const pago: PagoApplePay = {
          amount: Number(row.amount),
          currency: row.currency,
          merchant: row.merchant,
          last4: row.last4,
          paidAt: Number(row.paid_at),
          utcOffsetMin: Number(row.utc_offset_min ?? 0),
        };
        if (!esMismoPago(pago, mov)) return null;
        // Entre varios, el más cercano: primero por el criterio del emparejador, luego por la hora de llegada.
        return { id: row.id, gap: strongTimeGap(pago, mov) ?? Infinity, arrival: Math.abs(mov.receivedAt - pago.paidAt) };
      })
      .filter((c): c is { id: string; gap: number; arrival: number } => c !== null)
      .sort((a, b) => a.gap - b.gap || a.arrival - b.arrival);
    // Con duda entre dos pagos, ninguno: el correo sigue su camino normal y se ve en la Bandeja. Sin datos en el log.
    const [primero, segundo] = candidatos;
    // Con fecha en el correo la distancia va por días enteros; sin fecha, es la misma hora de llegada.
    const empate =
      primero !== undefined &&
      segundo !== undefined &&
      segundo.gap - primero.gap < APPLEPAY_EMPATE_LLEGADA_MS &&
      segundo.arrival - primero.arrival < APPLEPAY_EMPATE_LLEGADA_MS;
    if (empate) {
      console.log("[applepay] sin unir motivo=empate");
      return null;
    }
    for (const c of candidatos) {
      const upd = await d1("confirm", () =>
        env.DB.prepare(
          "UPDATE applepay_pendiente SET confirmado_en = ? WHERE user_id = ? AND id = ? AND confirmado_en IS NULL",
        )
          .bind(now, userId, c.id)
          .run(),
      );
      if ((upd.meta?.changes ?? 0) > 0) return c.id;
    }
    return null;
  } catch (err) {
    // Sin datos: solo el tipo de fallo. Con la migración sin aplicar sale «no such table».
    console.log(`[applepay] busqueda fallo: ${String(err).slice(0, 80)}`);
    return null;
  }
}

/** Borrado de cuenta: los pagos de la persona. Nunca lanza (la tabla puede no existir aún). */
export async function borrarPagosApplePay(env: Env, userId: string): Promise<void> {
  try {
    await d1("delete-account", () => env.DB.prepare("DELETE FROM applepay_pendiente WHERE user_id = ?").bind(userId).run());
  } catch (err) {
    console.log(`[applepay] borrado fallo: ${String(err).slice(0, 80)}`);
  }
}

export async function handleApplePayPendiente(c: Ctx): Promise<Response> {
  // Solo la sesión, sin App Attest: ver la cabecera del fichero (decisión 6C, riesgo aceptado).
  const auth = await requireUser(c);
  if (auth instanceof Response) return auth;
  const text = await c.req.text();
  if (text.length > BODY_MAX_BYTES) return jsonError("yala_bad_request", "cuerpo demasiado grande", 413);
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  const body = parseApplePayPendiente(raw);
  if (!body) return jsonError("yala_bad_request", "pago inválido", 400);
  const outcome = await registrarPagoApplePay(c.env, auth.sub, body);
  const respuesta = { registered: outcome === "registered", expired: outcome === "expired" };
  // Solo con un token en el cuerpo (pieza 2b): el registro de la pieza 2a no paga la lectura y su respuesta no cambia. La
  // app lee la clave ausente como `false`.
  if (!body.activityPushToken) return c.json(respuesta);
  let cierrePorPush = false;
  let retirada = false;
  if (outcome === "registered") {
    // El correo del mismo pago llegó antes y su tarjeta sigue en pantalla: la de Apple Pay sobra y se retira (YAL-648). Va
    // antes de `cierrePorPushListo`: si se retiró, el pago queda cerrado y la app no espera otro cierre. Nunca lanza.
    const retiro = await retirarApplePayRepetida(c.env, auth.sub, body.id);
    // `sin_tarjeta_applepay` es también el pago ya cerrado: una rotación del token después de la retirada.
    retirada = retiroHecho(retiro) || (retiro === "sin_tarjeta_applepay" && (await retiradaPorCorreo(c.env, auth.sub, body.id)));
    try {
      cierrePorPush = await cierrePorPushListo(c.env, auth.sub, body.id);
    } catch (err) {
      console.log(`[applepay] cierre por push sin leer: ${String(err).slice(0, 80)}`);
    }
  }
  return c.json({ ...respuesta, cierre_por_push: cierrePorPush, ...(retirada ? { retirada_por_correo: true } : {}) });
}
