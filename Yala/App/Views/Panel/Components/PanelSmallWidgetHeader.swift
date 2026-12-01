//
//  PanelSmallWidgetHeader.swift
//  Yala
//
//  Header estándar para widgets del Panel en tamaño `.small` (PP2-05+).
//  Título subheadlineEmphasized + chevron de navegación opcional.
//  El chevron es el único elemento interactivo por defecto del header;
//  dispara `action` (típicamente navegación a la pestaña Estadísticas).
//

import SwiftUI

struct PanelSmallWidgetHeader: View {
    let title: String
    let accessibilityLabel: String
    let action: (() -> Void)?
    /// Botón pedagógico opcional renderizado entre el título y el chevron.
    /// Lo inyecta el wrapper Panel cuando el widget está dentro de la
    /// jerarquía del Panel (acceso a `WidgetInfoButton`).
    var headerInfoButton: AnyView? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            // Dos líneas: en un iPhone de 390 pt, «Pagos planificados» salía «Pagos plani…» a tamaño normal (QA físico
            // 2.2, iPhone 14). El título que cabe en una línea no cambia.
            // Sin guion con texto grande (pulido 2.3): «Presu-puestos» salía partido. Si la palabra más larga no cabe,
            // va entera en su línea y más pequeña (`TextoSinPartirPalabras`); si cabe, el texto de siempre.
            TextoSinPartirPalabras(texto: title, fuente: DS.Typography.subheadlineEmphasized, lineas: 2)
                .foregroundStyle(.primary)

            if let headerInfoButton {
                headerInfoButton
            }

            Spacer(minLength: 0)

            if let action {
                Button {
                    DS.Haptic.light()
                    action()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel)
            }
        }
    }
}
