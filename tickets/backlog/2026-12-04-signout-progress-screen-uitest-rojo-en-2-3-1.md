---
id: 2026-12-04-signout-progress-screen-uitest-rojo-en-2-3-1
status: backlog
priority: medium
area: "session-sign-out, qa"
created: 2026-12-04
updated: 2026-12-04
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
