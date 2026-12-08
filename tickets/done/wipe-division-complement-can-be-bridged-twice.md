---
id: wipe-division-complement-can-be-bridged-twice
status: done
priority: low
area: "groups, sync"
created: 2026-09-28
updated: 2026-12-08
card: tablero-tras-vaciar-datos-en-un-dispositivo-un-g-jwr8
source: "review adversarial de `a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere` (lente de grupos, 2026-09-28); inferido leyendo código, NO reproducido"
---

# Lo que el dispositivo que vació recibe después por su canal lo repone también el receptor

## El síntoma, en lenguaje de usuario

Vacío mis datos en el iPad nada más abrirlo, con los grupos aún poniéndose al día. Luego abro el iPhone. Algún gasto de
grupo sale dos veces, con dos borradores de «¿de qué cuenta salió?»; si apruebo los dos, el banco lo cuenta doble.

## Lo medido (2026-09-28, leyendo código)

- El reparto del origen lleva los gastos que tenía AL VACIAR. El receptor repone el resto
  (`GroupsRemoteWipeDivision`).
- Lo que al origen le llega después por su canal lo puentea su sync de grupos. Si el receptor converge antes de que le
  lleguen esas filas por el espejo, los dos crean las suyas.
- `DraftService.approveGroupExpenseAccountDraft` no comprueba si el gasto ya tiene transacción real, y aprobar no borra
  el borrador hermano (`withSkippedDraftCleanup`).
- Antes del reparto, en el orden normal, solo lo puenteaba el origen. En la práctica el canal se pone al día en segundos
  al abrir la app, antes de llegar a Ajustes.

## Qué hay que decidir

Si aprobar un borrador de gasto de grupo comprueba que no exista ya una transacción real del mismo `splitExpenseID` (cierra
el dinero doble para este caso y para el residual general de «cada dispositivo con grupos puentea lo que le llega»).

## Relacionados

- [[a-wipe-on-a-device-without-the-groups-loses-their-rows-everywhere]]

## Medido en 2.1 (triage 2026-10-08)

- `DraftService.approveGroupExpenseAccountDraft` (~905-975) sigue insertando la transacción real sin buscar una existente con el mismo `splitExpenseID`.
- `GroupsRemoteWipeDivision.swift` solo cambió desde el 2026-09-28 por `50ab2e890` (retirada de la devolución tardía), que no toca el reparto.

Triage 2026-10-08: abierto · low → low · aprobar sigue sin comprobar la transacción existente; hace falta vaciar con los grupos aún poniéndose al día.

## Cerrado en el lote L22 (2026-12-08): ya lo resolvían arreglos posteriores

Lo que el ticket pedía decidir —que aprobar un borrador de gasto de grupo compruebe si ya hay una transacción real del
mismo `splitExpenseID`— está hecho:

- **Aprobar el segundo borrador de cuenta no crea otra pata**: `DraftService.approveGroupExpenseAccountDraft` mira
  `hasRealLeg` y lanza `groupExpenseAlreadyRegistered`; la hoja lo retira al cerrarse (card 9o4n, lote 12.1 de Grupos,
  [PR 623](https://github.com/jur211296/Yala/pull/623)).
- **El «Préstamo a grupos» repetido y el borrador que sobra se limpian solos tras cada sincronización**
  (`GroupBridgeLeftoverLogic`, 2026-11-09, [PR 911](https://github.com/jur211296/Yala/pull/911)), en los dos almacenes.
- Fijado en el escenario del vaciado (dos borradores de puente, ninguno opt-in, de dos dispositivos):
  `YalaTests/LoteL22VaciarDatos/AprobarDosVecesTrasVaciarTests.swift`, con mutante (quitar el `hasRealLeg`).

Queda, sin dinero doble: hasta el siguiente re-puente del gasto pueden convivir dos patas virtuales en «Grupos» del mismo
gasto cuando pagó otro (Caso B), y aprobar sus dos borradores de categoría clasificaría las dos. El re-puente siguiente lo
concilia (`BridgeBranchLogic.partitionVirtualTxs` conserva una). Se apunta como hallazgo del lote, no se tocó.
