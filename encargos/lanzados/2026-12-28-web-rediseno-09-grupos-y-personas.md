Yala
# Rediseñar Grupos y Personas de Yala web
---
card: YAL-809
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoResumen.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/GrupoEstadisticas.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/personas.css, tickets/done/2026-12-28-web-rediseno-09-grupos-y-personas.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 9 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Dejar claro quién le debe a quién en Grupos y Personas, mostrar los saldos con la Gota y presentar las cuentas de cada grupo de forma clara.

Reutiliza los componentes de la Gota creados en la pieza de la mascota.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-09-grupos-y-personas.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): manda la maqueta aprobada. Se discuten en el PR.

- **Lista y detalle:** una tarjeta con los grupos y, al costado desde 1.121 px, el abierto. En angosto se entra al grupo, como hoy: la maqueta los apila, pero con varias secciones el detalle quedaría lejos de la lista.
- **Colores de los saldos:** turquesa lo que te deben y negro lo que debes, como la maqueta. Salen el rosa y el verde.
- **La Gota:** en Saldos dice quién debe, cuánto y cuántos pagos faltan; en un grupo sin deudas, «Cuentas claras». No promete avisar, porque la web no avisa.
- **«Recordar»** (nuevo, está en la maqueta): copia un mensaje con el monto y el grupo. No manda nada.
- **«Marcar todo como pagado»** (nuevo, está en la maqueta): con dos o más deudas contigo, anota un pago por cada una con la escritura de siempre, y pregunta antes. No cambia el servidor.
- **«Saldar» se queda en cada deuda**, también en las de otros dos, aunque la maqueta solo lo dibuje cuando debes: quitarlo sería perder una acción.
- **Lo que la maqueta no dibuja se conserva:** Pagos, Estadísticas, por persona, miembros, enlaces, avisos y archivados. Personas sigue el mismo patrón que Grupos.
- **El neto y su barra salen:** la maqueta deja «Te deben» y «Debes».
- **Presupuesto del grupo pasado:** en ámbar, por la decisión fija.
- **Fuera del `toca:`:** `grupo-estadisticas.css` (la hoja de `GrupoEstadisticas.tsx`, que nadie más usa) y archivos nuevos: `Avatar.tsx`, `saldosDeGrupo.ts`, `i18n/areas/grupos-saldos.ts` y su prueba.
- **Mobbin:** no se buscó de nuevo; la maqueta aprobada ya trae sus referencias.
