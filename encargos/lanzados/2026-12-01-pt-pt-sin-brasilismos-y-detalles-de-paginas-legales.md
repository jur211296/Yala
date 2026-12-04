# Quitar las palabras de Brasil que quedan en el portugués de Portugal de la app y pulir la flecha y la meta descripción de las páginas legales por idioma
---
toca: Yala/Resources/pt-PT.lproj/Localizable.strings,Yala/Resources/pt-PT.lproj/InfoPlist.strings,YalaTests/PtPtSinBrasilismos/,Web/src/pages/,Web/src/components/PrivacyPage.astro,Web/src/components/TermsPage.astro,Web/src/layouts/Layout.astro,Web/src/i18n/translations.ts,marketing/app-store/2-3/,tickets/backlog/2026-12-01-pt-pt-sin-brasilismos-y-detalles-de-paginas-legales.md,tickets/done/2026-12-01-pt-pt-sin-brasilismos-y-detalles-de-paginas-legales.md
esfuerzo: high
cierre: cierra-sola
depende: marketing/paginas-legales-nl-pl-ja-zh-y-enlaces-del-pie
---

Pedido de Jürgen (1-dic, 7:29, autorizado en el chat de Lola) y encargo armado con ella. Marketing, en la Max. Arranca cuando cierren el encargo del vídeo y pt-PT y el de las páginas legales nuevas (que ya habrá corregido «registo/registro» y «Táxis & apps de transporte»): rebasa sobre ellos antes de empezar.

## Qué se pide
1. **pt-PT de la app, brasileñismos.** Barre `Yala/Resources/pt-PT.lproj/Localizable.strings` (y `InfoPlist.strings` si aplica) y deja el portugués de Portugal: por ejemplo «Roupas & calçados» (`subcategory.clothing`), «Manutenção & reparos» (`subcategory.maintenance`) y «Shows & eventos» (`subcategory.shows`) tienen palabras de Brasil, y hay más en las demás subcategorías. Compara cada subcategoría y el resto de cadenas visibles contra `pt-BR.lproj` para encontrar las que son idénticas o brasileñas (vocabulario como «ônibus», «celular», «time», «geladeira», gerundio brasileño, «você» vs. forma de Portugal) y corrígelas con la forma europea natural. No cambies claves, no toques otros idiomas, conserva `%@`, `%d` y las pluralizaciones. Una prueba pequeña en `YalaTests/PtPtSinBrasilismos/` que falle si reaparecen las palabras corregidas. Comprueba que ninguna prueba ni captura depende del texto viejo. PR contra `2.3` con auto-merge; entra en la próxima build de la 2.3 si el merge ocurre antes de producción, y el cierre dice si entró en la 2.3 o queda para una versión posterior.
2. **Páginas legales, detalles.** (a) La flecha doble de «volver al inicio»: revisa `PrivacyPage`/`TermsPage` y su estilo y deja una sola flecha correcta en todos los idiomas (incluidos los cuatro nuevos); (b) la meta descripción: hoy sale en español en todas; que cada idioma tenga la suya (`description` en `Layout.astro` y las traducciones) con el texto del idioma, ≤160 caracteres. Haz esto sobre la rama `1.0` (producción sigue `1.0`), PR contra `1.0` con auto-merge, y verifica en producción (`curl`) la meta descripción de al menos es, en, de, fr, it, pt, nl, pl, ja y zh-Hans. No traigas nada de `2.3` a `1.0`.
3. Informe de cierre como artifact visual de Claude: tabla antes/después de las cadenas pt-PT y de las meta descripciones y captura de la flecha antes y después. Crea o enlaza la card de todo ticket nuevo.

## Qué NO hay que tocar
- Nada fuera de `toca:`. No subas a App Store Connect: si la ficha pt-PT necesita cambios, déjalos listos en `marketing/app-store/2-3/` y avisa. Sin firma de IA en commits ni PR. No toques `.ckdb`.

## Cómo se sabe que está bien
- pt-PT sin brasileñismos con la lista de cambios, la prueba verde y el PR a `2.3` mergeado; flecha única y meta descripción por idioma verificadas en producción.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Español neutro latinoamericano.
