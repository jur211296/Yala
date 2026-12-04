//
//  PanelThematicSection.swift
//  Yala
//
//  Single thematic Panel section. Omitted entirely when no widget is visible.
//
//  P20-11:
//   - Accepts `.latestRecords` and `.tools` kinds (previously routed via default).
//   - Section-level footer CTA for Tendencias/Distribución/Últimos registros.
//   - Planificación uses per-widget full-width layout with inline footer per
//     widget (semantic "footer pertenece al widget"). Same layout on iPhone
//     and iPad — trade-off is more vertical space in exchange for consistency.
//

import SwiftUI

struct PanelThematicSection: View {
    let kind: PanelSectionKind
    let viewModel: PanelViewModel
    let sessionState: SessionState
    @Environment(SceneNavigation.self) private var navigation
    let defaultCurrencyCodeRaw: String
    let showVariations: Bool
    @Binding var showBudgetFavoritesSettings: Bool
    var onPreferences: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// El pliegue del iPhone Duo abierto en horizontal: cada par de Planificación pone uno a cada lado.
    @State private var fold: ClosedRange<CGFloat>?

    var body: some View {
        let widgets = viewModel.activeWidgets(in: kind)
        if !widgets.isEmpty {
            PanelSection(
                title: kind.localizedTitle,
                onPreferences: onPreferences,
                onSeeMore: seeMoreAction,
                seeMoreAccessibilityLabel: seeMoreAccessibilityLabel,
                seeMoreAccessibilityHint: seeMoreAccessibilityHint,
                titleAccessory: titleAccessory,
                content: { contentView(widgets: widgets) },
                footer: { footerView() }
            )
            // `.contain` BEFORE the section id: a bare identifier on this
            // container overwrites children (Mini only saw `panel_section_tools`).
            // Keeps `panel_section_<kind>` AND child ids such as
            // `panel_exchange_rate_widget`. Ticket: qa_cloud-fx-rates-blob-dos-caras.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("panel_section_\(kind.rawValue)")
        }
    }

    // MARK: - Junto al título

    /// El «?» de «Últimos registros» va en la fila del título, antes del chevron: la tarjeta empieza directo en su
    /// primera fila (card gisw). Abre la misma ayuda que antes llevaba la tarjeta arriba a la derecha.
    private var titleAccessory: AnyView? {
        switch kind {
        case .latestRecords:
            return AnyView(PanelRecentRecordsInfoButton(viewModel: viewModel, currencyCode: defaultCurrencyCodeRaw))
        case .tendencias, .distribucion, .planificacion, .tools, .health, .accounts:
            return nil
        }
    }

    // MARK: - "Ver más" inline (chevron)

    private var seeMoreAction: (() -> Void)? {
        switch kind {
        case .tendencias:
            return { viewModel.navigateToStatistics(.trends, in: navigation) }
        case .distribucion:
            return { viewModel.navigateToStatistics(.categories, in: navigation) }
        case .latestRecords:
            return { sessionState.navigateToRecordsStandalone() }
        case .planificacion, .tools, .health, .accounts:
            return nil
        }
    }

    private var seeMoreAccessibilityLabel: String? {
        switch kind {
        case .tendencias: return L10n.Panel.seeMoreInTrends
        case .distribucion: return L10n.Panel.seeMoreInDistribution
        case .latestRecords: return L10n.Panel.seeAllRecords
        case .planificacion, .tools, .health, .accounts: return nil
        }
    }

    private var seeMoreAccessibilityHint: String? {
        switch kind {
        case .tendencias: return L10n.Panel.seeMoreHintTrends
        case .distribucion: return L10n.Panel.seeMoreHintDistribution
        case .latestRecords: return L10n.Panel.seeMoreHintRecords
        case .planificacion, .tools, .health, .accounts: return nil
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func contentView(widgets: [WidgetConfig]) -> some View {
        if kind == .planificacion {
            // Per-widget footer para Planificación. PP2-06b: usamos makeLayoutRows para
            // habilitar el half-pair de widgets `.small`; en esos pares el footer se
            // omite porque el chevron del `PanelSmallWidgetHeader` ya cumple el rol del
            // CTA. Widgets full-width (M/L) conservan su footer dedicado.
            let rows = WidgetConfigManager.makeLayoutRows(
                for: widgets,
                columns: DS.Adaptive.columns(sizeClass)
            )
            VStack(spacing: DS.Spacing.lg) {
                ForEach(rows) { row in
                    switch row.type {
                    case .fullWidth(let config):
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                            planificacionWidget(for: config)
                            planificacionFooter(for: config.type)
                        }
                    case .halfWidthPair(let left, let right):
                        // El par mide el alto del más alto y los dos lo llenan: con texto grande Presupuestos crecía y
                        // Pagos planificados no, y la fila quedaba desigual. Cada tarjeta sigue midiendo como mínimo
                        // `WidgetSize.smallHeight`, así que con texto normal no cambia.
                        let pair = foldAwarePairLayout(spacing: DS.Spacing.lg, fold: fold)
                        pair {
                            planificacionWidget(for: left)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                .clipped()
                            if let right {
                                planificacionWidget(for: right)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                    .clipped()
                            } else {
                                Color.clear.frame(maxWidth: .infinity)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .readsVerticalFold($fold)
        } else {
            PanelWidgetsGrid(
                widgets: widgets,
                viewModel: viewModel,
                sessionState: sessionState,
                defaultCurrencyCodeRaw: defaultCurrencyCodeRaw,
                showVariations: showVariations,
                showBudgetFavoritesSettings: $showBudgetFavoritesSettings
            )
        }
    }

    @ViewBuilder
    private func planificacionWidget(for config: WidgetConfig) -> some View {
        PanelWidgetRouter(
            config: config,
            viewModel: viewModel,
            sessionState: sessionState,
            currencyCode: defaultCurrencyCodeRaw,
            showVariations: showVariations,
            reduceMotion: reduceMotion,
            showBudgetFavoritesSettings: $showBudgetFavoritesSettings
        )
    }

    // MARK: - Planificación per-widget footer

    @ViewBuilder
    private func planificacionFooter(for type: WidgetType) -> some View {
        switch type {
        case .budgets:
            PanelSectionFooterButton(
                title: L10n.Panel.seeBudgets,
                hint: L10n.Panel.seeMoreHintBudgets,
                action: { navigation.navigateToBudgets() }
            )
        case .scheduledPayments:
            PanelSectionFooterButton(
                title: L10n.Panel.seeScheduledPayments,
                hint: L10n.Panel.seeMoreHintScheduled,
                action: { navigation.navigateToScheduledPayments() }
            )
        default:
            EmptyView()
        }
    }

    /// Footer vacío a nivel sección — el CTA "ver más" ahora vive como
    /// chevron inline en el header (`onSeeMore`). Planificación mantiene
    /// su propio footer por widget vía `planificacionFooter(for:)`.
    @ViewBuilder
    private func footerView() -> some View {
        EmptyView()
    }
}
