Yala
# Rehacer Reportes Comparativa de Yala web
---
card: YAL-811
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Reportes.tsx, webapp/src/client/app/reportes.css, webapp/src/worker/lecturas/comparativa.ts, webapp/src/client/i18n/areas/reportes.ts, webapp/test/comparativa.test.ts, tickets/done/2026-12-28-web-rediseno-11-reportes-comparativa.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 11 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Rehacer Reportes › Comparativa con cuatro cifras, su cambio y seis meses de historia, la sección «Qué movió tu gasto» y una tabla desplegable con seis meses por fila.

Jürgen comentó que la vista de reportes era demasiado pobre. Compara ingresos, gastos, saldo neto y ahorro contra el mes anterior o el mismo mes del año pasado, siempre al mismo día. «Qué movió tu gasto» usa barras a los dos lados del cero y muestra lo que más cambió. La tabla se abre por categoría, necesidad o cuenta. Turquesa indica que entra o mejora, índigo que sale y ámbar un gasto que subió o se pasó, siempre con flecha o signo.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-11-reportes-comparativa.md` y termina con `/cerrar-total`.

---

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): manda la maqueta aprobada. Se discuten en el PR.

- **Tamaño:** cabe en un PR y en el `toca:`.
- **Seis meses:** los seis meses de calendario que terminan en el del período elegido. Los cinco anteriores van enteros y el actual hasta hoy, como la maqueta. La última barra va en índigo solo si el período cae dentro de ese mes. Los manda el servidor en cada fila (`historia`) y en total (`meses`).
- **Las cuentas de hoy no cambian:** la historia se lee aparte y no decide la divisa ni el orden. El total sigue siendo el de Estadísticas.
- **«Qué movió tu gasto»** sale siempre por categoría, aunque la tabla esté por necesidad o cuenta. Enseña las ocho que más cambiaron. «Lo que más cambió» son las tres subcategorías con más cambio.
- **Orden de la tabla:** por lo que cambió, como hoy (decisión 32 de 2.3). La maqueta la ordena por importe, pero cambiarlo sería tocar una decisión de Jürgen y separarse del iPhone.
- **Categoría, Necesidad y Cuenta** son los tres accesos de la maqueta. «Desglosar» queda como cuarto, con etiqueta, moneda y el orden de los niveles: quitarlo sería perder una función.
- **Lo que la maqueta no dibuja se conserva:** el selector de período con sus flechas y «Exportar a CSV», que descarga lo mismo.
- **«Con diciembre»** nombra el mes cuando el período es un mes; con una semana o un rango dice «Con el período anterior».
- **Cuarta cifra:** «Guardaste de lo que entró», sin barras, como la maqueta. Si gastaste más de lo que entró, es 0 %. Sin ingresos, «—».
- **«Solo gastos»** (preferencia de la persona): solo se ve la cifra de Gastos.
- **Tocar una fila** sin nada debajo abre Registros con ese filtro, como la maqueta. Una necesidad, etiqueta o moneda no se puede llevar en la dirección, y ahí no es botón.
- **Celular:** nombre, importe y cambio. Las seis barras, el período anterior y la diferencia se ven desde 761 px, como la maqueta.
- **El ojo** tapa también las cifras de esta pantalla: hoy no lo hacía.
- **Mobbin:** no se buscó de nuevo; el diseño ya está aprobado y cerrado.
