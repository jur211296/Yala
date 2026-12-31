//
//  SubcategoryDetailView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

/// Formulario de creación/edición de subcategoría
struct SubcategoryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(EntityDeletionService.self) private var deletionService

    let parentCategory: Category
    let subcategoryToEdit: Subcategory?

    private var isEditing: Bool { subcategoryToEdit != nil }

    /// Las subcategorías sistema (bridge de grupos + legacy "Ajuste de saldo"/
    /// "Transferencia") son read-only: no se pueden eliminar.
    private var isSystemSubcategory: Bool { readableSubcategoryToEdit?.isAnySystem ?? false }

    /// La subcategoría en edición mientras se puede leer. «Eliminar» la borra y la pantalla sigue presentada mientras se
    /// cierra: en iOS 27.x leer un modelo borrado aborta (card 1w89). Comparar `subcategoryToEdit` con `nil` no la lee.
    private var readableSubcategoryToEdit: Subcategory? {
        guard let sub = subcategoryToEdit, !sub.isDeleted, sub.modelContext != nil else { return nil }
        return sub
    }

    @State private var name: String
    @State private var selectedNeed: SubcategoryNeed
    @State private var isVisible: Bool
    @State private var selectedColorHex: String
    @State private var selectedIconName: String

    @State private var isPresentingNeedSelector: Bool = false
    @State private var showDiscardDialog: Bool = false
    @State private var showIconColorPicker: Bool = false
    @State private var showDeleteConfirmation: Bool = false
    @State private var showTransferSheet: Bool = false
    @State private var transactionCount: Int = 0
    /// Cómo se llaman sus hermanas, para no repetir nombre.
    @State private var siblingNames: [String] = []

    // Focus state
    @FocusState private var isNameFieldFocused: Bool

    private let initialName: String
    private let initialNeed: SubcategoryNeed
    private let initialIsVisible: Bool
    private let initialColorHex: String
    private let initialIconName: String

    init(parentCategory: Category, subcategoryToEdit: Subcategory? = nil) {
        self.parentCategory = parentCategory
        self.subcategoryToEdit = subcategoryToEdit

        // Mira antes de leer: el detalle de la categoría vuelve a crear esta pantalla en sus `NavigationLink` con la
        // subcategoría —o la categoría entera— ya borrada mientras se cierra (manda el `@State` de la primera vez, pero el
        // `init` corre igual), y en iOS 27.x leer un modelo borrado aborta (card 1w89).
        let parentIsReadable = !parentCategory.isDeleted && parentCategory.modelContext != nil
        let parentColorHex = parentIsReadable ? parentCategory.colorHex : AppConstants.defaultColorHex
        let parentIconName = parentIsReadable ? parentCategory.iconName : nil

        if let sub = subcategoryToEdit, !sub.isDeleted, sub.modelContext != nil {
            self.initialName = sub.name
            self.initialNeed = sub.need
            self.initialIsVisible = sub.isVisible
            self.initialColorHex = sub.colorHex ?? parentColorHex
            self.initialIconName = sub.iconName ?? parentIconName ?? "tag"
            _name = State(initialValue: sub.name)
            _selectedNeed = State(initialValue: sub.need)
            _isVisible = State(initialValue: sub.isVisible)
            _selectedColorHex = State(initialValue: sub.colorHex ?? parentColorHex)
            _selectedIconName = State(
                initialValue: sub.iconName ?? parentIconName ?? "tag")
        } else {
            self.initialName = ""
            self.initialNeed = .unclassified
            self.initialIsVisible = true
            self.initialColorHex = parentColorHex
            self.initialIconName = parentIconName ?? "tag"
            _name = State(initialValue: "")
            _selectedNeed = State(initialValue: .unclassified)
            _isVisible = State(initialValue: true)
            _selectedColorHex = State(initialValue: parentColorHex)
            _selectedIconName = State(initialValue: parentIconName ?? "tag")
        }
    }

    private var hasUnsavedChanges: Bool {
        let trimmedCurrentName = trimmedName
        let trimmedInitialName = initialName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedCurrentName != trimmedInitialName
            || selectedNeed != initialNeed
            || isVisible != initialIsVisible
            || selectedColorHex != initialColorHex
            || selectedIconName != initialIconName
    }

    private func handleBack() {
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !isNameTaken
    }

    /// Ya hay otra con ese nombre en la categoría: no se guarda, como en Yala web (CTA-58).
    private var isNameTaken: Bool {
        CategoryNameLogic.isTaken(name, initial: initialName, others: siblingNames)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.xxl) {
                header
                detailsSection
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.xxl)
            .dismissKeyboardOnTap()
        }
        .scrollDismissesKeyboard(.interactively)
        .yalaScreenBackground(.subtle)
        .navigationTitle(isEditing ? L10n.Subcategory.editTitle : L10n.Subcategory.newTitle)
        .swipeBack()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                    handleBack()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                YalaSaveButton(
                    action: { saveSubcategory() },
                    isDisabled: !canSave,
                    disabledHint: isNameTaken ? L10n.UXL7.Categories.nameTaken : nil
                )
            }
        }
        .sheet(isPresented: $isPresentingNeedSelector) {
            NavigationStack {
                SubcategoryNeedSelectorView(selectedNeed: $selectedNeed)
            }
        }
        // Alertas y no `confirmationDialog` (auditoría UX 2.2, lote 7, B3): ver `CategoryDetailView`.
        .alert(L10n.Inbox.discardChangesTitle, isPresented: $showDiscardDialog) {
            Button(L10n.Inbox.discardChanges, role: .destructive) {
                dismiss()
            }
            Button(L10n.Inbox.keepEditing, role: .cancel) {}
        } message: {
            Text(L10n.Inbox.discardChangesMessage)
        }
        .alert(L10n.Subcategory.deleteConfirmTitle, isPresented: $showDeleteConfirmation) {
            Button(L10n.Subcategory.delete, role: .destructive) {
                deleteSubcategory()
            }
            Button(L10n.Action.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Subcategory.deleteConfirmMessage)
        }
        .sheet(isPresented: $showTransferSheet) {
            if let subcategory = subcategoryToEdit {
                SubcategoryTransferSheet(
                    subcategoryToDelete: subcategory,
                    onComplete: {
                        deleteSubcategory()
                    }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: isPresentingNeedSelector) { _, isPresenting in
            if isPresenting { dismissKeyboard() }
        }
        .onChange(of: showTransferSheet) { _, isPresenting in
            if isPresenting { dismissKeyboard() }
        }
        .onChange(of: showIconColorPicker) { _, isPresenting in
            if isPresenting { dismissKeyboard() }
        }
        .onAppear {
            if !parentCategory.isDeleted, parentCategory.modelContext != nil {
                siblingNames = CategoryNameLogic.names(besides: subcategoryToEdit, of: parentCategory, in: modelContext)
            }
            // Auto-focus name field for new subcategories
            if !isEditing {
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    isNameFieldFocused = true
                }
            }
        }
    }

    // Encabezado con círculo de color e icono (tappable para editar)
    private var header: some View {
        VStack(spacing: DS.Spacing.md) {
            Button {
                showIconColorPicker = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(Color(hex: selectedColorHex))
                        .frame(width: 70, height: 70)
                        .overlay(
                            Image(systemName: selectedIconName)
                                .font(DS.Typography.title)
                                .foregroundStyle(.white)
                        )
                        .shadow(
                            color: Color(hex: selectedColorHex).opacity(0.3), radius: 6, x: 0, y: 3)

                    // Pencil edit indicator
                    Circle()
                        .fill(.thCard)
                        .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                        .overlay(
                            Image(systemName: "pencil")
                                .font(DS.Typography.labelSmall)
                                .foregroundStyle(Color(hex: selectedColorHex))
                        )
                        .overlay(
                            Circle()
                                .stroke(.thBackground, lineWidth: 2)
                        )
                        .offset(x: 4, y: 4)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Action.edit)

            Text(parentCategory.name)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showIconColorPicker) {
            IconColorPickerSheet(
                selectedIconName: $selectedIconName,
                selectedColorHex: $selectedColorHex,
                supportsColorPicking: false
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    // Sección de nombre, naturaleza y visibilidad
    private var detailsSection: some View {
        VStack(spacing: DS.Spacing.lg) {
            SectionBox(title: L10n.Subcategory.details) {
                VStack(spacing: DS.Spacing.none) {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: "textformat")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField(L10n.Subcategory.namePlaceholder, text: $name)
                            .textContentType(.name)
                            .focused($isNameFieldFocused)
                            .accessibilityIdentifier("subcategory_name_field")
                    }
                    .padding()

                    if isNameTaken {
                        CategoryNameTakenNote()
                    }

                    // Nature selector only for expense categories (not income)
                    if !parentCategory.isIncome {
                        SubsectionDivider()

                        Button {
                            isPresentingNeedSelector = true
                        } label: {
                            HStack(spacing: DS.Spacing.md) {
                                Image(systemName: "circle.lefthalf.filled")
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                                    Text(L10n.Category.need)
                                        .foregroundStyle(.primary)
                                    Text(selectedNeed.displayName)
                                        .font(DS.Typography.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(DS.Typography.caption)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    SubsectionDivider()

                    // «Usar al registrar» y su pie, como la categoría (auditoría UX 2.2, lote 7, L7-11).
                    Toggle(isOn: $isVisible) {
                        Text(L10n.UXL7.Categories.useWhenRecording)
                    }
                    .padding()

                    Text(L10n.UXL7.Categories.useWhenRecordingFooter)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom)
                }
            }

            // Delete button (only when editing an existing, non-system subcategory)
            if isEditing && !isSystemSubcategory {
                SectionBox(title: "") {
                    Button {
                        transactionCount = countTransactions()
                        if transactionCount > 0 {
                            showTransferSheet = true
                        } else {
                            showDeleteConfirmation = true
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Text(L10n.Subcategory.delete)
                                .foregroundStyle(DS.Semantic.errorForeground)
                            Spacer()
                        }
                        .padding()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Counts transactions linked to this subcategory
    private func countTransactions() -> Int {
        guard let subcategory = subcategoryToEdit else { return 0 }
        deletionService.setContext(modelContext)
        return deletionService.transactionCount(forSubcategory: subcategory)
    }

    private func deleteSubcategory() {
        guard let subcategory = subcategoryToEdit else { return }
        deletionService.setContext(modelContext)
        do {
            try deletionService.deleteSubcategory(subcategory)
            dismiss()
        } catch {
            #if DEBUG
            print("SubcategoryDetailView: Error deleting subcategory: \(error)")
            #endif
        }
    }

    private func saveSubcategory() {
        let finalName = trimmedName
        guard canSave else { return }

        // Income subcategories always use unclassified nature
        let finalNeed: SubcategoryNeed = parentCategory.isIncome ? .unclassified : selectedNeed

        if let sub = subcategoryToEdit {
            // Edición
            sub.name = finalName
            sub.isVisible = isVisible
            sub.need = finalNeed
            sub.colorHex = parentCategory.colorHex  // Enforce parent color
            sub.iconName = selectedIconName
        } else {
            // Creación
            let newSubcategory = Subcategory(
                name: finalName,
                colorHex: parentCategory.colorHex,  // Enforce parent color
                isDefaultSeed: false,
                isVisible: isVisible,
                sortOrder: nextSortOrder(),
                natureRawValue: finalNeed.rawValue,
                iconName: selectedIconName,
                category: parentCategory
            )

            modelContext.insert(newSubcategory)
        }

        do {
            try modelContext.save()
        } catch {
            #if DEBUG
            print("Subcategory: Error al guardar subcategoría: \(error)")
            #endif
        }

        dismiss()
    }

    /// El lugar de una subcategoría nueva: detrás de sus hermanas, que conservan el orden que les dio la persona.
    private func nextSortOrder() -> Int {
        do {
            let siblings = try modelContext.fetch(FetchDescriptor<Subcategory>()).filter { $0.category == parentCategory }
            return CategoryOrderLogic.next(after: siblings.map(\.sortOrder))
        } catch {
            #if DEBUG
            print("Subcategory: Error reading the siblings: \(error)")
            #endif
            return CategoryOrderLogic.next(after: (parentCategory.subcategories ?? []).map(\.sortOrder))
        }
    }
}

/// «Ya hay una con ese nombre.», bajo el campo del nombre de una categoría o subcategoría.
struct CategoryNameTakenNote: View {
    var body: some View {
        Text(L10n.UXL7.Categories.nameTaken)
            .font(DS.Typography.caption)
            .foregroundStyle(DS.Semantic.errorForeground)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding([.horizontal, .bottom])
            .accessibilityIdentifier("category_name_taken")
    }
}
