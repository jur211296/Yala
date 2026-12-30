import type { SessionClaims } from "../attest/session";
import type { Env } from "../env";
import { limitsFor, type Category } from "../policy";
import { accountQuotaBucket } from "../ratelimit";
import { verifyUserToken } from "../sync/userauth";
import type { TaskInfo } from "./tasks";

/** Contra qué cuenta una petición de IA: el cubo (de quién) y la categoría. */
export interface Quota {
  readonly claims: SessionClaims;
  readonly category: Category;
}

/**
 * La prueba gratis (5 notas y 5 fotos, una sola vez) es de la CUENTA, la misma en el iPhone y en la web (decisión de Jürgen del
 * 2026-12-29). La app con cuenta de Yala manda su JWT en `X-Yala-User-Token` y cuenta en `sub:<sub>`, el cubo que ya usa la web.
 * Sin JWT, o si no verifica, cuenta en el de la instalación, como antes: así siguen quienes guardan en su iCloud y las versiones
 * instaladas. Pro y los cupos diarios no se mueven de cubo.
 */
export async function quotaFor(
  env: Env,
  claims: SessionClaims,
  category: Category,
  info: Pick<TaskInfo, "freeQuota">,
  userToken: string | null | undefined,
  verify: typeof verifyUserToken = verifyUserToken,
): Promise<Quota> {
  if (claims.tier !== "free") return { claims, category };
  const own = info.freeQuota ?? category;
  const token = userToken?.trim();
  if (!token || limitsFor("free", own)?.trial === undefined) return { claims, category: own };
  const user = await verify(env, token);
  return { claims: user ? { ...claims, keyId: accountQuotaBucket(user.sub) } : claims, category: own };
}
