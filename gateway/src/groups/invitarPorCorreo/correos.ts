/** Validación de los correos que llegan. La app valida antes con las mismas reglas (`InvitarPorCorreoLogic`). */

/** Como mucho, los de un día entero en una petición. */
export const MAX_CORREOS_POR_PETICION = 20;

const CORREO = /^[a-z0-9.!#$%&'*+/=?^_`{|}~-]{1,64}@(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/;

export function normalizarCorreo(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const c = raw.trim().toLowerCase();
  if (c.length > 254 || !CORREO.test(c)) return null;
  const local = c.slice(0, c.indexOf("@"));
  if (local.startsWith(".") || local.endsWith(".") || local.includes("..")) return null;
  return c;
}

/** La lista sin repetidos, o `null` si está vacía, pasa del tope o trae alguno inválido. */
export function leerCorreos(raw: unknown): string[] | null {
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > MAX_CORREOS_POR_PETICION) return null;
  const out = new Set<string>();
  for (const r of raw) {
    const c = normalizarCorreo(r);
    if (!c) return null;
    out.add(c);
  }
  return [...out];
}
