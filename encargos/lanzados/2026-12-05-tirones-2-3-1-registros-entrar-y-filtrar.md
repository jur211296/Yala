Yala
# Tirones 2.3.1 · 3 — Registros: entrar y cambiar de período sin congelarse
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-2-3-1-3-registros-entrar-y-cambi-hnnn
depende: #1334
pruebas-ui: si
toca: Yala/App/Views/Records/, Yala/App/Views/Statistics/RecordsTabView.swift, Yala/App/Views/Statistics/StatsHeroView.swift, Yala/App/ViewModels/RecordsViewModel.swift, Yala/App/Logic/RecordsMonthSectionsLogic.swift, Yala/App/Logic/Calculators/DailySpendingCalculator.swift, YalaTests/RendimientoRegistros231/, docs/rendimiento-2-3-1/
---

Tercera sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causa 2).

El informe y este encargo viven en `docs/rendimiento-2-3-1/` desde el PR de la sesión de tirones (https://github.com/jur211296/Yala/pull/1334); si aún no está en `origin/2.3.1`, léelos en esa rama.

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
## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Base de la rama?** → `origin/2.3.1` más la rama del PR de la sesión de tirones (merge, no rebase).
Por qué: el encargo declara `depende:` de ese PR, que trae la semilla de volumen, `PaginaOcultaEspera` y cambios en
`RecordsStandaloneView`; partir sin él chocaría y no tendría con qué medir. Alternativa descartada: esperar su merge
(sigue en cola con el CI de unit tests corriendo).

**D2 · ¿Dónde se guardan los meses y lo gastado por día?** → En `RecordsViewModel`, sin observar, con firma
(revisión de `groupedRecords` + divisa), y `applyFilters` lo deja hecho en la MISMA pasada que el resumen del hero.
Por qué: el resumen ya lee de SwiftData exactamente las mismas propiedades con la misma regla (paridad declarada en
`DailySpendingCalculator`); sumar por día ahí quita la segunda lectura entera. Alternativa descartada: memo en la vista
(se pierde al rehacerla) o recalcular con `dayTotals` en el VM (sigue leyendo SwiftData dos veces).

**D3 · Live-binding (regla de `swiftui-ds.md`)** → Se acepta: lo gastado del día pasa a refrescarse por los mismos
caminos que el resumen del hero (`applyFilters` tras `dataVersion`), que ya estaba precalculado así.
Por qué: misma pantalla, misma regla; si el hero se refresca, el día también. Cualquier escritura suelta de
`groupedRecords` (quitar repetidos) invalida la firma y recalcula con la regla de siempre.

**D4 · ¿Primera carga por tramos dónde?** → En la pantalla (`RecordsStandaloneView`) y en `RecordsViewModel`, no en
`DetailContainerViewModel` (no está en el `toca:` y lo comparte Estadísticas). La entrada deja pintar el esqueleto y
reparte lectura, filtrado y resumen en vueltas del hilo que ceden (`CesionDelHilo`, el molde del Panel).
Por qué: cumple «por tramos que ceden el hilo, con el esqueleto delante» sin tocar la pieza de Estadísticas.
Alternativa descartada: pasar `loadData` a `LecturaMovimientosPorTramos` (fuera del `toca:`; queda como propuesta).

**D5 · El héroe (`StatsHeroView`)** → Si «Tu dinero hoy» no está en la memoria, se calcula una vuelta después, fuera
de la actualización de la vista; con la memoria, igual que hoy.
Por qué: separa su bloque del de la lista; la cifra no cambia. Alternativa descartada: reescribir
`StatsMoneyTodayLogic` (fuera del `toca:`).

**D6 · Identidad de la lista (punto 3)** → Se mide primero; si la causa es la identidad, se PROPONE con la medición
(el encargo lo pide así) y solo se aplica lo que no cambie lo que se ve.

**D7 · Medición** → iPhone 14 por cable, Yala Dev `Release-Dev` con `DEBUG` solo en el target (revertido antes del
commit), `-uitest -uitest-seed-volumen`, Instruments «Time Profiler» en todos los procesos (sus congelamientos y el tramo más largo del hilo principal); antes y después con el
mismo guion (entrar en Registros, «Todo el tiempo», volver a «Este mes»).
