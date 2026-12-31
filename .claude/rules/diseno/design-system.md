---
description: Liquid Glass, tokens `DS.*`, colores, componentes, fondos de vista y marcas de auditoría.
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
# Diseño · Design System y fondos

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
- SIEMPRE filas clicables con `Button` + `contentShape(Rectangle())`. **Y el DÓNDE importa: si el label tiene `Spacer()` (u otro hueco no dibujado) y NO lleva fondo relleno, el `contentShape` va DENTRO del label, tras el padding — nunca colgado del `Button`.** Ahí fuera no extiende el área interactiva sobre el hueco: solo responden los glifos de los extremos y **el centro de la fila queda muerto**, para un dedo humano igual que para un tap sintético. Medido el 2026-08-07 en la fila de divisa de `GroupFormView` (mismo elemento, misma `y`, solo cambia la `x`: sobre el glifo abre el selector, al centro no corre ni la acción — el `.sheet` es inocente). Un label con fondo relleno es inmune y no necesita el matiz: `GroupCardView` (`.listRowCard()`) y `MoreView.heroPanelCard` (`.panelCard(small:)`) fueron MEDIDOS con el mismo instrumento (la segunda ya no existe) y responden al tap central. Pin: `YalaUITests/Flows/GroupsSmokeUITests.swift#test_groupFormCurrencyRowOpensSelector` — el tap de XCUITest cae en el centro del frame, que es justo el punto muerto, así que devolver el `contentShape` al `Button` lo pone en rojo (verificado, exit 65).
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
- **En el tema claro el fondo es gris (`#F4F4F6`) y `.thCard` trae su contorno dentro del relleno (Jürgen,
  2026-11-19).** `ThemeSurface` resuelve a la tarjeta con dos sombras (`YalaTheme.surfaceEdge`: borde finísimo de medio
  punto + sombra suave); en los temas oscuros, al color tal cual. Así un chip, campo o botón blanco se despega del fondo
  sin tocar la vista. ⇒ **un fondo `.thCard` seguido de `.clipShape` pierde el contorno**, porque el recorte se lo come:
  en un campo o botón, `.background(.thCard, in: forma)` (molde: la caja de Yala IA). Las tarjetas con modificador
  (`solidCard`, `listRowCard`, `selectableCard`) recortan a propósito y se separan con el gris y su `cardBorder`. El
  color crudo `theme.card` no lleva contorno: en un chip o botón, `.thCard` (molde: `SelectionChip`). Pin:
  `ContrasteModoClaroTests`.
- **Un monto en pantalla sale de `AppPreferences.currency` o de `AmountText`: así el ojo lo tapa (decisión 9 de Jürgen, YAL-882,
  30-dic-2026).** El ojo de «Ocultar montos» tapa toda la app, hojas incluidas, como en Yala web. Un eje con `YalaFormatter` pasa por
  `AmountPrivacy.text(_:hidden:)`; un texto que ya trae el importe (Yala IA, una frase guardada), por `TextoConMontos`; una etiqueta de
  VoiceOver, por `currencyHablada`. Lo que lee otra persona, lo que se está escribiendo y los ejemplos piden `currencySinTapar`: una
  imagen compartida con viñetas no dice nada. Pin: `YalaTests/Paridad3NavegacionBienvenida/` y `OjoTapaTodoUITests`.
- **Una pantalla de ajustes es un `YalaSettingsList`** (`DesignSystem/SettingsList.swift`, 2026-10-02): `List`
  agrupada del sistema, bloque `theme.card` por sección sobre el fondo de siempre, cabecera gris, ayuda en el pie
  del bloque y solo si dice algo que la fila no dice. No vuelvas a la tarjeta por fila con su caption debajo. Tres
  cosas medidas al migrar: (1) **`.secondary`/`.tertiary` dentro de un `Menu` o de un botón de `List` derivan del
  tinte** — el valor de «Idioma de voz» salía en el color de acento; `YalaSettingsRowLabel` usa
  `secondaryLabel`/`tertiaryLabel` fijos. (2) **Con `Toggle(isOn:) { título }` la fila entera es el switch, y tocar
  su título no lo cambia** (como en Ajustes de iOS): un XCUITest que hacía `tap()` sobre el elemento quedó rojo; se
  toca `toggle.switches.firstMatch`. (3) **Un `NavigationLink` en `List` pinta su chevron**: quita el propio o salen
  dos. La lista monta solo las celdas visibles, así que un XCUITest que busca filas baja hasta ellas.

- **Editar un movimiento se ve igual en toda la app (Jürgen, 2026-12-28).** También en la conciliación
  (`ConciliadorEditarFilaSheet`): nombre centrado, monto grande con `AmountCurrencyCapsule`, `SelectionChip` de categoría,
  fecha abajo y «Guardar» ancho, con las piezas de Nuevo registro y la Bandeja; nunca un `Form`. Lo que viene del banco va
  en su sitio como texto, con candado y sin control apagado. Pin: `YalaTests/ConciliadorEditarFila/`.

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

- **Pattern B**: `ZStack { PanelBackgroundView(); content }` manual. Migrado masivamente al modifier (2026-06-08). Residuales aceptados: `PanelView` (tab root complejo con overlays) + las 6 vistas de onboarding/welcome (fondo hero propio, OUT) + la cabecera fija de Reportes (`FinancialReportView`, a propósito). Sanity: `grep -rn "PanelBackgroundView(" Yala/` solo muestra esas + `PanelBackgroundView.swift` (def) + `ViewModifiers.swift` (modifier).
- **Pattern Subtle**: `ZStack { theme.background.ignoresSafeArea(); ...overlays; content }` en success screens (TransactionSuccessView, SubscriptionSuccessView y `MinimalSuccessLayout`, que usan las dos de la Bandeja). Reescribir el ZStack rompería overlays propios (ConfettiView, RadialGradient glow). Semánticamente ES `.subtle`.

## Audit markers
- `// A11Y-DT:` justifica font size hardcodeado (Dynamic Type).
- `// A11Y-DM:` justifica color hardcodeado (Dark Mode).
