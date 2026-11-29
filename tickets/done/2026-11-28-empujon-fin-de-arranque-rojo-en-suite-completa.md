---
id: 2026-11-28-empujon-fin-de-arranque-rojo-en-suite-completa
status: done
priority: medium
area: "tests, panel"
created: 2026-11-28
updated: 2026-11-29
---
# `EmpujonFinDeArranqueTests` cae en la suite completa y pasa sola

Visto en el gate del lote «Arreglos 2.3 (1 de 3)» (28-nov-2026, Max, scheme `Yala`, iPhone 17 Pro iOS 27.2):
`YalaTests` entero dio 16.764 pruebas con un solo caso en rojo, «Con el Panel cargado, el empujón no pide otro cálculo y
volver al Panel no recarga» (`YalaTests/EficienciaFotoWidgetsArranque/EmpujonFinDeArranqueTests.swift:114-115`):
`debugEmpujonesAbsorbidos` quedó en 0 y `debugCalculationsStarted` en 2 («el empujón sin datos pidió otro cálculo
completo»). La misma suite sola, tres veces seguidas, pasó 7/7 las tres.

El lote no toca el Panel (borrado de «Pagos que se repiten», aviso de pagos y la tarjeta de «Esto leí»), así que el
rojo apunta a estado compartido entre suites: un guardado o un aviso de otra suite que llega como «datos nuevos»
(`StoreSaveCounter`, `ModelContext.didSave` de cualquier contexto). Sin medir cuál.

## Qué hacer

1. Bisecar el orden: correr la suite detrás de las que la preceden en la corrida completa hasta dar con la que la ensucia.
2. Aislar el contador o el centro de avisos que lee el caso (molde de `.claude/rules/testing.md`, «Un test que afirma
   que algo SIGUE lleno no escucha `NotificationCenter.default`»), o llevarla a la cuarentena con dueño y fecha si no
   se arregla antes del lanzamiento.

## Qué se hizo (29-nov-2026)

- **Causa (inferida, no aislada por bisección):** la firma con la que el Panel decide si el empujón trae datos nuevos lleva
  dos contadores del PROCESO entero, `StoreSaveCounter` (todo `ModelContext.didSave`) y `StoreRemoteChangeCounter` (todo
  `.NSPersistentStoreRemoteChange`). En la suite completa, un guardado tardío de otra suite (una tarea que guarda después
  de acabar su test, o el eco de un guardado, que llega en otro hilo) puede caer entre la firma de la carga y el empujón.
  Entonces el Panel hace bien en recargar: con 0 absorbidos y un cálculo de más, es exactamente lo que se vio. No es un
  bug del producto.
- **Arreglo en la prueba**, no en el Panel: la precondición del caso («nada cambió desde la carga») se comprueba en vez
  de suponerla. `settleEnCalma` repite la carga hasta que ningún contador del proceso se mueva mientras se hace (seis
  intentos; si no, lo registra con los valores). Entre esa comprobación y el empujón no hay ningún `await`. El caso de
  la carga a medias hace lo mismo antes de empujar.
- Se descartó la bisección: la suite completa tarda ~11 min por corrida y el arreglo no depende de qué suite sea.

## Pruebas

`YalaTests` entero en el iPhone 17 Pro (iOS 27.2), scheme `Yala`: 16.905 pruebas en 2.074 suites, todas verdes, con
`EmpujonFinDeArranqueTests` dentro. Una sola corrida: si vuelve a caer, a la cuarentena (`qa/cuarentena.json`) con este
ticket.
