---
name: el-gesto-de-volver-se-prueba-con-xcuitest
description: Ni axe ni Device MCP disparan el gesto de volver desde el borde (simulador e iPhone 14); que no responda no dice nada de la app. Con XCUITest (press + drag desde dx 0.004) sí sale
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "El gesto de volver se prueba con XCUITest"
---

El 2026-12-28 el deslizar desde el borde izquierdo no cerraba el detalle de un presupuesto, ni en el simulador con
`axe swipe` ni en el iPhone 14 con Device MCP (`swipe`, `drag` y `go_back`). Parecía una regresión de la animación nueva.
Sin ella tampoco salía, y en el detalle de un pago planificado, que nadie había tocado, tampoco. En XCUITest salió a la
primera: `coordinate(dx: 0.004).press(forDuration: 0.05, thenDragTo:)`.

**Why:** costó varias vueltas en el teléfono buscando un fallo que era de la herramienta.

**How to apply:** el gesto del borde se afirma en un XCUITest, no a mano con axe o Device MCP. Antes de culpar al cambio, prueba
el mismo gesto en una pantalla que no tocaste.

Relacionado: [[conducir-simulador-con-axe]], [[conducir-el-iphone-real-con-device-mcp]].
