/**
 * Eliminar la cuenta desde Yala web (YAL-859): lo mismo que «Eliminar mi cuenta» en el iPhone, con el token `yala_web`.
 *
 * El iPhone hace dos llamadas (sale de los grupos y después borra la cuenta). Aquí es una, `web_delete_account`, que hace las dos
 * en una transacción: o todo o nada. Pasa por el gateway porque la base necesita la llave de los nombres de Grupos, que la web no
 * tiene, y porque lo que vive en Cloudflare (Pro, correo del banco, conector, contador) solo se alcanza desde aquí.
 *
 * Usa la puerta de `WebGroupsWriter`: con ella apagada, la web dice que no está disponible. No se borra una cuenta sin salir bien
 * de sus grupos.
 */
import type { Env } from "../env";
import { cleanUpDeletedAccount } from "../sync/accountCleanup";
import { callRpc } from "../sync/userauth";
import { gate, type WebWriteResult } from "./groupsWriter";

/** El bucket de los logos propios (g32_01). Cada persona tiene su carpeta, `<sub>/`. */
const LOGOS = "scheduled-payment-logos";

type Rpc = Awaited<ReturnType<typeof callRpc>>;

/**
 * Llama a la función y, si la respuesta se perdió (red caída o 5xx), la repite una vez. Repetir es seguro: con la cuenta ya
 * borrada no encuentra nada y contesta igual. Sin esto, un corte después de borrar dejaría sin limpiar lo de Cloudflare.
 */
async function callDelete(env: Env, token: string, key: string): Promise<Rpc> {
  const once = async (): Promise<Rpc> => {
    try {
      return await callRpc(env, token, "web_delete_account", { p_key: key });
    } catch {
      return { ok: false, status: 0, body: null };
    }
  };
  const r = await once();
  return r.ok || (r.status > 0 && r.status < 500) ? r : once();
}

/**
 * Las fotos de los logos, con el token de la persona (las políticas de web9_18 le dejan borrar solo su carpeta). Va después del
 * borrado: Storage mira la firma del token, no si la cuenta sigue. Si falla, la cuenta ya está eliminada y solo se anota.
 */
async function deleteLogos(env: Env, token: string, sub: string): Promise<void> {
  const call = (path: string, method: string, body: unknown) =>
    fetch(`${env.SUPABASE_URL}/storage/v1/object/${path}`, {
      method,
      headers: { Authorization: `Bearer ${token}`, apikey: env.SUPABASE_ANON_KEY ?? "", "Content-Type": "application/json" },
      body: JSON.stringify(body),
    });
  const listed = await call(`list/${LOGOS}`, "POST", { prefix: sub, limit: 1000, offset: 0 });
  if (!listed.ok) throw new Error(`list ${listed.status}`);
  const items = (await listed.json()) as { name?: unknown; id?: unknown }[];
  // Las «carpetas» vienen con `id` nulo: solo cuentan los archivos.
  const names = (Array.isArray(items) ? items : []).filter((i) => typeof i.name === "string" && typeof i.id === "string").map((i) => `${sub}/${String(i.name)}`);
  if (names.length === 0) return;
  const gone = await call(LOGOS, "DELETE", { prefixes: names });
  if (!gone.ok) throw new Error(`delete ${gone.status}`);
}

export async function deleteWebAccount(env: Env, token: string): Promise<WebWriteResult> {
  const g = await gate(env, token);
  if (!("sub" in g)) return g;
  const r = await callDelete(env, token, g.key);
  if (!r.ok) {
    const code = (r.body as { message?: unknown } | null)?.message;
    console.log(`[web-account-delete] web_delete_account upstream ${r.status}`);
    // 404: la base aún no tiene web9_18.
    if (r.status === 404) return { ok: false, error: "disabled" };
    // Un iPhone está llevando o trayendo los datos de esta cuenta.
    if (code === "yala_conflict") return { ok: false, error: "conflict" };
    if (code === "yala_not_authorized") return { ok: false, error: "role" };
    return { ok: false, error: "upstream" };
  }
  try {
    await deleteLogos(env, token, g.sub);
  } catch (e) {
    console.log(`[web-account-delete] logos cleanup falló: ${e instanceof Error ? e.message : "unknown"}`);
  }
  await cleanUpDeletedAccount(env, g.sub);
  return { ok: true, status: "applied" };
}
