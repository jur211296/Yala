---
description: Reglas inviolables de SwiftUI, presentaciones, Design System y fondos de vista. Se cargan al trabajar con vistas.
paths:
  - "Yala/App/Views/**"
  - "Yala/App/ContentView.swift"
  - "Yala/App/YalaApp.swift"
  - "Yala/App/Scenes/**"
  - "Yala/App/Models/AppRouter.swift"
  - "Yala/App/Models/SceneNavigation.swift"
  - "Yala/App/ViewModels/**"
  - "Yala/App/DesignSystem/**"
  - "Yala/App/Theme/**"
  - "YalaWidgets/**"
---
# SwiftUI · Presentaciones · Design System

## Estado
- `@Observable` SIEMPRE con `@MainActor`. `@State` SIEMPRE `private`.
- NUNCA `Binding(get:set:)` en body — usar `@Binding` + `.onChange()`.
- NUNCA `@AppStorage` dentro de `@Observable` (no triggerea updates).
- Preferir `@Observable` + `@State`/`@Bindable` sobre `ObservableObject`/`@Published`/`@StateObject`.
- **Preferencias persistentes → `AppPreferences` inyectado via `@Environment`.** NUNCA `@AppStorage` directo en views nuevas.
- **El contenido de una hoja puede rehacerse SIN cerrarla, y su `@State` nace de cero (medido el 2026-11-04).** Pasaba al
  entrar a Yala desde fuera con «Nuevo registro» a medias en otra pestaña. Fue en el runner del CI y una vez en local:
  mismo proceso, misma escena y la barra intacta. El formulario volvía con «0.00» y sin animación de cierre.
  ⇒ **Lo que la persona escribió no vive solo en un `@State` del contenido de la hoja**: lo guarda quien la presenta y se
  descarta en el `onDismiss`, no en un `onDisappear` del contenido, que también corre al rehacerse. Molde:
  `NewRecordDraft`. El rehecho se fuerza en XCUITest con `-uitest-rebuild-form-on-return`
  (`View.newRecordSheetIdentity()`). Una hoja nueva con formulario largo y el mismo riesgo copia el molde.
  **Que iOS cierre Yala lo cubre otra pieza, en disco** (card 77j1, decisión A de Jürgen, 2026-11-04):
  `NewRecordDraftStore` guarda un registro nuevo al dejar de estar activa la app (`.inactive`, no solo `.background`:
  matada justo al pasar a segundo plano, la escritura de `.background` no llegaba a disco, medido en XCUITest), lo
  recupera al abrir un registro nuevo a secas con «Empezar de cero» y caduca a las 24 h. Quién lo posee vive en
  `NewRecordDraft.ownsSavedDraft` (sobrevive al rehecho) y se borra en su `discard()`. Pin:
  `NewRecordDraftSurvivesCloseUITests` (el cierre se imita esperando a `.runningBackgroundSuspended` antes de
  `terminate()`).
- **Un singleton que NO es `@Observable` (`CloudAuthService.shared`) leído desde el body no repinta nada al cambiar, y un
  `@State` que se cambia pero el body no lee, tampoco.** `StorageSettingsView` cambia `refreshTick` cada segundo y ningún
  body lo lee: lo que repinta es que `controller.refresh()` cambie propiedades del controller `@Observable`. Medido por
  la review del 2026-10-06 (`migrate-card-keeps-promising-an-account-the-check-refused`): un botón apagado por algo leído
  de `CloudAuthService` se quedaba apagado tras cerrar la sesión hasta salir y volver a entrar. ⇒ **si un control depende
  de estado no observable, copia ese estado a una propiedad `Equatable` del `@Observable` y renuévala donde ya corre el
  refresco** (`CloudMigrationController.liveSession`, en `refresh()`): solo repinta cuando cambia de verdad. **Para la
  sesión hay aviso desde el 2026-10-23** (card nve0): `CloudAuthService.sessionDidChangeNotification`, al entrar un inicio
  de sesión y dos veces en `signOut()` (antes y después de soltarla). La pestaña de Grupos se quedaba en «Crea tu cuenta»
  más de 10 s tras conectar la cuenta; la escucha con un contador que el body lee (`sessionRevision`). **Solo para
  repintar**: con las seis páginas montadas oye también los inicios de sesión que una puerta rechaza después (bloqueo [I]),
  así que lo que se escribe al aceptar una sesión va en cada puerta. No cubre la sesión que el SDK borra solo (ticket
  `cloud-session-removed-by-the-sdk-does-not-announce-itself`). **Desde la card n533 (2026-10-28) el resto de lectores no
  escucha el aviso: llama a `CloudSessionRevision.shared.track()` justo antes de leer `hasSession`** —el contador
  `@Observable` que sube el único emisor del aviso—, y así se repinta el `body` que lo evalúe aunque no tenga estado
  propio (una pantalla empujada, una función compartida por dos pantallas). Medido en Ajustes: sin él, «Tu cuenta de
  Yala» no salía con la sesión ya conectada hasta cerrar y volver a abrir. **Una lectura nueva de la sesión que pinte,
  con su `track()` y su fila en `CloudSessionRevisionWiringTests`**; la que solo decide al tocar o al aparecer no lo
  necesita (`WelcomeGroupsGateView.exitCell`).

- **Mover un cálculo del body a una propiedad del VM CORTA el live-binding a los `@Model` que ese cálculo leía.** Un body que recorre objetos SwiftData queda observando sus propiedades una a una, así que una mutación **en sitio** (mismo objeto, otro importe) repinta sola sin que nadie recargue. Al precalcular en el ViewModel eso se acaba: la vista pasa a observar únicamente la propiedad del cache, y el refresco depende **entero** de que todo mutador llegue al recálculo. Medido el 2026-09-06 al mover las deudas de la tarjeta de grupo a `GroupsViewModel.debtsByGroup` (`recalculate()`): la lista de Grupos ya no repinta por una mutación in-place suelta, y `GroupsSyncClient.pullUntilExhausted` tiene salidas tempranas (`.transient`, sesión caducada, cap de iteraciones) que dejan páginas **aplicadas y guardadas sin bumpear `dataVersion`** — ahí la cifra se sostiene vieja hasta el próximo `onAppear`, pull-to-refresh o bump. ⇒ **Al precalcular en un VM, comprueba primero que TODO camino de mutación desemboca en el recálculo**, y prefiere la mutación que bumpea a confiar en la observación accidental. Contrapartida medida: en esa lista el cálculo en el body costaba **~25 ms por tecla del buscador** con 30 grupos, más que un frame entero.

- **Corolario en Estadísticas (medido el 2026-10-09): la señal de «datos nuevos» es `DetailContainerViewModel.dataGeneration`, no `allTransactions.count` ni `dataVersion`.** `.count` no ve una edición en sitio (mismas filas) y `dataVersion` salta 150 ms antes de la recarga del contenedor, así que quien lo observe lee los arrays viejos. Y la señal no puede avanzar en cada recarga: el contenedor recarga **dos veces por alta** (al guardar, por `dataVersion`, y al cerrar la pantalla de éxito, por el `onDisappear` del sheet), y un contador por recarga duplicaba el recálculo de Distribución. Por eso solo avanza si la recarga trae algo (otro `dataVersion` o arrays distintos). Una pestaña que precalcule cuelga de ella (`CategoriesTabView` y, desde el 2026-10-25, `TrendsTabView`).


- **Una página montada pero OCULTA no recalcula: apunta y lo hace al aparecer (tirones 2.3.1, 5-dic-2026).** La barra
  monta las seis páginas desde el 29-sep, y cada `dataVersion` (un guardado, lo que baja la nube, el cambio remoto que
  la siguiente pantalla aplica al aparecer) recalculaba Panel, Estadísticas y Registros a la vez en el hilo principal,
  aunque nadie los mirara: medido con la cuenta real de Jürgen (3.078 registros), abrir Flujo de caja recargó los tres
  ocultos (1,7 s). Las tres pasan por `PaginaOcultaEspera` (`Logic/Rendimiento231/`): sus observadores con la página
  oculta apuntan (`hasInterruptedWork`, `calculationInFlight`/`pendingReload`), y la aparición pasa `desdeLaEntrada:
  true`, porque su `onAppear` puede llegar antes que el `isRootPageShown` nuevo. Reportes ya lo hacía (20-nov). ⇒ **una
  página de pestaña nueva que recalcule por observadores pasa por la misma puerta**, y lo que pida su aparición corre
  siempre. Pin: `YalaTests/Rendimiento231/`.
  **Las demás páginas, desde el encargo 1 de tirones (5-dic):** Grupos, el detalle de grupo y el detalle de persona de
  Compartido callan su `onChange(of: dataVersion)` ocultas, porque su `onAppear` carga SIEMPRE (`setContext` →
  `loadData`). Presupuestos y Pagos planificados no recargan al aparecer (solo calculan): pasan por
  `RecargaApuntadaAlVolver`, que apunta oculta y recarga al volver la página a la vista (un detalle empujado encima sigue
  a su fila de la lista, y el `onAppear` de la lista no corre). ⇒ antes de callar un observador, mira si su aparición
  recarga; si solo calcula, apunta. La Bandeja no lleva puerta: es una hoja del Panel y solo existe mientras se ve.
  **Y el aviso de cambio remoto ya no cuenta los guardados de la contabilidad de la nube** (`YalaSyncMeta*`, cada ciclo
  de 60 s): lo decide `AvisoCambioRemoto` en el observador de `AppBootstrapper`; el pull de Grupos marca pendiente solo
  si la página cambió algo (`lastAppliedPageChangedData`).
- **Una página de pestaña no lee la pestaña elegida en su `body` (tirones 2.3.1 · 8, 6-dic-2026).** Un
  `.onChange(of: navigation.selectedMainTab)` escrito en el `body` de una página la hace depender de la pestaña: cada cambio,
  a cualquier pestaña, la evalúa entera aunque esté oculta. Y un `@Environment` declarado en la vista la invalida cuando
  cambia aunque el `body` no lo lea: `\.isRootPageShown` y `\.scenePhase` en `PanelView` repintaban el Panel al irse y al
  volver de segundo plano. Medido en el iPhone 14 con 3.100 registros: cambiar Panel ↔ Registros, de 377-511 a 227-352 ms.
  ⇒ **la reacción al cambio de pestaña pasa por `.alCambiarLaPestanaPrincipal`** (`Logic/Rendimiento231/`), y lo que una
  página pesada necesite de la página visible o de la fase lo lee un modificador propio (molde `PanelSegunLaPaginaVisible`,
  que pasa el valor a sus hijos y al manejador de la fase). Se comprueba con `let _ = Self._printChanges()` en el `body`:
  al cambiar de pestaña solo deben salir la página que se va y la que llega. Pin: `YalaTests/Tirones231Lote8/`.
- **La lista de Registros no calcula sus meses en el `body`, y su entrada filtra por tramos (tirones 2.3.1 · 3,
  5-dic-2026).** Meses y totales por día salen de `RecordsViewModel.monthSections`, guardados con su firma; los deja
  hechos `calculateSummary`, y `groupedRecords` sube una revisión al cambiar. Medido en el iPhone 14 con 3.100
  registros: entrar de 956 a 534 ms de congelamiento. ⇒ **un dato nuevo que la lista pinte por mes o por día entra en esa
  firma** (`MonthSectionsKey`), o la lista enseña cifras viejas; y **la entrada de Registros va por
  `applyFiltersInSteps`**, que no publica si la cesión la corta (página soltada o almacén cambiado). La vista de
  calendario con un día elegido sigue calculando a mano: es una lista corta. Pin: `YalaTests/RendimientoRegistros231/`.
- **Volver al Panel ya no recarga por costumbre: recarga si cambió su firma (2026-11-04, card zpgm).** La página sigue
  montada (y desde el 5-dic, oculta no recalcula: arriba), así que el `onAppear` solo recarga si cambió `dataVersion`, si
  hubo CUALQUIER guardado de SwiftData en el proceso (`StoreSaveCounter`, `ModelContext.didSave` de cualquier contexto),
  si cambió el día, si el contexto tiene cambios sin guardar o si un cálculo se canceló a medias
  (`PanelReloadFreshness`). Ahorra ~0,7 s de hilo principal por vuelta con 2.337 movimientos. ⇒ **un escritor que
  cambie lo que pinta el Panel sin GUARDAR y sin avisar no se ve al volver** (antes sí): guarda, o avisa. Y lo que
  el cálculo lea fuera del almacén (una preferencia, el reloj) necesita su observador o entrar en la firma.
  La espera de 150 ms del Panel es ahora FIJA desde la primera petición: lo que llega dentro se suma, no la reinicia.
  **La recarga lee los movimientos por tramos y cede el hilo entre uno y otro (2026-11-13, YALA-IOS-K)**: leídos de una
  vez, con un historial grande la app dejaba de responder más de 2 s (`PanelViewModel.fetchTransactionsInSlices`, tramos
  de 1.500 por clave fecha + instante de creación, con `<=` en el borde y descarte por identidad). Durante la lectura
  `recalculateTask` sigue puesto: un recálculo se suma al de esa vuelta y una recarga abre la siguiente
  (`finishRecalculation`). **Tras cada `await` de la recarga, una tarea cancelada no toca `recalculateTask`** (quien la
  canceló ya lo soltó) y un almacén soltado corta. Una lectura nueva de tabla entera en `loadData` pasa por tramos o se mide.
  Pin: `YalaTests/SentryHangs2026Nov/PanelSlicedLoadTests`.
  **El saldo grande no espera al pase por tramos del hero (barrido de la build 8, 24-nov-2026).** Cada guardado de
  cualquier contexto sube `StoreRemoteChangeCounter`, y ese aviso corta el pase y lo vuelve a empezar: con guardados
  seguidos (semilla, import) no termina nunca, y el Panel enseñaba todo menos el saldo. Fuera de «Solo gastos» el hero
  sale en cuanto el saldo está calculado (`PanelHeroFigureLogic.showsHero`, `hasCalculatedBalance`). ⇒ una cifra nueva
  del hero que salga de ese pase no se puede pintar «al terminar el pase» sin contar con eso. Pin:
  `YalaTests/BugsBarridoBuild8/SaldoPanelConGuardadosSeguidosTests`.

- **Entrar en Estadísticas no calcula en el `onAppear`, y solo calcula si cambió su firma (2026-11-11, G1 de la
  decisión 28).** Medido en el iPhone 14 con diez años (Release optimizado): el `onAppear` bloqueaba 7,5 s y el cambio
  de pestaña pedía otra pasada completa 150 ms después; volver a Resumen o a Distribución, otra. Ahora la entrada pasa
  por `DetailContainerView.requestCalculationOnEntry` (una sola pasada, diferida, en tramos con
  `StatisticsRecalculation.runInSteps`) y el esqueleto (`StatisticsLoadingSkeleton`) tapa las páginas hasta la primera.
  Tendencias y Distribución hacen su primer cálculo una vuelta después de aparecer, con `StatisticsCardsSkeleton` en su
  sitio. ⇒ **una entrada nueva de la pasada que pueda cambiar sin que un observador del contenedor lo oiga entra en
  `StatisticsCalculationStamp`**, o volver a la pestaña enseña cifras viejas. Y la carga del histórico se movió del
  `onAppear` a la pasada: como la página está montada desde el arranque, sus observadores piden pasadas aunque nunca se
  haya abierto (cambiar el período en el Panel), y sin `hasEnteredOnce` cargaban y calculaban los diez años en segundo
  plano. Una pasada nueva que cargue datos mira lo mismo. Pin: `StatisticsEntryFreshnessTests`,
  `StatisticsRespondsWithSkeletonUITests` (seam `-uitest-stats-calculation-delay-seconds`, solo alarga la espera).
  **Y volver a una página de Estadísticas no recalcula lo suyo si nada cambió (2026-11-24, encargo de fluidez).**
  `StagedTabPages` desmonta la página que se va, y la que vuelve nacía sin su `@State`: medido con diez años, el 70 % del
  hilo principal al alternar chips eran las tarjetas de Tendencias, el Sankey y «Tu dinero hoy» recalculándose igual.
  Tendencias y Distribución guardan lo calculado con su firma en `StatisticsPageMemory` (en el `StatisticsViewModel` del
  contenedor) y «Tu dinero hoy» va por `StatsMoneyTodayMemory` (por contenedor, por el entorno). ⇒ **un `onChange`
  nuevo que recalcule una de esas páginas lleva su campo en la firma** (`cardsKey`, `distributionKey`, `sankeyKey`), y
  un `@State` nuevo que salga del cálculo, en el snapshot y en la restauración; si no, volver al chip enseña cifras
  viejas. Pin: `YalaTests/EstadisticasFluidez/` (el cableado lee cada `onChange` y lo busca en la firma).

- **Las tres pestañas de Estadísticas comparan con el período anterior HASTA HOY (decisión 29 de la revisión 2.3,
  2026-11-12).** La regla es la de Resumen, `DateAlignmentHelper.alignedPreviousInterval(asOf:)`: en un período en curso
  el anterior llega al día equivalente a hoy; en uno cerrado, entero. Distribución y Tendencias cortaban en el último día
  con movimientos, y la misma pantalla comparaba contra dos tramos. Una suma nueva del anterior en Estadísticas pasa por
  `previousItemsUntilToday`, y una curva por `untilToday:`; el Panel sigue en el último día con datos (los parámetros son
  opcionales a propósito). Las tres llevan `ComparisonModeSelector` sin `dataEnd`. En Tendencias va con
  `.id(sessionState.comparisonMode)`: sin él, 2 de 3 corridas el toque cambiaba la tarjeta y los chips seguían en «el mes
  anterior» (medido en el vídeo del XCUITest; causa sin aislar, Resumen y Distribución no se midieron igual). Pin:
  `Estadisticas23ComparacionHastaHoyTests`, `Estadisticas23ComparacionVoiceOverUITests`.

- **Una gráfica nueva dice su conclusión con cifras y publica su descripción de iOS (decisión 26 de la revisión 2.3,
  2026-11-12).** `.accessibilityElement(children: .ignore)`, la etiqueta con el nombre, el valor con la frase de
  `ChartSpokenSummary` (de dónde a dónde, el punto alto o bajo, las partes; nunca «7 puntos») y
  `.accessibilityChartDescriptor(ChartAccessibilityDescriptor(...))`, que da a VoiceOver «Describir gráfica» y el sonido.
  El descriptor tiene que importar **SwiftUI**: el protocolo que pide el modificador es el de SwiftUI, no el de
  `Accessibility`, y con solo `Accessibility` el compilador dice que no conforma. Los montos van por
  `appPreferences.chartAmountFormat` («Ocultar montos» incluido). Pin: `Estadisticas23GraficasVoiceOverTests` (las ocho
  gráficas de Estadísticas y el Panel) y el árbol en `Estadisticas23ComparacionVoiceOverUITests`.
- **Lo que baja la nube con la app delante recarga en el acto (2026-11-13, card c8i9).** El aviso del motor
  (`.cloudSyncAppliedRemoteChanges`) pasa por `RemoteChangesFanOut`: con la app activa sube `dataVersion`; sin ella,
  queda pendiente para volver a primer plano. Antes solo marcaba pendiente, y tras «¡Tu cuenta está lista!» el Panel y
  Registros se quedaban vacíos con los datos ya en el teléfono. Y el Panel que carga VACÍO con el motor sin su primer
  tirón enseña su esqueleto hasta que el tirón termina (`PanelAccountDataWait`, techo 60 s), no S/ 0. El aviso de
  CloudKit (`NSPersistentStoreRemoteChange`) sigue solo marcando pendiente. Pin: `PanelWaitsForAccountDataTests`.
  **Y tras «Empezar» la espera arranca aunque ya haya cuentas (2026-11-16, barrido final de 2.3):** medido en el iPhone 14,
  al tocarlo habían llegado 2 de 6 cuentas y ningún movimiento, y «sin cuentas» no la encendía. `onFinishedToApp` arma
  `AccountEntryPanelWait` (en memoria, caduca con el techo) y el Panel la consume al empezar a esperar. Una entrada nueva a
  una cuenta que termine dentro del proceso la arma igual. Pin: `PanelWaitsAfterEmpezarTests`.

- **Un `onChange(of:)` sobre un `@Observable` puede DORMIRSE tras volver a primer plano, y el que recalcula una pantalla
  no puede depender de él (medido el 2026-11-05, iOS 27.2, lote P3, ticket
  `panel-stayed-filtered-after-removing-the-account-chip`).** En `PanelShell`, tras ir a inicio y volver, SwiftUI dejó de
  reevaluar el modificador cuando cambiaba SOLO `selectedAccountIDs`: quitar el chip escribía `1 → 0` sin que nada se
  enterara, el `onChange` se quedaba con el 1 y los `0 → 1` siguientes le parecían «sin cambio». El Panel seguía
  filtrado hasta relanzar (3 de 7 corridas de 10 rondas; con logs que leían la sesión en el `body` no salía: los logs
  tapaban el fallo). ⇒ **el recálculo por filtros de sesión vive en el ViewModel**, con `withObservationTracking`
  rearmado en cada cambio y una clave `Equatable` para no recalcular por escrituras del mismo valor
  (`PanelViewModel.observeSessionFilters`, `PanelSessionFilterKey`). Estadísticas y Registros siguen con `onChange`:
  medido el 2026-11-06 con el mismo conductor (`StatisticsRecordsFilterObservationUITests`), 0 fallos en 5 corridas de
  10 rondas en Distribución y en Registros. No dependen solo de ese `onChange`: Distribución tiene además
  `CategoriesFilterRecalcObservers`, y Registros recalcula al quitar el chip (`onFilterChange`), al cerrar Filtros y al
  cambiar de pestaña. Quitar uno solo de esos caminos no lo tumba; quitar los dos, sí (mutante, ronda 1).

- **La vuelta a `.active` de una pantalla con freno pasa por `ForegroundResume.whenApplicationActive` (2026-11-04,
  card n34p).** El `guard UIApplication.shared.applicationState == .active else { return }` de antes se saltaba también
  el `setBackground(false)` si la escena llegaba antes que la app, y la pantalla se quedaba sin recalcular hasta el
  siguiente cambio de fase. Ahora espera a `didBecomeActive` y deja `DEFERRED <pantalla>` en Console.app (`com.yala` /
  `ForegroundResume`): esa línea es la medida de si pasa en un aparato. Una pantalla nueva con freno lo usa; lo fija
  `ForegroundResumeTests`. Y el freno del Panel deja calcular con la app `.inactive` en primer plano (el arranque en
  frío antes de la primera activación); el paso a segundo plano lo sigue frenando `setBackground(true)` en `.inactive`.
  **Y volver a `.active` ya no recarga por costumbre (2026-11-26, lote 1 de eficiencia):** las seis pantallas pasan por
  `VueltaAPrimerPlano.alVolver` (`Logic/FrescuraAlVolver/`), que suelta el freno y, solo con la página a la vista y una
  vuelta del main actor después, comprueba la firma de la pantalla; oculta, no calcula y lo hace al aparecer. Medido en el
  iPhone 14 con 16 k: el bloqueo tras volver pasó de 9 s a 0 s. ⇒ **una pantalla nueva con freno vuelve por ahí, con su
  firma** (la suya, o `FrescuraAlVolver` tomada al irse), y **lo que el freno descarta o corta con la app fuera se apunta**
  (`PanelViewModel.hasInterruptedWork`, `RecalculationDebouncer.hasUnfinishedWork`): sin la recarga incondicional, un
  recálculo de filtros o de tasas pedido con la app fuera se perdería. Pin: `YalaTests/EficienciaVolverSinRecalcular/`
  (ningún `onChange(of: scenePhase)` de `Yala/App` recarga a pelo).
  **Y al irse, nada largo de una vez en el hilo principal (2026-11-26, lote 3 de eficiencia).** iOS pide la foto de la
  escena al pasar a segundo plano y cierra la app (`0x8BADF00D`) si el hilo no la atiende en 10 s: medido en el iPhone 14
  con 16 k, abrir Yala en frío y salir a los 3 s la cerraba 4 de 5 veces (el cálculo del Panel y, detrás, la foto de los
  widgets). Ahora el cálculo del Panel va por etapas que miran el freno entre una y otra
  (`PanelViewModel.performCalculationInStages`), la foto de widgets al irse sigue por etapas con permiso de segundo plano
  (`WidgetDataCache.flushPendingUpdate`) y Spotlight lee por tramos y se corta (`SpotlightIndexService`). ⇒ **un trabajo
  nuevo que corra al pasar a segundo plano, o que pueda estar en vuelo en ese momento, cede el hilo y se corta**; si
  necesita terminar fuera, por etapas y con `beginBackgroundTask`. Tirar para actualizar también mira la firma del Panel
  (`refreshIfStale`). Pin: `YalaTests/EficienciaSegundoPlano/`.
  **Y dentro de cada etapa, por tramos (2026-11-26, lote 4 de eficiencia).** El cálculo del Panel cede el hilo cada ~25 ms
  (`CesionDelHilo`, `Logic/RecalculoPanel/`) y lo que busca por fecha va por un índice armado una vez por recálculo
  (`IndiceFechasMovimientos`, que devuelve los movimientos en el orden original: las sumas no cambian). Medido en el
  iPhone 14 con 16 k: bloqueos del Panel al arrancar de 16,7 s a 5,3 s. ⇒ **un recorrido nuevo del historial dentro del
  cálculo va por `cesion.porTrozos` o pide su intervalo al índice**, nunca un `transactions.filter` de una vez, y **una
  parte nueva se publica al final de su etapa**: si la cesión la corta, no publica. Con más cesiones, otra tarea puede
  borrar un movimiento entre dos tramos: un guardado que deja borrado algo del cálculo lo corta y pide la recarga
  (`lostRowsToADeletion`). Lo que sigue de una vez: la proyección del saldo (~0,9 s, motor del flujo de caja). Pin:
  `YalaTests/EficienciaRecalculoPanel/`.
  **Y lo del arranque que no pinta el Panel, después de sus cifras (2026-12-05, tirones 2.3.1 · 5).** La foto de los
  widgets y la reconciliación de Spotlight iban por tramos, pero empezaban 1-2 s tras el arranque y sus tramos se metían
  entre las etapas del primer cálculo del Panel. Ahora esperan a `PanelConCifras` (`Logic/FotoWidgetsArranque/`): el
  Panel la abre al terminar su primer cálculo y, si no hay Panel que calcule (solo grupos, bienvenida, almacén que espera
  a la nube), la abre un techo de 6 s contado desde la primera espera. ⇒ **un trabajo nuevo del arranque que no pinte el
  Panel pasa por `await PanelConCifras.esperar()`**; lo del paso a segundo plano no espera
  (`WidgetDataCache.flushPendingUpdate`). Pin: `YalaTests/TironesArranquePagos231/`.
  **Y una tarjeta que lee el historial no detecta en su `onAppear` (2026-12-05, tirones 2.3.1 · 5).** Entrar en Pagos
  planificados congelaba 902 ms con la cuenta real porque «Pagos que se repiten» y los avisos de precio y de baja
  detectaban antes del primer cuadro. Ahora piden el trabajo con `RefrescoTrasPintar` (`Logic/PagosRecurrentes/`), que
  corre en el hilo principal un cuadro después, con el contexto atado al almacén (`BoundStoreContext`). ⇒ **una tarjeta
  nueva que recorra el historial al aparecer pide su refresco por ahí**, y lo que se repite por cobro (normalizar un
  nombre, buscar su marca) se calcula una vez por nombre o se indexa una vez (`SubscriptionBrandCatalog.matchKeys`).
  Medido en el iPhone 14 con 3.100 registros: entrar pasa de ~700 a ~500 ms y la detección (~80 ms, antes ~200) ya no
  cae dentro. Pin: `YalaTests/TironesArranquePagos231/`.

- **«Solo grupos» tiene dos orígenes desde el 2026-10-26 (card p0iu), y la shell los lee juntos.** Sin sesión privada
  (`!hasPrivateSession`, el eje) o con sesión privada y «Solo grupos» elegido en «Cómo usas Yala» (`GroupsOnlyViewMark`,
  espejo `SessionState.prefersGroupsOnlyView`). ⇒ **un gate de SHELL o de visibilidad lee
  `sessionState.isGroupsFocusedShell`**, nunca `!hasPrivateSession`: con la lectura vieja, quien eligió solo grupos vería
  filas, pestañas o temas de la app completa. **Un gate de DATOS sigue leyendo el eje** (bridge, borrados, cierre de
  sesión, la cuenta de los formularios de grupo): la vista no apaga la sesión, y por eso los gastos de grupo siguen
  llegando a los registros. La puerta destacada de Ajustes y Más distingue los dos orígenes con
  `UsageModeLogic.returnEntry`, y el intent `.presentFullModeActivation` es la VUELTA cuando hay sesión privada
  (`SessionState.isGroupsOnlyByChoice`). Un productor nuevo de avisos personales mira `PersonalRemindersPause` primero.
  **Y un intent nuevo de Apple Pay o Siri que deje un borrador o conteste con finanzas mira `GroupsOnlyIntentGate`
  primero** (encargo S11e, 2026-10-27): en esa shell la Bandeja no se ve, así que dice «Activa / Vuelve a Yala
  completo» y su enlace es `activate-full`. Al volver, los pagos programados que vencieron en la pausa no salen
  (`ScheduledPaymentDraftService.skipOccurrencesMissedDuringPause`, antes de levantar la marca y tras `processDuePayments`).

## Gotchas de vistas

- **Con Primeros pasos a medias el Panel es progresivo y nada enseña consejos (acuerdo de Jürgen del 19-nov-2026).** La
  regla vive en `PrimerosPasosPanelGate` (`SetupDeckLogic.swift`): solo las secciones que el mazo ya abrió (la cuenta tras
  el paso 1, también en «Solo gastos», que desde el 25-nov-2026 se hace de cero, sin cuenta creada sola; «Últimos
  registros» tras el 2; Planificación tras un «Sí» en el 3 o el 4), sin
  barra de filtros, sin tarjeta de tipo de cambio y solo los avisos de la nube y de versión nueva. **El saldo grande
  tampoco sale antes de la cuenta** (`showsBalanceHero`, decisión 137, 22-nov-2026): al entrar, solo el mazo. Las guías de pantalla
  con X, los coach marks, los consejos de TipKit y la guía de «días después» se callan con
  `SetupChecklistManager.isPrimerosPasosShown` y no se dan por vistos. ⇒ **una sección, un aviso, una guía, un coach mark
  o un `Tip` nuevos pasan por esa puerta**: un `PanelNotice` nuevo entra en `allows(_:)`, un `Tip` lleva la regla de
  `PrimerosPasosTipGate`, y un coach mark que SEA parte de un paso lleva `partOfPrimerosPasos: true`. Pin:
  `YalaTests/PanelProgresivo/`, `YalaTests/SoloGastosPrimerosPasos/`.
  **La oferta del mes de Pro tampoco sale a mitad (opción B de Jürgen, 20-nov-2026):** con el mazo, su momento es el
  final del paso 2 (`TrialOfferMoments.noteRecordStepFinished`, tras «¿Borramos los de prueba?» y la guía de la
  Bandeja); guardar un registro no la pide (`TrialOfferMomentLogic.isHeldByPrimerosPasos`) y el final del paso 7 solo
  la pide si aquella no salió. **Y no hay tour de Ajustes ni tour Pro**: lo de Pro se enseña en «¡Listo! Tienes Pro»
  con `ProTryNowSection`, que abre la función al cerrarse la hoja. Un momento nuevo de oferta pasa por esa puerta; un
  tour nuevo de Pro, no: se suma a «Pruébalo ahora». Pin: `YalaTests/PrimerosPasosPaso7/`.

- **Una foto que la persona elige entra por `PhotoIntake`, nunca por `UIImage(data:)` (medido el 2026-11-12, YALA-IOS-B).**
  `Image(uiImage:)` decodifica la foto a tamaño completo al pintarla, también en una miniatura, y la copia vive mientras
  se ve: diez fotos de 48 MP subieron la app de 65 MB a 1.929 MB. `PhotoIntake.image(from:maxEdge:)` la reduce al leerla
  (ImageIO) y `image(reducing:maxEdge:)` hace lo mismo con la de la cámara. Para leer, `currentIntakeMaxEdge()`; para
  guardar, el tamaño con que se guarda. Una puerta nueva de fotos se añade a `PhotoIntakeTests.everyEntryGoesThroughIntake`.

- **Una capa encima de una página de pestaña NO tapa las barras de UIKit, y el marco de un botón de la barra no está en
  coordenadas de la ventana (medido el 2026-11-12, iOS 27.2, guías «dónde vive cada cosa», Y23-15).** La barra de
  arriba y la de pestañas quedan por encima del contenido: un oscurecido de la página las deja encendidas y un recorte de
  foco no puede rodear «Configurar Panel» ni la pestaña «Más». El `frame(in: .global)` medido con `onGeometryChange` en
  un botón de la barra llegó con una y desplazada (la tarjeta se pintó encima de la barra). ⇒ la tarjeta se coloca con
  el alto de la barra y el área segura de la página, y el marco medido solo da la x de la flecha (`PanelPlaceGuideLayer`);
  la pestaña se localiza por su etiqueta en la `UITabBar` (`TabBarItemLocator`). Y el Panel pinta bajo la barra de
  arriba: su área segura solo descuenta la hora.

- **Un `Picker` segmentado NO pasa su título a accesibilidad; uno `.menu` con `.labelsHidden()` sí (medido el
  2026-11-10, iOS 27.2, lote 04 de mejoras necesarias 2.3).** Con `Picker("Tipo de pago", …).pickerStyle(.segmented)`
  el `TabGroup` salió con etiqueta vacía en `axe describe-ui`; con `.accessibilityLabel(…)` encima, «Tipo de pago». El
  `.menu` del día del mes, con título y `.labelsHidden()`, sí lleva el nombre (XCUITest
  `PlanningNecesariasLote04UITests#test_paymentEditor_selectorsHaveNames`). ⇒ un selector nuevo lleva título
  siempre, nunca `Picker("")`; si es segmentado, además `.accessibilityLabel`. **Desde el 2026-11-12 lo fija un
  barrido de `Yala/App`** (`VoiceOverSelectoresConNombreTests`): ningún `Picker`, `DatePicker`, `ColorPicker` ni
  `Toggle` con título vacío. Lee el código con los espacios colapsados porque el título puede ir en otra línea: así
  cazó la hora de las notificaciones, que el grep de una línea no veía. Un rótulo que es un `Text` aparte en la fila
  no le llega al control: va también como título (con `.labelsHidden()`) y como `.accessibilityLabel`.

- **Un freno «solo con la app activa» que DESCARTA la petición deja la pantalla sin cargar en el arranque del iPad
  (medido el 2026-11-05, iPad Pro 13, iOS 27.2, barrido final 2.2).** El Panel pedía su carga en el `onAppear` y en el
  cambio de fase a `.active`, y los dos llegaban antes de que `UIApplication.applicationState` fuera `.active`: el freno
  (`guard isApplicationActive() else { return }`) los tiraba y nadie volvía a pedirla (inferido: repetirla al activarse
  lo cura, medido). El Panel se quedaba en el
  esqueleto hasta mandar Yala a segundo plano y volver; en el iPhone no pasaba y la 2.1 tampoco lo tenía. ⇒ **un freno
  así apunta lo que descartó y lo repite al activarse** (`PanelViewModel.missedWhileInactive` +
  `UIApplication.didBecomeActiveNotification` en `PanelActivationObserver`). `RecalculationDebouncer` (Grupos) tiene el
  mismo freno sin repetición; en las capturas del barrido Grupos sí cargó al relanzar en el iPad (no se buscó la carrera
  a propósito). Pin: `PanelColdLaunchActivationTests`.
- **Dos botones en la MISMA fila de una `List` llevan cada uno estilo propio (`.plain`, `.borderless`), nunca el automático
  (medido el 2026-11-16, iPhone 14, card lplc).** Con el estilo automático, la fila entera pasa a ser zona de toque y el
  centro de «Vaciar mis datos» abría «Exportar una copia antes» (3 de 3). **El simulador no lo reproduce**: un XCUITest
  que tocaba el centro por coordenada salió verde también sin el arreglo. Se prueba en el teléfono. Pin:
  `WipeButtonOwnTapWiringTests`.
- **Un botón dentro de la etiqueta de otro botón no existe para XCUITest ni para VoiceOver, y un botón de fondo
  (`.background { Button … }`) se queda el toque aunque haya otro encima (medido el 2026-11-17, iOS 27.2, hoja de foto).**
  La descripción editable de «Esto leí» no salía en el árbol dentro del `Button` de la fila, y movida delante de un botón
  de fondo, tocarla abría el formulario. Lo que funciona: la fila abre con `.onTapGesture` (el `Button` hijo gana su
  toque), el botón de fondo lleva `.allowsHitTesting(false)` y solo sirve a VoiceOver (etiqueta de la fila entera e id
  de siempre), y las piezas que no se tocan van con `.accessibilityHidden`. Y la zona del botón hijo, a lo ancho de su
  línea: con un texto corto («Wong») el dedo caía al lado. Molde: `VoiceDraftReviewCard(editsNoteInPlace:)`.
- **Un `PasteButton` con un `.onTapGesture` en un PADRE no recibe el dedo (medido el 2026-11-05, iPhone 14, iOS 27.2,
  QA de Grupos L12-16).** `.dismissKeyboardOnTap()` colgado del `ScrollView` de «Pega tu enlace de invitación» se quedaba
  con el toque y «Pegar» no hacía nada; quitado, pegaba. ⇒ en una pantalla con `PasteButton`, el gesto que oculta el
  teclado va en una capa de fondo hermana del contenido (`.background { Color.clear.dismissKeyboardOnTap() }`), que sigue
  ocultándolo al tocar fuera (medido en el mismo iPhone). El simulador no lo reproduce: allí el `PasteButton` ignora
  todo toque sintético. Pin: `PasteButtonTapWiringTests`.

- **`.sheet(isPresented:)` con el contenido sacado de OTRO `@State` sale VACÍA si el `body` no lee ese estado fuera del
  cierre (medido el 2026-10-17, iOS 27.0, lote 8).** Buscar ponía `detailTransaction = record` y `showsDetail = true` en
  el mismo toque, y la hoja se presentaba con `if let transaction = detailTransaction` en nil: el cierre se quedó con el
  valor de antes. Con un `@Observable` (Registros, `RecordsViewModel`) el mismo molde funciona. ⇒ **para presentar UN
  objeto, `.sheet(item:)`**; si hace falta encadenar otra presentación al cerrar, guarda el objeto en un estado aparte
  (`recordAwaitingEditor`) antes de vaciar el `item`. Pin: `UXAudit22Lote8CWiringTests`.
  **Y es intermitente (medido el 2026-11-12, iOS 27.2, hoja de éxito de deslizar en la Bandeja):** con el molde viejo,
  la primera vuelta de cada caso salió bien y la segunda vacía. Un XCUITest verde suelto no lo descarta: se mide con
  `-test-iterations 3 -run-tests-until-failure`, y el pin barato es un scan del cableado (`InboxSwipeSuccessSheetWiringTests`).
  Novedades (`ContentView`, `whatsNewData`) sigue con el molde: ticket
  `whats-new-sheet-may-show-blank-like-the-inbox-swipe-sheet`.
- **Una hoja que reescribe el registro que tiene abierto un editor deja al editor con datos viejos, y su «Guardar» los
  vuelve a escribir (review del 2026-11-02, card 6u5f).** «Tu parte» abierta desde el editor de la pata con receta pasa el
  puente, que le cambia el importe (al de la línea ancla) y, con una recarga de ancla, la convierte en transferencia; el
  editor seguía con el importe y la categoría que cargó al abrir, y guardar pisaba lo primero y borraba el par de lo
  segundo. Refrescar un campo no basta: el editor escribe todos. ⇒ **si la hoja guardó, el editor se cierra al volver**
  (`NewTransactionView.closeEditorIfSplitWasSaved`, con el aviso del `onSaved` de la hoja); si se canceló, sigue.
- **Un `.task` (o un `onAppear`) colgado de un `Group` cuyo contenido es un `if` falso no corre nunca (medido el
  2026-10-21, iOS 27.0, lote decidido 14).** Los modificadores de un `Group` se reparten entre sus hijos; sin hijos no
  hay vista que aparezca. La tarjeta de avisos de grupo medía su estado en ese `.task` y no salía jamás. ⇒ **lo que mide
  antes de decidir si se pinta cuelga de un marcador propio que solo existe hasta tener respuesta**
  (`Color.clear.frame(width: 1, height: 1).task { … }`, molde de `GroupNotificationsOptInCard`).
- **El `onAppear` de un `ViewModifier` puede correr ANTES que el de la vista que lo lleva (medido el 2026-10-17, iOS 27.0,
  lote 9).** `BudgetAlertOpening` (abrir el presupuesto de una alerta) buscaba en `viewModel.allBudgets` desde su
  `onAppear`, y el `onAppear` de `BudgetsListView` —el que hace `setContext`— aún no había corrido: lista vacía, el
  aviso consumido y nada abierto. Lo cazó un XCUITest en rojo. ⇒ **lo que un modificador lea al aparecer lo prepara él**
  (aquí, `viewModel.setContext(modelContext)` idempotente antes de leer), no cuenta con el orden de los `onAppear`.
- **Una hoja pedida por una vista recién montada tras una reconstrucción (`.id(...)` de `ContentView`) puede llegar con las
  hojas del árbol VIEJO aún cerrándose, y UIKit la rechaza (medido el 2026-10-24, iOS 27.0, card 6d71).** Al cambiar el
  idioma, el Panel nuevo pedía Ajustes en su `onAppear` (+ una vuelta del main actor) con Ajustes y el selector de antes
  todavía presentados: `Attempt to present … which is already presenting`, la ventana quedaba vacía medio segundo después
  y el flag `isPresentingSettings` en `true` sin hoja — el botón de Ajustes, muerto hasta cerrar la app. Iba por la
  carrera: a mano, con toques lentos, salía bien; el XCUITest caía 2 de 3. ⇒ **espera a que la ventana no tenga nada
  presentado (`ModalPresentationProbe`) y verifica que la hoja llegó; si no, baja el flag** (`SettingsReturnOpening`).
  Una vuelta del main actor no basta: el cierre de UIKit dura ~0,3-0,5 s.
- **Un empuje con `navigationDestination(item:)` pedido en el PRIMER `onAppear` de una vista que se está montando por un
  cambio de chip se pierde sin aviso (medido el 2026-10-17, iOS 27.0, lote 10).** El recordatorio de un pago cambia
  Planificación al chip de Pagos y, en el mismo instante, `ScheduledPaymentAlertOpening` ponía el `item`: encontraba el
  pago y no empujaba nada. Puesto una vuelta del main actor después (`Task { @MainActor in item = … }`), empuja. Con la
  vista ya montada (el caso de presupuestos, L9-5) no hace falta. Lo cazó
  `ScheduledPaymentsLote10UITests#test_reminderTap_opensThatPaymentsDetail` en rojo.
- **Pasar de un `fullScreenCover` a otro del mismo anchor deja ~0,6 s de negro, y la cura —un solo cover que cambia
  de contenido— se lleva por delante el `onDismiss` del que desaparece (medido el 2026-10-25, card 4gfj).** UIKit baja
  uno entero y sube el otro; entre medias se ve lo de debajo. Con un cover y `.transition(.opacity)` sobre el fondo
  común (pintado DEBAJO de las dos pantallas, o el centro del fundido deja ver el del cover) el salto se funde, pero
  volver de una pantalla a la otra ya no cierra nada: lo que limpiaba su `onDismiss` tiene que correr también al cambiar
  el contenido, y el respaldo del `onDismiss` solo si lo último pintado era esa pantalla. Mientras baja, el cover sigue
  pintando lo último, no lo que dicen los flags apagados. Molde: `WelcomeFlowModifier` + `WelcomeCoverContentLogic`.
  **Y las dos pantallas llevan `.zIndex(1)` (medido el 2026-10-28, iOS 27.0, card feer)**: sin él, la que SALE se pinta
  por debajo del degradado opaco del `ZStack` y desaparece en un fotograma; solo se veía fundirse la que entraba. Vale
  para cualquier `ZStack` con un fondo opaco y un `switch` con `.transition` encima.
- **`.allowsHitTesting(false)` en un fondo dentro de la etiqueta de un `Button` deja esa zona sin toque, aunque el contenedor
  lleve `.contentShape` (medido el 2026-11-16, iOS 27.2, tarjetas personalizables).** Las miniaturas del editor de diseño
  de tarjeta solo respondían sobre su texto: el toque sobre el dibujo (`CardBackgroundView`) no llegaba al botón. Un fondo
  decorativo no se marca «no tocable»: basta `accessibilityHidden(true)` para que VoiceOver no lo lea. Y una vista que se
  estira (`maxHeight: .infinity`, la tarjeta del carrusel) fija encima de un `ScrollView` se come media pantalla: ahí va
  con `.fixedSize(horizontal: false, vertical: true)`.
- **Un `.overlay` colgado DESPUÉS de `.glassEffect` no se ve: el cristal lo tapa (medido el 2026-10-17, iOS 27.0).** El
  contorno rojo de la cápsula de un filtro oculto estaba en el código y no salía en pantalla. Antes del `.glassEffect`,
  como contenido, sí (`FilterChipView`).

- **Un `.confirmationDialog` colgado de un BOTÓN no pinta el `Button(role: .cancel)` en iOS 26 (medido el 2026-10-04,
  iPhone 17 Pro, iOS 27.0).** Sale anclado al botón y la salida de cancelar no aparece: `app.sheets.buttons[id]`
  no la encuentra y la persona solo puede tocar fuera. ⇒ si la opción de «no hacer nada» tiene que verse —porque es
  una decisión sobre datos—, dale un `Button` normal sin rol. Molde: `StorageSettingsView`, diálogo del borrado de
  iCloud pendiente (`PendingICloudWipeMigrationUITests`). **Colgarlo de la raíz de la pantalla tampoco lo arregla
  (medido el 2026-10-17, lote 20):** esta regla decía que los de `StorageConfirmations` no tenían el problema, y
  «¿Activar la nube?» salía con solo «Continuar»; los siete de esa pantalla pasaron a botón sin rol
  (`PendingICloudWipeMigrationUITests#test_activateCloudConfirmation_showsCancel_andCancelStops`).
  **Colgarlo de la raíz no siempre basta (medido el 2026-10-16, lote 18):** en el flujo de caja, el de borrar una
  línea (en el detalle del mes, dentro del scroll) y el de «Reiniciar plan» (en el contenido de Reportes) salían como
  globo anclado a media pantalla, sin «Cancelar». Se pasaron a `.alert`, que siempre pinta las dos salidas
  (`CashFlowPlanUITests#test_resetPlan_asksWithAVisibleCancel`). En XCUITest los botones de esa alerta salen
  duplicados en el árbol: `.firstMatch`.

- **Una hoja colgada del contenido RAÍZ de una `NavigationStack` se reconstruye desde cero al cambiar el tamaño del
  texto, sin cerrarse (medido el 2026-11-05, iPhone 17 Pro, iOS 27.2, card mbj6).** Exportar, abierta desde la lista de
  Ajustes, pasaba de «Exportar 2 registros» a «Exportar 5» y plegaba «Más opciones»: su vista se desmonta y se vuelve a
  montar con el `@State` nuevo. Ni la lista ni el `activeSheet` cambian; solo el contenido de la hoja. La hoja de Ajustes
  que presenta el Panel (colgada FUERA de su pila) no lo sufre. ⇒ **una hoja con estado que la persona va rellenando
  cuelga del CONTENEDOR de la pila**, como las alertas de abajo (molde: `ProfileView.settingsSheets`, pin
  `ProfileSheetsAnchorWiringTests`). El XCUITest no puede cambiar el tamaño del texto con la app abierta: se mide con un
  conductor que espera un fichero de señal mientras el host corre `simctl ui <udid> content_size extra-large`. Las demás
  hojas colgadas de la raíz de una pila no están auditadas.

- **Una `.alert` colgada de la RAÍZ de una `NavigationStack` no sale si hay una pantalla empujada encima, aunque una
  `.sheet` colgada del mismo sitio sí (medido el 2026-10-17, iPhone 17 Pro, iOS 27.0, lote 20).** En Ajustes, las
  presentaciones del cierre de sesión y del borrado de cuenta colgaban de `listColumn`; desde «Tu cuenta de Yala»
  (empujada) la hoja de alcance salía y la alerta que la sigue («Esto es definitivo») no, sin ningún aviso en el log:
  la cuenta no se podía eliminar. ⇒ **una presentación cuya entrada vive en una pantalla empujada cuelga del
  CONTENEDOR de la pila** (fuera del `NavigationStack`), no de su raíz. Molde: `ProfileView.signOutPresentations` /
  `deleteAccountPresentations`, aplicados en `body`. Test: `DeleteAccountDialogUITests#test_deleteAccount_continue_showsTheFinalConfirmation`
  (con la alerta devuelta a la raíz, cae en la espera del título).

- **Un `DragGesture` en el contenido de un `ScrollView` vertical le quita el arrastre al scroll, también con
  `.simultaneousGesture` (medido el 2026-10-16, iOS 27.0, lote 18).** La lista del mes del flujo de caja solo se movía
  arrastrando desde la tira de meses; sin el gesto, se movía. ⇒ **para deslizar a los lados dentro de un scroll,
  `HorizontalSwipeGesture`** (`Views/Shared/`, UIKit con `UIGestureRecognizerRepresentable`): solo arranca si la
  velocidad horizontal manda y reconoce a la vez **solo** con el pan del `UIScrollView` — con `true` a todo, el
  `Button` de la fila también disparaba y abría su hoja. `PeriodNavigationHeader` y `RecordsCalendarView` siguen con el
  patrón viejo (sin medir). Test: `CashFlowPlanUITests#test_monthDetail_scrollsWithAFingerOnTheList_andASideSwipeChangesMonth`.

- **Cancelar una tarea que crea un `onChange` ANTES de cambiar su valor no la cancela (medido 2026-09-30).** El
  `onChange` corre en el render SIGUIENTE a la escritura, cuando el `cancel()` ya pasó, y la tarea nace después.
  Mordió en la gracia de 5 s del aviso de vaciado remoto de `ContentView`: los borrados deliberados la «cancelaban»
  antes de bajar `hasPersonalData`, y solo se salvaban porque bajaban también `hasCompletedOnboarding`, que cierra el
  guard. Los dos que lo reponen —«Vaciar datos» en solo-grupos y el restore remoto con `skipOnboarding`— encendían el
  aviso. ⇒ lo que tiene que impedir la reacción viaja al `onChange` como estado que él CONSUME (la absorción de
  `RemoteWipeGraceLogic`), armado ANTES de escribir el valor y en la misma vuelta del main actor que el cambio. Y
  **una señal `@State` que se recalcula en el `onChange` de otro contador no cae cuando cambia el store**, sino en el
  siguiente bump: `wipeAllUserData` no bumpea `dataVersion`, así que quien borra re-mide
  (`settleSignalsAfterDeliberateWipe`).

- **Un `guard` que CALLA el arranque en una fase transitoria necesita quien lo retome cuando la fase pasa (card 7e60,
  2026-10-28).** `presentNextOnboardingScreen` se calla con el cierre de sesión en `.awaitingRelaunch` (para no consumir
  el destino del relanzamiento). Tras un cierre que cambia el almacén EN CALIENTE, el `ContentView` nuevo se monta y
  decide su pantalla en esa fase —`checkInitialSyncState` no espera a nada—, y la fase vuelve a `.idle` después: sin
  quien lo retomara, ni Welcome ni app ni pantalla de reabrir, y la persona lo vivió como un crash sin informe en
  Sentry. ⇒ un `guard` así apunta lo que calló y el `onChange` de la fase lo retoma
  (`onboardingRoutingDeferredForRelaunch` + `SignOutDeferredRoutingLogic`). El simulador no lo reproduce: monta con
  espejo y el cambio en caliente se salta.

- **El cambio de almacén en caliente deja vivo lo que no cuelga de la jerarquía, y cerraba Yala por dos sitios (card
  7e60, medido en el iPhone 14 el 2026-11-05: el primero tapaba al segundo).** (1) **Una hoja del árbol viejo sigue
  presentada hasta que UIKit termina de cerrarla**, y en ese rato su contenido vuelve a aparecer con el `modelContext`
  del almacén soltado: Ajustes hacía `fetchCount` en su `onAppear` y SwiftData abortaba (`swift_weakLoadStrong`,
  EXC_BREAKPOINT). ⇒ el contenido de una presentación desde la que se cierra sesión o se borra la cuenta en la nube
  lleva `.detachesFromSwappedStore()`, que deja de pintarlo en cuanto la generación del host cambia o se queda sin
  almacén (`SwappedStoreContentLogic`); hoy, la hoja de Ajustes. **La generación con la que se montó viaja por el entorno** (`\.mountedStoreGeneration`, lo pone `YalaApp.windowContent`), no en un `@State` del contenido: si iOS rehace el contenido de la hoja tras el cambio, un `@State` nuevo guardaría la generación nueva con el contexto viejo. (2) **El re-arranque vuelve a correr
  `AppBootstrapper.bootstrap` en el MISMO proceso**, y lo que el sistema solo admite una vez por proceso revienta:
  `BGTaskScheduler.register` de un identificador ya registrado lanza una excepción ObjC que nada atrapa. ⇒ un paso nuevo
  del arranque que registre algo en el sistema lleva su latch de proceso (`BackgroundTaskManager.tasksRegistered`).
  (3) **El `onDismiss` de una hoja corre aunque la vista que la presentó ya no esté montada** (2026-11-06, el tercer
  cierre: el de Ajustes del Panel viejo llamaba a `reloadAndRecalculate()` y su recarga hacía `fetch` con el almacén
  soltado). ⇒ el corte va en el ViewModel que guarda el contexto, no en cada llamada: `BoundStoreContext` lo ata a la
  generación con la que se dio y lo devuelve `nil` con otro almacén montado; quien recalcule con sus arrays (filas de
  ese almacén) mira `isDetachedFromMountedStore` antes. Hoy, `PanelViewModel` y `DetailContainerViewModel`. Un
  ViewModel nuevo que recargue desde el `onDismiss` de una hoja que pueda cerrar sesión hace lo mismo.
  Pin: `SwappedStoreContentTests`, `BoundStoreContextWiringTests`, `BackgroundTaskRegistrationOnceTests`.
  (4) **Un `fullScreenCover` presentado desde el árbol viejo se queda HUÉRFANO encima del árbol nuevo** (medido en el
  iPhone 14 el 2026-11-14, card p9q0): «Ya casi está · Vuelve a abrir Yala» se armaba al pasar el cierre a
  `.awaitingRelaunch`, justo antes del cambio; la consola decía `CloudSignOut swap COMPLETED` y la pantalla seguía puesta
  sobre el Welcome nuevo, sin nadie que la retirara (el `standDown` del árbol nuevo baja SU binding, no el del viejo).
  ⇒ **nada del árbol viejo se presenta con el cambio en vuelo** (`CloudSessionSignOut.inPlaceSwapInFlight`); lo que haga
  falta si el cambio no se consuma se arma al apagarse el testigo, en el árbol que quedó. Y **un servicio que guarda el
  contexto lo suelta en `releaseModelContextsForSwap`**, o el almacén no muere y el cambio aborta: los avisos de Grupos lo
  recibían solo con las notificaciones permitidas, así que el cierre funcionaba en un teléfono y no en otro. Pin:
  `SignOutRelaunchCoverWaitsForSwapTests`, `SwapReleasesEveryServiceContextTests` (paridad sobre todo `Yala/`).

- **Un destino del Welcome sobrevive al borrado del cierre de sesión, a propósito, así que cada cierre decide el suyo
  (card 7e60, medido el 2026-11-05).** Un «Restaurar desde iCloud» de antes del cierre que nadie consumió dejaba a la
  persona siguiente en «Un último paso: reabre Yala» en cada apertura: Restaurar se abría sin pasar por el Welcome,
  pedía reabrir para conectar iCloud y, con `hasShownWelcomeChooser` borrado, el neutro armado volvía a montar sin
  espejo. ⇒ el arm del borrado escribe el destino del cierre o retira el que hubiera (`persistDestinationOnArm`), y
  todo callback que pida reabrir para el espejo marca `hasShownWelcomeChooser`, como el del contenedor del Welcome. Pin:
  `SignOutWelcomeDestinationTests`.

- **Una decisión del arranque que lea el eje de sesión NO puede tomarse en el splash (medido el 2026-10-19).**
  `checkInitialSyncState` corre en paralelo a `AppBootstrapper.bootstrap`, y el eje (`PrivateSessionMark`) lo escribe
  el backfill del bootstrap: decidido en el splash, el aviso en frío de «iCloud no está disponible» no salía en ningún
  XCUITest con `-uitest-reset` (y en un iPhone, en el primer arranque tras actualizar). ⇒ espera con
  `waitForBootstrap()` y RE-MIDE lo que leyó el splash, al final del `.task` del arranque para no retrasar el splash
  (`requestColdStartICloudNoticeAfterBootstrap`). Y su estado va en un tipo del PROCESO, no en `@State`: con varias
  ventanas la líder se remonta (ver «Varias ventanas»).

- **Una fila que recibe un `@Model` no lo lee si ya está borrado (card f8rj, crash de TestFlight 2.2 (2), iOS 27.2).**
  La fila observa su modelo y puede volver a pintarse con él borrado: bajo una hoja que lo borró («Eliminar para
  siempre» del editor de la Bandeja), con la lista esperando a recargar por `dataVersion`, o porque una recarga devolvió
  una fila que esperaba su borrado diferido. En el iPhone 27.x leer cualquier propiedad aborta (`_assertionFailure`
  desde el getter); **en el simulador 27.0 no**, así que ningún XCUITest lo caza. ⇒ el `body` de la fila mira primero
  `isDeleted || modelContext == nil` y no pinta nada (`InboxDraftRowView`, `RecordRowView`); quien borra con la fila
  montada la poda antes (`DraftService.deleteInboxDraftPruningRow`); y una retirada optimista con borrado diferido
  esconde lo que espera en cada recarga (`InboxViewModel.beginRemoval`, `RecordPendingDeletion`). Pin:
  `DeletedModelRowGuardWiringTests`, `InboxPendingRemovalTests`. Un `.ips` de TestFlight sin dSYM no se simboliza
  recompilando el commit: sale otro UUID y las direcciones caen en código sin relación (medido).
  **Un formulario que borra SU modelo y llama a `dismiss()` tiene el mismo problema** (card 1w89, 2026-10-31): sigue
  presentado durante el cierre y su `body` se vuelve a evaluar al cerrarse la confirmación. El título de una alerta o
  de un `confirmationDialog` que nombra lo borrado se copia al abrirla; lo demás que el `body` lea pasa por un accesor
  que mire `isDeleted || modelContext == nil` (`NewTransactionView.readableTransactionToEdit`); y **su ViewModel cuenta**:
  `NewTransactionViewModel.amountCurrencyCode` leía el registro para pintar el importe, así que tras guardar el borrado
  lo suelta (`releaseDeletedRecord`). Mira también al PADRE que presenta la hoja: puede repintar con el modelo borrado
  antes de recargar. Pin: `DeletedModelFormGuardWiringTests`. **Los otros diez casos (card gxa9, 2026-10-31)** dejaron
  dos cosas medidas: (1) **`modelContext == nil` también es verdad en un modelo que nunca se insertó**, y los tests de
  ViewModel construyen así sus modelos: con la guarda dentro del `init` o de un cálculo del ViewModel cayeron 22 tests
  (`AccountFormViewModelTests`, `CategoryDetailViewModelTests`…). ⇒ la guarda «mira antes de leer» va en la VISTA, que
  siempre recibe modelos de un contexto (`AccountFormView.init`, `TagFormView.init`, `CategoryDetailView.init` con
  `readsCategory:`), y el ViewModel suelta con una marca o vaciando lo cargado (`releaseDeletedAccount`,
  `releaseDeletedCategory`, `releaseDeletedTag`); (2) **la lista que presenta el formulario filtra lo borrado en el
  array que pinta**, como `AccountsSettingsListViewModel.accounts` (presupuestos, categorías, etiquetas). Ajustes del
  grupo, cuyo `body` lee el grupo en decenas de filas, no pinta filas con él borrado (molde de
  `BudgetDetailView.isBudgetValid`). Pin: `DeletedModelMoreFormsGuardWiringTests` + `DeletedModelMoreFormsReleaseTests`.
  **El detalle del grupo tras salir de él (2026-11-01, ticket `group-detail-reads-the-group-after-leaving-it`)** dejó una
  tercera: (3) **una lógica pura que recibe propiedades del modelo YA LEÍDAS las lee antes de decidir**:
  `GroupDetailDismissDecision.shouldDismiss` recibía `isHiddenForAll` e `isArchived`, y el `onChange` que cerraba el detalle
  los leía del grupo borrado. ⇒ lo que solo vale con el modelo vivo va `@autoclosure` y detrás de `isDeleted`. El detalle
  guarda su `body` con `isGroupReadable` (título de `viewModel.groupName`) y el ViewModel suelta con `releaseDeletedGroup`.

- **En una página de pestaña, el scroll es la raíz de su `NavigationStack`: nada encima de él en un `VStack` (medido en
  vídeo el 2026-11-20, iOS 27.2, encargo de fluidez de Reportes).** Con la guía de la Comparativa en un `VStack` por encima
  del scroll, lanzar la lista hasta un borde y soltarla dejaba un bucle: la barra de pestañas (`.onScrollDown`) se
  encogía y se desplegaba sola y la lista saltaba ~88 pt cada ~1,2 s, en Flujo de caja y en Comparativa; el Panel, con
  el mismo gesto, no. Con el scroll de raíz y la guía dentro, un solo movimiento. ⇒ lo que va arriba de la lista va
  DENTRO del scroll (molde `StatsGuideSlot`); nunca en un contenedor que envuelva al scroll. El
  gesto que lo reproduce: `YalaUITests/FlujoDeCajaFluidez/FlujoFluidezMedicionUITests.test_rebote` (cinco
  `swipeUp(.fast)` y un `swipeDown(velocity: 4_000)`); con `axe swipe` no sale. Pin del cableado:
  `FlujoFluidezCableadoTests`.
  **Y una barra de chips bajo el título grande tampoco cuelga de la pantalla con `.safeAreaBar(edge: .top)` (vídeo de
  Jürgen del 23-nov-2026, iPhone, Reportes).** Su sitio es el borde de la barra de navegación, que mide 52 pt más con el
  título grande, y al moverse cambia el área segura del scroll, que es lo que decide el título: sostenido el dedo en el
  umbral, chips, título y lista saltaban de 127 a 179 pt y vuelta cada segundo (medido fotograma a fotograma). Reportes
  la monta como cabecera fija DENTRO de cada scroll (`ReportChipsHeaderStack` en `FinancialReportView.swift`: sección con
  `pinnedViews`, y debajo el mismo tramo del fondo de la pantalla sobre el del sistema, que tapa las filas sin
  dejarlas leer). **El simulador no lo reproduce**, ni con XCUITest ni con Device MCP (el toque sintético no tiembla y el
  título se pliega y se queda quieto): se prueba en el teléfono. Estadísticas, Planificación y el detalle de grupo
  siguen con `navigationChipsInset` (`safeAreaInset`, el mismo acoplamiento) sin rebote reportado; no están medidas.
  Pin: `YalaTests/ReportesReboteEncabezado/`.

- **En una página de pestaña, el buscador va en `.navigationBarDrawer(displayMode: .always)`, nunca `.automatic` (medido
  el 2026-10-30, iOS 27.0, PR #703).** Las páginas siguen montadas al cambiar de pestaña. Con `.automatic`, al volver a
  Grupos la barra reservaba el alto del cajón vacío ~0,4 s y luego lo plegaba, y el contenido saltaba ~45 pt de golpe
  (vídeo de Jürgen). Lo fija `GroupsSearchDrawerWiringTests`, que prohíbe el `.automatic` en `Yala/App/Views`. Desde el
  2026-10-30 Grupos no tiene buscador (la búsqueda es la pestaña Buscar), y el mismo test fija que no vuelva.
  **Un buscador que tenga que «asomar al tirar» en una página de pestaña va DENTRO del scroll** (decisión 14 de 2.3,
  Registros, 2026-11-11): campo propio encima de la cabecera, oculto en reposo, que enciende un
  `onScrollGeometryChange` al pasar 44 pt del borde de arriba, siempre a la vista con VoiceOver. **Registros lo tuvo y
  se quitó el 20-nov-2026** (Jürgen: la pestaña Buscar cumple esa función; su regla de importe y sin tildes pasó a
  «Todo» de Buscar). Si vuelve a hacer falta, el molde está en el git de `RecordsListSearchField.swift` antes de esa
  fecha; pin de que no vuelva a Registros: `BuscarSinBarraEnRegistrosTests`.

- **Desplazar por id a una vista de un `ForEach` usa la identidad del `ForEach`, no un `.id(...)` puesto dentro
  (medido el 2026-11-25, iOS 27.2, guía del paso 6 en Más).** Con `.id("more_section_x")` en la vista de cada sección,
  `ScrollViewProxy.scrollTo` y `ScrollPosition.scrollTo(id:)` se llamaban y el scroll no se movía; con el id que el
  `ForEach` ya da (`kind.id`) sí. Y una página de pestaña oculta tampoco se desplaza: se pide con la página a la vista
  (`\.isRootPageShown`). Molde: `MoreView.revealGuideTarget`. **`onScrollGeometryChange` no avisa al aparecer**: para
  un alto que hace falta desde el primer pintado, `onGeometryChange` sobre el scroll (`TutorialStoryPage`).
- **`ScrollViewProxy.scrollTo` hacia algo lejano de un `LazyVStack` se queda corto (medido el 2026-11-12, iOS 27.2,
  separador de mes de Registros).** Calcula con alturas estimadas de lo que aún no se pintó: «diciembre de 2025»
  aterrizaba al final de enero de 2026. ⇒ repite el `scrollTo` una o dos vueltas después (~80 ms), cuando las filas de
  alrededor ya existen (`RecordsTabView.jumpToMonth`). Pin: `RecordsMonthJump23UITests`.

- **`containerRelativeFrame(.horizontal)` en `ScrollView(.vertical)` con `.contentMargins`** → deadlock de layout, splash nunca dismissa, sin crash log. Usar `onGeometryChange`. Detalles en UI-PATTERNS.md.

- **`YalaFormatter` no auto-refresca prefs** — lee `UserDefaults` directo. Vista que lo use con `decimalPlaces` o `currencyDisplayFormat` debe inyectar `@Environment(AppPreferences.self)` y leer `let _ = appPreferences.X` en body para registrar dependencia.

- **Anidar dos hijos de un `HStack` en otro `HStack` NO es neutro cuando la fila va justa (medido 2026-09-28).** `HStack { icono; texto; Spacer(); importe }` y `HStack { HStack { icono; texto }; Spacer(); importe }` pintan igual con holgura, pero con compresión reparten el ancho distinto: en un iPhone SE la tarjeta de grupo pasó a truncar el nombre («Viaje a Cu…») para no encoger el importe, que antes cedía con su `minimumScaleFactor`. Lo cazó un diff píxel a píxel antes/después a tamaño por defecto; a simple vista en el ProMax no se veía. ⇒ **para reorganizar una fila con el tamaño de texto, `AdaptiveRowStack(leading:trailing:)`**, que a tamaño normal pinta la fila plana de siempre y solo anida al apilar. `AnyLayout` obliga a una sola jerarquía para las dos formas, y por eso aquí no sirve.

- **Una pantalla que reparte su alto con `Spacer`s y no tiene scroll no cabe en un iPhone SE (medido 2026-09-28).** Nuevo registro y las pantallas de éxito tras guardar y tras aprobar un borrador se salían por arriba y por abajo **a tamaño normal**: con el teclado abierto en el formulario, y sin él en las de éxito. A AX5, «Guardar» quedaba fuera de alcance, también en el ProMax. ⇒ **envuélvela en `GeometryReader { proxy in ScrollView { VStack { … }.frame(minHeight: proxy.size.height) }.scrollBounceBehavior(.basedOnSize) }`**: cuando cabe, los `Spacer`s reparten igual y no hay scroll (medido píxel a píxel en el ProMax); cuando no, se desplaza. Si la pantalla tiene botones de salida, esos quedan fuera del scroll (molde de `GroupExpenseSuccessView`).
  **Con un `.safeAreaInset(edge: .bottom)` por fuera y el teclado puesto, el `minHeight` del molde tapa lo de abajo
  (medido el 2026-11-01, Nuevo gasto de Grupos, iOS 27.0):** el alto que mide el `GeometryReader` deja de descontar la
  barra del inset, el contenido «cabe» y lo último queda debajo de «Guardar». ⇒ mientras haya un campo con foco, sin
  alto mínimo (`.frame(minHeight: focusedField == nil ? proxy.size.height : nil)`), o el molde de Nuevo registro
  (`SaveAreaPlacement`: en la `.safeAreaBar` pinta «Guardar» sin teclado y, con teclado, la barra fina de lo que falta y
  «Guardar», que el área segura del teclado deja encima de él; G1, revisión 2.3).
- **En el iPad, `.keyboardType(.decimalPad)` abre un teclado numérico FLOTANTE en un globo encima del contenido, además
  del acoplado (medido el 2026-11-11, iPad Air 11, iOS 27.2; en el Pro 13 no salía).** Tapaba la descripción y la
  pregunta del importe de Nuevo registro, y pasar la hoja a tamaño de página no lo quitaba. ⇒ un campo de importe usa
  `.amountKeyboard()` (`Transactions/Components/AmountKeyboard.swift`: `.numbersAndPunctuation` en iPad, que sale solo
  acoplado; el campo tiene que filtrar lo que se escribe). Hoy solo lo llevan los cuatro campos de Nuevo registro; el
  resto de `.decimalPad` de la app no está medido. En XCUITest, el flotante se ve como teclas «1» por encima del
  acoplado, y **un simulador con `HardwareKeyboardLastSeen = 1` no pinta ningún teclado**: un caso que mida teclados
  exige uno en pantalla (`KeyboardSaveBar23UITests`).
- **Los botones fijos debajo de un scroll van en `.safeAreaBar(edge: .bottom)`, no en `.safeAreaInset` (barrido final
  2.2, 2026-11-05).** Con el inset y sin fondo, el contenido que se desplaza pasa por debajo de «Guardar» y los dos textos
  se leen uno encima del otro: a AX5 en Nuevo registro y el onboarding, y en el Duo cerrado también a tamaño normal. La
  barra reserva el mismo sitio y difumina el borde del scroll bajo ella. Así van Nuevo registro (`SaveAreaPlacement`),
  Nuevo gasto de Grupos, el onboarding y `YalaStepGuide`; los otros `safeAreaInset(edge: .bottom)` de `Yala/App` no se
  han medido a AX5. **Dos efectos medidos a tamaño normal:** sin `spacing:` la barra deja otro hueco que el inset (el
  formulario de Grupos bajaba 4 pt: va con `spacing: DS.Spacing.sm`), y **iOS atenúa el texto de un botón desactivado
  dentro de la barra** (gris 164 → 129), sin que lo eviten el entorno `isEnabled` ni la opacidad de la etiqueta. Jürgen
  pidió el tono de siempre a tamaño normal: `YalaPrimaryButton(keepsDisabledToneInBar: true)` pinta ese texto encima del
  botón, al 50 % de `.plain`; con texto de accesibilidad se deja el del sistema.
- **Una fila concepto-importe a tamaños de accesibilidad baja el importe a su propia línea; nunca lo corta ni lo parte.**
  `AdaptiveRowStack`, o el mismo `if dynamicTypeSize.isAccessibilitySize` en línea cuando la fila lleva un
  `Spacer(minLength:)` distinto (el `HStack` de tamaño normal queda idéntico: `VoiceDraftReviewCard`,
  `ScheduledPaymentRowView`, `FavoriteRowView`). Dos botones en una fila van en `ViewThatFits` (fila; si no cabe, uno debajo del otro).
- **Un modificador que se pone o se quita según un estado rehace la vista que envuelve, y le borra lo que se estaba
  escribiendo (medido el 2026-11-27, iOS 27.2, PR de Grupos vacío y «Esto leí» en grande).** `if x { v.mod() } else { v }`,
  un `ViewModifier` con dos ramas o cambiar de variante de `yalaScreenBackground` cambian la ESTRUCTURA de la vista: SwiftUI
  la trata como otra, monta una nueva con su `@State` de cero y el campo pierde el foco y lo tecleado. En «Esto leí» la
  tarjeta se rehacía al subir el teclado (la hoja pasaba a «grande» y cambiaba de fondo y de deslizar), y el campo en
  edición desaparecía; lo cazó `XNativaHojaFotoUITests`. ⇒ **sobre lo editable, un modificador fijo con valor
  condicional** (`.opacity(grande ? 1 : 0)`, `.padding(grande ? x : 0)`, una capa de fondo fija que solo cambia de
  opacidad, el modificador del deslizar con UNA estructura encendida o apagada por parámetro); **si de verdad hace falta un
  `if`, va FUERA del contenedor de lo editable**, nunca entre el campo y la raíz. Moldes: `ImageSelectionView` (capa
  sólida) y `EstoLeiDeslizableModifier`. Va junto a la del contenido de una hoja que se rehace sin cerrarse (arriba, «Estado»).

- **`AmountText` encoge hasta 0,3 con texto de accesibilidad (0,7 a tamaño normal) y `YalaPrimaryButton` crece desde 50 pt
  (lote L28, 2026-12-15).** En el reparto de un gasto de grupo la cifra salía «S/….00», y «Ver en registros» sin el pie de
  las letras. No pongas un `.frame(height:)` alrededor de un botón estándar, ni un `.frame(width:)` fijo a un icono SF que
  siga el texto: a AX5 el icono pasa de la caja y pisa el rótulo (`.frame(width: isAccessibilitySize ? nil : 20)`). Y un pie
  con dos botones bajo un `GeometryReader` lleva `.fixedSize(horizontal: false, vertical: true)`: sin eso el `VStack` le
  reparte el alto y corta el segundo. Molde: `MinimalSuccessLayout`. El botón estándar no lleva margen lateral propio: con él
  «Guardar» pasaba a dos líneas y su barra tapaba el chip de fecha.
- **Una etiqueta de VoiceOver en un contenedor tapa la cifra de dentro.** `AmountText` se etiqueta solo, pero la
  `accessibilityLabel` del `Button` o de la fila la sustituye: «¿Cuánto recibes al mes?» y nada más. ⇒ la etiqueta dice qué
  es y `.accessibilityValue` lleva la cifra con su divisa. Lo fija `LoteL28VoiceOverTests` (barrido de `Yala/App`).

- **Cambiar el `foregroundStyle` de un `TextField` mientras tiene el foco no se ve hasta que lo pierde (medido el
  2026-11-01, iOS 27.0).** Un monto que pasaba de gris a rosa al escribir el primer dígito se quedó gris con «240»
  escrito. ⇒ el gris de «sin monto» va en el `prompt` (`Text(verbatim: "0.00").foregroundStyle(.tertiary)`) y el texto
  lleva su color fijo, como Nuevo registro.

- **Un `TextField` de SwiftUI que se reformatea mientras se escribe perdía teclas con la app trabada, por dos vías (medido con
  la pila el 2026-12-16, iOS 27.2, card YAL-483; corrige la nota del 29-nov, que decía que desde SwiftUI no había arreglo).**
  Escribir el texto o la selección de un `UITextField` avisa a su `inputDelegate`, y el teclado ejecuta ahí mismo las teclas
  en cola (`prepareForSelectionChange` → `waitUntilAllTasksAreFinished`). (1) **El texto:** al poner la coma, las teclas
  entraban dentro del setter y el texto viejo caía encima. Lo cierra `AmountInputHelper.reformatKeepingCaret`: vacía la cola
  con ese mismo aviso (API pública), lee el texto vivo del campo y lo escribe él (`AmountLiveField`). Lo heredan todos sus
  llamadores. (2) **La selección:** con `selection: $cursor` a secas, SwiftUI la reescribe en cada repintado, también sin
  reformateo, y descarta la tecla que entra a mitad. ⇒ **un campo de monto pasa `selection: $cursor.onlyWhenRequested` y no
  vuelve a guardar `reformatted.selection`.** Lo hacen Nuevo registro, los dos importes de transferencia y las veinte pantallas
  con monto (YAL-517 y YAL-522, 16-dic); un campo nuevo, igual, y se suma a `SeleccionDelMontoSoloPedidaTests`. Una selección
  por fila (el reparto de grupos) pasa su binding también por `.onlyWhenRequested`. Siguen sin servir: reformatear en el setter del binding y no
  recolocar el cursor cuando queda al final. Tests: `YalaTests/BugsMontoEiPad/`.

- **`.fixedSize()` en un control ensancha la columna ENTERA cuando el control no cabe (medido 2026-09-28).** La píldora del período (`PeriodSelectorLabel`) con ancho fijo mide más que un iPhone SE a AX5, y su `VStack` padre crece con ella: el Panel y Registros perdían los márgenes y todo el contenido se cortaba contra los dos bordes, no solo la píldora. ⇒ **a tamaños de accesibilidad, `.fixedSize(horizontal: false, vertical: true)`**, para que el texto pase a dos líneas. El síntoma engaña: parece un problema de cada fila, y es de una sola pieza de arriba.

- **`.dynamicTypeSize(...)` dentro del `body` NO topa una fuente `.system(size: X)` con `X` un `@ScaledMetric` (medido 2026-09-28).** El `@ScaledMetric` se resuelve con el entorno de FUERA del `body` y la fuente de tamaño fijo no mira el entorno: 33 de los 41 topes en AX1 que había en el repo no hacían nada. Si un tamaño escalado necesita techo, se topa el propio valor, no la vista.

- **El CI compila con Xcode 26.6 y su compilador tipa peor que el de 27 (medido 2026-09-29).** Cuatro `onChange` más en
  la cadena del `body` de `RecordsStandaloneView` compilaban en local (Xcode 27) y en el CI salieron con «the compiler
  is unable to type-check this expression in reasonable time». Moverlos a un `ViewModifier` propio **no bastó**: ahí,
  cinco `onChange` con cierres de varias líneas volvieron a fallar. Lo que pasa: como mucho **tres modificadores por
  `ViewModifier`** (el molde de los observadores de esa vista) y **cierres de una línea que llaman a una función**.
  Para medirlo en local, con margen: `OTHER_SWIFT_FLAGS='$(inherited) -Xfrontend
  -warn-long-expression-type-checking=20'` y buscar tu fichero en los avisos; lo nuevo debe salir por debajo de lo
  viejo que ya pasa el CI.

- **Cambiar por código la `selection` de `.presentationDetents(_:selection:)` NO movió la hoja (medido 2026-10-04,
  simulador iOS 27.0, `VoiceRecordingView`).** El binding sí cambió —el fondo que se deriva de él pasó a `.subtle`— pero
  la hoja siguió a media altura, en la misma pasada que el cambio de fase y también aplazado una vuelta del main actor
  con `withAnimation`. Causa sin aislar. ⇒ **no diseñes un flujo que dependa de agrandar la hoja por código**: que el
  contenido quepa o se desplace dentro, y el usuario la estira. Si un fondo se deriva del detent elegido, fíjalo a la
  altura real, no a la pedida. **Quitar `.medium` del juego tampoco la mueve (medido el 2026-11-12, iOS 27.2, hoja de
  la foto):** con solo `.large` ofrecido se quedó a media altura. **Lo que sí la mueve es la hoja de UIKit**:
  `UISheetPresentationController.animateChanges { selectedDetentIdentifier = .large }`, una vuelta del main actor
  después del cambio, llegando a ella como `SheetDismissAttemptModifier` (molde: `growsSheetToLarge(when:)` en
  `ImageEntrySheetHeight.swift`, decisión 80 de 2.3; pin `VozFotoAvisos23UITests`). Úsalo solo cuando una decisión pida
  que la hoja crezca; deja la selección de SwiftUI de acuerdo con la de UIKit. **Un desplazamiento del scroll pedido
  mientras la hoja crece se pierde (medido el 2026-11-24, iOS 27.2, hoja de «Categoría ▾» de Registros):** `scrollTo`
  corría y la lista no se movía, con `ScrollViewReader` y con `ScrollPosition`; con la hoja ya grande, el mismo gesto sí
  bajaba. Un plazo fijo (0,35 s, 0,6 s) unas veces llegaba tarde y otras no. ⇒ se pide cuando el alto del scroll deja de
  cambiar (`onGeometryChange` + el último de varios pedidos, molde `RecordsQuickCategorySheet.scheduleReveal`). Y anclado
  por id con `.bottom`, el último bloque queda bajo una `.safeAreaBar`: para el final, `scrollTo(edge: .bottom)`.
  **Y «hasta el final» deja una fila cortada bajo la barra de arriba según el alto del iPhone (29-nov-2026):** para parar
  en un sitio exacto, `ScrollPosition.scrollTo(y:)` con dos medidas hechas en el iPhone SE (iOS 27.2):
  `ScrollGeometry.containerSize` **ya viene sin las barras** (519 pt de un marco de 647, con 70 y 58 de barras: restarle
  `contentInsets` otra vez sobra), y `scrollTo(y:)` **cuenta desde debajo de la barra de arriba** (pedido 162, el borde
  visible quedó en 162; el `contentOffset` de la geometría dice 92). Para bajar más allá del final hace falta aire
  debajo, y la hoja topa sin avisar si falta. Molde: `RecordsQuickCategorySheet.revealAligned` +
  `RecordsQuickCategoryDetentLogic.revealTop`. Un `onScrollGeometryChange` que guarde el desplazamiento repinta en cada
  fotograma: guarda solo lo que no cambia al desplazarse.

- **`.presentationBackground(<material>)` como ESTILO impide presentar la hoja cuando la pide otra hoja que ya está
  sobre una hoja (medido el 2026-10-27, iOS 27.0).** En «Detalles» de un registro de Yala IA (hoja sobre la hoja del
  chat), Categoría, Cuenta y Etiquetas —los tres selectores con `SelectorSheetSizing.mediumFirst`— no abrían: SwiftUI
  construía el selector y UIKit no lo mostraba. Fecha, sin ese modificador, sí. Sin error ni aviso en el log. Desde
  Nuevo registro (un nivel menos) abrían bien, y por eso #602 lo metió sin que nadie lo viera. Como VISTA
  (`.presentationBackground { Rectangle().fill(.thickMaterial) }`) sí presentaba. **Desde el 2026-10-31 los selectores
  no pintan fondo de presentación** (regla «Ninguna hoja con fondo gris», en «Backgrounds de vista»), y presentan en los
  tres niveles igual que Fecha. Lo fijan los cuatro casos `test_draftDetails_*` de `ChatMessagingLayoutUITests`.

- **Forms con `TextField`/`TextEditor`/`SecureField`** (sin `Form`): obligatorio `dismissKeyboardOnTap()` desde el primer commit. Detalles en SWIFT-STYLE.md. **En una `List` (`YalaSettingsList`), no**: su `onTapGesture` se come los toques de las filas y los botones dejan de responder (medido el 2026-11-14 en «Vincular un navegador»: «Continuar» y «Confirmar» muertos; ya lo decía `GroupSettingsView`). Ahí, `.scrollDismissesKeyboard(.interactively)` y el Intro del campo.

- **Swift Charts `.annotation { }` NO propaga environment objects `@Observable`** → el contenido de una annotation de un mark (`BarMark`/`LineMark`/etc.) se hostea fuera del árbol de la vista; una sub-View que lea `@Environment(AppPreferences.self)` (ej. `AmountText`) NO lo resuelve y dispara `SIGTRAP` (`_assertionFailure` en `EnvironmentValues.subscript.getter`) al renderizar — sin crash log claro. Dentro de annotations usar `Text(...)` con el valor YA resuelto del callsite (`appPreferences.currency(...)` desde `self`) o un formatter estático (`YalaFormatter`), NUNCA una sub-View con `@Environment`. **`.chartOverlay { }` SÍ propaga** (ahí `AmountText` funciona, ej. `CashFlowWidget`). Causa del crash del chip Estadísticas en grupos (`8bb5ace8`).

- **Presentaciones (sheet/fullScreenCover) — 4 reglas del bug "toolbar muerta" (TestFlight 2.0.5):** (1) NUNCA un binding de presentación con setter no-op (`set: { _ in }`) ni sin `onDismiss:` de respaldo — si UIKit tumba la cadena presentada (p.ej. dismiss del sheet debajo de un cover), el estado queda pegado → cover fantasma irrecuperable; el reset del flag JAMÁS puede depender solo de un `Task { sleep; ... }` interno de la vista presentada. (2) **`opacity(0)` NO desactiva hit-testing**: un backdrop full-screen invisible con `.onTapGesture` se traga todos los taps de la app — siempre `allowsHitTesting(isVisible)`. (3) Toda presentación nueva que cuelgue del anchor de ContentView DEBE entrar a `ShellReadinessState`/`blocker()` (matriz de readiness), y los sheets de MainTabView/PanelShell están gateados por `RouterConsumerGateLogic` (peek-first: un intent que presenta se RETIENE en cola mientras un nodo superior tape — nunca se consume tapado). Corolario one-shots: flags tipo `markXShown` se queman en el `onAppear` del sheet real, nunca en el drain ni en el productor. **Corolario del MOMENTO (2026-07-28): «anchor libre» no basta — un cover montado mientras `AppBootstrapper.bootstrap` sigue corriendo se queda PEGADO** (el usuario lo descarta, UIKit no completa el desmontaje y la app ignora todos los taps; medido en iOS 27.0: ~1 de cada 3 arranques, 10 taps perdidos en ~40 s). Lo cubre el blocker `bootstrapPending` (`SessionState.isBootstrapSettled`, liberado por un `defer` de `bootstrap()`), hermano de `splash` y NO redundante con él: el splash se va por su propio reloj y no espera al bootstrap. **Gatear la MATRIZ, nunca un intent suelto**: retener la cola entera preserva el orden por prioridad (aviso de bandeja → paywall); adelantar uno solo invierte la pareja y monta el segundo encima del primero. Y al abrir un gate que estaba reteniendo, un solo drain por tick — `markReady` bumpea revision y el `.onChange(revision)` ya drena; un drain explícito además presentaría dos covers a la vez. (4) **NUNCA dos anchors presentando ante el mismo observable** (bug device sign-out 2026-07-14): UIKit no presenta dos veces y la reconciliación puede tumbar AMBAS cadenas dejando los flags en `true` sin que NINGÚN `onDismiss` corra (jamás se presentaron) → red muerta e irrecuperable; "SwiftUI materializa la presentación pendiente al despejarse el anchor" es FALSO. Un solo DUEÑO de la presentación (los demás anchors ceden — p.ej. cierran su sheet) + verificación de presentación EFECTIVA: solo el `onAppear` del contenido real prueba que UIKit presentó — si no llegó, re-intentar con toggle false→true tras un runloop turn (molde `SignOutRelaunchNetModifier` + `RelaunchNetLogic`); para blockers de la matriz, la CONDICIÓN VIVA del dominio es el input, el `@State` del cover es solo la red visual.

- **El `onDismiss` de un cover lee los `@Binding` que tenía AL PRESENTARSE (medido el 2026-11-14 en el iPhone 14, card
  c8i9).** El respaldo de `WelcomeFlowModifier.welcomeCoverDidDismiss` miraba `hasCompletedOnboarding` (un `@Binding` a un
  `@AppStorage`) y la traza dio `false` con `true` en disco: `onAdoptStarted` lo marca con el cover abierto, y en la primera
  entrada tras instalar «Empezar» volvía a la bienvenida. El cierre de `onFinishedToApp`, un instante antes, leía `true`.
  ⇒ **lo que un `onDismiss` decide con un valor que puede cambiar con la presentación abierta lo lee vivo** (de disco, o de
  un closure que lea la fuente), no del binding. Pin: `EmpezarEntersTheAppTests`.

- **Un flag de presentación que además es BLOCKER de la matriz de readiness convierte «la presentación no montó» en un brick de toda la sesión (2026-09-10).** Los dos hechos son buenos por separado —un aviso destructivo tiene que bloquear al router, y el router tiene que retenerse— pero juntos crean un modo de fallo nuevo: si UIKit descarta esa presentación (el caso clásico: **dos `.alert` encadenados desde el mismo anchor**, donde el segundo se enciende mientras el primero se desmonta), el flag se queda en `true`, `blocker()` lo devuelve para siempre, y **el router no vuelve a drenar nada** — ni avisos de bandeja, ni paywall, ni invitaciones de grupo. Sin `onDismiss` no hay rescate, y `.alert` no tiene `onDismiss`. Solo se sale matando la app. ⇒ **una cadena de dos gestos (confirmar → «¿seguro?») no se hace con dos presentaciones del mismo anchor**: o dos CONTENEDORES distintos con el `onDismiss` del primero encadenando al segundo (molde de `UserDataResetView`: sheet → alert), o —mejor— **una sola presentación con FASES dentro**, que es lo que hacen `WelcomePrivateICloudGateView` y `LateICloudMirrorNoticeView`. Las fases dan además sitio para el progreso y el error, que un alert no tiene: sin ellas, entre «sí, borra» y el final pasaban decenas de segundos con la app mostrando nada, y si fallaba, tampoco.

- **Y cuando el aviso que brickea es un `.alert`, la salida medida (2026-09-14) es: condición viva como blocker + sonda a UIKit + desarme.** Un `.alert` no tiene `onDismiss` **ni contenido propio cuyo `onAppear` pruebe que apareció**, así que el molde de verificación efectiva de los covers (`SignOutRelaunchNetModifier`) no se le puede aplicar tal cual: la única señal disponible es la de UIKit —¿hay algo en la cadena `presentedViewController`?— y eso es lo que encapsula `ModalPresentationProbe`. Las tres piezas, y ninguna sobra: (1) el blocker de la matriz es la CONDICIÓN VIVA (`remoteWipeNoticePending`), nunca el `@State` del alert, porque la red toggla ese flag para re-presentar y una matriz colgada de él se abriría **en cada reintento** —50 ms bastan para que el router drene y monte otra cosa debajo—; (2) la red **no termina al confirmar la presentación**: sigue vigilando hasta que el aviso se conteste, porque el brick tiene dos formas y la de «montó y se cayó después» no la cubre un verificador de montaje; (3) **al agotar el cap, se SUELTA la condición viva** — aquí, a diferencia del cover terminal, quedarse retenido cuesta la sesión entera, así que se pierde el aviso y no la app, con canario (`remoteWipeNoticeNotPresented`) para enterarse. **El brick y su cura están medidos con mutantes en simulador**: con la presentación forzada a no montar y un paywall en cola, sin la red el log se queda en `blocked by: remoteWipeAlert` y el paywall no presenta **nunca** (25 s); con ella se suelta a los ~10 s y el paywall entra. **Y el aviso que deja la sonda:** forzada a `false` con el alert REALMENTE en pantalla, los toggles lo dejan **dibujado** aunque el estado se apague entero — UIKit no completa el desmontaje. No brickea (la matriz queda libre), pero por eso la sonda necesita una red viva en el simulador: `RemoteWipeNoticeRoutingUITests` se pone rojo el día que un runtime deje de reconocer la presentación de un `.alert`.

- **Y la otra mitad de la matriz: meter un flag en `ShellReadinessState` protege a los DEMÁS de presentar debajo, no protege a ESA presentación de montarse en mal momento.** Un `@State` encendido desde un `Task` async —una sonda de red que contesta cuando quiere— llega cuando el anchor puede estar presentando el cover de idioma o el sheet del trial, y encender un alert ahí **desmonta el cover** (traza medida en `ShellDataAlertsModifier`). La mitad que falta es entrar por `RouterEntryGate.shared.submit(...)`, que es quien retiene la cola hasta que el anchor esté libre. Regla práctica: **si el productor de una presentación es asíncrono, va por el router**; el `@State` directo solo vale cuando quien lo enciende es un tap.

- **Liberar la matriz dentro de un `onChange` puede perder el drenaje: el `markReady` va una vuelta del main actor después (medido el 2026-10-08).** `markReady` sube la `revision` del router, y hecho dentro de la acción de un `onChange` —la actualización de la vista— el `.onChange(of: AppRouter.shared.revision)` del MISMO cuerpo a veces no ve el bump: instrumentado, la matriz queda libre, el router bumpea y no llega ni el `onChange` ni el drenaje. Lo retenido (oferta, aviso de bandeja, invitación) se quedaba hasta relanzar la app: 1 de 7-16 arranques al soltar la hoja del cambio de Apple ID o el aviso de vaciado. ⇒ **`ContentView.updateContentViewReadiness` bloquea en el acto y libera con `Task { @MainActor in applyContentViewReadiness() }`**, que re-mide la matriz antes de liberar. **Aplazar solo la liberación, nunca el bloqueo**: un `markUnready` tarde deja una vuelta en la que el `onChange(revision)` drena con el shell ya tapado. Un consumidor nuevo que libere desde un `onChange` y dependa del `onChange(of: revision)` para drenar hereda el bug; los que drenan explícitamente tras `markReady` (`PanelShell`, `routerConsumer`) no. Pin: `ContentViewReadinessReleaseWiringTests`.

- **Y al revés: lo que el manejador de un drenaje ENCIENDE tiene que bloquear en esa misma vuelta, no en la del observador (medido el 2026-10-13, CI en iOS 26.5).** `drainNext` sube la `revision`; si el bloqueo que el manejador acaba de encender solo llega a la matriz por un `onChange` de `ReadinessGateObservers`, en 26.5 el `onChange(of: revision)` corre ANTES y drena el siguiente con el consumidor aún listo: la oferta salía encima del aviso de vaciado o del de bandeja en 8 de ~60 arranques, y una de las dos presentaciones se perdía. ⇒ **`drainContentViewIntents` termina con `defer { updateContentViewReadiness() }`**; un consumidor nuevo cuyo manejador encienda un bloqueo publicado por otro hace lo mismo. En iOS 27.0 el orden era el otro y no se reproducía ni con la máquina cargada: un rojo de cola que solo sale en el CI se mide ALLÍ, con `NSLog` y la consola de la app que trae el `.xcresult` (`xcresulttool export diagnostics`). Ticket: `drained-notice-lets-the-next-intent-drain-before-the-matrix-blocks`.

- **El orden ENTRE consumidores lo da la cola, no quién drena antes (2026-10-30, ticket
  `notices-come-out-one-after-another-by-priority`).** La matriz y el candado evitan que dos avisos salgan a la vez, pero no
  eligen cuál sale primero: con uno de `.contentView` y otro de `.mainTab` en cola, ganaba el consumidor cuyo `onChange`
  corriera antes, y Novedades (`low`) podía salir antes que «Tu prueba terminó» (`high`). ⇒ **los dos drenajes del shell
  preguntan `AppRouter.shellNoticeAhead(of:in:)`** antes de presentar, y la regla de quién cede es `NoticeOrderLogic`
  (una hoja de MainTab cede ante lo de `.contentView` que vaya delante; un diferible de `.contentView`, ante una hoja de
  MainTab; los críticos no ceden). Solo se cede ante un consumidor LISTO en esa ventana: ceder ante uno sin montar
  colgaría el aviso. **Un consumidor nuevo que presente avisos propios entra en esa regla** (y en sus tests,
  `NoticeOrderTests`), o vuelve a decidir el orden quien mire antes. Y **el `id` de un aviso que el productor recalcula
  sobre lo que aún no se vio es FIJO**: la clave por cifras del de la Bandeja dejaba «2 nuevos» y «3 nuevos» en cola, y
  salían los dos seguidos.

- **El botón destacado de un `.alert` (`.keyboardShortcut(.defaultAction)`) toma el RELLENO del `AccentColor` del catálogo y el TEXTO del tinte de SwiftUI de quien presenta la alerta; si los dos coinciden, el texto sale NEGRO (medido en píxeles el 2026-10-17, iOS 27.0, claro y oscuro).** No elige por contraste: sobre `#3D36B3` también salía negro. Ignora `.tint` y `foregroundStyle` en el propio botón (y `role: .confirm` no cambia nada), y el mismo tinte colorea el texto de los demás botones de la alerta. ⇒ para cambiar ese texto, presenta la alerta desde un ancla con su propio tinte (`content.background { Color.clear.alert(…).tint(…) }`, sin teñir la pantalla de debajo) y recuerda que ese tinte pinta también «Cancelar». Molde: `AIConsentAlertModifier` + `Color.alertActionTint` (blanco en oscuro; en claro, el relleno, así que sale negro: blanco dejaría los otros botones ilegibles sobre el cristal claro). El catálogo y el token están atados por `AlertActionIndigoParityTests`. Ticket: pulido del 2026-10-17 («Activar» con texto oscuro).

- **El molde del ancla propia (`content.background { Color.clear.alert(…).tint(…) }`) NO vale para los avisos de
  `ShellDataAlertsModifier` (medido el 2026-10-22, iOS 27.0, lote decidido 2.2 · 15).** Para que «Seguir esperando» de
  «Datos no disponibles» saliera relleno y legible se colgó el aviso de un ancla propia con `alertActionTint`, en
  `.background`, en `.overlay` y como hermano 1×1 en un `ZStack`: con las tres el aviso **dejó de presentarse** y
  `RemoteWipeNoticeRoutingUITests` cayó 4 de 5 (también el de «sin iCloud», que no se había tocado); con el ancla de
  siempre, 5 de 5 verde. Solo con `.keyboardShortcut(.defaultAction)` el relleno sale, pero con el texto del mismo índigo
  que el fondo. ⇒ en esos avisos el relleno legible no cabe en un `.alert`; si hace falta, es otra presentación.
  **Y esa otra presentación tampoco cabe DENTRO de `ShellDataAlertsModifier` (medido el 2026-10-23, L20-15).** Con
  «Datos no disponibles» pasado a `.sheet` en ese mismo modificador, ni la hoja ni el aviso de «iCloud no disponible»
  (que no se había tocado) llegaron a presentarse: `RemoteWipeNoticeRoutingUITests` 1 de 5, y 5 de 5 con el código de
  antes como control. Con la hoja en su PROPIO modificador colgado de la cadena de `ContentView`
  (`RemoteWipeNoticeSheetModifier`, junto a `AppleIDCloseNoticeModifier`), 5 de 5. Causa sin aislar. ⇒ una
  presentación nueva del ancla de `ContentView` va en su propio modificador, y se mide con su XCUITest antes de darla
  por buena: el síntoma es «no sale», sin nada en el log.

- **Un `.alert` con tres botones no admite cualquier orden (medido el 2026-10-19, iOS 27.0, lote decidido 2.2 · 04).** El
  botón con `role: .cancel` va SIEMPRE al final, lo declares donde lo declares; y si ninguno lleva `.cancel`, SwiftUI añade
  un «Cancelar» propio al final, que cierra la alerta sin ejecutar nada. Con «Exportar · Esperar · Cerrar sesión
  igualmente» (L20-7) solo caben dos formas: «Esperar» como `.cancel` (y queda último) o los tres sin rol y un «Cancelar»
  de más. Antes de prometer un orden en una alerta, mídelo; si el orden es la decisión, puede que no sea una alerta.

- **En un `.alert`, el botón con `role: .cancel` va SIEMPRE al final, y sin ninguno SwiftUI añade un «Cancelar» propio
  (medido el 2026-10-19, iPhone 17 Pro, iOS 27.0, aviso «Datos no disponibles»).** Para poner «Seguir esperando» primero
  se le quitó el rol: salió arriba, pero el aviso pasó a tener tres botones —«Seguir esperando», «Empezar de cero» y un
  «Cancelar» que repite al primero—, y los `accessibilityIdentifier` de esos botones no llegaron al árbol (`""`).
  `.keyboardShortcut(.defaultAction)` en el de cancelar lo rellena pero no lo sube, y con el tinte de la app su texto
  sale ilegible (la regla del botón destacado, arriba). ⇒ **el orden de una alerta no se elige**: si la salida segura
  tiene que ir primero, hace falta otra presentación (una hoja con fases, molde `AppleIDCloseNoticeView`).

- **El `actions` builder de un `.alert` NO admite un label dependiente del `@State`, y lo que rompe no es la alerta: es la app.** Medido el 2026-09-06. Al dar título y botón dinámicos a la alerta de invitación de `ContentView` —para que el mismo anchor sirviera a dos avisos distintos— **dejó de completarse el guardado de una transacción**: `TransactionSuccessView` no llegaba a montarse y `dismissTransactionSuccess()` agotaba sus 10 s. El síntoma cae a pantallas que no tienen ninguna relación con la alerta, así que **el diagnóstico por lectura no llega**: hay que bisecar. Aislado con control en las DOS direcciones — `Button(String(localized: "common.ok"))` pasa (×2) · `Button(activeInviteError?.cta ?? …)` falla (×4) — y con el contraste que delimita el alcance: **el TÍTULO dinámico pasa sin problema**, así que la frontera está en el ViewBuilder de `actions`, no en la alerta entera. ⇒ **el texto de los botones de un `.alert` va literal**; si dos avisos comparten anchor, lo que puede variar es el título y el mensaje. Y el corolario de método, que es el caro: un cambio de presentación aparentemente inerte —la alerta estaba OCULTA— puede romper un flujo cualquiera de la app, así que **no basta con correr los XCUITest del área tocada**. Este rojo salió en `QuickActionsFavoritesUITests`, un área que ningún cruce de `codeGlobs` habría señalado como afectada por un cambio en invitaciones de grupo.

## Animar dentro de una pestaña (medido el 2026-10-27, iOS 27.0, card `estadisticas-chips-animacion-6l5n`)

- **`ContentView` anula la animación de toda transacción que cruza el `TabView`** (`.transaction { $0.animation = nil }`,
  desde el 2026-01-15). Dentro de una pestaña, un `withAnimation` o un `withTransaction` animado **no animan nada**: la
  píldora del período de Estadísticas saltaba de ancho en un fotograma con los dos, y animó en cuanto se quitó ese
  apagado (prueba hecha y revertida: no se toca, es de toda la app). Lo que sí funciona es una animación **implícita**
  dentro de la vista, `.animation(_:value:)`, que actúa por debajo del apagado. Las transiciones con su propia
  `.animation` (`AnyTransition.opacity.animation(…)`) también pasan. La barra de chips de Estadísticas, que va en un
  `safeAreaInset`, sí animó con `withTransaction`: la diferencia con el contenido del scroll no está aislada. ⇒ **en una
  pestaña, anima con `.animation(_:value:)` y compruébalo en vídeo**, no con «compila».
- **El apagado se queda y se anima caso por caso (decisión 1yhi, opción B, 2026-10-30).** La animación va en el
  CONTENEDOR común de lo que aparece y de lo que se mueve por ello, no en la vista que se va: con el `.animation` en el
  aviso, el aviso se funde pero lo de debajo sube de golpe. Los sitios animados así (avisos del Panel y de Grupos,
  flotantes de Panel, Grupos, Presupuestos y Pagos, plegado y cápsulas del flujo de caja) los fija
  `TabImplicitAnimationsWiringTests`, junto con el apagado de `ContentView`; uno nuevo se añade a su lista.
  **El apagado no llega a las hojas**: dentro de una hoja presentada desde una pestaña, `withAnimation` sí anima
  (medido en vídeo el 2026-10-30: «Más opciones» de Exportar se abre en ~10 fotogramas). Los «Más opciones» de los
  formularios, que van en hoja, no necesitan nada.
- **`disablesAnimations` no lo deshace una transacción anidada.** El botón de `NavigationChipButton` llama a su acción con
  `disablesAnimations = true` (contra un parpadeo del título grande), y un `withTransaction(Transaction(animation:))`
  dentro no animaba. Por eso existe `animatesSwitch`.
- **El label de un `Menu` no se anima**: su tamaño llega en una pasada aparte, sin animación, y arrastra a lo de al lado.
  Si lo que enseña tiene que animarse, se pinta fuera y el `Menu` va encima, transparente (`TrendsPeriodMenu` con
  `titleMotion`).
- **`GlassEffectContainer` alrededor de chips que cambian de ancho rompe la animación**: la cápsula nueva no crecía hasta
  el final y la pulsación fundía chips vecinos. Fuera del contenedor, anima.
- **Un cambio que recalcula la pantalla se come la animación que va a la vez**: las animaciones avanzan en el hilo
  principal, y montar una pestaña de Estadísticas lo bloquea 0,12–0,27 s en el iPhone (vídeo de Jürgen, 60 fps). Lo caro
  se hace con la pantalla quieta y lo pequeño se anima después (`StatisticsPeriodControl.choose`).
  **Toda fila de chips cuyo chip elegido cambia de ancho (solo el elegido enseña el nombre) monta sus páginas con
  `StagedTabPages`** (Estadísticas y el detalle de grupo, card pjum, 2026-10-31). La página nueva se monta invisible
  debajo de la que se ve y, cuando ya apareció, la página cambia y la fila se anima en el mismo fotograma. Sustituye a
  `switchTab` (card yc6k), que animaba el chip primero y montaba la página al terminar: Jürgen lo vio en el iPhone como
  «primero cambia el chip y un segundo después la página cambia de golpe». Lo que la pestaña cambie desde fuera de la fila
  (el saldo, «Ver los saldos») pasa por el mismo `StagedTabSelection.select`. Planificación y Reportes enseñan el nombre
  en todos y no lo necesitan. **La página no se funde**: el título grande vive dentro del scroll de la página (iOS 26), y
  un fundido de la página funde también el título; con la vieja aún montada, la nueva no lo recibe y «Viaje a Cusco»
  desaparecía ~0,3 s (medido en vídeo). Por eso `StagedTabPages` desmonta la vieja en el mismo instante en que enseña la
  nueva. Pin: `StagedTabSelectionTests`, `FluidezWiringTests`.
- **Un `Text` que cambia de valor con animación se funde con el anterior**: los dos quedan uno encima del otro («Este mes»
  sobre «Mes pasado»). Un valor, una vista (`.id(valor)`) con salida `.identity`. Una salida con sentido no sirve: SwiftUI
  la saca con la transición de su último fotograma, que es la del cambio anterior.
- **Cómo se mide**: `simctl io recordVideo` escribe un fotograma solo cuando la pantalla cambia, así que los tiempos de
  fotograma (`ffprobe -show_entries frame=pts_time`) dicen dónde hay bloqueo (hueco sin fotogramas) y una hoja de
  contactos con `select='between(t,…)'` + `-fps_mode passthrough` enseña si hay interpolación o salto.

## Fluidez: el sistema común (card pjum, 2026-10-31)

La tabla vista por vista y lo que queda en cards: `docs/fluidez/AUDITORIA-FLUIDEZ-2-2.md`.

- **Curvas con nombre en `DS.Animation`**, una por intención: `.selection` (chip, segmento, píldora, pestaña interna),
  `.appear` (aviso, sección plegable, flotante, lo que entra o sale) y `.number` (una cifra que cambia). Una animación
  nueva usa una de las tres; si ninguna sirve, se añade aquí, no se escribe un `.spring(...)` suelto.
- **Siempre por `dsAnimation(_:value:reduceMotion:)` o `reduceMotion ? nil : …`.** Con Reducir movimiento no hay
  animación. Dentro de una pestaña, implícita; en una hoja vale `dsWithAnimation(reduceMotion, …)`. Nunca
  `dsWithAnimation(false)` fijo (ignora el ajuste: lo tenía el editor de pagos).
- **Hápticos, `DS.Haptic`, uno por gesto**: selección → `selection()`; éxito (guardar, aprobar, confirmar) →
  `success()`; aviso (validación que no deja seguir, error al guardar) → `error()`; borrado (al confirmarlo) →
  `warning()`. Si el ViewModel ya vibra al confirmar, la vista no repite: confirmar una liquidación y marcar una fila de
  Registros vibraban dos veces. El éxito va donde el guardado ya ha salido bien, no en el botón: el botón vibra
  aunque falle. `.sensoryFeedback(_:trigger:)` vale para lo declarativo (la marca de una fila), sin sumarle un
  `DS.Haptic` en el mismo toque. Ningún `UIImpactFeedbackGenerator`/`UINotificationFeedbackGenerator` suelto fuera de `DS.Haptic` (card C4, 2026-11-02: lo fija `FluidezHapticosWiringTests`, igual que «toda lista con `.onMove` vibra al soltar»). Borrar con pregunta vibra en el botón que CONFIRMA, no en el que abre la pregunta. En una hoja de selección, vibra la opción elegida, no el chip que abre la hoja.
- **Una cifra que cambia a la vista: `AmountText(…, animatesValue: true)`**: `numericText` con su animación implícita.
  Un `.contentTransition(.numericText())` sin `.animation(_:value:)` detrás no hace nada dentro de una pestaña, y así
  estaban los heros de Categorías, Tendencias y Pagos. **Solo rueda lo que cambia con la cifra ya en pantalla** (600 ms
  tras aparecer): el primer cálculo de una página recién montada sale quieto, porque si no Distribución rodaba de 0
  hasta su saldo cada vez que se abría (`CategoriesTabView.balanceKPI`).
- **Un selector de cápsula desliza la cápsula** (`matchedGeometryEffect`, molde `GenericSegmentedPill` y
  `TransactionTypeSelectorView`), y su animación va en el propio selector, no en lo que cambia debajo.
  **Si sus etiquetas pueden no caber en su parte (texto grande), se apila con `TypeSelectorLayout`** (decisión 64 de 2.3,
  2026-11-12): mismos hijos en fila o en pila, así que la cápsula sigue deslizándose; cada etiqueta reserva el ancho de
  su negrita para que elegir un tipo no cambie la forma. Se eligió frente a `ViewThatFits` porque este construye las dos
  formas para medir, y la cápsula tendría dos fuentes (inferido, sin medir).
- **Un fundido de pantalla entera puede duplicar el árbol de accesibilidad mientras dura**: dos copias de cada botón, y
  un XCUITest que toque en ese instante cae con «varios elementos». **Lo que se va al terminar una carga** (esqueleto,
  `ProgressView`, «Analizando…») sale con `.transition(.loadingPlaceholder)` (`ContentTransitions.swift`, card C1,
  2026-11-01): se funde y, desde el primer fotograma de su salida, ni se lee ni se toca. `yalaSkeleton` funde así el
  esqueleto ENCIMA de los datos (`zIndex(1)`), que entran debajo ya opacos (`.identity`). Medido ese día: con el
  esqueleto redactado ningún mutante llegó a duplicar el árbol (inferido: la copia `.redacted(.placeholder)` no se
  expone), así que la salida oculta es el cinturón y `SkeletonFadeAccessibilityUITests` fija el criterio, no la pieza.
  **Si lo que llega lleva el título grande en su scroll** (la lista de Grupos), entra con `.identity`: fundirla funde
  el título con ella.
- **Filas que entran o se van: `.animatesRowEdits(ids:)`** en el contenedor de las filas, con los ids en el orden en
  que se pintan. Solo anima una edición de 1-3 filas con el resto en su orden (`RowListEditLogic`); un filtro o un
  período que cambian la lista entera siguen en seco. La animación cubre el contenedor: lo de dentro que cambie en la
  misma transacción y no deba fundirse (la frase con la cifra del grupo) lleva `.transaction { $0.animation = nil }`.
  **Y el relevo con el vacío va en el contenedor de las DOS ramas, no en la de filas** (card 1jvv, 2026-11-03): ahí
  dentro, borrar la última fila desmontaba la lista antes de que nadie animara y el vacío entraba en seco.
  `.animatesEmptyStateSwap(ids:settled:)` en un `ZStack` (`.top` dentro de un scroll; centrado si el vacío ocupa la
  página) con `.transition(.stateSwap)` en cada rama; la rama que lleva el título grande en su scroll, `.identity`. La
  primera carga no cuenta (`settled`), o con 1-3 filas el vacío se fundía cada vez que se abría la pantalla. Pin:
  `ContentTransitionsWiringTests.eachListWithAnEmptyState_swapsFromTheCommonContainer`.
- **Lo que se va dentro de un contenedor animado no puede fundirse si lo de FUERA se mueve por ello (medido en vídeo el
  2026-11-02, card C2).** El chip «solo gastos» del hero se fundía al irse y la fila de acciones, que vive fuera del
  hero, subía de golpe y quedaba encima de él. ⇒ entra fundido y sale en el acto
  (`.asymmetric(insertion: .opacity, removal: .identity)`), o la animación sube al contenedor común. Un `Text` que
  cambia dentro de algo que se anima por otra cosa (el título del mes mientras entra el mes nuevo) lleva
  `.transaction { $0.animation = nil }`: fundido, los dos títulos se solapan.
- **Una `.transaction { $0.animation = nil }` en la raíz de una hoja no llega a lo que su `NavigationStack` empuja**
  (medido el 2026-11-02, Ajustes desde Más, card C5): Presupuestos animaba igual con ella que sin ella. Solo apagaba la
  lista raíz.
- **Una pieza que cambia de estado en su sitio** (el borrador del chat: pendiente → guardado o descartado, card C8):
  `.transition(.stateSwap)` en la pieza y la animación implícita en el contenedor común (el hilo), con el estado como
  valor. Como `loadingPlaceholder`, el estado que se va deja de leerse y de tocarse desde su primer fotograma: sin eso
  hay dos «Guardar» en el árbol mientras dura el fundido.
- **El háptico de «Deshacer» va en quien deshace, no en el botón del aviso**: el aviso también lleva «Ver» y «Editar»,
  que no deshacen nada, y un deshacer puede no tener nada que deshacer (`returnToPending` que lanza, `unskipOccurrence`
  que no guarda). `success()` tras deshacer de verdad.

- **`onScrollVisibilityChange` avisa de cosas que no son el scroll, y un aviso animado mueve la página entera (medido en
  vídeo el 2026-11-02, iOS 27.2, cards hsqm y 2m2r).** Con la página de pestaña oculta dice «no visible». Y al montarse
  la página, su primer aviso es «no visible» con el elemento en pantalla, antes de que el scroll tenga su sitio: si ese
  aviso cambia un estado con animación, la transacción anima también el reajuste del scroll, y Grupos y Planificación
  pintaban su contenido 44 pt abajo en la primera entrada y lo subían en ~0,2 s (con el «+» asomando). Se aisló con
  variantes por argumento de lanzamiento: sin avisos, sin barra vertical, sin toolbar, sin márgenes ni `.large`, seguían
  los 44 pt; sin el modificador, 0. ⇒ **quien reaccione a la visibilidad ignora la página oculta (`\.isRootPageShown`, lo
  pone `MainTabView` con la página que SE VE, `RootTabLayoutLogic.displayedTab`: en la shell de solo grupos la selección
  se queda en Panel) y no se cree el primer «no visible» hasta que pasa un rato sin desmentirse**
  (`TopPrimaryActionRevealLogic.floatingAfterVisibilityChange` + `awaitsConfirmation`). Y si lo que hay que apagar es la
  animación de una carga, apaga esa `.animation(_:value:)`: una transacción con `disablesAnimations` viaja a los
  `onChange` que la carga dispara (hojas, empujes). Pin: `TopPrimaryActionRevealLogicTests`.

## iOS 26 Liquid Glass (OBLIGATORIO)
- `ToolbarSpacer(.fixed, placement: .topBarTrailing)` — placement es OBLIGATORIO.
- `.glassEffect()` para barras flotantes y elementos translúcidos que NO se desplazan.
- **Un control DENTRO del contenido que se desplaza lleva superficie sólida, no vidrio (opción B de Jürgen, 5-dic-2026,
  tirones 2.3.1 · 4): `.contentControlFill(forma)` (`DesignSystem/ContentControlFill.swift`).** El tono también es
  suyo: la superficie blanca de las tarjetas con sombra suave sobre el fondo gris claro (en oscuro, +12 % de blanco); ni
  gris («demasiado gris») ni tinte de marca. Un vidrio que se mueve
  con el scroll se recalcula en cada cuadro: medido en el iPhone 14 con 3.100 registros, desplazar el Panel pedía ~890
  actualizaciones de SwiftUI por cuadro, la mayoría del «?» de cada widget; sin esos vidrios, ~126. Quitar solo el
  `.interactive()` no cambiaba nada. El vidrio se queda en la barra de arriba, la de pestañas y el «+». Las piezas
  compartidas (el «?», la píldora de período, las cabeceras de sección, los chips de filtro y de cuentas) ya lo llevan;
  una nueva lo usa también, o vuelven los dos estilos. Pin: `YalaTests/Rendimiento231/ControlesDelContenidoSinVidrioTests`.
  Quedan con vidrio controles propios de Grupos, Informes y Planificación (no medidos). Cómo medirlo:
  `docs/rendimiento-2-3-1/04-desplazar-medicion.md` (plantilla SwiftUI lanzando la app desde Instruments).
- Si existe API iOS 26 que mejore integración con sistema, USARLA.

## Design System (en cambios UI)
- SIEMPRE `DS.Spacing`, `DS.Radius`, `DS.Typography`, `DS.Semantic.*`, `DS.Gradients.*` — NUNCA hardcoded.
- SIEMPRE filas clicables con `Button` + `contentShape(Rectangle())`. **Y el DÓNDE importa: si el label tiene `Spacer()` (u otro hueco no dibujado) y NO lleva fondo relleno, el `contentShape` va DENTRO del label, tras el padding — nunca colgado del `Button`.** Ahí fuera no extiende el área interactiva sobre el hueco: solo responden los glifos de los extremos y **el centro de la fila queda muerto**, para un dedo humano igual que para un tap sintético. Medido el 2026-08-07 en la fila de divisa de `GroupFormView` (mismo elemento, misma `y`, solo cambia la `x`: sobre el glifo abre el selector, al centro no corre ni la acción — el `.sheet` es inocente). Un label con fondo relleno es inmune y no necesita el matiz: `GroupCardView` (`.listRowCard()`) y `MoreView.heroPanelCard` (`.panelCard(small:)`) fueron MEDIDOS con el mismo instrumento y responden al tap central. Pin: `YalaUITests/Flows/GroupsSmokeUITests.swift#test_groupFormCurrencyRowOpensSelector` — el tap de XCUITest cae en el centro del frame, que es justo el punto muerto, así que devolver el `contentShape` al `Button` lo pone en rojo (verificado, exit 65).
- Componentes estándar: `YalaPrimaryButton`, `YalaEmptyState`, etc.
- **Un botón de TEXTO en la barra es `YalaToolbarTextButton` (Jürgen, 22-nov-2026).** En la barra un `Button` toma el
  tinte de la app, que es el acento índigo: «Editar» de la hoja de cuenta salía índigo y otras pantallas lo tapaban con
  un `.tint(.primary)` propio. El componente fija el texto a primary, en claro y oscuro. Los de solo ícono siguen con
  `YalaToolbarButton` y el ✓ relleno con `YalaSaveButton`. Un componente propio que la barra reciba con texto («Seleccionar»
  de Registros) lleva `.tint(Color.primary)` dentro. Pin: `ToolbarTextoPrimaryTests` (ningún `Button` de texto crudo dentro
  de un `ToolbarItem`; las filas de un `Menu` de la barra no cuentan).
- **Un color de la paleta sobre tarjeta blanca NO vale para TEXTO.** Cuatro de los cinco no llegan al mínimo AA de 4,5, y el quinto lo pasa justo (`hotPink` 3,77 · `electricIndigo` 4,61 desde el 2026-10-17, 4,20 sobre el fondo gris `#F4F4F6` del 2026-11-19, por eso el `accentText` del Claro es `#5B5EE4` · `priorityNeed` 2,19 · `essentialNeed` 2,15 · `optionalNeed` 2,69), y `AmountText` pinta símbolo y decimales al 60 % de opacidad encima, lo que los baja a ~2,5. Para un monto coloreado usar un tono oscurecido del mismo matiz (`Color.incomeAmount`, #0F7A80, contraste 5,1). En superficies RELLENAS —chips, barras, anillos, iconos— la paleta sigue siendo la correcta: el requisito es del texto. Medido el 2026-09-02.
- **El color del tema tiene TRES tokens, y cada uno para una cosa (lote 12.3, 2026-10-25).** `theme.accent` /
  `.thAccent` es el RELLENO (botones, chips elegidos, barras). `theme.accentText` / `.thAccentText` es el acento como
  TEXTO o icono sobre el fondo y las tarjetas: en los temas oscuros es más claro (#818CF8 índigo, #FF4DA6 rosa), porque
  `electricIndigo` da 3,2–4,5 sobre las superficies oscuras y no puede aclararse sin romper el blanco de los botones.
  `theme.onAccent` / `.thOnAccent` es lo que va ENCIMA del relleno: blanco en los índigo, **negro** en Teal, Rosa y
  Minimalista. ⇒ **nunca `.white` a mano sobre el acento**, ni `Color.contrastingText(for: theme.accent)`: sobre el
  acento, `onAccent`, decidido por tema; sobre un relleno cualquiera, `theme.onFill(color)`. Y el
  acento como texto nunca con `.foregroundStyle(.tint)`: el tinte global sigue siendo el relleno. Lo fija
  `ThemeTokenContrastTests` en los diez temas.
- **`Color.contrastingText(for:)` mide con WCAG desde el 2026-11-19**: blanco si llega a 4,5:1 o si queda a menos de
  medio punto del negro (empate práctico: el índigo por defecto de las cuentas, #6366F1, da 4,47 / 4,70 y conserva su
  blanco); si no, negro. Antes usaba la fórmula de vídeo y daba blanco sobre el turquesa (2,19:1) o un naranja (2,8).
  Un relleno rosa con texto blanco es `Color.emphasisPinkFill` (5,16), nunca `hotPink` (3,77). Y el `accentText` del
  Claro sube un punto con «Aumentar contraste» (#5053D9 sobre #EAEAEE). Pin: `ContrastingTextWCAGTests`.
- **El claro u oscuro del tema va también en la ventana y en lo presentado (2026-11-19).** `preferredColorScheme` en la
  raíz no alcanza a una hoja YA abierta: SwiftUI le fija el modo al presentarla, y con Ajustes › Temas abierto el texto
  de `Color.primary` se quedaba del modo anterior (gris oscuro sobre negro). Ni con el modo solo en la `UIWindow` bastó.
  Lo hace `appliesThemeStyleToWindow` (`Theme/ThemeWindowStyle.swift`), colgado en `YalaApp.rootView`: pone el modo en
  la ventana y, al CAMBIAR de tema, en cada controlador presentado. ⇒ una escena nueva pasa por `rootView`, y una hoja
  que fuerce su propio modo con `preferredColorScheme` lo pierde si el tema cambia con ella abierta. Pin:
  `ThemeWindowStyleTests` y `TemasRepintadoUITests` (mide los píxeles del texto).
  **Y con «Sistema» suelta también el modo que guardó la PRESENTACIÓN (1-dic-2026, medido con una sonda):** SwiftUI
  escribe el modo del tema en los `traitOverrides` del `UIPresentationController` de la hoja al presentarla y no lo
  retira cuando `preferredColorScheme` vuelve a `nil`; con la hoja abierta en un tema oscuro y el aparato en claro, el
  texto quedaba en blanco sobre claro. Una prueba de tema abre la hoja también en el de fábrica (Liquid Glass) y fija el
  aparato con `XCUIDevice.shared.appearance`. Pin: `TemasSistemaEnClaroUITests`.
- **`Color.incomeAmount` es adaptativo desde el 2026-10-25**: #0F7A80 en claro y el turquesa de marca (#00C2CB) en
  oscuro, donde el fijo daba 3,3:1. Como RELLENO con texto blanco encima, `Color.incomeFill` (fijo, 5,1:1): el
  adaptativo se aclara en oscuro y el blanco encima dejaría de leerse.
- **En la LISTA de Grupos, lo que debes va en `Color.groupOweAmount` (el rosa de marca desde el 2026-11-03: «el rojo no me encanta con nuestro design system») y lo que te deben en `Color.groupOwedAmount` (verde), sin naranja (Jürgen, 2026-10-30, sustituye al «en Grupos los montos no llevan color»).** Vale para el resumen de arriba (cifra grande del neto y barra; los montos de cada lado van en `.primary`) y las filas por persona de cada tarjeta; los dos tokens pasan AA en los diez temas (`ThemeTokenContrastTests`). Dentro de un grupo (su cifra, gasto, miembro y saldo) los montos siguen en `Color.primary`: la decisión fue de la lista. El degradado del tema se queda (`.panel`). La regla de abajo sigue para Registros y el Panel.
- **Y colorea la excepción, no la norma.** En una lista de movimientos casi todo son gastos: teñirlos pinta la pantalla entera y el color deja de avisar de nada. Solo el ingreso lleva color (`RecentRecordsWidget`, `ScheduledPaymentsWidget`). Decisión del 2026-09-02 en `docs/DECISIONS.md`.
- **Jerarquía del Panel: sección `title3` (20) › widget `subheadlineEmphasized` (15) › fila.** Hasta el 2026-09-02 la sección y el widget usaban el MISMO token y la fila (`headline`, 17) era el rótulo mayor de la pantalla. Y el aire va al revés que el tamaño: MÁS entre secciones (`xxl`) que del título a su contenido (`sm`), o por proximidad el título se lee como pie del bloque anterior.
- Tablas DS.Semantic / DS.Gradients en SWIFT-STYLE.md.
- **En el tema claro el fondo es gris (`#F4F4F6`) y `.thCard` trae su contorno dentro del relleno (Jürgen,
  2026-11-19).** `ThemeSurface` resuelve a la tarjeta con dos sombras (`YalaTheme.surfaceEdge`: borde finísimo de medio
  punto + sombra suave); en los temas oscuros, al color tal cual. Así un chip, campo o botón blanco se despega del fondo
  sin tocar la vista. ⇒ **un fondo `.thCard` seguido de `.clipShape` pierde el contorno**, porque el recorte se lo come:
  en un campo o botón, `.background(.thCard, in: forma)` (molde: la caja de Yala IA). Las tarjetas con modificador
  (`solidCard`, `listRowCard`, `selectableCard`) recortan a propósito y se separan con el gris y su `cardBorder`. El
  color crudo `theme.card` no lleva contorno: en un chip o botón, `.thCard` (molde: `SelectionChip`). Pin:
  `ContrasteModoClaroTests`.
- **Una pantalla de ajustes es un `YalaSettingsList`** (`DesignSystem/SettingsList.swift`, 2026-10-02): `List`
  agrupada del sistema, bloque `theme.card` por sección sobre el fondo de siempre, cabecera gris, ayuda en el pie
  del bloque y solo si dice algo que la fila no dice. No vuelvas a la tarjeta por fila con su caption debajo. Tres
  cosas medidas al migrar: (1) **`.secondary`/`.tertiary` dentro de un `Menu` o de un botón de `List` derivan del
  tinte** — el valor de «Idioma de voz» salía en el color de acento; `YalaSettingsRowLabel` usa
  `secondaryLabel`/`tertiaryLabel` fijos. (2) **Con `Toggle(isOn:) { título }` la fila entera es el switch, y tocar
  su título no lo cambia** (como en Ajustes de iOS): un XCUITest que hacía `tap()` sobre el elemento quedó rojo; se
  toca `toggle.switches.firstMatch`. (3) **Un `NavigationLink` en `List` pinta su chevron**: quita el propio o salen
  dos. La lista monta solo las celdas visibles, así que un XCUITest que busca filas baja hasta ellas.

- **Un flujo por pasos que se hace FUERA de Yala es un `YalaStepGuide`** (`DesignSystem/StepGuide.swift`,
  2026-10-02, referencia del 15-sep en `docs/design/referencias/`): progreso doble en la barra, cabecera con datos,
  pasos con hilo y un solo botón (el del paso activo), «Lo que vas a ver», garantía y dos salidas al pie. Hoy lo usan
  Apple Pay (Tutoriales) y Face ID (Seguridad). iOS no le cuenta a Yala si un paso de fuera se hizo: avanza «Hecho», o
  la acción del paso si hacerla ES el paso (abrir Atajos, y solo si `openURL` contesta que abrió). Los ids de XCUITest
  van en el título de la cabecera (`rootIdentifier`) y en el título de cada paso (`step_guide_step_<n>`, con su estado
  en `value`): uno en la raíz pisaría los de dentro.

- **Una pantalla de ENTRADA del Welcome es un `WelcomeFormScreen`** (`Views/Onboarding/WelcomeForm.swift`,
  2026-10-02, referencia del 15-sep): titular grande sans (`DS.Typography.welcomeHeadline`, el `largeTitle` de la app:
  Jürgen retiró el serif el 2026-10-26) sin logo, lo que se elige en
  UNA tarjeta (`welcomeFormCard()` o filas con `WelcomeOptionDivider`), y fuera solo la pregunta de pie. Fondo, el
  degradado fijo de siempre. Pesos de botón con `WelcomeFormButton`, cápsula con la letra de `YalaPrimaryButton`:
  `.filled` (blanco) para lo que se propone, `.outline` para la salida sin cuenta de Yala. Los pasos del onboarding que
  eligen entre opciones van también en UNA tarjeta con separadores (`OnboardingView.optionCard`), no una por opción. Donde Jürgen decidió que nada se recomienda («Es mi primera vez»),
  mismo peso para todas. El Hero y las fases de progreso/error siguen con logo. **El «Volver» del Welcome no crece
  más allá de `xxxLarge`** (Large Content Viewer, como una barra de navegación): a AX5 medía ~80 pt y tapaba el
  titular y el logo de las puertas.

## Backgrounds de vista
- TODA View root, sheet, fullScreenCover NUEVA → `.yalaScreenBackground(_:ignoredEdges:)`.
- NUNCA aplicar `.background(theme.background)`, `.background(.thBackground)` ni default iOS sin background.
- Forms/Lists dentro de sheet → `.scrollContentBackground(.hidden)` MANUAL antes del modifier (el modifier no lo hace automático para preservar predictibilidad).
- **Regla SSOT (reestructura 2026-06-08)**: el fondo lo determina el **contenedor de presentación RAÍZ** del stack. Una vista navegada (push) HEREDA el fondo de su stack — dentro de un tab → `.panel`; dentro de un sheet → el del sheet. **Un `.sheet` NUNCA es `.panel`.** Excepción única: la hoja «Gráficas» del flujo de caja (`CashFlowChartsSheet`, 2026-10-30) va en `.panel`, porque sus tarjetas de gráficas son las de Tendencias (`panelCard`, translúcidas en oscuro) y sobre el fondo plano salían grises.
- Variantes (`YalaBackgroundVariant`) — 4 (`.compact` eliminada):
  - `.panel` (default) — PanelBackgroundView gradient temático. SOLO vistas COMPLETAS: tab roots, vistas navegadas (push), fullScreenCover normal.
  - `.subtle` — `theme.background` plano. CUALQUIER sheet desde el bottom (sin detents o `[.large]`); TODO el stack del sheet de Profile (los ~20 Settings + sub-navegación); y success/celebración.
  - `.transparent` — sin fondo (DESNUDO, muestra el fondo de sistema del sheet — decisión owner, NO glassSheet). Sheets con detent PARCIAL fijo (`.medium`/`.height`/`.fraction`) que NO pasan por `.yalaSheetDetents`.
  - `.partialSheet` — sheets cuyo detent sale de `.yalaSheetDetents(_:)`: `.transparent` en ventana compacta, `.subtle` cuando la ventana lo fuerza a `.large`. Dual-detent `[.medium,.large]` con `selection: $selectedDetent` → `isLargeDetent ? .subtle : .transparent`.
- **El tamaño de una hoja lo decide la VENTANA, no el aparato (2026-09-28).** Una hoja con detent parcial que en ventana ancha deba ser grande usa `.yalaSheetDetents(_:)` (o `(_:selection:)`) en vez de `.presentationDetents`: en ventana de ancho regular (iPad a pantalla completa, iPhone Duo abierto) o en Mac fuerza `.large`; en compacta (iPhone, iPad en ventana estrecha o Split View) deja los detents. Desde el 16-dic-2026 todas las hojas parciales de `Yala/App` deciden por la ventana, el «+» y la DEBUG de semillas incluidos; las dos fichas de registro (`TransactionDetailSheet`, `GroupOpeningBalanceDetailSheet`) lo hacen leyendo `usesLargeSheets` a mano. `.presentationDetents([.large])` a secas sigue valiendo: ya es grande en todas partes. **Con `selection:`, el modificador pone la selección en `.large` cuando la ventana la fuerza**, así que un fondo `isLargeDetent ? .subtle : .transparent` sigue al tamaño real sin `|| usesLargeSheets`. Una vista que necesite el booleano lee `@Environment(\.usesLargeSheets)`. **Nunca** `UIDevice.current.userInterfaceIdiom` para layout, y **nunca** el `horizontalSizeClass` leído dentro de la hoja: ahí lo fija la presentación y no tiene por qué ser el de la ventana que la presenta. Por eso `\.usesLargeSheets` se calcula UNA vez, en la raíz (`YalaApp.rootView` → `.sizesSheetsByWindow()`), y los valores propios del entorno sí llegan intactos a las hojas. Una escena nueva sin ese modificador deja todas sus hojas con los detents de iPhone. Test: `YalaTests/AdaptiveSheetSizingTests.swift`.
- Param `ignoredEdges: Edge.Set?`: si `nil`, default `.all`. Para vistas con `safeAreaInset` pasar edges específicos (`[.top]`, `[.bottom]`).
- OUT: WelcomeFlow/onboarding (`DS.Gradients.heroIndigoBlack` especializado), InboxAlertModal (custom modal Color.black backdrop), popovers (iOS nativo).
- **Ninguna hoja con fondo gris: el patrón es el de «Configurar panel» (Jürgen, 2026-10-30, card g1uw).** A media
  altura la hoja enseña el Liquid Glass del sistema; al estirarla a grande, `.subtle`. Se consigue **no pintando**:
  ningún `.presentationBackground` (ni material ni color: el `.thickMaterial` de L2-22 salía gris sólido en los
  selectores de Cuenta y Categoría) y la raíz con `isLargeDetent ? .subtle : .transparent` (con `selection`) o
  `.partialSheet` (sin ella). Nada opaco a pantalla completa en la raíz (`.background(.thCard)` sobre la `List` tapaba
  el glass en los selectores de período); las tarjetas de dentro sí llevan su `theme.card`. **`.partialSheet` sin
  `selection` NO pasa a `.subtle` al estirarla** (solo lo resuelve la ventana): para que el detent elegido cambie el
  fondo, la hoja lleva su `@State selectedDetent` y los detents con `selection:`. Una vista que se presenta grande en un
  sitio y a media altura en otro pone ella misma los detents parciales cuando se le pide
  (`GroupPickerSheet(opensAtMediumHeight:)`). Molde: `PanelSectionsConfigView`; lo fija
  `SheetGlassBackgroundWiringTests`, que prohíbe `.presentationBackground` en `Yala/App` (salvo el `.clear` del aviso
  de Bandeja y la definición de `glassSheet()`) y cualquier llamada a `.glassSheet()`.
  **Excepción: la hoja corta «Hacer recurrente» de Nuevo registro (`RecurringQuickSheet`) va en `.subtle` también a
  media altura** (Jürgen, 23-nov-2026): con el cristal se veían por detrás los botones de color del formulario
  («Guardar» y los chips). Sólido sin `.presentationBackground`: el fondo del tema en la raíz. Otra hoja que se abra
  ENCIMA de un formulario con botones de color y moleste igual se pregunta antes de copiarla.
- `GlassSheetModifier.glassSheet()` (`.presentationBackground(.ultraThinMaterial)`) no tiene usos y **no se usa en
  hojas**: tapa el glass del sistema, lo contrario de la regla de arriba. `.transparent` NO usa material (es desnudo).

#### Patrones aceptados temporalmente (deuda incremental, migrar al tocar el archivo)

- **Pattern B**: `ZStack { PanelBackgroundView(); content }` manual. Migrado masivamente al modifier (2026-06-08). Residuales aceptados: `PanelView` (tab root complejo con overlays) + las 6 vistas de onboarding/welcome (fondo hero propio, OUT). Sanity: `grep -rn "PanelBackgroundView(" Yala/` solo muestra esas + `PanelBackgroundView.swift` (def) + `ViewModifiers.swift` (modifier).
- **Pattern Subtle**: `ZStack { theme.background.ignoresSafeArea(); ...overlays; content }` en success screens (TransactionSuccessView, SubscriptionSuccessView, InboxApproveSuccessView, InboxBulkApproveSuccessView). Reescribir el ZStack rompería overlays propios (ConfettiView, RadialGradient glow). Semánticamente ES `.subtle`.

## Audit markers
- `// A11Y-DT:` justifica font size hardcodeado (Dynamic Type).
- `// A11Y-DM:` justifica color hardcodeado (Dark Mode).

## Layout adaptativo: raíz y lista-detalle (2026-09-29)

- **La raíz MONTA las seis páginas desde el primer arranque y en la barra de pestañas OCULTA las que no tocan — nunca
  la seleccionada.** `MainTabView` es un `TabView(.sidebarAdaptable)`: en ventana compacta se ven las de siempre
  (configuración + temporal + seleccionada + Más + Buscar), en regular todas las páginas y Buscar, sin Más
  (`RootTabLayoutLogic.mountedTabs` / `shownTabs` / `hiddenTabs`, con test). Las dos mitades están medidas y tiran en
  sentidos opuestos:
  - **Una pestaña añadida al ENSANCHAR tumba la app al estrechar** (2026-09-29, lldb en el crash, iPad Pro 13): UIKit
    reconstruye la barra con las pestañas que tenía en la lateral y, con más de cinco, mete el ítem de las cuatro
    primeras; una pestaña que SwiftUI añadió con la lateral ya puesta no tiene controlador ni ítem hasta que se
    visita (`_tabs_rebuildTabBarItemsAnimated:`, `insertObject:atIndex:: object cannot be nil`). Cerraba la app con
    cinco de las seis páginas; con Registros no, porque entonces las cuatro primeras sí tenían ítem. Las que están en
    el primer montaje sí lo tienen. `.tabPlacement(.sidebarOnly)` no lo evita (UIKit las recorre igual) y el getter
    `UITab.viewController` fabrica un `UIViewController` vacío, no la pantalla.
  - **Una pestaña oculta y SELECCIONADA tumba la app** (`-[_UITabModel _setSelectedItem:…]`, fase 1). Por eso
    `shownTabs` incluye siempre la seleccionada, y **la shell de solo grupos sigue QUITANDO** en vez de ocultar: ahí
    la selección puede quedarse en Panel (lo cazó `GroupInviteOnboardingUITests`). Buscar (los 50 ms de una pestaña
    temporal) y Más (al ensanchar con Más elegida) también se quitan, no se ocultan.
  - **Cambiar la configuración guardada con la barra viva también la tumba** (card fozu, 2026-10-27, iOS 27.0):
    guardar otra barra reordena las seis montadas y cambia cuáles van ocultas, y cambiar solo Estadísticas por
    Registros cerraba la app al guardar (`-[UITab viewController]` desde `setTabs:animated:`, 2 de 2); Jürgen vio
    Grupos y Registros en negro hasta matar la app. ⇒ **la `TabView` lleva `.id(tabConfig.activeTabs)`**: con otra
    configuración nace de nuevo, como en un arranque. Y mientras el editor de Más está abierto
    (`SceneNavigation.isEditingTabBarLayout`) la barra se queda con la que tenía (`TabBarLayoutFreeze`): remontarla al
    guardar cerraba el editor de golpe. Un escritor nuevo de la configuración con la app abierta pasa por ahí, no la
    cambia en sitio. Test: `CustomTabBarUITests`.
  - **Y no en la misma vuelta que cambia la shell** (medido el 2026-11-30, iOS 27.2, activar la parte personal): con
    la barra de antes de 2.3 guardada, terminar la activación escribía la barra por defecto a la vez que el eje pasaba
    de solo Grupos a completo, y la app se cerraba (`-[_UITabModel _setSelectedItem:…]`). Cada cambio solo lo aguanta;
    los dos juntos, no. ⇒ un escritor de la configuración que vaya con un cambio de shell la guarda después
    (`FullModeActivationTabBarReset`). Test: `ActivarParteConversacionUITests`.
  El orden es el mismo en los dos tamaños y en el iPhone la barra no cambia (medido al píxel). **Barra lateral plana,
  sin `TabSection`**: una sección que solo exista en regular cambia el árbol en cada redimensionado, y una permanente
  reordena la barra del iPhone, que el usuario ordena a mano (`TabBarConfigView`).
- **En vertical el iPad pinta pestañas arriba y en horizontal barra lateral**: es el `.automatic` de Apple y se deja
  así (medido en el iPad Pro 13). La barra lateral está a un toque en vertical.
- **El iPhone también gira (2026-10-01)**: vertical y horizontal a izquierda y derecha (`UISupportedInterfaceOrientations`
  en los cuatro build settings de `Yala` y `Yala Dev`). Dos consecuencias para una pantalla nueva: (1) **un iPhone
  grande girado es ancho REGULAR** —pestañas con las seis páginas, lista y detalle a la vez—, así que girar es
  redimensionar y lo abierto tiene que vivir fuera de la forma; (2) **el alto puede ser de 375 pt** (SE girado), así
  que nada que no quepa puede quedar fuera de un scroll. Nunca `if` por orientación: alto o ancho del contenedor.
  Test: `YalaUITests/IPhoneLandscapeUITests` (girar con un registro abierto y con el formulario a medias).
- **Lista y detalle = `ListDetailSplit`** (`Views/Shared/ListDetailSplit.swift`): un único `NavigationSplitView` de dos
  columnas, `.balanced`, que en compacta se pliega solo a la pila de siempre. Lo usan `RecordsStandaloneView` y
  `PlanningView`; una pantalla nueva con lista y detalle lo reusa en vez de montar su split. Lo que se abre en el
  detalle lleva `.announcesShownInDetailColumn()`: si la lista estaba superpuesta, se retira para que se vea
  (`ListDetailOverlayLogic`, con test). Tres cosas medidas en el iPad (2026-09-29) que el contenedor ya resuelve:
  - **La columna de lista lleva `DS.Adaptive.listColumn*Width` (mínimo 375, el iPhone más estrecho).** Sin tope
    propio el split la deja en ~280-320 pt y las filas de presupuesto parten el importe en tres líneas.
  - **`.toolbar(removing: .sidebarToggle)` DETRÁS de `.navigationSplitViewColumnWidth` hace que el ancho se ignore**
    sin ningún aviso: la columna seguía en 320 con un ancho fijo de 420. Delante sí funciona. Aquí no se quita el
    botón, por lo siguiente.
  - **La visibilidad es un `@State`, nunca `.constant(.all)`, y el botón de plegar se queda.** Cuando lista y detalle
    no caben a la vez (iPad mini en vertical: 744 pt, antes de plegar la página; hoy, Yala IA abierto al lado), el
    split SUPERPONE la lista sobre el detalle; con la visibilidad fija la superposición no se retira nunca y tapa el
    detalle, y sin el botón no hay forma de volver a la lista después de retirarla.
- **La columna de lista de un `ListDetailSplit` no admite título grande (medido el 2026-11-12, iPad Pro 13, iOS 27.2,
  decisión 67 de 2.3).** `.navigationBarTitleDisplayMode(.large)` no cambia nada ahí: el título va siempre en la barra,
  junto a los botones y al de la barra lateral, y con cuatro botones salía «Registr…». Lo que funciona es dejarle sitio:
  en Registros, «Seleccionar» va con su icono en esa columna (`RecordsSelectToolbarButton(iconOnly:)`). Pin:
  `RecordsCalendarWeek23UITests#test_iPad_listColumnTitle_fitsWhole`.
- **Un `navigationDestination` de la columna de lista presenta en la de detalle** (medido con presupuestos): sus filas
  no se tocaron. En compacta, empuja como siempre.
- **Y lo que eso presenta no puede empujar nada por su cuenta si la columna de detalle no lleva su `NavigationStack`**
  (medido el 2026-10-14, iPhone e iPad, lote 9): el botón de gráficas del detalle de un presupuesto
  (`navigationDestination(isPresented:)`) no hacía nada, ni con `NavigationLink(value:)` y el destino registrado en
  la lista (desde la columna de detalle no se ve). Lo que funciona: `NavigationStack { vacío }` en `detail:` y el
  destino registrado en la propia vista abierta (`PlanningView`, `BudgetDetailView`). Es la misma familia que el «+»
  de Categorías en Ajustes. **Cambiar de chip con algo abierto dejaba la columna con el triángulo amarillo** (el destino
  vivía en la lista que se desmonta; `.id` de la pila no lo cambia). Desde el 2026-11-05 (lote P1) `PlanningView` rehace
  el split ENTERO con `.id(selectedTab)` y el detalle vuelve a «Elige un…». Con eso, **lo que el split nuevo lee en su
  `onAppear` tiene que estar escrito ANTES de rehacerlo**: el chip copiaba su estado a `SceneNavigation` en un `onChange`,
  que el split viejo ya no llegaba a correr, y el `onAppear` del nuevo devolvía el chip al anterior (medido en el iPad
  Pro 13); el toque escribe los dos. Test: `AdaptiveNavigationUITests#test_switchingPlanningChip_*`. Y en ancho
  `app.navigationBars.buttons.element(boundBy: 0)` es el botón de la barra lateral, no el «Atrás»: en XCUITest,
  `buttons["BackButton"]`.
- **Lo que se abre en la columna de detalle lleva `.id(<identidad de lo abierto>)`** (medido el 2026-10-12 en el iPad
  Pro 13). Al abrir otro elemento, SwiftUI REUTILIZA la vista del detalle —con `navigationDestination(item:)` y también
  con `NavigationLink(value:)`—, así que su `@State` iniciado en el `init`, en `onAppear` o en una `.task` se queda con
  el anterior: el grupo nuevo enseñaba los gastos, el saldo y los miembros del primero, y el presupuesto nuevo el
  gastado del anterior, con el título ya cambiado. En iPhone no se ve porque cada empuje crea la vista. Molde:
  `RecordsStandaloneView.detailColumn`, `GroupsContainerView`, `BudgetsListView`. Test:
  `AdaptiveNavigationUITests#test_switchingGroups_*` y `#test_switchingBudgets_*`.
- **El `horizontalSizeClass` se lee FUERA del split**, en la vista que lo monta: dentro, la columna de lista es
  compacta aunque la ventana sea ancha.
- **Lo abierto vive fuera del split** (`RecordsViewModel.openRecordID`) y se resuelve contra lo cargado, nunca con
  `modelContext.model(for:)`, que fabrica un objeto aunque ya no exista. Si la ventana se estrecha con un registro
  abierto, `preferredCompactColumn = .detail` lo enseña empujado; Atrás lo cierra.
- **El detalle de registro es hoja en compacta y columna en regular** (`TransactionDetailSheet(presentation:)`): el
  iPhone no cambia de hoja a empuje. En columna, Editar abre el editor directo; el encadenado «cerrar hoja → editor»
  solo existe en la hoja.
- Ancho legible: `DS.Adaptive.readableWidth` (700) en el contenido de una columna de detalle. **Desde el 2026-11-10
  (decisión 7 de la revisión 2.3) también en las páginas que iban de lado a lado**: Distribución, Reportes (Comparativa,
  armado del plan y mes), las tres páginas del detalle de un grupo y el formulario de cuenta, con `readableColumn()`
  (`DesignSystem/ReadableColumn.swift`) DENTRO del scroll, en el contenido: el scroll sigue a todo lo ancho. Las barras
  de chips y el título grande se quedan donde están. El formulario de cuenta abre además a tamaño de página
  (`.presentationSizing(.page)`), como Ajustes. Lo fija `ReadableWidthIPadUITests` (iPad Pro 13). Dos columnas en esas
  vistas se diseñan aparte, con maqueta: no se improvisan sobre esta pieza.
- **Una `List` con `contentMargins` propios, en la columna de detalle, arranca pegada a la columna de lista**
  (medido 2026-10-03, iPad mini y Pro 13, Pro Max girado). Junto a la columna la lista tiene área segura (400 pt en el
  mini girado) y el sistema se queda con el MAYOR entre ese área y el margen, no con la suma: el margen desaparece justo
  donde hay columna al lado. Un `ScrollView` con `contentMargins` sí los suma (el detalle de Grupos deja su aire). La
  salida, en `YalaSettingsList`: medir el área segura de cada lado y pasarle a `contentMargins` área + margen
  (`DS.Adaptive.readableListInsets`). Dos que NO valen: `safeAreaPadding` (cambia 2 pt el margen interior de las filas
  también en el iPhone en vertical, y en el Pro Max girado seguía pegada) y rehacer la lista con `.id` cuando cambia el
  área segura (no arregla nada). Y un efecto de la celda más estrecha: una fila sin márgenes propios
  (`.listRowInsets(EdgeInsets())`) con un texto que casi cabe en una línea sale con los bordes de los glifos cortados
  (la cabecera de Personalización a 384 pt, y ya en 2.1 la de Tutoriales en el SE en vertical): esas cabeceras llevan
  `DS.Spacing.sm` de aire lateral.
- **La lista se aparta sola cuando lo abierto no cabe legible a su lado** (fase 2, 2026-09-29): con algo abierto en el
  detalle y el split por debajo de dos anchos de iPhone (750), `ListDetailSplit` pasa a `.detailOnly`
  (`ListDetailOverlayLogic.listYieldsToDetail`, con test); con «Elige un…» la lista se queda. Lo dispara abrir Yala IA
  al lado o estrechar la ventana. La lista sigue a un toque en el botón del sistema.
- **Con texto de accesibilidad la columna se ensancha y, donde no caben dos, la página se pliega (2026-10-01; con
  cualquier texto desde el 2026-10-24).**
  `DS.Adaptive.listColumnWidths(isAccessibilityText:)` da 440/460/520 con AX1–AX5 (los 408 pt de contenido del Pro
  Max vertical, donde AX5 cabe, más márgenes); con texto de siempre, los 375/400/480 de antes. Dos cosas medidas en el
  Pro Max girado que no son obvias: **el split SUMA la isla encima del ancho pedido** (pedida a 520, la columna midió
  582), y **no pone AL LADO del detalle una columna que lea AX5** — a 522 y a 582 la superpuso sobre «Elige un…», que
  quedaba medio tapado; la de 446 de siempre sí va al lado, pero ahí AX5 parte «Este mes». Por eso cada página con
  `ListDetailSplit` lleva `.foldsListDetailWhenColumnsDontFit()` puesto por QUIEN LA MONTA (`ContentView.viewForTab`):
  sin ancho para dos columnas del tamaño de texto (`ListDetailOverlayLogic.foldsToSingleColumn`), la página entera ve
  ancho compacto y es la pila de vertical. Con AX: el Pro Max girado (832) y el iPad mini (744 / 853); el iPad Pro 13
  sigue en split. **Con texto de siempre también desde el 2026-10-24** (umbral 2 × 375): el iPhone Duo abierto en
  vertical (669 pt) superponía la lista, que tapaba el grupo abierto y cortaba «Elige un…» por la mitad; ahí y en el
  iPad mini en vertical (744) la página es la pila. El Pro Max girado (832) y el Duo abierto en horizontal siguen en
  split. **El ancho es el que mide la vista, sin restarle nada**: ya viene sin la isla ni la barra lateral, aunque el
  proxy siga reportando esos márgenes (iPad Pro 13 girado: 1096 de ancho y 280 de margen). Restarlos los contaba dos
  veces y apartaba la lista en el Pro 13 con AX. Va fuera porque Registros y Grupos leen el size class por su cuenta para
  decidir hoja o columna. Una página nueva con `ListDetailSplit` lo lleva también (Ajustes no: va en su hoja, y ahí
  el ancho lo decide la presentación; no está medido con AX). Test:
  `IPhoneLandscapeUITests#test_accessibilityText_turnedLargeIPhone_planningHeaderStaysReadable` (por UDID en el Pro Max)
  + `YalaTests/ListDetailOverlayLogicTests`.
- **Un detalle que en compacta se empuja y en ancha va en columna** sabe cuál es (`GroupDetailView(presentation:)`,
  como `TransactionDetailSheet`): en columna no oculta la barra de pestañas ni pinta su chevron, y cerrar es vaciar la
  selección de quien lo monta (`onCloseColumn`), no `dismiss()`. Sin `if` de vistas entre los dos modos
  (`swipeBack(isEnabled:)`, `.toolbar(_:for:)` con valor): al redimensionar cambian de uno a otro y no deben cambiar
  de identidad.
- **Ajustes, dentro de su hoja: en compacta la `NavigationStack(path:)` de siempre; en ancha, `ListDetailSplit` con
  una `NavigationStack` propia en la columna de detalle** (`ProfileView.settingsContainer`, `settingsLink`). No es un
  split plegado en compacta, y está medido (2026-09-29): con los ajustes presentados por un `navigationDestination`
  de la columna de lista, lo que un ajuste empuja por su cuenta no se empuja — el «+» de Categorías
  (`navigationDestination(isPresented:)`) no hacía nada, en iPhone ni en iPad; lo cazó
  `CategoriesCrudUITests.test_createCategoryWithSubcategory`. En ancha el ajuste se empuja sobre «Elige un ajuste», así
  que su «Atrás» (el suyo o el del sistema) vuelve ahí. **Cualquier pantalla con lista y detalle cuyos detalles
  empujen algo por su cuenta necesita esa pila de verdad en el detalle.** La hoja lleva `.presentationSizing(.page)`:
  en el iPad Pro 13 unas veces ocupa la pantalla con lista y ajuste lado a lado y otras mide 810 pt y la lista flota
  sobre el ajuste; un `PresentationSizing` propio que pide `.infinity` no pasa de 810 (ticket
  `ipad-settings-sheet-size-depends-on-where-it-opens`).
- **Más se monta 50 ms después de que la barra se arme al estrechar (`RootTabLayoutLogic.mountsMoreTab`, 2026-12-16, card
  YAL-484).** Si entra en el mismo paso, UIKit recicla el botón de Buscar y VoiceOver sigue leyendo «Buscar» en «Más»;
  `.accessibilityLabel` en las pestañas solo lo tapaba la primera vez. No lo devuelvas a `showsMoreTab` a secas.
- **La pila del detalle de Ajustes es `NavigationPath`, no `[ProfileDestination]`** (card YAL-482): una pila de un solo tipo
  ignora lo que un ajuste empuje con otro valor, y en iPad los tutoriales no se abrían. SwiftUI solo lo dice en el log.
- **Estrechar y ensanchar la ventana se prueba en XCUITest** (`XCUIApplication+Window`): con los marcos de SpringBoard
  (`card:<bundle>`, `window-controls:<bundle>`), que van en coordenadas de pantalla; `app.frame` es local a la ventana.
  Necesita «Apps en ventanas» en el iPad; sin eso el caso se salta diciéndolo.
- **Yala IA junto a los datos NO es un `.inspector`** (`yalaAIChat(isPresented:)`, `YalaAIChatLayoutLogic`): en ancha
  es una columna propia a la derecha dentro de un `HStack` que siempre envuelve al contenido; en compacta, la hoja de
  siempre. Medido el 2026-09-29 en Registros (iPad Pro 13 vertical): un `.inspector` colgado de un
  `NavigationSplitView` pasa a la columna de inspector de UIKit, que se SUPERPONE al registro abierto sin recolocarlo
  (ni apartando la lista ni envolviendo el split en otro contenedor), y colgado de la columna de detalle su barra se
  mete en la del registro aunque esté cerrado. En columna, `ChatSheetView(presentation: .column)` pinta su cabecera y
  no lleva `NavigationStack` (en Estadísticas vive dentro de otra pila).

## Layout adaptativo: rejillas en pares (2026-09-30)

- **Una lista de tarjetas que en ancha va en pares es un `PairedCardsStack`** (`Views/Shared/PairedColumnsLayout.swift`):
  en compacta monta el `VStackLayout(spacing:)` de siempre —el iPhone queda igual por construcción— y en ancha
  `PairedColumnsLayout`. Los mismos hijos en los dos, con `AnyLayout`: redimensionar no cambia su identidad. Lo usan
  Estadísticas › Resumen y Tendencias y las filas de Últimos registros. **No lo sustituyas por un `LazyVGrid` ni por
  filas troceadas a mano**: al pasar de una columna a dos cambian los padres y los hijos pierden su estado.
- **Pares, nunca tres columnas** (pliegue del Duo). Un impar se queda en la columna izquierda, no se estira. Lo que
  debe ocupar la fila entera (cabeceras de sección, el selector Detalle/Observaciones, un bloque que reparte su propio
  contenido) lleva `.spansAllColumns()` **en el hijo directo** del contenedor: el valor viaja por el subview del
  layout, y en un hijo de un hijo no llega.
- **Dos columnas solo si caben dos de 320** (`DS.Adaptive.pairedColumnMinWidth`); si no, una. Lo decide el layout con
  el ancho que le proponen, sin `GeometryReader`: con Yala IA abierto al lado la ventana sigue en regular pero
  estrecha.
- **La cabecera del Panel es un `HeaderBandLayout`**: los hijos marcados `.headerBandColumn(.leading/.trailing)`
  —saldo y acciones / «Tus finanzas»— forman una banda en el sitio del primero; los demás van a todo lo ancho, arriba o
  debajo según su orden. Por eso «Tus finanzas» vive en `PanelView`, entre los avisos y la barra de filtros, y no en
  `PanelFilterAndWidgetsSection`: el contenedor la sube a la banda sin mover a nadie de sitio en el árbol.
- **Lo que va dentro de media columna decide por su ancho, no por el size class.** El carrusel de cuentas enseñaba 4
  tarjetas en regular: en la columna derecha de la cabecera eran 4 de ~110 pt. Desde el 2026-10-03
  (`panel-accounts-redesign`) cada tarjeta mide el 80 % del ancho del carrusel con techo de 320 pt
  (`PanelAccountCardLogic.cardWidth`): siempre asoma la siguiente, en el iPhone y en la columna del iPad.
- **Una gráfica de alto fijo que deba aprovechar un iPhone grande va dentro de `AdaptiveChartHeight(base:)`**
  (2026-10-01): mide su propio ancho y le da `base × clamp(ancho / 320, 1, 1,2)` (`DS.Adaptive.chartHeight`), solo
  en compacto. Medido: en el SE la gráfica de tendencia mide ~311 pt, así que no cambia; en el Pro Max ~376 → 200 pt.
  Hoy la usan la tendencia del Panel y las dos de Estadísticas › Tendencias. **Qué NO ganó, y por qué** (hasta el
  2026-10-03): tres tarjetas de cuenta en un Pro Max (saldrían a ~128 pt). Ese día el carrusel pasó a una tarjeta
  grande y la siguiente asomando, que da el sitio al nombre y al saldo sin depender del modelo de iPhone.
- **Un widget solo en su fila ocupa la fila entera solo si sabe repartir su contenido** (`WidgetConfigManager
  .spansRowWhenAloneTypes`, hoy `latestRecords`); los demás siguen en media fila.
- **Un hero (la cabecera con la cifra grande de una página) es un `HeroHeader`** (`Views/Shared/HeroHeader.swift`,
  2026-10-04): rótulo de la cifra arriba a la izquierda (`HeroHeaderLabel`), píldora de período a su derecha, cifra
  `panelHeroAmount` y detalle debajo. No trae margen lateral: lo pone quien lo monta, en el eje izquierdo del resto de
  la pantalla (en Estadísticas ya lo da `scrollViewGlassEdges`; sumarle otro lo dejaba a 32 pt, medido). Lo usan el Panel, las
  cuatro pestañas de Estadísticas, Registros y Pagos planificados. No montes otra pila centrada: había cinco heros
  distintos y ninguno compartido (`distribution-subviews-miss-the-new-panel-hero`). El rótulo lleva
  `stats_hero_caption` en Estadísticas y solo sale si sale la cifra.
- **Una cifra de cabecera fuera del Panel lleva el hero CLARO: `HeroClaroHeader(label:period:figure:detail:)`, con
  `HeroInfoButton` junto al rótulo y su hoja (`.heroInfoSheet`, `HeroInfoSheet` + `HeroClaroLogic.Topic`)** (decisión
  de Jürgen del 2026-11-16: «el hero del Panel es el estándar»). Lo usan las cuatro pestañas de Estadísticas, Registros
  (por `SummaryHeaderStack`) y el mes del Flujo de caja. Con `HeroHeader`, la fila de arriba medía lo que la columna del
  período (flechas, píldora y días: ~55 pt) y la cifra quedaba ~40 pt por debajo del rótulo; `HeroClaroRows` alinea el
  rótulo con el texto de la píldora y pone la cifra pegada al rótulo, al lado del período si cabe. El «?» sale solo con
  «Mostrar ayudas», como el del Panel, y su hoja explica la MISMA magnitud que el rótulo (`HeroClaroLogic.topic(for:)`).
  Pin: `HeroClaroLogicTests` (lógica, cableado y los 16 idiomas). El Panel sigue con `HeroMonthView`, sin tocar.
  **Desde el 20-nov-2026 (hero limpio, decisión de Jürgen) las cuatro pestañas de Estadísticas y Registros montan UN
  hero, `StatsHeroView`**: rótulo con «?», cifra, e ingresos y gastos con sus flechas, sin escribir «Ingresos»/«Gastos»
  encima y sin línea debajo (recuento, «Sigue así», variación). La cifra es «Tu dinero hoy» (`StatsMoneyTodayLogic`, las
  piezas del Panel) salvo en los estados de un lado. ⇒ algo nuevo del hero de Estadísticas va en `StatsHeroView`, no en
  una pestaña, y una línea más bajo la cifra se pregunta: Jürgen las quitó. Pin: `YalaTests/HeroEstadisticasLimpio/`.
- **Con poco ALTO, la cabecera de resumen se compacta: `SummaryHeaderStack(period:caption:figure:detail:)`**
  (`Views/Shared/SummaryHeaderStack.swift`, 2026-10-01). La usan Registros (y con ella Estadísticas › Registros) y
  Estadísticas › Resumen. Con alto suficiente pinta el `HeroHeader` (desde el 2026-10-04; antes, una pila centrada);
  con poco alto, el rótulo baja bajo la cifra y prueba, de la primera que quepa a lo ancho: banda (cifra | período y detalle), período al lado de la cifra,
  detalle en una fila, la pila; las cuatro con 4 pt de margen vertical. Dos cosas medidas que no son obvias:
  - **«Poco alto» es el alto del contenedor CONTANDO las barras que se le superponen** (`measuresShortContainer`:
    tamaño + márgenes de seguridad, umbral `DS.Adaptive.shortContainerMaxHeight` = 500). El alto visible a secas no
    vale: en un SE vertical, bajo el título grande y los chips de Estadísticas, ya baja de 420 y compactaba el
    vertical. Girados quedan ≤ ~440; en vertical, ≥ ~615.
  - **En la banda el período va a la derecha, no encima de la cifra**: encima, la columna izquierda volvía a tener tres
    filas y la primera fila de Registros seguía bajo la barra en el SE girado (empezaba 47 pt por debajo).
  Test: `IPhoneLandscapeUITests#test_shortHeight_*` (por UDID en SE y Pro Max) + `YalaTests/ShortContainerHeightTests`.
- **Estadísticas › Registros abre el registro en un panel, no en un split** (`DetailContainerView.recordsContent`):
  el chip vive dentro de la pila de Estadísticas. Lista y panel lado a lado con dos anchos de iPhone; si no caben, el
  panel tapa la lista (`ZStackLayout`, la lista sigue montada) y su X la devuelve; al pasar a compacta con uno
  abierto, la hoja de siempre. El panel es `TransactionDetailSheet(presentation: .pane)`: cabecera propia con X y
  Editar, porque un `.toolbar` o el título inline ahí dentro cambiarían la barra de Estadísticas.
  **Con la vista calendario en ventana ancha no hay panel** (decisión 66 de 2.3, la de Registros): la página va a una
  columna, el calendario a ancho legible y lo abierto se cierra sin sacar hoja (`RecordsOpenRecordOnNarrowing`).
- **Estadísticas › Registros es IDÉNTICA a la pestaña Registros (Jürgen, 2026-11-17).** Las dos montan
  `RecordsSharedList` (`Views/Records/Compartida/`), la única entrada a `RecordsTabView`: chips rápidos con
  Lista/Calendario, filas, agrupación, calendario, selección, «···» y tinte (sin buscador desde el 20-nov). Sustituye a «Estadísticas
  no lleva chips rápidos» (decisión 15 de 2.3, F2) y a «el buscador solo en Registros» (decisión 14). ⇒ **algo nuevo de la
  lista va en la pieza compartida, no en un anfitrión, y no se le añaden llaves por pantalla**: así divergieron. Cada
  anfitrión decide solo lo de alrededor (columna o panel, avatar, «Seleccionar» con icono en la columna del iPad). Pin:
  `YalaTests/RegistrosEstadisticasIguales/`, `YalaUITests/RegistrosEstadisticasIguales/RegistrosEstadisticasIgualesUITests`.

## iPhone Duo (SDK 27.1, medido el 2026-10-24 en el simulador)

- **Un ancho medido con `onGeometryChange` no puede fijar el ancho de un HERMANO dentro de lo que se mide.** En
  `ZStack(alignment: .leading) { carril; relleno.frame(width: medido × ratio) }` el relleno al 100 % hace que el
  `ZStack` no baje de la medida anterior: la barra crece y no encoge nunca. Al plegar o girar el Duo, «Entradas y
  salidas» quedaba más ancha que la pantalla y descentraba a sus vecinas (el iPhone girado y el iPad lo tenían
  igual). ⇒ **el relleno va en `.overlay(alignment: .leading)` del carril**, y lo que se mide es el carril. Igual con un
  `HStack` de segmentos a porcentaje: se mide un `Color.clear` flexible y los segmentos van en su overlay (las barras
  segmentadas de las tortas). `GeometryReader` no tiene el problema: toma el tamaño propuesto.
- **Barras verticales.** Pasan solos a la barra vertical los botones con icono (`YalaToolbarButton`, `YalaSaveButton`
  y un `Button` con `Image`). No pasan: los de solo texto y los de vista propia, que se quedan en una barra horizontal
  arriba. Uno de vista propia sin título arriba (la bandeja del Panel) se pintó **flotando abajo, encima del
  contenido**, en el primer arranque: va con `.joinsVerticalBar()` (`ToolbarVerticalBar.swift`).
- **Opción 2 de Jürgen (2026-10-24), en el Duo cerrado: los botones de la página van en la barra vertical y, si no
  caben, ceden las pestañas.** El avatar (`ProfileToolbarItem`) lleva `.joinsVerticalBar` desde el propio componente,
  así ninguna página se queda con el avatar arriba. Y cada página de pestaña lleva `.prefersToolbarItemsInVerticalBar()`
  **dentro de su pila, junto a su `.toolbar`**: puesto en la `TabView` o en el contenido de cada `Tab` no hace nada
  (medido). **Desde el 2026-10-30 (card a5kf) también en el Duo abierto en horizontal y a medio plegar**, sin condición
  de ancho: las dos cosas solo actúan donde hay barra vertical. Abierto, con siete pestañas, el avatar se quedaba
  arriba en una franja propia que le quitaba alto a la página; ahora las pestañas del Panel se pliegan a un botón y
  bandeja, Filtros, Configurar y avatar caben. En las páginas con lista y detalle (Grupos, Registros, Planificación) el
  avatar va en la barra de la columna de lista, que el sistema deja horizontal: ahí no cambia. **No lo ates al ancho**:
  la condición de ancho compacto era lo que dejaba la franja. El iPad no tiene barra vertical (27.0 ni con el SDK 27.1:
  es del Duo), y su barra lateral es la de pestañas. Una página de pestaña nueva lleva el modificador; un botón de
  barra de vista propia nuevo, `.joinsVerticalBar`.
- **Un botón de barra de solo texto que ya está en el menú de la página se retira con `.hiddenInVerticalBar()`**
  («Seleccionar» de Registros). Darle icono cambiaría el iPhone (su barra horizontal prefiere el icono: «Cancelar»
  sería una ✕), y `.axisBehavior(.horizontalOnly)` no basta: la barra del título grande es horizontal y lo deja ahí.
  `\.toolbarVerticalEdge` (iOS 27.1) es el borde de la barra: medido, `.trailing` en el Duo cerrado y `nil` en el
  iPhone, en el Duo abierto en vertical y en la columna de la lista del Duo abierto en horizontal, que van en
  horizontal. Los «Cancelar / Hecho» de las hojas se quedan arriba, decidido.
- **Ancho (regla A, 2026-10-24): nada de lo que se desplaza pasa por detrás de la barra vertical; bajo ella, solo el
  fondo.** Es la regla de Apple (`app-resizability`). Un `ScrollView` horizontal pinta hasta el borde físico aunque su
  página acabe antes: las cuentas y los chips del Panel y las tarjetas del Welcome llegaban por detrás de la barra y los
  widgets no. `scrollViewGlassEdges` lleva `.staysOutOfVerticalBar()`, que recorta el scroll de la página en su propio
  borde por el lado de la barra. **No leas el
  inset de un `GeometryProxy` para esto**: es el del espacio ofrecido y el recorte quedaba 84 pt más adentro (el marco
  del scroll ya acaba en el borde seguro). La alternativa B (la página por debajo del cristal) está en capturas en
  `qa/evidencia-duo-cerrado-20261024/`: tapa «Todo el tiempo», importes y botones.
- **Un carrusel horizontal no se corta en seco contra la barra: se funde (Jürgen, 2026-10-25).** El tajo recto hacía
  que la barra pareciera una pieza aparte. Todo `ScrollView(.horizontal)` lleva `.fadesTowardVerticalBar()`: se
  desvanece en sus últimos 32 pt y acaba justo en el borde de la barra, y solo mientras queda contenido por ver hacia
  ella. Va **en el carrusel, no en la página**, porque un fundido de página borraría también el borde de lo que no se
  mueve (la tarjeta de Saldo). Un carrusel de páginas a todo el ancho (`containerRelativeFrame`) lleva
  `fadeWidth: DS.Spacing.lg`: se funde solo en el margen y la página visible conserva su borde. Lee el borde de la
  página que publica `staysOutOfVerticalBar`; fuera de una de esas páginas, y sin barra, no hace nada. Un carrusel
  nuevo lo lleva.
- **Dos excepciones a la regla A, decididas por Jürgen el 2026-10-25 sobre capturas: `.extendsUnderVerticalBar()`.**
  La vista ocupa también la columna de la barra y se centra en la pantalla entera. (1) Las pantallas con logo del
  Welcome (`WelcomeFlowScreen`: Hero y puertas). (2) La lista de Ajustes (`ProfileView`): al desplazar, las filas
  pasan bajo la hora y la X, y lo eligió viéndolo. Los selectores del Welcome (`WelcomeFormScreen`) **no**: vio las
  dos y prefirió el ancho seguro, con el «‹» en la barra. Fuera de estas, la regla A sin excepciones: una pantalla
  nueva que la quiera saltar se pregunta.
- **El «‹» del Welcome es un botón de barra del sistema** (`welcomeBackButton`): en el iPhone es el círculo de cristal
  de toda la app y en el Duo cerrado pasa a la barra vertical. Las pantallas de formulario reservan el alto con la barra
  de navegación, no con un hueco fijo (`WelcomeFormLayout.topInset`). **Dentro del cover del Welcome la pila es UNA,
  montada por encima de los pasos (`welcomeNavigationHost()`), y un paso nunca abre la suya** (card feer, 2026-10-28):
  con una pila por pantalla, cambiar de paso quitaba una pila de UIKit y ponía otra, y la que salía desaparecía en un
  fotograma —sin fundirse— mientras la nueva, en el iPhone, crecía desde la esquina con negro alrededor. Fuera del host
  (`FullModeActivationView`, que intercala pantallas con pila propia) `welcomeBackButton` sigue montando la suya. Lo fija
  `WelcomeCoverContentLogicTests` (`noStepOfTheCoverOwnsAStack`).
- **`.navigationBarBackButtonHidden(_:)` por fuera manda sobre el `swipeBack()` de la pantalla de dentro.** Ajustes
  lo ponía en `false` para todas sus pantallas y las trece que pintan su propio «‹» enseñaban dos (en la barra vertical
  del Duo se veían uno encima del otro). `ProfileView.paintsOwnBackButton(_:)` dice cuáles; una pantalla de Ajustes
  nueva se añade ahí (el `switch` no tiene `default`).
- **En la barra vertical cabe poco, y lo que no cabe va al menú «···» solo si tiene título**: un botón de solo icono
  que desborda **desaparece**. Medido en el Panel abierto en horizontal (siete pestañas: cabe un botón y «···»):
  Filtros, que era un `Image`, se esfumó. ⇒ un botón que pueda desbordar lleva `Label(título, systemImage:)` (en una
  barra se ve solo el icono, como antes) y su prioridad: `.overflowsLast()` para lo que lleva contador o no puede ir al
  menú (una vista propia no tiene cómo pintarse ahí), `.overflowsFirst()` para el ajuste que menos se toca.
- **El pliegue es una región reservada `division` (iOS 27.1), y el sistema la da por INACTIVA en una vista que no la
  cruza de arriba abajo**: el contenido de un scroll la recibía inactiva casi siempre. ⇒ se mide en la raíz de la
  escena (`publishesVerticalFold()`, en `YalaApp.rootView`) y cada contenedor la traduce a su espacio con
  `.readsVerticalFold($fold)`. **Solo está activa a medio plegar**; abierto en plano, inactiva, y las columnas vuelven
  a mitades. Con el pliegue activo, `PairedColumnsLayout`, `HeaderBandLayout` y los pares del Panel
  (`foldAwarePairLayout`) ponen una columna a cada lado si las dos siguen midiendo 320, y `ListDetailSplit` separa
  lista y detalle sobre él (`DS.Adaptive.listColumnIdealWidth`). Un pliegue horizontal (abierto en vertical) no separa
  columnas: lo cruza el scroll.
- **El Duo abierto en vertical mide 669 pt: ancho regular, pero no caben dos columnas de iPhone.** Por eso la página con
  lista y detalle se pliega a la pila (`foldsListDetailWhenColumnsDontFit()`, arriba).
- **En el Duo cerrado (678 pt de alto, como un SE) una pantalla que reparte el alto con `Spacer` sin scroll se corta**:
  el titular del Welcome salía «Tus finanzas person…». `WelcomeFlowScreen` lleva el molde del scroll con alto mínimo.
- **Conducir el simulador del Duo**: `axe` lee el árbol pero sus toques no llegan (ni cerrado ni girado); XcodeBuildMCP
  igual. Lo que funciona es hacer clic en la pantalla del Duo dentro de Device Hub. Las posturas (cerrado, medio
  plegado, abierto, girar) son botones de Device Hub, sin `simctl`.

## Teclado, puntero, menús contextuales y soltar (2026-09-30)

- **Un atajo de teclado nuevo va en `YalaCommands` y su acción la publica la VENTANA** con `focusedSceneValue`
  (`RootCommandActions` desde `MainTabView`, `RecordCommandActions` desde `RecordsStandaloneView`). No lo cuelgues de
  un singleton: cada ventana del iPad manda sobre sí misma, los números de ⌘1…⌘6 siguen su barra lateral
  (`KeyboardCommandLogic.sectionTabs`) y fuera de la app montada los atajos salen desactivados solos.
- **Un atajo que ABRE algo pregunta primero `RootCommandPerformer.keyboardMayAct`** (sin `shellModalBlocker` y sin
  nada presentado EN ESA VENTANA según `ModalPresentationProbe.isAnythingPresented(in:)`). Un `.commands` dispara
  con una hoja encima, y encender otra presentación con el anchor ocupado es la trampa de las «Presentaciones» de
  arriba.
- **Reusa el camino del dedo**: ⌘N va por el router como el Centro de Control, ⌘⇧N por el FAB de grupos, ⌘K y ⌘,
  por el Panel (`SceneNavigation.pendingKeyboardPanelRequest`), soltar un recibo por `enqueueSharedImage` como la
  extensión de compartir. Así heredan las puertas Pro y de consentimiento sin copiarlas.
- **Un menú contextual nunca ofrece lo que el editor prohíbe** (`RecordContextActionLogic`). Y es más estricto que
  el editor cuando no puede medir lo mismo: el editor habilita Borrar en un registro de grupo huérfano tras un fetch
  al store de grupos; la fila no hace ese fetch, así que el menú no ofrece Borrar ni Duplicar en NINGÚN registro con
  puntero de grupo. En modo selección no hay menú.
- **Lo que un menú o un atajo presenta cuelga del host, no de la lista** (`RecordRowActionsPresenter` en
  `RecordsStandaloneView` y `DetailContainerView`): en el iPad la lista puede estar apartada (`.detailOnly`) y una
  confirmación anclada ahí no tendría dónde salir. Un solo anchor por observable.
- **Un atajo con la tecla de uno del SISTEMA (⌘Z, ⌘C, ⌘V…) no se suma a su grupo: lo sustituye, y solo mientras haga
  falta (medido el 2026-10-20, iOS 27.0, lote decidido 2.2 · 08).** `CommandGroup(after: .undoRedo) { Button(…)
  .keyboardShortcut("z") }` deja dos ⌘Z en el menú principal y, al reconstruirlo, UIKit **cierra la app** con
  `NSInvalidArgumentException: Replacement elements contain duplicates` — también en el iPhone, donde no hay menú a la
  vista: reventaba en cuanto salía el aviso de «Deshacer». Lo cazó un XCUITest, no el build. La salida:
  `if condición { CommandGroup(replacing: .undoRedo) { … } }` (el `if` vale en `Commands`), y fuera de la condición el
  grupo del sistema queda intacto con el deshacer de los campos de texto. Molde: `YalaCommands`, ⌘Z del borrado.
- **Resaltado del puntero = `.pointerHighlight(cornerRadius:)`** con el radio de la pieza (`nil` = cápsula): da la
  forma al resaltado y a la vista previa del menú contextual. En iPhone no hace nada.

## Varias ventanas (2026-10-02)

Desde la fase 4 del carril adaptativo el iPad (y el iPhone Duo abierto) abre varias ventanas de Yala, cada una con su
propia navegación. Lo que cualquier cambio nuevo tiene que respetar:

- **La navegación es de la ventana, no del proceso: `SceneNavigation`** (`Yala/App/Models/SceneNavigation.swift`), una
  por ventana, en el entorno (`@Environment(SceneNavigation.self)`). Pestaña, sub-pestañas, destinos pendientes
  (`pendingGroupID`, `pendingRecordID`…), peticiones de teclado y lo que tapa la ventana (`shellModalBlocker`,
  `isMainTabModalVisible`, `isInboxSheetVisible`). **Un estado de navegación nuevo va ahí, nunca a `SessionState`**:
  en `SessionState` cambiaría la pestaña de todas las ventanas a la vez, que es el bug que esto cerró. Filtros y
  período siguen globales a propósito. El código que no es una vista llega a la ventana que toca con
  `SceneRegistry.shared.routingNavigation` (la que está delante) o recorre `allNavigations` si el cambio es del
  teléfono (un borrado, la shell de solo grupos).
- **Un solo `ContentView` por proceso: el de la ventana LÍDER** (`SceneRegistry.leaderID`, la viva más antigua;
  `WindowRoleView`). Es el shell de proceso —arranque, Welcome, borrados remotos, cierre de sesión, alertas de
  sistema, consumidor `.contentView`— y dos copias duplicarían esos flujos. Las demás ventanas montan
  `FollowerWindowRoot`: sus pestañas y nada del shell. **Un flujo de proceso nuevo va en `ContentView`**, no en una
  vista que pueda montarse dos veces. Si la líder se cierra, asciende la siguiente y monta `ContentView` (splash
  incluido): el mismo camino que el remonte del swap.
- **Un bloqueo nuevo de la matriz del shell se clasifica también en `FollowerWindowGateLogic`**: si es una pregunta
  que hay que contestar en la líder antes de usar Yala, va a `attentionBlockers` (la seguidora enseña «Yala te espera
  en otra ventana» y un botón que trae la líder); si es arranque, a `startingBlockers`; si es una hoja de la líder,
  no se toca (la seguidora sigue operando). La seguidora **desmonta** su contenido en esos estados —tapar no basta:
  una hoja presentada queda por encima de cualquier capa—. Test: `YalaTests/MultiWindowRoutingTests`.
- **El router sella cada intent con su ventana al encolar** (`AppRouter.enqueue`): la que recibió el enlace
  (`WindowURLEntry`), la notificación (`targetScene`), la tecla o el recibo soltado, y si no, la que el usuario tocó
  la última (`WindowTouchObserver` en la sonda de `SceneRoot`, que no reconoce nada y no retrasa ningún toque; la
  notificación de ventana `key` sola no basta entre escenas). Un intent que un manejador encadena va a la ventana que
  lo drenó (`noteFocused` al principio de `handleMainTabIntent`/`handlePanelIntent`). **Un consumidor nuevo pasa SU ventana**: `markReady/markUnready/peekNext/drainNext(…, in:
  navigation.id)` —`.routerConsumer(_:)` ya lo hace—. `in: nil` drena todo y solo lo usan los unit tests del router.
  Un productor nuevo que no venga de un toque marca antes la ventana con `SceneRegistry.shared.noteFocused(_:)`.
  `.contentView` no se sella: va siempre a la líder, y si lo pidió el usuario desde otra ventana
  (`RouterIntent.bringsLeaderForward`), la trae al frente; un aviso de fondo no le quita la ventana a nadie.
- **El cierre de sesión para todas las ventanas menos la que lo lanzó** (`SceneRegistry.signOutDriverID`, del
  PROCESO: la que estaba al frente al entrar en `.working`, o la que lo pidió con `noteSignOutRequested()` si hay red
  por medio, como el borrado de cuenta), porque subir los pendientes exige que nadie escriba más. Si la que lo lanzó se
  cierra, las demás siguen paradas. La seguidora se desmonta; la líder no —cortaría su shell—: la tapa una `UIWindow`
  de nivel alto en su escena (`LeaderSignOutBusyOverlay`), que queda por encima también de sus hojas y se queda el
  teclado. Con una sola ventana que lo lanzó, nada cambia. Los covers terminales (cierre de sesión, forzado de
  actualización, swap de contenedor) salen en todas.
- **Lo que es una vez por proceso no cuelga de `ContentView`**: una ventana que asciende a líder monta otro. El
  arranque tiene guarda de reentrada (`AppBootstrapper.isBootstrapping`), los chequeos de usuario que vuelve corren una
  vez por contenedor (`SceneRegistry.claimBootChecks`) y los de volver a primer plano cuelgan del agregado del proceso
  (`SceneRegistry.appActivations`, contado en `YalaApp.handleScenePhase`, que cuelga de los DOS `WindowGroup` y
  descarta el aviso repetido), no del `scenePhase` de una vista, que es el de SU ventana.
- **Un flag de «tengo una hoja abierta» se baja también al desmontarse** (`MainTabView.onDisappear`,
  `InboxView.onDisappear`): con ventanas que pasan a esperar o ascienden, `onDismiss` no está garantizado, y un flag
  colgado retiene el router el resto de la sesión.
- **«Abrir en una ventana nueva» = `OpenInNewWindowButton(route:)`** (`WindowRoute.group` / `.record`), que solo
  aparece con `supportsMultipleWindows`. La ventana nueva es una Yala completa que ATERRIZA en el destino por el
  mismo camino que un enlace (sus puertas incluidas), no un detalle suelto. Una escena nueva (`WindowGroup` más)
  envuelve su contenido en `SceneRoot` y pasa por `YalaApp.rootView`, o se queda sin navegación, sin registro y con
  las hojas al tamaño del iPhone.
- **La multiventana vive en `Yala/Resources/Info.plist`** (`UIApplicationSupportsMultipleScenes = true` en el
  manifiesto escrito; el generado está apagado en las cuatro configuraciones). Se comprueba con
  `plutil -p <.app>/Info.plist | grep -A1 SupportsMultipleScenes`.
- **XCUITest con dos ventanas: «Apps en pantalla completa»** (`MultiWindowUITests`, iPad Pro 13 por UDID). Las dos se
  distinguen por `app.windows` (incluye la de detrás). Medido el 2026-10-02 en iOS 27.0: con «Apps en ventanas», abrir
  la segunda o arrastrar su barra tumba `backboardd` del simulador (SIGABRT en `MTLSimDevice newTextureWithDescriptor`;
  la app sale con SIGKILL sin culpa suya) en 3 de 4 corridas. Y el iPad RESTAURA las ventanas entre arranques:
  `-uitest-reset` descarta las restauradas (`SceneRegistry`, solo DEBUG).
