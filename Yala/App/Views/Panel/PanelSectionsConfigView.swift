//
//  PanelSectionsConfigView.swift
//  Yala
//
//  Sheet to toggle visibility of full Panel sections (macro-level config).
//  Persists to AppPreferences.panelSectionsHidden — synced via iCloud KV.
//
//  Per-widget config inside a section lives in `PanelSectionPreferencesSheet`
//  (P20-03). This sheet also surfaces a "Restore widgets" affordance for any
//  multi-widget section whose widgets are all individually hidden — the only
//  way the user can recover from that state once the section auto-disappears
//  from the Panel.
//
//  Chrome adaptativo al detent (mismo patrón que `PanelSectionPreferencesSheet`):
//   - medium → `Form` plain, fondo material glass nativo iOS 26.
//   - large  → `PanelBackgroundView` + `List.solidCard()` (`.claude/rules/diseno/design-system.md`).
//
//  Decisión 47 de la revisión 2.3 (B1): «Presupuestos en el Panel» —las estrellas que eligen qué presupuestos salen en
//  su tarjeta— vive aquí, con lo demás que decide qué enseña el Panel. Antes era la fila «Presupuestos» de Ajustes, que
//  prometía tus presupuestos y abría otra cosa.
//

import SwiftUI

struct PanelSectionsConfigView: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDetent: PresentationDetent = .medium
    @State private var showingReorderSheet = false
    /// ↻ pregunta antes (revisión por vistas 2.3, PN-8): devolvía el orden original sin aviso.
    @State private var confirmingReset = false

    private var isLargeDetent: Bool { selectedDetent == .large }

    /// «Cifra principal» (YAL-24). En «Solo gastos» no sale: ahí la cifra grande es siempre el gasto.
    private var showsMainFigure: Bool { !sessionState.isExpensesOnlyMode }

    /// Toggleable sections ordered to match the Panel render order (anchors
    /// first, reorderables in user preference). Recomputes when
    /// `appPreferences.panelSectionsOrder` changes, so reordering in the
    /// sub-sheet propagates back to this list immediately.
    private var orderedToggleableSections: [PanelSectionKind] {
        appPreferences.orderedSectionKinds().filter(\.canBeHidden)
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLargeDetent {
                    largeLayout
                } else {
                    mediumLayout
                }
            }
            .navigationTitle(L10n.Panel.SectionsConfig.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        confirmingReset = true
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(DS.Typography.body).fontWeight(.medium)
                            .foregroundStyle(Color.primary)
                    }
                    // Lo que hace de verdad: solo el orden de las secciones; encendidas y apagadas no cambian.
                    .accessibilityLabel(L10n.Panel.SectionsConfig.resetOrder)
                    .accessibilityIdentifier("panel_sections_config_reset")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showingReorderSheet = true
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(DS.Typography.body).fontWeight(.medium)
                            .foregroundStyle(Color.primary)
                    }
                    .accessibilityLabel(L10n.Action.reorder)
                    .accessibilityIdentifier("panel_sections_config_reorder")

                    // Los cambios se aplican al tocarlos: el ✓ solo cierra, y VoiceOver dice «Listo», no «Guardar».
                    YalaSaveButton(action: { dismiss() }, accessibilityName: L10n.Action.done)
                }
            }
            .yalaScreenBackground(isLargeDetent ? .subtle : .transparent)
            // `.alert` y no `confirmationDialog`: anclado a un botón, en iOS 26 este no pinta «Cancelar» (swiftui-ds.md).
            .alert(L10n.Panel.SectionsConfig.resetOrderTitle, isPresented: $confirmingReset) {
                Button(L10n.Action.cancel, role: .cancel) {}
                Button(L10n.Panel.SectionsConfig.resetConfirm) {
                    appPreferences.resetPanelSectionsOrder()
                }
            } message: {
                Text(L10n.Panel.SectionsConfig.resetOrderMessage)
            }
        }
        .yalaSheetDetents([.medium, .large], selection: $selectedDetent)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showingReorderSheet) {
            reorderSheet
        }
    }

    // MARK: - Medium Layout (Form — native iOS 26 glass material)

    private var mediumLayout: some View {
        Form {
            if showsMainFigure {
                Section {
                    CifraGrandeFilaDeAjuste()
                } footer: {
                    Text(CifraGrandeText.Config.hint)
                }
            }

            Section {
                ForEach(orderedToggleableSections, id: \.self) { kind in
                    row(for: kind)
                }
            } footer: {
                Text(L10n.Panel.SectionsConfig.footer)
            }

            Section {
                NavigationLink {
                    BudgetsFavoritesSettingsView()
                } label: {
                    budgetsOnPanelLabel(showsChevron: false)
                }
                .accessibilityIdentifier("panel_sections_config_budgets_on_panel")
            }
        }
    }

    // MARK: - Large Layout (VStack + Divider + solidCard — altura automática)

    private var largeLayout: some View {
        ZStack {
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    let sections = orderedToggleableSections

                    if showsMainFigure {
                        CifraGrandeFilaDeAjuste()
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.vertical, DS.Spacing.md)
                            .solidCard()

                        Text(CifraGrandeText.Config.hint)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, DS.Spacing.sm)
                    }

                    VStack(spacing: DS.Spacing.none) {
                        ForEach(Array(sections.enumerated()), id: \.element) { index, kind in
                            row(for: kind)
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.vertical, DS.Spacing.sm)

                            if index < sections.count - 1 {
                                Divider()
                                    .padding(.leading, DS.Spacing.lg)
                            }
                        }
                    }
                    .padding(.vertical, DS.Chip.paddingV)
                    .solidCard()

                    Text(L10n.Panel.SectionsConfig.footer)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, DS.Spacing.sm)

                    NavigationLink {
                        BudgetsFavoritesSettingsView()
                    } label: {
                        budgetsOnPanelLabel(showsChevron: true)
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.vertical, DS.Spacing.md)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .solidCard()
                    .accessibilityIdentifier("panel_sections_config_budgets_on_panel")
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: - Presupuestos en el Panel (B1)

    /// La fila que abre las estrellas de la tarjeta de Presupuestos. En el `Form` el sistema pinta el chevron.
    private func budgetsOnPanelLabel(showsChevron: Bool) -> some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "chart.pie.fill")
                .font(DS.Typography.body)
                .foregroundStyle(.thAccentText)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Lote23Chico.budgetsOnPanel)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                Text(L10n.Lote23Chico.budgetsOnPanelHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: DS.Spacing.sm)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption).fontWeight(.semibold)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Row (compartido entre ambos layouts)

    /// Si el Panel enseña la sección: la preferencia de la persona y, con el mazo a medias, la puerta del Panel progresivo.
    private func isShownOnPanel(_ kind: PanelSectionKind) -> Bool {
        let hidden = PanelView.parseHiddenSections(appPreferences.resolvedSectionsHidden)
        return !SetupChecklistManager.shared.panelGate().hiddenSections(hidden).contains(kind)
    }

    @ViewBuilder
    private func row(for kind: PanelSectionKind) -> some View {
        let binding = Binding<Bool>(
            // Lee el valor RESUELTO para que el interruptor coincida con lo que el
            // Panel está pintando también antes de que la siembra haya corrido. Con
            // Primeros pasos a medias, además, lo que la puerta del Panel progresivo
            // aún oculta sale apagado: encenderlo lo enseña enseguida (6-dic-2026).
            get: { isShownOnPanel(kind) },
            set: { isVisible in
                SetupChecklistManager.shared.setSectionOpenedByHand(kind, isVisible: isVisible)
                // Antes de la primera edición hay que fijar los predeterminados: la
                // lectura los resuelve mientras el centinela está apagado, así que sin
                // esto el cambio se escribiría y el interruptor volvería solo a su sitio.
                appPreferences.materializePanelDefaultsIfNeeded()
                var hidden = Set(appPreferences.resolvedSectionsHidden)
                if isVisible { hidden.remove(kind.rawValue) } else { hidden.insert(kind.rawValue) }
                // Orden canónico: dos secuencias de toggles que dejan el mismo
                // conjunto producen el mismo array. Con `Array(set)` el orden era
                // aleatorio y el `didSet` —que compara arrays— escribía y empujaba a
                // iCloud KV en cambios que no cambiaban nada. Daba igual mientras la
                // lista estaba casi siempre vacía; con tres secciones ocultas de
                // fábrica, ya no.
                appPreferences.panelSectionsHidden = PanelSectionKind.allCases
                    .map(\.rawValue)
                    .filter { hidden.contains($0) }
            }
        )

        let isEmpty = appPreferences.isSectionEffectivelyEmpty(kind)

        Toggle(isOn: binding) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: kind.iconName)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(kind.configTitle)
                        .font(DS.Typography.body)
                    Text(kind.configDescription)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if isEmpty {
                        Text(L10n.Panel.SectionsConfig.emptySection)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if isEmpty {
                    Spacer(minLength: 0)
                    Button {
                        // Punto de entrada único con el botón del sheet de
                        // preferencias de sección. Antes duplicaba aquí el cuerpo del
                        // reset —escribiendo `[]`, que enciende TODOS los widgets— y
                        // además sin cancelar el guardado pendiente.
                        appPreferences.applyDefaults(for: kind)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(DS.Typography.body).fontWeight(.medium)
                            .foregroundStyle(Color.primary)
                    }
                    .accessibilityLabel(
                        L10n.Panel.SectionsConfig.restoreWidgets(kind.configTitle)
                    )
                }
            }
        }
        .accessibilityLabel(L10n.Accessibility.toggleSection(kind.configTitle))
        .accessibilityHint(kind.configDescription)
        .accessibilityIdentifier("panel_section_toggle_\(kind.rawValue)")
    }

    // MARK: - Reorder Sub-Sheet (List + .onMove, medium detent)

    private var reorderSheet: some View {
        NavigationStack {
            let displayKinds = appPreferences.orderedSectionKinds()
                .filter { $0 != .accounts && $0 != .health }

            List {
                ForEach(displayKinds, id: \.self) { kind in
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: kind.iconName)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thAccentText)
                            .frame(width: 28)
                        Text(kind.localizedTitle)
                            .font(DS.Typography.body)
                    }
                    .accessibilityIdentifier("panel_sections_reorder_row_\(kind.rawValue)")
                }
                .onMove { source, destination in
                    DS.Haptic.selection()
                    appPreferences.movePanelSection(from: source, to: destination)
                }
                .deleteDisabled(true)
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(L10n.Action.reorder)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(
                        action: { showingReorderSheet = false },
                        accessibilityID: "panel_sections_reorder_done",
                        accessibilityName: L10n.Action.done
                    )
                }
            }
        }
        .yalaSheetDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

#if DEBUG
#Preview {
    PanelSectionsConfigView()
        .environment(AppPreferences(defaults: .standard))
}
#endif
