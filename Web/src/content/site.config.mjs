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

/** Redirecciones permanentes para `astro.config.mjs`. Las legales (privacy, terms) no se tocan.
 *  Astro las declara sin barra final; `conBarraFinal` (abajo) hace que también casen con ella. */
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

/** Integración de Astro: las direcciones ya indexadas llevan barra final (`/de/`), y tanto Vercel como
 *  Cloudflare casan una redirección al pie de la letra (medido el 4-dic en el preview de Vercel: `/de` redirigía
 *  y `/de/` daba 404). Al terminar el build se amplían las redirecciones que generó el adaptador:
 *  en Vercel, el patrón `^/de$` pasa a `^/de/?$`; en Cloudflare, se añade la línea con barra a `_redirects`. */
export function conBarraFinal() {
  return {
    name: 'yala-redirecciones-con-barra-final',
    hooks: {
      'astro:build:done': async ({ dir }) => {
        const fs = await import('node:fs');
        const origenes = Object.keys(redirects());

        const vercel = new URL('../../.vercel/output/config.json', import.meta.url);
        if (fs.existsSync(vercel)) {
          const config = JSON.parse(fs.readFileSync(vercel, 'utf8'));
          const patrones = new Set(origenes.map((o) => `^${o}$`));
          for (const ruta of config.routes ?? []) {
            if (ruta.status === 301 && patrones.has(ruta.src)) ruta.src = ruta.src.replace(/\$$/, '/?$');
          }
          fs.writeFileSync(vercel, JSON.stringify(config, null, '\t'));
        }

        const cloudflare = new URL('_redirects', dir);
        if (fs.existsSync(cloudflare)) {
          const lineas = fs.readFileSync(cloudflare, 'utf8').split('\n');
          const extra = [];
          for (const linea of lineas) {
            const [desde, hasta, estado] = linea.trim().split(/\s+/);
            if (estado === '301' && origenes.includes(desde)) extra.push(`${desde}/ ${hasta} 301`);
          }
          if (extra.length) fs.writeFileSync(cloudflare, [...lineas, ...extra].join('\n').replace(/\n+$/, '') + '\n');
        }
      },
    },
  };
}
