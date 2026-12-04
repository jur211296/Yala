---
id: 2026-12-01-paginas-legales-nl-pl-ja-zh-y-enlaces-del-pie
status: done
area: "web, marketing, app-store"
created: 2026-12-01
updated: 2026-12-01
card: tablero-paginas-de-privacidad-y-terminos-en-neer-k2t3
source: "encargo de Jürgen del 1-dic-2026, armado con Lola"
---

# Privacidad y términos en neerlandés, polaco, japonés y chino, y el pie de la descripción con el enlace de cada idioma

En yala-app.pe, `/nl/`, `/pl/`, `/ja/` y `/zh-Hans/` privacy y terms daban 404. En App Store Connect, esos cuatro
idiomas apuntaban su política a `/en/privacy`. Y el pie de la descripción de la ficha (términos y privacidad) mandaba
11 de los 13 idiomas a las páginas en español, aunque ya existían `/en/`, `/de/`, `/fr/`, `/it/` y `/pt/`.

## Hecho cuando

Las 8 URLs nuevas responden 200 en producción con el texto traducido, el build pasa, el sitemap las incluye y los
`.txt` del pie corregidos quedan en `~/Claude/marketing/app-store/2-3/faltantes-carga/textos/` (Max).

## Resolución (2026-12-01)

- **Web, sobre `1.0`** (la que publica Vercel): `Web/src/pages/{nl,pl,ja,zh-Hans}/{privacy,terms}.astro`, con
  el mismo patrón que `de`. Las traducciones salen del texto vigente en `1.0` (con Sentry y sin «Conectar Gmail»),
  completas, con los nombres de menú que la app usa en cada idioma.
- Los cuatro idiomas van en `legalOnlyLanguages`, **fuera de `languages`**: dentro, el selector de idioma, el hreflang
  y la detección de `/invite` enlazarían a portadas que no existen. Su «volver al inicio» lleva a `/en/`. Si a uno le
  falta una clave legal (`legalKeys`), el build falla. Las páginas que ya existían salen idénticas byte a byte.
- El test `gateway/test/ai.policy-providers.test.ts` contaba 6 políticas; ahora cuenta 10, y el guardia de
  proveedores de IA vigila también las cuatro nuevas.
- **Pie de la descripción:** es-MX y es-ES siguen en la raíz; en-US y en-GB van a `/en/`, de-DE a `/de/`, fr-FR a
  `/fr/`, it a `/it/`, pt-BR y pt-PT a `/pt/`, y nl-NL, pl, ja y zh-Hans a sus páginas nuevas. `textos/comprobar.py`
  lo vigila. Nada se subió a App Store Connect: lo carga Dan.
- La URL de la política de la ficha para nl-NL, pl, ja y zh-Hans queda propuesta en `marketing/App Store/opcionales-2.3.md`.

## Pendiente

- La política de `2.3` ya cambia el texto (y añade `privacyCommonMerchantsText`): al publicar 2.3 hay que traducir esos
  cambios a los cuatro idiomas y traer estas páginas a `2.3`. Card `tablero-al-publicar-2-3-llevar-a-neerlandes-pola-o15w`.
- El texto traducido no tuvo revisión legal de un hablante nativo.
