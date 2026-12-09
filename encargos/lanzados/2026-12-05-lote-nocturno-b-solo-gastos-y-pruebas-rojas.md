Yala
# Solo gastos sin «-» y tres pruebas de interfaz rojas o frágiles: cuatro arreglos chicos de 2.3.1
---
esfuerzo: medium
cierre: cierra-sola
card: tablero-lote-nocturno-b-solo-gastos-y-pruebas-de-gmmz
toca: Yala/App/Views/Accounts/OrphanedRecordsSheet.swift, Yala/App/Views/Transactions/RecurringQuickSheet.swift, Yala/App/Logic/SoloGastosPulido/SoloGastosPulidoLogic.swift, YalaTests/SoloGastosPulido/, YalaTests/LoteNocturnoB/, YalaUITests/SignOutAndSameEmail/SignOutProgressScreenUITests.swift, Yala/App/Views/SignOut/SignOutProgressOverlay.swift, Yala/App/UITestHooks.swift, YalaUITests/Flows/ProductividadLote23UITests.swift, tickets/backlog/2026-12-03-solo-gastos-signo-en-huerfanos-y-recurrente.md, tickets/done/2026-12-03-solo-gastos-signo-en-huerfanos-y-recurrente.md, tickets/backlog/2026-12-04-signout-progress-screen-uitest-rojo-en-2-3-1.md, tickets/done/2026-12-04-signout-progress-screen-uitest-rojo-en-2-3-1.md, tickets/backlog/uitest-reset-keeps-the-sign-out-wipe-arm.md, tickets/done/uitest-reset-keeps-the-sign-out-wipe-arm.md, tickets/backlog/2026-12-04-prueba-de-chips-de-nuevo-registro-espera-la-fila.md, tickets/done/2026-12-04-prueba-de-chips-de-nuevo-registro-espera-la-fila.md, encargos/lanzados/2026-12-04-lote-nocturno-b-solo-gastos-y-pruebas-rojas.md
---

Pedido de Jürgen (4-dic, 22:27 Lima, mensaje t2259u): «Dale, en cola lo que recomiendes y revisa lo que creas que haya que revisar… no quiero perder la noche.» Es uno de tres lotes de la cola nocturna de Yala (detrás de la sesión de los tirones, que va primera y no se toca). Las tareas son las cards de 2.3.1 que siguen abiertas y no esperan decisión.

## Contexto
- Cuatro arreglos chicos de 2.3.1: uno de producto («Solo gastos») y tres de pruebas de interfaz (XCUITest) que fallan o pueden fallar. Ninguno está en los encargos de las sesiones vivas ni resuelto por un PR mergeado (revisado el 4-dic a las 22:40).
- **Esta sesión puede correr a la vez que `pulido-2-3-1-hallazgos`** (toca `CloudSignOutFlowLogic.swift` y `PrivateSignOutExportGateLogic.swift`, por la espera al cerrar sesión) y que la sesión de los tirones (`Yala/App/Logic/Rendimiento231/`, `Yala/Seed/DevSeedVolumenRegistros.swift`, `YalaTests/Rendimiento231/`, `docs/rendimiento-2-3-1/`). Tu `toca:` no pisa ninguno. Si la causa de la tarea 2 resultara estar en `CloudSignOutFlowLogic.swift` o `PrivateSignOutExportGateLogic.swift`, mira antes si el PR de esa sesión ya entró (`git log origin/2.3.1`); si entró, rebasa y toca el mínimo; si no, deja la tarea sin hacer y dilo.
- **Quedan fuera a propósito** tres cards de «Solo gastos» que esperan una decisión de producto de Jürgen: «Editar cuenta mantiene Otras divisas», «el aviso de cambio de divisa nombra el saldo» y «Primeros pasos sigue preguntando el saldo». No las toques ni muevas sus tickets.

## Qué se pide
1. **Solo gastos: dos sitios que aún pintan el «-»** (card `tablero-solo-gastos-dos-sitios-que-aun-pintan-el-7qth`). Con el modo «Solo gastos» el gasto no lleva «-». Quedan dos sitios fuera del alcance del lote E: la hoja de registros huérfanos de una cuenta (`OrphanedRecordsSheet`, línea ~146) y la cabecera de «Hacer recurrente» (`RecurringQuickSheet.amountText`). Pásalos por `SoloGastosPulidoLogic.shownAmount` y suma una prueba en `YalaTests/SoloGastosPulido/` (con el modo, ninguno enseña «-» en un gasto; sin el modo, igual que hoy).
2. **XCUITest rojo: no sale la pantalla «cerrando sesión»** (card `tablero-xcuitest-rojo-en-2-3-1-no-sale-la-pantal-b227`). `SignOutProgressScreenUITests.test_signOut_showsItsOwnScreen_andGivesAjustesBackWhenItStops` cae 3 de 3 en la línea 43 (`signout_progress_screen` no aparece en 5 s) en 2.3.1, sin relación con la recarga en caliente. Bisecta desde `7dc2f521e` (el commit que añadió la pantalla) y mira el video del `.xcresult`. Que pase 3 de 3, o, si es de verdad una regresión de la app, arréglala; si no se puede en poco, déjalo en cuarentena con motivo (según las reglas de cuarentena del CI).
3. **`-uitest-reset` no retira el borrado de cierre de sesión armado** (card `tablero-xcuitest-el-borrado-del-cierre-de-sesion-8v73`). Una prueba que arma `cloudSync.signOutWipeArmed` lo deja en los ajustes del simulador (`com.jurgenschmidt.yala.dev`) y entonces `InboundCaptureDrain` no drena nada: Apple Pay, Siri y los avisos del banco no llegan a la Bandeja en ninguna prueba posterior, sin error. Averigua qué prueba lo deja armado y haz que `-uitest-reset` lo retire (`UITestHooks.swift`; el comentario de la línea ~970 lo explica). Prueba: una que arma el borrado y otra que drena Apple Pay, en ese orden, pasan las dos. No cambies el comportamiento fuera del modo de pruebas.
4. **Prueba de chips de Nuevo registro sin esperar la fila** (card `tablero-la-prueba-de-chips-de-nuevo-registro-toc-epu1`). `ProductividadLote23UITests.test_newRecord_typingSuggestsPreviousDescriptions_andTappingFillsTheExactText` toca el chip justo después de escribir, sin `waitForSettledLayout(of: chip)`. Haz que espere, como `BandejaSugerenciasChipsUITests`.
5. **Un solo PR** contra `2.3.1`, en auto-merge, con un solo rebase sobre `origin/2.3.1` justo antes de empujar, y un ticket por tarea en `tickets/` (un archivo cada uno, en `backlog/` y `done/`, nunca el índice entero) con su card. **Cierra apenas el PR queda abierto con auto-merge y el CI en marcha. No esperes el merge** (decisión de Jürgen de hoy, t2255u): lo rojo o trabado lo recoge el destrabe de las 21:00. Todas las tareas son chicas: si una resulta grande, déjala sin hacer, explica por qué en el cierre y sigue con las demás.  Las tareas 1, 2 y 3 ya tienen ticket en `backlog/`; el de la tarea 4 no existe: créalo con el nombre del `toca:`.


## Qué NO hay que tocar
- Solo lo de `toca:`. No toques las tres cards de «Solo gastos» que esperan decisión de Jürgen, ni «Al entrar, el Panel se queda ~20 s en el esqueleto» (va en la sesión de los tirones).
- No cambies lógica de producto fuera de «Solo gastos» (tarea 1): las tareas 2 a 4 son de pruebas y del modo de pruebas, salvo que la bisección de la tarea 2 muestre una regresión real. No publiques nada ni subas a TestFlight.
- Sin firma de IA. Todo texto en español neutro latinoamericano.

## Cómo se sabe que está bien
- Con «Solo gastos», ninguno de los dos sitios enseña «-» en un gasto; sin el modo, igual que hoy; con prueba.
- `SignOutProgressScreenUITests` pasa 3 de 3, o está en cuarentena con su motivo; la causa está nombrada.
- Una prueba que arma el borrado y otra que drena Apple Pay, en ese orden, pasan las dos.
- La prueba de chips espera la fila antes de tocar.
- Cada ticket pasó a `done/` con su card al día; lo que no se hizo queda en `backlog/` con el motivo. El PR está abierto en auto-merge contra `2.3.1` y la sesión cerró sin esperar el merge.

## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.

## Cierre
- El informe de cierre va como artifact visual de Claude, no Markdown ni PDF. Lleva cada tarea con su resultado, capturas de antes y después si el cambio se ve (en las tareas de pruebas, el resultado de antes y después de cada caso).
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y, si hubo un error del bot, «Lección».
- Termina con /cerrar-total.
