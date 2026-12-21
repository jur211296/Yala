---
id: 2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida
status: done
priority: low
area: cloud-sync
created: 2026-12-10
updated: 2026-12-20
source: Revisor con checklist del lote P06 (Metas 2.4), ronda 1, fuera de checklist. Card tablero-metas-en-la-nube-borrado-con-nivel-17-si-gmd9
---
# Metas en la nube: el borrado con nivel < 17 no se apunta, y falta la prueba de la subida 16 → 17

## Qué pasa
1. `CloudSyncEngine` (guard de `emission.exists(at:)` antes del `switch change`, y `noteSuppressedTableRow`) apunta el
   alta y el cambio de una meta cuando el Worker aún no conoce `savings_goals`, pero no el borrado. Hoy no hace daño: con
   nivel < 17 el servidor no tiene la tabla, así que una meta borrada en ese tramo nunca subió. Haría daño si una meta
   llegara al servidor por otro teléfono con nivel 17 y este siguiera declarando 16 (un Worker que retrocede de versión).
2. No hay una prueba de extremo a extremo del camino «nivel 16 → el Worker pasa a 17 → `applyCapabilityUpgradeIfPending`
   re-encola lo apuntado y re-baja», como la que tiene `CreditCardCycleSyncTests` para la v5. Hoy lo cubren por partes
   `MetasNubeSyncTests` (apunte y re-encolado) y `MetasSubidaSinTablaTests` (la subida del snapshot con 16).

## Qué haría falta
- Apuntar también el tombstone de una meta con nivel < 17 y subirlo al cruzar la versión (o decidir por escrito que no).
- Un test con el molde de `CreditCardCycleSyncTests`: dos teléfonos, el Worker sube de 16 a 17 entre ciclos, y el
  servidor acaba con las metas creadas, cambiadas y borradas en el tramo.

## Cierre (2026-12-20, lote nocturno, card YAL-131)

- **El borrado se apunta.** `CloudSyncEngine.noteSuppressedTableRow` apunta también el tombstone de una meta con nivel
  < 17, en el mismo conjunto (`SyncCapability.suppressedSavingsGoals`).
- **Y sube al cruzar la versión.** `applyCapabilityUpgradeIfPending` (en `AccountLinkReemit.swift`) llama, junto a la
  reemisión de las metas vivas, a `enqueueSuppressedSavingsGoalTombstones`. Lo apuntado que ya no existe aquí sale como
  tombstone. Una meta que nunca llegó al servidor deja ahí una fila borrada, inocua. Mismo residual que la reemisión: el
  borrado sale con el HLC de ahora.
- **La prueba de extremo a extremo**, en `MetasNubeSyncTests`
  (`subidaDe16a17_lasMetasCreadasCambiadasYBorradas_lleganConsistentesAlServidor`). Una meta sube con 17 y le llega al
  otro teléfono. El Worker vuelve a 16, y el teléfono crea, cambia y borra metas, y borra la compartida. Al volver a 17,
  sube la viva con su cambio y los dos borrados, y el otro teléfono acaba igual. Probado con el mutante del apunte: la
  compartida seguía viva en el otro teléfono.
