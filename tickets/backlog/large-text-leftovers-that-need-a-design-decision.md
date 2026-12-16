---
id: large-text-leftovers-that-need-a-design-decision
status: backlog
priority: low
area: "a11y, design-system, iphone, ipad, duo"
created: 2026-12-15
updated: 2026-12-15
source: "lote L28 (2026-12-15): lo que quedó de large-text-leftovers-outside-the-main-iphone-screens y small-screen-leftovers-after-the-iphone-se-audit"
---

# Con el texto muy grande, lo que pide una decisión de diseño

Nada de esto corta un importe ni deja un botón fuera. Los puntos vienen de los dos tickets cerrados en el lote L28 y **no se
volvieron a medir** en él: mide cada uno antes de tocarlo.

1. **Cifra grande de Registros, Estadísticas, Pagos planificados y las pantallas de éxito**: no crece con el texto y a AX5 queda
   menor que lo de alrededor. En las de éxito se vio el 15-dic. El Panel ya crece (`HeroMonthView.figureFont`).
2. **Tutorial**: tope en AX1 porque sus páginas no tienen scroll.
3. **Tipo de cambio de la transferencia**: tope en AX1 en su fila; lo nativo sería apilar «1 USD =» sobre la tasa.
4. **Panel**: título del widget pequeño de presupuestos y eje de fechas de Tendencias.
5. **Detalle de registro y de gasto de grupo**: al desplazar, el texto pasa por debajo de los botones de la barra, que no
   tienen fondo. En el gasto de grupo se vio el 15-dic en el iPhone SE.
6. **Títulos grandes del sistema** («Planificaci…»): iOS los trunca.
7. **iPhone Duo cerrado**: la fila de pestañas pasa por detrás de la barra vertical.
8. **iPad**: las hojas de la oferta Pro y de la Bandeja no crecen; «Restaurar compras» cortado a tamaño normal.
9. **Oferta Pro**: la etiqueta «Ahorra 49%» y «Anual» se parten.
10. **Gasto guardado**: «Delivery · Alimentación» va en una fila y a AX5 parte las dos palabras. Se vio el 15-dic en el 17 Pro Max.
