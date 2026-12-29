---
description: Animar dentro de una pestaña, curvas, hápticos, cifras que cambian y filas que entran o se van.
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
# Diseño · Animación y fluidez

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
- **Un selector de cápsula desliza la cápsula** (molde `GenericSegmentedPill`, una sola cápsula que se mueve;
  `TransactionTypeSelectorView`, `matchedGeometryEffect`), y su animación va en el propio selector, no en lo que cambia debajo.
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

## Movimiento expresivo: la opción C (YAL-29 y YAL-790, 2026-12-28)

Vive en `Yala/App/DesignSystem/Movimiento/`: resortes y tiempos en `Movimiento`, y una pieza por momento. Lo nuevo de C usa
esas curvas; lo demás sigue con `DS.Animation`.

- **Se enciende con `Movimiento.activo(reduceMotion:)`, nunca con `reduceMotion` a secas.** Con Reducir movimiento la
  pantalla queda como antes de C. En las pruebas de interfaz también, para no frenarlas: la que mire el movimiento lanza con
  `-uitest-movimiento`.
- **La cifra grande de Estadísticas no se tapa al cambiar de período: espera y rueda (YAL-816, 28-dic-2026).** Con el
  esqueleto la cifra se rehace, y una rehecha no rueda. Si la última pasada fue larga (0,6 s) o no hay movimiento, la de antes
  espera atenuada y callada para VoiceOver (`RelevoDePeriodo`, `.cifraEnEspera`), y «Tu dinero hoy» se calcula al ACABAR la
  pasada: en medio, el hilo ocupado paraba la rueda a medio giro. Lo que no rueda (la nota de salud) sí se tapa, con su propia
  señal: `statsHeroFiguresPending`. ⇒ una pieza nueva del hero usa `statsHeroCifras`; una que no ruede, la otra.
- **En una lista ordenada por importe, la fila lleva su puesto en la identidad** (`RelevoDeFilas.conPuesto` + la transición
  `relevoDeFila`). La que cambia de puesto se reemplaza: sale en el acto y entra la nueva. Con la identidad solo por id, dos
  filas se cruzan de camino y sus nombres quedan uno encima del otro. Tampoco se anima el contenedor de las filas.
- **Lo que entra nace legible, no invisible** (`relevoDeFila`, opacidad 0,4). El cálculo que sigue ocupa el hilo principal,
  y lo que naciera en cero dejaba la lista vacía ese rato (medido en vídeo: ~0,5 s).
- **El esqueleto del Panel aguanta hasta que están las cifras** (`EntradaPanel`, tope de 0,5 s) y se va mientras entra la
  cascada. Al quitarlo con `isReady`, el primer cálculo dejaba la pantalla vacía bajo el saldo unas 4 décimas.
- **En Distribución, el cambio de período calcula por tramos** (`cambiaDePeriodoConMovimiento`): de una vez congelaba las
  ruedas a medio giro. Las demás páginas siguen de una vez.
- **La cápsula es una sola** (`CapsulaDeSeleccion`): con una por opción, a mitad de camino se transparentaba y el rebote no se
  veía. Contra la pared del carril se encoge; no se sale.
- **Lo que vuela al guardar es la fila misma** (`VueloDelGasto` pinta `FilaUltimoRegistro`): con un dibujo parecido, al llegar
  se veían dos textos. Va en una ventana propia y lo mueve Core Animation, porque al cerrarse la hoja el Panel recalcula en el
  hilo principal y una animación de SwiftUI se pararía a medio camino. Un color con sombra dentro (`.thCard`) no se funde ahí:
  su sombra se transparenta y ensucia lo de debajo; se usa `theme.card`.
- **El final de un resorte de UIKit no es el final del movimiento.** Su `completion` llega ~0,5 s después de que ya se ve
  quieto (medido en vídeo). Lo que tenga que pasar «al llegar» se pide por tiempo, o con un `UIViewPropertyAnimator` de
  duración fija.
- **Dentro de un `ListDetailSplit` plegado, `.navigationTransition(.zoom)` no hace nada** (medido el 2026-12-28, iOS 27.2):
  SwiftUI empuja la pantalla con `preferredTransition` a `nil`. Ponérsela desde el delegado de la pila llega tarde para la
  ida, pero vale para la vuelta. Molde: `.seExpandeAlAbrirse(radio:)` (`AperturaDePresupuesto`), que anima la ida y deja la
  vuelta al zoom del sistema; en ventana ancha no actúa. No lo sustituyas por un `fullScreenCover`: se lleva la barra de
  pestañas.
