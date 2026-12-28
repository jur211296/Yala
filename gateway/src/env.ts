import type { BindingDeCorreo } from "./groups/invitarPorCorreo/envio";

/** Bindings y configuración del Worker. Ver wrangler.toml (vars/bindings) y README (secrets). */
export interface Env {
  // --- Bindings (wrangler.toml) ---
  DB: D1Database;
  KV: KVNamespace;
  RATE_LIMITER: DurableObjectNamespace;
  // Telemetría propia mínima (POST /metrics, 2026-07-17): Workers Analytics Engine. Opcional a
  // propósito: ausente (tests / env sin configurar) → el handler acepta y descarta (no-op logueado).
  METRICS?: AnalyticsEngineDataset;
  // Uso de cada llamada de IA (`src/ai/usage.ts`, 2026-11-04). Opcional por lo mismo: ausente, no se guarda.
  AI_USAGE?: AnalyticsEngineDataset;

  // --- Vars (wrangler.toml [vars]) ---
  ENVIRONMENT: string; // "staging" | "production"
  ENFORCE: string; // "observe" | "enforce"
  APPLE_TEAM_ID: string;
  APPLE_BUNDLE_IDS: string; // CSV de bundle IDs aceptados (rpId)
  ATTEST_ENV: string; // "development" | "production"
  TRUST_ATTESTED_AS_PRO?: string; // SOLO staging: "true" → device atestado = Pro (QA sin suscripción)

  // --- Modo Nube (Supabase) — públicos (no secretos): URL del proyecto + anon/publishable key ---
  SUPABASE_URL: string; // p.ej. https://fostjbbwstyuunmmefuk.supabase.co
  SUPABASE_ANON_KEY: string; // apikey de PostgREST; el JWT del USUARIO va en Authorization (RLS activa)

  // --- Remote-config del cliente (GET /config, DIFERIDOS #34) — percents de rollout 0-100 (§j.1/§j.2).
  // Kill-switch sin release del cliente: flip = editar la var + `wrangler deploy`. Ausente/inválido → 0
  // (fail-closed). staging sirve 100 (QA/dogfooding no pierde superficie); prod arranca en 0.
  CLOUD_MODE_ROLLOUT_PERCENT?: string;
  CLOUD_ONBOARDING_CHOICE_ROLLOUT_PERCENT?: string;
  GROUPS_BACKEND_ROLLOUT_PERCENT?: string;
  // Yala IA en modo nube con herramientas (`chat.explore`, `ai/explore/`). La app lo lee de /config con su cohorte; el
  // gateway solo distingue 0 (apagado: `chat.explore` sale como `chat.answer`) del resto. Ausente/inválido → 0, también
  // en staging. Encenderlo exige antes el texto de consentimiento nuevo (decisión de Jürgen pendiente).
  AI_CLOUD_EXPLORE_ROLLOUT_PERCENT?: string;
  /** Capa de IA liviana de la Bandeja (`inbox.enrich`): "on" la enciende; cualquier otro valor o ausente, apagada. */
  BANDEJA_IA?: string;
  APPLE_WEB_SIGN_IN_ROLLOUT_PERCENT?: string;
  // Forzado de actualización (min-version): build de CFBundleVersion por debajo del cual el cliente
  // muestra la pantalla bloqueante. Ausente/inválido → 0 (desactivado). Flip = editar var + deploy.
  MIN_SUPPORTED_BUILD?: string;

  // --- Correo del banco por reenvío (src/mail/): la dirección es `<local>+<code>@<domain>`. Ausentes → auto / yalainbox.com.
  MAIL_ADDRESS_LOCAL?: string;
  MAIL_ADDRESS_DOMAIN?: string;

  // --- Invitar por correo a un grupo (YAL-40, src/groups/invitarPorCorreo/envio.ts). Ausente → apagado.
  INVITE_EMAIL_MODE?: string; // "simulado" (solo staging) | "cloudflare"; otro valor = apagado
  INVITE_EMAIL_FROM?: string; // remitente; su dominio tiene que estar dado de alta en Email Service
  INVITE_EMAIL?: BindingDeCorreo; // binding [[send_email]]

  // --- APNs (spike G0 Grupos→backend) — ausentes hasta configurar; /v1/debug/push responde 503 ---
  APNS_KEY_ID?: string; // Var (wrangler.toml): Key ID de 10 chars. NO es secreto (viaja en el header kid del JWT).
  APNS_AUTH_KEY?: string; // Secret (wrangler secret put): contenido PEM del AuthKey_<KEYID>.p8.

  /**
   * `"on"`: la tarjeta del correo del banco se abre y se cierra por un canal de difusión de APNs (YAL-761). Solo cuenta con
   * `LIVEACTIVITY_CORREO = "on"` y la migración 0012 aplicada. Otro valor o ausente: con el token de cada teléfono, como antes.
   */
  LIVEACTIVITY_CORREO_CANAL?: string;

  // --- Sign in with Apple (B1, gate §12 — revoke 5.1.1(v)): canje del authorization_code + revoke ---
  // Ausentes → /account/siwa/exchange y /account/siwa/revoke responden 503 yala_siwa_not_configured.
  SIWA_KEY_ID?: string; // Var (wrangler.toml): Key ID de la .p8 de SIWA (PQ53RQ5D3G). NO es secreto (viaja en el kid).
  SIWA_AUTH_KEY?: string; // Secret (wrangler secret put): PEM de la .p8 de SIWA (~/Secrets/yala-siwa/). JAMÁS en el repo.

  // --- Ofertas de Yala Pro (YAL-786, src/ofertasPro/). Sin las tres IAP_*, POST /v1/pro/offer-signature responde 503. ---
  PRO_OFFER_CAMPAIGNS?: string; // Var: lista JSON de campañas que publica /config. Ausente o "[]" → ninguna.
  IAP_KEY_ID?: string; // Var: Key ID de la llave de compras dentro de la app (App Store Connect). NO es secreto.
  IAP_ISSUER_ID?: string; // Var: Issuer ID de la misma página. NO es secreto.
  IAP_AUTH_KEY?: string; // Secret (wrangler secret put): PEM de esa llave (.p8). No vale la de la API de App Store Connect.

  // --- Secrets (wrangler secret put — NUNCA en el repo) ---
  OPENAI_API_KEY: string;
  // Proveedores de IA además de OpenAI (tabla tarea → modelo, src/ai/routes.ts). AUSENTES hoy: ninguna fila
  // de producción los usa. Una fila que los pida sin la clave responde 503 desde su adaptador.
  GEMINI_API_KEY?: string;
  ANTHROPIC_API_KEY?: string;
  XAI_API_KEY?: string;
  EXCHANGE_RATE_API_KEY: string;
  JWT_SIGNING_SECRET: string;
  DEV_SHARED_SECRET: string; // bypass de dev/test; solo honrado en staging
  APP_STORE_API_KEY?: string; // App Store Server API / webhook
  // Grupos→backend G7 (pgcrypto): llave simétrica del cifrado at-rest de columnas † de grupos. Viaja como
  // ARGUMENTO de request a los RPCs de grupos (p_key) — JAMÁS a URL/query. Ausente → 503 tipado en los CUATRO
  // caminos que la inyectan (pull, merkle, push y los RPCs de RPC_NEEDS_ENC_KEY); guard único en groups/encKey.ts.
  // staging y PROD llevan llaves DISTINTAS; la de prod la genera el owner. `.dev.vars` (gitignored) para dev local.
  GROUPS_ENC_KEY?: string;
  // Grupos→backend G8-3 (credencial de máquina `yala_push`): JWT HS256 firmado con el LEGACY secret del
  // proyecto, con claim `role: yala_push` → PostgREST hace SET ROLE yala_push, el ÚNICO rol con EXECUTE sobre
  // get_group_push_tokens / prune_push_token (revocados de authenticated en g8_02). El fan-out lo usa en vez del
  // JWT del autor. exp 10 años; se acuña con gateway/scripts/mint-push-role-jwt.mjs → `wrangler secret put
  // PUSH_ROLE_JWT`. Ausente → el fan-out es no-op silencioso (log 1 vez, junto al de APNs). ⚠️ si el owner
  // revoca el legacy secret (rotación de firmas), el fan-out muere en silencio (401) → re-acuñar. NUNCA a URL.
  PUSH_ROLE_JWT?: string;
  // Avisos de errores en Sentry (proyecto `yala-gateway`, src/sentry.ts). `wrangler secret put SENTRY_DSN` (staging) /
  // `--env production`; `.dev.vars` en local. Ausente → el SDK no arranca. NUNCA en wrangler.toml ni en el repo.
  SENTRY_DSN?: string;
  // Yala web, lote 3: «on» enciende la entrada interna `WebGroupsReader` (src/web/groupsReader.ts). Solo en [vars] de
  // staging; en producción no se declara y la entrada responde «disabled».
  WEB_GROUPS_READER?: string;
  /** Yala web lote 3 (opción A): `"on"` abre la escritura de Grupos (`WebGroupsWriter`). En staging y en producción. */
  WEB_GROUPS_WRITER?: string;
  /** Yala web IA (parte 6): `"on"` abre la entrada interna `WebAIGateway` (src/web/aiGateway.ts). Staging "on", producción "off". */
  WEB_AI_GATEWAY?: string;
  /** Yala web paridad 8/9: `"on"` abre la entrada interna `WebMailSettings` (src/web/mailSettings.ts). Staging y producción. */
  WEB_MAIL_SETTINGS?: string;
}

/** true solo en el entorno no-prod, donde se acepta el bypass de dev/test. */
export function allowsDevBypass(env: Env): boolean {
  return env.ENVIRONMENT !== "production";
}

/** Bundle IDs aceptados para la validación de rpId de App Attest. */
export function acceptedBundleIDs(env: Env): string[] {
  return env.APPLE_BUNDLE_IDS.split(",")
    .map((s) => s.trim())
    .filter((s) => s.length > 0);
}
