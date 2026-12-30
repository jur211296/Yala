import { Hono } from "hono";
import * as Sentry from "@sentry/cloudflare";
import type { Env } from "./env";
import { handleConfig } from "./config";
import { handleMetrics } from "./metrics";
import { jsonError } from "./errors";
import { handleAssert, handleChallenge, handleDevToken, handleRegister } from "./attest/routes";
import { handleAudioTranscriptions, handleChatCompletions } from "./ai/handler";
import { handleRatesLive, handleRatesTimeframe } from "./proxy/rates";
import { handleAppStoreWebhook } from "./proxy/webhook";
import {
  handleAttestBind,
  handlePrefsPull,
  handlePrefsPush,
  handleSyncMerkle,
  handleSyncPull,
  handleSyncPush,
} from "./sync/routes";
import { handleAccountClaim, handleAccountDelete, handleAccountExists, handleAccountMigration } from "./sync/account";
import { handleEntitlementBind, handleEntitlementGet } from "./sync/entitlement";
import { handleSiwaExchange, handleSiwaRevoke } from "./sync/siwa";
import { handleGroupsMerkle, handleGroupsPull, handleGroupsPush } from "./groups/routes";
import { handleGroupsRpc } from "./groups/rpc";
import { handleInvitarPorCorreo } from "./groups/invitarPorCorreo/ruta";
import { handleDebugPush } from "./push/routes";
import { handleDebugCanales } from "./push/apnsCanales";
import { handleDebugSentry } from "./debugSentry";
import { sentryOptions } from "./sentry";
import { handlePushRegister, handlePushUnregister } from "./push/register";
import { handleMailAddress, handleMailContext, handleMailDrafts, handleMailDraftsAck } from "./mail/routes";
import { handleEmail } from "./mail/email";
import { handleApplePayPendiente } from "./mail/applepay-pendiente";
import { cerrarTarjetasVencidas } from "./mail/liveactivity";
import { handleActividadToken, handleInicioToken, handleTarjetaUsada } from "./mail/liveactivityCorreo/rutas";
import { cerrarTarjetasCorreoVencidas, limpiarCanalesHuerfanos } from "./mail/liveactivityCorreo/tarjeta";
import { handleConciliacionGratis } from "./conciliacion/ruta";
import { handleFirmaDeOferta } from "./ofertasPro/ruta";
import { handleComerciosAportes, handleComerciosLista } from "./comercios-comun/routes";
import { esD1Saturada, RETRY_AFTER_D1_SATURADA_S } from "./d1-reintento";

/**
 * Yala Gateway — entrada del Worker.
 *
 * Superficie OpenAI-compatible (/v1/*) para que el SDK MacPaw apunte aquí cambiando host/basePath.
 * Las API keys reales se inyectan server-side; nunca viajan al cliente. NO se loguean bodies.
 *
 * Estado: scaffold (task #1). Los handlers reales llegan en tasks #2-#5; hoy responden 501
 * con envelope OpenAI-compatible para que el contrato de errores sea testeable end-to-end.
 */
const app = new Hono<{ Bindings: Env }>();

app.get("/healthz", (c) =>
  c.json({ ok: true, environment: c.env.ENVIRONMENT ?? "unknown", enforce: c.env.ENFORCE ?? "observe" }),
);

// --- Remote-config del cliente (DIFERIDOS #34): flags de rollout §j.1/§j.2, pública, sin bindings ---
app.get("/config", handleConfig);

// --- Telemetría propia mínima (2026-07-17, sustituye TelemetryDeck): ping/register/canary → Analytics Engine ---
app.post("/metrics", handleMetrics);

// --- App Attest (task #2) ---
app.post("/v1/attest/challenge", handleChallenge);
app.post("/v1/attest/register", handleRegister);
app.post("/v1/attest/assert", handleAssert);
app.post("/v1/attest/dev", handleDevToken); // bypass dev/test (solo staging + DEV_SHARED_SECRET)

// --- Push (spike G0 Grupos→backend): prueba de APNs desde el Worker — mismo gate que /v1/attest/dev ---
app.post("/v1/debug/push", handleDebugPush);
// --- Canales de difusión de APNs (YAL-760): crea, envía y borra un canal de prueba en sandbox — mismo gate ---
app.post("/v1/debug/canales", handleDebugCanales);
// --- Sentry: error de prueba para comprobar que el aviso llega y sin datos personales — mismo gate ---
app.post("/v1/debug/sentry", handleDebugSentry);

// --- Push APNs (G8-1): registro/desregistro del device token per-user (upsert/delete a push_tokens; RLS per-user) ---
app.post("/push/register", handlePushRegister);
app.post("/push/unregister", handlePushUnregister);

// --- IA: chat + visión + transcripción. La tarea decide proveedor y modelo (src/ai/routes.ts) ---
app.post("/v1/chat/completions", handleChatCompletions);
app.post("/v1/audio/transcriptions", handleAudioTranscriptions);

// --- Tasas de cambio (task #5): exchangerate.host con key server-side + Cache API ---
app.get("/rates/live", handleRatesLive);
app.get("/rates/timeframe", handleRatesTimeframe);

// --- App Store Server Notifications V2 (task #5) ---
app.post("/webhooks/appstore", handleAppStoreWebhook);

// --- Modo Nube (I6): JWT del usuario (Supabase) + App Attest + PATCH por-unidad contra PostgREST ---
app.post("/sync/push", handleSyncPush);
app.get("/sync/pull", handleSyncPull);
app.get("/sync/merkle", handleSyncMerkle); // 501 hasta I8 (codec canon c1)
app.post("/attest/bind", handleAttestBind);
app.post("/prefs/push", handlePrefsPush);
app.get("/prefs/pull", handlePrefsPull);

// --- Cuenta (I7a): gate de identidad §f.1 — corre tras el sign-in, ANTES de todo save() de onboarding ---
app.post("/account/claim", handleAccountClaim); // reserva atómica; estado de 3 valores
app.get("/account/exists", handleAccountExists); // hint de encaminamiento (no la garantía anti-doble-siembra)
app.post("/account/migration", handleAccountMigration); // cutover/complete §g.4 + reverse_* §h + heartbeat I14-pre (guard líder)
app.post("/account/delete", handleAccountDelete); // G5-D1: borrado GDPR del corpus personal (requireUserAndAttest — asimetría documentada)

// --- Entitlement por CUENTA (C-8): el derecho Pro deja de vivir solo en el Apple ID del device.
// El JWS firmado por Apple otorga el derecho; el JWT dice a qué cuenta se vincula (appAccountToken manda).
app.post("/account/entitlement", handleEntitlementBind);
app.get("/account/entitlement", handleEntitlementGet);
app.post("/account/conciliacion", handleConciliacionGratis); // la conciliación gratis del mes, la misma que en la web

// --- SIWA revoke 5.1.1(v) (B1, gate §12): canje del authorization_code EN el sign-in (requireUser — precede
// al bind) + revoke del refresh_token al borrar la cuenta (requireUserAndAttest, molde /account/delete).
// Worker STATELESS: el refresh token de Apple vive en el Keychain del CLIENTE. Sin SIWA_AUTH_KEY → 503.
app.post("/account/siwa/exchange", handleSiwaExchange);
app.post("/account/siwa/revoke", handleSiwaRevoke);

// --- Grupos->backend (G2): canal de sync de grupos (apply_group_delta SECURITY INVOKER; RLS por membership) ---
app.post("/groups/push", handleGroupsPush);
app.get("/groups/pull", handleGroupsPull);
app.get("/groups/merkle", handleGroupsMerkle);

// --- Grupos->backend (G3): RPCs de membresía (allowlist de 9; params filtrados por fn; RLS arbitra) ---
app.post("/groups/rpc/:fn", handleGroupsRpc);
// Invitar por correo (YAL-40): Yala manda el enlace de invitación. Apagado sin `INVITE_EMAIL_MODE` (envio.ts).
app.post("/groups/invite-email", handleInvitarPorCorreo);

// --- Correo del banco por reenvío (2.3): dirección auto+<code>@, cola de movimientos leídos (src/mail/) ---
app.post("/mail/address", handleMailAddress);
app.get("/mail/drafts", handleMailDrafts);
app.post("/mail/drafts/ack", handleMailDraftsAck);
app.post("/mail/context", handleMailContext);
// Apple Pay y banco sin doble aviso (2.4): el intent registra el pago y el correo del mismo pago no avisa otra vez.
app.post("/mail/applepay-pendiente", handleApplePayPendiente);
// La tarjeta (Live Activity) de un gasto del correo del banco (2.4, src/mail/liveactivityCorreo/).
app.post("/mail/liveactivity/inicio-token", handleInicioToken);
app.post("/mail/liveactivity/actividad-token", handleActividadToken);
app.post("/mail/liveactivity/usada", handleTarjetaUsada);

// --- Comercios en común (2.3): aporte semanal anónimo «comercio → tipo» y la lista común (src/comercios-comun/) ---
app.post("/comercios-comun/aportes", handleComerciosAportes);
app.get("/comercios-comun/lista", handleComerciosLista);

// --- Ofertas de Yala Pro (2.4, YAL-786): firma la oferta promocional de una campaña vigente (src/ofertasPro/) ---
app.post("/v1/pro/offer-signature", handleFirmaDeOferta);


app.notFound(() => jsonError("yala_bad_request", "Not found", 404));

// Un throw sin capturar (D1 caída, binding ausente) salía como 500 en TEXTO PLANO: el SDK de
// OpenAI del cliente no lo sabe decodificar, y el webhook de App Store Server Notifications —que
// no controla el shape de lo que recibe— dejaba a Apple reintentando sobre un cuerpo opaco.
// El 5xx se CONSERVA a propósito: es lo que hace que Apple reintente una revocación de reembolso
// que no pudimos escribir. Lo que se arregla es el shape, no el status.
app.onError((err, c) => {
  console.log(`[unhandled] ${c.req.method} ${new URL(c.req.url).pathname}: ${err.message}`);
  // D1 saturada (2026-11-25, YALA-GATEWAY-2/3/4): la cola de Cloudflare no llegó a ejecutar la sentencia. Es
  // pasajero y se puede repetir, así que va como 503 con `Retry-After` y no como el 500 genérico. Sigue siendo 5xx:
  // Apple reintenta igual el webhook. A Sentry va como aviso con una sola huella, para que todas las rutas caigan
  // en un mismo issue en lugar de abrir uno por ruta.
  if (esD1Saturada(err)) {
    Sentry.withScope((scope) => {
      scope.setLevel("warning");
      scope.setFingerprint(["d1-saturada"]);
      Sentry.captureException(err);
    });
    return jsonError("yala_unavailable", "Servicio saturado un instante; reintenta en unos segundos.", 503, {
      "Retry-After": String(RETRY_AFTER_D1_SATURADA_S),
    });
  }
  // Hono atrapa el throw aquí y `withSentry` ya no lo ve: el aviso se manda a mano. Sin DSN es un no-op.
  Sentry.captureException(err);
  return jsonError("yala_unavailable", "Internal error", 500);
});

// `withSentry` instrumenta el `fetch` de la app en el sitio y devuelve la misma app (los tests siguen usando
// `app.request`). Sin `SENTRY_DSN`, `sentryOptions` devuelve `undefined` y el SDK no arranca.
//
// `email`: Email Routing entrega aquí lo que llega a `auto+<code>@yalainbox.com` (src/mail/email.ts). Va colgado de la misma
// instancia para que `withSentry` lo instrumente y los tests sigan usando `app.request`.
//
// `scheduled` (2.4, pieza 2b): el cron de cada minuto de `wrangler.toml` cierra por push las tarjetas de Apple Pay que
// vencieron sin que nadie las tocara (src/mail/liveactivity.ts). Con `LIVEACTIVITY_PUSH` apagado no hace nada. También
// retira las del correo del banco y manda su aviso (src/mail/liveactivityCorreo/tarjeta.ts), con `LIVEACTIVITY_CORREO`. Una
// vez al día, con `LIVEACTIVITY_CORREO_CANAL`, borra los canales de difusión que ya no son de ninguna tarjeta.
const worker = Object.assign(app, {
  email: (message: ForwardableEmailMessage, env: Env, _ctx: ExecutionContext) => handleEmail(message, env),
  scheduled: (controller: ScheduledController, env: Env, ctx: ExecutionContext) => {
    ctx.waitUntil(cerrarTarjetasVencidas(env, controller.scheduledTime));
    ctx.waitUntil(cerrarTarjetasCorreoVencidas(env, controller.scheduledTime));
    ctx.waitUntil(limpiarCanalesHuerfanos(env, controller.scheduledTime));
  },
});
export default Sentry.withSentry((env: Env) => sentryOptions(env), worker);
export { RateLimiter } from "./rate_limiter";
export { ConnectorDrafts } from "./connector/entrypoint";
