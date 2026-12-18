//
//  PlanningView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftUI

// MARK: - Planning Tab Enum

enum PlanningTab: String, CaseIterable, Identifiable {
    case budgets
    case scheduledPayments
    /// Compras en cuotas con tarjeta (Cuotas 2.4, lote P04).
    case installments
    /// Ahorros con metas atadas a tus cuentas (Metas 2.4, lote P06).
    case goals

    var id: String { rawValue }

    /// El nombre largo, el de Más y los tutoriales («Pagos planificados»).
    var displayName: String {
        switch self {
        case .budgets: return L10n.Planning.budgets
        case .scheduledPayments: return L10n.Planning.scheduledPayments
        case .installments: return Cuotas24Text.chipCuotas
        case .goals: return Metas24Text.chipMetas
        }
    }

    /// El nombre del chip: con tres chips, «Pagos planificados» pasa a «Planificados» (Cuotas 2.4).
    var chipTitle: String {
        switch self {
        case .budgets: return L10n.Planning.budgets
        case .scheduledPayments: return Cuotas24Text.chipPlanificados
        case .installments: return Cuotas24Text.chipCuotas
        case .goals: return Metas24Text.chipMetas
        }
    }

    var icon: String {
        switch self {
        case .budgets: return "chart.pie.fill"
        case .scheduledPayments: return "calendar.badge.clock"
        case .installments: return "creditcard.fill"
        case .goals: return "target"
        }
    }
}

// MARK: - Planning View

struct PlanningView: View {

    // MARK: - Environment

    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.yalaTheme) private var theme

    // MARK: - State

    @State private var selectedTab: PlanningTab = .budgets
    @State private var isPresentingSettings = false
    @State private var showFavoritesSettings = false
    @Namespace private var tabAnimation
    /// El ancho visible de la fila de chips. Vive aquí, fuera del `.id(selectedTab)` que rehace el split: la fila nueva nace
    /// con el hueco ya calculado y el desplazamiento al chip elegido no se queda corto.
    @State private var chipsViewportWidth: CGFloat = 0

    // MARK: - Body

    /// Lista y detalle (`ListDetailSplit`): en ventana ancha, la lista y el presupuesto o pago abierto a
    /// la vez; en compacta se pliega solo a la pila de siempre (ADR «Yala se adapta por espacio, no por
    /// dispositivo»). Los `navigationDestination` de la columna de lista presentan en la de detalle.
    var body: some View {
        ListDetailSplit {
            listColumn
        } detail: {
            // Pila propia: lo que el detalle empuja por su cuenta (las gráficas de un presupuesto) necesita una pila en
            // ESTA columna; sin ella su botón no hacía nada (auditoría UX 2.2, lote 9).
            NavigationStack {
                ContentUnavailableView(L10n.Planning.detailPlaceholder, systemImage: ConfigurableTab.planning.iconName)
                    .yalaScreenBackground(.panel)
                    .accessibilityIdentifier("planning_detail_placeholder")
                    .marksEmptyDetailColumn()
            }
        }
        // Cambiar de chip rehace el split: lo abierto en el detalle (un presupuesto o un pago) lo guarda el split, y su
        // destino lo registra la lista del chip, que se desmonta. Sin esto, en ancho la columna quedaba en negro con el
        // triángulo amarillo de SwiftUI; rehacer solo la pila del detalle no bastaba (lote 9). Con la identidad del chip
        // vuelve a «Elige un presupuesto o un pago» (lote P1, ticket `ipad-planning-chip-switch-leaves-a-detail-without-destination`).
        .id(selectedTab)
    }

    private var listColumn: some View {
            VStack(spacing: DS.Spacing.none) {
                // Contextual guide for current planning tab
                planningGuide
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.xs)

                tabContent
            }
            .navigationChipsInset {
                navigationChipsBar
            }
            .yalaScreenBackground(.panel)
            .navigationTitle(L10n.Planning.title)
            .navigationBarTitleDisplayMode(.large)
            .prefersToolbarItemsInVerticalBar()
            .toolbar {
                // Favorites button (only for budgets tab)
                if selectedTab == .budgets {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showFavoritesSettings = true
                        } label: {
                            Image(systemName: "star.fill")
                                .font(DS.Typography.body).fontWeight(.medium)
                                .foregroundStyle(DS.Semantic.favoriteIcon)
                        }
                        // Abre los presupuestos favoritos del widget, no plantillas (VoiceOver decía «Plantillas
                        // favoritas»; auditoría UX 2.2, lote 9).
                        .accessibilityLabel(L10n.Settings.budgetsFavorites)
                    }

                    // iOS 26 spacer creates separate glass groups
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }

                // Profile button
                ProfileToolbarItem {
                    isPresentingSettings = true
                }
            }
            .sheet(isPresented: $isPresentingSettings) {
                ProfileView()
            }
            .sheet(isPresented: $showFavoritesSettings) {
                NavigationStack {
                    BudgetsFavoritesSettingsView()
                }
            }
            .onAppear {
                // Sync with SessionState on appear
                selectedTab = navigation.selectedPlanningTab
            }
            .onChange(of: selectedTab) { _, newValue in
                // Keep SessionState in sync
                navigation.selectedPlanningTab = newValue
            }
            // Un destino que llega con Planificación ya a la vista (la alerta de un presupuesto con «Pagos» elegido) cambia
            // el chip; antes solo se leía al aparecer y la alerta no abría nada (UX 2.2 · L9-5).
            .onChange(of: navigation.selectedPlanningTab) { _, newValue in
                if selectedTab != newValue { selectedTab = newValue }
            }
    }

    // MARK: - Tab Content

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .budgets:
            budgetsContent
        case .scheduledPayments:
            scheduledPaymentsContent
        case .installments:
            CuotasListView()
        case .goals:
            MetasListView()
        }
    }

    // MARK: - Navigation Chips Bar

    private var navigationChipsBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                PlanningChipsLayout(viewportWidth: chipsViewportWidth, leadingMargin: DS.Spacing.lg, baseSpacing: DS.Spacing.sm) {
                    ForEach(PlanningTab.allCases) { tab in
                        navigationChipButton(for: tab)
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
            }
            .fadesTowardVerticalBar()
            // Al pulsar, el cristal del chip se hincha por encima de su cápsula y el scroll lo recortaba en recto arriba y
            // abajo (card nawy). Cabe en el aire de `navigationChipsInset`, como en Estadísticas.
            .scrollClipDisabled()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { chipsViewportWidth = $0 }
            // Elegir un chip rehace el split (`.id(selectedTab)`) y con él esta fila, que nacía al principio: «Metas», el
            // cuarto, quedaba elegido y fuera de la pantalla (YAL-133). Se coloca al aparecer, sin animación. El id es el
            // del `ForEach`.
            .onAppear { proxy.scrollTo(selectedTab.id, anchor: .center) }
        }
    }

    private func navigationChipButton(for tab: PlanningTab) -> some View {
        NavigationChipButton(
            title: tab.chipTitle, icon: tab.icon, isSelected: selectedTab == tab, showsTitleWhenUnselected: true
        ) {
            // Los dos a la vez: el chip rehace el split (`.id(selectedTab)`), y el `onAppear` del nuevo lee
            // `navigation.selectedPlanningTab` antes de que el `onChange` del viejo llegue a escribirlo; sin esto el chip
            // volvía al anterior (medido en el iPad, lote P1).
            navigation.selectedPlanningTab = tab
            selectedTab = tab
        }
        .accessibilityIdentifier("planning_chip_\(tab.rawValue)")
    }

    // MARK: - Contextual Guide

    @ViewBuilder
    private var planningGuide: some View {
        switch selectedTab {
        case .budgets:
            ContextualGuideBanner.budgets()
        case .scheduledPayments:
            ContextualGuideBanner.scheduledPayments()
        case .installments, .goals:
            EmptyView()
        }
    }

    // MARK: - Content Views

    private var budgetsContent: some View {
        BudgetsListView()
    }

    private var scheduledPaymentsContent: some View {
        ScheduledPaymentsView()
    }
}

// MARK: - Fila de chips

/// La fila de chips con el hueco de siempre, salvo cuando el borde de la pantalla cae justo entre dos chips: ahí se mueve
/// lo mínimo para que uno asome cortado y se note que hay más (YAL-133, iPhone SE con texto XXL).
struct PlanningChipsLayout: Layout {
    let viewportWidth: CGFloat
    let leadingMargin: CGFloat
    let baseSpacing: CGFloat

    /// Lo que tiene que quedar dentro y fuera de la pantalla para que un chip se lea como cortado: el remate redondo de la
    /// cápsula y algo de su nombre.
    static let minimumCut: CGFloat = 20

    /// El hueco entre chips con la fila al principio. Es `baseSpacing` si todos caben o si el borde ya corta alguno.
    static func spacing(widths: [CGFloat], viewport: CGFloat, leading: CGFloat, base: CGFloat) -> CGFloat {
        guard viewport > 0, widths.count > 1 else { return base }
        let gaps = CGFloat(widths.count - 1)
        guard leading + widths.reduce(0, +) + gaps * base + leading > viewport else { return base }

        var start = leading
        var last: (index: Int, end: CGFloat)?
        for (index, width) in widths.enumerated() {
            guard start + minimumCut <= viewport else { break }
            let end = start + width
            if end - minimumCut >= viewport { return base }
            last = (index, end)
            start = end + base
        }
        // Tras el último no hay nada que anunciar.
        guard let last, last.index < widths.count - 1 else { return base }
        // Si al siguiente le falta poco para asomar, se juntan un poco; si no, se separan y el que se corta es el último a
        // la vista.
        let squeeze = (last.end + base + minimumCut - viewport) / CGFloat(last.index + 1)
        if squeeze <= base / 2 { return base - squeeze }
        // El primero no se mueve con el hueco.
        guard last.index > 0 else { return base }
        return base + (viewport + minimumCut - last.end) / CGFloat(last.index)
    }

    private func spacing(for sizes: [CGSize]) -> CGFloat {
        Self.spacing(widths: sizes.map(\.width), viewport: viewportWidth, leading: leadingMargin, base: baseSpacing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let gaps = CGFloat(max(0, sizes.count - 1)) * spacing(for: sizes)
        return CGSize(width: sizes.reduce(0) { $0 + $1.width } + gaps, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let gap = spacing(for: sizes)
        var x = bounds.minX
        for (subview, size) in zip(subviews, sizes) {
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
            x += size.width + gap
        }
    }
}
