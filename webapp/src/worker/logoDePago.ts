/**
 * La foto propia de un pago planificado (PAGO-25). Vive en el bucket privado `scheduled-payment-logos`, en la carpeta de la persona,
 * con el nombre que guarda `custom_logo_ref` (`<uuid>.jpg`): el mismo sitio del que la leen sus iPhone. Con el token de la sesión:
 * la política de Storage solo deja su carpeta (leer, web9_18; subir, web9_23). La página la recorta a 256×256 antes de mandarla.
 */
import type { Fetcher } from "./egress";
import type { Env } from "./env";
import type { EscrituraResult } from "./escrituraPersonal";
import { FOTO_RE } from "./escrituraPlanificacion";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

/** El tope del bucket (g32_01). */
export const FOTO_MAX_BYTES = 102_400;
const BUCKET = "scheduled-payment-logos";
const base = (env: Env) => env.SUPABASE_URL.replace(/\/+$/, "");
const cabeceras = (env: Env, token: string) => ({ apikey: env.SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` });

function deBase64(v: unknown): Uint8Array<ArrayBuffer> | null {
  if (typeof v !== "string" || v.length === 0 || v.length > Math.ceil(FOTO_MAX_BYTES / 3) * 4) return null;
  try {
    const s = atob(v);
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
    // Un JPEG de verdad: empieza y termina con sus marcas.
    return out.length > 4 && out.length <= FOTO_MAX_BYTES && out[0] === 0xff && out[1] === 0xd8 && out[2] === 0xff ? out : null;
  } catch {
    return null;
  }
}

export async function subirFotoA(env: Env, fetcher: Fetcher, token: string, sub: string, ref: string, bytes: Uint8Array<ArrayBuffer>): Promise<EscrituraResult> {
  try {
    const res = await fetcher(`${base(env)}/storage/v1/object/${BUCKET}/${sub.toLowerCase()}/${ref}`, {
      method: "POST",
      headers: { ...cabeceras(env, token), "Content-Type": "image/jpeg", "Cache-Control": "max-age=31536000" },
      body: bytes,
    });
    await res.body?.cancel();
    if (res.ok) return { ok: true, op: "upsert", syncId: null, noop: false } as unknown as EscrituraResult;
    // Sin la política de web9_23, o con un token de antes, Storage contesta 400/401/403: se renueva una vez y, si sigue, está apagada.
    return { ok: false, error: res.status >= 500 ? "upstream" : res.status === 429 ? "rate" : "role" };
  } catch {
    return { ok: false, error: "upstream", detail: "red" };
  }
}

async function subir(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const bytes = deBase64((p.cuerpo as { foto?: unknown } | null)?.foto);
  if (!bytes) return { ok: false, error: "invalid", campo: "foto" };
  if (!p.subirFoto) return { ok: false, error: "disabled" };
  const ref = `${crypto.randomUUID()}.jpg`;
  const r = await p.subirFoto(ref, bytes);
  if (!r.ok) return { ok: false, error: r.error === "role" ? "disabled" : r.error };
  return { ok: true, status: 201, body: { foto: ref } };
}

/** `POST /api/pagos/foto {foto: <JPEG en base64>}` → `{foto: "<uuid>.jpg"}`, que viaja después en `/api/pagos/guardar`. */
export const SUBIR_FOTO: RutaDeEscritura = { maxBytes: 160_000, escribir: subir };

/** `GET /api/pagos/foto?ref=<uuid>.jpg`. Cada foto tiene su nombre y no cambia: el navegador se la queda. */
export async function verFoto(env: Env, fetcher: Fetcher, token: string, sub: string, ref: string | null): Promise<Response> {
  const nada = (status: number) => new Response(null, { status, headers: { "Cache-Control": "no-store" } });
  if (!ref || !FOTO_RE.test(ref)) return nada(400);
  const res = await fetcher(`${base(env)}/storage/v1/object/authenticated/${BUCKET}/${sub.toLowerCase()}/${ref}`, { headers: cabeceras(env, token) }).catch(() => null);
  if (!res?.ok) {
    await res?.body?.cancel();
    return nada(!res || res.status >= 500 ? 503 : 404);
  }
  return new Response(await res.arrayBuffer(), { headers: { "Content-Type": "image/jpeg", "X-Content-Type-Options": "nosniff", "Cache-Control": "private, max-age=31536000, immutable" } });
}
