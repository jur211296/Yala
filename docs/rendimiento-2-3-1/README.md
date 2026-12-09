# Tirones y calor en 2.3.1 — diagnóstico de toda la app (5-dic-2026)

Pedido de Jürgen (4-dic): «No puedo navegar sin tirones […] no solo pasa en Panel ni en Registros». Esta sesión midió
toda la app con su cuenta real, encontró la causa común, arregló la parte transversal chica y deja cinco encargos.

## Cómo se midió

- **Con los datos reales, sin tocar nada**: iPhone 14 (iOS 27.2.1), TestFlight 2.3.1 (1) con la cuenta de Jürgen
  (3.078 registros). Instruments en modo «todos los procesos» (Animation Hitches, Time Profiler, Activity Monitor), que
  sí funciona contra una build de TestFlight, simbolizado con el dSYM de esa build (archive de la Mini). Ningún dato
  creado, editado ni borrado.
- **Perfilado fino y antes/después**: Yala Dev en `Release-Dev` optimizado (con `DEBUG` encendido de forma temporal, como
  las sesiones de eficiencia) y la semilla nueva `-uitest -uitest-seed-volumen` (3.100 registros: 2.313 del perfil
  `rendimiento` + 787 en los últimos 18 meses). La semilla de antes no servía en el teléfono: sembrar en el arranque
  pasa de 20 s y iOS cierra la app (`0x8BADF00D`, medido).
- cps = cuadros mostrados por segundo en los segundos con movimiento (meta: 60, el iPhone 14 es de 60 Hz). Congelamiento
  = el hilo principal no atiende más de 50 ms. Estado térmico: el de Instruments.

## Tabla de toda la app (TestFlight 2.3.1, cuenta real)

| Pantalla y gesto | cps | Congelamientos > 50 ms | Peor | Hilo principal | Térmico |
|---|---|---|---|---|---|
| Panel, desplazar | 37-40 (mín. 12) | 6 en 7 s | 161 ms | 33 %, y un recálculo entero del Panel (0,5 s) en medio | nominal |
| Panel ↔ Registros, 6 cambios | — | uno por cambio | 250-290 ms | — | nominal |
| Registros, entrar y desplazar | 52 (mín. 20) | 5 | **958 ms** (al entrar: 741 + 958) | — | nominal |
| Estadísticas: Resumen, Tendencias, Distribución | 46 (mín. 9) | 12 | 646 ms | — | nominal |
| Reportes: Flujo de caja y Comparativa | 49 (mín. 8) | 19 | **1.523 ms** | — | nominal |
| Compartido, entrar y desplazar | 34-46 | 3 | 390 ms | 40-55 % | nominal |
| Presupuestos, entrar y desplazar | 8-49 | 3 | 528 ms | 30-40 % | nominal |
| Pagos planificados, entrar y desplazar | 58 | 3 | **902 ms** al entrar | 60 % | nominal |
| Bandeja, abrir y desplazar | 49-52 | 4 | 739 ms | 50-80 % | nominal |
| Ajustes, abrir y desplazar | 59 | 1 | 408 ms al abrir | 20 % | nominal |
| Segundo plano 10 s y volver | — | 3 | 343 ms | 80 % un segundo | nominal |
| Arranque en frío | — | 9 | **946 ms** (a los 18 s) | ~90 % durante 5 s | nominal |
| Reposo 60 s en el Panel | — | 0 | — | 0 % | nominal |
| Reposo 5 min en el Panel | — | 0 | — | 1,2 % de media (máx. 6 %), 124 despertares/s | nominal |

En Yala Dev (Release, 3.100 registros, sin nube): desplazar el Panel da 45-59 cps (mediana 55) con el hilo principal al
35-40 %; entrar por primera vez en Registros, 1,0-1,2 s de bloqueo.

**Calor**: en ninguna medición el estado térmico salió de «nominal», pero el teléfono estuvo siempre en carga y la sesión
duró ~30 min de uso. En reposo Yala no gasta (1,2 %): el calor viene de usarla, por la causa 1.

## Causas, con su traza

### 1 · Cada aviso de datos recalcula todas las páginas montadas, también las ocultas (la causa común)

Tres decisiones, cada una razonable sola, se juntaron:

1. **17-mar-2026** (`1e77b5cfc`, «defer CloudKit remote change refreshes to view navigation»): un cambio remoto del
   almacén solo se apunta; la siguiente pantalla que aparece lo aplica subiendo `dataVersion`
   (`.appliesPendingRemoteChanges`, en ocho pantallas). El aviso (`NSPersistentStoreRemoteChange`) llega con **cada
   guardado de cualquier almacén**, también los de la propia app.
2. **8-jul-2026**: el motor de la nube corre un ciclo cada 60 s (drain, push, pull). En la cuenta de Jürgen los ciclos
   suben cambios locales que nadie tocó a mano (medido: confirmar subidas busca un reloj fila a fila, ~450-520 ms de hilo
   principal por ciclo con cambios).
3. **29-sep-2026** (`03b1517fe`, arreglo del iPad): la barra **monta las seis páginas desde el arranque**. Cada una
   escucha `dataVersion` y sus filtros, y recalcula aunque no se vea.

Resultado: casi cada navegación después de un guardado o de un ciclo de la nube recalcula **toda la app** en el hilo
principal. Traza (TestFlight, cuenta real): abrir Flujo de caja → Flujo de caja 624 ms, y detrás, ocultos, Registros
341 ms, Estadísticas 754 ms (de una vez: tras su primer cálculo ya no cede el hilo) y el Panel 617 ms; bloqueos de 1,07
y 1,52 s. Al tocar Registros: Estadísticas oculta, 762 ms. Reportes ya esperaba a estar a la vista desde el 20-nov; el
Panel, Estadísticas y Registros, no.

### 2 · Entrar en una pantalla hace el trabajo de una vez en el hilo principal

- Registros: la primera entrada carga y filtra todo en el `onAppear` (178 ms), agrupa por mes y suma cada día **dentro
  del `body`** (`RecordsMonthSectionsLogic.months` + `DailySpendingCalculator`, 80-106 ms) y el héroe calcula el saldo
  vivo en su `body` (73-146 ms). Cambiar de período con «Todo el tiempo» rehace la lista: ~2 s de SwiftUI.
- Pagos planificados: `RecurringChangesCards` detecta cambios de suscripciones buscando marcas por nombre de cobro
  (`SubscriptionBrandCatalog.match`, 231 ms) al aparecer → 902 ms congelado.
- Presupuestos (`BudgetsViewModel.loadData`), Bandeja y Compartido: 390-739 ms al entrar.

### 3 · Desplazar: el vidrio y la geometría se recalculan en cada cuadro

Con el instrumento de SwiftUI (Yala Dev, Panel): ~67.000 actualizaciones por segundo mientras se desplaza, casi todas de
Liquid Glass (`GlassEntryLayout`, `GlassEffectLayout`, `GlassContainerResolver`, ~50 por cuadro) y `GeometryReader`
(~50 por cuadro). Los `body` de Yala son solo 21 ms en 5,5 s. El primer culpable con nombre es el «?» de cada widget
(`WidgetHelpCircleLabel`, vidrio interactivo), dentro de `VerticalFoldReader`/`StaysOutOfVerticalBar`. Quitarle solo el
`.interactive()` **no** cambió los cps (54 → 54, medido): el arreglo es de diseño y de varias piezas, no de una línea.

### 4 · Arranque y segundo plano

Arranque en frío: recálculo del Panel 1,2 s, Spotlight 627 ms, foto de los widgets 619 ms, primer ciclo de la nube
519 ms (sube cambios locales), proyección 455 ms. La card «el Panel se queda ~20 s en el esqueleto» **no se reprodujo**:
el Panel salió con cifras en ≤ 3 s.

### 5 · Reposo

Sin CPU en reposo (0 % en 60 s; 1,2 % en 5 min). Los ~124 despertares por segundo vienen en parte del seguimiento de
cuelgues de Sentry, que mantiene un `CADisplayLink` a 60 Hz siempre (`SentryFramesTracker` en las trazas). Coste bajo;
apagarlo es una decisión (perderíamos los avisos de cuelgues).

## Qué se arregló en esta sesión

- **Una página oculta no recalcula: apunta y lo hace al aparecer** (`Yala/App/Logic/Rendimiento231/PaginaOcultaEspera`,
  cableado en el Panel, Estadísticas y Registros; Reportes ya lo hacía). Medido en Yala Dev con 3.100 registros, mismo
  guion (cambiar el período en Registros con el Panel y Estadísticas montados):

  | | Hilo principal por cambio | Peor congelamiento |
  |---|---|---|
  | Antes | 4,8 s y 5,7 s (≈ 100 % durante 4 s) | 691 ms y **1.564 ms** |
  | Después | 2,4 s y 2,5 s | 406 ms y 396 ms |

- **La etiqueta del chip de categoría de Registros** ya no recorre categorías × subcategorías cuando no hay nada elegido
  (43 ms por entrada, evaluada en cada variante de la `ViewThatFits`).
- **Semilla de volumen para el iPhone real**: `-uitest -uitest-seed-volumen` (siembra después del arranque, idempotente).

## Encargo 3 · Registros: entrar y cambiar de período (5-dic-2026, segunda sesión)

Medido con Instruments (Time Profiler, todos los procesos), iPhone 14, Yala Dev Release-Dev, 3.100 registros, el mismo
guion por coordenadas antes y después (entrar, «Este mes», «Todo el tiempo», dos veces cada uno):

| Evento | Antes | Después |
|---|---|---|
| Entrar en Registros (congelamiento que marca Instruments) | 956 ms | 534 ms |
| «Todo el tiempo» (tramo más largo del hilo principal) | 253-258 ms, con microhang | ~210 ms, sin hang |
| «Este mes» (tramo más largo) | 181-197 ms | 118-128 ms |

Qué cambió:

- **Los meses y los totales por día de la lista ya no se calculan en cada pintado.** `RecordsViewModel.monthSections`
  los guarda con su firma (lista agrupada, moneda, tasas); `calculateSummary` los deja hechos en la misma pasada que el
  resumen. La lista los recalcula solo si cambian los datos o los filtros.
- **La entrada filtra por tramos que ceden el hilo** (`applyFiltersInSteps`, con `CesionDelHilo`), y una pasada cortada
  no publica nada. Lo que se ve no cambia: mismas filas, mismo resumen, mismos meses (lo fija
  `YalaTests/RendimientoRegistros231/`).
- **El saldo vivo del héroe de Estadísticas se recalcula una vuelta después del cambio**, no en la misma actualización
  que pinta la página.

Lo que no llegó a la meta de 250 ms:

- **Entrar sigue en ~530 ms.** Son ~265 ms de SwiftUI montando la página antes de cargar, 93 ms de
  `DetailContainerViewModel.loadData` (síncrono en el `onAppear`) y el dibujo. Las dos primeras están fuera de este
  encargo. Propuesta: leer en `DetailContainerViewModel` por tramos con el molde de
  `PanelViewModel.fetchTransactionsInSlices`, y medir qué se monta al cambiar de pestaña.
- **Cambiar de período: lo caro no es la identidad de la lista.** Medido: antes de que empiece el cálculo hay
  ~150-200 ms de maquetación que recorren la lista VIEJA entera (meses → días → filas, con `ForEach` anidados dentro del
  `LazyVStack`); la lista nueva, al publicarse, casi no cuesta. `ForEach(months, id: \.start)` no rehace de más. Propuesta,
  sin cambiar lo que se ve: un solo `ForEach` por mes con elementos planos (cabecera de día o fila) e ids estables, o
  pasar a `List`; y guardar `monthOption` y `monthTitle` (hoy, un `DateFormatter` por llamada).
- **Desplazar a 60 cps** usa ~500 ms de hilo principal por segundo: es el encargo 4.

## Encargo 7 · Flujo de caja, Bandeja, volver a Registros y el ciclo de la nube (5-dic-2026)

iPhone 14, Yala Dev Release-Dev con `DEBUG` en una copia de perfilado, 3.100 registros, xctrace Time Profiler desde el
lanzamiento y un guion de toques por coordenadas. «Racha» = hilo principal ocupado sin ceder ni 1,6 ms. El ciclo de la
nube, en el simulador (`MedicionCicloNubeTests`, 100 cambios sobre 3.100).

| Traba | Antes | Después |
|---|---|---|
| Entrar en Flujo de caja: bloqueo / peor racha | 865 / 689 ms | 331 / 185 ms |
| Volver a Flujo de caja | 648 ms | 93 ms |
| Aprobar con la Bandeja abierta: hilo principal / peor racha | 1,90 s / 228 ms (722 ms del Panel de atrás) | 0,90 s / 138 ms (Panel: 0) |
| Cerrar la Bandeja | el Panel recargaba siempre | recarga solo si algo cambió, una vez y en etapas |
| «Todo el tiempo» → Panel (hilo principal) | 1,45 s, racha 147 ms | sin cambios |
| Volver a Registros (hilo principal) | 462 ms, filtros 162 ms | 307 ms, filtros 0 |
| Ciclo de la nube: peor bloqueo / total | 113-121 / 201-287 ms | 50-54 / 112-152 ms |

Qué cambió: la entrada de Flujo de caja calcula por tramos que ceden el hilo y publica al final
(`CashFlowPlanViewModel.recalcularPorTramos`; el calculador recibe los movimientos ya hechos); la configuración no
calcula sugerencias mientras mira si hay plan; con la Bandeja abierta el Panel cuenta como oculto y recalcula una vez al
cerrarla; volver a Registros sin cambios no repite la pasada (`RegistrosPasadaFirma`); el drain de la nube carga solo
las filas que traduce. Lo que queda en Flujo de caja: `MonthEndBalanceLogic` repite la proyección (~180 ms, la peor
racha) y la `@Query` de `FinancialReportView` reordena en memoria al entrar (~190-350 ms).

## Por qué las sesiones de eficiencia anteriores no bastaron

1. **Atacaron cuánto cuesta cada cálculo, no cuántas veces se calcula.** Etapas, cesión del hilo, lectura por tramos:
   cada recálculo bloquea menos, pero las seis páginas seguían recalculando juntas en cada aviso.
2. **Midieron sin la nube.** Con un almacén copiado y `-uitest` no corre el ciclo de 60 s ni llegan cambios remotos: el
   camino que más dispara en el teléfono de Jürgen no existía en sus mediciones. Midieron arranque, vuelta a primer plano
   y el Panel; no la navegación entre pestañas.
3. **El arreglo fue pantalla por pantalla.** Reportes aprendió a esperar a estar visible (20-nov); el Panel,
   Estadísticas y Registros, que son las más caras, no.
4. **El desplazamiento quedó como «decisión de diseño»** (eficiencia 5). Lo que ese ticket dice de `FABStackView` con
   `GlassEffectContainer` no está en el código de hoy.
5. Con 16.004 registros midieron más volumen que el de Jürgen, pero en el simulador o sin la cuenta real; no hay nada que
   se perdiera en un merge salvo lo del punto 4.

## Comparación con la versión publicada (2.3, rama `1.0`)

Mismos mecanismos en `1.0` (`appliesPendingRemoteChanges` y el observador de `dataVersion` en las cuatro pantallas, el
«?» con vidrio interactivo, el ciclo de la nube). No es una regresión de 2.3.1: crece con el volumen y con el uso de la
cuenta en la nube. La medición A/B en el teléfono con la build publicada no se hizo esta noche (encargo 1).

## Encargo 1 · cerrar la cascada (hecho el 5-dic-2026)

- **Las páginas que faltaban ya no recalculan ocultas.** Grupos, el detalle de grupo y el detalle de persona de
  Compartido callan su observador de datos con otra pestaña delante: su aparición carga siempre. Presupuestos y Pagos
  planificados, que al aparecer solo calculan, apuntan lo que llega y recargan al volver a la vista
  (`Logic/Rendimiento231/RecargaApuntadaAlVolver`). La Bandeja no lo necesita: es una hoja del Panel y solo existe
  mientras se ve.
- **El aviso de cambio remoto ya no cuenta los guardados de la contabilidad de la nube** (`YalaSyncMeta*`,
  `Logic/Rendimiento231/AvisoCambioRemoto`), y el pull de Grupos marca pendiente solo si la página cambió algo.
- **Medido en el iPhone 14** (Yala Dev, Release-Dev con `DEBUG`, `-uitest -uitest-seed-volumen`, 3.100 registros, con
  Planificación en la barra): borrar un registro de Restaurantes en Registros y volver a Planificación.

  | | Recargas de Presupuestos | Cuándo | «Comidas fuera» al volver |
  |---|---|---|---|
  | Antes | 3 | 2 con la página oculta, 1 al volver | 528,50 → 486,00 ✓ |
  | Después | 1 | al volver | 486,00 → 446,00 ✓ |

- **El guion del encargo** (Bandeja → Más → Flujo de caja → Registros → Panel → Registros, «Todo el tiempo», Panel,
  Compartido, Panel; Animation Hitches, 90 s): antes 87 cuelgues potenciales (8 de 250 ms o más, peor 1.054 ms), después
  84 (6 de 250 ms o más, peor 828 ms). Con la barra de siempre Planificación no está montada, así que la diferencia es
  pequeña a propósito. **Los seis que quedan son de la página que se abre**, perfilados uno a uno: entrar en Flujo de caja
  (`CashFlowProjectionCalculator`, 828 ms), la primera entrada en Registros (`DetailContainerViewModel.loadData`, 751 ms) y
  «Todo el tiempo» en Registros (`DailySpendingCalculator.dayTotals`, `RecordsMonthSectionsLogic.months`; 394 y 447 ms).
  Ninguno de una página oculta. La meta de 250 ms la cierran el encargo 3 (Registros) y una mejora de la entrada a Flujo
  de caja, que no tiene encargo todavía.
- **Lo que no se pudo medir:** de qué almacén vienen los avisos con la nube activa. El Yala Dev del iPhone 14 está en
  iCloud, no en la nube (en 2 min de arranque e importación: 134 avisos del personal, 3 de Grupos, 2 de la
  contabilidad), y la cuenta real solo está en el TestFlight, sin sondas. El filtro se aplicó igual: la contabilidad no
  guarda nada que la app enseñe, así que callar sus avisos es correcto sea o no la mayoría.

## Encargos de las siguientes sesiones (por impacto)

| # | Encargo | `toca:` |
|---|---|---|
| 1 | [Cerrar la cascada de recálculos al navegar](encargos/01-cascada-de-recalculos-al-navegar.md) — **hecho el 5-dic** (arriba) | aviso de cambios remotos, Grupos, Planificación, Bandeja |
| 2 | [El ciclo de la nube sin bloquear el hilo principal](encargos/02-ciclo-de-la-nube-sin-bloquear.md) | `Yala/Services/CloudSync/` |
| 3 | [Registros: entrar y cambiar de período sin congelarse](encargos/03-registros-entrar-y-filtrar.md) | `Yala/App/Views/Records/`, `RecordsTabView`, `StatsHeroView` |
| 4 | [Desplazar a 60 cps: vidrio y geometría por cuadro](encargos/04-desplazar-a-60-cps.md) | componentes de vidrio y de pliegue |
| 5 | [Arranque, Pagos planificados y el esqueleto de 20 s](encargos/05-arranque-y-pagos.md) | Spotlight, widgets, pagos recurrentes |

Trazas, scripts de análisis y vídeos: en el scratchpad de la sesión (no van al repo por tamaño, ~5 GB).
