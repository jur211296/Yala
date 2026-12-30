/**
 * `POST /account/conciliacion` — la conciliación gratis del mes, para la app (YAL-860). Es la misma cuenta que lleva la web
 * (`shared-core/src/logic/conciliacionGratis.ts`): si la gastas en un sitio, el otro lo sabe.
 *
 * Cuerpo: `{zona, gastar?: {cuenta, periodo}}`. Sin `gastar`, solo pregunta. `cuenta` es el id de la cuenta (la principal de una
 * tarjeta) y `periodo` su primer día. La app gasta después de leer algo que comparar: un PDF que no se pudo leer no cuenta.
 *
 * Respuesta 200: `{estado, mes, clave, vuelve}`.
 * - `estado`: `pro` (sin límite), `libre`, `usada` (en `clave`, que puede ser la misma que se quiere repetir) o `sin_conteo` (la
 *   D1 no contestó: la app cuenta en el teléfono).
 * - `mes`: el mes de hoy en `zona`. `vuelve`: el día en que hay otra.
 *
 * Solo la sesión de la cuenta (`requireUser`): no lee ni escribe nada financiero, y el dueño sale del JWT.
 */
import type { Context } from "hono";
import type { Env } from "../env";
import { jsonError } from "../errors";
import { requireUser } from "../sync/account";
import { getAccountEntitlementConReintento, isAccountProActive } from "../db";
import { assertTimeZone, dayInZone, InvalidInputError } from "../../../shared-core/src/logic/dates";
import { claveDeConciliacion, usoDelMes, vuelveLaGratis, type D1Cupo } from "../../../shared-core/src/logic/conciliacionGratis";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DIA_RE = /^\d{4}-\d{2}-\d{2}$/;

/** La clave a gastar; `null` si no viene; `false` si viene mal. */
function claveQueGasta(v: unknown): string | null | false {
  if (v === undefined || v === null) return null;
  const { cuenta, periodo } = v as { cuenta?: unknown; periodo?: unknown };
  if (typeof cuenta !== "string" || !UUID_RE.test(cuenta) || typeof periodo !== "string" || !DIA_RE.test(periodo)) return false;
  return claveDeConciliacion(cuenta, periodo);
}

export async function handleConciliacionGratis(c: Context<{ Bindings: Env }>): Promise<Response> {
  const auth = await requireUser(c);
  if (auth instanceof Response) return auth;
  const body = (await c.req.json().catch(() => null)) as { zona?: unknown; gastar?: unknown } | null;
  const gastar = claveQueGasta(body?.gastar);
  if (!body || typeof body.zona !== "string" || gastar === false) return jsonError("yala_bad_request", "Cuerpo inválido.", 400);
  const ahora = new Date();
  let hoy;
  try {
    hoy = dayInZone(ahora, assertTimeZone(body.zona.slice(0, 64)));
  } catch (err) {
    if (err instanceof InvalidInputError) return jsonError("yala_bad_request", "Zona horaria inválida.", 400);
    throw err;
  }
  const base = { mes: hoy.slice(0, 7), vuelve: vuelveLaGratis(hoy) };
  try {
    if (isAccountProActive(await getAccountEntitlementConReintento(c.env, auth.sub))) return c.json({ estado: "pro", clave: null, ...base });
    const uso = await usoDelMes(c.env.DB as unknown as D1Cupo, auth.sub, hoy, gastar, ahora.getTime());
    return c.json({ estado: uso ? "usada" : "libre", clave: uso?.used_key ?? null, ...base });
  } catch (err) {
    console.log(JSON.stringify({ evt: "conciliacion_gratis", error: String(err).slice(0, 120) }));
    return c.json({ estado: "sin_conteo", clave: null, ...base });
  }
}
