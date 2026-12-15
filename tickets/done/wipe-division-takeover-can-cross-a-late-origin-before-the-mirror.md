---
id: wipe-division-takeover-can-cross-a-late-origin-before-the-mirror
status: done
priority: low
area: "groups, sync"
created: 2026-09-28
updated: 2026-12-14
card: tablero-si-el-dispositivo-que-vacio-repone-justo-38o7
source: "review adversarial de `wipe-division-exclusion-trusts-the-origin-to-converge` (lente de sync y dinero, 2026-09-28); inferido leyendo código, NO reproducido"
---

# Si el dispositivo que vació repone justo cuando el otro deja de esperarle, un gasto o un pago de grupo sale dos veces

## El síntoma, en lenguaje de usuario

Vacío mis datos en el iPad y no lo abro en tres días. Lo abro justo cuando el iPhone ya había repuesto por su cuenta los
gastos de grupo, antes de que le llegaran los del iPad. Algún gasto o pago de grupo sale dos veces, con dos borradores; si
apruebo los dos, el banco lo cuenta doble.

## Lo medido (2026-09-28, leyendo código)

- Pasadas 72 horas desde que resuelve el reparto, el receptor repone lo prometido que no tiene ninguna fila posterior a la
  señal (`GroupsRemoteWipeDivision.takeOverIfOverdue`).
- Si el origen converge antes de ver esas filas por el espejo, los dos crean las suyas. En los gastos, el siguiente
  re-puente del gasto concilia. En las liquidaciones no: casi nunca se editan, y la poda del arranque
  (`pruneSettlementDraftsAlreadyResolved`) solo retira pendientes cuando hay una marca de aprobación o de rechazo.
- Lo mismo con dos receptores con grupos que dejan de esperar a la vez (tres dispositivos o más).
- Antes del cambio esos ids no volvían nunca. Ahora vuelven, con este riesgo en una ventana de segundos a minutos.

## Qué hay que decidir

Si el arranque concilia los pendientes duplicados de una misma liquidación, o si aprobar el segundo borrador comprueba que
el pago ya esté registrado. Lo segundo cubre también `wipe-division-complement-can-be-bridged-twice`.

## Relacionados

- [[wipe-division-exclusion-trusts-the-origin-to-converge]]
- [[wipe-division-complement-can-be-bridged-twice]]

## Medido en 2.1 (triage 2026-10-08)

- `GroupsRemoteWipeDivision.takeOverIfOverdue` y `pruneSettlementDraftsAlreadyResolved` (`AppBootstrapper`, ~1798-1803) siguen sin conciliar dos pendientes de la misma liquidación.
- Aprobar sigue sin comprobar si el gasto ya tiene transacción real: el mismo hueco que `wipe-division-complement-can-be-bridged-twice`.

Triage 2026-10-08: abierto · low → low · sigue igual; es una ventana de segundos a minutos tras 72 h de espera.

## Medido en el lote L22 (2026-12-08)

- **El dinero doble ya no pasa.** Aprobar el segundo borrador de la misma liquidación lanza
  `groupSettlementAlreadyRegistered` en cuanto existe la marca de aprobación (`DraftService.ensureSettlementNotAlreadyApproved`,
  [PR 288](https://github.com/jur211296/Yala/pull/288)), y en gastos el segundo borrador de cuenta no crea otra pata (card 9o4n).
  El pendiente que sobra lo poda el arranque siguiente (`pruneSettlementDraftsAlreadyResolved`). Fijado con mutante en
  `YalaTests/LoteL22VaciarDatos/AprobarDosVecesTrasVaciarTests.swift`.
- **Lo que sigue abierto**: la pata VIRTUAL repetida de una liquidación. Los dos dispositivos crean la suya en «Grupos» y,
  como una liquidación casi nunca se edita, nadie la re-puentea: la cuenta «Grupos» cuenta el pago dos veces hasta entonces.
  En gastos el re-puente siguiente concilia, y el «Préstamo a grupos» repetido lo limpia `GroupBridgeLeftoverLogic`.
- Arreglarlo pide tocar `GroupTransactionBridge` o `AppBootstrapper`, fuera del alcance del lote.

### Opciones para Jürgen
- **A (recomendada)** · Extender la limpieza de sobrantes (`GroupBridgeLeftoverLogic`) a las patas virtuales repetidas de una
  liquidación: misma liquidación, misma cuenta de sistema, divisa e importe; se queda una con la regla del parque (la más
  nueva, empate menor `syncID`). Son filas del puente, nunca un movimiento aprobado por la persona.
- **B** · Dejarlo: el saldo de «Grupos» queda inflado hasta que alguien edite la liquidación. Ventana: tras 72 h de espera,
  segundos a minutos.

## Decisión de Jürgen (2026-12-08, en el chat del lote L22)

**A**: la limpieza de sobrantes (`GroupBridgeLeftoverLogic`) funde también las patas virtuales repetidas de una liquidación. Va en un lote propio (toca el puente y su limpieza, fuera del alcance de L22).

## Resuelto (2026-12-14, card YAL-6, opción A de Jürgen)

- `GroupBridgeLeftoverLogic.settlementPlan` funde las patas virtuales repetidas de una liquidación (misma cuenta de
  sistema, divisa e importe con signo; se queda la más nueva, empate el menor `syncID`) y retira el borrador pendiente
  repetido o de una liquidación ya registrada. Corre tras cada sincronización de los dos almacenes
  (`GroupBridgeRaceCleaner.convergeAfterSync`), solo sobre lo nacido desde su marca propia
  (`groupBridge.settlementLeftoverAutoSince`, sellada en el arranque); medido por el superviviente.
- La aprobación ya no cuenta doble con la marca (PR 288) ni, desde hoy, con una pata real enlazada.
- El aviso de la Bandeja de sobrantes sigue siendo solo de gastos: ni cuenta ni quita lo de las liquidaciones (su hoja no lo
  enseña). Un par repetido de antes del arreglo se queda como está.
Pruebas: `YalaTests/VaciarDatosSinRestos/LiquidacionRepetidaTrasVaciarTests.swift`.
