---
name: primer-caso-tras-arrancar-el-simulador-calentar-la-app
description: El primer XCUITest tras arrancar un simulador (o tras cambiarle el .app) muere en uitest_ready a los 100 s o espera 60 s por gesto; instalar y lanzar la app a mano antes lo evita
metadata:
  type: feedback
  titulo: Calienta la app antes del primer XCUITest
  indice: simulador-y-capturas
---

En el lote L28 (15-dic-2026, Max, iOS 27.2) el primer caso tras `simctl boot` falló tres veces en `waitForUITestReady(90)`, y una
corrida en frío tardó 632 s donde el mismo binario en caliente tardó 34 s («App animations complete notification not received»,
60 s por gesto). Con la app base pasó lo mismo, así que no era el cambio.

**Why:** parece una regresión tuya (la base en caliente daba 30 s) y gasta el presupuesto de pruebas de interfaz.

**How to apply:** tras arrancar, `simctl install` + `launch … -uitest` + 45 s + `terminate`, y después la corrida. Y antes de creerte que
tu código es lento, repite el mismo binario en caliente. Para probar los dos tamaños de texto en un solo arranque, la prueba puede
pedir el tamaño por un fichero y un bucle en el Mac aplicarlo con `simctl ui <udid> content_size` (molde: `LoteL28CapturasUITests`).

**Tras un `simctl erase` pasa lo mismo** (30-dic-2026, Mini): el caso que en caliente tarda 38 s tardó 893 s. Si borras el
simulador porque un test lo pide («modo teclado físico»), calienta la app antes de repetirlo.
