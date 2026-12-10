---
id: row-deleted-during-the-relief-wait-comes-back-after-the-relief
status: done
priority: low
area: "modo-nube, migración"
created: 2026-09-24
updated: 2026-12-09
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

- [x] Decidido si merece la pena: el daño es un borrado que hay que repetir, no un dato perdido.
- [x] Si se hace: solo se tombstonea lo que tiene testigo positivo del borrado.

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

## Hecho (2026-12-09, lote propio de 2.4, opción B)

Encargo «Nube 2.4: un movimiento borrado en el segundo teléfono ya no reaparece tras activar la nube», decisión de Jürgen
del 2026-12-09 (t2325u). Ticket del lote: `2026-12-09-movimiento-borrado-relevo-2-4`.

- **Qué cambia para la persona.** Lo que borró en el segundo teléfono antes de terminar de activar la nube —una cuenta, una
  subcategoría, un presupuesto, una etiqueta, un aviso, un pago programado, algo del flujo de caja o una preferencia de
  Grupos— ya no vuelve al acabar: sale del servidor con su borrado. **Un movimiento (y una categoría, un borrador, un
  favorito o un comercio) sigue volviendo**: son tablas de identidad sintética y quedan fuera de B (sería la opción C).
- **Dónde.** `MigrationWorkExecutor.checkForwardLineage`, solo con la cobertura `.proven`: `reliefOwnIdentityMissing` (las
  vivas del backend que faltan aquí en las diez tablas de identidad propia, en todas y no solo en las que suben),
  `reliefDeleteWitnesses` (testigo: `DefaultHistoryDelete` con la identidad preservada, en una transacción sin el autor
  del espejo ni el del motor) y `tombstoneReliefWitnessedDeletes`. El `reason` sigue el criterio de
  `classifyTombstoneReason`.
- **Emisión.** `CloudSyncEngine.enqueueSnapshotTombstones`, gemela de `enqueueSnapshotRows` para borrados (aprobada por
  Jürgen al salir del `toca:`): no repite un `syncID` con tombstone vivo en el outbox. Viaja con la primera página de la
  subida, que empuja el outbox entero.
- **Falla cerrado y no para el relevo.** Sin testigo no sale nada; un historial ilegible o un encolado que falla dejan
  rastro (`migrationInventoryReadFailed`, paso `relief-witnessed-deletes`) y el relevo sigue como antes.
- **Pruebas.** `YalaTests/LoteMovimientoBorradoRelevo/BorradoAntesDelRelevoTests` (10 casos): sale el tombstone de una
  cuenta y un presupuesto, viaja con la primera página, un reintento no lo duplica; no salen la fila borrada por el
  espejo, la borrada por el motor, una categoría (sintética), la fila sin testigo ni nada con el historial ilegible; el
  filtro de tablas puro y la función del motor. Cinco mutantes, cada uno cae en su prueba: quitar el testigo, quitar el
  filtro de tablas, quitar la exclusión del espejo, quitar el «no repetir» del motor y quitar la llamada.
- **Residual.** No hay canario propio de cuántos borrados salen así (solo el rastro de fallo).

## Hecho (2026-12-09, lote propio de 2.4, opción C)

Encargo «Nube 2.4: lo que borras en el segundo teléfono antes de activar la nube ya no vuelve tampoco en movimientos,
categorías, borradores, favoritos y comercios», decisión de Jürgen del 2026-12-09 (t2326u, «2. Lo recomendado»). Ticket
del lote: `2026-12-09-borrado-sintetico-relevo-2-4`.

- **Qué cambia para la persona.** Un movimiento, un borrador, un favorito, un comercio o una categoría semilla que borró
  en el segundo teléfono antes de terminar de activar la nube ya no vuelve, **si le había llegado con su identidad de la
  nube** (lo normal: el primero la asigna antes de subir y viaja por iCloud).
- **Medido al construirla: la clave no se conserva al borrar.** Esas cinco tablas solo marcan `syncID` con
  `.preserveValueOnDeletion`. Por eso el testigo es la identidad EXACTA (el `syncID` conservado del borrado es el de la
  fila del servidor) y la clave de linaje solo FILTRA, y falla cerrado: tiene que leerse, salir una sola vez en su tabla
  del servidor (con la tabla entera legible; la categoría del usuario no la apaga, `LineageTwinKey.backendKeylessByDesign`)
  y no estar en ninguna fila viva de aquí (la superviviente de un deduplicador, lo casado por clave, lo vuelto a crear).
- **Dónde.** `MigrationWorkExecutor`: `reliefSyntheticTables`, `reliefSyntheticMissing`, `reliefSyntheticEligible`,
  `reliefSyntheticLocalKeys` y los cinco casos nuevos de `reliefDeleteWitnesses`. La enumeración del servidor guarda las
  filas sin clave por diseño (`liveKeylessByDesign`). Emite con el mismo `enqueueSnapshotTombstones` de B.
- **No para el relevo.** Historial ilegible: no sale nada. Filas de aquí ilegibles: no salen las sintéticas y las de
  identidad propia sí.
- **Pruebas.** `YalaTests/LoteBorradoSinteticoRelevo/BorradoSinteticoRelevoTests`.
- **Residual (sigue volviendo).** Lo borrado antes de que llegara la identidad (`syncID` nulo, ticket
  `2026-12-09-borrado-sintetico-relevo-2-4`, sección «Residual»), las categorías del usuario y los tipos de cambio.
