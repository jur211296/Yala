//
//  PanelFilterAndWidgetsSection.swift
//  Yala
//
//  Multi-widget sections auto-hide when every widget is individually hidden;
//  single-widget sections only hide when the section itself is toggled off.
//

import SwiftData
import SwiftUI

struct PanelFilterAndWidgetsSection: View {
    let viewModel: PanelViewModel
    let sessionState: SessionState
    let defaultCurrencyCodeRaw: String
    let showVariations: Bool
    @Binding var sectionPrefsPresentation: PanelSectionKind?
    @Binding var showBudgetFavoritesSettings: Bool
    @Binding var showCustomPeriodPicker: Bool
    /// Abre la hoja de Filtros del Panel al tocar una cápsula de «Filtros aplicados» (UX 2.2 · L8-17).
    var onOpenFilters: (() -> Void)? = nil
    /// Panel progresivo (19-nov-2026): con Primeros pasos a medias la barra de período y filtros no sale; solo los widgets
    /// que la persona ya abrió (`PrimerosPasosPanelGate.showsFilterBar`).
    var showsFilterBar: Bool = true
    /// El turno de la barra de filtros en la cascada de abrir el Panel; las secciones van detrás.
    var primerTurno: Int = 0

    var body: some View {
        // `xxl` (32) y no `md` (12): entre dos sections tiene que haber MÁS
        // aire que entre un título y su contenido (`PanelSection.headerSpacing`,
        // 8). Invertida, la proximidad hacía que cada título se leyera como
        // pie de la section anterior en vez de cabecera de la suya.
        VStack(alignment: .leading, spacing: DS.Spacing.xxl) {
            let allVisibleSections = PanelSectionKind.allCases.filter { kind in
                viewModel.isSectionVisible(kind) && viewModel.hasAnyVisibleWidget(in: kind)
            }
            let orderedVisibleSections = viewModel.orderedPanelSections(allVisibleSections)

            // «Tus finanzas» (cuentas + salud) ya no vive aquí: la monta `PanelView` en su cabecera, que en una
            // ventana ancha la pone al lado del saldo.

            // Filter bar sits between Tu panorama and the thematic sections —
            // period + chips travel with the widgets they affect, not with the hero.
            if showsFilterBar {
                PanelFilterControlBar(
                    viewModel: viewModel,
                    sessionState: sessionState,
                    showCustomPeriodPicker: $showCustomPeriodPicker,
                    onOpenFilters: onOpenFilters
                )
                .entradaDePanel(turno: primerTurno)
            }

            let thematicSections = orderedVisibleSections.filter {
                $0 != .accounts && $0 != .health
            }
            ForEach(thematicSections, id: \.self) { kind in
                sectionView(for: kind)
                    .entradaDePanel(
                        turno: primerTurno + (showsFilterBar ? 1 : 0) + (thematicSections.firstIndex(of: kind) ?? 0))
            }
        }
        // Al cambiar de período, las cifras de los widgets ruedan dígito a dígito (YAL-29).
        .environment(\.cifrasRuedan, true)
    }

    // MARK: - Section Routing

    @ViewBuilder
    private func sectionView(for kind: PanelSectionKind) -> some View {
        switch kind {
        case .accounts, .health:
            let _ = assertionFailure("\(kind) should be rendered inside PanelPanoramaSection (PanelView)")
            EmptyView()
        case .tendencias, .distribucion, .planificacion, .latestRecords, .tools:
            PanelThematicSection(
                kind: kind,
                viewModel: viewModel,
                sessionState: sessionState,
                defaultCurrencyCodeRaw: defaultCurrencyCodeRaw,
                showVariations: showVariations,
                showBudgetFavoritesSettings: $showBudgetFavoritesSettings,
                onPreferences: kind.hasMultipleWidgets
                    ? { sectionPrefsPresentation = kind }
                    : nil
            )
        }
    }
}
