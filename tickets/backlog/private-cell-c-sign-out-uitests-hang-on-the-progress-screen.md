---
id: private-cell-c-sign-out-uitests-hang-on-the-progress-screen
status: backlog
priority: medium
area: "session-sign-out, qa"
owner: frank
card: tablero-cerrar-sesion-privada-se-queda-en-quitan-s7p6
created: 2026-12-08
updated: 2026-12-08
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
