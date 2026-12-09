---
name: preferencia-de-medida-rompe-el-gate
description: Un `defaults write` en Yala Dev del simulador para medir (p. ej. hasCompletedOnboarding) sobrevive a -uitest-reset y tumba los XCUITest de la bienvenida; retíralo antes del gate
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: Lo que escribes para medir, lo borras antes del gate
---

Si para medir en el simulador escribes una preferencia en `com.jurgenschmidt.yala.dev` (el 6-dic, `hasCompletedOnboarding = YES` para saltar la bienvenida sin `-uitest`), bórrala con `defaults delete` (con `sim-lock.sh` delante) antes de correr el gate.

**Why:** `-uitest-reset` no la limpia. Dos casos de `WelcomeFreshStartAlertUITests` salieron rojos fijos dos veces («No apareció la vitrina de la bienvenida») y pasaron en cuanto se borró la clave. Parecía una regresión con su línea de fallo.

**How to apply:** al terminar una medida a mano en el simulador, lista lo que escribiste y deshazlo. Ante un rojo de la bienvenida u onboarding sin relación con el diff, lee primero `defaults read com.jurgenschmidt.yala.dev` del simulador.
