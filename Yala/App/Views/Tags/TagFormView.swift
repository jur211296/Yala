//
//  TagFormView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

struct TagFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(EntityDeletionService.self) private var deletionService
    @Environment(\.salirARegistros) private var salirARegistros

    @State private var viewModel: TagFormViewModel

    // Custom color picker
    @State private var customColor: Color
    @State private var isPresentingColorPicker: Bool = false

    // Icon picker
    @State private var isPresentingIconPicker: Bool = false

    // Delete confirmation
    @State private var isShowingDeleteConfirmation: Bool = false
    /// «¿Descartar cambios?» de la X y del gesto de cerrar, como Cuentas y Categorías (lote 09 de mejoras 2.3).
    @State private var isShowingDiscardChanges: Bool = false
    /// Cuántos registros llevan la etiqueta, contado al pedir eliminarla. El mensaje de la alerta se vuelve a evaluar al
    /// cerrarse, con la etiqueta ya borrada: leer su relación ahí aborta en iOS 27.x (card 1w89).
    @State private var deleteDialogRecordCount = 0

    // Focus state
    @FocusState private var isNameFieldFocused: Bool

    init(tagToEdit: Tag? = nil, existingTags: [Tag] = []) {
        // Mira antes de leer: quien presenta el formulario puede volver a crearlo con la etiqueta ya borrada (manda el
        // `@State` de la primera vez, pero el ViewModel se construye igual y la lee), y en iOS 27.x leer un modelo borrado
        // aborta (card 1w89). Esa construcción se descarta.
        let readableTag = tagToEdit.flatMap { !$0.isDeleted && $0.modelContext != nil ? $0 : nil }
        let vm = TagFormViewModel(tagToEdit: readableTag, initialExistingTags: existingTags)
        _viewModel = State(initialValue: vm)
        _customColor = State(initialValue: colorForHex(vm.selectedColorHex))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                    generalSection
                    iconSection
                    colorSection
                    statusSection

                    if let tag = viewModel.tagToEdit, !tag.isDeleted {
                        VerEnRegistrosSeccion(
                            filtro: .etiqueta(tag.persistentModelID), hayCambios: viewModel.hasUnsavedChanges,
                            titulo: L10n.Common.actions)
                    }
                    if viewModel.isEditing {
                        deleteSection
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
                .dismissKeyboardOnTap()
            }
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(viewModel.isEditing ? L10n.Tag.editTag : L10n.Tag.newTag)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        requestClose()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: { saveTag() }, isDisabled: !viewModel.canSave)
                }
            }
            .sheet(isPresented: $isPresentingColorPicker) {
                NavigationStack {
                    VStack(spacing: DS.Spacing.xxl) {
                        ColorPicker(
                            L10n.Common.selectColor,
                            selection: $customColor,
                            supportsOpacity: false
                        )
                        .padding()

                        Button(L10n.Common.useThisColor) {
                            viewModel.selectedColorHex = hexString(from: customColor)
                            isPresentingColorPicker = false
                        }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(.thOnAccent)

                        Spacer()
                    }
                    .padding()
                    .navigationTitle(L10n.Common.newColor)
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
            .alert(L10n.Tag.deleteConfirmation, isPresented: $isShowingDeleteConfirmation) {
                Button(L10n.Action.cancel, role: .cancel) {}
                Button(L10n.Action.delete, role: .destructive) {
                    deleteTag()
                }
            } message: {
                // Qué pasa con los registros que la llevan: se quedan, solo pierden la etiqueta (L7-13).
                Text(L10n.UXL7.Tags.deleteMessage(deleteDialogRecordCount))
            }
            .sheet(isPresented: $isPresentingIconPicker) {
                IconColorPickerSheet(
                    selectedIconName: $viewModel.selectedIconName,
                    selectedColorHex: $viewModel.selectedColorHex,
                    supportsColorPicking: false
                )
            }
            .modifier(DiscardAccountChangesAlert(isPresented: $isShowingDiscardChanges) { dismiss() })
            .onSheetDismissAttempt(isActive: viewModel.hasUnsavedChanges) {
                isShowingDiscardChanges = true
            }
            .onChange(of: isPresentingColorPicker) { _, isPresenting in
                if isPresenting { dismissKeyboard() }
            }
            .onChange(of: isPresentingIconPicker) { _, isPresenting in
                if isPresenting { dismissKeyboard() }
            }
            .onAppear {
                viewModel.setContext(modelContext)
                // Auto-focus name field for new tags
                if !viewModel.isEditing {
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        isNameFieldFocused = true
                    }
                }
            }
        }
    }

    // MARK: - Sections

    private var generalSection: some View {
        SectionBox(title: L10n.Common.general) {
            VStack(spacing: DS.Spacing.none) {
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "tag")
                        .foregroundStyle(.secondary)
                    TextField(L10n.Tag.namePlaceholder, text: $viewModel.name)
                        .focused($isNameFieldFocused)
                        .accessibilityIdentifier("tag_name_field")
                        .onChange(of: viewModel.name) { oldValue, newValue in
                            if newValue.count > TagNameLimit.maxLength {
                                viewModel.name = String(newValue.prefix(TagNameLimit.maxLength))
                            }
                        }
                }
                .padding()

                // El nombre se corta a 20: se avisa al acercarse y al llegar, no en silencio (lote 09 de mejoras 2.3).
                if let caption = TagNameLimit.caption(forLength: viewModel.name.count) {
                    Text(nameCaptionText(caption))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .bottom])
                        .accessibilityIdentifier("tag_name_count")
                }
            }
        }
    }

    private var iconSection: some View {
        SectionBox(title: L10n.Common.icon) {
            Button {
                isPresentingIconPicker = true
            } label: {
                HStack(spacing: DS.Spacing.md) {
                    Circle()
                        .fill(colorForHex(viewModel.selectedColorHex))
                        .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)
                        .overlay(
                            Image(systemName: viewModel.selectedIconName)
                                .font(DS.Typography.body).fontWeight(.medium)
                                .foregroundStyle(.white)
                        )

                    Text(L10n.Common.changeIcon)
                        .foregroundStyle(.primary)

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
    }

    private var colorSection: some View {
        SectionBox(title: L10n.Tag.color) {
            VStack(spacing: DS.Spacing.none) {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.md), count: 8),
                        spacing: DS.Spacing.md
                    ) {
                        ForEach(Tag.defaultColors, id: \.self) { hex in
                            Button {
                                viewModel.selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(colorForHex(hex))
                                    .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                                    .overlay(
                                        Circle()
                                            .stroke(
                                                Color.white,
                                                lineWidth: viewModel.selectedColorHex.uppercased()
                                                    == hex.uppercased() ? 3 : 1)
                                    )
                                    .shadow(
                                        radius: viewModel.selectedColorHex.uppercased() == hex.uppercased() ? 4 : 0
                                    )
                            }
                            .buttonStyle(.plain)
                            .contentShape(Circle())
                            .accessibilityLabel(L10n.Accessibility.colorOption(L10n.Tag.colorName(hex: hex)))
                            .accessibilityAddTraits(viewModel.selectedColorHex.uppercased() == hex.uppercased() ? .isSelected : [])
                        }

                        Button {
                            isPresentingColorPicker = true
                        } label: {
                            Circle()
                                .fill(DS.Colors.borderDark)
                                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                                .overlay(
                                    Image(systemName: "plus")
                                        .font(DS.Typography.labelSmall)
                                        .foregroundStyle(.primary)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.Accessibility.selectColor)
                    }

                    Text(L10n.Tag.colorSelected(L10n.Tag.colorName(hex: viewModel.selectedColorHex)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
        }
    }

    private var statusSection: some View {
        SectionBox(title: L10n.Common.status) {
            Toggle(isOn: $viewModel.isActive) {
                Text(L10n.Common.active)
            }

            .padding()
        }
    }

    private var deleteSection: some View {
        // «Acciones» lo lleva ya «Ver en Registros» cuando sale encima.
        SectionBox(title: salirARegistros == nil ? L10n.Common.actions : "") {
            Button(role: .destructive) {
                deleteDialogRecordCount = viewModel.tagToEdit?.transactions?.count ?? 0
                isShowingDeleteConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    Text(L10n.Tag.delete)
                    Spacer()
                }
            }
            .padding()
        }
    }

    // MARK: - Helpers

    private func hexString(from color: Color) -> String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        var success = false

        #if canImport(UIKit)
            let uiColor = UIColor(color)
            success = uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #elseif canImport(AppKit)
            let nsColor = NSColor(color)
            if let rgbColor = nsColor.usingColorSpace(.sRGB) {
                rgbColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
                success = true
            }
        #endif

        if success {
            let r = Int(red * 255)
            let g = Int(green * 255)
            let b = Int(blue * 255)
            return String(format: "#%02X%02X%02X", r, g, b)
        } else {
            return viewModel.selectedColorHex
        }
    }

    private func nameCaptionText(_ caption: TagNameLimit.Caption) -> String {
        switch caption {
        case .count(let count): return L10n.Tag.nameCount(count, of: TagNameLimit.maxLength)
        case .limitReached: return L10n.Tag.nameLimitReached(TagNameLimit.maxLength)
        }
    }

    // MARK: - Actions

    /// La X: con algo cambiado pregunta antes de tirarlo; sin cambios, cierra.
    private func requestClose() {
        if viewModel.hasUnsavedChanges {
            isNameFieldFocused = false
            isShowingDiscardChanges = true
        } else {
            dismiss()
        }
    }

    private func saveTag() {
        if viewModel.saveTag() {
            DS.Haptic.success()
            dismiss()
        }
    }

    private func deleteTag() {
        guard let tag = viewModel.tagToEdit else { return }
        deletionService.setContext(modelContext)
        do {
            try deletionService.deleteTag(tag)
            DS.Haptic.warning()
            viewModel.releaseDeletedTag()
            dismiss()
        } catch {
            #if DEBUG
            print("TagFormView: Error deleting tag: \(error)")
            #endif
        }
    }
}
