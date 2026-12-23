---
id: projection-approximate-mark-has-no-threshold
status: backlog
priority: low
area: "cash-flow, currency"
created: 2026-12-22
updated: 2026-12-22
source: "Revisor con checklist de YAL-698 (22-dic-2026)"
---

# En las proyecciones, el «≈» sale aunque lo dudoso pese casi nada

El Saldo proyectado, «Al 30 tendrías» y el Flujo de caja se marcan «≈» con que un solo importe se haya convertido
(`ProjectedFlowBuilder.futureDatedFlows`, `PrestamosEnFlujo.filas` y `fechados`). Un préstamo de 5 USD marca un saldo de
S/ 42,000. El resto de la app pide que lo dudoso llegue al 5 % de la cifra (`ApproximateMarkThreshold`).

Falta decidir: aplicar el umbral también aquí, o dejar escrito en `currency-fx.md` que las proyecciones están exentas.
