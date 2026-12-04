# Rehacer el vídeo de vista previa en inglés de EE. UU. con los gastos de ejemplo traducidos y corregir los textos de pt-PT
---
toca: marketing/app-store/2-3/,marketing/App Store/opcionales-2.3.md,Yala/Resources/pt-PT.lproj/Localizable.strings,tickets/backlog/2026-12-01-video-en-us-y-textos-pt-pt.md,tickets/done/2026-12-01-video-en-us-y-textos-pt-pt.md
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (1-dic, 6:07, autorizado en el chat de Lola) y encargo armado con ella. Marketing, en la Max. Base `2.3`.

## Contexto
- La ficha 2.3 tiene cuatro vídeos de vista previa con pantallas reales (tu IA anota y apruebas · por foto · por voz · una persona en Compartido), 29,2 s, 30 fps, H.264, AAC estéreo mudo. En la Max están en `~/Claude/marketing/app-store/2-3/privacidad-y-opcionales/video/entrega/` y se describen en `marketing/App Store/opcionales-2.3.md` («Vídeos de vista previa 2.3»).
- El inglés es provisional: los dos gastos de ejemplo que apunta la IA salen en español en la app aunque esté en inglés (y en todos los idiomas). El inglés de EE. UU. lo usan también de, fr, it, nl, pl, ja y zh-Hans en el iPhone. en-GB, pt-BR y pt-PT siguen con el de la 2.2 hasta que Jürgen decida.
- En portugués de Portugal hay textos mezclados: la app dice «Táxis & apps de transporte» (`subcategory.rideshare` en `Yala/Resources/pt-PT.lproj/Localizable.strings`) y mezcla «registo» y «registro» (el archivo tiene unas 309 líneas con «registo» y 34 con «registro»).
- Otra sesión de la app corrige a la vez los gastos de ejemplo de la IA en los idiomas con localización (menos pt-PT). Aquí no toques esas cadenas ni el código: el vídeo se graba con textos de ejemplo traducidos para la grabación, y si la app todavía no los traduce, hazlo sin modificar el código de la app.

## Qué se pide
1. Vídeo en-US: rehaz las versiones iPhone (886x1920) e iPad (1200x1600) con los dos gastos de ejemplo de la IA en inglés de EE. UU. (mismo monto y categoría, texto natural en inglés). Calidad es lo primordial: puedes hacer builds, pruebas o simuladores nuevos si hace falta. Revisa con verificación visual cuadro a cuadro que no queda texto en español ni cortes.
2. Otros idiomas: revisa cuáles tienen vídeo propio o usan el inglés y si conviene rehacer también el de alguno (por ejemplo pt-BR, pt-PT, en-GB). Propón; no rehagas más de lo pedido salvo que el costo sea mínimo, y dilo.
3. pt-PT: confirma contra el `.strings` de pt-PT cuál es el texto correcto de «Táxis & apps de transporte» y qué forma de «registo»/«registro» corresponde al portugués europeo, buscando todas las mezclas. Decide si es cambio de la app (corriges `pt-PT.lproj/Localizable.strings` en un PR contra `2.3`, con auto-merge, sin tocar claves ni otros idiomas) o solo de la ficha (`marketing/App Store/` y los textos de ASC en pt-PT). Si es de la app, comprueba que ninguna prueba depende del texto viejo.
4. Entregables: los vídeos nuevos en la carpeta de entrega de la Max y sus rutas listadas en el cierre (Jürgen no ve bien los vídeos dentro de artifacts de Claude: Frank los manda por el chat). Informe de cierre como artifact visual de Claude con antes/después de los textos de pt-PT y fotogramas del vídeo.
5. No subas nada a App Store Connect: solo deja listo y di qué falta. Enlaza o crea la card de todo ticket nuevo.

## Qué NO hay que tocar
- Nada fuera de `toca:`. No subas a ASC. No cambies código de la app ni cadenas que no sean de pt-PT. No toques los `.ckdb`. Sin firma de IA en commits ni PR.

## Cómo se sabe que está bien
- Dos vídeos en-US con los gastos en inglés y revisión cuadro a cuadro limpia, decisión sobre otros idiomas, y pt-PT corregido con la decisión app o ficha justificada. En la Max puedes usar hasta dos simuladores y el iPhone 14 por DeviceMCP.
- Termina con `/cerrar-total`. Cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada una con motivo o «Nada». Español neutro latinoamericano. Apaga y borra los simuladores que usaste.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, sin decisión vital pendiente): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cómo salen los gastos de ejemplo en inglés sin tocar el código?** → Se siembra igual que siempre y, antes de grabar, se cambian nota y subcategoría de los dos borradores en la base de datos del simulador («Team lunch» · Restaurants, «Airport taxi» · Taxis & rideshare).
Por qué: el encargo prohíbe tocar el código y la semilla los fija en español a propósito (los XCUITest los buscan por ese texto). Alternativa descartada: editar la copia del código de la build de marketing, que es cambiar código aunque no esté en git.

**D2 · ¿Se re-graba el vídeo entero?** → Solo la escena «tu IA anota y apruebas»: es la única con texto en español; foto, voz y Compartido ya estaban en inglés. Sus tramos se re-miden con la misma duración de salida (29,2 s y los textos en su sitio).
Por qué: menos riesgo de cambiar lo ya aprobado. Alternativa descartada: re-grabar las cuatro escenas.

**D3 · Otros idiomas** → es, en-GB, pt-BR y pt-PT ya tienen vídeo 2.3 propio con los gastos en su idioma (hechos el 30-nov). Solo se rehace la escena de pt-PT, para que muestre «Táxis & TVDE» (costo mínimo: una escena). de, fr, it, nl, pl, ja y zh-Hans usan el en-US.
Por qué: así el vídeo coincide con la app corregida. Alternativa descartada: vídeos propios para de/fr/it/…, fuera de lo pedido y caros.

**D4 · pt-PT: ¿app o ficha?** → App. «Táxis & apps de transporte» es el texto de pt-BR copiado; en Portugal se dice «TVDE» → «Táxis & TVDE» (mismo patrón que fr «Taxis & VTC»). «Registo» ya es la forma en todas las cadenas visibles (las 34 «registro» eran comentarios en español); la mezcla real estaba en el verbo: 10 cadenas con «registrar/registre/registradas/registrei» pasan a «registar/regista/registadas/registei». La ficha pt-PT ya decía «registar». Renombrar la subcategoría es seguro: los usuarios existentes conservan su nombre guardado y la foto empareja por icono si el nombre no coincide (`qa/l10n-review/claves-protegidas.txt`).
Por qué: el error está en la app; la ficha estaba bien. Alternativa descartada: «Táxis & apps de transporte» → «Táxis & aplicações», menos usado en Portugal que TVDE.

**D5 · Mezcla fuera de `toca:`** → «registros» en `pt-PT.lproj/FlujoDetalleLinea.strings` no se toca: se anota en «Encontrado» y en el ticket.
Por qué: el encargo limita los ficheros. Alternativa descartada: corregirla aquí.

**D6 · Decisiones de Jürgen pendientes (ADR-082)** → Se incorporan a `marketing/App Store/decisiones-2.3.md`, la tabla de decisiones de la ficha 2.3, aunque no esté en `toca:`: lo pide la regla de la sesión y es un fichero de marketing.
