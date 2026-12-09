---
name: en-dev-google-lo-eliges-tu
description: Para entrar en Yala Dev (staging) en el iPhone 14, Google con la sesión ya abierta y la cuenta la eliges tú; no pedirle Face ID para Apple
metadata:
  type: feedback
  indice: raiz
  titulo: "En dev, Google lo eliges tú"
---

En Yala Dev (staging), para crear o abrir una cuenta de Yala en el iPhone 14, se entra con **Google** y la cuenta la
toca Frank en la hoja de `accounts.google.com`: Jürgen lo dijo el 28-nov-2026 («Es dev, puedes hacer clic tú en la
cuenta que quiera usar si ya está loggeada»), cuando le iba a pedir Face ID para «Continuar con Apple».

**Why:** Apple exige su Face ID; Google con la sesión de Safari abierta solo pide elegir la cuenta, y en dev eso no es
una decisión suya. Device MCP sí alcanzó esa hoja ese día (contra lo que decía [[conducir-el-iphone-real-con-device-mcp]]).

**How to apply:** «Entrar con Google» → «Continuar» del sistema → elegir **jur211296@gmail.com** (abre directo). La de
pruebas test@yala-app.pe pide contraseña: no sirve. Antes de tocar, `get_foreground_app`: si Jürgen tiene otra app
delante, está usando el teléfono, y se para (el 28-nov un toque cayó en su chat).
