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

<!-- PARTES:inicio — generado por scripts/reglas_partidas.py, no editar a mano -->

## Las partes (216 reglas en 7 archivos)

> Cada parte se carga sola al tocar un archivo de sus rutas. **Si tu tarea es de un tema cuya parte no
> se ha cargado, ábrela entera con `Read`**: caben sin cortarse. Una cita del tipo «regla «X» de este
> archivo» se busca aquí por su título, y la parte está encima.

### [`diseno/animacion-y-fluidez.md`](diseno/animacion-y-fluidez.md)

Animar dentro de una pestaña, curvas, hápticos, cifras que cambian y filas que entran o se van.

- `ContentView` anula la animación de toda transacción que cruza el `TabView`
- El apagado se queda y se anima caso por caso (decisión 1yhi, opción B, 2026-10-30).
- `disablesAnimations` no lo deshace una transacción anidada.
- El label de un `Menu` no se anima
- `GlassEffectContainer` alrededor de chips que cambian de ancho rompe la animación
- Un cambio que recalcula la pantalla se come la animación que va a la vez
- Un `Text` que cambia de valor con animación se funde con el anterior
- Cómo se mide
- Curvas con nombre en `DS.Animation`
- Siempre por `dsAnimation(_:value:reduceMotion:)` o `reduceMotion ? nil : …`.
- Hápticos, `DS.Haptic`, uno por gesto
- Una cifra que cambia a la vista: `AmountText(…, animatesValue: true)`
- Un selector de cápsula desliza la cápsula
- Un fundido de pantalla entera puede duplicar el árbol de accesibilidad mientras dura
- Filas que entran o se van: `.animatesRowEdits(ids:)`
- Lo que se va dentro de un contenedor animado no puede fundirse si lo de FUERA se mueve por ello (medido en vídeo el 2026-11-02,…
- Una `.transaction { $0.animation = nil }` en la raíz de una hoja no llega a lo que su `NavigationStack` empuja
- Una pieza que cambia de estado en su sitio
- El háptico de «Deshacer» va en quien deshace, no en el botón del aviso
- `onScrollVisibilityChange` avisa de cosas que no son el scroll, y un aviso animado mueve la página entera (medido en vídeo el…
- Se enciende con `Movimiento.activo(reduceMotion:)`, nunca con `reduceMotion` a secas.
- La cifra grande de Estadísticas no se tapa al cambiar de período: espera y rueda (YAL-816, 28-dic-2026).
- En una lista ordenada por importe, la fila lleva su puesto en la identidad
- Lo que entra nace legible, no invisible
- El esqueleto del Panel aguanta hasta que están las cifras
- En Distribución, el cambio de período calcula por tramos
- La cápsula es una sola
- Lo que vuela al guardar es la fila misma
- El final de un resorte de UIKit no es el final del movimiento.
- Dentro de un `ListDetailSplit` plegado, `.navigationTransition(.zoom)` no hace nada

### [`diseno/design-system.md`](diseno/design-system.md)

Liquid Glass, tokens `DS.*`, colores, componentes, fondos de vista y marcas de auditoría.

- `ToolbarSpacer(.fixed, placement: .topBarTrailing)` — placement es OBLIGATORIO.
- `.glassEffect()` para barras flotantes y elementos translúcidos que NO se desplazan.
- Un control DENTRO del contenido que se desplaza lleva superficie sólida, no vidrio (opción B de Jürgen, 5-dic-2026, tirones 2.3.1…
- Si existe API iOS 26 que mejore integración con sistema, USARLA.
- SIEMPRE `DS.Spacing`, `DS.Radius`, `DS.Typography`, `DS.Semantic.*`, `DS.Gradients.*` — NUNCA hardcoded.
- SIEMPRE filas clicables con `Button` + `contentShape(Rectangle())`. **Y el DÓNDE importa: si el label tiene `Spacer()` (u otro…
- Componentes estándar: `YalaPrimaryButton`, `YalaEmptyState`, etc.
- Un botón de TEXTO en la barra es `YalaToolbarTextButton` (Jürgen, 22-nov-2026).
- Un color de la paleta sobre tarjeta blanca NO vale para TEXTO.
- El color del tema tiene TRES tokens, y cada uno para una cosa (lote 12.3, 2026-10-25).
- `Color.contrastingText(for:)` mide con WCAG desde el 2026-11-19
- El claro u oscuro del tema va también en la ventana y en lo presentado (2026-11-19).
- `Color.incomeAmount` es adaptativo desde el 2026-10-25
- En la LISTA de Grupos, lo que debes va en `Color.groupOweAmount` (el rosa de marca desde el 2026-11-03: «el rojo no me encanta…
- Y colorea la excepción, no la norma.
- Jerarquía del Panel: sección `title3` (20) › widget `subheadlineEmphasized` (15) › fila.
- En el tema claro el fondo es gris (`#F4F4F6`) y `.thCard` trae su contorno dentro del relleno (Jürgen, 2026-11-19).
- Un monto en pantalla sale de `AppPreferences.currency` o de `AmountText`: así el ojo lo tapa (decisión 9 de Jürgen, YAL-882,…
- Una pantalla de ajustes es un `YalaSettingsList`
- Editar un movimiento se ve igual en toda la app (Jürgen, 2026-12-28).
- Un flujo por pasos que se hace FUERA de Yala es un `YalaStepGuide`
- Una pantalla de ENTRADA del Welcome es un `WelcomeFormScreen`
- TODA View root, sheet, fullScreenCover NUEVA → `.yalaScreenBackground(_:ignoredEdges:)`.
- NUNCA aplicar `.background(theme.background)`, `.background(.thBackground)` ni default iOS sin background.
- Forms/Lists dentro de sheet → `.scrollContentBackground(.hidden)` MANUAL antes del modifier (el modifier no lo hace automático…
- Regla SSOT (reestructura 2026-06-08)
- Variantes (`YalaBackgroundVariant`) — 4 (`.compact` eliminada):
- El tamaño de una hoja lo decide la VENTANA, no el aparato (2026-09-28).
- Param `ignoredEdges: Edge.Set?`: si `nil`, default `.all`. Para vistas con `safeAreaInset` pasar edges específicos (`[.top]`,…
- OUT: WelcomeFlow/onboarding (`DS.Gradients.heroIndigoBlack` especializado), InboxAlertModal (custom modal Color.black backdrop),…
- Ninguna hoja con fondo gris: el patrón es el de «Configurar panel» (Jürgen, 2026-10-30, card g1uw).
- `GlassSheetModifier.glassSheet()` (`.presentationBackground(.ultraThinMaterial)`) no tiene usos y **no se usa en
- Pattern B
- Pattern Subtle
- `// A11Y-DT:` justifica font size hardcodeado (Dynamic Type).
- `// A11Y-DM:` justifica color hardcodeado (Dark Mode).

### [`diseno/duo-teclado-y-ventanas.md`](diseno/duo-teclado-y-ventanas.md)

iPhone Duo, teclado, puntero, menús contextuales y varias ventanas.

- Un ancho medido con `onGeometryChange` no puede fijar el ancho de un HERMANO dentro de lo que se mide.
- Barras verticales.
- Opción 2 de Jürgen (2026-10-24), en el Duo cerrado: los botones de la página van en la barra vertical y, si no caben, ceden las…
- Un botón de barra de solo texto que ya está en el menú de la página se retira con `.hiddenInVerticalBar()`
- Ancho (regla A, 2026-10-24): nada de lo que se desplaza pasa por detrás de la barra vertical; bajo ella, solo el fondo.
- Un carrusel horizontal no se corta en seco contra la barra: se funde (Jürgen, 2026-10-25).
- Dos excepciones a la regla A, decididas por Jürgen el 2026-10-25 sobre capturas: `.extendsUnderVerticalBar()`.
- El «‹» del Welcome es un botón de barra del sistema
- `.navigationBarBackButtonHidden(_:)` por fuera manda sobre el `swipeBack()` de la pantalla de dentro.
- En la barra vertical cabe poco, y lo que no cabe va al menú «···» solo si tiene título
- El pliegue es una región reservada `division` (iOS 27.1), y el sistema la da por INACTIVA en una vista que no la cruza de arriba…
- El Duo abierto en vertical mide 669 pt: ancho regular, pero no caben dos columnas de iPhone.
- En el Duo cerrado (678 pt de alto, como un SE) una pantalla que reparte el alto con `Spacer` sin scroll se corta
- Conducir el simulador del Duo
- Un atajo de teclado nuevo va en `YalaCommands` y su acción la publica la VENTANA
- Un atajo que ABRE algo pregunta primero `RootCommandPerformer.keyboardMayAct`
- Reusa el camino del dedo
- Un menú contextual nunca ofrece lo que el editor prohíbe
- Lo que un menú o un atajo presenta cuelga del host, no de la lista
- Un atajo con la tecla de uno del SISTEMA (⌘Z, ⌘C, ⌘V…) no se suma a su grupo: lo sustituye, y solo mientras haga falta (medido el…
- Resaltado del puntero = `.pointerHighlight(cornerRadius:)`
- La navegación es de la ventana, no del proceso: `SceneNavigation`
- Un solo `ContentView` por proceso: el de la ventana LÍDER
- Un bloqueo nuevo de la matriz del shell se clasifica también en `FollowerWindowGateLogic`
- El router sella cada intent con su ventana al encolar
- El cierre de sesión para todas las ventanas menos la que lo lanzó
- Lo que es una vez por proceso no cuelga de `ContentView`
- Un flag de «tengo una hoja abierta» se baja también al desmontarse
- «Abrir en una ventana nueva» = `OpenInNewWindowButton(route:)`
- La multiventana vive en `Yala/Resources/Info.plist`
- XCUITest con dos ventanas: «Apps en pantalla completa»

### [`diseno/estado-y-recarga.md`](diseno/estado-y-recarga.md)

Estado, `@Observable`, recarga y recálculo de pantallas, vuelta a primer plano y «Solo grupos».

- `@Observable` SIEMPRE con `@MainActor`. `@State` SIEMPRE `private`.
- NUNCA `Binding(get:set:)` en body — usar `@Binding` + `.onChange()`.
- NUNCA `@AppStorage` dentro de `@Observable` (no triggerea updates).
- Preferir `@Observable` + `@State`/`@Bindable` sobre `ObservableObject`/`@Published`/`@StateObject`.
- Preferencias persistentes → `AppPreferences` inyectado via `@Environment`.
- El contenido de una hoja puede rehacerse SIN cerrarla, y su `@State` nace de cero (medido el 2026-11-04).
- Un singleton que NO es `@Observable` (`CloudAuthService.shared`) leído desde el body no repinta nada al cambiar, y un `@State`…
- Mover un cálculo del body a una propiedad del VM CORTA el live-binding a los `@Model` que ese cálculo leía.
- Corolario en Estadísticas (medido el 2026-10-09): la señal de «datos nuevos» es `DetailContainerViewModel.dataGeneration`, no…
- Una página montada pero OCULTA no recalcula: apunta y lo hace al aparecer (tirones 2.3.1, 5-dic-2026).
- Una página de pestaña no lee la pestaña elegida en su `body` (tirones 2.3.1 · 8, 6-dic-2026).
- La lista de Registros no calcula sus meses en el `body`, y su entrada filtra por tramos (tirones 2.3.1 · 3, 5-dic-2026).
- Volver al Panel ya no recarga por costumbre: recarga si cambió su firma (2026-11-04, card zpgm).
- Entrar en Estadísticas no calcula en el `onAppear`, y solo calcula si cambió su firma (2026-11-11, G1 de la decisión 28).
- Las tres pestañas de Estadísticas comparan con el período anterior HASTA HOY (decisión 29 de la revisión 2.3, 2026-11-12).
- La curva de saldo de Tendencias solo sigue al filtro de cuentas, aquí y en Yala web (Jürgen, 29-dic-2026, YAL-829).
- Una gráfica nueva dice su conclusión con cifras y publica su descripción de iOS (decisión 26 de la revisión 2.3, 2026-11-12).
- Lo que baja la nube con la app delante recarga en el acto (2026-11-13, card c8i9).
- Un `onChange(of:)` sobre un `@Observable` puede DORMIRSE tras volver a primer plano, y el que recalcula una pantalla no puede…
- La vuelta a `.active` de una pantalla con freno pasa por `ForegroundResume.whenApplicationActive` (2026-11-04, card n34p).
- «Solo grupos» tiene dos orígenes desde el 2026-10-26 (card p0iu), y la shell los lee juntos.

### [`diseno/gotchas-de-vistas.md`](diseno/gotchas-de-vistas.md)

Trampas medidas de SwiftUI: listas, scroll, teclado, texto grande, accesibilidad y arranque de vistas.

- Con Primeros pasos a medias el Panel es progresivo y nada enseña consejos (acuerdo de Jürgen del 19-nov-2026).
- Una foto que la persona elige entra por `PhotoIntake`, nunca por `UIImage(data:)` (medido el 2026-11-12, YALA-IOS-B).
- Una capa encima de una página de pestaña NO tapa las barras de UIKit, y el marco de un botón de la barra no está en coordenadas…
- Un `Picker` segmentado NO pasa su título a accesibilidad; uno `.menu` con `.labelsHidden()` sí (medido el 2026-11-10, iOS 27.2,…
- Un freno «solo con la app activa» que DESCARTA la petición deja la pantalla sin cargar en el arranque del iPad (medido el…
- Un `.frame(height:)` no recorta: lo que no cabe se pinta centrado encima de sus vecinos (22-dic-2026, build 7).
- Dos botones en la MISMA fila de una `List` llevan cada uno estilo propio (`.plain`, `.borderless`), nunca el automático (medido…
- Un botón dentro de la etiqueta de otro botón no existe para XCUITest ni para VoiceOver, y un botón de fondo (`.background {…
- Un `PasteButton` con un `.onTapGesture` en un PADRE no recibe el dedo (medido el 2026-11-05, iPhone 14, iOS 27.2, QA de Grupos…
- Un `.task` (o un `onAppear`) colgado de un `Group` cuyo contenido es un `if` falso no corre nunca (medido el 2026-10-21, iOS…
- El `onAppear` de un `ViewModifier` puede correr ANTES que el de la vista que lo lleva (medido el 2026-10-17, iOS 27.0, lote 9).
- `.allowsHitTesting(false)` en un fondo dentro de la etiqueta de un `Button` deja esa zona sin toque, aunque el contenedor lleve…
- Un `.overlay` colgado DESPUÉS de `.glassEffect` no se ve: el cristal lo tapa (medido el 2026-10-17, iOS 27.0).
- Un `DragGesture` en el contenido de un `ScrollView` vertical le quita el arrastre al scroll, también con `.simultaneousGesture`…
- Cancelar una tarea que crea un `onChange` ANTES de cambiar su valor no la cancela (medido 2026-09-30).
- Un `guard` que CALLA el arranque en una fase transitoria necesita quien lo retome cuando la fase pasa (card 7e60, 2026-10-28).
- El cambio de almacén en caliente deja vivo lo que no cuelga de la jerarquía, y cerraba Yala por dos sitios (card 7e60, medido en…
- Un destino del Welcome sobrevive al borrado del cierre de sesión, a propósito, así que cada cierre decide el suyo (card 7e60,…
- Una decisión del arranque que lea el eje de sesión NO puede tomarse en el splash (medido el 2026-10-19).
- Una fila que recibe un `@Model` no lo lee si ya está borrado (card f8rj, crash de TestFlight 2.2 (2), iOS 27.2).
- En una página de pestaña, el scroll es la raíz de su `NavigationStack`: nada encima de él en un `VStack` (medido en vídeo el…
- En una página de pestaña, el buscador va en `.navigationBarDrawer(displayMode: .always)`, nunca `.automatic` (medido el…
- Desplazar por id a una vista de un `ForEach` usa la identidad del `ForEach`, no un `.id(...)` puesto dentro (medido el…
- `ScrollViewProxy.scrollTo` hacia algo lejano de un `LazyVStack` se queda corto (medido el 2026-11-12, iOS 27.2, separador de mes…
- `containerRelativeFrame(.horizontal)` en `ScrollView(.vertical)` con `.contentMargins`
- `YalaFormatter` no auto-refresca prefs
- Anidar dos hijos de un `HStack` en otro `HStack` NO es neutro cuando la fila va justa (medido 2026-09-28).
- Una pantalla que reparte su alto con `Spacer`s y no tiene scroll no cabe en un iPhone SE (medido 2026-09-28).
- En el iPad, `.keyboardType(.decimalPad)` abre un teclado numérico FLOTANTE en un globo encima del contenido, además del acoplado…
- Los botones fijos debajo de un scroll van en `.safeAreaBar(edge: .bottom)`, no en `.safeAreaInset` (barrido final 2.2,…
- Una fila concepto-importe a tamaños de accesibilidad baja el importe a su propia línea; nunca lo corta ni lo parte.
- Un modificador que se pone o se quita según un estado rehace la vista que envuelve, y le borra lo que se estaba escribiendo…
- `AmountText` encoge hasta 0,3 con texto de accesibilidad (0,7 a tamaño normal) y `YalaPrimaryButton` crece desde 50 pt (lote L28,…
- Una etiqueta de VoiceOver en un contenedor tapa la cifra de dentro.
- Cambiar el `foregroundStyle` de un `TextField` mientras tiene el foco no se ve hasta que lo pierde (medido el 2026-11-01, iOS…
- Un `TextField` de SwiftUI que se reformatea mientras se escribe perdía teclas con la app trabada, por dos vías (medido con la…
- `.fixedSize()` en un control ensancha la columna ENTERA cuando el control no cabe (medido 2026-09-28).
- `.dynamicTypeSize(...)` dentro del `body` NO topa una fuente `.system(size: X)` con `X` un `@ScaledMetric` (medido 2026-09-28).
- Una cadena larga de `onChange` puede compilar en local y no en el CI (medido 2026-09-29 con Xcode 26.6 en el CI; desde el…
- Forms con `TextField`/`TextEditor`/`SecureField`
- Swift Charts `.annotation { }` NO propaga environment objects `@Observable`
- Un `Menu` no pasa de unos 518 pt de alto en ningún iPhone

### [`diseno/layout-adaptativo.md`](diseno/layout-adaptativo.md)

iPad e iPhone apaisado: raíz, lista-detalle, rejillas en pares y cabeceras.

- La raíz MONTA las seis páginas desde el primer arranque y en la barra de pestañas OCULTA las que no tocan — nunca la seleccionada.
- En vertical el iPad pinta pestañas arriba y en horizontal barra lateral
- El iPhone también gira (2026-10-01)
- Lista y detalle = `ListDetailSplit`
- La columna de lista de un `ListDetailSplit` no admite título grande (medido el 2026-11-12, iPad Pro 13, iOS 27.2, decisión 67 de…
- Un `navigationDestination` de la columna de lista presenta en la de detalle
- Y lo que eso presenta no puede empujar nada por su cuenta si la columna de detalle no lleva su `NavigationStack`
- Lo que se abre en la columna de detalle lleva `.id(<identidad de lo abierto>)`
- El `horizontalSizeClass` se lee FUERA del split
- Lo abierto vive fuera del split
- El detalle de registro es hoja en compacta y columna en regular
- Ancho legible: `DS.Adaptive.readableWidth` (700) en el contenido de una columna de detalle. **Desde el 2026-11-10
- Una `List` con `contentMargins` propios, en la columna de detalle, arranca pegada a la columna de lista
- La lista se aparta sola cuando lo abierto no cabe legible a su lado
- Con texto de accesibilidad la columna se ensancha y, donde no caben dos, la página se pliega (2026-10-01; con cualquier texto…
- Un detalle que en compacta se empuja y en ancha va en columna
- Ajustes, dentro de su hoja: en compacta la `NavigationStack(path:)` de siempre; en ancha, `ListDetailSplit` con una…
- Más se monta 50 ms después de que la barra se arme al estrechar (`RootTabLayoutLogic.mountsMoreTab`, 2026-12-16, card YAL-484).
- La pila del detalle de Ajustes es `NavigationPath`, no `[ProfileDestination]`
- Estrechar y ensanchar la ventana se prueba en XCUITest
- Yala IA junto a los datos NO es un `.inspector`
- Una lista de tarjetas que en ancha va en pares es un `PairedCardsStack`
- Pares, nunca tres columnas
- Dos columnas solo si caben dos de 320
- La cabecera del Panel es un `HeaderBandLayout`
- Lo que va dentro de media columna decide por su ancho, no por el size class.
- Una gráfica de alto fijo que deba aprovechar un iPhone grande va dentro de `AdaptiveChartHeight(base:)`
- Un widget solo en su fila ocupa la fila entera solo si sabe repartir su contenido
- Un hero (la cabecera con la cifra grande de una página) es un `HeroHeader`
- Una cifra de cabecera fuera del Panel lleva el hero CLARO: `HeroClaroHeader(label:period:figure:detail:)`, con `HeroInfoButton`…
- La cifra grande se elige una vez y vale en el Panel, Estadísticas y Registros (opción C de Jürgen, 27-dic-2026, YAL-24; sustituye…
- Con poco ALTO, la cabecera de resumen se compacta: `SummaryHeaderStack(period:caption:figure:detail:)`
- Estadísticas › Registros abre el registro en un panel, no en un split
- Estadísticas › Registros es IDÉNTICA a la pestaña Registros (Jürgen, 2026-11-17).

### [`diseno/presentaciones.md`](diseno/presentaciones.md)

Hojas, covers, alertas, diálogos y la matriz que decide cuándo se presentan.

- `.sheet(isPresented:)` con el contenido sacado de OTRO `@State` sale VACÍA si el `body` no lee ese estado fuera del cierre…
- Una hoja que reescribe el registro que tiene abierto un editor deja al editor con datos viejos, y su «Guardar» los vuelve a…
- Una hoja pedida por una vista recién montada tras una reconstrucción (`.id(...)` de `ContentView`) puede llegar con las hojas del…
- Un empuje con `navigationDestination(item:)` pedido en el PRIMER `onAppear` de una vista que se está montando por un cambio de…
- Pasar de un `fullScreenCover` a otro del mismo anchor deja ~0,6 s de negro, y la cura —un solo cover que cambia de contenido— se…
- Un `.confirmationDialog` colgado de un BOTÓN no pinta el `Button(role: .cancel)` en iOS 26 (medido el 2026-10-04, iPhone 17 Pro,…
- Una hoja colgada del contenido RAÍZ de una `NavigationStack` se reconstruye desde cero al cambiar el tamaño del texto, sin…
- Una `.alert` colgada de la RAÍZ de una `NavigationStack` no sale si hay una pantalla empujada encima, aunque una `.sheet` colgada…
- Cambiar por código la `selection` de `.presentationDetents(_:selection:)` NO movió la hoja (medido 2026-10-04, simulador iOS…
- `.presentationBackground(<material>)` como ESTILO impide presentar la hoja cuando la pide otra hoja que ya está sobre una hoja…
- Presentaciones (sheet/fullScreenCover) — 4 reglas del bug "toolbar muerta" (TestFlight 2.0.5):
- El `onDismiss` de un cover lee los `@Binding` que tenía AL PRESENTARSE (medido el 2026-11-14 en el iPhone 14, card c8i9).
- Un flag de presentación que además es BLOCKER de la matriz de readiness convierte «la presentación no montó» en un brick de toda…
- Y cuando el aviso que brickea es un `.alert`, la salida medida (2026-09-14) es: condición viva como blocker + sonda a UIKit +…
- Y la otra mitad de la matriz: meter un flag en `ShellReadinessState` protege a los DEMÁS de presentar debajo, no protege a ESA…
- Liberar la matriz dentro de un `onChange` puede perder el drenaje: el `markReady` va una vuelta del main actor después (medido el…
- Y al revés: lo que el manejador de un drenaje ENCIENDE tiene que bloquear en esa misma vuelta, no en la del observador (medido el…
- El orden ENTRE consumidores lo da la cola, no quién drena antes (2026-10-30, ticket…
- El botón destacado de un `.alert` (`.keyboardShortcut(.defaultAction)`) toma el RELLENO del `AccentColor` del catálogo y el TEXTO…
- El molde del ancla propia (`content.background { Color.clear.alert(…).tint(…) }`) NO vale para los avisos de…
- En un `.alert`, el botón con `role: .cancel` va SIEMPRE al final, y sin ninguno SwiftUI añade un «Cancelar» propio que cierra sin…
- El `actions` builder de un `.alert` NO admite un label dependiente del `@State`, y lo que rompe no es la alerta: es la app.

<!-- PARTES:fin -->
