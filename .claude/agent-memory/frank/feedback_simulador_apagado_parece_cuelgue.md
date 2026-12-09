---
name: simulador-apagado-parece-cuelgue
description: Un XCUITest que se queda en «Wait for app to idle» ~3 min y reinicia el runner puede ser el simulador apagado, no la app colgada; mirar `simctl list` antes de muestrear.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Simulador apagado parece cuelgue"
---

3-dic (lote L09): un XCUITest nuevo se quedó en «Wait for com.jurgenschmidt.yala.dev to idle» ~3,5 min tras tocar la
Bandeja, «Restarting after unexpected exit» y cero casos; la consola de la app se cortaba justo tras «PERF bandeja». Parecía
un bucle en el emparejador recién tocado. Era el simulador: `simctl list` lo daba `Shutdown`. Rearrancado, la misma
pantalla pintó en 0,5 s y la app quedó al 0 % de CPU.

**Why:** casi gasto el diagnóstico en un `sample` y en revisar un bucle que terminaba por construcción.

**How to apply:** ante ese síntoma, primero `xcrun simctl list devices | grep <udid>`; si está apagado, `simctl boot` y
repetir una vez. El primer `axe` tras el arranque puede dar «Timed out creating the simulator remote automation session»:
repetirlo. Relacionado: [[ui-tras-yalatests-entero-reinicia-el-simulador]].
