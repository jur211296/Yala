---
id: uitest-reset-keeps-the-sign-out-wipe-arm
status: done
priority: very-low
area: "qa, sesiones"
created: 2026-09-26
updated: 2026-12-05
card: tablero-xcuitest-el-borrado-del-cierre-de-sesion-8v73
source: "review adversarial de `sign-out-exits-do-not-verify-the-cloud-session-closed` (2026-09-26)"
---

# Un XCUITest de cierre de sesión que falla deja el borrado armado en el simulador

## El problema, en lenguaje de QA

`SessionExitsPerCellUITests.test_privateCell_C_signOutWithASurvivingSession_stopsAndSaysSo` confirma un cierre de sesión
real. Con el arreglo se para antes del arm; si alguna regresión lo deja llegar al arm, `cloudSync.signOutWipeArmed` queda escrito
en el simulador y **`-uitest-reset` no lo limpia**. Lo leen varios sitios en la misma corrida (`NotificationService`,
`InboundCaptureDrain`, `WidgetDataCache`, el bootstrap…), así que otras suites salen rojas sin relación aparente, y el siguiente
arranque MANUAL del simulador borra el store.

## Lo medido (2026-09-26)

- El ejecutor del borrado no corre bajo `-uitest`; el arm sí se escribe (`armSignOutWipe` no tiene guard de test). Tres
  docblocks de `UITestHooks` lo avisan, y por eso los demás tests de salida no confirman.
- Cazado por la review adversarial de `sign-out-exits-do-not-verify-the-cloud-session-closed`.

## Qué habría que decidir

Si `-uitest-reset` debe retirar también los arms de `cloudSync.*` del cierre de sesión bajo `isUITesting`. Cambia una
propiedad que hoy está documentada como «sobrevive a propósito».

## Medido en 2.1 (triage 2026-10-08)

- `UITestHooks.swift:279` sigue documentando que `-uitest-reset` no limpia las claves `cloudSync.*`, y `armSignOutWipe` no tiene guard de test.

Triage 2026-10-08: abierto · very-low → very-low · solo muerde si una regresión deja llegar al arm en un XCUITest.

## Hecho (lote nocturno B, 5-dic-2026)

Decidido: `-uitest-reset` retira el arm (y su pareja «incluye grupos»), solo en modo de pruebas
(`UITestHooks.retireSignOutWipeArmForReset`, llamada desde el bloque de reset de `AppBootstrapper`). Fuera de pruebas
nada cambia, y una prueba que relanza SIN reset conserva el arm que acaba de escribir.

**Qué prueba lo deja armado, medido:** `WipeAndDeleteAccountLandingUITests.test_deleteAccount_closesTheSession_andLandsOnTheWelcome`
recorre «Eliminar mi cuenta» hasta el Welcome; al terminar, el plist de la app en el simulador tiene
`cloudSync.signOutWipeArmed = true`. Con eso, `InboundCaptureDrain` corta en `guard !wipeArmed` y Apple Pay, Siri y el
aviso del banco no llegan a la Bandeja.

**Antes y después, en orden (prueba que arma → prueba que drena), iPhone 17 Pro, iOS 27.2, Mini:**

- Sin el arreglo: tras la prueba que arma, la marca sigue `true` también después de otra corrida con `-uitest-reset`.
- Con el arreglo: tras la prueba que arma, `true`; tras `AvisoBancoPushUITests.test_laFila_ensenaSugeridoPorYalaIA`
  (con `-uitest-reset`), la marca ya no está. Las dos pruebas, verdes.
- Aviso: ese testigo del banco pasa también con la marca puesta (no depende del drenaje que la mira), así que la
  medida discriminante es la marca, no su verde. Una prueba de interfaz que afirme un borrador de Apple Pay tras el arm
  sería mejor testigo: no existe todavía.

Pin del cableado: `YalaTests/LoteNocturnoB/UITestResetRetiraElBorradoArmadoTests`.
