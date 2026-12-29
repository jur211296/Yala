---
description: Estado, `@Observable`, recarga y recálculo de pantallas, vuelta a primer plano y «Solo grupos».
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
---
# Diseño · Estado y recarga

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
  opcionales a propósito). **La Comparativa de Reportes también corta en hoy desde el 29-dic-2026 (YAL-829)**, con su
  encabezado (sin `dataEnd`). Las tres llevan `ComparisonModeSelector` sin `dataEnd`. En Tendencias va con
  `.id(sessionState.comparisonMode)`: sin él, 2 de 3 corridas el toque cambiaba la tarjeta y los chips seguían en «el mes
  anterior» (medido en el vídeo del XCUITest; causa sin aislar, Resumen y Distribución no se midieron igual). Pin:
  `Estadisticas23ComparacionHastaHoyTests`, `Estadisticas23ComparacionVoiceOverUITests`.

- **La curva de saldo de Tendencias solo sigue al filtro de cuentas, aquí y en Yala web (Jürgen, 29-dic-2026, YAL-829).**
  Un saldo con etiqueta no es un saldo: con otro filtro puesto la tarjeta avisa «Tu saldo no cambia con este filtro». ⇒ lo
  que dibuje saldo ahí (curva, período anterior, proyección) pasa por `BalanceCurveFilter.onlyAccounts`; los ingresos, los
  gastos y los registros siguen todos los filtros. Pin: `YalaTests/ParidadEstadisticas/`.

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
