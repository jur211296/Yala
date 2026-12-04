# Web: qué se trae de 2.3 a 1.0 y qué no (2-dic-2026)

Medido con `git diff origin/1.0 origin/2.3 -- Web` el 2-dic-2026 (base `1.0` en `8b768a7af9`, `2.3` en `98bc042e15`):
59 ficheros, +8.170 / −6.700 líneas. La rama `2.3` **no tiene** nl, pl, ja ni zh-Hans (portada, soporte, privacidad y
términos) ni la privacidad y los términos de pt-PT: publicarla tal cual borraría 18 páginas de producción.

Criterio: se trae solo lo que la app 2.3 o su ficha necesitan para salir, y nada que quite páginas o cambie el hosting.

## Se trae

| Qué | Por qué |
|---|---|
| Textos legales nuevos (`translations.ts`, `PrivacyPage.astro`, `TermsPage.astro`) | Es el encargo. No se copian de 2.3 (allí faltan Tu IA, el correo del banco al día y cinco idiomas): se reescriben sobre 1.0 en los 11 idiomas. De 2.3 se toman los dos párrafos que 2.3 ya tenía y 1.0 no: «Comercios en común» y «Yala en el navegador», contrastados con el código. |
| Invitación a una persona en `src/pages/invite.astro` (commit `1fc7a74768` de 2.3) | La app 2.3 genera enlaces `…/invite?…&k=p` para Compartido con personas (`Yala/Services/Groups/InviteLinkService.swift:136-138`). Con la página de 1.0, ese enlace enseña la tarjeta de un grupo con el nombre de la persona como si fuera un grupo. Se añaden además los textos de nl, pl, ja y zh-Hans, que en 2.3 no existían y caían al español. |

## No se trae

| Qué | Por qué no |
|---|---|
| `Web/src/worker.ts`, `Web/wrangler.jsonc`, `Web/public/_headers`, `_redirects`, `.assetsignore`, `Web/.gitignore`, `astro.config.mjs`, `package.json` y `package-lock.json` (commit `1eb8723b7c`) | Son el cambio de hosting a Cloudflare Workers. Producción sigue en Vercel desde `1.0`; el encargo lo prohíbe. |
| Borrado de `src/pages/{nl,pl,ja,zh-Hans}/*` y `src/pages/pt-pt/*` | Quitaría 18 páginas publicadas. |
| `translations.ts` de 2.3 entero | Tiene ~1.734 líneas menos: no trae nl, pl, ja, zh-Hans ni pt-PT. Solo se toman los dos párrafos de arriba. |
| Páginas por función y preguntas frecuentes (`funciones/`, `en/features/`, `preguntas-frecuentes.astro`, `en/faq.astro`, `FaqPage`, `FeaturePage`, `FeaturesIndexPage`, `SeoShell`, `content/seo.ts`, `seoJsonLd.ts`; commit `8b23d9407a`) | Ni la app 2.3 ni la ficha enlazan a ellas (búsqueda de `preguntas-frecuentes`, `/funciones`, `/faq` y `/features` en `Yala/`, `gateway/src/`, `marketing/` y `ficha-app-store/` de 2.3: cero resultados). Exigen el `Layout.astro` de 2.3, que tipa `lang` solo con los seis idiomas y deja fuera nl, pl, ja, zh-Hans y pt-PT del hreflang y del `og:locale`. Son SEO, no legales: entran con la versión, cuando 2.3 y 1.0 se junten. |
| `Layout.astro`, `HomePage.astro` de 2.3 | Mismo motivo: van con las páginas de SEO y pisan el soporte de los cinco idiomas que solo existe en 1.0. |
| `public/llms.txt`, `public/robots.txt` | Van con el SEO; no afectan a la app ni a la ficha. |
| Flecha «←» en `privacyBackHome`/`termsBackHome` de 2.3 | 1.0 ya pinta la flecha como icono (commit `b98b2ea084`, «una sola flecha»): traerla la duplicaría. |
