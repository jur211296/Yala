---
id: dormant-convergence-request-from-a-groups-only-wipe
status: done
priority: low
area: "groups, onboarding"
created: 2026-09-27
card: tablero-tras-vaciar-los-datos-en-solo-grupos-y-r-841m
source: "review adversarial de `wipe-data-keeps-groups-but-drops-their-bridged-rows` (2026-09-27, lentes de momento y de dinero); inferido por lectura, NO reproducido"
updated: 2026-12-14
---

# La petición de convergencia de un «Vaciar datos» en solo-grupos queda dormida y la heredan caminos que no la pidieron

## El síntoma, en lenguaje de usuario

Ninguno visible casi nunca. En el peor caso: tras vaciar mis datos en solo-grupos y activar Yala completo con
«Restaurar», el Inbox me pide a qué cuenta llegó un cobro de grupo que ya había aprobado en mi vida anterior.

## Lo medido (2026-09-27, leyendo código)

- En solo-grupos la convergencia sale en su guard de sesión privada y deja las dos peticiones puestas hasta activar Yala
  completo. Es a propósito: sin ellas esas filas no vuelven nunca.
- **Restaurar**: `FullModeActivationView` pide solo `markPending()`, pero hereda la petición de liquidaciones. Si el
  import tarda más que la espera de quiescencia (30 s), una liquidación cuya pata restaurada aún no ha llegado se
  re-puentea (pata virtual y borrador); cuando llega la restaurada, la deduplicación ya corrió. Quedan dos patas virtuales
  y un borrador; aprobado, cuenta doble.
- **Cierre de sesión**: `removeUserPreferenceKeys` no nombra las dos keys y solo las retira el relevo de persona, así que
  una petición dormida sobrevive a un cierre y la consume la sesión privada siguiente. Casi siempre inocuo (la
  convergencia es idempotente y solo toca liquidaciones sin ninguna pata).

## Qué hay que decidir

¿El restaurar retira la petición de liquidaciones heredada, y el cierre de sesión retira las dos?

## Relacionados

- [[wipe-data-keeps-groups-but-drops-their-bridged-rows]]

## Medido en 2.1 (triage 2026-10-08)

- `FullModeActivationView` sigue pidiendo solo `GroupsBridgeRestoreConvergenceStore.markPending()` al restaurar, y `markPending()` no retira `settlementLegsKey`, así que la petición de liquidaciones heredada sigue viva.
- La única retirada de las dos keys sigue siendo `GroupsBridgeRestoreConvergenceStore.clear` en el relevo de persona de `DataWipeService`; el cierre de sesión no las nombra.
- Sigue pendiente la decisión. Recomendación: sí a las dos (restaurar retira la de liquidaciones heredada; el cierre retira las dos), que cierra el doble conteo sin cambiar el caso normal.

Triage 2026-10-08: abierto · low → low · las dos peticiones siguen dormidas y heredables; el doble conteo exige restaurar con un import de más de 30 s y aprobar el borrador.

## Medido en el lote L22 (2026-12-08) — la recomendación del triage no se aplicó

- `FullModeActivationView.run` sigue pidiendo solo `markPending()` y hereda la petición de liquidaciones de un «Vaciar datos»
  en solo-grupos. `removeUserPreferenceKeys` sigue sin nombrar las dos keys.
- **Por qué no se retiró la de liquidaciones al restaurar**: en solo-grupos el puente crea la pata virtual de cada
  liquidación, ese borrado se la lleva y esa pata no está en el corpus de iCloud que se restaura. La única que la repone es
  justo la petición heredada. Retirarla cambia un duplicado raro por una pérdida segura: la cuenta «Grupos» contaría lo
  prestado sin descontar lo cobrado de esas liquidaciones.
- **Por qué no se retiraron las dos al cerrar sesión**: `removeUserPreferenceKeys` corre también dentro de «Vaciar datos», y
  ahí se llevaría las peticiones que el propio borrado acaba de poner.
- **El dinero doble del síntoma ya lo frena otra pieza**: si la liquidación estaba aprobada, el corpus restaurado trae su
  marca; el re-puente no vuelve a preguntar con la marca puesta, y aprobar un pendiente con la marca lanza
  `groupSettlementAlreadyRegistered` ([PR 288](https://github.com/jur211296/Yala/pull/288)). Queda la pata virtual repetida si
  la restaurada llega después de la convergencia (la deduplicación ya corrió).

### Opciones para Jürgen
- **A** · Retirar al restaurar la petición de liquidaciones heredada (la del triage). Pierde las patas de las liquidaciones de
  la etapa solo-grupos.
- **B (recomendada)** · Conservarla, pero que la convergencia de liquidaciones espere al import del restaurar en vez de los
  30 s de quiescencia, o que repita la deduplicación de patas virtuales al terminar el import. Toca
  `GroupsBridgeRestoreConvergence`, fuera del alcance de este lote.
- **C** · Dejarlo: sin dinero doble desde la marca; la pata virtual repetida es el residual.

## Decisión de Jürgen (2026-12-08, en el chat del lote L22)

**B**: se conserva la petición de liquidaciones y su convergencia espera al import del restaurar (o repite la deduplicación de patas virtuales al terminarlo). Lote propio: toca `GroupsBridgeRestoreConvergence`.

## Resuelto (2026-12-14, card YAL-3, opción B de Jürgen)

- **La petición de liquidaciones se conserva** al restaurar (`FullModeActivationView` no cambia).
- **Su re-puente espera al import del restaurar**: con la entera de un restaurar (`GroupsWholeConvergenceOrigin`) y sin el
  import visto en el proceso (primer import del espejo, o primer tirón del motor), `convergeIfPending` re-puentea los
  gastos y deja las liquidaciones pendientes, con techo de 24 h (`GroupsBridgeRestoreConvergenceLogic
  .settlementLegsWaitForRestoreImport`). Antes la espera del store listo abría también por el escape del store vacío
  (ningún import en 60 s), que es justo un restaurar lento.
- **Y la conciliación se repite tras cada sincronización** (`GroupBridgeRaceCleaner.convergeAfterSync` →
  `GroupBridgeLeftoverLogic.settlementPlan`): funde la pata virtual repetida y retira el borrador pendiente de un pago ya
  registrado (marca de aprobación o pata en cuenta real).
- **La red del dinero**: aprobar el borrador de una liquidación que ya tiene una pata en cuenta real enlazada lanza
  `groupSettlementAlreadyRegistered` (`DraftService.ensureSettlementNotAlreadyApproved`). Era el doble conteo del Caso C.
- La deduplicación de la convergencia se queda ahora la pata virtual MÁS NUEVA (antes, la más antigua): es la regla de la
  limpieza que corre en todos los dispositivos, y con reglas distintas dos teléfonos borraban cada uno la que el otro
  conservaba.
- **Lo que no se hizo**: el cierre de sesión sigue sin retirar las dos keys (`removeUserPreferenceKeys` corre también dentro
  de «Vaciar datos» y se llevaría las peticiones que el propio borrado pone; inocuo por la convergencia idempotente).
- Residual: aprobar el borrador de un cobro (Caso D) en los segundos entre el re-puente y la llegada de la marca restaurada,
  si el import llega por tandas tras haberse visto el primero.
Pruebas: `YalaTests/VaciarDatosSinRestos/LiquidacionRepetidaTrasVaciarTests.swift` y
`GroupsBridgeRestoreConvergenceBehaviourTests.restore_*`.
