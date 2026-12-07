---
id: 2026-12-07-cerrar-sesion-congela-yala-al-contar-los-cambios-sin-subir
status: backlog
priority: medium
area: "cloud-sync, sign-out, performance, tests"
created: 2026-12-07
updated: 2026-12-07
owner: frank
card: tablero-cerrar-sesion-congela-yala-mientras-cuen-d9fc
source: "lote «Pruebas de interfaz en rojo en 2.3.1» (7-dic-2026), corrida de UI del CI 47738920222 y muestreo en la Max"
---

# Cerrar sesión congela Yala mientras cuenta los cambios que faltan subir a iCloud

## Qué le pasa a quien usa Yala

Al cerrar sesión con la parte personal en iCloud, mientras Yala espera a que suban los últimos cambios (la tarjeta
«Subiendo tus cambios a iCloud»), la app deja de responder durante segundos seguidos. En la Max son unos segundos; en una
máquina lenta, más de 30.

## Qué se midió

- **CI, 3 de 3 intentos en las dos corridas** (5-dic, run 47475783671; 7-dic, run 47738920222):
  `UXAudit22Lote04UITests.test_privateSignOut_waitShowsTheUploadCard_andTheNoticeOffersExportFirst` cae con
  `Failed to get matching snapshots: Timed out while evaluating UI query`. El 5-dic cayeron igual
  `SignOutProgressScreenUITests.test_signOut_showsItsOwnScreen_andGivesAjustesBackWhenItStops` y los dos casos de la
  celda C de `SessionExitsPerCellUITests`; uno de ellos lo dice claro: «process main thread busy for 30.0s».
- **En la Max (iPhone 17 Pro, iOS 27.2) las dos primeras pasan** (91 s y 110 s), así que el rojo es de tiempo, no de
  lógica.
- **Muestreo del hilo principal durante la espera** (`sample` cada 8 s, 4 s por muestra, en la tercera corrida de
  `UXAudit22Lote04`): en la primera muestra el hilo principal estuvo los 4 s enteros (2.403 de 2.403 muestras) dentro de
  `CloudSessionSignOut.personalHistoryPendingCount` → `PersonalExportPendingCounter.pendingChangeCount`
  (`CloudSessionSignOut.swift:870`), con el recorrido del historial (`filter`, `map`) debajo. Las otras dos, ociosas.

## Causa probable (inferida)

`PersonalExportPendingCounter` es `@MainActor` y lee el historial persistente entero desde el ancla (o desde el
principio, si no hay ancla, como en el simulador) en cada vuelta de la espera del cierre privado. Sin iCloud el export
nunca se confirma y la espera repite el recuento hasta agotar sus 45 s.

## Qué se hizo en el lote

Los cuatro casos van a `qa/cuarentena.json` con este ticket: la prueba está bien; lo que falla es el producto, y el
arreglo es lógica cara de nube fuera del alcance del lote.

## Hecho cuando

El recuento no bloquea el hilo principal más de lo que dura un cuadro (leer el historial fuera del main actor, o por
tramos que cedan el hilo, como `PanelViewModel.fetchTransactionsInSlices`), con su test, y los cuatro casos pasan en el
CI y salen de la cuarentena. Relacionado: card «Soltar la cuenta de grupos lee el historial entero en el hilo principal
y puede congelar Yala» (misma familia, otro recorrido).
