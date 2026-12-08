---
id: row-deleted-during-the-relief-wait-comes-back-after-the-relief
status: backlog
priority: low
area: "modo-nube, migración"
created: 2026-09-24
updated: 2026-12-08
card: tablero-un-movimiento-que-borro-en-el-segundo-te-9qh4
source: "ticket `lineage-coverage-blocks-forever-after-a-row-deleted-during-the-wait` (2026-09-24), decisión D4 del Paso 0"
---

# Un movimiento borrado en el segundo teléfono durante la espera vuelve tras el relevo

## El problema, en lenguaje de usuario

El primer teléfono subió parte de tus datos y se quedó callado. En el segundo borras un movimiento que el primero ya
había subido. El segundo toma el relevo y termina de activar la nube: el movimiento borrado vuelve a aparecer.

## Lo medido y lo inferido (2026-09-24)

- **Medido**: desde `lineage-coverage-blocks-forever-after-a-row-deleted-during-the-wait`, esa fila ya no bloquea el
  relevo ni el adopt. Sigue viva en el backend: el relevo solo sube el corpus del teléfono, nunca un borrado de algo que
  no tiene, y el `verify`/pull la baja. Antes de #241 pasaba lo mismo.
- **Medido**: en las tablas de identidad propia el borrado deja testigo en el historial de SwiftData
  (`MigrationWorkExecutor.lineageDeletedHere`), así que ahí se podría tombstonear en el backend con prueba.
- **Inferido**: en las tablas de identidad sintética un borrado hecho ANTES de que llegara su identidad deja un tombstone
  con `syncID` nulo. Ahí no se distingue «se borró aquí» de «no llegó nunca», y tombstonear podría borrar una fila real.

## Criterios de aceptación

- [ ] Decidido si merece la pena: el daño es un borrado que hay que repetir, no un dato perdido.
- [ ] Si se hace: solo se tombstonea lo que tiene testigo positivo del borrado.

## Medido en 2.1 (triage 2026-10-08)

- `MigrationWorkExecutor.lineageDeletedHere` no existe en el código ni existió nunca (`git log -S` solo lo encuentra en este ticket): era una descripción, no un símbolo. El testigo a usar sería el historial de SwiftData sin el autor del espejo, que ya usa `adoptSharedRowsProof`.
- `624ce61df` (RelayIdentityLedger) arregla el caso hermano: la fila re-identificada por el espejo y borrada DESPUÉS de empezar el relevo. El borrado ANTERIOR al relevo de una fila que el líder ya subió sigue sin tombstone.
- Decisión pendiente (criterio 1). A) asumirlo y cerrar: el daño es repetir un borrado. B) tombstonear solo en las tablas de identidad propia, con testigo positivo en el historial. C) B más las sintéticas casando por `LineageTwinKey`. Recomendada: B. La prioridad sigue en low con B: no se pierde nada.

Triage 2026-10-08: abierto · low → low · sigue pasando y ningún commit tras el 24-sep lo toca; reaparece un borrado, no se pierde un dato, y falta decidir si merece la pena.

## Lote L23 (2026-12-08) — decidida la opción B, sin implementar en este lote

Jürgen aprobó la recomendación (B: tombstone solo en las tablas de identidad propia, y solo con testigo positivo del borrado
en el History, sin el autor del espejo) el 2026-12-08. No cupo con su prueba en el lote, y el encargo pide no cerrarla a
medias. El mapa para quien la implemente:

- **Dónde.** En el relevo, tras `resolveLineageCoverage` (`MigrationWorkExecutor`), las filas vivas del backend que faltan
  aquí y no se explicaron (`unexplained`) en tablas de identidad propia (cuentas, subcategorías, presupuestos, etiquetas,
  avisos, flujo de caja, preferencias de puente).
- **Testigo.** Un `DefaultHistoryDelete` de ese tipo en una transacción SIN el autor del espejo cuyo valor preservado de la
  identidad (`shortcutID` / `id`) sea esa del backend. Sin testigo, no se borra nada (falla cerrado).
- **Emisión.** Un tombstone en el outbox de la subida del relevo, con el mismo camino que el drain (`tombstoneReason`).
- **Prueba.** Escena de relevo de `MigrationWorkExecutorTests` con una fila del líder borrada aquí antes del relevo: sale su
  tombstone; control con la fila borrada por el espejo (no sale) y con una sintética (no sale).

El daño sigue siendo un borrado que hay que repetir; no se pierde ningún dato.
