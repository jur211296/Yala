---
id: 2026-12-26-lote-nocturno
status: done
priority: medium
area: "panel-dashboard-logic, widgets-widgetkit, ai-connector-drafts"
created: 2026-12-26
updated: 2026-12-26
card: "YAL-783, YAL-779, YAL-782, YAL-776, YAL-417, YAL-426"
source: "Lote nocturno del 26-dic-2026 (encargo 2026-12-26-lote-nocturno-2026-12-26)"
---

# Lote nocturno 2.4: Panel sin «Aquí aparecerán tus datos» al abrir, «≈» que faltaban y «Yala web» en el conector

## Qué cambia para quien usa Yala

- **Panel al abrir (YAL-779).** Con datos, las tarjetas esperan con un bloque gris hasta tener sus cifras. Antes decían
  «Aquí aparecerán tus datos» mientras Yala calculaba. Pasaba con cualquier tamaño de letra: con diez años de datos en el
  simulador, más de dos segundos. Sin datos, el mensaje sigue saliendo.
- **Panel › Tendencias (YAL-426).** La cifra de la tarjeta «Saldo» lleva «≈» cuando el saldo es aproximado, como el saldo
  de arriba.
- **Widget «Resumen del mes» (YAL-776).** Cada categoría y «Otros» llevan «≈» cuando su importe es aproximado.
- **Conector de IA (YAL-782).** El aviso de posible duplicado dice «Yala web» para lo apuntado en la web, no «Aviso del
  banco o automatización». **Hace falta desplegar el conector (`mcp/`)** para que se note.
- **Filas de los widgets en el camino de emergencia (YAL-417).** Ya llevaban «≈» desde el 25-dic (commit `4aa8cd789e`);
  ahora hay una prueba que lo fija.

## Qué se tocó

- `PanelWidgetSection.swift`: `WidgetsAntesDelPrimerCalculo` cubre todos los widgets del Panel hasta
  `PanelViewModel.hasCalculatedBalance`; Presupuestos y Pagos, hasta `hasCalculatedPlanning`, una etapa después.
- `TrendsCarouselWidget.swift`: `trendTotalIsApproximate` y `currentKPIIsApproximate`.
- `MonthSummaryWidget.swift`: la marca de cada fila y la de «Otros» (`WidgetDataService.othersIsApproximate`).
- `mcp/src/inboxTool.ts`: `inboxFuente` da `web`, el nombre que ya usa la cola del gateway. El gateway no cambia.

## Cómo se probó

- `YalaTests/LoteNocturno20261226/`: la señal del primer cálculo llega con datos y sin ellos, y el cableado de cada «≈».
- `mcp/test/verBandeja.test.ts` y la suite entera del conector.
- Simulador, antes y después: arranque grabado con letra normal y con la mayor de accesibilidad, diez años de datos y una
  cuenta en yenes. Widget, con `qa/widget-render`.

## Fuera

- En Tendencias, los totales de Ingresos y Gastos siguen sin «≈»: el Panel no calcula esa marca.
