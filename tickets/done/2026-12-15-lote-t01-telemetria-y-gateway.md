---
id: 2026-12-15-lote-t01-telemetria-y-gateway
status: done
priority: medium
area: telemetria
created: 2026-12-15
updated: 2026-12-16
source: lote T01 del roadmap de 2.4 (card YAL-118, https://linear.app/yala-pe/issue/YAL-118)
---
# Lote T01 · Panel de telemetría sin pruebas, a todo el ancho y con gráficas grandes; costo por función de IA

Cubre YAL-45 (https://linear.app/yala-pe/issue/YAL-45) y «No se guarda cuántos tokens gasta cada función de IA».
Sin cambios en la app. Pendiente de despliegue del panel (lo hace Dan, abajo).

## Medido al empezar (16-dic, origin/2.4)

- **Staging ya no entraba en el panel**: el gateway de staging escribe en `yala_metrics_staging` y
  `yala_ai_usage_staging` (`gateway/wrangler.toml`); el panel solo lee `yala_metrics` y `yala_ai_usage`.
- **Pero sí entraban pruebas contra producción**: en los 30 días anteriores, `yala_metrics` traía la versión `2.4` (sin
  publicar: Debug del scheme Yala o TestFlight; 9 avisos diarios, 19 usos, 75 canarios) y `lote4-prueba` (un envío a
  mano). La App Store tenía publicada la 2.3.1 (lookup público).
- **Los tokens por función ya se guardaban** desde el 2026-11-04 (`gateway/src/ai/usage.ts`), sin contenido ni datos de
  la persona. Lo que faltaba era verlo: el panel sumaba el costo de la semana, no por función. No se rehízo el registro.

## Qué se hizo

- `panel/src/versions.ts` + `summarize.ts` + `cron.ts`: cada noche el cron pregunta a la App Store qué versión está
  publicada y aparta toda versión mayor o que no sea un número de versión. No entran en ningún número; el panel solo
  dice cuántos aparatos quedaron fuera (tarjeta «Pruebas fuera del panel»). Si la App Store no contesta, aparta solo lo
  que no es versión y lo apunta en la corrida. Un día sin la marca `versions_filter` hace que el cron rehaga los 85
  días una vez (así se limpia lo ya resumido sin borrar los conteos de la base).
- `panel/src/render.ts` + `view.ts`: la página usa todo el ancho; cada gráfica diaria lleva ejes, máximo, último valor
  y tooltip por punto; «Ver en grande» abre la tarjeta a todo el ancho con la cifra de cada día escrita; las barras
  tienen tooltip con el valor exacto. Sin JavaScript, como antes.
- Sección IA: «Costo por función» (barras en centavos) y la tabla «Tokens y costo por función (7 días)»: función,
  modelo, llamadas, tokens de entrada y salida, costo y costo por llamada. Cuatro tareas sin nombre en el panel ganaron
  el suyo (`receipt.transcribe`, `inbox.enrich`, `insights.ants`, `budgets.suggest`).
- `gateway/test/costeIA/`: para cada tarea, el punto guardado lleva solo función, modelo, tokens y estado (nada del
  contenido ni de la persona), y toda tarea tiene nombre en el panel.
- `npm run preview -- <html> --demo`: datos de prueba fijos para las capturas.

## Pruebas

- Panel: 50 pruebas y typecheck en verde. Gateway: 1.203 pruebas y typecheck en verde.
- Capturas de antes y después con los datos de prueba: `~/Claude/entregas/lote-t01-telemetria-y-gateway/evidencia/`.

## Despliegue pendiente (Dan)

Sin migración de D1. Solo el Worker del panel: `cd panel && npm ci && npm test && npx wrangler deploy`. La primera
corrida del cron (06:00 UTC) rehace los 85 días sin las pruebas; para no esperar, `npx wrangler dev --remote
--test-scheduled` y abrir `http://localhost:8787/__scheduled?cron=0+6+*+*+*`. El gateway no cambia en producción (solo
un comentario y pruebas).

## Decidido sin consultar

- «Sin staging» se leyó como «sin pruebas»: staging ya iba aparte; lo que contaminaba eran versiones de prueba en
  producción. Criterio: mayor que la publicada en la App Store, o no-versión.
- Separado y fuera por defecto = apartado de todos los números, con una tarjeta que dice cuántos aparatos quedaron
  fuera. No se añadió un interruptor para ver staging: pediría resumir staging en la D1 de producción.
- Las llamadas de IA no se separan: el registro no lleva la versión de la app, y añadirla pide tocar la app.
- Gráficas grandes sin JavaScript: tooltip nativo (`<title>`) y `<details>`. En el iPhone el tooltip no sale al tocar;
  «Ver en grande» escribe la cifra de cada punto, que cubre ese caso.
- Costo por función en centavos cuando es menos de un dólar («US$ 0,00» no decía nada con el tráfico de hoy).

## Lección

La tarea de las cards decía «no se guarda»; se guardaba desde hacía seis semanas. Medir antes de construir ahorró
rehacer el registro del gateway, y la prueba nueva encontró cuatro tareas que el panel no sabía nombrar.
