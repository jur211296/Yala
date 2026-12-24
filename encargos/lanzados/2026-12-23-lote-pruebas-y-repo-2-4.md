Yala
# Lote de pruebas y repo 2.4: cinco pruebas que fallan sin fallo en la app, el índice de decisiones y la rama subida sola
---
card: YAL-733
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
depende: Yala/lote-chico-conciliacion-bandeja
toca: YalaUITests/Flows/AdaptiveNavigationUITests.swift, YalaTests/GroupBridgeApproximateMarkTests.swift, YalaTests/Metrics/MetricsServiceTests.swift, scripts/indices/generar.py, scripts/indices/indices_test.sh, .claude/settings.json, tickets/backlog/uitest-switching-budgets-and-groups-below-the-mascot.md, tickets/done/lote-pruebas-y-repo-2-4.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día (t2559u: «ok si, antes del barrido»). Es la segunda de cuatro sesiones del cierre de 2.4: va después del lote chico de conciliación y Bandeja (YAL-732) y antes del barrido final (YAL-734) y del cierre con TestFlight (YAL-735).

## Contexto

Son hallazgos de cierres del 22 y 23-dic. Jürgen los mandó a un lote propio, antes del barrido de 2.4. En ninguno se vio un fallo en la app: fallan las pruebas o el repo.

## Qué hay que hacer

1. **Cambiar de presupuesto y cambiar de grupo** (`h-80a7fa73b5`): `AdaptiveNavigationUITests.test_switchingBudgets_showsTheNewBudgetsSpentAmount` («No se ve la fila 2 de presupuestos») y `test_switchingGroups_showsTheNewGroupsExpensesBalanceAndMembers` («No se ve la tarjeta de «Viaje a Oaxaca»») fallan en la 2.4 porque la burbuja de la mascota baja la lista y la fila queda bajo la barra de pestañas. La app se ve bien. Arregla las pruebas para que bajen la lista hasta la fila antes de tocarla (la de grupos ya arrastra, pero solo si la tarjeta existe en el árbol y la lista perezosa todavía no la creó). Ticket: `tickets/backlog/uitest-switching-budgets-and-groups-below-the-mascot.md`; muévelo a `tickets/done/` si queda resuelto.
2. **Marca «aproximado» en gastos de grupo** (`h-1c7fefb32f`): dos pruebas de `GroupBridgeApproximateMarkTests` fallan al correr la suite entera y pasan solas (visto en el PR #1678). Encuentra qué estado compartido las contamina (datos, preferencias, reloj, orden) y hazlas independientes.
3. **Métricas** (`h-7e64d92f81`): `MetricsServiceTests/sinStart_todoEsNoOp` falla siempre que el simulador guarda eventos de una apertura normal de Yala Dev (visto en el PR #1676). Haz que la prueba no dependa de lo que ya haya guardado el simulador, sin cambiar lo que hace la app.
4. **Índice de decisiones que se reordena solo** (`h-ffa6260096`): el generador del índice de decisiones (`scripts/indices/generar.py`) cambia el orden de las entradas del mismo día respecto al que hay en la 2.4; regenerarlo mueve decenas de líneas y agranda los conflictos. Haz que regenerar respete el orden existente (o un orden estable y determinista igual al de la 2.4) y agrega un control en `scripts/indices/indices_test.sh`. No reordenes `docs/DECISIONS.md` a mano.
5. **Rama subida sin orden** (`h-6c83a2e815`): en la sesión «Arreglo PR 1674 conflicto 1», la rama se subió sola a GitHub a las 02:32 (hora de Lima), antes de terminar las pruebas y sin que la sesión lo ordenara. El contenido era el correcto y no se encontró qué proceso lo hizo. Una pista: el hook `Stop` de `.claude/settings.json` del repo hace `git push origin HEAD` de los commits sin subir al terminar cada turno. Compruébalo con evidencia (configuración, registros, horas). Si es eso u otro proceso del repo, deja escrito qué es y, si conviene y es seguro, propón el ajuste sin cambiar el comportamiento de cierre de las sesiones sin dejarlo explicado. No toques la configuración de la casa fuera del repo.
6. Nota del trabajo en `tickets/done/lote-pruebas-y-repo-2-4.md`, con la causa de cada prueba y lo encontrado sobre la rama subida.

## Qué NO hay que tocar

- El comportamiento de la app para quien la usa, salvo lo mínimo imprescindible para que una prueba sea estable (y dicho en el cierre).
- La burbuja de la mascota en sí, salvo que la causa real esté ahí; en ese caso, cambio mínimo y explicado.
- `.github/workflows/` (la nocturna está en cola aparte), `gateway/`, `webapp/`, `Web/`.

## Cómo se sabe que está bien

Las cinco pruebas pasan dentro de la suite completa; regenerar el índice de decisiones no mueve líneas existentes y su control pasa; queda explicado con evidencia qué subió la rama. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Se toca la burbuja de la mascota?** No. La app se ve bien; la prueba baja la lista antes de tocar.
- **Marca «aproximado»: ¿limpiar los filtros compartidos o fijar la fecha?** Fijar la fecha. La causa medida es el reloj; limpiar filtros no la arreglaba, y ese cambio se retiró.
- **¿Se arregla el último segundo del día en la app?** No aquí: cambia el final de todos los períodos, también en los widgets. Queda en un ticket.
- **Métricas: ¿vaciar la cola real o comparar?** Comparar con lo que había. Vaciarla borraría datos del simulador.
- **¿Dónde se arregla el índice?** En `scripts/indexar_doc.py`, que es quien lo genera. Está fuera de `toca:`; el fichero que nombra el encargo no lo escribe.
- **¿Orden dentro del mismo día?** El que ya tiene el índice. Lo nuevo entra encima de lo que tiene debajo en el documento.
- **¿Se cambia el hook que sube la rama?** No. Cambia cómo guardan su trabajo todas las sesiones; queda propuesto en un ticket.
