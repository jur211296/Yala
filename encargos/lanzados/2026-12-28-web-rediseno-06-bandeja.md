Yala
# Convertir la Bandeja de Yala web en una pantalla propia
---
card: YAL-806
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandeja.css, webapp/src/client/app/Shell.tsx, webapp/src/client/i18n/areas/bandeja.ts, webapp/test/bandeja.test.ts, tickets/done/2026-12-28-web-rediseno-06-bandeja.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 6 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Convertir la Bandeja de un panel lateral en una pantalla propia, mostrando la categoría sugerida de cada borrador y la acción «Guardar los completos».

Conserva el acceso a `/bandeja` y el contador de pendientes. «Guardar los completos» guarda solo los borradores que tienen todos los datos necesarios.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-06-bandeja.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas por la sesión (nocturno): ninguna es vital. Se discuten en el PR.

**D1 · ¿De dónde sale la categoría sugerida?** → La fila y el detalle enseñan la que trae el borrador. Si no trae ninguna, el detalle propone hasta tres: las que la persona ya usó en registros con ese nombre (`/api/registros?nota=`).
Por qué: el servidor no cambia y no gasta IA. Alternativa descartada: pedirlas para toda la lista; serían hasta 200 lecturas.

**D2 · ¿Qué es «completo»?** → Monto, cuenta, categoría y fecha válidos, y que no sea de un grupo. Los marcados «Ya registrado» no entran, como en el iPhone (`InboxBulkDuplicatesLogic`): guardarlos de golpe contaría dos veces el mismo gasto.

**D3 · ¿«Guardar los completos» pide confirmación?** → Sí, en la misma pantalla y con los textos del iPhone (`inbox.saveReady.confirm…`). La maqueta guarda al primer clic; aquí son registros de verdad y no se deshacen de una vez.

**D4 · ¿Qué pasa con lo corregido sin guardar al cambiar de borrador?** → Se conserva mientras se está en la Bandeja, la fila lo enseña y «Guardar los completos» guarda lo que se ve.

**D5 · ¿Y el detalle hasta 1.120 px?** → En una hoja, como Registros. La maqueta lo apila debajo de la lista: con muchos borradores, tocar uno no enseñaría nada.

**D6 · Lo que la maqueta no dibuja** → Se quedan los filtros (Pendientes, De tu IA, Archivados), lo que espera al iPhone, «Llegó por», cuotas, «Ya registrado» y la edición de cada dato.

**D7 · Nombres de los botones** → «Guardar» y «Dejar para después», los del iPhone y la maqueta, en vez de «Aprobar» y «Guardar cambios».

**D8 · Archivos fuera del `toca:`** → `app/bandejaMotor.ts` (nuevo, la lógica sin pantalla), `app.css` (sale el estilo del panel lateral) y `test/hoja.test.ts` si cambia qué pantallas abren hojas.
