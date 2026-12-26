---
name: iphone-14-por-la-mini-y-permisos-antes-de-bloquear
description: Desde la Max, el iPhone 14 se conduce por ssh con el device-mcp-cli de la Mini si está por cable allí; y antes de bloquearlo se comprueba el permiso de notificaciones, porque desbloquear pide el código de Jürgen
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "iPhone 14 por la Mini, y permisos antes de bloquear"
---

Medido el 2026-12-25 (tarjeta del correo por canal, YAL-774).

- **La Max no lo alcanza si está por cable en la Mini** (`devicectl` error 1011, Device MCP no lo lista). Frank aprobó
  conducirlo con `ssh mini '".../device-mcp-cli" … --device <UDID>'`. El hook del candado no ve esas llamadas: hay que
  tomarlo con una llamada MCP al UDID (aunque falle) y renovarlo, porque caduca a los 20 min.
- **Antes de bloquear, provoca un aviso y míralo llegar.** Yala Dev decía «Permitido» y aun así iOS solo entregaba al Centro de
  notificaciones (Ajustes › Yala Dev: sin pantalla de bloqueo, tiras ni sonidos), así que bloqueado no se veía nada. Tras
  bloquear, mirarlo pide el código. Costó dos rondas de desbloqueo de Jürgen y un informe con la causa equivocada.
- **Haz la limpieza antes de la última pasada bloqueada**: después, la Bandeja también pide el código.
- **Un `select_device` desde la Max puede engancharse minutos después por Wi-Fi** y quitarle el espejo a la Mini («Another app is
  mirroring»): `devices reconnect` en la Mini lo recupera.
- **Con el iPhone bloqueado sí van** el Centro de control (modo avión incluido), las capturas y `elements`; el registro del
  sistema, no («the device is locked»).
- **iOS despierta a Yala al abrir la tarjeta aunque esté cerrada deslizándola**: para saber quién la cierra, sin red o
  terminando el proceso con `devicectl`.
- **Un `elements` sobre el Centro de control parece «la tarjeta ya no está»**: comprueba que sale «Bloqueado».

Ver [[conducir-el-iphone-real-con-device-mcp]], [[el-iphone-14-lo-ve-tambien-la-otra-maquina]].
