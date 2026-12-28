Yala
# Lote de pruebas y revisiones internas pendientes de 2.4
---
card: YAL-789
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
pruebas-pesadas: si
toca: YalaUITests/IntegracionesGuia24/IntegracionesGuia24UITests.swift, YalaUITests/BandejaDesdeNotificacion/BandejaDesdeNotificacionUITests.swift, YalaUITests/Flows/ScheduledPaymentsLoteP1UITests.swift, YalaTests/EficienciaFotoWidgetsArranque/EmpujonFinDeArranqueTests.swift, qa/scripts/bash-variable-pegada.sh, qa/scripts/bash-variable-pegada-test.sh, qa/scripts/gate-ci-checks.sh, qa/scripts/verificado-en-commit-test.sh, qa/ci-unit-tiempos.json, tickets/backlog/2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar.md, tickets/done/2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar.md, tickets/backlog/2026-12-08-integraciones-avisos-terminar-busca-empezar-y-sale-ver-los-pasos.md, tickets/done/2026-12-08-integraciones-avisos-terminar-busca-empezar-y-sale-ver-los-pasos.md, tickets/backlog/2026-12-21-bandeja-desde-notificacion-app-cerrada-intermitente.md, tickets/done/2026-12-21-bandeja-desde-notificacion-app-cerrada-intermitente.md, tickets/backlog/2026-12-09-pagar-ahora-uitest-choca-con-duplicado-de-la-semilla.md, tickets/done/2026-12-09-pagar-ahora-uitest-choca-con-duplicado-de-la-semilla.md, tickets/backlog/2026-12-14-empujon-a-mitad-de-la-carga-espera-a-reloj.md, tickets/done/2026-12-14-empujon-a-mitad-de-la-carga-espera-a-reloj.md, tickets/backlog/2026-12-24-el-gate-no-mira-scripts-nuevos-sin-anadir.md, tickets/done/2026-12-24-el-gate-no-mira-scripts-nuevos-sin-anadir.md, tickets/done/2026-12-27-lote-pruebas-y-gate-pendientes.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Hallazgos internos pendientes de 2.4 que no necesitan decisión de producto.
1. **YAL-462 · Prueba de la guía de avisos de apps.** `IntegracionesGuia24UITests.test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo` espera `integracion_start`, pero «Listo, a probar» deja Yape configurado y el detalle muestra `integracion_steps_again`. Tickets `2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar` y `2026-12-08-integraciones-avisos-terminar-busca-empezar-y-sale-ver-los-pasos`. La app hace lo esperado; se ajusta la prueba.
2. **`BandejaDesdeNotificacionUITests`**, caso con la app cerrada, cae a veces por tiempo (`tickets/backlog/2026-12-21-bandeja-desde-notificacion-app-cerrada-intermitente.md`).
3. **«Pagar ahora»** choca con un gasto de la semilla según el día (`tickets/backlog/2026-12-09-pagar-ahora-uitest-choca-con-duplicado-de-la-semilla.md`).
4. **`EmpujonFinDeArranqueTests`** espera a reloj (`tickets/backlog/2026-12-14-empujon-a-mitad-de-la-carga-espera-a-reloj.md`).
5. **Revisiones del gate:** `bash-variable-pegada.sh` no mira scripts nuevos sin añadir a git (`tickets/backlog/2026-12-24-el-gate-no-mira-scripts-nuevos-sin-anadir.md`), y `verificado-en-commit-test.sh` sale en verde aunque sus commits fallen, porque encadena `git commit … && espera_linea`.
6. **`qa/ci-unit-tiempos.json`** sigue con tiempos anteriores al PR #1716.

## Qué se pide

1. Ajusta la prueba de la guía para que compruebe que volvió al detalle en su estado real (conectada), sin cambiar la app.
2. Estabiliza el caso de la Bandeja desde la notificación: espera el estado «buscando» con el mismo techo que el resaltado, o fija el borrador sin llegar hasta haberlo leído.
3. En «Pagar ahora», que la prueba conteste la alerta de posible duplicado si aparece.
4. Cambia las esperas fijas de `EmpujonFinDeArranqueTests` por `EsperaConTope.hasta { … }`.
5. Incluye los archivos sin versionar en `bash-variable-pegada.sh` con su caso, revisa si otro paso de `gate-ci-checks.sh` tiene el mismo hueco, y haz que `verificado-en-commit-test.sh` falle si un commit esperado no se hace.
6. Regenera `qa/ci-unit-tiempos.json` con `qa/scripts/ci-unit-tiempos.py generar` sobre tres corridas posteriores al PR #1716.
7. Mueve a `tickets/done/` los tickets resueltos, deja la nota en `tickets/done/2026-12-27-lote-pruebas-y-gate-pendientes.md` y cierra YAL-462 con `tablero cerrar`.

## Qué NO hay que tocar

- Ningún archivo de `Yala/` ni de `YalaWidgets/`. Si una prueba revela un fallo real de la app, déjalo con ticket.
- No cambies los flujos del CI (`.github/`).
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Cada prueba de interfaz tocada pasa tres veces seguidas.
- Los bancos de `qa/scripts` tocados en verde.
- La tabla de tiempos sale de corridas posteriores al PR #1716.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **`bash-variable-pegada.sh` ya estaba resuelto** en `origin/2.4` (`761dbe9ef8`): no se rehace.
- **Bandeja desde la notificación:** «el mismo techo que el resaltado» no arregla nada (ya esperaba 40 s frente a 30). Se retrasa la llegada
  fingida de 4 a 16 s, sin tocar la app.
- **«Pagar ahora»:** el 27-dic la semilla no choca; la rama de la alerta se prueba con un cambio temporal en la app, retirado después.
- **Tiempos del CI:** corridas 52208768852, 52050194831 y 52051873104: únicas verdes, con las dos tandas y #1716 dentro.
- **Commit y PR** sin firma de IA, como manda el repo.
