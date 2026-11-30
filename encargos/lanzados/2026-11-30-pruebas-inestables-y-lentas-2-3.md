Yala
# Pruebas de 2.3 estables y rápidas: eco de Grupos, Dividir una boleta, etiquetas, pagos y dólares
---
toca: YalaTests/Finde23GruposYMonitoreo/EcoDeGruposTests.swift,YalaUITests/DividirBoletaSinGrupo/DividirBoletaSinGrupoUITests.swift,YalaUITests/Flows/TransactionFormDecided02BUITests.swift,YalaTests/PruebasInestablesYLentas23/,YalaUITests/PruebasInestablesYLentas23/,tickets/backlog/2026-11-30-pruebas-inestables-y-lentas-2-3.md,tickets/done/2026-11-30-pruebas-inestables-y-lentas-2-3.md,YalaTests/EficienciaMemoriaPorVuelta/MemoriaPorCicloTests.swift,Yala/Services/CloudSync/Groups/GroupsSyncClient.swift,Yala/App/Views/DividirBoleta/DividirBoletaModel.swift
esfuerzo: medium
cierre: cierra-sola
pruebas-ui: si
depende: Yala/testflight-2-3-build-13
---

Pedido de Jürgen (30-nov, 06:23 Lima): revisar los hallazgos de las sesiones del 29-nov y encolarlos después de la subida a TestFlight de la build 13. Este es el lote de pruebas inestables y lentas de 2.3 (cinco tareas, regla de lotes de Yala).

## Contexto
- Rama base `origin/2.3`. Cuando arranques ya deberían estar mergeados el PR de estabilidad de pruebas y gate (conserje por fichero, centinela con `timeout`), el de resumen con aproximados (arregló un conteo de tarjetas en `DividirBoletaSinGrupoUITests`) y el arreglo de las pruebas en rojo antes de la build 13. Lee primero sus tickets en `tickets/done/` (`2026-11-29-estabilidad-pruebas-y-gate.md`, `2026-11-29-ci-rojo-2-3-antes-build-13.md` y el del resumen con aproximados) y descarta lo que ya quedó arreglado, dejando la evidencia en el ticket.
- Ninguno de estos puntos tiene card en el tablero: crea la card del lote y el ticket.

## Qué se pide
1. **Eco de gastos de Grupos inestable:** `YalaTests/Finde23GruposYMonitoreo/EcoDeGruposTests.swift`, caso `echoOfAnOwnExpense_isApplied_butNeitherNotifiesNorBridgesAgain`, cayó 1 de 4 corridas enteras de `YalaTests` y pasó en las otras 3. Busca la causa (orden, estado compartido, reloj, concurrencia) y arréglala por su causa.
2. **Dividir una boleta sin grupo cuenta 2 tarjetas según el orden:** en `DividirBoletaSinGrupoUITests`, el caso de división por igual (`test_groups_equalSplit_noNewGroup`) contó 2 tarjetas de grupo en vez de 1 dentro de la tanda de interfaz y solo pasa. El PR del resumen con aproximados ya cambió el conteo (`settledCount`): verifica primero si sigue inestable corriendo la tanda en el orden del CI; si ya no, anótalo y sigue.
3. **Reparto por líneas que se colgó:** en la misma clase, `test_personal_byLines_payerAndImage_andMyShareToInbox` se colgó una vez esperando a que la app quedara quieta en una 4.ª repetición. Reprodúcelo (varias repeticiones) y quita la espera de reposo que no hace falta o su causa en la app si es chica y clara.
4. **Dos pruebas muy lentas:** una de etiquetas tarda ~12,5 min y la del editor de pagos ~390 s. Identifícalas con los tiempos de la última corrida completa del CI de 2.3 (`gh run list --branch 2.3`, `gh run view --log`) o del `.xcresult`, y bájalas sin perder lo que prueban (siembra directa, enlace interno `-uitest-deeplink` en vez de navegar, menos esperas de 60 s por paso).
5. **La prueba de la cuenta en dólares tarda 506 s:** `YalaUITests/Flows/TransactionFormDecided02BUITests.swift`, `test_dollarAccount_showsTheEquivalenceAndTheRate`. Desde que se toca el monto la app no llega a reposo y XCUITest espera 60 s por paso. Hay un hallazgo relacionado: en el iPhone SE, Nuevo registro con el teclado abierto se repinta sin parar (81 fotogramas en 8 s). Mide si la causa es de la app; si el arreglo es chico y claro, hazlo (pide permiso por `consulta-bot` para el archivo de la app); si no, card de bug de 2.3 y que la prueba no dependa de ese reposo.
- Arregla cada punto por su causa: nada de subir timeouts a ciegas ni de desactivar pruebas. Una prueba solo se marca inestable con su motivo documentado en el ticket.
- Los archivos que haga falta tocar fuera de `toca:` (la prueba de etiquetas, la del editor de pagos, ayudantes de `YalaUITests/Support/` o de la app): antes mira con `mirar` y `gh pr list --base 2.3` que ninguna sesión viva ni PR abierto los toque y pide permiso con `consulta-bot` diciendo qué archivos y por qué. Pruebas nuevas en `YalaTests/PruebasInestablesYLentas23/` o `YalaUITests/PruebasInestablesYLentas23/`.
- **Pruébate sola** según `/barrido-qa`: simulador y pruebas; nada de esto pide el iPhone real. Para declarar estable una prueba, al menos 5 corridas seguidas en verde (y la suite entera una vez).
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance.
  - No compiles iOS en paralelo con otra sesión en la misma máquina si la carga pasa los núcleos.
  (Las repeticiones para medir inestabilidad de las pruebas unitarias no cuentan en ese tope; las de interfaz sí.)
- Pipeline serial: limpiar (sims muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados), build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagar y borrar ese simulador. En la Mini, un solo simulador. En la Max puedes usar un segundo simulador si otra sesión ya usa uno (tope 2), o el iPhone 14 conectado por DeviceMCP (si sale «el iPhone 14 está ocupado por …», sigue con un simulador, no reintentes en bucle).
- Dependencias: arrancas sobre `origin/2.3` sin esperar CI; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Qué NO hay que tocar
- Solo lo de `toca:` o lo autorizado con `consulta-bot`. Nada de producción ni TestFlight. No cambies `.github/workflows/` sin permiso por `consulta-bot`.
- No saltes ni desactives pruebas para conseguir el verde.
- Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- Ticket con cada punto: causa, arreglo, tiempos antes y después y número de corridas seguidas en verde.
- El eco de Grupos y los dos casos de Dividir una boleta pasan 5 de 5 seguidos; las tres pruebas lentas bajan de forma medible (tiempo antes y después en el ticket).
- Card del lote a done.
- Un PR contra 2.3 con auto-merge activado. Regla de Yala: no cierres hasta ver tu PR mergeado en 2.3; si hay conflicto o el CI falla, arréglalo tú (rebase o fix) y vuelve a esperar.
- Cierre por modo (fijo al arrancar, hora Lima: nocturno 20:00–05:30, semiautónomo 05:30–20:00). En semi, lo vital se pregunta a Jürgen con la sesión viva y, si queda completo, cierra sola. En nocturno, lo vital va a checkpoint recuperable con card «Espera decisión» para Jürgen, sin mergear lo incompleto ni `/cerrar-total`. Lo menor y reversible lo decides tú y lo anotas. Si la pregunta bloquea, márcala con `BLOQUEANTE:` en «Necesita de ti».
- Informe de cierre con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con motivo o «Nada». Todo en español neutro latinoamericano. Apaga y borra los simuladores que encendiste. Si el trabajo queda completo, termina con `/cerrar-total`.

## Añadido 30-nov 11:05 Lima: rojo real en 2.3
- Tras el merge del barrido QA en 2.3 (run https://github.com/jur211296/Yala/actions/runs/46439848241), la tanda 3 de unit tests quedó en rojo por `YalaTests/MemoriaPorCicloTests/recargasDelPanel_noHacenCrecerLaMemoria()` y la tanda 1 se cortó por tiempo. Diagnostica si es un fallo real (fuga de memoria del Panel) o un test inestable en el runner de CI. Si es real, arregla la fuga. Si es inestable, estabilízalo sin quitarle la garantía. Deja 2.3 en verde con un run completo de unit tests como evidencia.
- Si la causa es una fuga real en código de la app fuera de este `toca`, no lo toques aquí: documéntala con su card y ticket, y déjala en el cierre como pendiente prioritario.
- Ojo: el PR abierto hacia 2.3 «"≈" en el Resumen y Planificación… y un ciclo de la nube que no recarga el Panel» (rama encargo/2026-11-29-resumen-aproximados-y-estabilidad) puede ser justo el arreglo de este test de memoria del Panel. Antes de tocar nada, revisa si ya se mergeó o si lo arregla, para no duplicar trabajo.

## Paso 0 — decisiones (resueltas en semi, sin esperar salvo lo marcado)

1. **Eco de Grupos.** Causa medida: `GroupPageEchoTally.millis` suma 10 µs antes de truncar; el teléfono sube la fecha truncada sin margen ⇒ ~1 % de las horas locales (último 1 % del milisegundo) leen «cambiado». Arreglo en la app (`GroupsSyncClient.swift`, fuera del `toca`): **permiso pedido por consulta-bot**; mientras, la prueba fija su hora (regla `ahora-fijo-en-pruebas`) y gana un caso en el borde del milisegundo.
2. **Memoria del Panel (rojo de 2.3).** Medido en el CI: 5 rojos en 23 corridas, Panel y Spotlight, casi siempre rescatado al repetirlo solo ⇒ instrumento ruidoso, no fuga (el iPhone midió estable). Se estabiliza sin quitarle la garantía; si al medir aparece fuga real en la app, card + ticket y pendiente prioritario.
3. **Dividir una boleta** (2 casos): primero medir si sigue inestable en el orden del CI; si no, se anota y se sigue.
4. **Pruebas lentas** (etiquetas, editor de pagos, cuenta en dólares): se identifican por sus tiempos; se bajan sin perder lo que prueban. Archivos fuera del `toca` ⇒ permiso por consulta-bot con la lista.
5. Ninguna prueba se desactiva ni se marca inestable sin motivo en el ticket. Presupuesto de interfaz: 30 min.
- **Permiso recibido (30-nov):** Jürgen aprueba arreglar `GroupPageEchoTally.millis` en `GroupsSyncClient.swift` en este mismo PR; el `toca` suma solo ese archivo.
- **Segundo permiso (30-nov):** Jürgen autoriza `DividirBoletaModel.swift`, solo `DividirBoletaRenderProbeView` (DEBUG). Medir antes y después del tiempo de la revisión.
