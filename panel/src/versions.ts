/**
 * Qué versión de la app cuenta como PRODUCCIÓN (card «Panel de telemetría: sin staging…», 16-dic-2026).
 *
 * Medido ese día: el gateway de staging escribe en sus propios datasets (`*_staging`) y el panel no los lee, así que
 * staging ya no entraba. Lo que sí entraba eran pruebas contra producción: builds de Debug del scheme Yala y de
 * TestFlight con una versión aún sin publicar (`2.4`) y envíos a mano (`lote4-prueba`). Cuentan como pruebas:
 *   - todo `app` que no es un número de versión (`2`, `2.3`, `2.3.1`);
 *   - toda versión MAYOR que la publicada en la App Store, si se sabe cuál es.
 * El `app` vacío (versiones de 2.0 que no lo mandaban) cuenta como producción.
 */

/** Bundle de producción (`com.jurgenschmidt.yala`): el de Yala Dev es otro y ni siquiera habla con este gateway. */
export const APP_STORE_LOOKUP = "https://itunes.apple.com/lookup?bundleId=com.jurgenschmidt.yala&country=pe";

const VERSION = /^\d+(\.\d+){0,2}$/;

export function isVersionNumber(app: string): boolean {
  return VERSION.test(app);
}

/** <0, 0, >0 como `a` sea menor, igual o mayor que `b`. Los componentes que faltan valen 0 (`2.3` = `2.3.0`). */
export function compareVersions(a: string, b: string): number {
  const pa = a.split(".").map(Number);
  const pb = b.split(".").map(Number);
  for (let i = 0; i < 3; i++) {
    const d = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (d !== 0) return d;
  }
  return 0;
}

/** `published = null`: no se sabe la publicada (la App Store no contestó); solo se deja fuera lo que no es versión. */
export function isTestVersion(app: string, published: string | null): boolean {
  if (app === "") return false;
  if (!isVersionNumber(app)) return true;
  return published !== null && compareVersions(app, published) > 0;
}

/** La versión publicada hoy en la App Store, o `null` si no contesta o no la trae. Nunca lanza. */
export async function fetchPublishedVersion(fetcher: typeof fetch = fetch): Promise<string | null> {
  try {
    const res = await fetcher(APP_STORE_LOOKUP);
    if (!res.ok) return null;
    const body = (await res.json()) as { results?: { version?: unknown }[] };
    const v = body.results?.[0]?.version;
    return typeof v === "string" && isVersionNumber(v) ? v : null;
  } catch {
    return null;
  }
}
