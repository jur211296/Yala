Yala
# L24a · Grupos: arreglar el dinero que se duplica o se pierde (liquidaciones, saldos, desasociar, cambios sin subir y cierre de sesión) (2.4)
---
toca: Yala/Services/Groups/GroupTransactionBridge.swift, Yala/Services/Groups/GroupBalanceService.swift, Yala/Services/Groups/GroupsAssociationDetach.swift, Yala/Services/CloudSync/GroupsAccountAssociation.swift, Yala/App/Views/Settings/GroupsAssociationSection.swift, Yala/App/Logic/GroupsAssociationLogic.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Services/CloudSync/Groups/GroupSyncOutbox.swift, Yala/App/Logic/GroupsOutboxOwnershipLogic.swift, Yala/Services/CloudSync/CloudSessionSignOut.swift, YalaTests/LoteL24aGruposDinero/, capturas/2026-12-07-l24a-grupos-dinero-2-4/, tickets/backlog/2026-12-07-lote-l24a-grupos-dinero-2-4.md, tickets/done/2026-12-07-lote-l24a-grupos-dinero-2-4.md, tickets/backlog/settlement-amount-change-notice-on-a-build-before-the-approval-mark.md, tickets/done/settlement-amount-change-notice-on-a-build-before-the-approval-mark.md, tickets/backlog/association-read-writes-defaults-from-a-view-body.md, tickets/done/association-read-writes-defaults-from-a-view-body.md, tickets/backlog/group-balance-service-shares-not-deduped.md, tickets/done/group-balance-service-shares-not-deduped.md, tickets/backlog/bridge-virtual-only-currency-mismatch-is-silent.md, tickets/done/bridge-virtual-only-currency-mismatch-is-silent.md, tickets/backlog/detach-second-pass-replaces-the-conserved-ledger.md, tickets/done/detach-second-pass-replaces-the-conserved-ledger.md, tickets/backlog/groups-outbox-rows-without-a-provable-owner-never-upload.md, tickets/done/groups-outbox-rows-without-a-provable-owner-never-upload.md, tickets/backlog/private-sign-out-misses-group-edits-made-during-the-icloud-wait.md, tickets/done/private-sign-out-misses-group-edits-made-during-the-icloud-wait.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l24a-grupos-dinero-que-se-duplica-o-wr9x
---

Pedido de Jürgen (7-dic, 20:52 Lima): autoriza encolar para 2.4, en este orden, el lote de arreglos del barrido final, L06 (cuarentena del CI) y L24a (dinero de grupos). Este es el tercero. Es el primer lote de 2.4 en la parte «Graves: dinero y datos» del roadmap (`docs/roadmap/2.4/README.md`, puesto 13). Es trabajo pesado y multidispositivo, difícil de probar: conviene la Max. 2.3.1 (5) está en revisión de Apple (tag `v2.3.1`).

Un solo PR para las 7 cards. Card paraguas y cards que cubre (enlaza las ocho al PR):
- `tablero-lote-l24a-grupos-dinero-que-se-duplica-o-wr9x` (paraguas)
1. `tablero-con-un-segundo-dispositivo-sin-actualiza-sknd` · Con un segundo dispositivo sin actualizar, aprobar allí el aviso de importe cambiado de una liquidación suma el pago dos veces. Ticket `tickets/backlog/settlement-amount-change-notice-on-a-build-before-the-approval-mark.md` (`GroupTransactionBridge.reconcileAmountChangeNotices`).
2. `tablero-leer-la-cuenta-de-grupos-asociada-borra-ajjb` · Leer la cuenta de Grupos asociada borra preferencias si el dato está corrupto, y esa lectura corre en cada pintado de Ajustes. Ticket `tickets/backlog/association-read-writes-defaults-from-a-view-body.md` (`GroupsAccountAssociation.readLocal()`).
3. `tablero-si-un-reparto-de-un-gasto-de-grupo-llega-g4h4` · Si un reparto de un gasto de grupo llega repetido, Balances muestra el doble de lo que cada uno debe. Ticket `tickets/backlog/group-balance-service-shares-not-deduped.md` (`GroupBalanceService.calculateBalances` y `rawDebts`).
4. `tablero-un-gasto-de-grupo-que-cambia-de-divisa-d-zboe` · Un gasto de grupo que cambia de divisa deja tu movimiento con el importe viejo, sin aviso, si el puente está apagado. Ticket `tickets/backlog/bridge-virtual-only-currency-mismatch-is-silent.md` (`bridgeVirtualOnly`).
5. `tablero-repetir-desasociar-tras-un-fallo-puede-d-pdau` · Repetir «Desasociar» tras un fallo puede duplicar en tu Panel los gastos de grupo que conservaste. Ticket `tickets/backlog/detach-second-pass-replaces-the-conserved-ledger.md` (`GroupsDetachedBridgeLedger.record`).
6. `tablero-un-cambio-de-grupo-apuntado-sin-sesion-a-ndi9` · Un cambio de grupo apuntado sin sesión antes de actualizar no se sube nunca, y al cerrar sesión Yala dice que es de otra cuenta. Ticket `tickets/backlog/groups-outbox-rows-without-a-provable-owner-never-upload.md` (`GroupsSyncClient.adoptOwnersForUnownedRows`, `pushPending`).
7. `tablero-un-gasto-de-grupo-apuntado-mientras-el-c-z4fw` · Un gasto de grupo apuntado mientras el cierre de la sesión privada espera a iCloud se borra sin aviso. Ticket `tickets/backlog/private-sign-out-misses-group-edits-made-during-the-icloud-wait.md` (`CloudSessionSignOut.armAfterCredentials`).

Antes de empezar: lee cada ticket y el roadmap. Mira en `git log origin/2.4` y en los PR mergeados recientes si alguna de las 7 ya está hecha. Si lo está, no la repitas: enlaza el PR en su card y anótalo en el cierre. Varias están marcadas «inferida, sin reproducir»: primero reprodúcela con una prueba que caiga sin el arreglo; si no se reproduce, dilo y deja la card con lo medido.

## Qué se pide
- Para cada card: reproducir, arreglar la causa y dejar una prueba que caiga sin el arreglo (mutante) en `YalaTests/LoteL24aGruposDinero/`.
- En la 6, la regla de hoy es «retener gana a reatribuir»: no subas a una cuenta un cambio cuyo dueño no se puede probar. Si la salida correcta es preguntar al usuario o cambiar esa regla, es una decisión vital: para y pregunta.
- En la 2, leer la asociación no debe escribir ni borrar preferencias, tampoco desde el body de Ajustes.

## Decisión vital: datos de grupos, esquema o producción
Si un arreglo cambiaría datos de grupos que ya tienen los usuarios (reatribuir, borrar, fusionar o recalcular movimientos o saldos existentes), o necesita un cambio de esquema de CloudKit o un despliegue en producción (CloudKit, Supabase, Worker, gateway), **para y pregunta** con `BLOQUEANTE:` y las opciones. No lo asumas ni lo apliques. Los despliegues los hace Dan.

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI. Commits y PR van sin firma de IA.
- `CloudSessionSignOut.swift`: el lote de arreglos del barrido (cerrar sesión en «Quitando tus datos») no lo toca, pero si lo necesitas, haz el cambio mínimo y anótalo.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2. Tienes permiso para un segundo simulador (solo en la Max) o para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador).
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error. El iPhone personal de Jürgen no se usa nunca.
- Si cambian textos, van en los 16 archivos de idioma (10 idiomas y sus variantes regionales) de la tabla que corresponda; si hace falta una tabla fuera del `toca:`, `BLOQUEANTE:`.
- Si algo visible cambia, guarda capturas antes y después en `capturas/2026-12-07-l24a-grupos-dinero-2-4/`.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas.
- Ticket del lote por archivo en backlog, que pasa a done al cerrar; los tickets de las cards pasan a done si quedan resueltos. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario: por cada card, qué pasaba, qué pasa ahora y si se reprodujo.
- Secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», si aplica.
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Card sknd (aviso de importe de liquidación en un build viejo) → no se arregla en este lote; queda medida.**
Por qué: el aviso sin cuenta (lo que pide el ticket) exige tocar `InboxDraft.hasAllRequiredFields`, `InboxDraftRowView` y `SettlementAmountChangeNoticeTests`, fuera del `toca:`; sin ellos la fila del aviso se pinta «incompleta» en el build nuevo. Alternativa descartada: quitar la categoría (mismo problema) o tocar avisos ya creados (dato de usuario).

**D2 · Card ajjb (leer la cuenta de Grupos asociada borra la preferencia) → `readLocal()` pasa a lectura pura: un espejo ilegible se trata como ausente y no se borra.**
Por qué: la escritura (`writeLocal`) lo sobrescribe y `clear` lo retira; leer no tiene por qué escribir. Se invierte el aserto de `GroupsAccountAssociationTests.espejoCorrupto` (fuera del `toca:`, decisión menor y reversible).

**D3 · Card g4h4 (repartos duplicados) → `GroupBalanceService` desduplica los repartos por `id` antes de agrupar, igual que ya hace con los gastos.**
Por qué: es la causa; se calcula al leer, no se toca ningún dato guardado.

**D4 · Card zboe (cambio de divisa en el camino virtual) → no se arregla; queda medida leyendo el código (sin reproducir en test: la prueba que pide el ticket fija una decisión que aún no está tomada).**
Por qué: la única salida coherente (borrar el registro real y dejar un borrador, como `bridgeExpense`) contradice la decisión escrita de conservar el registro con el puente apagado, y borra un movimiento del usuario: regla BLOQUEANTE del encargo. Alternativa descartada: conservar y solo avisar (el borrador duplicaría el registro al aprobarse).

**D5 · Card pdau (segundo desasociar) → `GroupsDetachedBridgeLedger.record` suma con el mismo `sub` y reemplaza con otro.**
Por qué: es lo que pide el ticket; solo cambia un libro de `UserDefaults`, no movimientos.

**D6 · Card ndi9 (cambios sin dueño probado) → sin cambio de código; queda medida.**
Por qué: las dos salidas del ticket (un gesto «estos cambios son míos» o una prueba de dueño nueva) son preguntar al usuario o cambiar la regla «retener gana a reatribuir»: el encargo lo marca como decisión vital. El canario que pide medir la población vive en `MetricsService`, fuera del `toca:`.

**D7 · Card z4fw (gasto de grupo apuntado durante la espera final del cierre privado) → el recuento de la pérdida de grupos de la celda C lee además el History de Grupos, sin escribir, cuando una captura de ese mismo gesto terminó (`groupsCapturedForThisExit`); así el recuento pegado al arm ve lo apuntado durante la espera de iCloud.**
Por qué: capturar ahí no se puede (el canal ya se desmontó y el drain reescribiría el espejo purgado); tras una captura completa la ventana del History solo contiene lo apuntado después, así que no cuenta de más. Lo encontrado entra en el aviso de siempre («solo se suben con la sesión»), con su salida de perderlos. Residual aceptado: al aceptar y retomar, la captura de `finalize` convierte esos cambios en filas y el aviso puede salir una segunda vez.
