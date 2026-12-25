---
id: presupuesto-al-crear-sin-marca-de-aproximado
status: done
priority: low
area: "budget-creation-wizard, yala-ia-guiados"
created: 2026-12-23
updated: 2026-12-24
source: "revisor con checklist del PR de «La Gota pregunta» (YAL-726)"
---

# Al crear un presupuesto, «Te quedan» no lleva «≈» con una tasa provisional

La lista de presupuestos marca con «≈» lo que sale de una conversión provisional (`BudgetRowView`). La tarjeta que se ve
mientras se crea uno no: ni en Primeros pasos y «Nuevo presupuesto» (`FirstBudgetCardPreview`) ni en el chat
(`ChatGuidedFlowCard`, la tira del presupuesto). Es anterior a «La Gota pregunta», pero ahora la tarjeta se ve desde la
primera pregunta.

**Qué haría falta:** pasar a esas dos tarjetas si lo gastado incluye tasas provisionales y pintarlo con la marca común.

## Hecho

En el lote `lote-conciliacion-bandeja-post-tf` (YAL-742).
