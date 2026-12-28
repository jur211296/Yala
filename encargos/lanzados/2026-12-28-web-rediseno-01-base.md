Yala
# Rediseñar la base visual de Yala web
---
card: YAL-801
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/maquetas-rediseno-app-web
toca: webapp/src/client/styles.css, webapp/src/client/app.css, webapp/src/client/tema.ts, webapp/src/client/fonts/OFL-Nunito.txt, webapp/src/client/fonts/nunito-latin-ext-wght-normal.woff2, webapp/src/client/fonts/nunito-latin-wght-normal.woff2, webapp/src/client/fonts/OFL-Inter.txt, webapp/src/client/fonts/inter-latin-ext-wght-normal.woff2, webapp/src/client/fonts/inter-latin-wght-normal.woff2, webapp/src/client/app/Monto.tsx, webapp/src/client/app/Cifra.tsx, webapp/src/client/app/preferencias.ts, webapp/test/base-visual.test.ts, tickets/done/2026-12-28-web-rediseno-01-base.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 1 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Aplicar los tokens de Yala 2.4 en modo claro y azul noche, los seis tamaños de letra, un solo juego de botones y el formato de cifras. Quitar los degradados y Nunito, y servir Inter desde la propia web para los navegadores sin SF.

Actualiza `webapp/test/base-visual.test.ts` para los nuevos tokens y para Inter servida localmente. Usa `webapp/src/client/fonts/inter-latin-wght-normal.woff2`, `webapp/src/client/fonts/inter-latin-ext-wght-normal.woff2` y `webapp/src/client/fonts/OFL-Inter.txt`, y retira los archivos de Nunito. El tema opcional «Liquid Glass» conserva por ahora su degradado de fondo: no lo quites sin consultar a Jürgen.

## Decisiones fijas de Jürgen

- Panel en dos columnas.
- La Gota en la barra lateral.
- Modo oscuro Azul noche.
- Cuentas en la barra lateral.
- Fondo plano sin degradados (el único degradado permitido es el del propio dibujo de la Gota). Tarjetas con borde fino.
- 6 tamaños de letra: 13, 15, 17, 22, 28 y 44. Letra del sistema e Inter donde no hay SF.
- Ámbar para presupuestos pasados, nunca rojo.
- Textos en español neutro latinoamericano y traducidos a los 16 idiomas donde corresponda.
- El índigo relleno es solo para la acción. Lo elegido va en blanco sólido (pestañas) o en tinte suave (menú, filas). Usa los tokens de la base y no agregues colores sueltos.
- Una sola Gota se mueve por pantalla, hasta 64 px en uso, y nunca encima de un monto.

## Qué NO hay que tocar

- No cambies las decisiones aprobadas ni las pantallas de otras piezas.
- No cambies los cálculos del servidor ni lo que hace cada acción, salvo lo que indique esta pieza.
- No toques la app de iPhone. No despliegues: esta entrega no incluye publicación.
- Conserva el degradado de fondo del tema opcional «Liquid Glass», que la persona elige. No lo quites sin consultar a Jürgen.

## Cómo se sabe que está bien

- La pieza coincide con la versión 2 aprobada, sin textos superpuestos ni cortados.
- Capturas de antes y después en claro y oscuro a 1440, 900 y 390 px. Usa el arnés local, sin staging: ~/Claude/entregas/Yala--maquetas-rediseno-app-web/arnes/ en la Max (si trabajas en otra máquina, usa las pruebas web locales del repo).
- Las pruebas de esta pieza están en verde: en `webapp/`, corre las pruebas de vitest correspondientes, `webapp/test/base-visual.test.ts` y la comprobación de tipos (`npm run typecheck`); usa Playwright web si aplica.
- Commits y PR sin firma de IA.
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-01-base.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semiautónomo: ninguna es vital y las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Se cambian los nombres de los tokens por los de la maqueta?** → No. Se quedan los de la web y se añaden los que faltan (`--suave`, `--tinte`, `--sel`, `--amb`, `--ambt`, `--inb`, `--ant`, `--aviso`, `--fill-h`). `--acc` sigue siendo el índigo para letra y aros (el `--acct` de la maqueta) y `--fill`, el relleno de la acción.
Por qué: 20 hojas de estilo de otras piezas usan los nombres de hoy. Alternativa descartada: renombrar todo, que tocaría esas 20 hojas.

**D2 · ¿Los tamaños de letra se cambian en toda la web?** → Solo en `styles.css` y `app.css`. Las hojas de cada área las lleva su pieza.
Por qué: son archivos de las piezas 4 a 14. Alternativa descartada: un barrido global, que chocaría con todas.

**D3 · ¿Qué queda fuera de los seis tamaños?** → 11 px en la barra del celular (lo trae la maqueta), 16 px en los campos táctiles (con menos, Safari del iPhone amplía la página) y los `em` de la moneda y los decimales.

**D4 · ¿Barra del celular con vidrio, como la maqueta, o sólida?** → Sólida en claro y oscuro.
Por qué: Jürgen ya pidió que la barra de abajo no deje ver el contenido detrás. La pieza 3 rehace esa barra.

**D5 · ¿Los degradados que quedan en otras áreas?** → Los quitan sus piezas: íconos de Yala IA (`chat-ia.css`, pieza 13; `insights-ia.css`, pieza 4) y la muestra de color de Ajustes (`Configurar.tsx`). La tarjeta de perfil sí se aplana aquí, porque sale de `preferencias.ts`.

**D6 · ¿Archivos fuera de `toca`?** → Dos ajustes obligados: el color de la barra del navegador en `webapp/index.html` y la prueba de la tarjeta de perfil en `webapp/test/preferencias.test.ts`.

**D7 · ¿Ámbar para el presupuesto pasado ya en esta pieza?** → No: la barra toma su color de `pantallas.ts` y la pieza 7 cambia barra y texto a la vez. Aquí queda el token.
