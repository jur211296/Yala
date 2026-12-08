---
id: 2026-12-08-lote-l18-tasas-de-cambio-2-4
status: done
priority: medium
area: currency
created: 2026-12-08
updated: 2026-12-08
card: tablero-lote-l18-tasas-de-cambio-que-se-corrigen-mlmz
source: "encargo 2026-12-08-l18-tasas-de-cambio-que-se-corrigen-solas-2-4 (modo semi)"
---

# Lote L18 · Tasas de cambio que se corrigen solas (2.4)

Siete cards del roadmap 2.4 sobre tasas de cambio. Un PR contra `2.4`, con una sección por card. Ninguna toca importes
que la persona puso a mano: los cambios son de cuándo se piden tasas, quién avisa al guardarlas y cómo se enseñan.

| Card | Ticket | Resultado |
|---|---|---|
| jeuh | `currency-change-asks-rates-for-the-old-currency` | Hecha: al cambiar de divisa preferida se piden las tasas de la NUEVA. |
| zrtr | `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas` | Hecha en parte: Estadísticas y el widget de inicio se corrigen con tasas nuevas. La reparación fuera del arranque sigue en `fx-repair-outside-boot-does-not-refresh-the-home-widget`. |
| shqw | `escritores-de-tasas-que-no-avisan` | Hecha: todo camino que guarda tasas avisa (y refresca el widget). |
| yvdy | `fx-widget-drops-missing-currency` | Hecha: la divisa que falta hoy sale con la última tasa conocida y «≈». |
| ozeo | `fx-unknown-currency-code-collapses-to-usd` | Hecha: un código fuera del catálogo sale como aproximado, no como exacto. |
| 5a5k | `converted-amount-sweep-blind-to-input-changes` | Hecha: source-scan que caza escrituras del importe, la divisa o la fecha sin reconvertir. Encontró un caso real (`import-undo-restores-initial-balance-date-without-reconverting`). |
| pnkt | `fx-repair-sweep-has-no-canary` | No entra: necesita `MetricsService`, fuera del `toca:`. BLOQUEANTE en el cierre. |

Pruebas en `YalaTests/LoteL18Tasas/` (27 casos en 7 suites, 8 ficheros con el de proveedores de tasas), cada card con su mutante verificado en rojo. Capturas de
la card yvdy en `capturas/2026-12-08-l18-tasas-de-cambio-2-4/`.

Ampliación del `toca:` aprobada por Jürgen en el chat (por archivo, tras `turno_merge.py ver`):
`Yala/App/Views/Statistics/DetailContainerView.swift`, `Yala/App/Views/Panel/ExchangeRateWidget.swift`,
`Yala/App/Models/ExchangeRateWidgetModels.swift`, `Yala/App/Logic/Helpers/ExchangeRateWidgetHelper.swift` y
`Yala/App/ViewModels/PanelViewModel.swift`.
