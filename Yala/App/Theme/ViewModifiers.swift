//
//  ViewModifiers.swift
//  Yala
//
//  Reusable view modifiers for consistent styling across the app.
//  Usage: .yalaCard(), .yalaFormRow(), .yalaSection()
//

import SwiftUI

// MARK: - Card Modifier

/// Aplica estilo de card estándar: background, radius, shadow, border
struct YalaCardModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    let padding: CGFloat
    let radius: CGFloat
    let hasShadow: Bool

    init(
        padding: CGFloat = DS.Card.padding,
        radius: CGFloat = DS.Card.radius,
        hasShadow: Bool = true
    ) {
        self.padding = padding
        self.radius = radius
        self.hasShadow = hasShadow
    }

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                if theme.usesMaterial {
                    // ultraThinMaterial preserva el blur/vibrancy (Liquid Glass del sistema).
                    // El overlay neutralizador encima drena el tinte de color que el material
                    // vibrante hereda del fondo (gradient violeta/rosa/teal del PanelBackground),
                    // logrando que el widget se sienta "cristal real" sin teñirse del tema.
                    RoundedRectangle(cornerRadius: radius)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: radius)
                                .fill(Color.white.opacity(0.02))
                        )
                } else {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(theme.card)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(theme.cardBorder, lineWidth: 1)
            )
            .modifier(ConditionalShadow(hasShadow: hasShadow, shadowOpacity: theme.shadowOpacity))
    }
}

private struct ConditionalShadow: ViewModifier {
    let hasShadow: Bool
    var shadowOpacity: Double = DS.Opacity.faint

    func body(content: Content) -> some View {
        if hasShadow {
            content.shadow(color: .black.opacity(shadowOpacity), radius: 10, x: 0, y: 5)
        } else {
            content
        }
    }
}

extension View {
    /// Aplica estilo de card estándar (widget, panel card)
    func yalaCard(
        padding: CGFloat = DS.Card.padding,
        radius: CGFloat = DS.Card.radius,
        shadow: Bool = true
    ) -> some View {
        modifier(YalaCardModifier(padding: padding, radius: radius, hasShadow: shadow))
    }

    /// Aplica estilo de card compacto
    func yalaCardCompact(shadow: Bool = true) -> some View {
        modifier(YalaCardModifier(
            padding: DS.Card.paddingCompact,
            radius: DS.Card.radius,
            hasShadow: shadow
        ))
    }

    /// Aplica estilo de list row (RecordRowView style)
    func yalaListRow(shadow: Bool = true) -> some View {
        modifier(YalaCardModifier(
            padding: 0,
            radius: DS.ListRow.radius,
            hasShadow: shadow
        ))
        .padding(.vertical, DS.ListRow.paddingV)
        .padding(.horizontal, DS.ListRow.paddingH)
    }
    /// Resaltado al pasar el puntero (iPad con trackpad o ratón; fase 3 del carril adaptativo). La forma es la de la
    /// pieza —fila, tarjeta o chip— para que el resaltado y la vista previa del menú contextual la sigan en vez de
    /// pintar un rectángulo. En un iPhone no hace nada. `nil` = cápsula (chips).
    func pointerHighlight(cornerRadius: CGFloat?) -> some View {
        modifier(PointerHighlightModifier(cornerRadius: cornerRadius))
    }

    /// Aplica estilo de card sólido (mismo fondo que widgets del Panel, sin material)
    func solidCard(padding: CGFloat = 0, radius: CGFloat = DS.Card.radius) -> some View {
        modifier(SolidCardModifier(padding: padding, radius: radius))
    }

    /// Aplica el estilo canónico de **fila de lista densa** (Registros, feed de
    /// Grupos): hermana de `solidCard` con el padding y el radio de `DS.ListRow`
    /// y SIN borde. Ver `ListRowCardModifier` para el porqué del borde ausente.
    func listRowCard(radius: CGFloat = DS.Radius.card) -> some View {
        modifier(ListRowCardModifier(radius: radius))
    }

    /// Aplica el estilo canónico de widget del Panel (padding+radius reducidos
    /// respecto a `solidCard` para mantener el home más calmo).
    func panelCard(small: Bool = false) -> some View {
        solidCard(
            padding: small ? DS.Panel.smallWidgetPadding : DS.Card.paddingCompact,
            radius: small ? DS.Panel.smallWidgetRadius : DS.Panel.widgetRadius
        )
    }

    /// Card seleccionable: mismo fondo `.thCard` + esquinas `.continuous` que `solidCard`,
    /// con stroke condicional 2pt cuando `isSelected`, 1pt cuando no. Inyectar
    /// `activeColor`/`inactiveColor` cuando el contexto requiera strokes no temáticos
    /// (ej. fondos hero sobre dark donde `theme.accent` no contrasta).
    func selectableCard(
        isSelected: Bool,
        radius: CGFloat = DS.Card.radius,
        activeColor: Color? = nil,
        inactiveColor: Color? = nil
    ) -> some View {
        modifier(SelectableCardModifier(
            isSelected: isSelected,
            radius: radius,
            activeColor: activeColor,
            inactiveColor: inactiveColor
        ))
    }

}

// MARK: - Solid Card Modifier (matches PanelView widget styling)

struct SolidCardModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    var padding: CGFloat = 0
    var radius: CGFloat = DS.Card.radius

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.thCard)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(theme.cardBorder, lineWidth: 1)
            )
    }
}

// MARK: - List Row Card Modifier (dense list rows)

/// Variante canónica de card para **filas de lista densa** — Registros y el feed
/// de un grupo. Mismo fondo `.thCard` y mismas esquinas `.continuous` que
/// `SolidCardModifier`, con tres diferencias deliberadas:
///
/// 1. **Sin stroke.** `theme.cardBorder` sobre veinte filas seguidas dibuja una
///    reja; en una card suelta delimita, en una lista engorda.
/// 2. **Padding y radio de `DS.ListRow`** (14/12, radio 14) en vez de los de
///    `DS.Card` — la fila es densa por definición, no un contenedor con aire.
/// 3. **Sombra propia** (theme-aware, `DS.ListRow.shadowRadius`/`shadowY`), que
///    es lo que despega la fila del fondo ahora que no hay borde. `solidCard` no
///    trae sombra porque sus consumidores la eligen aparte.
///
/// Regla de reparto: contenedor / widget / card suelta → `.solidCard()`;
/// fila de lista densa → `.listRowCard()`.
struct ListRowCardModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    var radius: CGFloat = DS.Radius.card

    func body(content: Content) -> some View {
        content
            .padding(.vertical, DS.ListRow.paddingV)
            .padding(.horizontal, DS.ListRow.paddingH)
            // Fondo y sombra dibujados con la forma, sin recortar el contenido: la sombra de una vista recortada se
            // calcula fuera de pantalla en cada fotograma del scroll, una vez por fila (lote 5 de eficiencia). En el
            // tema claro, el contorno de `.thCard` lo recortaba el `clipShape`; aquí va el color liso, igual que se veía.
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(theme.card.shadow(.drop(
                        color: .black.opacity(theme.shadowOpacity),
                        radius: DS.ListRow.shadowRadius,
                        x: 0,
                        y: DS.ListRow.shadowY
                    )))
            }
    }
}

// MARK: - Selectable Card Modifier

struct SelectableCardModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    let isSelected: Bool
    let radius: CGFloat
    let activeColor: Color?
    let inactiveColor: Color?

    func body(content: Content) -> some View {
        content
            .background(.thCard)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        isSelected ? (activeColor ?? theme.accent) : (inactiveColor ?? theme.cardBorder),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
    }
}

// MARK: - Form Row Modifier

/// Aplica estilo de fila de formulario: padding, background, contenido alineado
struct YalaFormRowModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    let showChevron: Bool
    let hasBackground: Bool

    func body(content: Content) -> some View {
        HStack(spacing: DS.FormRow.iconSpacing) {
            content

            if showChevron {
                Spacer()
                Image(systemName: "chevron.right")
                    .font(DS.Typography.chevron)
                    .foregroundStyle(Color.secondary.opacity(0.5))
            }
        }
        .padding(.horizontal, DS.FormRow.paddingH)
        .padding(.vertical, DS.FormRow.paddingV)
        .frame(minHeight: DS.FormRow.minHeight)
        .background {
            if hasBackground && theme.usesMaterial {
                Rectangle().fill(.ultraThinMaterial)
            } else if hasBackground {
                Rectangle().fill(theme.card)
            } else {
                Color.clear
            }
        }
    }
}

extension View {
    /// Aplica estilo de fila de formulario
    func yalaFormRow(showChevron: Bool = false, hasBackground: Bool = true) -> some View {
        modifier(YalaFormRowModifier(showChevron: showChevron, hasBackground: hasBackground))
    }
}

// MARK: - Section Modifier

/// Aplica estilo de sección con spacing y header opcional
struct YalaSectionModifier: ViewModifier {
    let spacing: CGFloat

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
    }
}

extension View {
    /// Agrupa contenido en una sección con spacing estándar
    func yalaSection(spacing: CGFloat = DS.Spacing.md) -> some View {
        modifier(YalaSectionModifier(spacing: spacing))
    }
}

// MARK: - Safe Area Bottom Padding

extension View {
    /// Añade padding inferior seguro para scroll views
    func yalaSafeBottomPadding() -> some View {
        self.padding(.bottom, DS.Spacing.safeBottom)
    }
}

// MARK: - Skeleton Placeholder

/// Modifier para mostrar placeholder skeleton mientras carga.
///
/// Al terminar de cargar, el esqueleto se funde encima de los datos (card C1, 2026-11-01). Siguen siendo dos ramas, así
/// que los datos se montan de nuevo al cargar, como siempre. Lo que cambia es la salida del esqueleto: se queda encima
/// (`zIndex`) y, desde el primer fotograma del fundido, ni se lee ni se toca (`AnyTransition.loadingPlaceholder`). Los
/// datos entran debajo ya opacos (`.identity`): mientras dura el fundido hay una sola copia de cada botón en el árbol
/// de accesibilidad, que es lo que tumbó el primer intento (card pjum). Con Reducir movimiento, en seco.
struct YalaSkeletonModifier: ViewModifier {
    let isLoading: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ZStack {
            if isLoading {
                content
                    .redacted(reason: .placeholder)
                    .shimmer()
                    .transition(.loadingPlaceholder)
                    .zIndex(1)
            } else {
                content
                    .transition(.identity)
            }
        }
        .animation(reduceMotion ? nil : Self.fade, value: isLoading)
    }

    /// `DS.Animation.appear`; un XCUITest la alarga para mirar a mitad del fundido (`UITestHooks.skeletonFadeSeconds`).
    private static let fade: Animation = UITestHooks.skeletonFadeSeconds.map { .easeInOut(duration: $0) } ?? DS.Animation.appear
}

extension View {
    /// Muestra skeleton loading mientras isLoading es true
    func yalaSkeleton(_ isLoading: Bool) -> some View {
        modifier(YalaSkeletonModifier(isLoading: isLoading))
    }
}

// MARK: - AI Consent Alert

/// Which AI input feature the user was trying to activate when consent was requested
enum PendingAIInput: String, Codable, Equatable, Hashable {
    case voice
    case image
}

/// Shared consent alert for voice/image processing.
/// Reused across PanelView, DetailContainerView, RecordsStandaloneView, ProfileView.
struct AIConsentAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var pendingInput: PendingAIInput
    @AppStorage(AppPreferences.Keys.aiDataConsentAccepted) private var aiDataConsentAccepted: Bool = false
    @Environment(\.openURL) private var openURL

    /// Called after consent is accepted and alert dismisses, to show the appropriate sheet
    var onAccepted: (PendingAIInput) -> Void
    /// Si la persona cancela. Solo lo usa quien puede seguir sin el permiso nuevo (los nombres de una boleta).
    var onDeclined: () -> Void = {}

    func body(content: Content) -> some View {
        // El ancla de la alerta es una vista vacía de fondo con su propio tinte, para no teñir la pantalla que hay debajo.
        // Con el tinte de la app, «Activar» salía con texto negro sobre el púrpura en el tema oscuro (Jürgen, 2026-10-17).
        // `alertActionTint` explica por qué este tinte lo deja en blanco en oscuro, y por qué en claro sigue negro.
        content.background {
            Color.clear
            // UX 2.2 · L4-2: el aviso dice qué gana la persona y el botón bueno va destacado (`.defaultAction` lo pinta
            // en negrita). Sigue siendo una alerta del sistema: no admite relleno ni un enlace pequeño, y pasarla a hoja
            // tocaría las cinco pantallas que la presentan justo antes de otra hoja (la de voz o foto).
            .alert(L10n.AIConsent.processingTitle, isPresented: $isPresented) {
                Button(L10n.AIConsent.processingAccept) {
                    aiDataConsentAccepted = true
                    // El texto que la persona acaba de leer, que ya dice lo de los nombres de una boleta.
                    UserDefaults.standard.set(AIConsentRevision.receiptNames, forKey: AppPreferences.Keys.aiDataConsentVersion)
                    let input = pendingInput
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(500))
                        onAccepted(input)
                    }
                }
                .keyboardShortcut(.defaultAction)
                Button(L10n.AIConsent.privacyPolicy) {
                    openURL(AppConstants.privacyURL)
                }
                Button(L10n.Action.cancel, role: .cancel) { onDeclined() }
            } message: {
                Text(L10n.AIConsent.processingMessage)
            }
            .tint(Color.alertActionTint)
        }
    }
}

extension View {
    /// Adds the AI consent alert for voice/image input features
    func aiConsentAlert(
        isPresented: Binding<Bool>,
        pendingInput: Binding<PendingAIInput>,
        onDeclined: @escaping () -> Void = {},
        onAccepted: @escaping (PendingAIInput) -> Void
    ) -> some View {
        modifier(AIConsentAlertModifier(
            isPresented: isPresented,
            pendingInput: pendingInput,
            onAccepted: onAccepted,
            onDeclined: onDeclined
        ))
    }
}

// MARK: - Chat Consent Alert

/// Shared consent alert for the Chat Assistant feature.
/// Reused across PanelSheetsModifier, RecordsStandaloneView, and AIPrivacySettingsView.
struct ChatConsentAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @AppStorage(AppPreferences.Keys.aiChatConsentAccepted) private var aiChatConsentAccepted: Bool = false
    @Environment(\.openURL) private var openURL

    /// Called after consent is accepted (e.g. to present the chat sheet).
    var onAccepted: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.AIConsent.chatTitle, isPresented: $isPresented) {
                Button(L10n.AIConsent.accept) {
                    aiChatConsentAccepted = true
                    onAccepted()
                }
                Button(L10n.AIConsent.privacyPolicy) {
                    openURL(AppConstants.privacyURL)
                }
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: {
                Text(L10n.AIConsent.chatMessage)
            }
    }
}

extension View {
    /// Adds the chat assistant consent alert.
    func chatConsentAlert(
        isPresented: Binding<Bool>,
        onAccepted: @escaping () -> Void = {}
    ) -> some View {
        modifier(ChatConsentAlertModifier(isPresented: isPresented, onAccepted: onAccepted))
    }
}

// MARK: - Cloud Explore Consent Alert (N1)

/// El texto N1 de Yala IA con la cuenta en la nube (decisión 1A de Jürgen, 2026-10-18). Lo presentan el chat, antes de
/// la primera pregunta con el camino ampliado, y Ajustes › Privacidad de la IA, al encender su fila. Cada uno decide qué
/// hace con cada respuesta: en el chat «Ahora no» se recuerda y la pregunta sale por el camino de siempre; en Ajustes no
/// cambia nada. «Política de privacidad» no es una respuesta en ninguno de los dos.
struct CloudExploreConsentAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Environment(\.openURL) private var openURL

    var onAccept: () -> Void
    var onDecline: () -> Void
    var onPrivacyPolicy: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.AIConsent.cloudExploreTitle, isPresented: $isPresented) {
                Button(L10n.Common.accept) { onAccept() }
                Button(L10n.AIConsent.privacyPolicy) {
                    onPrivacyPolicy()
                    openURL(AppConstants.privacyURL)
                }
                Button(L10n.Action.notNow, role: .cancel) { onDecline() }
            } message: {
                Text(L10n.AIConsent.cloudExploreMessage)
            }
    }
}

extension View {
    /// Adds the N1 consent alert (Yala IA with the cloud account).
    func cloudExploreConsentAlert(
        isPresented: Binding<Bool>,
        onAccept: @escaping () -> Void,
        onDecline: @escaping () -> Void,
        onPrivacyPolicy: @escaping () -> Void
    ) -> some View {
        modifier(CloudExploreConsentAlertModifier(
            isPresented: isPresented,
            onAccept: onAccept,
            onDecline: onDecline,
            onPrivacyPolicy: onPrivacyPolicy
        ))
    }
}

// MARK: - Insights Consent Alert

/// Shared consent alert for AI-powered insights generation.
/// Reused across InsightsTabView, CashFlowChartsSheet, PanelHeroSection, and AIPrivacySettingsView.
struct InsightsConsentAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @AppStorage(AppPreferences.Keys.aiInsightsConsentAccepted) private var aiInsightsConsentAccepted: Bool = false
    @Environment(\.openURL) private var openURL

    /// Called after consent is accepted (e.g. to trigger AI generation).
    var onAccepted: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.AIConsent.insightsTitle, isPresented: $isPresented) {
                Button(L10n.AIConsent.accept) {
                    aiInsightsConsentAccepted = true
                    // El texto vigente (`AIConsentRevision`): lo que la persona acaba de leer.
                    UserDefaults.standard.set(AIConsentRevision.insights, forKey: AppPreferences.Keys.aiInsightsConsentVersion)
                    onAccepted()
                }
                Button(L10n.AIConsent.privacyPolicy) {
                    openURL(AppConstants.privacyURL)
                }
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: {
                Text(L10n.AIConsent.insightsMessage)
            }
    }
}

extension View {
    /// Adds the insights consent alert.
    func insightsConsentAlert(
        isPresented: Binding<Bool>,
        onAccepted: @escaping () -> Void = {}
    ) -> some View {
        modifier(InsightsConsentAlertModifier(isPresented: isPresented, onAccepted: onAccepted))
    }
}

// MARK: - Yala AI Onboarding Sheet

/// Compartido entre los 3 launchers del chat (Panel, Records, Statistics) — encapsula
/// el sheet con encadenamiento `onDismiss:` callback nativo iOS para abrir el chat
/// tras completar el onboarding (sin Task.sleep frágil).
///
/// Pattern:
/// 1. CTA Step 4 → setea `pendingOpenChat=true` y cierra el sheet del onboarding.
/// 2. `onDismiss:` se dispara post-animación nativa de iOS, abre el chat.
/// 3. Skip / Close cierran sin pendingOpenChat → no abren chat.
struct YalaAIOnboardingSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var pendingOpenChat: Bool
    @Binding var showChatSheet: Bool
    let launcher: YalaAIOnboardingLauncher
    let onPersistFlag: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(
                isPresented: $isPresented,
                onDismiss: {
                    if pendingOpenChat {
                        pendingOpenChat = false
                        showChatSheet = true
                    }
                }
            ) {
                YalaAIOnboardingView(launcher: launcher) { result in
                    switch result {
                    case .complete:
                        onPersistFlag()
                        pendingOpenChat = true
                    case .close:
                        break
                    }
                    isPresented = false
                }
            }
    }
}

extension View {
    func yalaAIOnboardingSheet(
        isPresented: Binding<Bool>,
        pendingOpenChat: Binding<Bool>,
        showChatSheet: Binding<Bool>,
        launcher: YalaAIOnboardingLauncher,
        onPersistFlag: @escaping () -> Void
    ) -> some View {
        modifier(YalaAIOnboardingSheetModifier(
            isPresented: isPresented,
            pendingOpenChat: pendingOpenChat,
            showChatSheet: showChatSheet,
            launcher: launcher,
            onPersistFlag: onPersistFlag
        ))
    }
}

// MARK: - Groups Onboarding Sheet

/// Modifier simplificado para el onboarding informativo del tab Grupos.
/// A diferencia de YalaAI, NO encadena sheets — el CTA Step 3 ("Ir a Grupos")
/// solo cierra el sheet; el user queda en `GroupsContainerView` con empty state.
///
/// `onPersistFlag` se invoca en `.complete` (CTA Step 3 "Ir a Grupos") — persiste
/// flag y dispara seed lazy de categorías sistema. En `.close` (X topLeft) se invoca
/// `onClose`, que decide quien lo monta: la primera X aplaza y la segunda persiste
/// (`GroupsOnboardingLogic.closeOutcome`).
///
/// A1 (D-A7): `.completeAndSignIn` (CTA "Iniciar sesión" del cierre, solo sin sesión) persiste
/// igual —el educativo TERMINÓ— y además pide el sign-in. La petición se emite en el
/// `onDismiss`, con el sheet YA desmontado: emitirla desde dentro dejaría el intent RETENIDO
/// por peek-first bajo este mismo sheet (el molde es el comentario de
/// `GroupsContainerView.requestCreateGroup`), y presentar desde otro anchor con éste todavía
/// montado es justo la regla (4) de Presentaciones de `.claude/rules/swiftui-ds.md`.
struct GroupsOnboardingSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onPersistFlag: () -> Void
    let onClose: () -> Void
    let onRequestSignIn: () -> Void

    @State private var signInRequested = false

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            guard signInRequested else { return }
            signInRequested = false
            onRequestSignIn()
        }) {
            GroupsOnboardingView(consentPath: "tab") { result in
                switch result {
                case .complete:
                    onPersistFlag()
                case .completeAndSignIn:
                    onPersistFlag()
                    signInRequested = true
                case .close:
                    onClose()
                }
                isPresented = false
            }
        }
    }
}

extension View {
    func groupsOnboardingSheet(
        isPresented: Binding<Bool>,
        onPersistFlag: @escaping () -> Void,
        onClose: @escaping () -> Void,
        onRequestSignIn: @escaping () -> Void
    ) -> some View {
        modifier(GroupsOnboardingSheetModifier(
            isPresented: isPresented,
            onPersistFlag: onPersistFlag,
            onClose: onClose,
            onRequestSignIn: onRequestSignIn
        ))
    }
}

// MARK: - Dismiss Keyboard on Tap

/// Global function to dismiss keyboard from anywhere
func dismissKeyboard() {
    UIApplication.shared.sendAction(
        #selector(UIResponder.resignFirstResponder),
        to: nil,
        from: nil,
        for: nil
    )
}

/// Cierra el teclado al tocar áreas vacías del view.
/// Aplicar al contenido del ScrollView (después de .padding), NO al background —
/// el ScrollView absorbe taps al fondo del ZStack.
struct DismissKeyboardOnTapModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }
}

extension View {
    /// Dismisses keyboard when tapping anywhere on this view
    func dismissKeyboardOnTap() -> some View {
        modifier(DismissKeyboardOnTapModifier())
    }

    /// Hides the keyboard programmatically
    func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

// MARK: - Screen Background Modifier

/// Variantes de background para vistas root, sheets, fullScreenCovers.
/// SSOT para evitar inconsistencias (PanelBackgroundView vs theme.background plano).
enum YalaBackgroundVariant {
    /// `PanelBackgroundView()` con hero gradient theme-aware en los themes
    /// translucent (accent→negro, replicando WelcomeHero/Onboarding). SOLO para
    /// vistas completas: tab roots, vistas navegadas (push) y fullScreenCover.
    /// En light/finance themes mantiene el LinearGradient existing.
    case panel

    /// `theme.background` plano. Para CUALQUIER sheet desde el bottom (sin
    /// detents o con `[.large]`) y para success/celebración donde el contenido
    /// debe brillar sin distraer.
    case subtle

    /// Sin fondo aplicado (desnudo): el sheet muestra su fondo de sistema. Para
    /// sheets con detent parcial fijo (`.medium`/`.height`/`.fraction`) que NO
    /// pasan por `.yalaSheetDetents(_:)`.
    case transparent

    /// Sheet cuyo detent parcial sale de `.yalaSheetDetents(_:)`: `.transparent`
    /// mientras la ventana deja el detent parcial, `.subtle` cuando lo fuerza a
    /// `.large` (ventana ancha o Mac). Lo resuelve `\.usesLargeSheets`.
    case partialSheet
}

/// Aplica background temático consistente a la vista.
///
/// Reemplaza patrones manuales:
///   `ZStack { PanelBackgroundView(); content }` → `content.yalaScreenBackground()`
///   `ZStack { theme.background.ignoresSafeArea(); content }` → `content.yalaScreenBackground(.subtle)`
///
/// NOTA: Form/List dentro de la vista deben aplicar `.scrollContentBackground(.hidden)`
/// manualmente — el modifier NO lo hace automático para preservar predictibilidad.
struct YalaScreenBackgroundModifier: ViewModifier {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    let variant: YalaBackgroundVariant
    let ignoredEdges: Edge.Set?

    private var effectiveEdges: Edge.Set {
        ignoredEdges ?? .all
    }

    private var resolvedVariant: YalaBackgroundVariant {
        guard variant == .partialSheet else { return variant }
        return usesLargeSheets ? .subtle : .transparent
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        switch resolvedVariant {
        case .panel:
            ZStack {
                PanelBackgroundView(ignoredEdges: effectiveEdges)
                content
            }
        case .subtle:
            ZStack {
                theme.background
                    .ignoresSafeArea(edges: effectiveEdges)
                content
            }
        case .transparent, .partialSheet:
            content
        }
    }
}

extension View {
    /// Aplica background temático según `variant`.
    ///
    /// - Parameter variant: `.panel` (gradient, vistas completas), `.subtle`
    ///   (plano, sheets normales/success), `.transparent` (desnudo, sheets con
    ///   detent parcial fijo), `.partialSheet` (sheets con `.yalaSheetDetents`).
    /// - Parameter ignoredEdges: Si `nil`, usa `.all`. Pasar valor explícito
    ///   (`[.top]`, `[.bottom]`) para coexistir con `safeAreaInset`.
    func yalaScreenBackground(
        _ variant: YalaBackgroundVariant = .panel,
        ignoredEdges: Edge.Set? = nil
    ) -> some View {
        modifier(YalaScreenBackgroundModifier(variant: variant, ignoredEdges: ignoredEdges))
    }
}

// MARK: - Sheet Sizing (por ventana)

extension EnvironmentValues {
    /// Si las hojas con detent parcial se fuerzan a `.large`. Lo pone la raíz de la ventana con
    /// `sizesSheetsByWindow()` y llega intacto a toda hoja que cuelgue de ella. Sin raíz (previews),
    /// el comportamiento de iPhone; en Mac, grandes.
    @Entry var usesLargeSheets: Bool = DS.Adaptive.usesLargeSheets(windowHorizontalSizeClass: nil)
}

/// Calcula `\.usesLargeSheets` con el size class de la VENTANA. Se aplica una vez, en la raíz: ahí el
/// `horizontalSizeClass` es el de la ventana; dentro de una hoja, no tiene por qué serlo.
private struct WindowSheetSizingModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var windowHorizontalSizeClass

    func body(content: Content) -> some View {
        content.environment(
            \.usesLargeSheets,
            DS.Adaptive.usesLargeSheets(windowHorizontalSizeClass: windowHorizontalSizeClass)
        )
    }
}

/// `.presentationDetents` que fuerza `.large` cuando la ventana pide hojas grandes.
private struct YalaSheetDetentsModifier: ViewModifier {
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    let detents: Set<PresentationDetent>
    let selection: Binding<PresentationDetent>?

    @ViewBuilder
    func body(content: Content) -> some View {
        let resolved = DS.Adaptive.sheetDetents(detents, usesLargeSheets: usesLargeSheets)
        if let selection {
            content
                .presentationDetents(resolved, selection: selection)
                // La ventana fuerza `.large`: la selección la sigue, para que el fondo y el contenido que se derivan de
                // ella (`isLargeDetent ? .subtle : .transparent`) vayan con el tamaño real y no con el pedido (lote L27).
                .onChange(of: usesLargeSheets, initial: true) { _, _ in reconcile(selection, with: resolved) }
        } else {
            content.presentationDetents(resolved)
        }
    }

    private func reconcile(_ selection: Binding<PresentationDetent>, with resolved: Set<PresentationDetent>) {
        guard let detent = YalaSheetDetentSelection.reconciled(current: selection.wrappedValue, offered: resolved)
        else { return }
        selection.wrappedValue = detent
    }
}

/// La selección de una hoja con detents que decide la ventana. Lógica pura, fijada en `YalaTests/LoteL27iPad/`.
enum YalaSheetDetentSelection {
    /// Si la selección ya no está entre los detents ofrecidos (la ventana los redujo a `.large`), el que toca; si sigue
    /// ofrecida, `nil`: no se toca lo que eligió la persona.
    static func reconciled(current: PresentationDetent, offered: Set<PresentationDetent>) -> PresentationDetent? {
        guard !offered.contains(current) else { return nil }
        return offered.contains(.large) ? .large : offered.first
    }
}

extension View {
    /// Decide el tamaño de las hojas por el espacio de esta ventana. Solo en la raíz de la escena.
    func sizesSheetsByWindow() -> some View {
        modifier(WindowSheetSizingModifier())
    }

    /// Detents de iPhone en una ventana compacta; `.large` en una ancha o en Mac. Sustituye a
    /// `.presentationDetents(_:)` en toda hoja con detent parcial. Su fondo: `.yalaScreenBackground(.partialSheet)`.
    func yalaSheetDetents(_ detents: Set<PresentationDetent>) -> some View {
        modifier(YalaSheetDetentsModifier(detents: detents, selection: nil))
    }

    /// Igual, con el detent elegido en `selection`.
    func yalaSheetDetents(
        _ detents: Set<PresentationDetent>,
        selection: Binding<PresentationDetent>
    ) -> some View {
        modifier(YalaSheetDetentsModifier(detents: detents, selection: selection))
    }
}

// MARK: - Previews

#Preview("Card Modifiers") {
    ScrollView {
        VStack(spacing: DS.Spacing.xl) {
            // Standard card
            Text("Card estándar")
                .frame(maxWidth: .infinity)
                .yalaCard()

            // Compact card
            Text("Card compacto")
                .frame(maxWidth: .infinity)
                .yalaCardCompact()

            // List row style
            HStack {
                Image(systemName: "cart.fill")
                    .foregroundStyle(.white)
                    .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                    .background(.blue, in: Circle())
                VStack(alignment: .leading) {
                    Text("Supermercado")
                    Text("Alimentación")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("-S/ 150.00")
                    .foregroundStyle(DS.Semantic.errorForeground)
            }
            .yalaListRow()

            // No shadow
            Text("Sin sombra")
                .frame(maxWidth: .infinity)
                .yalaCard(shadow: false)
        }
        .padding()
    }
    .background(.thBackground)
}

#Preview("Form Row Modifiers") {
    VStack(spacing: 1) {
        HStack {
            Image(systemName: "creditcard")
                .frame(width: DS.FormRow.iconWidth)
            Text("Cuenta")
            Spacer()
            Text("Banco Principal")
                .foregroundStyle(.secondary)
        }
        .yalaFormRow(showChevron: true)

        HStack {
            Image(systemName: "calendar")
                .frame(width: DS.FormRow.iconWidth)
            Text("Fecha")
            Spacer()
            Text("15 Ene 2026")
                .foregroundStyle(.secondary)
        }
        .yalaFormRow(showChevron: true)

        HStack {
            Image(systemName: "tag")
                .frame(width: DS.FormRow.iconWidth)
            Text("Etiquetas")
            Spacer()
        }
        .yalaFormRow(showChevron: true)
    }
    .background(.thBackground)
}

/// Ver `View.pointerHighlight(cornerRadius:)`.
struct PointerHighlightModifier: ViewModifier {
    let cornerRadius: CGFloat?

    func body(content: Content) -> some View {
        if let cornerRadius {
            content
                .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .hoverEffect(.highlight)
        } else {
            content
                .contentShape(.hoverEffect, Capsule())
                .contentShape(.contextMenuPreview, Capsule())
                .hoverEffect(.highlight)
        }
    }
}
