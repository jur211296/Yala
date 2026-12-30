//
//  CategoriesSettingsListView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

// MARK: - Categorías en Ajustes

/// Lista principal de categorías dentro de Ajustes → Registros
struct CategoriesSettingsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(SessionState.self) private var sessionState
    @Environment(EntityDeletionService.self) private var deletionService
    @State private var viewModel = CategoriesSettingsListViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.xxl) {
                    if viewModel.isEmpty {
                        emptyState
                    } else {
                        if !viewModel.activeCategories.isEmpty {
                            ContextualGuideBanner.categoriesSettings()
                            activeCategoriesSection
                        }

                        if !viewModel.hiddenCategories.isEmpty {
                            hiddenCategoriesSection
                        }

                        if !viewModel.systemCategories.isEmpty {
                            systemCategoriesSection
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxxl)
            }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.Settings.categories)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .toolbar {
            // Con la lista de Ajustes al lado, la lista es la vuelta (UX 2.2 · L16-20).
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarButton(systemName: "plus", label: L10n.Action.add) {
                    viewModel.createAndOpenNewCategory()
                }
                .accessibilityIdentifier("categories_add_button")
            }
        }
        .navigationDestination(isPresented: $viewModel.isNavigatingToNewCategory) {
            if let newCategory = viewModel.newCategory {
                CategoryDetailView(category: newCategory, isNewCategory: true)
            } else {
                EmptyView()
            }
        }
        .alert(
            L10n.Category.deleteConfirmTitle,
            isPresented: $viewModel.showDeleteConfirmation
        ) {
            Button(L10n.Category.delete, role: .destructive) {
                viewModel.confirmCategoryDeletion()
            }
            Button(L10n.Action.cancel, role: .cancel) {
                viewModel.categoryPendingDeletion = nil
            }
        } message: {
            Text(L10n.Category.deleteConfirmMessage)
        }
        .modifier(CategoryCannotDeleteAlert(
            isPresented: $viewModel.showCannotDeleteAlert,
            recordCount: viewModel.transactionCountForAlert,
            onHide: { viewModel.hideCategoryWithRecords() },
            onMove: { viewModel.startMovingRecords() }
        ))
        .sheet(item: $viewModel.categoryToMove, onDismiss: { viewModel.loadCategories() }) { category in
            CategoryMoveRecordsSheet(category: category) {
                viewModel.loadCategories()
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            viewModel.setContext(modelContext, deletionService: deletionService)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: DS.Spacing.lg) {
            Image(systemName: "folder.fill")
                .font(DS.Typography.amountLarge)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)

            Text(L10n.Empty.noCategories)
                .font(DS.Typography.headline)
                .foregroundStyle(.secondary)

            Text(L10n.Empty.categoriesDescription)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.xxxl)
        }
        .padding(.top, DS.Spacing.sheetTop)
    }

    // MARK: - Active Categories Section

    private var activeCategoriesSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Text(L10n.Common.active)
                    .font(DS.Typography.headline)
                    .foregroundStyle(Color.primary.opacity(0.6))
                Spacer()
                Button {
                    viewModel.isEditing.toggle()
                } label: {
                    Text(viewModel.isEditing ? L10n.Action.done : L10n.Action.edit)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                }
                .accessibilityIdentifier("categories_edit_button")
            }
            .padding(.horizontal, DS.Chip.paddingV)

            categoryList(viewModel.activeCategories, inHidden: false)
                .padding(.vertical, DS.Chip.paddingV)
                .solidCard()
        }
    }

    /// Un bloque de la lista. En «Editar», «−» para eliminar y arrastrar para ordenar.
    @ViewBuilder
    private func categoryList(_ categories: [Category], inHidden: Bool) -> some View {
        if viewModel.isEditing {
            CategoryReorderList(
                items: categories,
                deleteLabel: L10n.Accessibility.deleteCategory,
                deleteIdentifier: { "categories_delete_\($0.name)" },
                // «Otros» e «Ingresos» guardan los ajustes de saldo y las transferencias.
                canDelete: { viewModel.canDelete($0) },
                onDelete: { viewModel.handleCategoryDelete($0) },
                onMove: { viewModel.moveCategory(from: $0, to: $1, inHidden: inHidden) },
                row: { categoryRow($0) }
            )
        } else {
            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                    NavigationLink {
                        CategoryDetailView(category: category)
                    } label: {
                        HStack {
                            categoryRow(category)
                            Image(systemName: "chevron.right")
                                .font(DS.Typography.subheadline).fontWeight(.medium)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("categories_row_\(category.name)")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.sm)

                    if index < categories.count - 1 {
                        Divider()
                            .padding(.leading, DS.Spacing.lg)
                    }
                }
            }
        }
    }

    // MARK: - Hidden Categories Section

    private var hiddenCategoriesSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.Common.hidden)
                .font(DS.Typography.headline)
                .foregroundStyle(Color.primary.opacity(0.6))
                .padding(.leading, DS.Chip.paddingV)

            categoryList(viewModel.hiddenCategories, inHidden: true)
                .padding(.vertical, DS.Chip.paddingV)
                .solidCard()
        }
    }

    // MARK: - System Categories Section (read-only)

    /// Categorías sistema del bridge de grupos. Espejo de la sección "Sistema" de
    /// Cuentas: filas sin Button, sin chevron y sin botón de borrado — read-only.
    private var systemCategoriesSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Reusa el string "Sistema" de Account.System (misma palabra) para no
            // duplicar la key en los 16 locales.
            Text(L10n.Account.System.badge)
                .font(DS.Typography.headline)
                .foregroundStyle(Color.primary.opacity(0.6))
                .padding(.leading, DS.Chip.paddingV)

            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(viewModel.systemCategories.enumerated()), id: \.element.id) { index, category in
                    categoryRow(category)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.sm)
                        .accessibilityElement(children: .combine)

                    if index < viewModel.systemCategories.count - 1 {
                        Divider()
                            .padding(.leading, DS.Spacing.lg)
                    }
                }
            }
            .padding(.vertical, DS.Chip.paddingV)
            .solidCard()
        }
    }

    // MARK: - Category Row

    @ViewBuilder
    private func categoryRow(_ category: Category) -> some View {
        let isDimmed = sessionState.isExpensesOnlyMode && category.isIncome

        HStack(spacing: DS.Spacing.md) {
            // Círculo con color e icono estándar de etiqueta
            Circle()
                .fill(colorForHex(category.colorHex))
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: category.iconName ?? "tag")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.white)
                )

            Text(category.name)
                .font(DS.Typography.body)
                .foregroundStyle(.primary)

            if isDimmed {
                Text(L10n.Settings.categoryHidden)
                    .font(DS.Typography.labelTiny)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(.thSecondaryText.opacity(0.1))
                    .clipShape(Capsule())
            }

            Spacer()
        }
        .contentShape(Rectangle())
        .opacity(isDimmed ? 0.5 : 1.0)
    }
}
