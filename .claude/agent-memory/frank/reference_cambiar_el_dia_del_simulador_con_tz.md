---
name: cambiar-el-dia-del-simulador-con-tz
description: Para correr un XCUITest en otro día sin tocar la prueba ni el reloj de la Mac, launchctl setenv TZ dentro del simulador; mueve hasta ±1 día
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Otro día en el simulador, con TZ"
---

`xcrun simctl spawn <udid> launchctl setenv TZ Pacific/Pago_Pago` (UTC-11) deja el simulador en ayer; `Pacific/Kiritimati` (UTC+14), en
mañana. Vale para la app y para el runner de la prueba, que leen `.now` con su calendario. Va después de `sim-reiniciar.sh` y con
`test-without-building`; al acabar, `launchctl unsetenv TZ` y apagar.

Medido el 2026-12-30 (YAL-858): una prueba que elige «el día de mañana» como día de cobro cae un día 30 si el mes anterior no llega a 31.
Con Samoa (día 29) pasó entera, y eso separó el defecto de la prueba de un fallo de mi cambio sin compilar la base.
