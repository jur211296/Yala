---
description: iPad e iPhone apaisado: raíz, lista-detalle, rejillas en pares y cabeceras.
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
# Diseño · Layout adaptativo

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
  en el iPad Pro 13 unas veces ocupaba la pantalla con lista y ajuste lado a lado y otras medía 810 pt; ya no pasa
  (ticket `ipad-settings-sheet-size-depends-on-where-it-opens`, cerrado el 2026-12-15). Un `PresentationSizing` propio
  que pide `.infinity` no pasa de 810.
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
  la pantalla (en Estadísticas ya lo da `scrollViewGlassEdges`; sumarle otro lo dejaba a 32 pt, medido). Lo usan el Panel,
  Pagos planificados, Grupos, Compartido y el alta del Flujo de caja; Estadísticas y Registros, el hero claro (abajo). No montes otra pila centrada: había cinco heros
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
  encima y sin línea debajo (recuento, «Sigue así», variación). La cifra es la que la
  persona eligió ver en grande (abajo), salvo en los estados de un lado. ⇒ algo nuevo del hero de Estadísticas va en `StatsHeroView`, no en
  una pestaña, y una línea más bajo la cifra se pregunta: Jürgen las quitó. Pin: `YalaTests/HeroEstadisticasLimpio/`.
- **La cifra grande se elige una vez y vale en el Panel, Estadísticas y Registros (opción C de Jürgen, 27-dic-2026,
  YAL-24; sustituye «Estadísticas enseña siempre «Tu dinero hoy»» del 20-nov).** De fábrica «Tu saldo hoy»; las otras,
  «Tu dinero hoy» y «Te queda». Vive en `Logic/CifraGrande/`: `CifraGrandeStore` (la preferencia, que viaja en la cuenta y también manda en la web desde YAL-881),
  `CifraGrandeLogic` (importe, rótulo y marca «≈») y `CifraGrandeRotulo` (el nombre, que es el menú). ⇒ **un hero nuevo
  con la cifra de las cuentas lee de ahí**, nunca fija una. «Te queda» lleva la marca del NETO, no la de sus dos lados.
  «Solo gastos», los chips y las métricas de un lado no la siguen. Pin: `YalaTests/CifraGrande/`.
- **Con poco ALTO, la cabecera de resumen se compacta: `SummaryHeaderStack(period:caption:figure:detail:)`**
  (`Views/Shared/SummaryHeaderStack.swift`, 2026-10-01). La usan Registros (y con ella Estadísticas › Registros) y
  Estadísticas › Resumen. Con alto suficiente pinta el `HeroClaroHeader` (desde el 2026-11-16);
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
