---
id: 2026-11-28-empujon-fin-de-arranque-rojo-en-suite-completa
status: backlog
priority: medium
area: "tests, panel"
created: 2026-11-28
updated: 2026-11-28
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
