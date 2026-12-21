/**
 * Las tres rutas de la tarjeta del correo del banco (2.4, YAL-560). El `user_id` sale siempre del JWT, así que un
 * `draftId` ajeno no encuentra nada. `usada` lleva `requireUserAndAttest`, como las demás de `/mail/*`: se llama con
 * Yala abierta.
 *
 * `inicio-token` y `actividad-token` llevan solo la sesión de la cuenta (`requireUser`: JWT de usuario + límite por
 * cuenta en el cubo `accountQuotaBucket(sub)`, 429 al pasarse bajo `enforce`), decisión 6C de Jürgen del 21-dic-2026
 * (`actividad-token` en YAL-643, `inicio-token` en YAL-644). El porqué: con el iPhone bloqueado Yala no puede leer su
 * llave de App Attest y `enforce` rechazaba la petición; en producción 0 de 12 tarjetas tenían su permiso de cierre.
 * Si llega el sello de App Attest se acepta igual: no se mira.
 * RIESGO ACEPTADO por Jürgen: alguien con la sesión robada de una cuenta podría cerrar (retirar) las tarjetas de esa
 * cuenta o cambiar con qué teléfono y plantilla se abren. No lee importes ni toca otra cuenta.
 *
 *   POST /mail/liveactivity/inicio-token     → {token, sandbox, plantilla}: con qué abrir la tarjeta en ese teléfono.
 *                                              Responde {ok, encendido}. Se guarda aunque la bandera esté apagada.
 *   POST /mail/liveactivity/actividad-token  → {draftId, token, sandbox}: con qué retirar esa tarjeta. Responde {ok}.
 *   POST /mail/liveactivity/usada            → {draftId, resultado}: se tocó «Guardar» o «Editar». Responde {ok}.
 *
 * En las dos últimas `ok: false` con 200 no es un error que reintentar: no había nada que hacer (la tarjeta no existe, ya
 * se usó, ya salió su aviso o la bandera está apagada).
 */
import type { Context } from "hono";
import type { Env } from "../../env";
import { jsonError } from "../../errors";
import { requireUserAndAttest } from "../../groups/routes";
import { requireUser } from "../../sync/account";
import { guardarToken } from "../liveactivity";
import { parsePlantilla } from "./contrato";
import { guardarTokenInicio, marcarUsada } from "./guardado";
import { registrarActividad, tarjetaCorreoEncendida } from "./tarjeta";

type Ctx = Context<{ Bindings: Env }>;

const BODY_MAX_CHARS = 16 * 1024;
const TOKEN_RE = /^[0-9a-fA-F]{8,400}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

async function cuerpo(c: Ctx): Promise<Record<string, unknown> | Response> {
  const text = await c.req.text();
  if (text.length > BODY_MAX_CHARS) return jsonError("yala_bad_request", "cuerpo demasiado grande", 413);
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return jsonError("yala_bad_request", "cuerpo inválido", 400);
  return raw as Record<string, unknown>;
}

function esToken(r: Record<string, unknown>): r is Record<string, unknown> & { token: string; sandbox: boolean } {
  return typeof r.token === "string" && TOKEN_RE.test(r.token) && typeof r.sandbox === "boolean";
}

/** Los ids salen en minúsculas de `crypto.randomUUID`; la app puede mandarlos en mayúsculas (`UUID.uuidString`). */
function idDeBorrador(r: Record<string, unknown>): string | null {
  return typeof r.draftId === "string" && UUID_RE.test(r.draftId) ? r.draftId.toLowerCase() : null;
}

export async function handleInicioToken(c: Ctx): Promise<Response> {
  // Solo la sesión, sin App Attest: ver la cabecera del fichero (decisión 6C, riesgo aceptado).
  const auth = await requireUser(c);
  if (auth instanceof Response) return auth;
  const r = await cuerpo(c);
  if (r instanceof Response) return r;
  if (!esToken(r)) return jsonError("yala_bad_request", "token inválido", 400);
  const plantilla = parsePlantilla(r.plantilla);
  if (!plantilla) return jsonError("yala_bad_request", "plantilla inválida", 400);
  await guardarTokenInicio(c.env, auth.sub, r.token, r.sandbox, plantilla);
  return c.json({ ok: true, encendido: tarjetaCorreoEncendida(c.env) });
}

export async function handleActividadToken(c: Ctx): Promise<Response> {
  // Solo la sesión, sin App Attest: ver la cabecera del fichero (decisión 6C, riesgo aceptado).
  const auth = await requireUser(c);
  if (auth instanceof Response) return auth;
  const r = await cuerpo(c);
  if (r instanceof Response) return r;
  const draftId = idDeBorrador(r);
  if (!draftId || !esToken(r)) return jsonError("yala_bad_request", "actividad inválida", 400);
  if (!tarjetaCorreoEncendida(c.env)) return c.json({ ok: false });
  return c.json({ ok: await registrarActividad(c.env, auth.sub, draftId, guardarToken(r.token, r.sandbox)) });
}

export async function handleTarjetaUsada(c: Ctx): Promise<Response> {
  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;
  const r = await cuerpo(c);
  if (r instanceof Response) return r;
  const draftId = idDeBorrador(r);
  if (!draftId || (r.resultado !== "guardado" && r.resultado !== "editado")) {
    return jsonError("yala_bad_request", "uso inválido", 400);
  }
  if (!tarjetaCorreoEncendida(c.env)) return c.json({ ok: false });
  return c.json({ ok: await marcarUsada(c.env, auth.sub, draftId, r.resultado, Date.now()) });
}
