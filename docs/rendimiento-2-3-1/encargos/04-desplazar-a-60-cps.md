Yala
# Tirones 2.3.1 · 4 — Desplazar a 60 cps: vidrio y geometría por cuadro
---
esfuerzo: high
cierre: cierra-sola
toca: Yala/App/Views/Shared/WidgetHelpCircleLabel.swift, Yala/App/Views/Shared/InfoHintButton.swift, Yala/App/Views/Shared/HeroHeader.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoButton.swift, Yala/App/Views/Panel/HeroMonthView.swift, Yala/App/Views/Shared/ToolbarVerticalBar.swift, Yala/App/Views/Shared/PairedColumnsLayout.swift, Yala/App/Views/Panel/TrendChartView.swift, Yala/App/Views/Panel/Components/TodayHintGlassPill.swift, docs/rendimiento-2-3-1/
---

Cuarta sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causa 3).

## Medición que lo justifica

Con la cuenta real, desplazar el Panel da 37-40 cps (meta 60). En Yala Dev (Release, 3.100 registros) 45-59 cps con el
hilo principal al 35-40 % mientras se desplaza. El instrumento de SwiftUI cuenta ~67.000 actualizaciones por segundo:
casi todas de Liquid Glass (`GlassEntryLayout`, `GlassEffectLayout`, `GlassContainerResolver`: ~50 por cuadro) y de
`GeometryReader` (~50 por cuadro); los `body` de Yala pesan 21 ms en 5,5 s. El primero con nombre es el «?» de cada
widget (`WidgetHelpCircleLabel`, vidrio interactivo), dentro de `VerticalFoldReader` y `StaysOutOfVerticalBar`.
Quitar solo el `.interactive()` NO cambió los cps (medido): hay que ir a por el conjunto.

## Qué se pide

1. Inventario medido: qué piezas con vidrio o `GeometryReader` viven DENTRO de lo que se desplaza en el Panel, y cuánto
   cuesta cada una por cuadro (instrumento de SwiftUI, por vista).
2. Lo que no cambia lo que se ve, se arregla: `GeometryReader` que mide cada cuadro sin necesidad (lectores del pliegue
   del Duo en el iPhone, que no tiene pliegue), vidrios agrupados en un `GlassEffectContainer` donde ya van juntos.
3. Lo que cambia lo que se ve (el vidrio del «?» y de las píldoras dentro del contenido que se desplaza), **es decisión
   de Jürgen**: propuesta visual con capturas antes/después y la medición de cada opción (su criterio: «el vidrio se
   queda, se jerarquiza con rellenos sólidos»). Sin su elección, no se cambia.
4. Antes y después en el iPhone 14 (Release, `-uitest -uitest-seed-volumen`).

## Meta

Desplazar el Panel, Registros y Estadísticas a ≥ 58 cps sostenidos en el iPhone 14, sin cuadros perdidos seguidos.

## No tocar

La barra de pestañas, la barra superior ni el «+» flotante del sistema. Sin firma de IA.
