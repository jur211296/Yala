---
name: reference-captura-ax5-de-una-hoja
description: Para capturar una hoja con texto AX5 sin XCUITest, ábrela a tamaño normal y sube el texto en vivo con simctl ui content_size; lanzar ya en AX5 deja la navegación por axe sin salida
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Captura AX5 de una hoja: subir el texto con la hoja abierta"
---

Para una captura AX5 de una hoja (un formulario) conduciendo con `axe`, **no lances la app ya en AX5**: ábrela a
tamaño normal, abre la hoja y entonces `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`;
espera ~3 s, captura y vuelve con `content_size large`.

**Why:** 2026-12-12, fondo de los campos (YAL-404). Lanzada con `-UIPreferredContentSizeCategoryName` AX5, la barra
de chips de Planificación no cabe (solo se ve «Presupuestos») y el botón «Agregar» de Cuotas no existe en el árbol:
`axe tap --id` falla aunque se desplace. Con la hoja abierta y el texto subido en vivo, la captura sale en un intento.
Una hoja puede rehacerse al cambiar el tamaño (regla de `swiftui-ds.md`): sirve para mirar color y distribución, no
para probar que conserva lo escrito.

**How to apply:** capturas de antes/después con texto grande en una sesión sin conductor XCUITest.
