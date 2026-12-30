---
id: implementar-drill-through-distribucion
status: backlog
priority: high
area: "statistics, panel, records, filters"
created: 2026-12-29
updated: 2026-12-29
source: Maquetas de YAL-842 (https://linear.app/yala-pe/issue/YAL-842/maquetas-explorar-tus-datos-tocando-la-distribucion). Espera el voto de Jürgen.
---
# Explorar los gastos tocando: categoría, subcategoría, comercio y registro

**No se encola hasta que Jürgen vote.** Su voto queda en el artifact (https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7), colección `votos`: se lee con `db_list`,
artifact `1d331b51-faee-4628-b0c8-0bf943170624`. Copia en `docs/propuestas/2026-12-29-drill-through-distribucion/`.

**Qué gana la persona.** Un mismo toque hace lo mismo en el Panel y en Estadísticas, y se puede bajar desde la torta hasta
la compra y volver sin perder el sitio.

## Lo último de Jürgen: una propuesta D que combina A y B (29-dic-2026, 19:50)

Todavía no es el voto: **la D se añade a la misma maqueta interactiva** para probarla junto a A y B antes de construir.

- **La gráfica que se toca no se filtra ni baja a subcategorías.** Sigue enseñando el total, con lo elegido resaltado y el
  resto atenuado.
- **Todo lo demás se filtra como en la A:** las otras gráficas y lo que hay debajo.
- **Vale para todas las gráficas** (circular, Sankey y las que vengan) y para el detalle de barras, que ya no salta a
  subcategorías.
- **Falta resolver** dónde se ven las subcategorías y cómo se baja a comercio y compra. Un ejemplo suyo: una tarjeta de
  subcategorías, ya filtrada, debajo.

## Lo que hay hoy (medido el 2026-12-29 en `d51a0ae14`)

- **Panel:** el toque pasa por `askPanelSegment` (`PanelWidgetSection.swift`) y `PanelViewModel.segmentChoice`; escribe en
  `SessionState`. Llega hasta subcategoría.
- **Distribución:** `CategoriesTabView.openCategory` empuja `StatisticsCategoryDetailView` y no filtra. Subcategorías,
  etiquetas y necesidades sí filtran (`askAboutSegment`).
- **El comercio ya existe, con dos claves.** `GastoDelMesCalculo.comercio(de:)` usa la descripción normalizada y manda lo que
  no tiene a «Sin descripción». `AntExpensesCalculator.groupKey` (la de `RecordsMerchantFilter`) cae a la subcategoría.
  **Para bajar se usa la primera**, o los totales no cuadran con «Dónde gastas». El filtro de comercio vive hoy en
  `RecordsViewModel` y se borra al salir de Registros.
- «Dónde gastas» no sigue el filtro de categoría. «Sin categoría» no se puede tocar.

## Reglas comunes a las tres propuestas

- Niveles: categoría › subcategoría › comercio › registros. Etiqueta y necesidad son otra raíz, con categorías dentro.
- Un nivel con una sola opción se salta y se dice cuál era. «Sin categoría» va directo a comercios.
- Más de siete partes: las seis mayores y «Otros», que se abre. «Sin descripción» es una fila y también se abre.
- Dentro de un nivel, el porcentaje es sobre ese nivel; la cabecera dice su parte del nivel de arriba.
- Las partes de una categoría van en tonos de su color (hoy todas salen iguales).
- Período y filtros viven en `SessionState`: cambiar de pantalla o de período no mueve el recorrido.
- Se respetan: una devolución resta, el ojo tapa todo, «Solo gastos», los interruptores de Compartido, la comparación
  hasta hoy y que el saldo solo lo cambia el filtro de cuentas.
- Un toque nuevo pasa por una sola función, no por un toggle propio (`session-filters.md`).

## A · Baja en el sitio (recomendada)

La tarjeta tocada pasa al nivel siguiente y filtra toda la app. Una ruta («Todo › Alimentación › Restaurantes») sustituye
a las cápsulas de «Solo…» y se queda arriba al desplazar. Ocultar: mantener presionado, o «···». **La página de detalle se
quita**: su cifra, comparación y porcentaje pasan a la cabecera de la tarjeta; sus registros, debajo.

1. **Pieza 1, el recorrido y el comercio (sin cambio visible).** `SessionState.swift`, `FilterService.swift`,
   `EntityFilter.swift`, `RecordsMerchantFilter.swift`, `RecordsViewModel.swift`, `DetailContainerView.swift`,
   `RecordsTabView.swift`, `InsightsTabView.swift`, `ResumenOpcionBViews.swift`, `RegistrosPasadaFirma.swift` y una lógica
   nueva de niveles en `Logic/Recorrido/`. Comercio, «sin categoría» y «sin subcategoría» pasan a ser filtros de sesión,
   con su gemelo de ocultos. La firma de `StatisticsPageMemory` los incluye.
2. **Pieza 2, Distribución.** `CategoriesTabView.swift`, `CategoriesPieWidget.swift`, `SubcategoriesPieWidget.swift`,
   `TagsPieWidget.swift`, `SankeyChartView.swift`, `NeedTrendWidget.swift`, `FilterControlBar.swift`, `FilterBand.swift`,
   `SegmentFilterChoiceSheet.swift`, la vista nueva de la ruta y `Localizable.strings` en los 16 idiomas. Se borran
   `StatisticsCategoryDetailView.swift` y `StatisticsCategoryDetailLogic.swift`.
3. **Pieza 3, Panel y las otras pestañas.** `PanelWidgetSection.swift`, `PanelViewModel.swift`, `TopCategoriesWidget.swift`,
   `TopSubcategoriesWidget.swift`, `TuGastoDelMesWidget.swift`, `GastoDelMesCalculo.swift`, `PanelFilterControlBar.swift`,
   `InsightsTabView.swift`, `TrendsTabView.swift` y `RecordsTabView.swift`.

## B · Filtro cruzado

Cada tarjeta es un nivel, todas a la vista; lo elegido se resalta y filtra las de abajo. Vuelve al toque de antes de la
decisión 25 y añade Comercios y Registros. La página de detalle se quita. Pieza 1 de A, y una segunda con
`CategoriesTabView.swift`, `PanelWidgetSection.swift`, `PanelViewModel.swift`, `TuGastoDelMesWidget.swift`,
`GastoDelMesCalculo.swift`, `TrendsTabView.swift`, `InsightsTabView.swift` y textos.

## C · Hoja para explorar

El toque abre una hoja sobre cualquier pantalla y no filtra hasta «Ver solo esto en toda la app».
`StatisticsCategoryDetailView` **se convierte** en esa hoja. Pieza 1 de A; una segunda con la hoja, su lógica y
`CategoriesTabView.swift`; y una tercera que cambia el toque del Panel (`PanelWidgetSection.swift`, los cinco widgets),
Resumen y Tendencias.

## Cómo se sabe que está bien

- Con el mismo período, bajar Alimentación › Restaurantes › Almuerzo da la misma cifra en Panel, Distribución y Registros.
- Las partes de cada nivel suman la cifra de su cabecera, también con «Sin descripción», «Otros» y una devolución.
- Se puede volver un nivel, saltar a cualquiera y quitar todo. El recorrido sigue al cambiar de pestaña y de período.
- Ocultar se puede en todos los niveles y se ve arriba qué está oculto.
- iPhone SE, texto al máximo, oscuro y VoiceOver: la ruta se lee como dónde estás y cada tramo es un botón.

## Pruebas que cambian

Fijan la decisión 25 de 2.3 y dejan de valer en A y B (en C se adaptan):

- `YalaUITests/Flows/StatisticsCategoryDetailUITests.swift` (los dos casos) y `YalaTests/StatisticsCategoryDetailLogicTests.swift`.
- `YalaUITests/ArreglosPreBuild12/AyudaTortasDistribucionUITests.swift`: afirma que el «?» no abre `stats_category_detail`.
- `YalaUITests/Flows/SegmentFilterChoiceUITests.swift` (tres casos): en A el toque ya no pregunta con algo oculto. B lo conserva.

A revisar porque nombran las mismas piezas: `CombinedEntityFilterTests`, `RegistrosVolverSinRehacerTests`,
`EstadisticasResumenOpcionBTests`, `FluidezHapticosWiringTests`, `TabImplicitAnimationsWiringTests`,
`LargeTextSecondaryScreensUITests`, `ReadableWidthIPadUITests` y `TutorialVideoRecordingUITests`. Escenarios en
`qa/coverage/statistics`. Y la regla «tocar una CATEGORÍA no filtra: abre su detalle» de `.claude/rules/session-filters.md`
se reemplaza en la misma pieza.

## Orden con la paridad app y web

1. **Antes:** YAL-846 (con un filtro, Necesidades compara contra todo el mes anterior y la cifra de Distribución no
   baja). Toca las mismas funciones y la ruta la haría más visible. Los cálculos de `paridad-iphone` ya están en 2.4 (PR 1776).
2. **La app:** piezas 1, 2 y 3. `2026-12-29-paridad-registros-filtros` toca `FilterService.swift`: no a la vez que la pieza 1.
3. **La web, después y con la propuesta elegida.** Cambia el encargo de tres tickets que hoy piden copiar lo de ahora:
   - `2026-12-29-paridad-panel-filtros-y-distribucion`: PANEL-22 pide «Ver solo / Ocultar» al tocar; sería el toque elegido.
   - `2026-12-29-paridad-estadisticas-filtros-y-toques-1`: EST-22 (el 100 % al ver una sola) queda resuelto con el
     porcentaje por nivel. EST-21 (más filtros) no cambia.
   - `2026-12-29-paridad-estadisticas-filtros-y-toques-2`: EST-30 (etiquetas y necesidades tocables) sigue el mismo toque.
   Si se lanzan antes, conviene sacar de ellos esos tres puntos para no hacerlos dos veces.
