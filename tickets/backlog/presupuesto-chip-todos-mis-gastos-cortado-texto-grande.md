---
id: presupuesto-chip-todos-mis-gastos-cortado-texto-grande
status: backlog
area: budgets
priority: low
created: 2026-12-07
updated: 2026-12-07
source: encargo 2026-12-07-pulido-2-3-1
---

# Con el texto más grande, el chip «Todos mis gastos» del presupuesto se queda en «Todos mis…»

## Qué pasa

En el formulario de presupuesto, «¿Qué gastos cuenta?», con el texto de accesibilidad más grande (AX5) en el
iPhone 17 Pro, el chip «Todos mis gastos» no cabe. Antes del lote de pulido de 2.3.1 se salía de la tarjeta y se
cortaba a media letra («Todos mis gas»). El lote puso un tope de ancho a los chips para que el «+N» de categorías no
se perdiera, y desde entonces se acorta con «…» («Todos mis…»). Sigue sin leerse entero.

Una salida: con tamaños de accesibilidad, dejar que el texto del chip baje a dos líneas, o apilar los chips.
Capturas: `capturas/pulido-2-3-1/17pro-ax5/`.

## Cómo se reproduce

Simulador, Ajustes › Accesibilidad › Texto más grande al máximo, Planificación › Nuevo presupuesto.
