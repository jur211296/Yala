---
id: 2026-12-04-mas-del-periodo-anterior-con-cero
status: done
priority: low
area: "statistics, panel, formatting"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# «+0%» en la comparación con el período anterior

El signo se decidía con el valor sin redondear: 0,04 salía «+0%» y −0,04 «-0%».

## Hecho cuando

El signo sale del valor redondeado; lo que se pinta como 0 es «0%». Tests con 0,04, −0,04, 0, 0,05 y valores grandes. Revisados todos los consumidores.

## Resolución

`PreviousPeriodHelper.formatVariationValue` decide con el texto ya formateado (`displaysAsZero`). `VariationChip` usa la misma frontera para el color, el icono «=» y lo que lee VoiceOver, que antes cortaba en 0,05 por su cuenta. Revisados `InsightsCalculator`, `StatsPocosDatosViews` y `TrendsCarouselWidget`: no les afecta. `CashFlowWidget` tiene el mismo patrón con su propio formato: queda en `2026-12-04-cashflow-widget-signo-con-cero`. Prueba: `YalaTests/PreviousPeriodHelperTests`.
