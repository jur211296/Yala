---
id: settlement-amount-change-notice-on-a-build-before-the-approval-mark
status: done
priority: low
area: "groups, sync, inbox"
created: 2026-10-05
source: "review adversarial de `settlement-amount-edited-after-approval-leaves-the-bank-stale` (2026-10-05, lentes de dinero y de consumidores); leído en código, NO reproducido"
updated: 2026-12-08
---

# Un dispositivo con una versión de antes del 28-sep puede registrar dos veces el pago de un aviso de importe cambiado

## El síntoma, en lenguaje de usuario

Tengo Yala en el iPhone (versión nueva) y en el iPad (versión vieja, sin actualizar). Una liquidación que ya aprobé cambia
de 25 a 30 y el iPhone me avisa en el Inbox. El iPad recibe ese aviso como un borrador de liquidación más. Si en el iPad lo
finalizo, o si en el iPad salgo del grupo y el aviso pasa a borrador manual y lo apruebo, el banco suma 30 a los 25.

## Lo medido (leyendo código)

- El aviso es un `InboxDraft` `.groupSettlement` pendiente con cuenta, importe y subcategoría
  (`GroupTransactionBridge.reconcileAmountChangeNotices`).
- Desde el 2026-09-28 (`101072555`) aprobar un borrador de una liquidación con marca lanza
  `groupSettlementAlreadyRegistered`, así que esos builds no duplican. Uno anterior no tiene ese freno.
- Un build anterior también convierte el aviso a `.manual` en `computeFreezePlan` (salir del grupo, borrado suave,
  barrido de huérfanas, retirada de grupos legacy); este build lo borra.

## Qué hay que decidir

- Aceptarlo (la ventana es la de los dispositivos sin actualizar), o
- crear el aviso sin cuenta ni subcategoría para que un build viejo no lo pueda aprobar sin elegir cuenta a mano (la fila y
  la hoja ya leen la cuenta por la marca).

## Relacionados

- [[settlement-amount-edited-after-approval-leaves-the-bank-stale]]

## Medido en 2.1 (triage 2026-10-08)

- El aviso se sigue creando como `.groupSettlement` pendiente con cuenta e importe (`GroupTransactionBridge.reconcileAmountChangeNotices`). Ningún commit lo toca tras `e1b3999bc`.
- La versión en la tienda (`v2.0.4`) ya tiene `InboxDraftType.groupSettlement` y no tiene `groupSettlementAlreadyRegistered`, así que la población es real al publicar 2.1: quien siga en iCloud privado con un segundo dispositivo sin actualizar.
- Recomendación: la segunda opción, crear el aviso sin cuenta ni subcategoría, porque la fila y la hoja ya leen la cuenta por la marca. Sigue en low: hace falta aprobar a mano en el dispositivo viejo un borrador que parece repetido, y el doble registro se ve y se borra.

Triage 2026-10-08: abierto · low → low · sigue pasando y la versión publicada 2.0.4 no tiene el freno, pero exige aprobar a mano en el dispositivo sin actualizar y el pago repetido se ve y se borra.

## Medido en el lote L24a (2026-12-08)

- Sigue igual: el aviso se crea en `GroupTransactionBridge.reconcileAmountChangeNotices` (`GroupTransactionBridge.swift:1651`)
  con cuenta, importe y subcategoría, y un build sin `groupSettlementAlreadyRegistered` lo puede aprobar sin elegir nada.
- No se arregló en el lote. La opción recomendada (aviso sin cuenta ni subcategoría) obliga a tocar
  `InboxDraft.hasAllRequiredFields` (`InboxDraft.swift:276`), `InboxDraftRowView` y `SettlementAmountChangeNoticeTests`, fuera del
  `toca:` del lote: sin ellos, la fila del aviso saldría como «incompleta» en el build nuevo.
- Para Jürgen: (A) ampliar el alcance a esos tres ficheros en un lote propio, o (B) aceptar la ventana, que es la de los
  dispositivos que no se han actualizado desde 2.0.4.

## Resuelto el 2026-12-08 (decisión de Jürgen del 8-dic, opción A)

- El aviso nace sin cuenta ni subcategoría (`reconcileAmountChangeNotices`), y uno pendiente de antes las pierde en la
  siguiente pasada. Un build sin `groupSettlementAlreadyRegistered` ya no lo puede aprobar sin elegir cuenta a mano.
- `InboxDraft.hasAllRequiredFields` lo da por completo; `isReadyToApprove` sigue en falso. La fila y la hoja leen cuenta,
  categoría e icono por la marca (`InboxDraft.settlementAmountChangeTarget(in:)` y `settlementAmountChangeSubcategory(in:)`).
  Ampliación del alcance autorizada: `GroupSettlementAmountChangeSheet.swift`.
- Test: `YalaTests/GruposDecisiones8Dic/AvisoImporteSinCuentaTests` y el aserto puesto al día en
  `SettlementAmountChangeNoticeTests`. Capturas antes y después en `capturas/2026-12-08-grupos-decisiones-2-4/`.
