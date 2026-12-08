Yala
# Grupos 2.4: aviso de importe sin cuenta, divisa con el puente apagado y canario de cambios sin dueño
---
toca: Yala/Services/Groups/GroupTransactionBridge.swift, Yala/Models/InboxDraft.swift, Yala/App/Views/Inbox/InboxDraftRowView.swift, Yala/Services/Metrics/MetricsService.swift, YalaTests/SettlementAmountChangeNoticeTests.swift, YalaTests/GruposDecisiones8Dic/, YalaUITests/GruposDecisiones8Dic/, capturas/2026-12-08-grupos-decisiones-2-4/, tickets/backlog/settlement-amount-change-notice-on-a-build-before-the-approval-mark.md, tickets/done/settlement-amount-change-notice-on-a-build-before-the-approval-mark.md, tickets/backlog/bridge-virtual-only-currency-mismatch-is-silent.md, tickets/done/bridge-virtual-only-currency-mismatch-is-silent.md, tickets/backlog/groups-outbox-rows-without-a-provable-owner-never-upload.md, tickets/done/groups-outbox-rows-without-a-provable-owner-never-upload.md, tickets/backlog/settlement-amount-change-notice-archived-row-reads-as-a-rejected-payment.md, tickets/done/settlement-amount-change-notice-archived-row-reads-as-a-rejected-payment.md
esfuerzo: high
cierre: cierra-sola
card: tablero-grupos-2-4-aviso-de-importe-sin-cuenta-d-vl9m
depende: Yala/destrabe-pr-1392-prueba-cierre-sesion-grupos-2-4
---

Decisiones de Jürgen (8-dic, 06:16 Lima, «lo recomendado») sobre las tres cards que dejó el lote L24a (PR #1392), más un arreglo chico del mismo aviso. Un solo lote de Grupos, un PR y un cierre.

## Qué se pide
1. `tablero-con-un-segundo-dispositivo-sin-actualiza-sknd` · **Opción A (la recomendada en su ticket)**: el aviso de «el importe cambió» de una liquidación se crea SIN cuenta ni subcategoría, para que un iPhone que sigue en 2.0.4 (sin `groupSettlementAlreadyRegistered`) no lo pueda aprobar sin elegir cuenta a mano. La fila y la hoja ya leen la cuenta por la marca. Toca `GroupTransactionBridge.reconcileAmountChangeNotices`, `InboxDraft.hasAllRequiredFields` (para que en el build nuevo la fila no salga «incompleta»), `InboxDraftRowView` y `SettlementAmountChangeNoticeTests`. Ticket `settlement-amount-change-notice-on-a-build-before-the-approval-mark`.
2. `tablero-un-gasto-de-grupo-que-cambia-de-divisa-d-zboe` · **Opción B**: con el puente apagado, si un gasto de grupo cambia de divisa, se CONSERVA tu registro (no se borra ni se recalcula), no se crea la pata virtual en la divisa nueva (el neto no puede mezclar dos divisas) y se deja un aviso en la Bandeja para que lo revises a mano. La card no marcaba recomendada; se eligió B por ser la que no toca un registro que aceptaste y respeta la regla escrita del puente apagado. Reutiliza un tipo de aviso que ya exista en la Bandeja (por ejemplo, el de `.currencyChanged`) y sus textos; si hace falta un tipo o texto nuevo, `BLOQUEANTE:` con la propuesta. Ticket `bridge-virtual-only-currency-mismatch-is-silent`. Prueba con una `TransactionItem` real superviviente cuya divisa no casa.
3. `tablero-un-cambio-de-grupo-apuntado-sin-sesion-a-ndi9` · **Opción A**: solo el canario. Contar cuántos teléfonos tienen filas de `GroupSyncOutbox` sin dueño probado (las que `adoptOwnersForUnownedRows` no explica), en `MetricsService`, sin datos personales ni importes, solo el recuento. NO cambies la regla «retener gana a reatribuir» ni subas esas filas. La card no marcaba recomendada; se eligió A porque no cambia nada para la persona y da el número para decidir. Ticket `groups-outbox-rows-without-a-provable-owner-never-upload` (queda abierto con el canario puesto; pasa a «espera decisión» de Jürgen cuando haya número).
4. `tablero-en-archivados-el-aviso-de-una-liquidacio-yrlb` · En Archivados, el aviso de una liquidación que dejé con su importe anterior parece un pago que rechacé: `InboxDraftRowView.settlementAmountChangeDetail` solo mira `status == .pending`. Que el archivado diga lo que pasó, con los textos que ya existen. Ticket `settlement-amount-change-notice-archived-row-reads-as-a-rejected-payment`.
- Hecha cuando: cada punto tiene su prueba con mutante en `YalaTests/GruposDecisiones8Dic/` (el 3, la del canario), y capturas antes y después de la fila del aviso (puntos 1 y 4) en `capturas/2026-12-08-grupos-decisiones-2-4/`.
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

## Paso 0 — decisiones (resueltas en autónomo (bypass), salvo las dos ampliaciones que contestó Frank)

1. **Base del PR.** `2.4`, como dice el encargo: medido con `git ls-remote`, la rama existe otra vez y HEAD es su punta (el `CLAUDE.md` aún dice que se borró el 6-dic; está desfasado).
2. **Punto 1, opción A (confirmada por Frank).** El aviso nace sin cuenta ni subcategoría; uno pendiente de antes las pierde en la siguiente pasada. `hasAllRequiredFields` lo da por completo; `isReadyToApprove` sigue en falso (es lo que un build anterior a la marca leería). La fila y la hoja leen cuenta, categoría e icono por la marca (`InboxDraft.settlementAmountChangeTarget(in:)`). `needsUserInput` sigue vacío. Ampliación del `toca:`: `GroupSettlementAmountChangeSheet.swift` (autorizada).
3. **Punto 2, opción B.** Puente apagado + divisa cambiada: se conserva el registro real sin tocarlo, se borra la pata clasificable si la había, no nace la pata «te deben» en la divisa nueva y se crea el aviso `.currencyChanged` con `createDraftCaseA` (textos existentes). Vale para el Caso A y el Caso B: los dos pasan por `bridgeVirtualOnly`.
4. **Punto 3, opción A.** Canario `groupsOutboxRowsWithoutProvenOwner` (valor = filas, detalle = tramo, una vez por proceso, solo si hay filas) llamado justo después de `adoptOwnersForUnownedRows` en `performDrain`. Ampliación del `toca:`: una línea en `GroupsSyncClient.swift` (autorizada por Frank). El ticket sigue abierto, en «espera decisión».
5. **Punto 4.** En Archivados, la segunda línea del aviso rechazado es «Cambió el monto · <cuenta> · tienes <importe>», con textos existentes; sin transacción que leer, solo «Cambió el monto». El icono de la X roja no se toca.
6. **Textos.** Ninguno nuevo.
