Yala
# Rediseñar Yala IA, entrada, Cuentas y Ajustes de Yala web
---
card: YAL-813
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: no
depende: Yala/web-rediseno-02-la-gota, Yala/web-rediseno-03-marco-y-navegacion
toca: webapp/src/client/app/ChatIA.tsx, webapp/src/client/app/chat-ia.css, webapp/src/client/App.tsx, webapp/src/client/QrLogin.tsx, webapp/src/client/app/Cuentas.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/cuentas.css, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/ajustes/ajustes.css, tickets/done/2026-12-28-web-rediseno-13-yala-ia-entrada-cuentas-y-ajustes.md
---

## Contexto

Escrito el 2026-12-28. Jürgen aprobó la versión 2 del rediseño de app.yala-app.pe para llevar a la web la identidad de Yala 2.4 y su mascota. Esta es la pieza 13 de 14.

- Maqueta de referencia: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Usa datos de muestra: no copies sus cifras.
- Plan completo: `tickets/done/maquetas-rediseno-app-web.md`.
- Propuesta interactiva aprobada: https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx

## Qué se pide

Aplicar el rediseño aprobado a Yala IA, la pantalla de entrada, Cuentas y Ajustes.

Quita los degradados decorativos que queden en estas pantallas. Conserva los métodos de entrada y el interruptor de la Gota en Ajustes.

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
- Deja la nota en `tickets/done/2026-12-28-web-rediseno-13-yala-ia-entrada-cuentas-y-ajustes.md` y termina con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Salir del `toca:`?** → Sí, en lo mínimo: `styles.css` (ahí viven las clases `e-*` de la entrada), `Shell.tsx` (una línea: Yala IA va sin título, como la maqueta), los textos en `i18n/areas/` y `test/lote6.test.ts`, que fijaba la tarjeta vieja.
Por qué: sin eso la entrada y el chat no pueden coincidir con la maqueta, y ninguna sesión viva toca esos archivos. Descartado: pisar esas reglas desde otra hoja.

**D2 · ¿Qué hace la entrada con el QR, el alta y los avisos?** → Todo usa las dos columnas. En el celular, el QR y el alta esconden la columna de la Gota.
Por qué: el código y las preguntas tienen que verse sin bajar.

**D3 · La maqueta no trae la casilla de equipo compartido, el «o» ni los logos de Apple y Google.** → Se conservan la casilla y los logos; el «o» sale de la vista.
Por qué: el encargo pide conservar los métodos de entrada y los logos son su guía de marca.

**D4 · Cuentas y Ajustes no están dibujados en la maqueta.** → Cuentas toma la lista de Grupos (una tarjeta con rayas y lo elegido en tinte). Ajustes conserva sus cuadritos de color (decisión D8 de «Yala web como la app») y pasa a dos columnas en ventana ancha.
Por qué: son las piezas ya aprobadas más parecidas. Descartado: inventar un lenguaje nuevo.

**D5 · La tarjeta de perfil es un bloque índigo.** → Neutra mientras la persona no haya elegido color ni fondo; si eligió, se respeta.
Por qué: el índigo relleno es solo para la acción, pero el fondo elegido es suyo y viaja con el iPhone.
