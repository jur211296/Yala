---
id: 2026-12-12-lote-l19-marcas-y-cifras
status: done
priority: medium
area: "currency, ui, widgets"
created: 2026-12-12
updated: 2026-12-12
source: encargo 2026-12-12-lote-l19-marcas-aproximadas (card YAL-108; cards YAL-67, YAL-69, YAL-70, YAL-71 y YAL-84)
---

# Lote L19 · Marcas ≈ y cifras que cuadran en Estadísticas, flujo y widget

Cinco tickets de `tickets/backlog/`, todos nacidos el 2026-09-09 del QA de
`fx-approximate-mark-missing-on-secondary-surfaces`, cerrados en un PR contra `2.4`. Sus textos originales van al final.

## Qué cambia para quien usa la app

- **Gasto por día de la semana (YAL-67).** La cifra de arriba de la tarjeta («En una semana gastas» o «En estos N días
  gastaste») lleva «≈» cuando la parte con tipo de cambio dudoso pesa en ella. Las barras no la llevan. Vale en
  Estadísticas › Tendencias y en el widget del Panel.
- **Desglose por categoría (YAL-69).** Cada fila de categoría lleva su propia «≈»: la que tiene gastos con tasa dudosa,
  sí; las demás, no. En Distribución, en el top de categorías del Panel y en los widgets de inicio de top y tarta de
  categorías. Antes ninguna fila podía llevarla.
- **Entradas y salidas, día a día (YAL-70).** El detalle de un día (o de una semana o mes agrupados) y las etiquetas
  de las barras llevan «≈» si ese tramo la merece, con la regla del 5 % sobre lo que enseña.
- **«vs» del período anterior (YAL-71).** El importe del período anterior en Entradas y salidas (Panel, Tendencias y
  ficha de cuenta) lleva su «≈» cuando el período anterior tiene tasas dudosas. El chip de variación (%) no.
- **Saldo del período del widget (YAL-84).** No cambia: ya cuadraba con el gasto del widget en el caso del ticket
  (gasto de grupo con patas de préstamo). Queda fijado por una prueba.

## Decidido sin consultar

- **YAL-84 = opción A del ticket**: el saldo del período del widget es el de la cuenta (paridad con su curva y con
  `LiveBalanceCalculator`). Medido: con Diaria −1.000 y Grupos +900 de la pata de préstamo, el widget da gasto 100,
  ingreso 0 y saldo −100 = flujo neto. El ticket se escribió antes del arreglo que ya lo alineó.
- **YAL-71: el chip de variación no lleva marca**, solo el importe «vs». Un porcentaje entre dos cifras dudosas no se
  marca con un glifo pensado para importes, y no hay diseño de marca para chips (el encargo prohíbe diseño nuevo).
- **YAL-70: las líneas de media (x̄) del flujo no llevan marca**: no son un importe de un tramo y el ticket no las pide.
- **YAL-67: la marca va en la cifra de cabecera**, no en las barras (lo pide la card).

## Saltado o asumido sin preguntar

- **Subcategorías y etiquetas** siguen sin marca por fila (`PieTotalApproximateMark` lo dice en su cabecera). La card
  pide categorías.
- **«Otros» de la tarta del widget** va sin marca: agrupa filas pequeñas y su duda no viaja en la foto.
- **NeedDistribution**, el «vs» de TopCategoriesWidget, TopSubcategoriesWidget y NeedTrendWidget,
  `PieChartVariationHeader` e `InsightsCalculator` no se revisaron: fuera de las cinco cards.
- **Vistas tocadas fuera del `toca:`** (cambios mínimos, solo pasar la señal a `isEstimate:`): `PanelWidgetSection`,
  `TopCategoriesWidget` y `WeekdayBarPanelWidget` del Panel, `CategoriesTabView` y `TrendsTabView` de Estadísticas,
  `AccountAnalysisBuilder`/`AccountAnalysisCharts` de la ficha de cuenta, `PanelViewModel`, `SharedModels`,
  `CashFlowSmallBinner`, `WidgetDataService`, `WidgetCategoryBreakdown` y `TopCategoriesWidget` del widget.
- **Dos pruebas existentes ajustadas a la regla nueva**: `ApproximateMarkWiringTests` (el escaneo del switch del KPI
  del flujo pasa a `CashFlowSummary.isApproximate(showing:)` y el contador del widget de inicio sube de 4 a 5 medidas)
  y la referencia de `FotoWidgetsFilasParidadTests` (`ReferenciaFotoPreLote7`, que ahora calcula la marca por fila).
- **«Falla en origin/2.4»**: las pruebas de YAL-67/69/70/71 no compilan en la base (piden la API nueva); la de YAL-84
  pasa en la base, por eso se cierra como «ya cuadraba».
- **Un rojo de interfaz ajeno al lote** en el gate: `TrendsInsightCardUITests.test_free_lastMonth_addsTheComparisonBullet`
  cae 2/2 con el centinela en 0. En «Mes pasado» el saldo sube +3,7 % (bajo el 5 % del resumen) y, con frase de
  tendencia, la de comparación se calla por diseño. La prueba depende de la fecha; el lote no toca el cálculo del saldo.
  Card YAL-418.
- **El camino sin foto del widget** arma las categorías sin marca por fila: card YAL-417 (lo vio el revisor).
- **El recuento de `ApproximateMarkWiringTests`** (:345-353) cuenta `marks(` hasta el final del fichero: su «5» es
  flojo. Anotado, sin tocar.
- **ADR-082 (préstamo de pantalla propia)** no aplica: el lote corrió en una sola máquina.

## Pruebas y mutantes

`YalaTests/MarcasAproximadasL19/` (13 casos, fechas y calendario de Lima inyectados, sin `.now`). Un mutante por
card, aplicados a la vez y restaurados; los controles (todo exacto) siguieron verdes:

| Card | Mutante | Resultado |
|---|---|---|
| YAL-67 | la magnitud dudosa por día se anula (`+= 0 * …`) | rojo |
| YAL-69 (app) | la fila usa la duda de todas las categorías | rojo |
| YAL-69 (widget) | `approximateByKey.values.reduce(0,+)` por fila | rojo |
| YAL-70 | cada tramo recibe la duda total | rojo (también en el agrupado) |
| YAL-71 | la marca del «vs» lee el flujo actual | rojo |
| YAL-84 | el saldo aplica el ajuste de grupo | rojo |
| YAL-67 (días cortos) | la duda del total de los días cortos se anula | rojo |
| YAL-69 (devolución) | la fila se mide contra lo movido (Σ\|importe\|) y no contra lo que enseña | rojo |
| YAL-70 (neto) | el neto del día se mide contra \|ingreso\| + \|gasto\| | rojo |

Los tres últimos los pidió el revisor con la checklist (ronda 1): las pruebas de antes eran solo de gastos y no distinguían el denominador. Con los dos casos nuevos (devolución y día con neto pequeño), sí.

## Lección

La foto del widget tiene su referencia congelada en `ReferenciaFotoPreLote7`: un campo nuevo de la foto que cambie lo
que la app escribe hace caer `FotoWidgetsFilasParidadTests` aunque el widget esté bien. Se actualiza la referencia con
la regla nueva y un comentario, no se apaga la prueba.

Evidencia: antes/después en `~/Claude/entregas/Yala--lote-l19-marcas-aproximadas/evidencia/`.

## Tickets originales

### weekday-bar-daily-average-unmarked


### Dos tarjetas llamadas «Promedio diario», una marcada y la otra no

#### Qué le pasa al usuario

En Estadísticas hay dos tarjetas con el rótulo literal **«Promedio diario»**, en pestañas hermanas.
Medido en simulador el 2026-09-09 con el mismo lanzamiento (iPhone 17 Pro, iOS 26.5, `Yala Dev`,
`-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed realista -uitest-seed-foreign-account JPY`,
período «Este mes»):

| dónde | clave del rótulo | lo que se ve |
|---|---|---|
| Estadísticas → **Resumen** → «Tus cifras» | `insights.dailyAverage` | **`≈ S/ 519.22`** |
| Estadísticas → **Tendencias** → «Gasto promedio por día» | `panel.weekdayBar.smallTitle` | **`S/ 3,944.00 /semana`** |

Capturas: `qa/evidencia-fx-20260909/07-resumen-promedio-diario-CON-marca.png` y
`06-tendencias-flujo-marcado-promedio-sin-marca.png`.

Los dos salen del mismo gasto del mismo período, del que la app ya declaró que **parte de su
conversión no usó la tasa del día**. Uno lo dice y el otro no.

#### Dónde, medido

`Yala/App/Views/Panel/WeekdayBarPanelWidget.swift`:

- `:36` — `AmountText(` del total, **sin** `isEstimate:` (el default de `AmountText.isEstimate` es
  `false`, `AmountText.swift:32`).
- `:137` — `appPreferences.currency(entry.average, currencyCode: currencyCode)`, también sin él.
- `:30` — `weekTotal = data.reduce(0) { $0 + $1.average }`.

#### Lo que sí es un desglose y lo que no

Esta distinción es la que decide el alcance, y conviene no perderla:

- **Los siete valores por día de la semana SÍ son buckets.** La señal del período no se puede
  repartir por día sin marcar uno cuyas conversiones pudieron ser exactas — es exactamente lo que
  [[fx-per-bucket-approximate-signal-missing]] deja fuera a propósito, y esa decisión no se toca.
- **`weekTotal` NO es un bucket**: es la suma de los siete promedios, o sea un agregado del período
  entero, igual que el «Promedio diario» de Resumen. Ése es el que puede y debe marcar.

Es otra vez el corolario del `CLAUDE.md`: la tabla del ticket padre nombraba `InsightsTabView.swift:546`
para «Promedio diario» y había **otra** superficie con el mismo rótulo y la misma magnitud.

#### Además se ve en el Panel

`WeekdayBarPanelWidget` no vive sólo en Estadísticas: `PanelWidgetSection.swift:679` lo monta
también como widget del Panel (oculto por defecto, `PanelDefaults.swift:56`). O sea que la
incoherencia puede quedar **en la misma pantalla** que el número grande que sí marca, para quien lo
active.

#### Criterio de hecho (AC)

- [ ] El total del widget lleva la marca cuando el gasto del período la lleva, y no la lleva cuando
      no. Los siete valores por día **siguen sin marca**, y el motivo queda escrito en el docblock.
- [ ] La señal llega por el carril que ya existe (`CashFlowSummary` / el productor de
      `WeekdaySpending`), sin inventar un segundo criterio ni un `0.05` suelto.
- [ ] Un test que falle si se pierde el cableado, y un caso que distinga el total del bucket.
- [ ] Comprobado que el widget del **Panel** y el de **Estadísticas** dicen lo mismo a la vez.

#### Relacionados

- [[fx-approximate-mark-missing-on-secondary-surfaces]] — la tanda que cubrió las otras superficies.
- [[fx-per-bucket-approximate-signal-missing]] — por qué los siete días se quedan sin marca.
- [[pie-header-total-unmarked]] — el otro agregado de período que quedó sin marca, hallado a la vez.

#### Medido en 2.1 (triage 2026-10-08)

- El total se llama hoy `weeklyAverage` (`WeekdayBarPanelWidget.swift:29-31`, antes `weekTotal`). Su `AmountText` (`:36`) sigue sin `isEstimate:`.
- Los siete buckets (`:137`) siguen sin marca, y eso es lo correcto.
- Ningún commit tocó el fichero desde el 2026-09-09.
- `pie-header-total-unmarked` es otra superficie, sigue abierto y no es un duplicado.

Triage 2026-10-08: abierto · medium → low · El AmountText del total semanal sigue sin isEstimate; el gemelo pie-header-total-unmarked es otra superficie y sigue abierto

### fx-category-totals-unmarked


### Los desgloses por categoría no pueden decir si son aproximados

#### Qué le pasa al usuario

El total de gastos del mes lleva «≈» y las categorías que lo componen no. No es una contradicción
—un total puede ser dudoso porque UNA categoría lo es— pero el usuario que quiere saber **cuál** no
tiene forma de averiguarlo: abre el desglose buscando el origen de la marca y todas las líneas se
presentan como exactas.

#### Dónde, medido el 2026-09-09

Ninguno de estos calculadores acumula la calidad de las conversiones que suma:

| calculador | qué alimenta |
|---|---|
| `TopSpendingCategoriesCalculator` | hero de Distribución fuera de modo Balance, pie de categorías, `TopCategoriesWidget` |
| el mismo, por subcategoría | `TopSubcategoriesWidget`, pie de subcategorías |
| `InsightsCalculator.calculateNeedDistribution` | los tres buckets de necesidad de Estadísticas |
| `buildTopCategories` / `buildTopSubcategories` de `WidgetDataCache` | las filas de los widgets de inicio |

Los sitios que pintan estos importes llevan ya el comentario que explica por qué NO heredan la
señal del total: la incertidumbre puede estar entera en otra categoría, y atribuírsela a ésta sería
inventar. El precedente que fija el criterio es `CashFlowSummary`, cuya señal va **por lado** por la
misma razón.

#### Por qué es `low`

El total que agrega estas líneas SÍ avisa (el del Panel desde el 2026-09-09; el de las tartas de Distribución desde el 2026-11-23, `pie-header-total-unmarked`), así que el usuario no ve un número
declarado exacto que no lo sea: ve un desglose sin marca bajo un total marcado. Es información que
falta, no información falsa.

#### Criterio de hecho (AC)

- [ ] Cada fila del desglose lleva su propia marca, medida con `ApproximateMarkThreshold` sobre las
      transacciones de ESA categoría.
- [ ] Un test que fije que una categoría exacta bajo un total marcado **no** se marca.

#### Medido en 2.1 (triage 2026-10-08)

- `TopSpendingCategoriesCalculator` no tiene ningún campo de calidad (cero coincidencias de `approx`), e `InsightsCalculator.calculateNeedDistribution` tampoco. `WidgetDataCache` marca ingresos, gastos, flujo y saldo, no las filas de categorías.
- Ningún commit desde el 2026-09-09 toca la marca en estos calculadores. Hermano con otra superficie: `pie-header-total-unmarked` (medium, el total del pie).

Triage 2026-10-08: abierto · low → low · los desgloses por categoría siguen sin marca; es información que falta, no falsa, porque el total sí avisa.

### fx-per-bucket-approximate-signal-missing


### El tooltip del gráfico no sabe si el día que enseña es aproximado

#### Qué le pasa al usuario

Toca un punto del gráfico de flujo y sale el detalle de ese día: ingreso, gasto y neto. Los tres sin
marca, siempre — aunque justo ESE día sea el que hace que el total del mes lleve «≈».

#### Dónde, medido el 2026-09-09

`CashFlowData` (`CashFlowCalculator.swift`) tiene `date`, `income`, `expense` y `net`. Ninguna señal.
`CashFlowCalculator` ya acumula las magnitudes aproximadas del período entero para producir las tres
señales de `CashFlowSummary`; acumularlas también **por bucket** es el mismo bucle.

Los sitios afectados llevan el comentario que explica por qué hoy no marcan: aplicar la señal del
período a un bucket le pondría «≈» a un día cuyas conversiones pudieron ser todas exactas — lo
contrario de lo que la marca significa.

#### Por qué es `low`

El tooltip es una consulta puntual, no el número que el usuario lee de un vistazo. El total que esos
buckets suman ya avisa. Es el mismo argumento que `fx-category-totals-unmarked`, y conviene mirarlos
juntos: los dos piden que un calculador que hoy agrega en una dimensión pase a agregar en dos.

#### Criterio de hecho (AC)

- [ ] `CashFlowData` lleva la señal por bucket, con `ApproximateMarkThreshold` sobre las
      transacciones de ESE bucket.
- [ ] El tooltip y las etiquetas de las barras la pasan.
- [ ] Un test que fije que un día exacto dentro de un mes marcado **no** se marca.

#### Medido en 2.1 (triage 2026-10-08)

- `CashFlowData` (`CashFlowCalculator.swift`) sigue con `date`, `income`, `expense` y `net`, sin señal por bucket. Ningún commit sobre `CashFlowCalculator.swift` desde el 2026-09-09.
- Conviene hacerlo junto a `fx-category-totals-unmarked`: los dos piden agregar la calidad en una segunda dimensión.

Triage 2026-10-08: abierto · low → low · CashFlowData sigue sin señal por bucket; el total del período sí avisa y el tooltip es una consulta puntual.

### fx-previous-period-amounts-unmarked


### El importe «vs período anterior» nunca puede llevar la marca

#### Qué le pasa al usuario

Junto al total del mes, la app enseña el del mes anterior para comparar. El actual puede llevar
«≈»; el anterior nunca, porque el número llega solo, sin su señal. El usuario compara un importe
declarado aproximado contra uno declarado exacto y las variaciones que salen de esa resta tampoco
dicen nada.

#### Dónde, medido el 2026-09-09

`CashFlowWidget` (el de la app) recibe `previousAmount: Double?` como parámetro suelto: la señal que
viaja en `summary` describe el período ACTUAL y usarla ahí marcaría un número que no describe. Está
escrito en el código, en el `AmountText` correspondiente.

Los tres callsites que pasan `previousAmount` lo calculan por su cuenta
(`PanelViewModel.calculateCashFlowWidget` y los dos de Estadísticas), así que la señal tendría que
salir de la misma pasada que el número.

`VariationChip` es el mismo caso elevado: su porcentaje sale de dos números y su incertidumbre es la
de los dos.

#### Criterio de hecho (AC)

- [ ] `previousAmount` viaja con su señal desde quien lo calcula, o se sustituye por un tipo que
      lleve las dos cosas juntas y no puedan separarse.
- [ ] Decidido qué hace `VariationChip` con dos señales: marcar el porcentaje, o no marcar y
      dejarlo escrito.

#### Medido en 2.1 (triage 2026-10-08)

- `CashFlowWidget` sigue recibiendo `previousAmount: Double?` suelto; su marca (`kpiValueIsApproximate`) describe solo el período actual.
- Los productores de `previousAmount` en `InsightsCalculator` (gasto, ingreso, neto y promedio diario del período anterior) pasan el número sin la señal, aunque `prevCashFlow` ya la calcula. `VariationChip` no tiene marca.

Triage 2026-10-08: abierto · low → low · previousAmount sigue viajando sin su señal y VariationChip sin decisión; información que falta, no falsa.

### widget-period-balance-ignores-group-bridge-adjustment


### El saldo del widget cuenta patas de préstamo que el gasto del mismo widget excluye

#### Qué le pasa al usuario

En el widget de la pantalla de inicio, el saldo y el gasto del período **no se calculan sobre el
mismo conjunto de transacciones**. Para un usuario con gastos de grupo bridgeados, el saldo incluye
las patas de préstamo derivadas del bridge y el gasto no. Los dos números salen del mismo snapshot y
del mismo período, y no cuadran entre sí.

#### Dónde, medido el 2026-09-09

En `WidgetDataCache.buildPeriodSummary`, los dos bucles difieren:

| bucle | filtros |
|---|---|
| ingreso/gasto | `guard tx.category != nil` · `adjustment.isSuppressed(tx)` · `preferredAmount(tx, adjustment:)` |
| saldo del período | ninguno de los tres: `preferredAmount(tx)` a secas |

Es **preexistente** — el bucle del saldo era así antes de que llevara marca de aproximado. Lo que
cambia el 2026-09-09 es que ahora `periodBalanceIsApproximate` recorre ese mismo bucle, así que la
marca hereda el conjunto: número y señal siguen siendo coherentes **entre sí**, y ese es el motivo de
no haberlo tocado de camino.

#### Qué hay que decidir antes de arreglar

Si el saldo debe proyectar «mi parte» como hace el gasto, o si el saldo de una cuenta es el saldo de
la cuenta y las patas del bridge cuentan porque el dinero salió de ahí de verdad. La app tiene la
misma pregunta resuelta en `LiveBalanceCalculator`, que **no** aplica `adjustment` — así que hay
precedente para las dos lecturas y conviene mirarlo antes de alinear.

#### Criterio de hecho (AC)

- [ ] Decidido qué conjunto es el correcto para el saldo del widget, con el precedente de
      `LiveBalanceCalculator` sobre la mesa.
- [ ] Los dos bucles usan ese conjunto, o queda escrito por qué difieren.
- [ ] Un test con un gasto de grupo bridgeado que fije la elección.

#### Medido en 2.1 (triage 2026-10-08)

- `WidgetDataCache.buildPeriodSummary` no ha cambiado: el bucle del saldo usa `preferredAmount(tx)` sin `adjustment` ni `guard tx.category != nil`.
- **Decisión:** A) el saldo es el de la cuenta, como `LiveBalanceCalculator`, y se deja escrito por qué difiere del gasto; B) alinear el saldo con «mi parte». **Recomendada: A**, con un test que la fije.

Triage 2026-10-08: abierto · low → low · los dos bucles siguen con conjuntos distintos y falta la decisión de cuál es el correcto.
