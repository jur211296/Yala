---
id: reverse-cancel-pushes-what-the-mirror-imported-during-the-wait
status: done
priority: low
area: "modo-nube, sync, migración"
created: 2026-09-16
updated: 2026-12-14
source: "review de `reverse-upload-has-no-ceiling-and-no-exit` (2026-09-16), decisión D12(c): residual documentado"
---

# Al cancelar la vuelta a iCloud, lo que el espejo importó durante la espera sube a la nube de Yala

## El problema, en lenguaje de usuario

Mi Apple ID tiene en iCloud datos de Yala de otra época, o de otro iPhone que sigue en modo privado. Empiezo
la vuelta a iCloud, la cancelo, y en la nube de Yala aparecen movimientos que no eran de esta cuenta.

## Por qué pasa

- Durante la espera de `reverseUpload` el espejo está montado e **importa** de la zona de CloudKit.
- La salida vuelve a la nube: tras relanzar, `CloudSyncEngine.drainOnce` procesa la History desde su token y
  **solo excluye el autor `outboxSaveAuthor`**. Las transacciones del import del espejo se traducen como
  cambios locales y se suben con HLC fresco.
- Si el import trajo filas ajenas —una zona con otro corpus del mismo Apple ID— o valores viejos que pisaron
  los locales, eso llega al backend, que era justo la copia limpia.

## Lo que añadió la review (2026-09-16, medido en código)

- **No hace falta que la zona cambie: basta un RE-IMPORT.** `reverseReconcile(.awaitingQuiescence)` solo mira
  `isImportQuiescent`, que al arrancar vale `true` ANTES del primer import del espejo (`lastSuccessfulImportDate
  == nil` y sin sync en curso). El barrido de zombis puede correr antes de que el espejo re-importe, y un
  re-import posterior (el borde «token inválido / re-import» que `qa/cloud/README.md` declara) resucita filas que
  la persona borró en la nube. Al salir, esas filas suben como INSERT con HLC fresco y reviven en el backend —la
  copia que estaba bien—. Las que el barrido sí pilló no resucitan (el INSERT del import falla el lookup).
- **Y no es «durante la espera»: es hasta relanzar.** Tras la salida, el proceso sigue con el espejo montado e
  importando hasta que se cierra Yala.
- Arreglos posibles: volver a barrer zombis entre `.rearmMirrorOff` y `.reverseRollback` (y que el motor no
  arranque con la salida a medias, `cloud-engine-can-start-with-a-reverse-abort-pending`), o exigir en
  `awaitingQuiescence` al menos un import visto cuando el mount espeja.

## Por qué se aceptó

Decisión de Jürgen (2026-09-16, D17 del ticket del techo): ticket aparte.

- La población es estrecha: para un migrado, la zona solo cambia si otro dispositivo en modo privado escribió
  en ella tras la migración (el marcador lo bloquea), o si hay un re-import; para un born-cloud, si su Apple ID
  ya tenía un corpus de Yala en iCloud.
- Lo mismo que se sube al cancelar se quedaría en local y en iCloud si la vuelta terminara: la mezcla no la
  crea la salida, la crea montar el espejo sobre esa zona.
- Excluir el autor del import en el drenaje cambia el motor para todos los usuarios de la nube.

## Criterios de aceptación

- [ ] Medido en device qué autor lleva una transacción de import del espejo.
- [ ] Decidido si el drenaje posterior a una salida de `reverseUpload` debe saltarse las transacciones del
      espejo, o si el riesgo se queda aceptado.

## Medido en 2.1 (triage 2026-10-08)

- `CloudSyncEngine.drainOnce`: la única exclusión por autor sigue siendo `if tx.author != Self.outboxSaveAuthor`; las marcas `drainTxAdoptSkipped`/`drainTxAdoptUnproven` solo actúan en la ventana del adopt, no tras salir de `reverseUpload`.
- Sigue sin medirse en device qué autor lleva una transacción de import del espejo (primer criterio).

Triage 2026-10-08: abierto · low → low · población estrecha (zona de iCloud cambiada o re-importada durante la vuelta) y riesgo aceptado por Jürgen en D17 a la espera de medir.

## Cerrado en el lote L21 (2026-12-14) · card YAL-16

**Reproducido y arreglado.** La prueba `SalidaDeLaVueltaSinRestosTests.sinVentana_loDelEspejoSube` reproduce el caso con el
motor real: con el History que deja una salida de la espera, el primer drain subía las filas ajenas que bajó el espejo, el
valor viejo de una fila buena y el borrado de una fusión de duplicados, y nadie volvía a pedir la versión de la nube.

- **Qué cambió.** La salida de `reverseUpload` enciende `SyncCursor.reverseExitWindowOpen` en el mismo save que la journalea.
  El primer drain sin espejo no traduce lo firmado por el espejo ni por la reconciliación de la vuelta (que ahora firma con
  `CloudSyncEngine.reverseReconcileAuthor`), saca del store lo que esas transacciones insertaron o re-identificaron, y pone el
  cursor del pull a 0: la nube devuelve su versión de cada fila. Lo que la persona apuntó durante la espera sube como siempre.
- **Primer criterio (autor del import, en device).** No se midió en device: el arreglo se apoya, como el cierre privado y el
  linaje del relevo, en que el espejo firme con `NSCloudKitMirroringDelegate`. Si no firmara, lo importado subiría como antes.
- **Segundo criterio.** Decidido: el drenaje posterior a una salida salta lo del espejo (decisión D1 del encargo del lote).
- **Lo que no cubre.** El re-import que resucita filas en una vuelta que TERMINA bien (la quiescencia vale `true` antes del
  primer import) sigue abierto: es otra población, sin salida a la nube.
- Pruebas: `YalaTests/VolverAICloudSinRestos/SalidaDeLaVueltaSinRestosTests.swift` y
  `MigrationRunnerTests.reverseUploadExit_opensTheEngineExitWindow_inTheSameSave`. Regla en `swiftdata-cloudkit.md`.
