---
id: 2026-12-04-signout-progress-screen-uitest-rojo-en-2-3-1
status: done
priority: medium
area: "session-sign-out, qa"
created: 2026-12-04
updated: 2026-12-05
card: tablero-xcuitest-rojo-en-2-3-1-no-sale-la-pantal-b227
source: "gate de la adopción de la recarga en caliente (2.3.1), 4-dic-2026"
---
# XCUITest rojo en 2.3.1: no sale la pantalla de «cerrando sesión»

`SignOutProgressScreenUITests.test_signOut_showsItsOwnScreen_andGivesAjustesBackWhenItStops` cae en la
línea 43: tras confirmar «Cerrar sesión», `signout_progress_screen` no aparece en 5 s.

Medido el 4-dic en la Max (iPhone 17 Pro, iOS 27.2), con el centinela del simulador en verde (corrida sola):

- 2 de 2 con el cambio de la recarga en caliente (corrida del gate y repetición aislada).
- 1 de 1 con `Yala/App/YalaApp.swift` de `origin/2.3.1`, sin el cambio: el rojo es de la base.

Siguiente paso: bisecar desde 7dc2f521e (el commit que añadió la pantalla) y mirar el vídeo del xcresult. Hecho cuando pase 3 de 3 en 2.3.1
o quede en `qa/cuarentena.json` con su motivo.

## Resultado (lote nocturno B, 5-dic-2026)

**Pasa 3 de 3 en `origin/2.3.1` de hoy** (Mini, iPhone 17 Pro, iOS 27.2, corridas aisladas con `sim-lock`): 117,6 s,
116,6 s y 116,2 s. La pantalla sale ~1 s después de confirmar. Una cuarta y una quinta corrida, con el borrado del cierre
armado en el simulador y sin el arreglo de `-uitest-reset`, también verdes (119,3 s).

**Causa: sin nombrar.** No se reproduce en la Mini, así que no hubo nada que bisecar desde 7dc2f521e. Dos hipótesis
descartadas con medida: (1) el arreglo del pulido mergeado el 5-dic (solo añade `transientProgressCount`, una función
pura que la pantalla no usa); (2) un borrado armado que quedara en el simulador de la Max (refutada: con la marca puesta
pasa igual). Lo que queda, sin medir: el entorno del simulador de la Max.

**Ojo con el margen:** el caso dura ~117 s y su bucle final espera el aviso hasta 120 s desde que empieza el bucle. En un
runner lento puede quedarse corto; si vuelve a caer, mirar primero en qué aserción cae (la del 4-dic caía en la línea 43,
no en el bucle).

Siguiente paso, si vuelve a salir rojo en la Max: correrlo allí con `-resultBundlePath` y mirar el vídeo.
