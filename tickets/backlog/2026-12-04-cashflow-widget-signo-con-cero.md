---
id: 2026-12-04-cashflow-widget-signo-con-cero
status: backlog
priority: low
area: "panel, formatting"
created: 2026-12-04
updated: 2026-12-04
source: "encargo pulido 2.3.1"
---

# Flujo de caja del Panel: el signo «+» se decide antes de redondear

`CashFlowWidget` pone «+» con `net >= 0` y formatea con `formatK`. Un neto que se pinta 0 sale «+0», y uno negativo que redondea a 0 sale «-0». Es la misma familia que el «+0%» arreglado en `PreviousPeriodHelper` (pulido 2.3.1).

## Hecho cuando

El signo sale del valor que se pinta, con tests en el límite.
