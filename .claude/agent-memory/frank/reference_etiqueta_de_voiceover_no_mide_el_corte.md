---
name: etiqueta-de-voiceover-no-mide-el-corte
description: En XCUITest el label de un chip con accessibilityLabel va entero aunque en pantalla se corte; medir por posición o captura
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "La etiqueta de VoiceOver no mide el corte"
---

El chip de la cuenta de «Esto leí» decía «Cuenta Princi…» en el SE y `chip.label` devolvía «Cuenta Principal»: lleva
`.accessibilityLabel` propio. Una prueba que mire el `…` del label pasa con el bug dentro (medido el 29-nov-2026, el
«antes» salió verde). Se mide por el marco (la cuenta bajó a su línea: `chip.minY > fecha.maxY`) o mirando la captura.
