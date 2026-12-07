---
id: 2026-12-07-cerrar-sesion-congela-yala-al-contar-los-cambios-sin-subir
status: done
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

## Arreglo (lote «cierre de sesión y pruebas» de 2.3.1, 7-dic-2026)

- **El grueso del historial se lee en otro hilo** (`PersonalExportPendingCounter.scanHistory`, con su propio contexto), y
  en el hilo principal solo se lee lo llegado desde 5 s antes de esa lectura (`pendingChangeCount(…, since:)`). La regla
  de qué cuenta no cambió: se suman los mismos conjuntos por objeto, y leer dos veces lo mismo no cuenta dos veces.
- `CloudSessionSignOut` hace la lectura de fondo antes de la espera, antes del recuento con la pérdida aceptada y antes
  de comparar en «Cerrar sesión igualmente»; el recuento pegado al arm sigue síncrono y sin `await` delante. Dentro del
  mismo cierre la reutiliza (mismo almacén, misma ancla, menos de 10 min): repetirla tras «Esperar» dejaba más de 10 s
  sin la tarjeta en el simulador.
- Si la hora del sistema se movió más que el solape desde la lectura de fondo, esa lectura se descarta y se lee entero
  como antes (lo pidió el revisor con checklist: un reloj hacia atrás dejaba un hueco).

**Cifras** (Max, iPhone 17 Pro, iOS 27.2, historial de 6.000 altas y 3.000 cambios, sin ancla): leerlo entero en el hilo
principal lo bloqueaba **13,3 s**; con el arreglo, el mayor hueco del hilo principal durante la lectura de fondo fue
**59 ms** y el tramo que queda en él, **4,5 ms**. El mutante que vuelve a leer en el hilo principal tumba el test.

**Pruebas.** `YalaTests/CierreSesion231/RecuentoSinCongelarTests` (igualdad con la lectura entera, sin ancla, otra ancla,
salto de hora, hilo libre). Los cuatro casos de interfaz pasan 2 de 2 en local y salen de `qa/cuarentena.json`.

**Relacionado, sin tocar:** la card «Soltar la cuenta de grupos lee el historial entero en el hilo principal» es de la
misma familia; `scanHistory` le serviría con la misma forma (lectura de fondo + tramo), pero su lectura es otra
(`GroupsSyncClient.uncapturedGroupsChanges`).
