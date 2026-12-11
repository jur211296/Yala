//
//  MoreTopAccessEditorBlock.swift
//  Yala
//
//  «Arriba, en grande» en Personalizar (vista Más 2.4): todos los accesos, con una marca en los dos que van arriba.
//  Tocar otro lo sube y sale el que llevaba más tiempo arriba; siempre hay dos (`VistaMasArmado.elegirArriba`).
//

import SwiftUI

struct MoreTopAccessEditorBlock: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState

    private var soloGastos: Bool { sessionState.isExpensesOnlyMode }

    private var elegidos: [MoreAccess] {
        VistaMasArmado.arriba(guardado: appPreferences.moreTopAccesses, soloGastos: soloGastos)
    }

    var body: some View {
        let disponibles = VistaMasArmado.disponibles(soloGastos: soloGastos)
        let elegidos = elegidos
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(VistaMas24Text.editorTopHeader)
                .font(DS.Typography.headline)
                .foregroundStyle(Color.primary.opacity(0.6))
                .padding(.horizontal, DS.Chip.paddingV)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(disponibles) { acceso in
                    row(acceso, isOn: elegidos.contains(acceso)) { choose(acceso, actual: elegidos) }
                    if acceso != disponibles.last {
                        Divider().padding(.leading, DS.Spacing.lg + DS.FormRow.iconWidth + DS.Spacing.md)
                    }
                }
            }
            .solidCard()

            Text(VistaMas24Text.editorTopFooter)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Chip.paddingV)
        }
    }

    private func row(_ acceso: MoreAccess, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: acceso.icon)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .frame(width: DS.FormRow.iconWidth, height: DS.FormRow.iconWidth)

                Text(acceso.title)
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: DS.Spacing.sm)

                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.body)
                    .foregroundStyle(isOn ? AnyShapeStyle(theme.accentText) : AnyShapeStyle(.tertiary))
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: DS.FormRow.minHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("more_editor_top_\(acceso.rawValue)")
    }

    private func choose(_ acceso: MoreAccess, actual: [MoreAccess]) {
        let nuevo = VistaMasArmado.elegirArriba(acceso, actual: actual)
        guard nuevo != actual else { return }
        DS.Haptic.selection()
        appPreferences.moreTopAccesses = nuevo.map(\.rawValue)
    }
}
