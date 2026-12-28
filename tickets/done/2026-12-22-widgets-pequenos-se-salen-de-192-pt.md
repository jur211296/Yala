---
id: 2026-12-22-widgets-pequenos-se-salen-de-192-pt
status: done
priority: low
area: panel
created: 2026-12-22
updated: 2026-12-28
source: lote 1 de la build 7 (card YAL-677)
---

# Los widgets pequeños del Panel se salen de sus 192 pt con texto grande o con cuatro necesidades

## Qué se midió (22-dic-2026, hoja de ayuda del widget, iPhone de 375 pt)

- «Necesidades» pequeño con gastos «Sin clasificar» lleva cuatro filas y no cabe en 192 pt ni con el texto normal: la
  tarjeta crece por arriba y por abajo y se pinta encima de lo que tiene al lado.
- Con texto de accesibilidad (AX3) pasa también en «Entradas y salidas», «Top categorías» y «Top subcategorías»
  pequeños. «Necesidades» y «Top subcategorías» ya se salen con `xxxLarge`.
- En la ayuda quedó arreglado (la vista previa crece o topa su letra). **En el Panel no se tocó ni se miró**: los mismos
  widgets llevan allí el mismo `.frame(height: WidgetSize.smallHeight)`, así que se espera lo mismo (inferido).

## Otra cosa de la misma hoja

- El chip «Sigue el período elegido» se corta contra el borde derecho con texto de accesibilidad en 375 pt
  (`WidgetInfoChipView`, dentro de `FlowLayout`).

## Por dónde

`BudgetsWidget` ya lo resuelve con `SmallCardMinHeightLayout` (mínimo 192 y crece con su contenido, a la par de su
pareja), y `ScheduledPaymentsWidget` con `minHeight`. Mirar primero el Panel con texto grande.

## Resolución (2026-12-28, YAL-791)

En el Panel pasaba lo mismo, y «Necesidades» con cuatro filas se cortaba también con el texto normal. Las nueve tarjetas
pequeñas usan ahora el molde de Presupuestos (`smallCardMinHeight`): mínimo 192 pt, crecen con su contenido y se quedan en
la letra AX1. Las parejas de Tendencias y Distribución miden lo mismo. Con texto normal solo cambia «Necesidades». El chip
de la ayuda pasa a otra línea. De paso, con texto de accesibilidad los importes de esas filas ya no se cortan ni se
encogen hasta no leerse. Pruebas: `YalaTests/LotePanelTextoGrande/`.
