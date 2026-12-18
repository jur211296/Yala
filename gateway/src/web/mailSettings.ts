/**
 * El correo del banco para Yala web (paridad 8 de 9, YAL-589): la entrada interna `WebMailSettings` (src/worker.ts) llama
 * a esto con el token de la sesión web. No tiene ruta pública: solo se alcanza por el service binding `GATEWAY_WEB_MAIL`
 * del Worker de la web.
 *
 * Qué hace: lo mismo que `POST /mail/address` de la app (`mail/routes.ts`), con la misma tabla y las mismas funciones
 * (`mail/store.ts`, `mail/address.ts`), sin tocar esas rutas:
 * - `estado`: la dirección `auto+<code>@yalainbox.com` si ya existe (no la crea), la última recepción y la confirmación
 *   de reenvío de Gmail (código y enlace, vivos 24 h).
 * - `activar`: lo mismo, creándola si hace falta. Idempotente, como la de la app.
 *
 * Lo que sustituye a App Attest (mismo molde que `groupsWriter.ts` y `aiGateway.ts`):
 * - Solo un token `yala_web` (web3_02) pasa, verificado ANTES de leer su rol. Uno `authenticated` (el de la app) se
 *   saltaría App Attest; uno `yala_mcp_reader` es del conector. Con otro rol se responde `role` y la web renueva una vez.
 * - El `user_id` sale SIEMPRE del token, nunca de lo que mande la web: no hay forma de pedir la dirección de otra cuenta.
 * - Nada de esto gasta: crear la dirección es una fila en D1. No lee correos ni borradores.
 *
 * Interruptor: `WEB_MAIL_SETTINGS = "on"` (wrangler). Apagado, todo responde `disabled` sin tocar nada.
 */
import type { Env } from "../env";
import { formatAddress, mailConfig } from "../mail/address";
import { isConfirmationLink } from "../mail/gmail";
import { getAddressByUser, getOrCreateAddress, GMAIL_CODE_TTL_MS, type MailAddressRow } from "../mail/store";
import { verifyUserToken } from "../sync/userauth";

export const WEB_MAIL_ROLE = "yala_web";

export type WebMailError = "disabled" | "token" | "role" | "upstream";

/** Lo que ve la web. `direccion: null` = la persona todavía no la activó. */
export interface WebMailState {
  direccion: string | null;
  /** Cuándo llegó el último correo a esa dirección (ms), o `null`. */
  ultimaRecepcionMs: number | null;
  /** El código que Gmail mandó para confirmar el reenvío, si llegó hace menos de 24 h. */
  gmailCodigo: { codigo: string; recibidoMs: number } | null;
  /** El enlace de confirmación de Gmail (puede llegar sin código), si llegó hace menos de 24 h. */
  gmailEnlace: { url: string; recibidoMs: number } | null;
}

export type WebMailResult = ({ ok: true } & WebMailState) | { ok: false; error: WebMailError };

function decodeClaims(token: string): Record<string, unknown> | null {
  const part = token.split(".")[1];
  if (!part) return null;
  try {
    const b64 = part.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(part.length / 4) * 4, "=");
    return JSON.parse(atob(b64)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

/** El enlace ya se filtró al guardarlo (`gmail.ts`); se vuelve a mirar por si la fila es de antes de ese filtro. */
function safeGmailLink(url: string | null): string | null {
  return url && isConfirmationLink(url) ? url : null;
}

/** La fila de D1 → lo que ve la web, con la misma regla de 24 h que `addressBody` de la app. */
export function webMailState(row: MailAddressRow | null, env: Env, now = Date.now()): WebMailState {
  if (!row) return { direccion: null, ultimaRecepcionMs: null, gmailCodigo: null, gmailEnlace: null };
  const fresh = row.gmail_code_at !== null && now - row.gmail_code_at < GMAIL_CODE_TTL_MS;
  const link = fresh ? safeGmailLink(row.gmail_link) : null;
  return {
    direccion: formatAddress(row.code, mailConfig(env)),
    ultimaRecepcionMs: row.last_received_at,
    gmailCodigo: fresh && row.gmail_code !== null ? { codigo: row.gmail_code, recibidoMs: row.gmail_code_at as number } : null,
    gmailEnlace: link ? { url: link, recibidoMs: row.gmail_code_at as number } : null,
  };
}

/** Interruptor, firma y rol. Devuelve el id de la persona, o el motivo para no seguir. */
async function open(env: Env, token: unknown): Promise<{ sub: string } | { ok: false; error: WebMailError }> {
  if (env.WEB_MAIL_SETTINGS !== "on") return { ok: false, error: "disabled" };
  if (typeof token !== "string" || !token) return { ok: false, error: "token" };
  // Verificar ANTES de leer el claim: un `role` sin firma no vale nada.
  const user = await verifyUserToken(env, token);
  if (!user) return { ok: false, error: "token" };
  if (decodeClaims(token)?.role !== WEB_MAIL_ROLE) return { ok: false, error: "role" };
  return { sub: user.sub };
}

async function run(env: Env, token: unknown, create: boolean, now: number): Promise<WebMailResult> {
  const opened = await open(env, token);
  if ("ok" in opened) return opened;
  try {
    const row = create ? await getOrCreateAddress(env, opened.sub, now) : await getAddressByUser(env, opened.sub);
    return { ok: true, ...webMailState(row, env, now) };
  } catch (err) {
    console.log(`[web-mail] ${create ? "activar" : "estado"}: ${String(err).slice(0, 120)}`);
    return { ok: false, error: "upstream" };
  }
}

/** La dirección y su estado, sin crearla. */
export function getWebMailState(env: Env, token: unknown, now = Date.now()): Promise<WebMailResult> {
  return run(env, token, false, now);
}

/** La dirección y su estado, creándola si hace falta (como «Activar» en la app). */
export function activateWebMail(env: Env, token: unknown, now = Date.now()): Promise<WebMailResult> {
  return run(env, token, true, now);
}
