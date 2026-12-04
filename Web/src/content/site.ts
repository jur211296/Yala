// Idiomas de la web, rutas y medios del rediseño de diciembre de 2026.
//
// La web se publica en DOS idiomas (español e inglés) o en SEIS (más alemán, francés, italiano y portugués).
// Lo decide `PUBLIC_WEB_LANGS` al compilar: `2` (por defecto) o `6`. Por qué dos, y qué cuesta pasar a seis:
// docs/web-renovacion-2026-12/idiomas.md.
//
// Los idiomas que salen NO pierden sus páginas legales (privacidad y términos siguen en los once): solo su
// portada y su ayuda redirigen al idioma más cercano. Las redirecciones salen de `REDIRECT_TO` y las declara
// `astro.config.mjs`, que lee `site.config.mjs` (la misma tabla, en JS plano, porque el config no importa TS).
import { MODE, ACTIVE, REDIRECT_TO } from './site.config.mjs';

export type WebLang = 'es' | 'en' | 'de' | 'fr' | 'it' | 'pt';
/** Idiomas con textos y medios propios del rediseño. El resto de los activos lee el inglés. */
export type CopyLang = 'es' | 'en';

export const LANG_MODE = MODE as 2 | 6;
export const ACTIVE_LANGS = ACTIVE as WebLang[];
export const NEAREST = REDIRECT_TO as Record<string, WebLang>;

export const LANG_NAMES: Record<WebLang, string> = {
  es: 'Español',
  en: 'English',
  de: 'Deutsch',
  fr: 'Français',
  it: 'Italiano',
  pt: 'Português',
};

export const isActiveLang = (l: string): l is WebLang => (ACTIVE_LANGS as string[]).includes(l);

/** Textos nuevos: español e inglés. Los otros cuatro idiomas del modo 6 leen el inglés hasta traducirse. */
export const copyLang = (l: string): CopyLang => (l === 'es' ? 'es' : 'en');
/** Capturas y video: una versión por idioma con medios propios. */
export const mediaLang = copyLang;

const prefix = (l: string) => (l === 'es' ? '' : `/${l}`);

export const paths = (l: string) => {
  const p = prefix(l);
  const c = copyLang(l);
  // Funciones y guías solo existen en español e inglés (decisión de Jürgen, 2026-11-04).
  const features = c === 'es' ? '/funciones/' : '/en/features/';
  return {
    home: l === 'es' ? '/' : `${p}/`,
    support: `${p}/support/`,
    privacy: `${p}/privacy/`,
    terms: `${p}/terms/`,
    features,
    feature: (slug: string) => `${features}${slug}/`,
    // Las guías paso a paso solo existen en español por ahora (video y PDF se graban por idioma).
    guides: c === 'es' ? '/guias/' : null,
  };
};

export const APP_STORE_URL = 'https://apps.apple.com/pe/app/yala-finanzas-sin-esfuerzo/id6758253109';

/** La franja de Yala en el navegador. Llega con la 2.4: se ve sin fecha y sin botón. `off` la oculta. */
export const SHOW_YALA_WEB = import.meta.env.PUBLIC_YALA_WEB !== 'off';

/** El preview no se indexa. En producción esta variable no existe. */
export const IS_PREVIEW = import.meta.env.PUBLIC_PREVIEW === '1';

/** Carpeta de los medios del rediseño: `<pieza>-<idioma>-<tema>.<ext>`. */
export const MEDIA = '/media/v4';
export const media = (name: string, lang: string, theme: 'dark' | 'light', ext: string) =>
  `${MEDIA}/${name}-${mediaLang(lang)}-${theme}.${ext}`;
