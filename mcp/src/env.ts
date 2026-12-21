import type { OAuthHelpers } from "@cloudflare/workers-oauth-provider";
import type { ConnectorDraftsBinding } from "./writeTool";

/** El binding Rate Limiting de Workers (`[[ratelimits]]`), con la forma que documenta Cloudflare. */
export interface RateLimiter {
  limit(options: { key: string }): Promise<{ success: boolean }>;
}

export interface Env {
  /**
   * "staging" o "production" (`config.ts` rechaza cualquier otro). El login con contraseña existe en staging para
   * cualquier cuenta de prueba; en producción, solo para los correos de `REVIEWER_EMAILS`.
   */
  ENVIRONMENT: string;
  /** https://<ref>.supabase.co — sin barra final. */
  SUPABASE_URL: string;
  /** Clave pública (anon). No es un secreto: RLS y el token del usuario son el control. */
  SUPABASE_ANON_KEY: string;
  /** IANA. Se usa cuando Claude no pasa `zona_horaria`. */
  DEFAULT_TIMEZONE: string;
  /**
   * URL pública de este Worker, sin barra final. Es el emisor OAuth que ve Claude, la base del recurso `/mcp` y la
   * vuelta que tiene registrada su cliente en Supabase. Se fija en configuración, no se deduce de la petición.
   */
  PUBLIC_URL: string;
  /** El cliente OAuth (confidencial) de este Worker en el servidor OAuth de Supabase. El id no es secreto. */
  SUPABASE_OAUTH_CLIENT_ID: string;
  /** Su secreto. `wrangler secret`, nunca en `wrangler.toml` ni en el repo. */
  SUPABASE_OAUTH_CLIENT_SECRET: string;
  /**
   * KV de la librería OAuth: clientes de Claude, grants y tokens (solo por hash), y las transacciones de
   * consentimiento. Los tokens de Supabase viven dentro de los `props`, cifrados con una clave que envuelve el
   * propio token de Claude: leer el KV no los revela.
   */
  OAUTH_KV: KVNamespace;
  /**
   * Límites de peticiones (`ratelimit.ts`). Opcionales para los tests y `wrangler dev`; en producción `config.ts` los
   * exige y sin ellos el Worker no atiende.
   */
  RL_BROWSER?: RateLimiter;
  RL_OAUTH?: RateLimiter;
  RL_MCP?: RateLimiter;
  /**
   * Service binding a la clase RPC `ConnectorDrafts` del gateway (`gateway/src/connector/entrypoint.ts`): la puerta a la cola común donde
   * `apuntar_movimiento` deja los borradores de la Bandeja. Sin él, la herramienta de escritura no se ofrece y el
   * conector sigue siendo de solo lectura.
   */
  CONNECTOR_DRAFTS?: ConnectorDraftsBinding;
  /**
   * Vueltas OAuth exactas que se aceptan además de las de Claude y ChatGPT (`authorize.ts`), separadas por comas o
   * espacios. Para la IA que no publica la suya (Grok): el primer intento rechazado la deja en el log
   * (`mcp_autorizacion`, motivo `vuelta_no_permitida`) y se añade aquí. Solo https.
   */
  EXTRA_REDIRECT_URIS?: string;
  /**
   * Correos de las cuentas de revisión de las tiendas (la de plugins de ChatGPT exige una cuenta con correo y
   * contraseña, sin 2FA), separados por comas, espacios o saltos de línea. Solo cuenta en producción: con al menos un
   * correo, la pantalla de inicio enseña «Reviewer sign-in» y `POST /oauth/consent` acepta contraseña SOLO para esos
   * correos (comparación exacta, sin comodines ni dominios). Sin él, o vacío, producción no tiene login con contraseña.
   * Staging no lo mira. Es un secreto: `wrangler secret put REVIEWER_EMAILS --env production`, nunca en
   * `wrangler.toml` ni en el repo. Borrarlo apaga el acceso de revisor.
   */
  REVIEWER_EMAILS?: string;
  /** Lo inyecta la librería en los handlers. */
  OAUTH_PROVIDER?: OAuthHelpers;
}

function trimSlash(url: string): string {
  return url.replace(/\/+$/, "");
}

/** Emisor de los tokens de Supabase Auth. Es el servidor de autorización AGUAS ARRIBA, no el que ve Claude. */
export function authIssuer(env: Env): string {
  return `${trimSlash(env.SUPABASE_URL)}/auth/v1`;
}

/** Origen público del Worker: emisor OAuth para Claude. */
export function publicOrigin(env: Env): string {
  return trimSlash(env.PUBLIC_URL);
}

/** El recurso protegido (RFC 8707/9728): la audiencia de todo token que emite este Worker. */
export function mcpResource(env: Env): string {
  return `${publicOrigin(env)}/mcp`;
}

/** Donde RFC 9728 manda buscar los metadatos del recurso `/mcp`. */
export function resourceMetadataUrl(env: Env): string {
  return `${publicOrigin(env)}/.well-known/oauth-protected-resource/mcp`;
}

/** La única vuelta registrada del cliente del Worker en Supabase. */
export function upstreamCallbackUrl(env: Env): string {
  return `${publicOrigin(env)}/oauth/supabase/callback`;
}
