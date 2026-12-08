Yala
# Lote L22 · Vaciar datos sin duplicar gastos de grupo (2.4)
---
toca: Yala/Utils/DataWipeService.swift, Yala/App/Logic/RemoteWipeCutLogic.swift, Yala/Services/DraftService.swift, Yala/App/Views/Groups/FullModeActivationView.swift, YalaTests/LoteL22VaciarDatos/, YalaUITests/LoteL22VaciarDatos/, tickets/backlog/groups-detach-ledger-cannot-verify-conserved-drafts.md, tickets/done/groups-detach-ledger-cannot-verify-conserved-drafts.md, tickets/backlog/wipe-division-complement-can-be-bridged-twice.md, tickets/done/wipe-division-complement-can-be-bridged-twice.md, tickets/backlog/dormant-convergence-request-from-a-groups-only-wipe.md, tickets/done/dormant-convergence-request-from-a-groups-only-wipe.md, tickets/backlog/late-remote-wipe-infers-the-origin-converged-from-row-dates.md, tickets/done/late-remote-wipe-infers-the-origin-converged-from-row-dates.md, tickets/backlog/consecutive-wipes-whole-convergence-ignores-the-second-division.md, tickets/done/consecutive-wipes-whole-convergence-ignores-the-second-division.md, tickets/backlog/wipe-division-takeover-can-cross-a-late-origin-before-the-mirror.md, tickets/done/wipe-division-takeover-can-cross-a-late-origin-before-the-mirror.md, tickets/backlog/remote-wipe-signal-is-burned-even-when-the-session-ignores-it.md, tickets/done/remote-wipe-signal-is-burned-even-when-the-session-ignores-it.md, tickets/backlog/late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted.md, tickets/done/late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted.md, tickets/backlog/2026-12-08-lote-l22-vaciar-datos-2-4.md, tickets/done/2026-12-08-lote-l22-vaciar-datos-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l22-vaciar-datos-sin-duplicar-gasto-s3js
depende: Yala/destrabe-pr-1392-prueba-cierre-sesion-grupos-2-4
---

Lote L22 del roadmap de 2.4 (`docs/roadmap/2.4/README.md`, puesto 14): «Vaciar datos» sin duplicar ni perder gastos de grupo. Jürgen autorizó encolar lo que pueda ir (8-dic, 06:16 Lima) y pidió que este lote vaya después de su decisión sobre el PR #1392 (ya tomada: gana el PR). Mayoría de los casos inferida en lectura: multidispositivo, difícil de probar.

## Qué se pide (una sección por card en el PR; un PR y un cierre para todo el lote)
1. `tablero-tras-soltar-y-volver-a-asociar-tu-cuenta-6dru` · Tras soltar y volver a asociar tu cuenta de grupos, borrar un borrador conservado deja el gasto del grupo sin su movimiento. Ticket `groups-detach-ledger-cannot-verify-conserved-drafts`.
2. `tablero-tras-vaciar-datos-en-un-dispositivo-un-g-jwr8` · Tras vaciar datos en un dispositivo, un gasto de grupo puede salir dos veces en el otro con dos borradores. Ticket `wipe-division-complement-can-be-bridged-twice`.
3. `tablero-tras-vaciar-los-datos-en-solo-grupos-y-r-841m` · Tras vaciar los datos en solo-grupos y restaurar, un cobro de grupo ya aprobado puede volver a pedir cuenta y contar doble. Ticket `dormant-convergence-request-from-a-groups-only-wipe`.
4. `tablero-tras-vaciar-los-datos-en-un-dispositivo-cu6r` · Tras vaciar los datos en un dispositivo, algunos gastos de grupo pueden salir dos veces en otro, con dos borradores en la Bandeja. Ticket `late-remote-wipe-infers-the-origin-converged-from-row-dates`.
5. `tablero-vaciar-los-datos-en-dos-dispositivos-seg-bvlb` · Vaciar los datos en dos dispositivos seguidos puede duplicar gastos de grupo en tus cuentas. Ticket `consecutive-wipes-whole-convergence-ignores-the-second-division`.
6. `tablero-si-el-dispositivo-que-vacio-repone-justo-38o7` · Si el dispositivo que vació repone justo cuando el otro deja de esperarle, un gasto o un pago de grupo sale dos veces. Ticket `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror`.
7. `tablero-si-llega-vaciar-datos-desde-otro-disposi-mymh` · Si llega «Vaciar datos» desde otro dispositivo mientras este cambia de modo, la señal se pierde para siempre y este nunca se vacía. Ticket `remote-wipe-signal-is-burned-even-when-the-session-ignores-it`.
8. `tablero-un-gasto-apuntado-sin-red-despues-de-vac-qq6z` · Un gasto apuntado sin red después de vaciar los datos en otro dispositivo puede quedarse sin su cuenta o su etiqueta. Ticket `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted`.
- Ningún arreglo borra ni recalcula movimientos que la persona ya aprobó sin dejar rastro: si para arreglar un caso hay que borrar o rehacer un registro suyo, no lo decidas tú; mídelo, deja el caso en su ticket con opciones y anótalo en el cierre para Jürgen.
- Si un caso solo se reproduce con dos dispositivos, pruébalo con dos simuladores en la Max (permiso dado) o con un arnés de pruebas unitarias que simule el segundo; nunca con el iPhone 14.
- Hecha cuando: cada card tiene su prueba con mutante en `YalaTests/LoteL22VaciarDatos/` o queda medida con opciones en su ticket.
## Gate después del PR #1392
Esta sesión va detrás del destrabe del PR #1392 (dinero de grupos, cierre de sesión). Arranca sobre `origin/2.4`, sin esperar. Justo antes del gate, mira si el PR #1392 sigue en CI: si sigue, espera a que entre y rebasa una sola vez sobre `origin/2.4`, con el simulador apagado. Si `2.4` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- El iPhone 14 de QA NO se usa en este encargo: tiene la cuenta REAL de Jürgen con TestFlight y aquí hay grupos de por medio (en ese teléfono nunca se crea nada en Compartido ni en grupos, no se modifican datos existentes, no se cierra sesión, no se restaura ni se reinstala TestFlight). Todo va en simulador.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Textos: reutiliza los que ya existen. Si hace falta uno nuevo, `BLOQUEANTE:` con el texto propuesto.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar» (y «Lección», si aplica).
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi por la sesión; lo vital se habría preguntado)

Medido sobre `origin/2.4` (66218604e) el 2026-12-08. Los tickets son de septiembre-octubre y el código se movió mucho.

1. **Base**: el worktree nació en `origin/2.3.1`; el encargo dice `2.4` y `origin/2.4` existe (37 commits por delante, contiene 2.3.1). Rama reapuntada a `origin/2.4`; PR contra `2.4`.
2. **Card 2 (complemento puenteado dos veces)**: lo que el ticket pedía decidir —que aprobar compruebe si el gasto ya tiene pata real— ya lo hizo la card 9o4n (`DraftService.hasRealLeg` → `groupExpenseAlreadyRegistered`), y el préstamo repetido lo quita la limpieza de sobrantes (`GroupBridgeLeftoverLogic`, 9-nov). Se fija con prueba del escenario del vaciado y se cierra el ticket enlazando ese trabajo.
3. **Card 6 (relevo de 72 h que se cruza)**: el dinero doble lo cierra ya la marca de aprobación de la liquidación (`ensureSettlementNotAlreadyApproved`) y, en gastos, 9o4n. Queda la pata virtual repetida de una liquidación hasta su siguiente re-puente (saldo de la cuenta «Grupos»), que exige tocar `GroupTransactionBridge`/`AppBootstrapper` (fuera del `toca:`). Prueba del dinero + ticket abierto con opciones.
4. **Card 5 (dos vaciados seguidos)**: se arregla. La entera que pidió un BORRADO cede ante el reparto de un vaciado posterior: al procesar la señal en el orden normal se convierte en una petición «con exclusión vacía» (repone lo mismo que la entera, `convergeIfPending` no distingue), que el reparto, al llegar, sustituye por la suya. Si el reparto no llega nunca, sigue reponiendo todo: no se pierde nada. La entera del RESTAURAR de la activación no se toca: `FullModeActivationView` la marca (`GroupsWholeConvergenceOrigin`). Marca vieja ⇒ comportamiento de hoy (falla hacia lo seguro). Cabe en `DataWipeService` + `FullModeActivationView`, sin salir del `toca:`.
5. **Card 3 (petición dormida de solo-grupos)**: NO se aplica la recomendación del triage (retirar la de liquidaciones al restaurar): medido, perdería las patas de las liquidaciones puenteadas durante la etapa solo-grupos, que no están en el corpus de iCloud y solo vuelven por esa petición. El dinero doble que describe lo frena ya la marca de aprobación. Ticket abierto con opciones para Jürgen. El cierre de sesión tampoco se toca: `removeUserPreferenceKeys` corre también dentro de «Vaciar datos» y se llevaría las peticiones recién puestas.
6. **Cards 1, 4, 7, 8**: decisión de producto o de schema pendiente (1: campo con deploy coordinado; 4: sello en el KV vs dejarlo; 7: depende del hermano `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`, abierto; 8: «Vaciar datos» gana vs resucitar). Se miden de nuevo y quedan con opciones en su ticket; no se inventa la decisión.
7. **Tickets**: cierra (backlog → done) el que queda resuelto (2 y 5); los demás siguen en backlog con «Medido 2026-12-08». Ticket del lote en `tickets/done/`.
8. **Pruebas**: unitarias en `YalaTests/LoteL22VaciarDatos/`, cada una con su mutante. Sin XCUITest nuevo (no hay cambio visible); el gate corre los del área.
9. **PR #1392**: sigue abierto; toca `GroupsAssociationDetach.swift`, que este lote no toca. Rebase único antes del gate.
