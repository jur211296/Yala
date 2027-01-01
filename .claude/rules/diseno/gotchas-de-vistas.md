---
description: Trampas medidas de SwiftUI: listas, scroll, teclado, texto grande, accesibilidad y arranque de vistas.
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
# Diseño · Gotchas de vistas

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
- **Un `.frame(height:)` no recorta: lo que no cabe se pinta centrado encima de sus vecinos (22-dic-2026, build 7).** La
  ayuda de los widgets metía la vista previa en 280 pt y «Tendencia de saldo» (292, más con «Ver proyectado») pisaba la
  burbuja de la Gota y «Con tus datos». ⇒ una vista previa reserva el alto natural de lo que enseña
  (`WidgetInfoPreviewBox`). Y `sizeThatFits` no ve el desborde de un widget pequeño, que lleva su propio alto fijo de
  192 pt: ese se mira en captura, con texto grande y con el máximo de filas. Pin: `Build7Lote1AyudaWidgetsYAjustesTests`.
  **Una tarjeta pequeña del Panel lleva `.smallCardMinHeight()`, nunca `.frame(height: WidgetSize.smallHeight)`** (YAL-791,
  28-dic-2026): con texto normal mide 192 pt y con texto grande crece con su contenido, a la par de su pareja
  (`PanelWidgetsGrid`). Con texto normal no crece a propósito: el alto ideal de un estado vacío ya pasa de 192. Si su
  contenido no cabe ni ahí, `growsAtNormalText: true` («Necesidades»). Pin: `YalaTests/LotePanelTextoGrande/`.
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
- **`.allowsHitTesting(false)` en un fondo dentro de la etiqueta de un `Button` deja esa zona sin toque, aunque el contenedor
  lleve `.contentShape` (medido el 2026-11-16, iOS 27.2, tarjetas personalizables).** Las miniaturas del editor de diseño
  de tarjeta solo respondían sobre su texto: el toque sobre el dibujo (`CardBackgroundView`) no llegaba al botón. Un fondo
  decorativo no se marca «no tocable»: basta `accessibilityHidden(true)` para que VoiceOver no lo lea. Y una vista que se
  estira (`maxHeight: .infinity`, la tarjeta del carrusel) fija encima de un `ScrollView` se come media pantalla: ahí va
  con `.fixedSize(horizontal: false, vertical: true)`.
- **Un `.overlay` colgado DESPUÉS de `.glassEffect` no se ve: el cristal lo tapa (medido el 2026-10-17, iOS 27.0).** El
  contorno rojo de la cápsula de un filtro oculto estaba en el código y no salía en pantalla. Antes del `.glassEffect`,
  como contenido, sí (`FilterChipView`).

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
  **El título grande de la barra es de una línea y con letra de accesibilidad se corta («Reportes fi…», YAL-816).** Reportes lo
  mide (`ReportTitleLogic`) y, si no cabe, lo pinta como primera pieza del scroll, en las líneas que haga falta, con la barra en
  `.inline` y sin título: su alto queda fijo y no hay umbral en el que rebotar. Las demás páginas con título largo siguen
  con el del sistema.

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

- **`containerRelativeFrame(.horizontal)` en `ScrollView(.vertical)` con `.contentMargins`** → deadlock de layout, splash nunca dismissa, sin crash log. Usar `onGeometryChange`.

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
  sólida) y `EstoLeiDeslizableModifier`. Va junto a la del contenido de una hoja que se rehace sin cerrarse (`estado-y-recarga.md`).

- **`AmountText` encoge hasta 0,3 con texto de accesibilidad (0,7 a tamaño normal) y `YalaPrimaryButton` crece desde 50 pt
  (lote L28, 2026-12-15).** En el reparto de un gasto de grupo la cifra salía «S/….00», y «Ver en registros» sin el pie de
  las letras. No pongas un `.frame(height:)` alrededor de un botón estándar, ni un `.frame(width:)` fijo a un icono SF que
  siga el texto: a AX5 el icono pasa de la caja y pisa el rótulo (`.frame(width: isAccessibilitySize ? nil : 20)`). Y un pie
  con dos botones bajo un `GeometryReader` lleva `.fixedSize(horizontal: false, vertical: true)`: sin eso el `VStack` le
  reparte el alto y corta el segundo. Molde: `MinimalSuccessLayout`. El botón estándar no lleva margen lateral propio: con él
  «Guardar» pasaba a dos líneas y su barra tapaba el chip de fecha.
- **`AmountText` también encoge por ALTO: en una fila de lista, porcentaje y barra van en su propia pila (medido el
  2026-12-30, iOS 27.2, Distribución).** Con importe, porcentaje y barra como tres hermanos del mismo `VStack`, la cifra
  salía al 70 % con ancho de sobra; anidando los dos últimos en otro `VStack`, a su tamaño. Copia la forma de
  `SubcategoryRowView`, no solo sus fuentes.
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

- **Una cadena larga de `onChange` puede compilar en local y no en el CI (medido 2026-09-29 con Xcode 26.6 en el CI; desde
  el 2026-10-18 usa 27.1 y no se ha vuelto a medir).** Cuatro `onChange` más en
  la cadena del `body` de `RecordsStandaloneView` compilaban en local (Xcode 27) y en el CI salieron con «the compiler
  is unable to type-check this expression in reasonable time». Moverlos a un `ViewModifier` propio **no bastó**: ahí,
  cinco `onChange` con cierres de varias líneas volvieron a fallar. Lo que pasa: como mucho **tres modificadores por
  `ViewModifier`** (el molde de los observadores de esa vista) y **cierres de una línea que llaman a una función**.
  Para medirlo en local, con margen: `OTHER_SWIFT_FLAGS='$(inherited) -Xfrontend
  -warn-long-expression-type-checking=20'` y buscar tu fichero en los avisos; lo nuevo debe salir por debajo de lo
  viejo que ya pasa el CI.

- **Forms con `TextField`/`TextEditor`/`SecureField`** (sin `Form`): obligatorio `dismissKeyboardOnTap()` desde el primer commit. **En una `List` (`YalaSettingsList`), no**: su `onTapGesture` se come los toques de las filas y los botones dejan de responder (medido el 2026-11-14 en «Vincular un navegador»: «Continuar» y «Confirmar» muertos; ya lo decía `GroupSettingsView`). Ahí, `.scrollDismissesKeyboard(.interactively)` y el Intro del campo.

- **Swift Charts `.annotation { }` NO propaga environment objects `@Observable`** → el contenido de una annotation de un mark (`BarMark`/`LineMark`/etc.) se hostea fuera del árbol de la vista; una sub-View que lea `@Environment(AppPreferences.self)` (ej. `AmountText`) NO lo resuelve y dispara `SIGTRAP` (`_assertionFailure` en `EnvironmentValues.subscript.getter`) al renderizar — sin crash log claro. Dentro de annotations usar `Text(...)` con el valor YA resuelto del callsite (`appPreferences.currency(...)` desde `self`) o un formatter estático (`YalaFormatter`), NUNCA una sub-View con `@Environment`. **`.chartOverlay { }` SÍ propaga** (ahí `AmountText` funciona, ej. `CashFlowWidget`). Causa del crash del chip Estadísticas en grupos (`8bb5ace8`).

- **Un `Menu` no pasa de unos 518 pt de alto en ningún iPhone** (medido el 2026-12-27 en el SE y en el 17 Pro, iOS 27.2). Lo que sobra queda recortado abajo, y un XCUITest lo da por visible: compara la fila con la lista del menú (`collectionViews`), no con la pantalla. El de período ya está en el tope (diez filas y el subtítulo de «Mi mes»): una fila nueva va dentro de otra que se despliega. Con marca y flecha al lado, un subtítulo de más de unos 24 caracteres pasa a dos líneas. Pin: `CicloDeCobroUITests`.

- **Un `EmptyView()` dentro de `.safeAreaBar(edge: .top)` se queda con toda la pantalla** y empuja la lista al fondo (visto el 2026-12-31 en `ElegirGastoView`, iOS 27.2). Para reservar un sitio que todavía no tiene contenido, un `HStack {}` vacío: mide cero.

- **Con un `.searchable` activo, iOS esconde la barra y sus botones, y un `.badge` de la barra que vuelve a 0 se queda pintado** (medido el 2026-12-31 en `ElegirGastoView`, iOS 27.2). Al escribir desaparecía «Todos los filtros»: lo evita `.searchPresentationToolbarBehavior(.avoidHidingContent)`. Y tras «Limpiar todo» el botón seguía con un «2» rojo: lleva `.id(puestos == 0)`, que lo rehace al llegar a cero.
