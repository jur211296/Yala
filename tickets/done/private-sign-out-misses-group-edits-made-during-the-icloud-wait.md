---
id: private-sign-out-misses-group-edits-made-during-the-icloud-wait
status: done
priority: low
area: "settings, groups"
created: 2026-09-28
updated: 2026-12-08
source: "residual de `groups-outbox-rows-without-a-live-session-have-no-exit` (review adversarial, 2026-09-28)"
---

# Un gasto de grupo apuntado durante la última espera del cierre privado se pierde sin aviso

## El problema, en lenguaje de usuario

Cierro sesión en mi sesión privada sin sesión de grupos. Mientras Yala espera a que lo último llegue a iCloud, vuelvo a la
app y apunto un gasto en un grupo. El cierre termina y ese gasto se pierde sin que ningún aviso lo contara.

## Lo medido (leído, sin ejecutar, 2026-09-28)

- La celda C (`privateOnly`) no sube grupos. Desde `groups-outbox-rows-without-a-live-session-have-no-exit` captura lo que
  vive en el History antes de contar (`CloudSessionSignOut.captureGroupsBeforeCountingThem`): al empezar el cierre y al
  entrar en `finalizeSessionExit`, tras la primera espera de iCloud.
- Queda la SEGUNDA espera: la de `armAfterCredentials` con `.confirm`, con la sesión ya suelta. La comprobación pegada al arm
  (`blockIfGroupsCannotUpload`) no vuelve a capturar —ahí no puede haber `await`, y el drain necesita la quiescencia del
  import—, así que lo apuntado en grupos durante esa espera solo está en el History y el borrado se lo lleva.
- Es anterior a ese ticket (antes la celda C no capturaba nunca).

## Lo que se espera

Capturar tras la segunda espera y antes del tramo sin `await`, o una lectura del History sin escribir, como
`CloudSyncEngine.hasUncapturedPersonalChanges`, para el recuento pegado al arm.

## Medido en 2.1 (triage 2026-10-08)

- `CloudSessionSignOut.armAfterCredentials`: tras el bucle `.confirm` de `confirmExportOrBlock` va directo a `blockIfGroupsCannotUpload`, sin `captureGroupsBeforeCountingThem` en medio.
- `groupsLossUncaptured` solo lee el History con la captura atascada o con una pérdida aceptada que lo lea; en un cierre normal devuelve `[]`, así que lo apuntado en esa espera no cuenta.
- Su hermano `private-sign-out-counts-group-writes-without-capturing-them` se cierra hoy como resuelto (PR #294): este es el resto que dejó fuera.

Triage 2026-10-08: abierto · low → low · pérdida real pero exige apuntar un gasto de grupo, sin sesión de grupos, justo durante la espera final del cierre.

## Resuelto en el lote L24a (2026-12-08)

- `CloudSessionSignOut`: si una captura de grupos de este mismo cierre terminó (`groupsCapturedForThisExit`), el recuento de
  la pérdida lee también el History de Grupos sin escribir (`groupsLossReadsHistory`). El recuento pegado al arm ve así lo
  apuntado durante la espera de iCloud, y lo cuenta en el aviso de siempre, con su salida de perderlo.
- Se exige la captura terminada: deja el cursor del drain anclado y la sonda solo ve lo posterior. Sin cursor leería el
  History entero.
- Residual aceptado: aceptar la pérdida y retomar captura esos cambios como filas nuevas, y el aviso puede salir otra vez.
- Prueba: `YalaTests/LoteL24aGruposDinero/CierrePrivadoCuentaGruposEnLaEsperaTests` (tabla de la decisión y cableado, con
  mutantes). El recorrido real (apuntar un gasto durante la espera) no se ejerció en el simulador ni en un iPhone.

## La prueba vieja del 2026-10-05, sustituida (2026-12-08)

- El arreglo chocaba con una regla del 2026-10-05: «con la captura completa, la oferta de perder los cambios no lee el
  History». La prueba `GroupsNoSessionLossExitTests` «la captura que falla una vez y termina en el intento siguiente» lo
  fijaba (una sola lectura) y se puso en rojo en el CI.
- **Decisión de Jürgen del 2026-12-08 (opción A): gana el arreglo.** Esa parte de la regla del 2026-10-05 queda
  sustituida: tras una captura terminada en el mismo cierre, la oferta sí lee el History, y lo apuntado en grupos mientras
  Yala espera a iCloud cuenta en el aviso.
- La prueba se reescribió en `YalaTests/CloudSync/GroupsOutboxOwnershipTests.swift`: su testigo modela el cursor anclado
  tras la captura (la sonda sale vacía después de capturar), y espera dos lecturas y la cifra de las filas. Un caso nuevo
  añade una edición que llega al History después de la captura y exige que entre en el aviso. Los dos caen si se quita la
  lectura de `groupsLossReadsHistory`, y el primero también si la captura deja de reintentar.

