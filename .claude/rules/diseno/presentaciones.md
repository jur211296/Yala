---
description: Hojas, covers, alertas, diálogos y la matriz que decide cuándo se presentan.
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
# Diseño · Presentaciones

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

- **En un `.alert`, el botón con `role: .cancel` va SIEMPRE al final, y sin ninguno SwiftUI añade un «Cancelar» propio que
  cierra sin ejecutar nada (medido el 2026-10-19, iPhone 17 Pro, iOS 27.0, en dos avisos).** ⇒ **el orden de una alerta no
  se elige**: si la salida segura tiene que ir primero, hace falta otra presentación (una hoja con fases, molde
  `AppleIDCloseNoticeView`). Con «Exportar · Esperar · Cerrar sesión igualmente» (L20-7) solo caben «Esperar» como
  `.cancel`, que queda último, o los tres sin rol y un «Cancelar» de más. En «Datos no disponibles», quitarle el rol a
  «Seguir esperando» lo subió, pero dejó tres botones, y sus `accessibilityIdentifier` no llegaron al árbol (`""`).
  `.keyboardShortcut(.defaultAction)` en el de cancelar lo rellena pero no lo sube, y con el tinte de la app su texto sale
  ilegible (la regla del botón destacado, arriba).

- **El `actions` builder de un `.alert` NO admite un label dependiente del `@State`, y lo que rompe no es la alerta: es la app.** Medido el 2026-09-06. Al dar título y botón dinámicos a la alerta de invitación de `ContentView` —para que el mismo anchor sirviera a dos avisos distintos— **dejó de completarse el guardado de una transacción**: `TransactionSuccessView` no llegaba a montarse y `dismissTransactionSuccess()` agotaba sus 10 s. El síntoma cae a pantallas que no tienen ninguna relación con la alerta, así que **el diagnóstico por lectura no llega**: hay que bisecar. Aislado con control en las DOS direcciones — `Button(String(localized: "common.ok"))` pasa (×2) · `Button(activeInviteError?.cta ?? …)` falla (×4) — y con el contraste que delimita el alcance: **el TÍTULO dinámico pasa sin problema**, así que la frontera está en el ViewBuilder de `actions`, no en la alerta entera. ⇒ **el texto de los botones de un `.alert` va literal**; si dos avisos comparten anchor, lo que puede variar es el título y el mensaje. Y el corolario de método, que es el caro: un cambio de presentación aparentemente inerte —la alerta estaba OCULTA— puede romper un flujo cualquiera de la app, así que **no basta con correr los XCUITest del área tocada**. Este rojo salió en `QuickActionsFavoritesUITests`, un área que ningún cruce de `codeGlobs` habría señalado como afectada por un cambio en invitaciones de grupo.
