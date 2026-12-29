Yala
# Rediseñar Cuotas y Metas de Yala web
---
card: YAL-808
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/cuotas.css, webapp/src/client/app/Metas.tsx, webapp/src/client/app/metas.css, webapp/src/client/i18n/areas/cuotas.ts, webapp/src/client/i18n/areas/metas.ts, tickets/done/2026-12-28-web-rediseno-08-cuotas-y-metas.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 8 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Mostrar una barra por cada cuota, distinguir lo que la persona paga de lo que le pagan, y presentar las metas junto con su ritmo de avance.

Conserva los cálculos y las acciones existentes de cuotas y metas.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-08-cuotas-y-metas.md` y termina con `/cerrar-total`.

## Paso 0

Nadie delante, así que se toma lo de la maqueta.

- **Los dos lados a la vez:** lo que pagas a la izquierda y lo que te pagan a la derecha. Sale el selector Compras/Ventas. Un enlace viejo con `?pestana=ventas` sigue abriendo Cuotas.
- **Detalle:** se abre al elegir y se cierra con la ✕, desde 1.121 px al costado (en Cuotas ocupa la columna derecha); más angosto, en su hoja. Como en Registros.
- **Un tramo por cuota:** llega hasta la cuota que toca, la misma cuenta que hacía la barra. Con más de 60 cuotas va una sola barra.
- **Ícono de cada cuota:** uno por tipo (compra, préstamo, venta). La maqueta usa el de la categoría, que el servidor no manda, y el encargo no deja tocarlo.
- **Lo que la maqueta no dibuja se conserva:** préstamos, terminadas, total de metas, cuentas que las llenan y cumplidas.
- **La Gota:** en Cuotas, la compra que termina antes; en Metas, la más adelantada desde el 80 %. No dice «en ocho meses», como la maqueta, porque ese dato no existe.
- **Fuera del `toca:`:** `webapp/src/client/app/planes.ts` (nuevo, lógica sin pantalla para poder probarla) y su prueba.
