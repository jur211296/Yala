---
description: iPhone Duo, teclado, puntero, menús contextuales y varias ventanas.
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
# Diseño · iPhone Duo, teclado y ventanas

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
  lista y detalle se pliega a la pila (`foldsListDetailWhenColumnsDontFit()`, en `layout-adaptativo.md`).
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
- **Reusa el camino del dedo**: ⌘N va por el router como el Centro de Control, ⌘⇧N por el FAB de grupos, ⇧⌘K (Yala IA; ⌘K busca desde el 30-dic-2026) y ⌘,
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
