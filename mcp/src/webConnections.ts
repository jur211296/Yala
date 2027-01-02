/**
 * «Tu IA» en Yala web (YAL-884, BAN-51): la entrada interna `WebConnections` (`index.ts`) lista y quita las IA conectadas con el token
 * de la sesión web, lo mismo que `/connections` hace con el de la app (`connections.ts`). No tiene ruta pública: solo se alcanza por el
 * service binding `MCP_CONNECTIONS` del Worker de la web.
 *
 * Quién pasa: solo un token de rol `yala_web`, con su firma comprobada ANTES de leer el rol. El de una IA lleva `yala_mcp_reader` y se
 * queda fuera, como en `/connections`: una IA conectada no puede ver qué otras hay ni desconectarlas. El usuario sale siempre del token.
 * Con otro rol se responde `role` y la web renueva su token una vez (el de antes de web3_02).
 */
import { jwtVerify, type JWTPayload, type JWTVerifyGetKey } from "jose";
import { isJwksUnavailable, listConnections, remoteJwks, removeConnection, type ConnectionsDeps, type PublicConnection } from "./connections";
import { authIssuer, type Env } from "./env";

export type WebConnectionsError = "disabled" | "token" | "role" | "upstream";
export type WebConnectionsResult<T> = ({ ok: true } & T) | { ok: false; error: WebConnectionsError };

export function checkWebClaims(payload: JWTPayload): { ok: true; sub: string } | { ok: false; error: WebConnectionsError } {
  if (typeof payload.sub !== "string" || !payload.sub || typeof payload.exp !== "number") return { ok: false, error: "token" };
  if (typeof payload["session_id"] !== "string" || !payload["session_id"]) return { ok: false, error: "token" };
  // La sesión de la web es la de un cliente OAuth: sin `client_id` no es la suya, diga lo que diga el rol.
  if (payload["role"] !== "yala_web" || typeof payload["client_id"] !== "string" || !payload["client_id"]) return { ok: false, error: "role" };
  return { ok: true, sub: payload.sub };
}

async function open(env: Env, token: unknown, keys?: JWTVerifyGetKey) {
  if (typeof token !== "string" || !token) return { ok: false, error: "token" } as const;
  let payload: JWTPayload;
  try {
    ({ payload } = await jwtVerify(token, keys ?? remoteJwks(env), { issuer: authIssuer(env), algorithms: ["ES256", "RS256"], requiredClaims: ["sub", "exp"] }));
  } catch (err) {
    return { ok: false, error: isJwksUnavailable(err) ? "upstream" : "token" } as const;
  }
  return checkWebClaims(payload);
}

type Deps = Omit<ConnectionsDeps, "verifyApp">;

async function run<T>(env: Env, token: unknown, keys: JWTVerifyGetKey | undefined, f: (sub: string) => Promise<T>): Promise<WebConnectionsResult<T>> {
  const who = await open(env, token, keys);
  if (!who.ok) return who;
  try {
    return { ok: true, ...(await f(who.sub)) };
  } catch (err) {
    console.warn(JSON.stringify({ evento: "conexiones_web", error: err instanceof Error ? err.name : "desconocido" }));
    return { ok: false, error: "upstream" };
  }
}

export function listWebConnections(env: Env, token: unknown, deps: Deps, keys?: JWTVerifyGetKey): Promise<WebConnectionsResult<{ conexiones: PublicConnection[] }>> {
  return run(env, token, keys, async (sub) => ({ conexiones: await listConnections(deps, sub) }));
}

/** `quitada: false`: ya no estaba. Para la persona es lo mismo. */
export function removeWebConnection(env: Env, token: unknown, id: unknown, deps: Deps, keys?: JWTVerifyGetKey): Promise<WebConnectionsResult<{ quitada: boolean }>> {
  return run(env, token, keys, async (sub) => ({ quitada: typeof id === "string" && (await removeConnection(deps, sub, id, "web_desconecto")) }));
}
