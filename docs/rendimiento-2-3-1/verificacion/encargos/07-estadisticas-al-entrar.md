Yala
# Tirones 2.3.1 · 9 — Entrar en Estadísticas (Resumen y Distribución) sigue congelando hasta 1,2 s
---
esfuerzo: high
cierre: cierra-sola
toca: Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/ViewModels/DetailContainerViewModel.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/Services/FilterService.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, YalaTests/, docs/rendimiento-2-3-1/
---

Sale de la verificación de los tirones en TestFlight (`docs/rendimiento-2-3-1/verificacion/README.md`, 6-dic-2026).
Es la pantalla que menos cambió entre la build 1 y la build 2.

## Medición que lo justifica

- **Estadísticas, Resumen**: peor congelamiento 1.188 / 1.242 ms (dos pasadas de la build 2) frente a 678-1.643 ms en
  la build 1. La pantalla responde a los ~3 s, igual que antes.
- **Estadísticas, Distribución**: 796 / 811 ms frente a 252-932 ms. Sin cambio.
- Pila (dSYM de 2.3.1 (2)), dentro de los congelamientos: `DetailContainerView.scheduleRecalculation` →
  `performCalculation()` → `StatisticsRecalculation.runInSteps` (tendencias e insights) con
  `FilterService.filterForTrends` y `StatisticsViewModel.calculateTrendData`; además
  `DetailContainerViewModel.loadData(dataVersion:)` hace el `fetch` de todos los registros en el hilo principal (línea
  90, ~84-108 muestras exclusivas). En Distribución entra también `CategoriesTabView.scheduleFirstCalculation`.
  La proyección de lo no planificado que aparece aquí va en el encargo 8.

## Qué se pide

1. Que `runInSteps` ceda de verdad entre pasos (hoy encadena tendencias e insights en un solo tramo largo) o corra fuera
   del hilo principal sobre una foto de los datos.
2. Que entrar no repita el `fetch` completo si la versión de datos no cambió, y que Distribución no recalcule lo que
   Resumen ya calculó.
3. Mismas cifras antes y después (pruebas), y repetir los tramos `estadisticas` y `estadisticas-2` con `scripts/medir.sh`.
