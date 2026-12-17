---
id: private-cell-c-sign-out-uitests-hang-on-the-progress-screen
status: done
priority: medium
area: "session-sign-out, qa"
owner: frank
card: tablero-cerrar-sesion-privada-se-queda-en-quitan-s7p6
created: 2026-12-08
updated: 2026-12-16
source: "gate del lote L24a (2026-12-08): dos rojos de interfaz que ya estaban en origin/2.4"
---

# Dos XCUITest de la celda C del cierre privado se quedan en «Quitando tus datos…»

## El problema

En el simulador, al cerrar la sesión privada con la sesión de la nube que sobrevive (seam `signOutKeepsSession`), el
cierre se queda girando en «Quitando tus datos de este dispositivo… Mantén Yala abierta hasta que termine.»
(`signout_progress_screen`) y no enseña nunca el aviso de que la sesión sigue abierta. Si esto también pasa en un
teléfono, la persona se queda delante de una pantalla que no termina.

Rojos:

- `SessionExitsPerCellUITests.test_privateCell_C_signOutWithASurvivingSession_stopsAndSaysSo` (`:154`)
- `SessionExitsPerCellUITests.test_privateCell_C_signOutAfterAFailedMigrationWithNothingPending_isNoLongerStoppedByIt` (`:298`)

## Lo medido (2026-12-08, Mini, iPhone 17 Pro iOS 27.2, scheme Yala Dev)

- Salen rojos **con el código de `origin/2.4` (7a6dfc9f42) sin cambios**: A/B con los cuatro ficheros del lote L24a
  devueltos a la base y sus pruebas apartadas. Mismo aserto, ~145 s cada uno. Centinela 0 en las dos corridas: no hubo
  otra corrida encima.
- Ninguno armó el borrado: no sale `signout_relaunch_screen` y `cloudSync.signOutWipeArmed` no está en el plist del
  simulador tras la corrida.
- La última jerarquía de UI del `.xcresult` enseña el Panel debajo y, en otra ventana, `signout_progress_screen` con su
  indicador girando, durante los 120 s de espera del test.
- No se ha averiguado dónde se queda. Candidatos sin medir: la espera del export de iCloud de la celda C (45 s) y lo
  que viene después en `finalizeSessionExit` → `armAfterCredentials`.

## Plan

1. Correr uno de los dos con el log de la app (`print` de `CloudSessionSignOut`) y ver el último paso que imprime.
2. Bisecar entre el último commit en que la nocturna los dio verdes y `origin/2.4`.
3. Arreglar la causa. Si es del test y no del producto, arreglar el test. Mientras tanto, si estorba, cuarentena
   (`qa/cuarentena.json`) con dueño y fecha.

## Medido el 2026-12-16 (encargo bugs-cierre-privado-y-vuelta-icloud-migrada)

- Reproducido 1 de 1 en la Mini (iOS 27.2, `origin/2.4` en 1b1644d55b): rojo a los 150 s.
- El log de la app (`subsystem com.yala`) se corta en `CloudSignOut started path=private`. No sale ni el `NSLog` de
  `PrivateSignOutExportGate: vueltas=…`, que escribe la espera del export de iCloud al terminar, ni ningún bloqueo. O sea:
  el cierre sigue dentro de la espera del export (o de la lectura del historial que la precede) los 120 s.
- En esos 2,5 min la app escribió 1,5 millones de líneas de log, casi todas de XCTest leyendo el árbol de accesibilidad
  (~88.000 lecturas de elementos, 623.000 consultas de `XCTQueryDebugLogging`). El bucle de la prueba
  (`exportPending.exists` + `survived.waitForExistence(timeout: 2)`) consulta sin pausa, y eso ocupa el hilo principal,
  que es donde corre la espera. Es la misma familia que anotó el arreglo H1 de 2.3.1 («con el XCUITest consultando la
  pantalla a la vez las 45 vueltas pasaban de 150 s»), y el reloj de pared que puso H1 no basta aquí.
- **Sin aislar**: si sin XCUITest encima el cierre también se queda. Conducir el simulador a mano con `axe` no llegó a la
  fila de «Cerrar sesión» (los gestos abrían «Cómo usas Yala»).
- Las dos pruebas quedan en `qa/cuarentena.json` hasta el 2026-12-30.

### Siguiente paso

1. Medir sin XCUITest: lanzar con `-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed minimal
   -uitest-sign-out-keeps-session`, llegar a «Cerrar sesión» a mano (o con Device MCP) y mirar en el log si sale
   `PrivateSignOutExportGate: vueltas=` antes de 60 s. Si sale, el problema es de la prueba: espaciar las consultas del
   bucle (p. ej. un `sleep` corto entre lecturas, o esperar primero a que desaparezca `signout_progress_screen`).
2. Si no sale, añadir rastro (`CloudSyncBreadcrumb`) a cada paso entre `signOutStarted` y `finalizeSessionExit` y
   bisecar con eso.

## Resuelto el 2026-12-16 (YAL-488)

**Era del producto, no de la prueba.** Antes de empezar su espera de 45 s, el cierre cuenta los cambios sin subir leyendo
el historial. Averiguaba el nombre de cada atributo describiendo su keypath (`String(describing:)`, que busca el símbolo
en el binario: ~1 ms) una vez por atributo y por cambio. Ese tramo no tiene techo y la pantalla solo dice «Quitando tus
datos…». Sin ancla de export —el simulador, o un teléfono cuyo espejo nunca terminó uno— se lee el historial entero.

Medido en la Max (iPhone 17 Pro, iOS 27.2, Debug), **sin XCUITest**, desde `CloudSignOut started` hasta
`PrivateSignOutExportGate: vueltas=`:

| Historial del almacén | Antes | Con el arreglo |
|---|---|---|
| recién instalado | 45,8 s | — |
| 60.000 cambios | 115,2 s | 46,0 s |

- El almacén de pruebas (`YalaModel-UITest`) no se borra entre arranques: `-uitest-reset` quita las filas y deja el
  historial, que crece ~500 cambios por arranque. Por eso caía al final de una tanda larga y no en un simulador nuevo.
  Que la Mini tuviera ese historial el 8 y el 16-dic es **inferido**: su simulador se borró antes de poder mirarlo.
- La hipótesis del 16-dic (las consultas del bucle ahogan la espera) explica solo una parte: con la app frenada igual, la
  espera da 40 vueltas sin XCUITest, 26 con la espera nueva y 15 con el bucle. La espera de las tres pruebas vive ahora en
  `XCUIApplication.waitForPrivateSignOutNotice`.
- El arreglo: `PersonalExportPendingCounter.attributeLabel` recuerda cada nombre. 9.000 cambios: de ~12 s a 27 ms.
- Las dos pruebas pasan 3 de 3 con 61.000 cambios de historial y salen de la cuarentena.
