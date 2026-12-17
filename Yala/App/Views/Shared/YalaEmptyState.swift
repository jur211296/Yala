import SwiftUI

/// Vista de estado vacío reutilizable
/// Uso: Listas vacías, sin resultados, sin datos
///
/// Con la mascota «Yala IA» encendida en «Vacíos, errores y carga» (`muestraMascota(en: .vaciosErroresCarga)`), la Gota
/// ocupa el sitio del icono gris: cara de «Ayuda» en un vacío y de «Uy» en un error de carga (punto 15 y 24 de la
/// mascota, card YAL-452). Apagada, el icono de siempre, sin ningún cambio. Quieta: una pantalla puede tener varias.
struct YalaEmptyState: View {
    @ScaledMetric(relativeTo: .largeTitle) private var heroIconSize: CGFloat = 48 // A11Y-DT: @ScaledMetric
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    enum Style { case standard, widget }

    let icon: String
    let title: String
    let message: String?
    let actionTitle: String?
    let action: (() -> Void)?
    let actionAccessibilityIdentifier: String?
    let style: Style
    /// Qué cara pone la mascota en el sitio del icono; `nil`, ninguna (el icono de siempre aunque esté encendida).
    let mascota: MascotaEstado?

    init(
        icon: String,
        title: String,
        message: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        actionAccessibilityIdentifier: String? = nil,
        style: Style = .standard,
        mascota: MascotaVacioCara = .segunIcono
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
        self.actionAccessibilityIdentifier = actionAccessibilityIdentifier
        self.style = style
        // Sin decir nada, la cara sale del icono: un error de carga pone «Uy»; lo demás, «Ayuda».
        self.mascota = MascotaVaciosReglas.estado(mascota, icono: icon)
    }

    var body: some View {
        VStack(spacing: style == .widget ? DS.Spacing.md : DS.Spacing.lg) {
            if let mascota, appPreferences.muestraMascota(en: .vaciosErroresCarga) {
                MascotaGota(
                    estado: mascota,
                    lado: style == .widget ? MascotaVaciosReglas.ladoEnTarjeta : MascotaLado.mediano,
                    paleta: MascotaPaleta(tema: theme)
                )
                .accessibilityIdentifier("empty_state_mascota")
            } else {
                iconView
            }

            VStack(spacing: DS.Spacing.sm) {
                Text(title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
                    // En una línea no cambia nada; una frase larga (la de Yala IA en la tarjeta de Saldo) va centrada.
                    .multilineTextAlignment(.center)
                    // En la tarjeta del Panel (alto fijo) la frase se cortaba con «…» con letra grande aunque hubiera sitio. A
                    // tamaños de accesibilidad no cabe entera: ahí se corta, como antes.
                    .fixedSize(horizontal: false, vertical: style == .widget && !dynamicTypeSize.isAccessibilitySize)

                if let message {
                    Text(message)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }

            if let actionTitle, let action {
                let actionButton = Button(action: action) {
                    Text(actionTitle)
                        .font(DS.Typography.label)
                        .foregroundStyle(.thAccentText)
                }
                .padding(.top, DS.Spacing.sm)

                // Byte-idéntico para los callers actuales: sin id ⇒ el botón queda EXACTAMENTE igual
                // (ningún modifier extra); solo `groupsSignedOut` pasa un id para el CTA de re-entrada.
                if let actionAccessibilityIdentifier {
                    actionButton.accessibilityIdentifier(actionAccessibilityIdentifier)
                } else {
                    actionButton
                }
            }
        }
        .padding(style == .widget ? DS.Spacing.lg : DS.Spacing.xxxl)
        .frame(maxWidth: .infinity, maxHeight: style == .widget ? .infinity : nil)
    }

    /// El icono gris de siempre (con la mascota apagada, o con `mascota: nil`).
    private var iconView: some View {
        Image(systemName: icon)
            .font(style == .widget ? DS.Typography.title : .system(size: heroIconSize, weight: .light))
            .foregroundStyle(Color.secondary.opacity(0.6))
            // Tope con motivo: solo actúa en `.widget`, donde el icono usa `DS.Typography.title` (el `.hero`
            // va en tamaño fijo con `@ScaledMetric` y el tope no le llega). Es decorativo —VoiceOver no lo
            // lee— y vive en las tarjetas pequeñas del Panel: pasado AX1 crecería más que el texto que
            // acompaña y le quitaría el sitio.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityHidden(true)
    }
}

// MARK: - Mascota Yala IA (pieza 6, card YAL-452)

/// Qué cara pone Yala IA en un `YalaEmptyState`.
enum MascotaVacioCara: Equatable {
    /// La que toca por el icono: «Uy» si es un aviso de error, «Ayuda» si no.
    case segunIcono
    /// Una en concreto.
    case estado(MascotaEstado)
    /// Ninguna: el icono de siempre (donde otra pieza ya pinta su propia mascota).
    case ninguna
}

/// Las reglas puras de la mascota en vacíos, errores y carga.
enum MascotaVaciosReglas {
    static func estado(_ cara: MascotaVacioCara, icono: String) -> MascotaEstado? {
        switch cara {
        case .segunIcono: return estado(paraIcono: icono)
        case .estado(let estado): return estado
        case .ninguna: return nil
        }
    }

    /// La cara para un icono de estado vacío: los iconos de aviso (`exclamationmark…`) son errores de carga que no
    /// dependen de la persona y ponen «Uy»; lo demás es un vacío y pone «Ayuda».
    static func estado(paraIcono icono: String) -> MascotaEstado {
        icono.hasPrefix("exclamationmark") ? .error : .ayuda
    }

    /// El lado de la Gota en una tarjeta del Panel: entre el chico (28, se perdía en la tarjeta) y el mediano (56, no
    /// cabe en las tarjetas de media fila). La maqueta la dibuja a ~49 pt en la de Saldo.
    static let ladoEnTarjeta: CGFloat = 44

    /// Cuánto espera la carga antes de que Yala IA diga qué pasa (punto 23): 10 segundos.
    static let esperaCargaLenta: Duration = .seconds(10)

    /// La tarjeta de Saldo sin ningún registro lleva la frase y el botón al formulario (punto 15).
    static func invitaAlPrimerGasto(esSaldo: Bool, sinRegistros: Bool, mascotaVisible: Bool) -> Bool {
        esSaldo && sinRegistros && mascotaVisible
    }
}

// MARK: - Convenience Initializers

extension YalaEmptyState {
    /// Empty state for no transactions
    static func noTransactions(action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "list.bullet.rectangle",
            title: L10n.Empty.noTransactions,
            message: L10n.Statistics.noRecordsDescription,
            actionTitle: action != nil ? L10n.Transaction.new : nil,
            action: action
        )
    }

    /// Empty state for no search results
    static func noResults() -> YalaEmptyState {
        YalaEmptyState(
            icon: "magnifyingglass",
            title: L10n.Search.noResults,
            message: L10n.Search.tryAnotherTerm
        )
    }

    /// Empty state for no tags
    static func noTags(action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "tag.fill",
            title: L10n.Empty.noTags,
            message: L10n.Empty.tagsDescription,
            actionTitle: action != nil ? L10n.Tag.new : nil,
            action: action
        )
    }

    /// Empty state for no accounts
    static func noAccounts(action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "creditcard.fill",
            title: L10n.Empty.noAccounts,
            message: L10n.Empty.accountsDescription,
            actionTitle: action != nil ? L10n.Account.new : nil,
            action: action
        )
    }

    /// Empty state for no categories
    static func noCategories(action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "folder.fill",
            title: L10n.Empty.noCategories,
            message: L10n.Empty.categoriesDescription,
            actionTitle: action != nil ? L10n.Category.new : nil,
            action: action
        )
    }

    /// Empty state for no budgets
    static func noBudgets(title: String? = nil, action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "chart.pie",
            title: title ?? NSLocalizedString("budgets.empty.title", comment: ""),
            message: NSLocalizedString("budgets.empty.message", comment: ""),
            actionTitle: action != nil ? NSLocalizedString("budgets.new", comment: "") : nil,
            action: action
        )
    }

    /// Empty state for no favorites
    static func noFavorites(action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: "star",
            title: L10n.Empty.noFavorites,
            message: L10n.Favorites.createTemplate,
            actionTitle: action != nil ? L10n.Favorites.new : nil,
            action: action
        )
    }

    // Los estados vacíos de Grupos viven en `GroupsEmptyStepsCard` desde la auditoría UX 2.2 (L12-2).

    /// Empty state for no scheduled payments
    static func noScheduledPayments(icon: String = "calendar.badge.clock", action: (() -> Void)? = nil) -> YalaEmptyState {
        YalaEmptyState(
            icon: icon,
            title: NSLocalizedString("scheduled.empty.title", comment: ""),
            message: NSLocalizedString("scheduled.empty.message", comment: ""),
            actionTitle: action != nil ? NSLocalizedString("scheduled.new", comment: "") : nil,
            action: action
        )
    }
}

#Preview {
    ScrollView {
        VStack(spacing: DS.Spacing.xxxl + DS.Spacing.sm) {
            YalaEmptyState.noTransactions { }
            Divider()
            YalaEmptyState.noResults()
            Divider()
            YalaEmptyState.noTags { }
            Divider()
            YalaEmptyState(icon: "tag.fill", title: L10n.Empty.noData, style: .widget)
                .frame(height: 200)
                .background(.thCard)
        }
    }
    .background(.thBackground)
}
