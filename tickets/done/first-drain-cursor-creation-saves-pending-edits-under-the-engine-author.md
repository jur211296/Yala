---
id: first-drain-cursor-creation-saves-pending-edits-under-the-engine-author
status: done
priority: low
area: "modo-nube, sync"
created: 2026-09-23
updated: 2026-12-08
card: tablero-la-primera-vez-que-arranca-la-nube-en-un-h9j2
source: "review adversarial de `drain-duplicates-the-unit-clock-when-its-row-cannot-be-read` (2026-09-23), lentes de rollback y de equivalencia"
---

# En el primer arranque en la nube, un cambio tuyo sin guardar podría no subir nunca

## El problema, en lenguaje de usuario

La primera vez que el motor de la nube arranca en un teléfono crea su registro interno y lo guarda. Si en ese
instante tenías un cambio a medio guardar, se guarda con él, pero marcado como si lo hubiera escrito el motor, y el
motor no sube lo que cree suyo.

## Por qué pasa (leído el 2026-09-23; inferido, no ejecutado)

`CloudSyncEngine.loadOrCreateCursor` inserta el `SyncCursor` y hace `saveWithAuthor(context, outboxSaveAuthor) { }`
sobre el contexto compartido: guarda TODO lo pendiente bajo el autor del motor, y el drain descarta por
echo-suppression lo que lleva ese autor. En el drain va antes del barrido (paso 1), así que el barrido ya no lo
salva. Solo alcanza a la creación del cursor: primer drain de la instalación o tras recrear el store sync-meta.

## Criterios de aceptación

- [ ] Medir si en el primer drain puede haber cambios pendientes del usuario en el contexto.
- [ ] Si sí: guardar lo pendiente con el autor por defecto antes de crear el cursor (o crearlo sin arrastrarlo).

## Medido en 2.1 (triage 2026-10-08)

- `CloudSyncEngine.loadOrCreateCursor` sigue insertando el `SyncCursor` y guardando con `saveWithAuthor(context, Self.outboxSaveAuthor) { }`, que arrastra todo lo pendiente del contexto bajo el autor del motor.
- Ningún commit posterior al 2026-09-23 toca esa función. El primer criterio (medir si puede haber cambios pendientes del usuario en ese instante) sigue sin hacerse.

Triage 2026-10-08: abierto · low → low · la creación del cursor sigue guardando lo pendiente bajo el autor del motor; solo ocurre una vez por instalación y sigue sin medir si hay algo pendiente en ese instante.

## Resuelto (lote L23, 2026-12-08)

**Medido** (criterio 1): sí puede haber un cambio pendiente: el drain corre sobre el contexto compartido, y un movimiento
insertado y sin guardar en ese instante se iba con el save del cursor bajo el autor del motor. Con el test de abajo y el
arreglo quitado, el outbox queda en 0.

**Arreglo.** `CloudSyncEngine.loadOrCreateCursor` guarda lo pendiente ANTES de crear el cursor, con el autor que traiga. Lo
mismo en su gemelo de Grupos (`GroupsSyncClient.loadOrCreateCursor`), que tenía el mismo patrón.

**Prueba.** `YalaTests/LoteL23Nube/PrimerDrainGuardaLoPendienteConSuAutorTests` (con control con el cursor ya creado).
