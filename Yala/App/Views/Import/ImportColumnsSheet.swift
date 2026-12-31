//
//  ImportColumnsSheet.swift
//  Yala
//
//  «¿Qué columna es cada dato?» (REG-58, paridad con Yala web, 2026-12-30): tras elegir el archivo, una fila por dato con
//  la columna que Yala propone y un valor de ejemplo. La persona la cambia si no es esa. Con la fecha y el monto elegidos
//  ya se puede seguir.
//

import SwiftUI

struct ImportColumnsSheet: View {
    @Environment(\.dismiss) private var dismiss

    let file: ImportColumnsFile
    /// «Continuar», con las columnas elegidas. Quien presenta la hoja la cierra.
    let onContinue: (ImportColumnMapping) -> Void

    @State private var mapping: ImportColumnMapping

    init(file: ImportColumnsFile, onContinue: @escaping (ImportColumnMapping) -> Void) {
        self.file = file
        self.onContinue = onContinue
        _mapping = State(initialValue: file.suggested)
    }

    private typealias Texts = L10n.ImportarColumnas

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                    header
                    fieldsCard
                    if mapping[.kind] == nil {
                        Text(Texts.signHint)
                            .font(DS.Typography.label)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, DS.Spacing.xs)
                            .accessibilityIdentifier("import_columns_sign_hint")
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.lg)
                .readableColumn()
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { continueBar }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Import.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(Texts.title)
                .font(DS.Typography.title2)
                .foregroundStyle(.thPrimaryText)
                .accessibilityAddTraits(.isHeader)
            Text(Texts.hint)
                .font(DS.Typography.body)
                .foregroundStyle(.thSecondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, DS.Spacing.xs)
    }

    private var fieldsCard: some View {
        VStack(spacing: DS.Spacing.none) {
            ForEach(file.fields, id: \.self) { field in
                if field != file.fields.first {
                    Divider().padding(.leading, DS.Spacing.lg)
                }
                ImportColumnRow(field: field, file: file, mapping: $mapping)
            }
        }
        .solidCard(radius: DS.Radius.lg)
    }

    private var continueBar: some View {
        VStack(spacing: DS.Spacing.sm) {
            if !mapping.isComplete {
                Text(Texts.missing)
                    .font(DS.Typography.label)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("import_columns_missing")
            }
            YalaPrimaryButton(
                Texts.continueAction,
                isDisabled: !mapping.isComplete,
                disabledHint: mapping.isComplete ? nil : Texts.missing
            ) {
                onContinue(mapping)
            }
            .accessibilityIdentifier("import_columns_continue")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .readableColumn()
    }
}

/// Un dato y su columna: el nombre a la izquierda; a la derecha, la columna elegida con un valor de ejemplo debajo.
private struct ImportColumnRow: View {
    let field: ImportField
    let file: ImportColumnsFile
    @Binding var mapping: ImportColumnMapping

    private typealias Texts = L10n.ImportarColumnas

    private var chosen: Int? { mapping[field] }
    private var name: String { chosen.map(file.name(ofColumn:)) ?? Texts.notInFile }
    private var example: String? { chosen.flatMap(file.example(ofColumn:)) }

    var body: some View {
        Menu {
            ForEach(file.headers.indices, id: \.self) { index in
                Button {
                    choose(index)
                } label: {
                    if index == chosen {
                        Label(file.name(ofColumn: index), systemImage: "checkmark")
                    } else {
                        Text(file.name(ofColumn: index))
                    }
                    if let example = file.example(ofColumn: index) {
                        Text(example)
                    }
                }
            }
            Divider()
            Button {
                choose(nil)
            } label: {
                if chosen == nil {
                    Label(Texts.notInFile, systemImage: "checkmark")
                } else {
                    Text(Texts.notInFile)
                }
            }
        } label: {
            label
        }
        .accessibilityLabel(Texts.field(field))
        .accessibilityValue([name, example].compactMap(\.self).joined(separator: ", "))
        .accessibilityIdentifier("import_columns_field_\(field.rawValue)")
    }

    private var label: some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xs) {
            Text(Texts.field(field))
                .font(DS.Typography.body)
                .foregroundStyle(.thPrimaryText)
        } trailing: {
            HStack(spacing: DS.Spacing.sm) {
                VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                    Text(name)
                        .font(chosen == nil ? DS.Typography.body : DS.Typography.bodyBold)
                        .foregroundStyle(chosen == nil ? ThemeColor.thSecondaryText : .thPrimaryText)
                    if let example {
                        Text(example)
                            .font(DS.Typography.caption)
                            .monospacedDigit()
                            .foregroundStyle(.thSecondaryText)
                    }
                }
                .lineLimit(1)
                .truncationMode(.tail)
                Image(systemName: "chevron.up.chevron.down")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.FormRow.paddingV)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func choose(_ index: Int?) {
        guard index != chosen else { return }
        mapping.choose(index, for: field)
        DS.Haptic.selection()
    }
}
