---
id: implementar-drill-through-distribucion
status: backlog
priority: high
area: "statistics, panel, records, filters"
created: 2026-12-29
updated: 2026-12-31
source: Maquetas de YAL-842 (A, B y C) y YAL-895 (D, https://linear.app/yala-pe/issue/YAL-895). Espera el voto de Jürgen.
---
# Explorar los gastos tocando: categoría, subcategoría, comercio y registro

**No se encola hasta que Jürgen vote.** Su voto queda en el artifact (https://claude.ai/artifact/4c8ZTcDsdoCeWzZhrceuQ7), colección `votos`: se lee con `db_list`,
artifact `1d331b51-faee-4628-b0c8-0bf943170624`. Copia en `docs/propuestas/2026-12-29-drill-through-distribucion/`.

**Qué gana la persona.** Un mismo toque hace lo mismo en el Panel y en Estadísticas, y se puede bajar desde la torta hasta
la compra y volver sin perder el sitio.

**Recomendada desde el 31-dic-2026: D.** Antes era A. En A, al bajar, se dejan de ver las otras categorías juntas; en D el
reparto completo sigue a la vista y el resto de la app se filtra igual. Cuesta una página más larga y más trabajo por gráfica.

## D · Resalta y filtra (recomendada; idea de Jürgen, 29-dic-2026, 19:50)

**La regla, por lo que reparte cada gráfica y no por dónde se tocó.** Si la gráfica reparte por lo elegido (categorías con
una categoría elegida), sigue con su total: enciende lo elegido, atenúa el resto y dice nombre, monto y porcentaje. Si
reparte por otra cosa, se filtra. Vale igual si el filtro viene de Registros, de la hoja de filtros o de otra pantalla.

- **Todas las gráficas y listas:** torta, leyenda, burbujas, flujo de dinero, barras de Detalle (Categorías,
  Subcategorías, Comercios y Cuentas), etiquetas, necesidades, gasto por día, gasto por día de la semana, «Lo que más
  pesa», gastos hormiga y las tarjetas del Panel.
- **Cómo se baja: lo de dentro se abre justo debajo de lo tocado.** Bajo una gráfica aparece una tarjeta («Subcategorías de
  Alimentación»); en una lista, el nivel se abre bajo la fila. Subcategoría › comercio › compras, cada nivel con la misma
  regla. Se abre una sola vez: donde se tocó o, si el filtro viene de fuera, en la primera gráfica que lo señala. Al abrir,
  la página no salta: solo se desplaza si lo nuevo queda fuera.
- **En el Panel no se abre nada:** sus tarjetas ya son los niveles. «Dónde gastas» y «Con qué cuenta» siguen el filtro.
- **Segunda gráfica:** los filtros se suman. **Otro elemento de la misma:** reemplaza y quita lo elegido dentro del anterior.
  **El mismo otra vez,** la ✕ de su cápsula o «Quitar todo»: se quita.
- **Tocar nunca pregunta.** Ocultar: mantener presionado, o «···» en la línea de lo elegido, que lleva también «Quitar el
  filtro» y «Ver en Registros».
- **«Sin categoría»** abre sus comercios. **«Otros»** filtra el conjunto y despliega sus partes. **«Sin descripción»** es una
  fila más. Un nivel con una sola opción se salta y lo dice.
- **Lo elegido sin gastos en el período** sigue resaltado en 0.00, lo explica y ofrece quitarlo. Al cambiar de período, un
  día elegido se quita y se avisa.
- **La página de detalle de categoría se quita.** Su cifra y su comparación quedan en la línea de lo elegido; sus
  subcategorías y registros, debajo.

**Por qué esa bajada.** Una tarjeta fija por nivel deja los comercios bajo la segunda tarjeta y no se ve lo que cambió el
toque (es la B). Una tarjeta con pestañas es más corta, pero pide un toque más por nivel y esconde de qué subcategoría se viene.

**Piezas** (unas 15 rutas cada una; una card por pieza, en orden):

1. **El filtro y los comercios (sin cambio visible).** La pieza 1 de A, más el día y el día de la semana como filtro de
   sesión. La lógica nueva va en `Logic/Resalte/`: para una gráfica y unos filtros, qué se resalta, sobre qué total y qué
   se abre. Ahí se prueba la regla, sin pantalla.
2. **Distribución.** `CategoriesTabView.swift`, `CategoriesPieWidget.swift`, `SubcategoriesPieWidget.swift`,
   `TagsPieWidget.swift`, `Sankey/SankeyChartView.swift`, `NeedTrendWidget.swift`, `DistribucionRepartoList.swift`,
   `RepartoPorComercioYCuenta.swift`, `FilterBand.swift`, `SegmentFilterChoiceSheet.swift`, dos vistas nuevas (línea de lo
   elegido y nivel que se abre) y textos en los 16 idiomas. Se borran `StatisticsCategoryDetailView.swift` y
   `StatisticsCategoryDetailLogic.swift`. Hoy tortas y flujo ya atenúan (0.3 y 0.25): se conserva y se añade la línea.
3. **Panel.** `PanelWidgetSection.swift`, `PanelViewModel.swift`, `TopCategoriesWidget.swift`,
   `TopSubcategoriesWidget.swift`, `TuGastoDelMesWidget.swift`, `GastoDelMesCalculo.swift` y `PanelFilterControlBar.swift`.
4. **Resumen, Tendencias y Registros.** `InsightsTabView.swift`, `ResumenOpcionBViews.swift`, `TrendsTabView.swift`,
   `TrendChartView.swift`, `PeriodComparisonChartView.swift`, `RecordsTabView.swift` y `RecordsViewModel.swift`. En la gráfica
   por día, el toque convive con el arrastre que ya muestra la cifra (`chartXSelection`). El saldo sigue solo el filtro de
   cuentas: su curva no se filtra por categoría.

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
- **Desde el 30-dic (YAL-886), medido el 31 en `2f4b71d2a`:** Distribución › Detalle tiene cuatro listas con chips. Las filas de
  Comercios y Cuentas (`DistribucionRepartoList.swift`, `RepartoPorComercioYCuenta.swift`) no se tocan, a la espera de esto.
- La sección «Distribución» del Panel viene apagada de fábrica: quien no la enciende solo toca Necesidades y «Tu gasto del
  mes». Si se construye el toque, conviene decidir si se enciende para todos.

## Reglas comunes a las cuatro propuestas

- Niveles: categoría › subcategoría › comercio › registros. Etiqueta y necesidad son otra raíz, con categorías dentro.
- Un nivel con una sola opción se salta y se dice cuál era. «Sin categoría» va directo a comercios.
- Más de siete partes: las seis mayores y «Otros», que se abre. «Sin descripción» es una fila y también se abre.
- Dentro de un nivel, el porcentaje es sobre ese nivel; la cabecera dice su parte del nivel de arriba.
- Las partes de una categoría van en tonos de su color (hoy todas salen iguales).
- Período y filtros viven en `SessionState`: cambiar de pantalla o de período no mueve el recorrido.
- Se respetan: una devolución resta, el ojo tapa todo, «Solo gastos», los interruptores de Compartido, la comparación
  hasta hoy y que el saldo solo lo cambia el filtro de cuentas.
- Un toque nuevo pasa por una sola función, no por un toggle propio (`session-filters.md`).

## A · Baja en el sitio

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
- En D: con Alimentación elegida, la torta, el flujo y la lista de categorías siguen en el total del período y la señalan con
  nombre, monto y porcentaje; Necesidades, comercios, cuentas, cifra de arriba y registros dan solo lo de Alimentación.
- En D: el mismo filtro puesto desde Registros o desde la hoja de filtros se ve igual que tocando la gráfica.
- Se puede volver un nivel, saltar a cualquiera y quitar todo. El recorrido sigue al cambiar de pestaña y de período.
- Ocultar se puede en todos los niveles y se ve arriba qué está oculto.
- iPhone SE, texto al máximo, oscuro y VoiceOver: la ruta se lee como dónde estás y cada tramo es un botón.

## Pruebas que cambian

Fijan la decisión 25 de 2.3 y dejan de valer en A, B y D (en C se adaptan):

- `YalaUITests/Flows/StatisticsCategoryDetailUITests.swift` (los dos casos) y `YalaTests/StatisticsCategoryDetailLogicTests.swift`.
- `YalaUITests/ArreglosPreBuild12/AyudaTortasDistribucionUITests.swift`: afirma que el «?» no abre `stats_category_detail`.
- `YalaUITests/Flows/SegmentFilterChoiceUITests.swift` (tres casos): en A y D el toque ya no pregunta con algo oculto. B lo conserva.
- `YalaTests/Paridad4GastoComercio/`: sus sumas valen; cambia que la fila no tiene toque.

A revisar porque nombran las mismas piezas: `CombinedEntityFilterTests`, `RegistrosVolverSinRehacerTests`,
`EstadisticasResumenOpcionBTests`, `FluidezHapticosWiringTests`, `TabImplicitAnimationsWiringTests`,
`LargeTextSecondaryScreensUITests`, `PanelTwoNeedsFilterUITests`, `StatisticsRecordsFilterObservationUITests`, `ReadableWidthIPadUITests` y `TutorialVideoRecordingUITests`. Escenarios en
`qa/coverage/statistics`. En `.claude/rules/session-filters.md` se
reemplazan en la misma pieza «tocar una CATEGORÍA no filtra: abre su detalle» y «sus filas no se tocan» (Comercios y Cuentas).

## Orden con la paridad app y web

1. **Antes:** YAL-846 (con un filtro, Necesidades compara contra todo el mes anterior y la cifra de Distribución no baja).
   Sigue sin arreglar el 31-dic: -62.9% en vez de +16.6%, y S/ 10,114.00 viendo solo Restaurantes. La D lo haría más visible.
2. **La app:** las piezas, en orden. Ninguna a la vez que otra card que toque `FilterService.swift` o `SessionState.swift`.
3. **La web, después y con la misma propuesta.** Archivos: `webapp/src/client/app/estadisticas/` (`Distribucion.tsx`,
   `DetalleCategoria.tsx`, `Dona.tsx`, `Sankey.tsx`, `Tendencias.tsx`, `Grafica.tsx`, `calculos.ts`), `Estadisticas.tsx`,
   `Panel.tsx`, `panel/Tarjetas.tsx`, `panel/GraficaGasto.tsx` y `filtrosCompartidos.ts`.

### Lo que la paridad dejó pendiente para esta decisión

Los tres encargos ya entraron sin el toque (PR #1821, YAL-875; #1824, YAL-881; #1826, YAL-886). Al construir, la app y la web
cierran esto:

| Punto | Qué falta | Con la D |
|---|---|---|
| EST-22 | Sobre qué total va el porcentaje al ver una sola categoría | Sobre el total del período: la gráfica sigue entera |
| EST-27 | Los toques sobre el flujo de dinero en la web | El flujo resalta y atenúa; lo demás se filtra |
| EST-28 | Tartas en Distribución de la web. Jürgen, 30-dic: «No por ahora» | No las pide: se vuelve a preguntar al llegar a la web |
| EST-30 | Tocar una etiqueta o una necesidad en la web | Mismo toque |
| EST-32 | Tocar una parte de la barra de necesidad del Resumen en la web | Mismo toque |
| EST-43 | Tocar un comercio o una cuenta en Distribución › Detalle del iPhone. La web abre sus registros | Resalta la fila y abre lo de dentro; la web cambia igual |
| PANEL-18 | Tocar una moneda en la gráfica de tasas para verla sola | Fuera: no reparte gastos. Se decide aparte |
| PANEL-21 | Filtrar al tocar una fecha de la gráfica del Panel web | Mismo toque que el gasto por día |
| PANEL-22 | «Ver solo / Ocultar» al tocar una categoría en el Panel web | Tocar resalta y filtra; ocultar, en «···» |
| PANEL-23 | Tocar la torta del Panel web | Mismo toque |

EST-38 no cambia: elegir Ingresos o Gastos en la gráfica no filtra lo demás.
