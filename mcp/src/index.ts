/**
 * Worker del conector MCP de Yala (staging y producción).
 *
 * Es el SERVIDOR OAUTH de Claude y su recurso protegido, con `@cloudflare/workers-oauth-provider`. Supabase queda
 * aguas arriba: autentica al usuario y le da al Worker —no a Claude— una sesión de solo lectura. Por qué: el ADR
 * «El conector de Claude emite sus propios tokens» (docs/DECISIONS.md).
 *
 *   GET  /.well-known/oauth-authorization-server     → metadatos del servidor OAuth (RFC 8414)          [librería]
 *   GET  /.well-known/oauth-protected-resource/mcp   → metadatos del recurso protegido (RFC 9728)       [librería]
 *   POST /oauth/register                             → registro dinámico (RFC 7591), solo vueltas de Claude [librería]
 *   POST /oauth/token                                → canje, refresh y revocación (RFC 7009)            [librería]
 *                                                      (la revocación cierra antes la sesión de Supabase) [revoke.ts]
 *   GET|POST /authorize, /oauth/consent, GET /oauth/supabase/callback → el permiso y el login      [authorize.ts]
 *   POST /mcp                                        → el servidor MCP (Streamable HTTP, sin estado)       [mcp.ts]
 *   GET  /connections, DELETE /connections/<id>      → la app lista y quita sus IA conectadas    [connections.ts]
 *   (sin ruta) `WebConnections`                      → lo mismo para Yala web, por service binding [webConnections.ts]
 *   GET  /                                           → qué es esto, en una línea
 *
 * Antes de todo eso: si la configuración está mal, 503 a todo (`config.ts`); y los límites de peticiones por IP de
 * `ratelimit.ts` (el de `/mcp`, por usuario, está en `mcp.ts`).
 */
import { WorkerEntrypoint } from "cloudflare:workers";
import { getOAuthApi, OAuthProvider, type OAuthHelpers, type OAuthProviderOptions } from "@cloudflare/workers-oauth-provider";
import type { JWTVerifyGetKey } from "jose";
import { makeUpstreamVerifier, type UpstreamVerifier } from "./auth";
import { handleAuthorizeRoutes, registrationPolicy } from "./authorize";
import { configProblems, misconfiguredResponse } from "./config";
import { handleConnectionsRoute, makeAppVerifier, type AppVerifier } from "./connections";
import { mcpResource, publicOrigin, type Env } from "./env";
import { defaultFetch, type Fetcher } from "./egress";
import { handleMcpRoute } from "./mcp";
import { errorPage } from "./pages";
import { allow, clientIp, ipBucketFor, tooManyRequests } from "./ratelimit";
import { closeUpstreamBeforeRevocation } from "./revoke";
import { GRANT_IDLE_SECONDS, makeTokenExchangeCallback, SCOPE } from "./tokens";
import { listWebConnections, removeWebConnection } from "./webConnections";

export interface AppDeps {
  /** Salida hacia Supabase. Siempre pasa además por la lista cerrada de `egress.ts`. */
  fetcher?: Fetcher;
  /** Claves para verificar los tokens de Supabase sin red (tests). En producción, el JWKS del proyecto. */
  upstreamKeys?: JWTVerifyGetKey;
  now?: () => Date;
}

interface Built {
  provider: OAuthProvider<Env>;
  /** Los helpers de la librería fuera de un handler (la revocación los usa antes de entrar en ella). */
  helpers: OAuthHelpers;
  fetcher: Fetcher;
  /** La sesión normal de la app, para `/connections` (nunca la de una IA). */
  verifyApp: AppVerifier;
  nowSec: () => number;
}

function buildProvider(env: Env, deps: AppDeps): Built {
  const fetcher = deps.fetcher ?? defaultFetch;
  const verify: UpstreamVerifier = makeUpstreamVerifier(env, deps.upstreamKeys);
  const nowSec = () => Math.floor((deps.now ? deps.now() : new Date()).getTime() / 1000);
  const shared = { fetcher, verify, nowSec };

  const options: OAuthProviderOptions<Env> = {
    apiRoute: "/mcp",
    apiHandler: {
      fetch: (request, e, ctx) => handleMcpRoute(request, e as Env, ctx, { fetcher, verify, now: deps.now }),
    },
    defaultHandler: {
      async fetch(request, e) {
        const routed = await handleAuthorizeRoutes(request, e as Env, shared);
        if (routed) return routed;
        const url = new URL(request.url);
        if (url.pathname === "/" && request.method === "GET") {
          const label = (e as Env).ENVIRONMENT === "production" ? "Yala MCP" : `Yala MCP (${(e as Env).ENVIRONMENT})`;
          return new Response(
            `${label}: conector de Yala para tu IA (lee tus datos y deja borradores en la Bandeja). Endpoint MCP en /mcp; se autoriza con OAuth contra este Worker.\n`,
            { headers: { "Content-Type": "text/plain; charset=utf-8" } },
          );
        }
        return new Response("Not found", { status: 404 });
      },
    },
    authorizeEndpoint: "/authorize",
    tokenEndpoint: "/oauth/token",
    clientRegistrationEndpoint: "/oauth/register",
    clientRegistrationCallback: (o) => registrationPolicy(o, env),
    scopesSupported: [SCOPE],
    refreshTokenTTL: GRANT_IDLE_SECONDS,
    refreshTokenIdleTTL: GRANT_IDLE_SECONDS,
    tokenExchangeCallback: makeTokenExchangeCallback(env, shared),
    onError({ code, status, internal }) {
      // La caducidad de la conexión (30 días sin uso o 90 desde autorizar) la impone la librería, que responde
      // `refresh_token_expired` antes de llamar al callback. Se anota como revocación para que quede en la auditoría.
      if (internal.reason === "refresh_token_expired") {
        console.log(JSON.stringify({ evento: "mcp_revocacion", motivo: "caducidad" }));
        return;
      }
      // Ni token ni detalle: solo qué comprobación falló.
      console.warn(JSON.stringify({ evento: "oauth_error", code, status, categoria: internal.category, motivo: internal.reason }));
    },
    resourceMetadata: {
      resource: mcpResource(env),
      authorization_servers: [publicOrigin(env)],
      scopes_supported: [SCOPE],
      bearer_methods_supported: ["header"],
      resource_name: env.ENVIRONMENT === "staging" ? "Yala (staging)" : "Yala",
    },
  };
  return {
    provider: new OAuthProvider<Env>(options),
    helpers: getOAuthApi(options, env),
    fetcher,
    verifyApp: makeAppVerifier(env, deps.upstreamKeys),
    nowSec,
  };
}

export function createApp(deps: AppDeps = {}) {
  // Un proveedor por `env`: sus callbacks cierran sobre esa configuración (URL pública, cliente de Supabase).
  const providers = new WeakMap<Env, Built>();
  // La configuración se comprueba una vez por `env`; el log de lo que falla, también una vez.
  const problemsByEnv = new WeakMap<Env, string[]>();
  const problemsOf = (env: Env): string[] => {
    let problems = problemsByEnv.get(env);
    if (!problems) {
      problems = configProblems(env);
      problemsByEnv.set(env, problems);
      if (problems.length) console.error(JSON.stringify({ evento: "config_invalida", entorno: env.ENVIRONMENT, problemas: problems }));
    }
    return problems;
  };
  const builtOf = (env: Env): Built => {
    let built = providers.get(env);
    if (!built) {
      built = buildProvider(env, deps);
      providers.set(env, built);
    }
    return built;
  };
  return {
    /** Las conexiones para Yala web (`WebConnections`), con el mismo proveedor que atiende las rutas. */
    web(env: Env) {
      if (problemsOf(env).length) return { listar: async () => ({ ok: false, error: "disabled" }) as const, quitar: async () => ({ ok: false, error: "disabled" }) as const };
      const { helpers, nowSec } = builtOf(env);
      const d = { helpers, kv: env.OAUTH_KV, nowSec };
      return {
        listar: (token: unknown) => listWebConnections(env, token, d, deps.upstreamKeys),
        quitar: (token: unknown, id: unknown) => removeWebConnection(env, token, id, d, deps.upstreamKeys),
      };
    },
    async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
      if (problemsOf(env).length) return misconfiguredResponse();

      const bucket = ipBucketFor(new URL(request.url).pathname);
      if (bucket && !(await allow(env, bucket, clientIp(request)))) {
        if (bucket === "RL_BROWSER") {
          const page = errorPage("Demasiados intentos seguidos. Espera un minuto y vuelve a conectar desde tu IA.", 429);
          page.headers.set("Retry-After", "60");
          return page;
        }
        return tooManyRequests();
      }

      const built = builtOf(env);
      // La app lista y quita sus IA conectadas, con su propia sesión. Antes que la librería: no es una ruta OAuth.
      const connections = await handleConnectionsRoute(request, {
        helpers: built.helpers,
        kv: env.OAUTH_KV,
        verifyApp: built.verifyApp,
        nowSec: built.nowSec,
      });
      if (connections) return connections;
      // Desconectar desde Claude: antes de que la librería borre la conexión, se cierra su sesión de Supabase.
      await closeUpstreamBeforeRevocation(request, env, { provider: built.provider, helpers: built.helpers, fetcher: built.fetcher, ctx });
      return built.provider.fetch(request, env, ctx);
    },
  };
}

const app = createApp();
export default app;

/** «Tu IA» en Yala web: listar y quitar las IA conectadas con el token `yala_web`. Ver `webConnections.ts`. Sin ruta pública. */
export class WebConnections extends WorkerEntrypoint<Env> {
  listar(token: string) {
    return app.web(this.env).listar(token);
  }

  quitar(token: string, id: string) {
    return app.web(this.env).quitar(token, id);
  }
}
