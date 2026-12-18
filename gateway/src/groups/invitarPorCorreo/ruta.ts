/**
 * `POST /groups/invite-email` (YAL-40, opción B): Yala manda por correo el enlace de invitación de siempre.
 *
 * Petición: `{ group_id, emails: [..], language }`. Respuesta: `{ sent: [..], failed: [..] }`, con los mismos correos que
 * llegaron. `failed` es solo «el proveedor no lo aceptó».
 *
 * - **Nunca se mira si un correo tiene cuenta de Yala**, ni aquí ni en la base: no hay nada que revelar.
 * - Misma auth que el resto de Grupos (`requireUserAndAttest`) y mismo kill-switch, que va primero.
 * - Los nombres salen de la BASE y no de la petición: un cliente propio no puede mandar un texto suyo con la marca de Yala.
 * - Quién puede invitar lo decide `create_group_invite`; aquí se adelanta la misma pregunta para no gastar cupo.
 * - El tope (20 al día por CUENTA, uno por destinatario) se aplica también en `observe`, y es todo o nada: si no caben
 *   todos, no sale ninguno y la cabecera `X-Yala-Remaining` dice cuántos caben. Lo que no salió se devuelve.
 * - Ningún correo, nombre ni enlace llega a los logs.
 */
import type { Context } from "hono";
import type { Env } from "../../env";
import { jsonError } from "../../errors";
import { limitsFor } from "../../policy";
import { accountQuotaBucket, refundQuota } from "../../ratelimit";
import type { CheckRequest, QuotaTicket, RateLimitResult } from "../../rate_limiter";
import type { SessionClaims } from "../../attest/session";
import { callRpc } from "../../sync/userauth";
import { inviteUrl } from "../../web/groupsWriter";
import { requireEncKey } from "../encKey";
import { groupsChannelKilled } from "../killSwitch";
import { requireUserAndAttest } from "../routes";
import { leerCorreos } from "./correos";
import { enviadorDeInvitaciones } from "./envio";
import { componerCorreo } from "./plantilla";

/** La vigencia del enlace de la app (`GroupBackendInviteService.defaultTTLSeconds`); la plantilla dice «7 días». */
const INVITE_TTL_SECONDS = 7 * 24 * 3600;
const CATEGORIA = "groups_invite_email" as const;

type Fila = Record<string, unknown>;

/** Gasta un envío por correo. Si no caben todos, devuelve lo gastado y dice cuántos cabían. */
async function gastarCupo(
  env: Env,
  claims: SessionClaims,
  cuantos: number,
): Promise<{ tickets: QuotaTicket[] } | { caben: number; motivo: string }> {
  const limites = limitsFor("free", CATEGORIA)!;
  const check: CheckRequest = { category: CATEGORIA, burstPerMin: limites.burstPerMin, daily: limites.daily };
  const stub = env.RATE_LIMITER.get(env.RATE_LIMITER.idFromName(claims.keyId));
  const tickets: QuotaTicket[] = [];
  for (let i = 0; i < cuantos; i++) {
    const res = await stub.fetch("https://ratelimiter/check", { method: "POST", body: JSON.stringify(check) });
    const r = (await res.json()) as RateLimitResult;
    if (r.allowed && r.ticket) {
      tickets.push(r.ticket);
      continue;
    }
    await devolverCupo(env, claims, tickets);
    return { caben: tickets.length, motivo: r.reason ?? "daily" };
  }
  return { tickets };
}

async function devolverCupo(env: Env, claims: SessionClaims, tickets: QuotaTicket[]): Promise<void> {
  for (const t of tickets) await refundQuota(env, claims, CATEGORIA, t);
}

async function leerFilas(env: Env, jwt: string, tabla: string, groupId: string, key: string): Promise<Fila[] | null> {
  const { ok, status, body } = await callRpc(env, jwt, `groups_pull_rows_${tabla}`, {
    p_group_id: groupId,
    p_after_seq: 0,
    p_limit: 1000,
    p_key: key,
  });
  if (!ok || !Array.isArray(body)) {
    console.log(`[invitar-correo] lectura de ${tabla} upstream ${status}`);
    return null;
  }
  return body as Fila[];
}

const sinPermiso = () => jsonError("yala_invite_not_allowed", "No puedes invitar a este grupo.", 403);

export async function handleInvitarPorCorreo(c: Context<{ Bindings: Env }>): Promise<Response> {
  const killed = groupsChannelKilled(c.env);
  if (killed) return killed;

  const auth = await requireUserAndAttest(c);
  if (auth instanceof Response) return auth;

  const enviador = enviadorDeInvitaciones(c.env);
  if (!enviador) return jsonError("yala_feature_off", "Invitar por correo está apagado.", 403);
  // Sin contador no hay tope, y sin tope no se manda nada con la marca de Yala.
  if (!c.env.RATE_LIMITER) return jsonError("yala_unavailable", "Sin contador de envíos.", 503);
  const key = requireEncKey(c.env);
  if (key instanceof Response) return key;

  let body: Fila;
  try {
    const raw = await c.req.json<unknown>();
    body = raw && typeof raw === "object" ? (raw as Fila) : {};
  } catch {
    return jsonError("yala_bad_request", "JSON inválido", 400);
  }
  const groupId = body.group_id;
  if (typeof groupId !== "string" || groupId.length < 8 || groupId.length > 120) {
    return jsonError("yala_bad_request", "falta group_id (8..120)", 400);
  }
  const correos = leerCorreos(body.emails);
  if (!correos) return jsonError("yala_bad_input", "Lista de correos inválida.", 400);

  const [grupos, miembros] = await Promise.all([
    leerFilas(c.env, auth.userJWT, "split_groups", groupId, key),
    leerFilas(c.env, auth.userJWT, "group_members", groupId, key),
  ]);
  if (!grupos || !miembros) return jsonError("yala_unavailable", "No se pudo leer el grupo.", 502);
  const grupo = grupos.find((g) => g.group_id === groupId && g.deleted !== true);
  const yo = miembros.find((m) => m.user_id === auth.sub && m.status === "active" && m.deleted !== true);
  if (!grupo || !yo || grupo.is_archived === true) return sinPermiso();
  if (yo.role !== "admin" && grupo.members_can_invite !== true) return sinPermiso();

  const claims: SessionClaims = { keyId: accountQuotaBucket(auth.sub), tier: "free" };
  const cupo = await gastarCupo(c.env, claims, correos.length);
  if (!("tickets" in cupo)) {
    return jsonError(
      cupo.motivo === "burst" ? "yala_quota_burst" : "yala_quota_daily",
      "Límite de invitaciones por correo alcanzado.",
      429,
      { "X-Yala-Limit": cupo.motivo, "X-Yala-Remaining": String(cupo.caben) },
    );
  }

  const { ok, status, body: token } = await callRpc(c.env, auth.userJWT, "create_group_invite", {
    p_group_id: groupId,
    p_ttl_seconds: INVITE_TTL_SECONDS,
  });
  if (!ok || typeof token !== "string" || token.length === 0) {
    await devolverCupo(c.env, claims, cupo.tickets);
    console.log(`[invitar-correo] create_group_invite upstream ${status}`);
    return status === 400 || status === 403 ? sinPermiso() : jsonError("yala_unavailable", "No se pudo crear el enlace.", 502);
  }

  const correo = componerCorreo({
    idioma: body.language,
    quien: yo.display_name,
    grupo: grupo.name,
    enlace: inviteUrl(groupId, token, grupo, miembros, yo),
  });
  const resultados = await Promise.allSettled(
    // Uno por destinatario: nadie ve a quién más se invitó.
    correos.map((para) => enviador.enviar({ para, asunto: correo.asunto, texto: correo.texto, html: correo.html })),
  );
  const sent: string[] = [];
  const failed: string[] = [];
  resultados.forEach((r, i) => {
    (r.status === "fulfilled" ? sent : failed).push(correos[i]!);
    if (r.status === "rejected") {
      const code = (r.reason as { code?: unknown } | null)?.code;
      console.log(`[invitar-correo] el proveedor no aceptó un correo: ${typeof code === "string" ? code : "sin código"}`);
    }
  });
  await devolverCupo(c.env, claims, cupo.tickets.slice(sent.length));
  if (sent.length === 0) return jsonError("yala_unavailable", "El correo no salió.", 502);
  console.log(`[invitar-correo] enviados=${sent.length} fallidos=${failed.length} idioma=${correo.idioma}`);
  return c.json({ sent, failed });
}
