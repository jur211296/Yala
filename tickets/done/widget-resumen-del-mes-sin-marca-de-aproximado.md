---
id: widget-resumen-del-mes-sin-marca-de-aproximado
status: done
priority: low
area: "widgets"
created: 2026-12-25
updated: 2026-12-26
source: "revisor con checklist del lote chico (YAL-703), leído en el código"
---

# «Resumen del mes» enseña importes por categoría sin «≈»

El widget «Resumen del mes» pinta el importe de cada categoría y el de «Otros» sin la marca «≈», aunque salgan de una tasa
aproximada (`YalaWidgets/Widgets/MonthSummaryWidget.swift`, la leyenda y su agrupado). «En qué gastas», con los mismos
datos, sí la lleva desde YAL-703. Ya era así antes de ese cambio.

**Salida barata:** la foto ya trae `isApproximate` y `approximateMagnitude` por categoría; basta con pasarlos a la leyenda
y usar `WidgetDataService.othersIsApproximate` para «Otros».

## Hecho cuando

Las filas y «Otros» de «Resumen del mes» llevan «≈» con la misma regla que «En qué gastas».

## Hecho (2026-12-26, YAL-776)

Las filas y «Otros» llevan «≈» con el umbral de «En qué gastas». Detalle y prueba: `2026-12-26-lote-nocturno.md`.
