//
//  CategorySelectorSheet.swift
//  Yala
//
//  Shared hierarchical category/subcategory selector used by filter views.
//

import SwiftData
import SwiftUI

/// Hierarchical category selector sheet with subcategory selection.
/// Used by both RecordsFiltersView and ExportFiltersStepView.
struct CategorySelectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme

    // MARK: - Data

    let categories: [Category]
    let subcategories: [Subcategory]

    // MARK: - Selection Binding

    @Binding var selectedSubcategories: Set<PersistentIdentifier>

    /// Las subcategorías que están en la OTRA lista de la hoja de Registros («Ocultar» mirando «Mostrar solo», o al revés).
    /// Se marcan con el contorno de cuentas, etiquetas y monedas, también en la fila de su categoría plegada: elegir
    /// Comida entera las pasa a esta lista, y antes no se veía que una ya estaba en la otra (ticket
    /// `combined-filters-edge-cases-after-option-b`, borde 1). Exportar no tiene dos listas y lo deja vacío.
    var otherListSubcategories: Set<PersistentIdentifier> = []
    /// El color del contorno: rojo si la otra lista es la de lo oculto, el acento si es la de lo visto solo.
    var otherListMarkColor: Color = .clear
    /// Enseña también las subcategorías ocultas en Ajustes, al final y marcadas. Lo pide la hoja de Filtros (REG-26);
    /// Exportar sigue enseñando solo las visibles.
    var showsHidden = false

    // MARK: - Local State

    @State private var expandedCategories: Set<PersistentIdentifier> = []

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                    SectionBox(title: L10n.Filters.selectCategories) {
                        VStack(spacing: DS.Spacing.none) {
                            selectAllRow

                            SubsectionDivider()

                            ForEach(Array(categories.enumerated()), id: \.element.id) {
                                index, category in
                                VStack(spacing: DS.Spacing.none) {
                                    categoryRow(category)

                                    if expandedCategories.contains(category.persistentModelID) {
                                        ForEach(shownSubcategories(for: category)) {
                                            subcategory in
                                            SubsectionDivider()
                                            subcategoryRow(subcategory, category: category)
                                        }
                                    }
                                }

                                if index < categories.count - 1 {
                                    SubsectionDivider()
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Filters.selectCategories)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                    .accessibilityIdentifier("category_selector_back")
                }
            }
        }
    }

    // MARK: - Select All Row

    private var selectAllRow: some View {
        Button {
            // Guard: prevent action if subcategories not yet loaded
            guard !subcategories.isEmpty else { return }

            // Toggle logic:
            // - If everything is selected → clear (no filter = "Todas")
            // - Otherwise → select all
            if isEverythingSelected {
                selectedSubcategories.removeAll()
            } else {
                selectedSubcategories = Set(subcategories.map { $0.persistentModelID })
            }
        } label: {
            HStack {
                // Show "Deselect" only when everything is explicitly selected
                Text(isEverythingSelected ? L10n.Filters.deselectAll : L10n.Filters.selectAll)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)

                Spacer()

                Image(systemName: isEverythingSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(
                        isEverythingSelected
                            ? theme.accentText : theme.secondaryText.opacity(0.4)
                    )
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.FormRow.paddingV)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Category Row

    /// La fila entera elige o quita la categoría (con todas sus subcategorías), y el chevrón de al lado la despliega
    /// (revisión 2.3, decisión 15, F3). Antes la fila desplegaba y elegir pedía atinar a un círculo de 17 pt que VoiceOver
    /// llamaba «Seleccionar todo» en las once categorías.
    private func categoryRow(_ category: Category) -> some View {
        let isExpanded = expandedCategories.contains(category.persistentModelID)
        let isFullySelected = selectionIcon(for: category) == "checkmark.circle.fill"
        return HStack(spacing: DS.Spacing.none) {
            Button {
                toggleCategory(category)
            } label: {
                HStack(spacing: DS.Spacing.md) {
                    Circle()
                        .fill(colorForHex(category.colorHex))
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: category.iconName ?? "tag")
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.white)
                                .accessibilityHidden(true)
                        )
                        .overlay { otherListMark(hasSubcategoryInOtherList(category)) }

                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(category.name)
                            .font(DS.Typography.body)
                            .foregroundStyle(.primary)

                        Text(caption(for: category))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: DS.Spacing.sm)

                    Image(systemName: selectionIcon(for: category))
                        .foregroundStyle(
                            isNoneSelected(for: category)
                                ? theme.secondaryText.opacity(0.4)
                                : theme.accentText
                        )
                        .accessibilityHidden(true)
                }
                .padding(.leading, DS.Spacing.lg)
                .padding(.vertical, DS.FormRow.paddingV)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(category.name)
            .accessibilityValue(caption(for: category))
            .accessibilityAddTraits(isFullySelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityIdentifier("category_selector_row")

            Button {
                toggleExpanded(category)
            } label: {
                Image(systemName: "chevron.down")
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
                    .foregroundStyle(.tertiary)
                    .frame(width: FilterChipView.closeHitSize, height: FilterChipView.closeHitSize)
                    .contentShape(Rectangle())
                    .accessibilityHidden(true)
            }
            .buttonStyle(.plain)
            .padding(.trailing, DS.Spacing.xs)
            .accessibilityLabel(
                isExpanded
                    ? L10n.RecordsQuickFilters23.collapse(category.name)
                    : L10n.RecordsQuickFilters23.expand(category.name)
            )
            .accessibilityIdentifier("category_selector_expand")
        }
    }

    // MARK: - Subcategory Row

    private func subcategoryRow(_ subcategory: Subcategory, category: Category) -> some View {
        Button {
            if selectedSubcategories.contains(subcategory.persistentModelID) {
                selectedSubcategories.remove(subcategory.persistentModelID)
            } else {
                selectedSubcategories.insert(subcategory.persistentModelID)
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Circle()
                    .fill(colorForHex(subcategory.colorHex ?? category.colorHex))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: subcategory.iconName ?? "tag")
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.white)
                            .accessibilityHidden(true)
                    )
                    .overlay { otherListMark(otherListSubcategories.contains(subcategory.persistentModelID)) }

                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(subcategory.name)
                        .foregroundStyle(.primary)
                        .font(DS.Typography.body)

                    if !subcategory.isVisible {
                        Text(RegistrosFiltros24Text.hidden)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                let isSelected = selectedSubcategories.contains(subcategory.persistentModelID)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(
                        isSelected ? theme.accentText : theme.secondaryText.opacity(0.4)
                    )
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Chip.paddingH)
            .padding(.leading, DS.Spacing.xxxxl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    /// El contorno de lo que está en la otra lista, por fuera del círculo para no tapar el icono.
    @ViewBuilder
    private func otherListMark(_ isInOtherList: Bool) -> some View {
        if isInOtherList {
            Circle()
                .strokeBorder(otherListMarkColor, lineWidth: 1.5)
                .padding(-DS.Spacing.xxs)
                .accessibilityHidden(true)
        }
    }

    private func hasSubcategoryInOtherList(_ category: Category) -> Bool {
        !otherListSubcategories.isEmpty
            && shownSubcategories(for: category).contains { otherListSubcategories.contains($0.persistentModelID) }
    }

    private var visibleSubcategories: [Subcategory] {
        subcategories.filter { $0.isVisible }
    }

    private func shownSubcategories(for category: Category) -> [Subcategory] {
        let own = subcategories.filter { $0.category == category }
        let visible = own.filter(\.isVisible)
        return showsHidden ? visible + own.filter { !$0.isVisible } : visible
    }

    /// Lo elegido de la categoría y, si está oculta, su marca: «Todas las subcategorías · Oculta».
    private func caption(for category: Category) -> String {
        let summary = selectionSummary(for: category)
        return showsHidden && !category.isVisible ? "\(summary) · \(RegistrosFiltros24Text.hidden)" : summary
    }

    private var isEverythingSelected: Bool {
        // Check against ALL subcategories, not just visible ones
        let allIDs = Set(subcategories.map { $0.persistentModelID })
        return !allIDs.isEmpty && selectedSubcategories == allIDs
    }

    private func toggleExpanded(_ category: Category) {
        let id = category.persistentModelID
        if expandedCategories.contains(id) {
            expandedCategories.remove(id)
        } else {
            expandedCategories.insert(id)
        }
    }

    private func toggleCategory(_ category: Category) {
        let subs = shownSubcategories(for: category)
        let allSelected = subs.allSatisfy { selectedSubcategories.contains($0.persistentModelID) }

        if allSelected {
            subs.forEach { selectedSubcategories.remove($0.persistentModelID) }
        } else {
            subs.forEach { selectedSubcategories.insert($0.persistentModelID) }
        }
    }

    private func isNoneSelected(for category: Category) -> Bool {
        let subs = shownSubcategories(for: category)
        return !subs.contains { selectedSubcategories.contains($0.persistentModelID) }
    }

    private func selectionIcon(for category: Category) -> String {
        let subs = shownSubcategories(for: category)
        if subs.isEmpty { return "circle" }

        let selectedCount = subs.filter { selectedSubcategories.contains($0.persistentModelID) }
            .count
        if selectedCount == 0 { return "circle" }
        if selectedCount == subs.count { return "checkmark.circle.fill" }
        return "minus.circle.fill"
    }

    private func selectionSummary(for category: Category) -> String {
        let subs = shownSubcategories(for: category)
        let total = subs.count
        let selected = subs.count(where: { selectedSubcategories.contains($0.persistentModelID) })

        if total == 0 { return L10n.Filters.noSubcategories }
        if selected == 0 { return L10n.Filters.noneSelected }
        if selected == total { return L10n.Filters.allSubcategories }
        return "\(selected) / \(total)"
    }
}
