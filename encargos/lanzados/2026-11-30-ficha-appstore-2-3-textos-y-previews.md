marketing
# Dejar completos los textos y las vistas previas de la ficha 2.3 de Yala en App Store Connect
---
toca: marketing/app-store/2-3/,marketing/App Store/review-notes-2.3.md
esfuerzo: high
cierre: cierra-sola
---
## Contexto
Jürgen pidió el 30-nov (19:43 Lima, por Lola) dejar la ficha de la 2.3 completa en App Store Connect; solo falta la build definitiva. Lola (Community Manager de Yala) preparó los textos en `~/Claude/marketing/app-store/2-3/faltantes-carga/` (en la Max; `textos/<locale>/descripcion.txt` y `novedades.txt` para es-ES, en-US, en-GB, pt-BR, pt-PT, fr-FR, de-DE, it, nl-NL, pl, ja y zh-Hans; `es-MX/` con los textos ya cargados; `textos/SUBTITULO-Y-PALABRAS-CLAVE.md`, `textos/VALIDACION.md`, `PARA-DAN.md`). Las capturas y vistas previas están en `~/Claude/marketing/app-store/2-3/screenshots/` (`PASO-0.md`, `OTROS-IDIOMAS.md`, `conducir.sh`, `extra.sh`, `tira.py`, `final/`). Nada de esto se carga en esta sesión: Dan sube a App Store Connect cuando termine. Esta sesión bloquea a Dan, por eso va primera.
Los textos que escribas son de cara al público: español neutro latinoamericano en es-MX y los demás idiomas con su variante propia; nunca español de España en es-MX.

## Qué se pide (en este orden)
1. **Novedades de los 13 idiomas.** Corregir la ruta a «Ajustes › Tu cuenta › Tu IA» usando los nombres reales de cada pantalla de la app en cada idioma (sácalos de los strings localizados de Yala en la rama 2.3, no los inventes), y avisar con claridad que ese paso pide los datos en la nube de Yala. Revisar lo mismo en la descripción y en el texto promocional de cada idioma.
2. **Descripción es-MX (ya cargada en ASC).** Decir «Pagos planificados» (no «programados») y alinear los demás idiomas con el nombre que la app usa en cada uno.
3. **Subtítulo y palabras clave: opción B** («Anota y divide gastos con IA») en los 13 idiomas, siguiendo `textos/SUBTITULO-Y-PALABRAS-CLAVE.md` y `subtitulo-palabras-clave.json`. Respetar los límites de ASC (30 caracteres de subtítulo, 100 de palabras clave) y dejarlos validados.
4. **Notas del revisor** (`review-notes-2.3.md`, en el repo de marketing de Yala): quitar la frase que dice que hay grabación del conector; nadie la grabó.
5. **Vistas previas 2.3 en en-GB, pt-BR y pt-PT.** Rehacerlas con el molde de `screenshots/` (`conducir.sh`, `extra.sh`, `tira.py`, ver `OTROS-IDIOMAS.md`). Antes de arrancar, pide la lista completa del entregable a Lola solo si algo no está claro en esos archivos; si está claro, sigue. Lo primordial es la calidad: puedes hacer builds, tests o simuladores nuevos si hace falta. Dividir una boleta va solo en las vistas previas en español (decisión de Jürgen del 30-nov).
6. Actualizar `VALIDACION.md` con los conteos de caracteres finales y dejar `PARA-DAN.md` al día con lo que cambió.
7. **Lámina «Sin repetidos» en en, pt-BR y pt-PT.** Hoy solo existe en español. Renderízala en esos tres idiomas con el mismo molde de `screenshots/`: la página «Conecta tu IA» la necesita en la posición 2 en los 11 idiomas. Revisa que quede en esa posición en cada idioma.
8. **Tres páginas de producto viejas** (Grupos · cuentas claras, Voz · anota hablando y Yala IA · escríbele): actualizarlas con capturas y texto de la 2.3 en sus idiomas. La prueba A/B no se toca. Lo encontró Dan al cargar la Fase 1 en App Store Connect; entrega todo en `~/Claude/marketing/app-store/2-3/`.

## Qué NO hay que tocar
- No subas nada a App Store Connect ni envíes a revisión.
- No toques el código de la app Yala (`Yala/`, `gateway/`) ni la web. La política de privacidad, términos y páginas legales son otra tarea.
- No toques `~/Yala` fuera de `marketing/`, ni los archivos `.ckdb` de CloudKit sin commitear.
- Una sola sesión de Yala o marketing por máquina: esta corre en la Max.

## Cómo se sabe que está bien
- Los 13 idiomas tienen novedades, descripción, texto promocional, subtítulo y palabras clave coherentes entre sí, dentro de los límites de ASC y sin «programados» ni la ruta vieja.
- Las notas del revisor ya no mencionan la grabación del conector.
- Existen las vistas previas 2.3 de en-GB, pt-BR y pt-PT con las 10 láminas, PNG sin alfa y con las medidas que lista `PARA-DAN.md`.
- La lámina «Sin repetidos» existe en en, pt-BR y pt-PT y «Conecta tu IA» la lleva en la posición 2 en los 11 idiomas; las tres páginas de producto viejas quedaron con capturas y texto de la 2.3 en sus idiomas, sin tocar la prueba A/B.
- El entregable es un artifact visual (comparación por idioma de antes y después, con las vistas previas), no un documento de texto. Usa el simulador de la Max con un segundo simulador si hace falta, o el iPhone 14 conectado por DeviceMCP (en la Max el tope es 2 simuladores).
- Al cerrar, avisa en el cierre que Lola y Dan pueden seguir. Esta sesión cierra sola con /cerrar-total; el digest va a #yala.

## Paso 0 — decisiones (resueltas en autónomo, modo nocturno)

1. **«Vistas previas» = vídeos de vista previa**, no capturas. Lo dice el artifact que Jürgen aprobó («Vídeos en-GB, pt-BR y pt-PT: ¿se rehacen con la 2.3?»). Las capturas 2.3 de en, pt-BR y pt-PT ya existían. El criterio «10 láminas PNG» se lee como las capturas, que siguen válidas.
2. **Ruta a Tu IA:** «Ajustes › Tu cuenta › Tu IA» con los nombres de `profile.title`, `settings.accountSubsectionTitle` y `conectaTuIA.title` de `origin/2.3`, más una frase corta que dice que necesita los datos en la nube de Yala. Va en novedades y también en la viñeta «Conecta tu IA» de la descripción. El promocional no nombra ruta: no cambia.
3. **es-MX también cambia** (novedades y descripción) aunque ya estaba cargado: Dan lo vuelve a cargar.
4. **Opción B** tal como estaba propuesta; solo se valida y se fija en un JSON aparte.
5. **Vídeos:** misma receta y guion que el de inglés 2.3 (conecta, foto, voz, persona); los cortes se alinean con los del inglés por las marcas de cada toma, para que duren lo mismo. Los borradores de ejemplo se renombran en cada idioma.
6. **«Sin repetidos»:** lámina 12 del molde en en, pt-BR y pt-PT (iPhone 6,9", 6,5" e iPad), con los borradores renombrados; se ajusta la composición donde el titular baja a tres líneas.
7. **Páginas viejas:** las 10 láminas 2.3 con la de su función primero, y texto promocional 2.3 en es-MX y en-US (los idiomas que ya tienen). La de Grupos usa el texto `cpp_grupos` ya escrito.
8. **Decisiones de Jürgen** se dejan en `marketing/App Store/decisiones-2.3.md`.
