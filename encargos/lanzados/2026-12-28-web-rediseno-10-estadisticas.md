Yala
# Rediseñar Estadísticas de Yala web
---
card: YAL-810
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/Grafica.tsx, webapp/src/client/app/estadisticas/Sankey.tsx, webapp/src/client/app/estadisticas/DetalleCategoria.tsx, webapp/src/client/app/estadisticas/estadisticas.css, webapp/src/client/app/estadisticas/sankey.css, webapp/src/client/app/estadisticas/tendencias.css, webapp/src/client/app/SaludFinanciera.tsx, webapp/src/client/app/salud-financiera.css, tickets/done/2026-12-28-web-rediseno-10-estadisticas.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 10 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Rehacer Estadísticas en tres vistas: Resumen para decidir hoy, con salud financiera y gastos hormiga; Tendencias, con calendario de gasto; y Distribución, con el recorrido del dinero.

Tendencias incluye saldo, entradas o salidas contra el mes anterior, calendario de gasto, día de la semana y necesidades por mes. Distribución incluye el recorrido del dinero, agrupación por categoría, subcategoría, comercio o cuenta, y etiquetas. Turquesa indica que entra o mejora, índigo que sale y ámbar un gasto que subió o se pasó, siempre acompañado de flecha o signo.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-10-estadisticas.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

Nadie delante: se toma lo de la maqueta y, donde no dibuja algo que hoy existe, se conserva.

- **Datos que faltaban:** gasto por comercio, por cuenta y necesidades por mes salen de `/api/estadisticas` como campos añadidos. Lo que ya calculaba no cambia. Es lo que pide la pieza y queda fuera del `toca:` (`worker/lecturas/estadisticas.ts`, `estadisticas/tipos.ts`).
- **«A dónde va tu dinero»:** el de la maqueta, lo que entró → tus categorías y lo que te queda. Sale el dibujo de cuatro columnas de la app, con los pagos planificados. «Ver subcategorías» se queda. Si gastaste más de lo que entró, la diferencia es «Otros fondos».
- **Gastos, Ingresos y Todo:** la maqueta solo dibuja gastos. Se conservan en una línea entre el recorrido y las tarjetas, con el total y su cambio.
- **Etiquetas y necesidad** pasan de ser un grupo de la lista a tener su tarjeta. Sale el donut.
- **«Para decidir hoy»** sale de la salud financiera, con la misma lectura que su tarjeta: el presupuesto pasado o desde el 80 %, y los pagos que faltan este mes. Solo en períodos que llegan a hoy.
- **Calendario «Día a día»:** en los períodos que el servidor da por día. En el año y los rangos, que da por mes, ahí va la lista mes a mes que ya había.
- **«Entradas y salidas»:** en un período corto, los últimos seis meses, como la maqueta. En uno largo, sus propios meses. «Por cuenta» y «Por moneda» se quedan.
- **El período anterior** sale siempre en la gráfica: el botón para superponerlo sobra.
- **Se conservan** los filtros, «Solo gastos», los análisis con IA, el detalle de una categoría y las tablas para lectores de pantalla.
- **Gráfica compartida:** la línea contra el período anterior del Panel pasa a `Grafica.tsx` para no tener dos. El Panel se tiene que ver igual.
