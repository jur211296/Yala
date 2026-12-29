Yala
# Rediseñar Presupuestos y Pagos de Yala web
---
card: YAL-807
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/presupuestos.css, webapp/src/client/app/Pagos.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/PagosCalendario.tsx, webapp/src/client/app/pagos.css, tickets/done/2026-12-28-web-rediseno-07-presupuestos-y-pagos.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 7 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Mostrar en Presupuestos y Pagos planificados una lista con lo que le queda a la persona, el detalle al costado y un calendario compacto.

Usa ámbar para los presupuestos pasados, nunca rojo. Reserva el índigo relleno para la acción principal.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-07-presupuestos-y-pagos.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en una pieza?** → Sí: las dos pantallas y sus detalles, sin tocar el servidor.
Por qué: los formularios de crear y editar quedan igual (son de la pieza 14).

**D2 · ¿Cuándo se enseña el total «Te quedan»?** → Con dos o más presupuestos activos con límite, de la misma divisa y el mismo período, y si ninguno cuenta todos los gastos.
Por qué: sumar soles con dólares, una semana con un mes o un presupuesto general con uno de comida da una cifra falsa. Descartado: convertir o sumar siempre, como la maqueta, que solo tiene presupuestos del mes en soles.

**D3 · ¿Qué se ve al costado al entrar?** → En Presupuestos, el primero de la lista (los pasados van delante). En Pagos, el calendario; al elegir un pago, su detalle ocupa ese sitio y se cierra con la ✕.
Por qué: es lo que enseña la maqueta. Hasta 1.120 px el detalle sigue en su hoja.

**D4 · El botón «Pagar» de la maqueta** → No se pone.
Por qué: marcar como pagado solo existe en el iPhone y el encargo no deja cambiar lo que hace cada acción.

**D5 · «Dejar así»** → Esconde el aviso de ese presupuesto hasta su próximo período, en ese navegador.
Por qué: no hay dónde guardarlo en la nube sin tocar el servidor.

**D6 · Color de la barra** → Índigo; ámbar cerca del límite; pasado, índigo hasta el límite y ámbar lo de más, como en el Panel nuevo.
Por qué: con el color de la categoría, una categoría ámbar parecía un presupuesto en riesgo. Los pagos vencidos también van en ámbar.

**D7 · Fuera del `toca:`** → `i18n/areas/presupuestos.ts` (las frases de la Gota en 16 idiomas) y `pantallas.ts` con `lote5.test.ts` (se retira `colorBarra`, que pintaba lo pasado en rosa y se queda sin uso).
Por qué: sin eso no hay textos traducidos y quedaría código muerto con el color que se retira. Nadie más los toca.
