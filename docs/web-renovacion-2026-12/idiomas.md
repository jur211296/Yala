# Idiomas de la web: dos o seis (4-dic-2026)

Jürgen: «no necesito todo en todos los idiomas». Hoy la web tiene 11. Esta nota dice qué se recomienda, con qué
datos, qué queda implementado en el preview y cómo se pasa a la otra opción.

## Recomendación: dos idiomas, español e inglés

El preview sale en **español e inglés**. Los otros nueve conservan sus páginas legales (privacidad y términos)
y su portada y su ayuda redirigen. El interruptor para pasar a seis es una variable al compilar.

## Con qué datos

**Lo que se midió en el repo (4-dic):**

| Dato | Dónde |
|---|---|
| La app está en 16 variantes de idioma (10 idiomas base y 6 regionales) | `Yala.xcodeproj/project.pbxproj`, `knownRegions` |
| La web tiene portada y ayuda en 10 idiomas y legales en 11 (pt-PT solo legales) | `Web/src/i18n/translations.ts` |
| Cuatro de esos diez (nl, pl, ja, zh-Hans) entraron el 1-dic-2026: llevan tres días publicados | commits `327168730` y `5015ef1b6` |
| Las páginas por función y las dudas solo existen en español e inglés, por decisión de Jürgen del 4-nov | comentario de cabecera de `Web/src/content/seo.ts` |
| Los textos de la ficha de la App Store de la 2.2 se escribieron en español (México) e inglés (EE. UU.), por decisión de Jürgen del 4-nov | `docs/evidencia/app-store-2-2-lote-2026-11-04/BORRADOR-textos.md` |
| La portada solo manda por idioma del navegador a cinco: en, de, fr, it y pt. Los cuatro nuevos nunca reciben visitas por esa vía | `Web/vercel.json` y `Web/src/worker.ts` |
| El precio en soles solo aparece en español; en los demás, en dólares o euros | claves `pricingProPrice` |

**Lo que no se pudo medir.** En el repo no hay ninguna cifra de descargas, ventas ni visitas por país o por idioma
(se buscó en `docs/`, `marketing/`, `tickets/` y `Web/`). App Store Connect no tiene ningún pedido de informes de
analítica creado para la app, y los informes de ventas piden el número de proveedor, que no está en esta máquina.
**La recomendación no se apoya en ventas reales.** Con el número de proveedor se confirma en cinco minutos
(ventas por país de los últimos tres meses) y, si un mercado de los que salen pesa, se pasa a seis.

**El costo, que sí se puede contar.** El rediseño pide que cada captura y cada video siga el tema y el idioma:

| | Dos idiomas | Seis idiomas |
|---|---|---|
| Versiones de cada medio (idioma × tema) | 4 | 12 |
| Archivos para las 19 piezas del preview | 116, en `Web/public/media/v4/` | 348 |
| Peso de esos medios | 12 MB (con las guías y su fuente, 24 MB: justo dentro de los 25 pedidos) | unos 36 MB solo de medios: no cabe |
| Textos nuevos que mantener | unas 400 cadenas por idioma (portada, ayuda y cinco páginas por función) | lo mismo × 6, con revisión por idioma |
| Regrabar tras un cambio visual de la app | 4 pasadas por pieza | 12 pasadas por pieza |

Con seis idiomas la única forma de caber en el presupuesto es que alemán, francés, italiano y portugués enseñen
la app **en inglés**, que es justo lo que el encargo pide evitar.

## Qué queda implementado

- **Idiomas activos:** español (raíz) e inglés (`/en/`).
- **Redirecciones permanentes (301)** de la portada y la ayuda de los que salen: `/de/`, `/fr/`, `/it/`, `/pt/`,
  `/nl/`, `/pl/`, `/ja/` y `/zh-Hans/` van a `/en/`; lo mismo con `/xx/support`. Se declaran en
  `Web/astro.config.mjs` (tabla en `Web/src/content/site.config.mjs`); el adaptador de Vercel las convierte en
  redirecciones reales y el de Cloudflare las añade a `_redirects`.
- **Legales intactos:** `/de/privacy/`, `/ja/terms/` y el resto siguen en su idioma y en el sitemap.
- **`hreflang`:** la portada y la ayuda solo anuncian español e inglés; las legales, los once.
- **Sitemap:** las rutas que redirigen ya no salen.
- **Las dos listas de dudas se unieron en Ayuda:** `/preguntas-frecuentes/` y `/en/faq/` redirigen a
  `/support/#dudas` y `/en/support/#dudas`.
- **No se borró ningún texto de traducción:** `translations.ts` sigue completo, con los diez idiomas.
- **La app no cambia:** sigue con sus 16.

## El interruptor

```bash
PUBLIC_WEB_LANGS=6 npm run build   # español, inglés, alemán, francés, italiano y portugués
PUBLIC_WEB_LANGS=2 npm run build   # por defecto
```

Con `6`, alemán, francés, italiano y portugués recuperan portada y ayuda con el diseño nuevo, sus precios y sus
legales. **Lo que les falta:** los textos nuevos del rediseño salen en inglés hasta traducirlos (unas 400 cadenas
por idioma) y sus capturas y videos son los de inglés. Holandés, polaco, japonés y chino siguen redirigiendo a
inglés, y pt-PT a portugués.

## Dos cosas que quedan fuera de este encargo

1. **`Web/vercel.json` no se tocó** (no estaba en el alcance). Sigue mandando `/` a `/de/`, `/fr/`, `/it/` y `/pt/`
   según el idioma del navegador. Con dos idiomas eso son dos saltos (`/` → `/de/` → `/en/`) y funciona, pero conviene
   quitar esas cuatro reglas al publicar. **Por esa regla el portugués va a inglés y no a español**, que sería lo
   más cercano: `/` → `/pt/` → `/` haría un bucle. Al quitar las reglas se cambia una línea en `site.config.mjs`.
2. **Llevar los textos nuevos a otro idioma** implica: traducir `home.ts`, `help.ts` y las once páginas por
   función, pasar la revisión de traducciones (`qa/l10n-review`), y regrabar cada medio en ese idioma y en los dos
   temas con los mismos guiones (`docs/web-renovacion-2026-12/video-fuente/captura/`).
