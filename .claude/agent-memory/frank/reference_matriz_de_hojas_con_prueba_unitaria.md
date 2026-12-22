---
name: matriz-de-hojas-con-prueba-unitaria
description: Para revisar una misma hoja SwiftUI en muchas combinaciones (widget × tamaño × ancho × tema × mascota × letra), una prueba unitaria temporal que la pinta en una UIWindow da 140 capturas en 2,5 min
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: Matriz de hojas con una prueba unitaria
---

El 22-dic-2026 (ayuda de los widgets, 13 hojas × 3 tamaños × 4 formas) una prueba temporal en `YalaTests` montó la hoja en
`UIWindow(windowScene:)` con el tamaño que quise (375 o 440 pt), `overrideUserInterfaceStyle` y `\.dynamicTypeSize`, y la
guardó con `drawHierarchy` en una ruta absoluta del scratchpad (el simulador escribe en el disco del Mac). Datos:
`DevSeedService().seed(profile: .realista)` sobre `makeTestContext()` y un `PanelViewModel` propio. Se mira con
`magick montage`.

- No hace falta compilar `YalaUITests` ni navegar; se borra antes del gate.
- Las capturas de pantallas enteras (barra, navegación) siguen con XCUITest: [[capturas-con-prueba-temporal-no-con-axe]].
- **La semilla no siempre sale igual**: en una pasada perdió las categorías, y ese «fallo» enseñó el caso de cuatro
  filas que las otras no tenían. Con datos bonitos no se ve el desborde: mete el máximo de filas a propósito.
