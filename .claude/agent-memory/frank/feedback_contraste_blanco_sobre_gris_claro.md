---
name: contraste-blanco-sobre-gris-claro
description: Criterio de tono de Jürgen para controles sin vidrio — superficie blanca con sombra suave sobre el fondo gris claro; ni rellenos grises ni tintes de marca (morado no)
metadata:
  type: feedback
  indice: raiz
  titulo: "Contraste: blanco sobre gris claro"
---

Cuando un control deja el vidrio (tirones 2.3.1 · 4, 5-dic-2026), el contraste sale de una **superficie blanca con
sombra suave y difusa sobre el fondo gris claro**, como las tarjetas. No de rellenar el botón de gris, y no de un tinte
del color de marca.

**Why:** vio el relleno gris translúcido en Registros y dijo «esos fondos están un poco demasiado grises, no me
encanta». A la propuesta de tinte morado respondió «morado no». Mandó una referencia de otra app: píldoras, chips y
botones redondos en blanco puro con sombra suave, sin borde marcado, y tarjetas blancas de esquinas amplias.

**How to apply:** en claro, `theme.card` + sombra suave; en oscuro, la misma idea con una superficie un poco más clara
que el fondo, no un gris plano. Al proponer tonos, 2 variantes como mucho dentro de esa dirección, con capturas de
Registros y del Panel en claro y en oscuro. Relacionado: [[auditoria-ui-glass-se-queda-jerarquiza]],
[[tarjetas-blancas-identidad]].
