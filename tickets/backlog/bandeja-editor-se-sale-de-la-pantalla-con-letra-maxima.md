---
id: bandeja-editor-se-sale-de-la-pantalla-con-letra-maxima
status: backlog
priority: low
area: "inbox-crud"
created: 2027-01-01
updated: 2027-01-01
source: Encontrado en la sesión de YAL-926, al capturar con letra de accesibilidad máxima.
---
# El editor de la Bandeja se sale de la pantalla con la letra al máximo

Con la letra de accesibilidad al máximo (AX5), el editor de un borrador de la Bandeja mide más que la pantalla y se corta
por la derecha.

## Medido

iPhone 17 Pro (402 pt), iOS 27.2, borrador de S/ 42.50, 1-ene-2027:

- La fila del monto va de 16 a 460 pt, y la de fecha, cuenta y etiquetas, igual.
- La columna entera se ensancha con ellas: «Guardar» va de 244 a 456 pt.
- Con un gasto elegido como devolución, la X de la tarjeta (400 a 444 pt) queda fuera. Se quita eligiendo una categoría.

Inferido: viene de antes de YAL-926, porque las filas que sobresalen no cambiaron.

## Qué hacer

Que la fila del monto y la de chips no pidan más ancho que la pantalla, en `InboxDraftEditSheet`. Mirar antes si a
Nuevo registro le pasa lo mismo: no se midió.
