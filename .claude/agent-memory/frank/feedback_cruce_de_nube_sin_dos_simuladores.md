---
name: cruce-de-nube-sin-dos-simuladores
description: Si un encargo pide cruzar un dato de Modo Nube entre dos simuladores y Google pide la contraseña de test@yala-app.pe, el bot eligió (7-dic-2026) medirlo con el arnés E2E de staging y no pedir la contraseña
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Cruce de nube sin dos simuladores"
---

El 7-dic-2026 (verificación del logo en Modo Nube, build 4 de 2.3.1) el encargo pedía dos simuladores con Yala Dev en
`test@yala-app.pe`. En el simulador Google pide su contraseña y no está en ninguna máquina. El bot contestó: opción B,
**no pidas la contraseña ni la busques por otro lado**; mide el viaje con el arnés E2E de staging (dos stores, usuario A)
y usa el iPhone 14 como equipo visual solo si Yala Dev ya tiene esa sesión.

**Why:** la credencial no existe en `~/Secrets` y conseguirla por otra vía es justo lo que no se asume. El arnés prueba el
canal de punta a punta contra el servidor real en 30 s.

**How to apply:** prueba temporal en `YalaTests/<Carpeta>/` copiando `CloudSyncE2EStagingTests` (si `YalaTests` no está en
el `toca:`, se corre, se borra y la fuente va al informe como `.swift.txt`). Tres cosas medidas: (1) aísla
`SyncCapability.defaults` SIN nivel y haz un pull primero en cada store, así el Worker tiene que anunciar el manifest él
mismo; (2) el usuario A (`i5-user-a@test.yala`) entra con contraseña, así que Yala Dev del iPhone 14 nunca ve lo que
escribe el arnés; (3) si la Mini tiene otra sesión de Yala viva, córrelo en la Max con la contraseña pasada por `ssh` a
la variable `TEST_RUNNER_USER_A_PASS` de esa corrida, sin escribirla en disco. Di en el cierre qué quedó probado solo con
datos. Relacionado: [[medir-miles-de-filas-en-la-nube-contra-staging]], [[secretos-de-staging-en-la-mini]].
