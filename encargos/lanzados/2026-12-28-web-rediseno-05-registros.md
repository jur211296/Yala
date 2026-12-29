Yala
# Rediseñar Registros de Yala web
---
card: YAL-805
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/client/app/RegistrosCalendario.tsx, webapp/src/client/app/registros-filtros.css, webapp/src/client/app/calendario.css, tickets/done/2026-12-28-web-rediseno-05-registros.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 5 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Mostrar los registros agrupados en una tarjeta por día, con columnas claras, todos los filtros en una línea y el detalle del registro al costado.

Conserva los filtros, el calendario y las acciones existentes sobre cada registro.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-05-registros.md` y termina con `/cerrar-total`.

## Paso 0

Resuelto antes de escribir código; nadie delante, así que se toma lo de la maqueta.

- **Detalle al costado:** se abre al elegir un registro y se cierra con la ✕; ya no hay uno abierto de entrada (así está en la maqueta). Cabe desde 1.121 px, donde la barra lateral ya va completa; por debajo sigue en su hoja.
- **Período, Importar y Exportar:** van arriba, junto a las cifras, como el mes en la maqueta. La línea de filtros lleva buscador, Todos/Gastos/Ingresos, Cuentas, Categorías, Filtros y Lista/Calendario.
- **Todos/Gastos/Ingresos** es el filtro de tipo que ya existe, a la vista. No cambia la consulta. Con «Solo gastos» activo no sale.
- **Cabecera del día:** sigue siendo lo gastado, no la suma de la maqueta (el dato y su prueba no cambian).
- **Textos:** se reusan los que ya están en los 16 idiomas; no hay textos nuevos, y el `toca:` no incluye `i18n/`.
- **Clases compartidas** (`.fila`, `.reg-det`, `.det-list`): los cambios se limitan a Registros; las otras piezas las siguen usando.
