//
//  DesignTokens.swift
//  Yala
//
//  Unified Design System tokens for consistent styling across the app.
//  Single source of truth for spacing, radius, opacity, and animation values.
//

import SwiftUI
import UIKit

// MARK: - DS (Design System)

/// Unified Design System namespace.
/// Usage: `DS.Spacing.lg`, `DS.Radius.xl`, `DS.Opacity.glass`
enum DS {

    // MARK: - Spacing

    /// Consistent spacing values for padding, margins, and gaps.
    enum Spacing {
        /// 2pt - Micro gaps, hairline spacing
        static let xxs: CGFloat = 2

        /// 4pt - Tight gaps, icon padding
        static let xs: CGFloat = 4

        /// 8pt - Standard small spacing
        static let sm: CGFloat = 8

        /// 12pt - Medium spacing
        static let md: CGFloat = 12

        /// 16pt - Standard large spacing (default)
        static let lg: CGFloat = 16

        /// 20pt - Extra large spacing
        static let xl: CGFloat = 20

        /// 24pt - Section spacing
        static let xxl: CGFloat = 24

        /// 32pt - Major section dividers
        static let xxxl: CGFloat = 32

        /// 48pt - Page margins, large gaps
        static let xxxxl: CGFloat = 48

        /// 0pt - Explicit zero spacing
        static let none: CGFloat = 0

        /// 100pt - Safe bottom padding for scrollable content
        static let safeBottom: CGFloat = 100

        /// 64pt - Safe area offset for Settings sheets
        static let sheetTop: CGFloat = 64

        /// 52pt - Form/filter leading indentation
        static let formIndent: CGFloat = 52
    }

    // MARK: - Corner Radius

    /// Consistent corner radius values for rounded UI elements.
    enum Radius {
        /// 4pt - Tiny elements, pills
        static let xs: CGFloat = 4

        /// 8pt - Buttons, small cards, chips
        static let sm: CGFloat = 8

        /// 12pt - Cards, inputs, containers
        static let md: CGFloat = 12

        /// 14pt - Record rows, list items
        static let card: CGFloat = 14

        /// 16pt - Sheets, modals
        static let lg: CGFloat = 16

        /// 24pt - Large cards, hero elements
        static let xl: CGFloat = 24

        /// 9999pt - Full capsule/pill shape
        static let full: CGFloat = 9999
    }

    // MARK: - Opacity

    /// Standard opacity values for consistent transparency.
    enum Opacity {
        /// 0.6 - Glassmorphism backgrounds
        static let glass: Double = 0.6

        /// 0.4 - Overlays, scrims
        static let overlay: Double = 0.4

        /// 0.1 - Subtle backgrounds, hover states
        static let subtle: Double = 0.1

        /// 0.5 - Disabled states
        static let disabled: Double = 0.5

        /// 0.05 - Very subtle, borders
        static let faint: Double = 0.05
    }

    // MARK: - Animation

    /// Consistent animation durations for smooth UI transitions.
    enum Animation {
        /// 0.15s - Micro-interactions, button taps
        static let fast: Double = 0.15

        /// 0.25s - Standard transitions
        static let normal: Double = 0.25

        /// 0.4s - Emphasis, modals, sheets
        static let slow: Double = 0.4

        // MARK: Spring Parameters

        /// Spring response time (matches FAB animation)
        static let springResponse: Double = 0.25

        /// Spring damping (matches FAB animation)
        static let springDamping: Double = 0.8

        /// Bouncy spring damping for success states
        static let springBouncy: Double = 0.65

        /// Delay between staggered items
        static let staggerDelay: Double = 0.05

        // MARK: Curvas con nombre (card pjum, 2026-10-31)
        //
        // Una curva por intención, para que la misma cosa se mueva igual en toda la app. Dentro de una pestaña se
        // aplican con `.animation(_:value:)` (o `dsAnimation`), nunca con `withAnimation`: `ContentView` apaga las
        // transacciones que cruzan la `TabView`. Con Reducir movimiento, `nil` (lo resuelve `dsAnimation`).

        /// Cambio de selección: chips, segmentos, píldoras, pestañas internas. Rápida y sin rebote.
        static let selection: SwiftUI.Animation = .snappy(duration: normal)

        /// Algo que aparece o se va dentro de la pantalla: avisos, secciones plegables, flotantes, esqueleto → datos.
        static let appear: SwiftUI.Animation = .easeInOut(duration: normal)

        /// Una cifra que cambia de valor, con `.contentTransition(.numericText(value:))`.
        static let number: SwiftUI.Animation = .snappy(duration: slow)
    }

    // MARK: - Haptic Feedback

    /// Centralized haptic feedback helpers.
    /// Usage: `DS.Haptic.success()`, `DS.Haptic.selection()`
    ///
    /// Mapa (card pjum, 2026-10-31): **selección** → `selection()` (chip, segmento, opción de una lista);
    /// **éxito** → `success()` (guardar, aprobar, confirmar, deshacer que repone); **aviso** → `error()` (validación que
    /// no deja seguir, error al guardar); **borrado** → `warning()` (golpe rígido, al confirmar que se borra). `light()` y
    /// `medium()`, para acciones sin resultado (enviar, empezar a grabar). Uno por gesto: si el ViewModel ya vibra, la
    /// vista no repite. No dependen de Reducir movimiento: los gobierna el ajuste de vibraciones del sistema.
    enum Haptic {
        /// Success feedback - use after completing important actions (save, confirm)
        static func success() {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }

        /// Selection feedback - use for toggle/selection changes
        static func selection() {
            UISelectionFeedbackGenerator().selectionChanged()
        }

        /// Medium impact - use for opening menus, primary actions
        static func medium() {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }

        /// Light impact - use for subtle interactions
        static func light() {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        /// Warning/rigid impact - use for destructive actions (delete)
        static func warning() {
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }

        /// Aviso: algo no se pudo hacer (falta un campo obligatorio, el guardado falló). Notificación `.error`.
        static func error() {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    // MARK: - Colors

    /// Semantic colors for consistent styling.
    /// Use these instead of hardcoded Color.white.opacity() values.
    enum Colors {
        /// Subtle border for cards on dark backgrounds (0.1 opacity white)
        static let borderSubtle = Color.white.opacity(Card.borderOpacity)

        /// Very subtle background for hover/selection states (0.1 opacity white)
        static let backgroundSubtle = Color.white.opacity(Opacity.subtle)

        /// Faint background for very subtle effects (0.05 opacity white)
        static let backgroundFaint = Color.white.opacity(Opacity.faint)

        /// Light mode card borders/strokes (0.05 opacity black)
        static let borderDark = Color.black.opacity(0.05)
    }

    // MARK: - Semantic

    /// Status/state colors for success, warning, error, info states.
    /// Usage: `DS.Semantic.successBackground`, `DS.Semantic.errorForeground`
    enum Semantic {
        // Backgrounds
        static let successBackground = Color.green.opacity(0.15)
        static let warningBackground = Color.orange.opacity(0.15)
        static let errorBackground = Color.red.opacity(0.15)
        static let errorBackgroundSubtle = Color.red.opacity(0.1)
        static let errorBorder = Color.red.opacity(0.2)
        static let infoBackground = Color.blue.opacity(0.1)
        static let neutralBackground = Color.gray.opacity(0.1)
        // Foregrounds
        static let successForeground = Color.green
        static let warningForeground = Color.orange
        static let errorForeground = Color.red
        static let favoriteIcon = Color.yellow
        static let disabledForeground = Color.gray
        static let infoForeground = Color.blue
        static let undoForeground = Color.teal
        static let imageAccent = Color.teal
    }

    // MARK: - Acciones del formulario de registro (UX 2.2 · L2-20)

    /// Las tres acciones del formulario, cada una con su color: ficha rellena e icono blanco encima, sin degradados ni
    /// brillo (decisión de Jürgen, 21-oct). Los tonos son los de la maqueta, oscurecidos para que el blanco dé ≥ 4,5:1
    /// (`UXAudit22Decidido02BLogicTests`).
    enum FormAction {
        /// «Mi parte»: turquesa (#0E7490, 5,4:1).
        static let splitHex = "0E7490"
        /// «Favorito»: naranja (#C2410C, 5,2:1).
        static let favoriteHex = "C2410C"
        /// «Recurrente»: violeta (#6D28D9, 7,1:1).
        static let recurringHex = "6D28D9"

        static let split = Color(hex: splitHex)
        static let favorite = Color(hex: favoriteHex)
        static let recurring = Color(hex: recurringHex)
    }

    // MARK: - Shadow

    /// Pre-configured shadow styles.
    enum Shadow {
        /// Subtle shadow for settings cards and containers
        static let subtle: (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) = (
            .black.opacity(0.04), 12, 0, 6
        )

        /// Small shadow for subtle elevation (cards)
        static let small: (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) = (
            .black.opacity(0.05), 10, 0, 5
        )

        /// Medium shadow for floating elements
        static let medium: (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) = (
            .black.opacity(0.12), 8, 0, 4
        )

        /// Large shadow for modals, FABs
        static let large: (color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) = (
            .black.opacity(0.20), 20, 0, 10
        )
    }

    // MARK: - Gradients

    /// Pre-defined gradient color arrays for consistent branding.
    /// Usage: `LinearGradient(colors: DS.Gradients.proBadge, ...)`
    enum Gradients {
        static let proBadge: [Color] = [.yellow, .orange]
        static let subscription: [Color] = [.orange, .hotPink]
        static let success: [Color] = [.green, .green.opacity(0.85)]
        static let warning: [Color] = [.orange, .red]

        // MARK: Hero gradients (Panel 2.0 — Salud Financiera, Hero IA)

        /// Calm hero gradient — used when the Financial Score ≥ 80.
        /// Reused by P20-04 (Hero base) and P20-05 (Hero IA).
        static let heroCalm: [Color] = [.indigo, .purple]

        /// Neutral hero gradient — used when the Financial Score is 60–79.
        static let heroNeutral: [Color] = [.purple, .hotPink]

        /// Intense hero gradient — used when the Financial Score < 60.
        /// Paired to contrast clearly against `heroNeutral` (pink → deep indigo)
        /// without relying on red/orange (reserved for `warning`).
        static let heroIntense: [Color] = [.hotPink, .indigo]

        /// Indigo→negro vertical — fondo unificado del flow Welcome (Hero + Chooser).
        static let heroIndigoBlack: [Color] = [.electricIndigo, .black]

        /// Theme-aware accent→negro vertical — fondo principal de vistas en los 4
        /// themes translucent (Liquid Glass + Translucent Indigo/Rosa/Teal).
        ///
        /// Estética sobria tipo "estudio fotográfico": top oscurecido (accent
        /// mezclado al 40% con negro) → bottom negro puro. El delta tonal
        /// amplio da profundidad sin saturar el lienzo, permitiendo que la
        /// marca viva en los acentos puntuales de widgets/CTAs (no en el fondo).
        static func themeHero(for theme: YalaTheme) -> [Color] {
            [theme.accent.mix(with: .black, by: 0.4), .black]
        }

        /// Picks the hero gradient for a given 0–100 financial score. `nil`
        /// uses `heroCalm` as a neutral fallback for placeholder/empty states.
        /// Single source of truth for card + detail sheet so thresholds stay
        /// in sync.
        static func heroFor(score: Int?) -> [Color] {
            guard let score else { return heroCalm }
            if score >= 80 { return heroCalm }
            if score >= 60 { return heroNeutral }
            return heroIntense
        }
    }

    // MARK: - Chip Dimensions

    /// Specific dimensions for filter chips (unified across views)
    enum Chip {
        /// Horizontal padding inside chip
        static let paddingH: CGFloat = 10

        /// Vertical padding inside chip
        static let paddingV: CGFloat = 6

        /// Spacing between chip elements
        static let spacing: CGFloat = 6

        /// Color dot diameter
        static let dotSize: CGFloat = 8

        /// Icon circle diameter
        static let iconCircleSize: CGFloat = 16

        /// Icon font size inside circle
        static let iconSize: CGFloat = 8

        /// Standalone icon size (no circle)
        static let iconOnlySize: CGFloat = 12

        /// Close button size
        static let closeButtonSize: CGFloat = 11

        /// Border opacity
        static let borderOpacity: Double = 0.08
    }

    // MARK: - Card Dimensions

    /// Widget/card styling tokens (unified across Panel, Statistics, etc.)
    enum Card {
        /// Standard internal padding for cards
        static let padding: CGFloat = 20

        /// Compact internal padding for smaller cards
        static let paddingCompact: CGFloat = 16

        /// Standard corner radius for cards
        static let radius: CGFloat = 24

        /// White overlay opacity for borders
        static let borderOpacity: Double = 0.1
    }

    // MARK: - Panel

    /// Panel-specific visual tokens. These keep the home screen calmer than
    /// larger detail/report surfaces without changing the global card system.
    /// El padding "regular" reusa `DS.Card.paddingCompact` vía el helper
    /// `View.panelCard(small:)`.
    enum Panel {
        static let smallWidgetPadding: CGFloat = 14
        static let widgetRadius: CGFloat = 20
        static let smallWidgetRadius: CGFloat = 18
        /// Botón circular glass al lado de los títulos de sección
        /// (prefs, toggle de panorama). Tamaño alineado con título de
        /// sección reducido (subheadlineEmphasized).
        static let headerAccessorySize: CGFloat = 26
        /// Chevron `›` inline pegado al título de sección — más pequeño
        /// que `headerAccessorySize` para que se sienta como acento del
        /// título, no como acción protagónica.
        static let headerChevronSize: CGFloat = 22
        /// Botón circular glass al lado de los títulos de widget
        /// (info/help). Más pequeño que `headerAccessorySize` para no
        /// competir con los títulos de sección.
        static let widgetAccessorySize: CGFloat = 22
    }

    // MARK: - Button Dimensions

    /// Standard button size tokens
    enum Button {
        /// FAB (Floating Action Button) diameter - 56pt standard
        static let fabSize: CGFloat = 56

        /// Action button size (toolbar, selection bar) - 44pt HIG minimum
        static let actionSize: CGFloat = 44

        /// FAB menu pill width (sized to fit PRO badge)
        static let fabMenuWidth: CGFloat = 170

        /// Icon size inside FAB menu buttons
        static let fabMenuIconSize: CGFloat = 24

        /// Margen inferior que necesita el contenido de un scroll para que su última fila suba por encima de una pila
        /// de `buttons` botones flotantes plegada: los botones, su separación (`Spacing.md`), su margen inferior
        /// (`Spacing.xxl`) y `Spacing.lg` de aire. Va DENTRO del contenido del scroll, que ya suma el área segura por
        /// debajo, así que es relativo a ella y no a una altura fija. Con un botón da 96 (el `Spacing.safeBottom` de
        /// 100 ya lo cubre); con dos (Yala IA + «+», `FABStackView`), 164.
        static func fabStackClearance(buttons: Int) -> CGFloat {
            let count = CGFloat(max(buttons, 1))
            return count * fabSize + (count - 1) * Spacing.md + Spacing.xxl + Spacing.lg
        }

        /// Diámetro del «+» único, pegado a la barra de pestañas (Jürgen, 2-dic-2026: más pequeño y fino que `fabSize`).
        static let compactFabSize: CGFloat = 50

        /// Lo que el «+» único deja entre su borde de abajo y la barra de pestañas.
        static let compactFabLift: CGFloat = 13

        /// Margen inferior del contenido de un scroll con el «+» único encima: lo justo para que la última fila suba por
        /// encima del botón, con `Spacing.sm` de aire (Jürgen, 2-dic-2026: «reduzcámoslo lo más posible»). Como
        /// `fabStackClearance`, va DENTRO del contenido y cuenta desde el borde de arriba de la barra de pestañas.
        /// Con la mascota encendida suma lo que mide la Gota que flota encima del «+», para que al final del scroll no
        /// tape la última fila (Compartido la dejaba sobre el monto de un grupo; build 7, card YAL-678).
        static var compactFabClearance: CGFloat {
            compactFabClearance(conGota: GotaVivaSobreElMasLogic.reservaSitio())
        }

        static func compactFabClearance(conGota: Bool) -> CGFloat {
            compactFabSize + compactFabLift + Spacing.sm
                + (conGota ? GotaVivaSobreElMasLogic.alto(ladoGesto: BotonMas.ladoGesto, ladoCirculo: compactFabSize) : 0)
        }
    }

    // MARK: - Icon Badge Dimensions

    /// Icon size and badge tokens
    enum Icon {
        /// Small icon badge (categories, etc.)
        static let badgeSmall: CGFloat = 24

        /// Medium icon badge
        static let badgeMedium: CGFloat = 32

        /// Large icon badge (accounts, etc.)
        static let badgeLarge: CGFloat = 40

        /// Small icon size inside badge
        static let sizeSmall: CGFloat = 12

        /// Medium icon size inside badge
        static let sizeMedium: CGFloat = 16

        /// Large icon size inside badge
        static let sizeLarge: CGFloat = 20
    }

    // MARK: - Adaptive Layout

    /// Size class helpers for iPad/iPhone adaptive layouts.
    /// Usage: `DS.Adaptive.isWideScreen(sizeClass)`, `DS.Adaptive.columns(sizeClass)`
    enum Adaptive {
        /// Returns true when horizontal size class is `.regular` (iPad, iPhone landscape)
        static func isWideScreen(_ sizeClass: UserInterfaceSizeClass?) -> Bool {
            sizeClass == .regular
        }

        /// Number of widget columns: 2 on wide screens, 1 on compact
        static func columns(_ sizeClass: UserInterfaceSizeClass?) -> Int {
            isWideScreen(sizeClass) ? 2 : 1
        }

        /// Horizontal padding: 32pt on wide screens, 16pt on compact
        static func horizontalPadding(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat {
            isWideScreen(sizeClass) ? DS.Spacing.xxxl : DS.Spacing.lg
        }

        /// Si las hojas con detent parcial (`.medium`, `.height`) se fuerzan a `.large`.
        ///
        /// Decide el ESPACIO de la ventana, no el aparato (ADR «Yala se adapta por espacio, no por
        /// dispositivo», 2026-09-27): una ventana de ancho regular —iPad a pantalla completa, iPhone Duo
        /// abierto— las fuerza a grandes; una compacta —cualquier iPhone, iPad en ventana estrecha o
        /// Split View— deja los detents de iPhone. En Mac, siempre grandes.
        ///
        /// Las vistas no la llaman: leen `\.usesLargeSheets`, que la raíz calcula con el size class de
        /// la ventana (`sizesSheetsByWindow()`). Dentro de una hoja el `horizontalSizeClass` lo fija la
        /// presentación y no tiene por qué ser el de la ventana que la presenta.
        static func usesLargeSheets(
            windowHorizontalSizeClass: UserInterfaceSizeClass?,
            isiOSAppOnMac: Bool = ProcessInfo.processInfo.isiOSAppOnMac
        ) -> Bool {
            isiOSAppOnMac || windowHorizontalSizeClass == .regular
        }

        /// Ancho de gráfica a partir del cual crece su alto. Una gráfica de un iPhone de 375 pt mide ~311 pt dentro
        /// de su tarjeta: por debajo de este umbral, así que en el iPhone más pequeño no cambia nada.
        static let chartGrowthReferenceWidth: CGFloat = 320

        /// Techo del crecimiento: +20 %. En un Pro Max (gráfica de ~376 pt) la de 170 pt pasa a ~200 pt.
        static let chartMaxGrowth: CGFloat = 1.2

        /// Alto de una gráfica que aprovecha el ancho de los iPhone grandes (ticket
        /// `iphone-large-models-use-the-extra-width`): conserva la proporción que tiene en el iPhone pequeño, con
        /// techo. Decide el ANCHO medido de la gráfica, no el aparato. Solo en ancho compacto: en regular (iPad, Duo
        /// abierto) la composición la decide la fase 2b y el alto se queda en `base`. Sin size class conocido o sin
        /// ancho medido todavía, `base`.
        ///
        /// En la vista, `AdaptiveChartHeight`.
        static func chartHeight(
            base: CGFloat,
            width: CGFloat,
            sizeClass: UserInterfaceSizeClass?
        ) -> CGFloat {
            guard sizeClass == .compact, width > chartGrowthReferenceWidth else { return base }
            let growth = min(width / chartGrowthReferenceWidth, chartMaxGrowth)
            return (base * growth).rounded()
        }

        /// Fuerza `.large` cuando la ventana pide hojas grandes: ahí un detent medio o de altura fija se
        /// queda corto para selectores y contenido complejo. En la vista, `.yalaSheetDetents(_:)`.
        static func sheetDetents(
            _ detents: Set<PresentationDetent>,
            usesLargeSheets: Bool
        ) -> Set<PresentationDetent> {
            usesLargeSheets ? [.large] : detents
        }

        /// Ancho legible: tope del contenido de una columna de detalle o de un formulario en una ventana
        /// ancha. Más allá, las filas se separan tanto que concepto e importe dejan de leerse juntos.
        static let readableWidth: CGFloat = 700

        /// Margen lateral de una lista agrupada de ajustes (`YalaSettingsList`). Con la ventana estrecha, el
        /// margen adaptativo de siempre (`horizontalPadding`); cuando el contenido pasaría de `readableWidth`, lo
        /// que sobre a cada lado, para que los bloques queden centrados y no más anchos que eso. Decide el ancho
        /// MEDIDO de la lista, no el aparato ni la orientación. Sin ancho medido todavía, el margen de siempre.
        static func readableListMargin(containerWidth: CGFloat, sizeClass: UserInterfaceSizeClass?) -> CGFloat {
            let base = horizontalPadding(sizeClass)
            guard containerWidth > 0 else { return base }
            return max(base, ((containerWidth - readableWidth) / 2).rounded(.down))
        }

        /// Margen de cada lado de una lista agrupada de ajustes, contando lo que la tapa por ese lado: el margen
        /// legible MÁS el área segura de ese lado. Hace falta sumarla a mano porque el sistema no lo hace: con
        /// `contentMargins` se queda con el mayor de los dos, y al lado de la columna de lista de un split (área
        /// segura de 400 pt en el iPad mini girado) el bloque arrancaba pegado a ella (medido 2026-10-03).
        /// `containerWidth` es el que mide la vista, que ya viene sin el área segura.
        static func readableListInsets(
            containerWidth: CGFloat,
            safeLeading: CGFloat,
            safeTrailing: CGFloat,
            sizeClass: UserInterfaceSizeClass?
        ) -> (leading: CGFloat, trailing: CGFloat) {
            let margin = readableListMargin(containerWidth: containerWidth, sizeClass: sizeClass)
            return (max(safeLeading, 0) + margin, max(safeTrailing, 0) + margin)
        }

        /// Anchos de la columna de lista de un `NavigationSplitView` (Registros, Planificación). El mínimo
        /// es el ancho del iPhone más estrecho (375): las filas ya están medidas ahí. Sin tope propio el split
        /// la deja en ~280-320 y las filas de presupuesto parten el importe en tres líneas (medido 2026-09-29).
        static let listColumnMinWidth: CGFloat = 375
        static let listColumnIdealWidth: CGFloat = 400
        static let listColumnMaxWidth: CGFloat = 480

        /// Los mismos anchos con tamaños de texto de accesibilidad (AX1–AX5). Con AX5, «Este mes» y el chip
        /// «Presupuestos» (392 pt) caben en los 408 pt de contenido del Pro Max vertical y se parten en un SE:
        /// 408 + 32 de márgenes = 440. El margen de la isla del iPhone girado NO cuenta: el split lo suma encima
        /// (pedida a 520, la columna midió 582 en el Pro Max girado, medido 2026-10-01). El mínimo es también el
        /// umbral de dos columnas: por debajo, la lista se aparta al abrir algo (`listYieldsToDetail`) y la página se
        /// pliega a la pila (`foldsToSingleColumn`) — en el Pro Max girado el split no la pone AL LADO del
        /// detalle a ningún ancho que lea AX5 (a 522 y a 582 la superponía sobre «Elige un…»).
        static let listColumnAccessibilityMinWidth: CGFloat = 440
        static let listColumnAccessibilityIdealWidth: CGFloat = 460
        static let listColumnAccessibilityMaxWidth: CGFloat = 520

        /// El ancho ideal de la columna de lista: el de siempre, o —con un pliegue vertical que cruce el split (iPhone Duo
        /// abierto en horizontal)— el que deja la separación de las dos columnas sobre el pliegue, si cae entre el mínimo y
        /// el máximo de la columna. `fold` va en el espacio del split, que empieza en el borde de la lista.
        static func listColumnIdealWidth(_ widths: ListColumnWidths, fold: ClosedRange<CGFloat>?) -> CGFloat {
            guard let fold else { return widths.ideal }
            let hinge = (fold.lowerBound + fold.upperBound) / 2
            return (widths.min...widths.max).contains(hinge) ? hinge : widths.ideal
        }

        /// Anchos de la columna de lista según el tamaño del texto: con los de accesibilidad, más ancha.
        static func listColumnWidths(isAccessibilityText: Bool) -> ListColumnWidths {
            isAccessibilityText
                ? ListColumnWidths(
                    min: listColumnAccessibilityMinWidth,
                    ideal: listColumnAccessibilityIdealWidth,
                    max: listColumnAccessibilityMaxWidth)
                : ListColumnWidths(min: listColumnMinWidth, ideal: listColumnIdealWidth, max: listColumnMaxWidth)
        }

        struct ListColumnWidths: Equatable {
            let min: CGFloat
            let ideal: CGFloat
            let max: CGFloat
        }

        /// Ancho mínimo de cada columna de una rejilla en pares (`PairedColumnsLayout`, `HeaderBandLayout`): si no
        /// caben dos, una. Un pelo por debajo del contenido de un iPhone SE (343), donde las tarjetas ya están medidas,
        /// y por encima de las 290 que quedarían con Yala IA abierto al lado.
        static let pairedColumnMinWidth: CGFloat = 320

        /// Por debajo de este alto, un contenedor tiene «poco alto» y la cabecera de resumen se compacta
        /// (`SummaryHeaderStack`). El alto es el del contenedor CONTANDO las barras que se le superponen (navegación,
        /// pestañas): lo visible a secas cambia con el título grande y en un SE vertical, bajo el título y los chips
        /// de Estadísticas, ya bajaba de 420. Así medido (2026-10-01): girados ≤ ~440 (Pro Max), en vertical ≥ ~615
        /// (Estadísticas en un SE). Queda en medio.
        static let shortContainerMaxHeight: CGFloat = 500

        static func isShortContainer(height: CGFloat) -> Bool {
            height > 0 && height < shortContainerMaxHeight
        }
    }

    // MARK: - Form Row Dimensions

    /// Standard dimensions for form rows (TransactionFormRow, settings rows, etc.)
    enum FormRow {
        /// Horizontal padding inside form rows
        static let paddingH: CGFloat = 16

        /// Vertical padding inside form rows
        static let paddingV: CGFloat = 14

        /// Icon container width (left side)
        static let iconWidth: CGFloat = 28

        /// Spacing between icon and content
        static let iconSpacing: CGFloat = 12

        /// Chevron size for navigation rows
        static let chevronSize: CGFloat = 14

        /// Minimum row height
        static let minHeight: CGFloat = 52
    }

    // MARK: - List Row Dimensions

    /// Standard dimensions for list items (RecordRowView, etc.)
    enum ListRow {
        /// Horizontal padding
        static let paddingH: CGFloat = 14

        /// Vertical padding
        static let paddingV: CGFloat = 12

        /// Icon/avatar size
        static let iconSize: CGFloat = 40

        /// Spacing between elements
        static let spacing: CGFloat = 12

        /// Corner radius (uses Radius.card)
        static let radius: CGFloat = 14

        /// Radio de la sombra de la fila (`.listRowCard()`). Más ajustada que
        /// `DS.Shadow.*`: una lista larga con sombras difusas se ensucia.
        static let shadowRadius: CGFloat = 6

        /// Desplazamiento vertical de la sombra de la fila (`.listRowCard()`).
        static let shadowY: CGFloat = 3
    }

    // MARK: - Typography

    /// Semantic font styles for consistent typography.
    /// Usage: `.font(DS.Typography.title)` or `Text("Hello").dsFont(.title)`
    enum Typography {
        // MARK: Headings
        /// Screen titles, large headers
        static let largeTitle = Font.largeTitle.weight(.semibold)
        /// Titular de las pantallas de entrada del Welcome: el `largeTitle` sans de la app, con Dynamic Type.
        /// Fue serif (New York) desde la referencia del 15-sep hasta que Jürgen lo retiró el 2026-10-26 (D2 B de
        /// `onboarding-sigue-los-estilos-del-resto-de-la-app`): era el único serif de la app.
        static let welcomeHeadline = largeTitle
        /// Section headers
        static let title = Font.title2.weight(.semibold)
        /// Subsection headers
        static let title2 = Font.title2.weight(.semibold)
        /// Tertiary headers — pasos de wizard, empty states, badges de fecha
        static let title3 = Font.title3.weight(.semibold)
        /// Card titles, subsections
        static let headline = Font.headline.weight(.semibold)

        // MARK: Body
        /// Primary body text, emphasized
        static let bodyBold = Font.body.weight(.medium)
        /// Alias for bodyBold (legacy compatibility)
        static let bodyLarge = Font.body.weight(.medium)
        /// Standard body text
        static let body = Font.body
        /// Secondary body text
        static let subheadline = Font.subheadline
        /// Widget titles, secondary emphasis
        static let subheadlineEmphasized = Font.subheadline.weight(.semibold)

        // MARK: Labels
        /// UI labels, medium weight
        static let label = Font.subheadline.weight(.medium)
        /// Small labels
        static let labelSmall = Font.caption.weight(.medium)
        /// Tiny labels, badges
        static let labelTiny = Font.caption2.weight(.medium)

        // MARK: Captions
        /// Descriptions, helper text
        static let caption = Font.caption
        /// Smallest text
        static let captionSmall = Font.caption2

        // MARK: Badges & Indicators
        /// Badge labels ("PRO", "New", "Overdue")
        static let badgeLabel = Font.caption2.weight(.bold)
        /// Sort/dropdown indicators (chevrons, arrows)
        static let indicator = Font.caption2.weight(.semibold)
        /// Monospaced digits for counters
        static let captionMono = Font.caption.monospacedDigit()
        /// Monospaced digits for counters, bold
        static let captionMonoBold = Font.caption.monospacedDigit().bold()

        // MARK: Icon Fonts
        /// Form row chevrons
        static let chevron = Font.system(size: DS.FormRow.chevronSize, weight: .semibold)
        /// Chip close button
        static let chipClose = Font.system(size: DS.Chip.closeButtonSize, weight: .semibold)
        /// Chip icon
        static let chipIcon = Font.system(size: DS.Chip.iconSize, weight: .semibold)
        /// Chip icon-only variant
        static let chipIconOnly = Font.system(size: DS.Chip.iconOnlySize, weight: .medium)
        /// Icon inside medium badge
        static let iconMedium = Font.system(size: DS.Icon.sizeMedium, weight: .semibold)

        // MARK: Numbers
        /// Large amounts (hero numbers)
        static let amountLarge = Font.system(.title, design: .rounded).weight(.bold)
        /// Standard amounts
        static let amount = Font.system(.body, design: .rounded).weight(.semibold)
        /// Small amounts
        static let amountSmall = Font.system(.subheadline, design: .rounded).weight(.medium)

        // MARK: Hero Amount (AmountText)
        // A11Y-DT: hero protagonista — tamaño fijo intencional, escala vía
        // minimumScaleFactor(0.7) en AmountText (no Dynamic Type).
        /// Hero amount integer — monto protagonista (Panel hero, Stats heroes, success screens).
        static let heroAmount = Font.system(size: 44, weight: .semibold)

        /// Cifra del hero DEL PANEL. Vive aparte de `heroAmount` (44) a
        /// propósito: ese token lo comparten 14 ficheros —Estadísticas, Bandeja,
        /// Grupos, Transacciones, Planificación, Favoritos— y encogerlo ahí
        /// cambiaría la cifra grande de toda la app. En el Panel el hero compite
        /// con trece widgets debajo y 44 pt se comen el aire de todo lo que sigue.
        static let panelHeroAmount = Font.system(size: 36, weight: .semibold)
        /// Hero amount secondary — symbol/decimal del hero (20pt regular).
        static let heroAmountSecondary = Font.system(size: 20, weight: .regular)

        /// Símbolo y decimales de `panelHeroAmount`. Mantiene la misma
        /// proporción respecto al entero que la pareja `heroAmount`/`Secondary`.
        static let panelHeroAmountSecondary = Font.system(size: 17, weight: .regular)

        /// Cifra protagonista DENTRO de una tarjeta, bajo un hero de página (el «Promedio diario» de Estadísticas ›
        /// Resumen). Por debajo de `panelHeroAmount` (36) a propósito: con `heroAmount` (44) la tarjeta se leía antes
        /// que el balance de la página. 28 elegido entre sus vecinos: 36 empata con el balance y 22 se confunde con
        /// los `headline` de las celdas.
        static let cardHeroAmount = Font.system(size: 28, weight: .semibold)
        /// Símbolo y decimales de `cardHeroAmount`, en la misma proporción que las otras parejas.
        static let cardHeroAmountSecondary = Font.system(size: 15, weight: .regular)
    }

    // MARK: - Sizing

    /// Dimensiones reusables (heights, widths) que no encajan en `Spacing`/`Radius`.
    enum Sizing {
        /// Altura estándar de dividers verticales en rows con info numérica
        /// (NetFlowSummaryView, PivotRowView).
        static let dividerHeightStandard: CGFloat = 28

        /// Altura de progress bars compactos (CashFlowDetailLineRow, badges).
        static let progressBarHeight: CGFloat = 4

        /// Altura por defecto de `BudgetProgressBar`.
        static let budgetProgressBarHeight: CGFloat = 6

        /// `BudgetProgressBar` en la fila de la lista de Presupuestos: a 6 pt el carril de un presupuesto sin gastar
        /// casi no se veía (1,1:1 contra la tarjeta). Se engrosa, no se oscurece.
        static let budgetRowProgressBarHeight: CGFloat = 8
    }
}

// MARK: - View Extensions

extension View {
    /// Apply subtle shadow for settings cards and containers
    func dsSubtleShadow() -> some View {
        let s = DS.Shadow.subtle
        return self.shadow(color: s.color, radius: s.radius, x: s.x, y: s.y)
    }

    /// Apply standard card shadow (small elevation)
    func dsCardShadow() -> some View {
        let s = DS.Shadow.small
        return self.shadow(color: s.color, radius: s.radius, x: s.x, y: s.y)
    }

    /// Apply floating element shadow (FAB, modals)
    func dsFloatingShadow() -> some View {
        let s = DS.Shadow.large
        return self.shadow(color: s.color, radius: s.radius, x: s.x, y: s.y)
    }

    /// Apply animation respecting accessibility reduce motion preference
    @ViewBuilder
    func dsAnimation(_ animation: Animation?, value: some Equatable, reduceMotion: Bool) -> some View {
        if reduceMotion {
            self
        } else {
            self.animation(animation, value: value)
        }
    }
}

// MARK: - Conditional Animation Helper

/// Executes animation respecting accessibility reduce motion preference
/// Usage: `dsWithAnimation(reduceMotion) { state = newValue }`
func dsWithAnimation(_ reduceMotion: Bool, _ animation: Animation? = .easeInOut(duration: DS.Animation.normal), _ body: () -> Void) {
    if reduceMotion {
        body()
    } else {
        withAnimation(animation) {
            body()
        }
    }
}

// MARK: - Global Typealias

/// Allows using `Typography.title` instead of `DS.Typography.title`
typealias Typography = DS.Typography

