// La tabla de idiomas, en JS plano: la leen `astro.config.mjs` (redirecciones) y `site.ts` (páginas).
// Interruptor: PUBLIC_WEB_LANGS=2 (por defecto) | 6.
// En el código de la web lo sustituye Vite al compilar (`import.meta.env`); en `astro.config.mjs`, que corre en Node
// antes de Vite, se lee del entorno. Así el Worker, que no tiene `process`, ve el mismo valor que las páginas.
const raw =
  (typeof import.meta !== 'undefined' && import.meta.env && import.meta.env.PUBLIC_WEB_LANGS) ||
  (typeof process !== 'undefined' && process.env && process.env.PUBLIC_WEB_LANGS) ||
  '2';

export const MODE = raw === '6' ? 6 : 2;

/** Idiomas con portada y ayuda. Español vive en la raíz; el resto bajo `/xx/`. */
export const ACTIVE = MODE === 6 ? ['es', 'en', 'de', 'fr', 'it', 'pt'] : ['es', 'en'];

/** Todos los que tuvieron portada alguna vez (rutas ya indexadas) y pt-pt, que solo tiene legales. */
export const EVER = ['es', 'en', 'de', 'fr', 'it', 'pt', 'nl', 'pl', 'ja', 'zh-Hans', 'pt-pt'];

/** A dónde va la portada y la ayuda de un idioma que salió: el más cercano de los que quedan.
 *  OJO con el portugués: lo más cercano sería el español, pero `vercel.json` (y antes el Worker) mandan `/` a `/pt/`
 *  cuando el navegador está en portugués, y `/pt/` → `/` haría un bucle. Mientras esa regla exista, va a inglés.
 *  Cuando se quiten de `vercel.json` las redirecciones por `Accept-Language` de los idiomas que salieron, puede pasar
 *  a `es`. Ninguna redirección de esta tabla puede apuntar a `/`. */
const NEAREST_2 = { pt: 'en', 'pt-pt': 'en', de: 'en', fr: 'en', it: 'en', nl: 'en', pl: 'en', ja: 'en', 'zh-Hans': 'en' };
const NEAREST_6 = { 'pt-pt': 'pt', nl: 'en', pl: 'en', ja: 'en', 'zh-Hans': 'en' };
export const REDIRECT_TO = MODE === 6 ? NEAREST_6 : NEAREST_2;

const home = (l) => (l === 'es' ? '/' : `/${l}/`);
const support = (l) => (l === 'es' ? '/support/' : `/${l}/support/`);

/** Redirecciones permanentes para `astro.config.mjs`. Las legales (privacy, terms) no se tocan. */
export function redirects() {
  const out = {};
  for (const [from, to] of Object.entries(REDIRECT_TO)) {
    out[`/${from}`] = { status: 301, destination: home(to) };
    out[`/${from}/support`] = { status: 301, destination: support(to) };
  }
  // Una sola página de dudas: las dos listas viejas se unieron en Ayuda.
  out['/preguntas-frecuentes'] = { status: 301, destination: '/support/#dudas' };
  out['/en/faq'] = { status: 301, destination: '/en/support/#dudas' };
  return out;
}
