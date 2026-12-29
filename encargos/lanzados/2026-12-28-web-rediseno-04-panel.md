Yala
# Rediseñar el Panel de Yala web en dos columnas
---
card: YAL-804
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/panel/InsightsIA.tsx, webapp/src/client/app/panel/panel.css, webapp/src/client/app/panel/insights-ia.css, webapp/src/client/i18n/areas/panel.ts, webapp/test/panel-tarjetas.test.ts, tickets/done/2026-12-28-web-rediseno-04-panel.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 4 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Ordenar el Panel en dos columnas, con el mes a la izquierda y lo pendiente a la derecha, y agregar la gráfica de comparación contra el mes anterior.

Respeta «Configurar Panel»: cada sección indica si va en la columna ancha o en la angosta, y el orden elegido por la persona manda dentro de cada columna. Corrige el desequilibrio actual, donde la columna izquierda queda casi vacía. No modifiques `webapp/src/client/app/SaludFinanciera.tsx`, que corresponde a la pieza de Estadísticas.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-04-panel.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas por la sesión (semi): ninguna es vital. Se discuten en el PR.

**D1 · ¿Qué va en cada columna?** → Izquierda (ancha): Tendencias, Últimos registros y Distribución. Derecha (angosta): la nota de salud, Por revisar, Planificación y el análisis de Yala IA.
Por qué: el mes a la izquierda y lo pendiente a la derecha. «Configurar Panel» dice la columna de cada sección que se mueve.

**D2 · ¿Y el hueco si una columna acaba antes?** → Con las tres secciones de la izquierda a la vista, la última sigue debajo de las dos, a todo el ancho, como la tercera fila de la maqueta. Y la columna corta se queda a la vista al bajar.
Alternativa descartada: mover tarjetas de columna para equilibrar; rompe el orden de la persona.

**D3 · ¿Qué orden sin preferencias guardadas?** → El de la maqueta: Tendencias, Últimos registros, Distribución, Planificación.

**D4 · ¿De dónde sale la gráfica?** → De `/api/estadisticas/tendencias`, que ya calcula el período anterior hasta el mismo día. La línea completa del mes anterior es la misma lectura para «Mes pasado». El servidor no cambia.

**D5 · ¿Y «Tus finanzas»?** → La tira de cuentas sale hasta 1.120 px; por encima, las cuentas están en la barra lateral. Para no perder la entrada a Cuentas, «Tus cuentas» de la barra es un enlace y la tira acaba en «Cuentas ›».

**D6 · ¿Aprobar un borrador desde «Por revisar»?** → No: la fila abre ese borrador en la Bandeja. Guardar con un toque es de la pieza 6.

**D7 · Período y Filtros** → Se quedan, aunque la maqueta no los dibuja: son funciones de hoy.

**D8 · Con una sola columna, ¿dónde van la salud y Por revisar?** → Detrás de la gráfica del mes si Tendencias va primero; si no, arriba del todo. Lo demás sigue el orden de la persona.

**D9 · Archivos fuera del `toca:`** → `Shell.tsx` pasa la Bandeja ya cargada al Panel (evita pedirla dos veces); `Grafica.tsx`, `Pagos.tsx` y `Registros.tsx` solo exportan una función que ya tenían; de `app.css` y `preferencias.ts` sale el estilo del Panel anterior. Nadie más los edita ahora.
