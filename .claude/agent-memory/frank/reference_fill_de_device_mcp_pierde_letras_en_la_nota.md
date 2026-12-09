---
name: fill-de-device-mcp-pierde-letras-en-la-nota
description: En el simulador, `fill` de Device MCP sobre la nota de «Nuevo registro» deja «A» o «PRUEBA’a» en vez del texto; `type_text` tras tocar el campo lo escribe entero
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "fill de Device MCP pierde letras en la nota"
---

Medido el 6-dic-2026 (barrido de 2.3.1, iPhone 17 Pro, iOS 27.2): `fill` de Device MCP sobre el campo de nota de
«Nuevo registro» dejó «A» al pedir «Almuerzo barrido» y «PRUEBA’a» al pedir «PRUEBA-almuerzo». Con el campo ya
enfocado, `type_text` escribió el texto entero. En el monto, en el buscador de logos y en «Línea personalizada»
`fill` funcionó.

**Why:** casi lo anoto como bug de la app. A mano no se reproduce; es la velocidad del tecleo de la herramienta contra
un campo que se repinta al escribir (sugerencias, atajo «!»).

**How to apply:** en la nota de un registro, toca el campo y escribe con `type_text`; si `fill` deja el texto cortado,
repite así antes de sospechar de la app. Device MCP no deja `HardwareKeyboardLastSeen` puesto (medido el mismo día):
los XCUITest siguientes pasaron sin borrar el simulador.
