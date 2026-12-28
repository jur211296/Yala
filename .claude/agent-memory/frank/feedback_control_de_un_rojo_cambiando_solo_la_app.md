---
name: feedback-control-de-un-rojo-cambiando-solo-la-app
description: Para saber si un XCUITest rojo viene de la base, cambia Yala.app en Build/Products por la de la base y repite con test-without-building; 3 min, sin recompilar
metadata:
  type: feedback
  titulo: Control de un rojo cambiando solo la app
  indice: medir-y-entregar
---

Si el gate da XCUITest rojos que parecen ajenos, el control contra la base no pide otro worktree ni recompilar: guarda la
`Yala.app` de la base al empezar (la misma de las capturas del «antes»), ponla en
`DerivedData/Build/Products/Debug-Dev-iphonesimulator/` en lugar de la tuya y repite solo esos casos con
`test-without-building`. Al acabar, devuelve la tuya.

**Why:** el 2026-12-28 (YAL-791) tres rojos salieron iguales con la app de la base; probarlo costó ~3 min frente a ~15 de
compilar otra vez. Eran pruebas viejas: la pantalla había cambiado y nadie las corrió en su PR.

**How to apply:** vale cuando el PR no toca `YalaUITests/`. Deja el rojo en un ticket con la causa y el commit que lo trajo.
