//
//  SubcategorySelectorSheet.swift
//  Yala
//
//  Created by Yala - New Transaction Form.
//

import SwiftData
import SwiftUI

// MARK: - Subcategory Selector Sheet

/// Sheet para seleccionar una subcategoría agrupada por categoría
struct SubcategorySelectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var viewModel = SubcategorySelectorViewModel()
    /// Buscador de la hoja (UX 2.2 · L2-3): nombre de la categoría y de su grupo, sin tildes ni mayúsculas; y desde la
    /// decisión 21 de 2.3 (C3), las palabras del día a día de cada categoría sembrada («café», «uber», «menú»).
    @State private var searchText = ""

    private var isSearching: Bool { !CategorySearchLogic.folded(searchText).isEmpty }

    private var visibleGroups: [(category: Category, subcategories: [Subcategory])] {
        CategorySearchLogic.filter(
            viewModel.groupedSubcategories,
            query: searchText,
            groupName: { $0.name },
            itemName: { $0.name },
            itemWords: { CategoryEverydayWords.words(forName: $0.name) }
        )
    }

    @Binding var selectedSubcategory: Subcategory?
    let transactionType: TransactionType
    /// Grupos B · card 7: el gasto de grupo ofrece también las categorías de ingreso (una venta), con «Gasto | Ingreso»
    /// arriba. Abre en el tipo de lo que ya está elegido. Solo lo pide ese formulario: los demás selectores no cambian.
    var offersIncome: Bool = false
    @State private var shownType: TransactionType = .expense
    @Environment(\.yalaTheme) private var theme

    /// Cómo abre la hoja (`SelectorSheetSizing`): `.mediumFirst` desde un registro nuevo, `.large` en el resto.
    var sizing: SelectorSheetSizing = .large
    /// «Devolución de un gasto registrado», fijo al pie. Solo sale si la pantalla lo pide: la hoja se cierra y quien la
    /// presentó abre el buscador de gastos.
    var onDevolucion: (() -> Void)? = nil
    @State private var selectedDetent: PresentationDetent = .medium
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var sheetBackground: YalaBackgroundVariant {
        guard sizing == .mediumFirst else { return .subtle }
        return sizing.background(
            selectedDetent: selectedDetent,
            usesLargeSheets: usesLargeSheets,
            dynamicTypeSize: dynamicTypeSize
        )
    }

    private let columns = [
        GridItem(.flexible(), spacing: DS.Spacing.md),
        GridItem(.flexible(), spacing: DS.Spacing.md),
        GridItem(.flexible(), spacing: DS.Spacing.md),
        GridItem(.flexible(), spacing: DS.Spacing.md),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    if offersIncome {
                        typePill
                    }
                    if viewModel.isEmpty {
                        YalaEmptyState(
                            icon: "tag.fill",
                            title: L10n.Empty.activateCategoriesTitle,
                            message: L10n.Empty.activateCategoriesMessage,
                            actionTitle: L10n.Empty.activateCategoriesAction,
                            action: {
                                // Una petición: el centinela de la semilla no la anula (card omw5).
                                seedDefaultCategoriesOnUserRequest(in: modelContext)
                                seedSystemGroupCategoriesIfNeeded(in: modelContext)
                                viewModel.loadData()
                            }
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, DS.Spacing.xxxl)
                    } else {
                        // Recientes section (if any). Mientras se busca, solo los resultados.
                        if !isSearching, !viewModel.recentSubcategories.isEmpty {
                            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                                HStack(spacing: DS.Spacing.sm) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(DS.Typography.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityHidden(true)
                                    Text(L10n.Common.recent)
                                        .font(DS.Typography.headline)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.leading, DS.Spacing.xs)

                                LazyVGrid(columns: columns, spacing: DS.Spacing.md) {
                                    ForEach(viewModel.recentSubcategories, id: \.persistentModelID) {
                                        subcategory in
                                        SubcategoryGridItem(
                                            subcategory: subcategory,
                                            categoryColor: subcategory.safeCategory.colorHex,
                                            isSelected: isSelected(subcategory),
                                            action: {
                                                DS.Haptic.selection()
                                                selectedSubcategory = subcategory
                                                dismiss()
                                            }
                                        )
                                    }
                                }
                            }

                            Divider()
                                .padding(.vertical, DS.Spacing.xs)
                        }

                        if isSearching, visibleGroups.isEmpty {
                            Text(L10n.UXL2B.categorySearchEmpty(searchText.trimmingCharacters(in: .whitespacesAndNewlines)))
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.top, DS.Spacing.xl)
                                .accessibilityIdentifier("subcategory_selector_search_empty")
                        }

                        // All categories
                        ForEach(visibleGroups, id: \.category.persistentModelID) {
                            group in
                            SubcategoryGridSection(
                                category: group.category,
                                subcategories: group.subcategories,
                                columns: columns,
                                selectedSubcategory: $selectedSubcategory,
                                onSelect: { subcategory in
                                    DS.Haptic.selection()
                                    selectedSubcategory = subcategory
                                    dismiss()
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xl)
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.none) {
                // Apagado es una pila vacía, que mide cero.
                HStack(spacing: DS.Spacing.none) {
                    if let onDevolucion {
                        BotonDevolucionDeGasto {
                            DS.Haptic.selection()
                            onDevolucion()
                            dismiss()
                        }
                    }
                }
            }
            .yalaScreenBackground(sheetBackground)
            // «Categoría» (UX 2.2 · L2-3): la clave dice «subcategory» por historia; su texto ya es «Categoría».
            .navigationTitle(L10n.Transaction.subcategory)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: L10n.Common.search
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
        .selectorSheetSizing(sizing, selectedDetent: $selectedDetent)
        .onAppear {
            shownType = SubcategorySelectorTypeLogic.initialType(
                requested: transactionType, offersIncome: offersIncome,
                selectedIsIncome: selectedSubcategory.map { $0.safeCategory.isIncome })
            viewModel.setContext(modelContext, transactionType: shownType)
        }
        .onChange(of: shownType) { _, newType in viewModel.transactionType = newType }
    }

    /// «Gasto | Ingreso» (card 7). Los dos segmentos heredan el id del contenedor, en ese orden.
    private var typePill: some View {
        GenericSegmentedPill(
            options: [TransactionType.expense, .income],
            selection: $shownType,
            labelProvider: { $0.displayName },
            selectedFillColorProvider: { _ in theme.accent }
        )
        .accessibilityIdentifier("subcategory_selector_type")
    }

    private func isSelected(_ subcategory: Subcategory) -> Bool {
        guard let selected = selectedSubcategory else { return false }
        return selected.persistentModelID == subcategory.persistentModelID
    }
}

// MARK: - Subcategory Grid Section

struct SubcategoryGridSection: View {
    let category: Category
    let subcategories: [Subcategory]
    let columns: [GridItem]
    @Binding var selectedSubcategory: Subcategory?
    let onSelect: (Subcategory) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            // Category header
            HStack(spacing: DS.Spacing.sm) {
                Circle()
                    .fill(Color(hex: category.colorHex))
                    .frame(width: 10, height: 10)
                Text(category.name)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, DS.Spacing.xs)

            // Subcategories grid
            LazyVGrid(columns: columns, spacing: DS.Spacing.md) {
                ForEach(subcategories, id: \.persistentModelID) { subcategory in
                    SubcategoryGridItem(
                        subcategory: subcategory,
                        categoryColor: category.colorHex,
                        isSelected: isSelected(subcategory),
                        action: { onSelect(subcategory) }
                    )
                }
            }
        }
    }

    private func isSelected(_ subcategory: Subcategory) -> Bool {
        guard let selected = selectedSubcategory else { return false }
        return selected.persistentModelID == subcategory.persistentModelID
    }
}

// MARK: - Subcategory Grid Item

struct SubcategoryGridItem: View {
    let subcategory: Subcategory
    let categoryColor: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: DS.Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(Color(hex: effectiveColor).opacity(isSelected ? 1 : 0.15))
                        .frame(width: 48, height: 48)

                    Image(systemName: subcategory.iconName ?? "tag.fill")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(isSelected ? .white : Color(hex: effectiveColor))

                    if isSelected {
                        Circle()
                            .stroke(Color(hex: effectiveColor), lineWidth: 2)
                            .frame(width: 54, height: 54)
                    }
                }

                // Dos líneas y, si no caben, la letra encoge hasta un 80 % antes de cortar: con la letra fija,
                // «Cuidado personal y belleza», «Salud y atención médica» o «Telefonía y comunicaciones»
                // salían cortadas con «…» y no se sabía cuál se elegía. Auditoría UX 2.2, lote 2, B8.
                // Y sin partir una palabra con guion («Supermerca-dos», pulido de la build 14): si la palabra más larga
                // no cabe en la celda, va en dos líneas por palabras y la línea larga baja de letra.
                NombreDeRejillaSinPartir(texto: subcategory.name, fuente: DS.Typography.captionSmall)
                    .foregroundStyle(isSelected ? Color(hex: effectiveColor) : .primary)
                    .frame(height: 28)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("subcategory_selector_row_\(subcategory.name)")
        .accessibilityLabel(subcategory.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var effectiveColor: String {
        subcategory.colorHex ?? categoryColor
    }
}

#Preview {
    SubcategorySelectorSheet(
        selectedSubcategory: .constant(nil),
        transactionType: .expense
    )
}
