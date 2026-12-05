Yala
# Tirones 2.3.1 · 3 — Registros: entrar y cambiar de período sin congelarse
---
esfuerzo: high
cierre: cierra-sola
pruebas-ui: si
toca: Yala/App/Views/Records/, Yala/App/Views/Statistics/RecordsTabView.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/ViewModels/RecordsViewModel.swift, Yala/App/Logic/RecordsMonthSectionsLogic.swift, Yala/App/Logic/Calculators/DailySpendingCalculator.swift, YalaTests/RendimientoRegistros231/, docs/rendimiento-2-3-1/
---

Tercera sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causa 2).

## Medición que lo justifica

En Yala Dev (Release, 3.100 registros) entrar por primera vez en Registros bloquea 1,0-1,2 s: carga y filtra todo en el
`onAppear` (178 ms), agrupa por mes y suma cada día dentro del `body` (`RecordsMonthSectionsLogic.months` +
`DailySpendingCalculator.dayTotals`, 80-106 ms por evaluación) y el héroe calcula el saldo vivo en su `body`
(`StatsHeroView.computeMoney`, 73-146 ms). Cambiar de período con «Todo el tiempo» cuesta ~2,4 s de hilo principal, casi
todo SwiftUI rehaciendo la lista. Con la cuenta real: entrar en Registros, 741 + 958 ms. Agrupar 3.100 registros por día
y mes con datos en memoria cuesta 0,4 ms (`Rendimiento231AgrupadoRegistrosPerformanceTests`): lo caro es leer las
propiedades de SwiftData al sumar cada día, no el agrupado.

## Qué se pide

1. Lo que hoy se calcula en el `body` (meses y totales por día; el saldo vivo del héroe) se calcula una vez por cambio de
   datos o de filtros y se guarda, con su firma (molde: `StatisticsPageMemory`). Ojo con la regla «mover un cálculo del
   body a una propiedad del VM corta el live-binding» de `swiftui-ds.md`: comprueba que todo camino de mutación llega.
2. La primera carga, por tramos que ceden el hilo (molde: `LecturaMovimientosPorTramos`), con el esqueleto delante.
3. La lista con muchos meses: medir si la identidad de las secciones (`ForEach(months, id: \.start)` con días dentro) hace
   que SwiftUI rehaga todo al cambiar de período; si es así, proponer la forma (`List` o secciones perezosas) con la
   medición, sin cambiar lo que se ve.
4. Antes y después en el iPhone 14 con `-uitest -uitest-seed-volumen`.

## Meta

Entrar en Registros y cambiar de período sin congelamientos de más de 250 ms con 3.100 registros; desplazar a 60 cps.

## No tocar

Lo que se ve (orden, separadores, cabeceras), los filtros de sesión ni Estadísticas › Registros fuera de la pieza
compartida. Sin firma de IA.
