Yala
# Rediseñar la navegación y la barra lateral de Yala web
---
card: YAL-803
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/web-rediseno-01-base, Yala/web-rediseno-02-la-gota
toca: webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/client/app.css, webapp/src/client/app/navegacion.ts, webapp/src/client/i18n/areas/navegacion.ts, webapp/test/navegacion.test.ts, tickets/done/2026-12-28-web-rediseno-03-marco-y-navegacion.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 3 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Rehacer la barra lateral con Registrar, las cuentas con su saldo, Yala IA y la Gota. En ancho medio mostrar una barra de íconos y en celular la barra de navegación con el botón «+».

Hasta 760 px es celular; hasta 1.120 px, barra de íconos; por encima, barra completa con las cuentas. La Gota debe estar presente sin tapar contenido.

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

## Cómo se sabe que está bien

- La pieza coincide con la versión 2 aprobada, sin textos superpuestos ni cortados.
- Capturas de antes y después en claro y oscuro a 1440, 900 y 390 px. Usa el arnés local, sin staging: ~/Claude/entregas/Yala--maquetas-rediseno-app-web/arnes/ en la Max (si trabajas en otra máquina, usa las pruebas web locales del repo).
- Las pruebas de esta pieza están en verde: en `webapp/`, corre las pruebas de vitest correspondientes, `webapp/test/base-visual.test.ts` y la comprobación de tipos (`npm run typecheck`); usa Playwright web si aplica.
- Commits y PR sin firma de IA.
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-03-marco-y-navegacion.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en semi, sin decisiones vitales: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Tamaño** → cabe en un PR: el marco, su estilo, sus textos y sus pruebas. Lo de dentro de cada pantalla es de las piezas 4 a 14.

**D2 · Panel sin título a la vista** → la cifra abre la pantalla, con el ojo a su altura, como en la maqueta. El título queda para los lectores de pantalla.

**D3 · Lo que la barra del celular ya no trae** → Buscar y Ajustes van a «Más». La maqueta del celular no los dibuja, y sin ellos no habría forma de llegar.
Alternativa descartada: más botones arriba; con la Gota, el ojo y la Bandeja la fila queda apretada.

**D4 · Cuenta «solo Grupos»** → conserva sus dos pestañas y la búsqueda donde los demás tienen el «+». No tiene nube completa: ahí no hay qué registrar.

**D5 · Con muchas cuentas** → las secciones y las cuentas corren por dentro; la Gota y Ajustes quedan fijos al pie. Alternativa descartada: mostrar solo unas cuantas; esconde saldos sin decirlo.

**D6 · Tocar una cuenta en la barra** → abre su detalle, como en el Panel. La maqueta abre Registros filtrados. Por qué: el encargo pide no cambiar lo que hace cada acción. Se marca la cuenta y no el Panel.

**D7 · Barra del celular sólida** → la maqueta la dibuja de vidrio; Jürgen ya había pedido que no se vea el contenido por detrás (pieza 1).

**D8 · «Beta» junto al logo** → sale, como en la maqueta. En el celular ya no se veía.

**D9 · Ancho del contenido** → hasta 1.240 px y centrado, los valores de la maqueta. Es del marco y lo necesita el Panel en dos columnas (pieza 4).

**D10 · Un archivo fuera de `toca:`** → `webapp/test/metas.test.ts`, una palabra: Metas marca ahora la pestaña Planes y no «Más».

**D11 · Mobbin** → no se buscó: el diseño ya está aprobado por Jürgen y la maqueta manda.
