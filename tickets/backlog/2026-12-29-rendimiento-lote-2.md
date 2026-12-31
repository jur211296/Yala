---
id: 2026-12-29-rendimiento-lote-2
status: backlog
priority: high
area: "statistics, performance"
created: 2026-12-29
updated: 2026-12-31
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/Views/Statistics/Components/StatisticsLoadingSkeleton.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/App/Views/Statistics/TrendsTabView.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/Services/FilterService.swift, YalaTests/, qa/coverage/
---
# Estadísticas: el título parpadea al entrar y cambiar de período congela Distribución

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la primera sesión, con los dos de prioridad alta (lotes 1 y 2).

**Qué ve la persona.** (1) La primera vez que entra, el título «Estadísticas» se borra y vuelve de golpe. (2) En Distribución, al cambiar de período la pantalla se queda parada antes de moverse.

La medición: `docs/rendimiento/2026-12-29-iphone14/` (iPhone 14, iOS 27.2, Yala Dev en Release-Dev, 3.100 movimientos de muestra, 29-dic-2026, todo por Wi-Fi). Las cifras son «peor congelamiento» del hilo principal.

**Medido.**

| Momento | Ahora | Sin las animaciones nuevas |
|---|---|---|
| Distribución, pasar a «Mes pasado» | 423 ms | 583 ms |
| Distribución, volver a «Este mes» | **792 ms** | 836 ms |
| Tendencias, entrar | 432 ms | – |
| Resumen, entrar | 290 ms (1.139 ms ocupados en total) | – |

Con y sin las animaciones da parecido (una muestra por lado): lo que congela es el cálculo.

**Causas.**
- **Parpadeo:** el esqueleto trae su propio título y sale con `.transition(.loadingPlaceholder)` (`DetailContainerView.swift:346-354`). En el vídeo, el título se apaga entre 78,34 y 78,51 s, falta un cuadro y vuelve entero en 78,54 s: unos 0,2 s. La regla de la casa ya lo dice: si lo que llega lleva el título grande en su scroll, no se funde.
- **Cambio de período:** `performCalculation` (`DetailContainerView.swift:833`) ocupa 364-467 ms y dentro `FilterService.filterForTrends` (`FilterService.swift:391`), ~150 ms. Al acabar, `StatsHeroView.computeMoney` (`:348`) añade ~146 ms de una sola vez.
- **Tendencias:** `filterForTrends` corre una vez por tarjeta (cuatro llamadas: `TrendsTabView.swift:1875`, `:1991`, `:2094` y `:2153`), ~110 de 482 ms.

**Propuesta.** El título queda fuera del fundido (visible desde el primer cuadro). Un solo filtrado por pasada, compartido por las tarjetas. «Tu dinero hoy» y lo que quede, por tramos con `CesionDelHilo`.

**Listo cuando**, en el iPhone 14 con la misma semilla y mediana de 3: ningún cambio de período pasa de 400 ms, Tendencias entra en ≤ 300 ms, y en el vídeo de la primera entrada el título está en todos los cuadros. Las cifras no cambian (tests actuales en verde).

## Estado al 31-dic-2026 (YAL-912): código hecho, falta medir en el iPhone 14

El arreglo está en la app, pero **el criterio no está cumplido**: el iPhone 14 de QA estuvo sin conexión en la Max y en la Mini toda la sesión, y las cifras del simulador no lo sustituyen. Por eso el ticket sigue en backlog.

**Hecho.** El esqueleto se va sin fundido, así que el título está desde el primer cuadro; Tendencias y Distribución comparten un filtrado por juego de filtros, preparado por tramos; «Tu dinero hoy» se suma por tramos en un solo recorrido. Las cifras son las de antes (`YalaTests/RendimientoArreglosAlta/EstadisticasUnFiltradoTests`). Lo que pasa al tocar una gráfica no se tocó.

**Visto en vídeo de simulador (no cuenta como medición).** Antes, «Estadísticas» se apaga unos cuadros en la primera entrada; ahora está en todos. Tendencias y Distribución salen iguales antes y después.

**Falta.** En el iPhone 14, mediana de 3: ningún cambio de período en Distribución pasa de 400 ms, Tendencias entra en ≤ 300 ms, y el vídeo de la primera entrada. Todo listo para correrlo: `docs/rendimiento/2026-12-30-arreglos-alta/scripts/medir.sh`, con las dos builds en `~/Claude/entregas/2026-12-31-rendimiento-arreglos-alta/` de la Max (`antes/` y `despues/`).
