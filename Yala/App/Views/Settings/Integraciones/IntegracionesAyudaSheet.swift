//
//  IntegracionesAyudaSheet.swift
//  Yala
//
//  El «?» de Integraciones (decisión 3 de la ronda 2): UNA hoja con una sección por integración, qué hace cada una en
//  dos o tres frases. Las tres IA comparten sección. Abierta desde un detalle, baja hasta la suya.
//

import SwiftUI

struct IntegracionesAyudaSheet: View {
    /// La integración desde la que se abrió, si fue desde su detalle: la hoja empieza en su sección.
    var resaltada: IntegracionKind?

    @Environment(\.dismiss) private var dismiss
    @State private var selectedDetent: PresentationDetent = .large

    /// Las secciones, en el orden de la página. Las IA van juntas bajo Claude.
    private static let secciones: [IntegracionKind] = [.avisos, .applePay, .correos, .siri, .claude]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                YalaSettingsList {
                    ForEach(Self.secciones) { kind in
                        YalaSettingsSection {
                            seccion(kind)
                        }
                        .id(kind)
                    }
                    YalaSettingsSection {
                        IntegracionesCandado()
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thSecondaryText)
                    } footer: {
                        Text(L10n.Integraciones24.helpFooter)
                    }
                }
                .onAppear {
                    guard let resaltada else { return }
                    proxy.scrollTo(resaltada.esIA ? IntegracionKind.claude : resaltada, anchor: .top)
                }
            }
            .navigationTitle(L10n.Integraciones24.helpTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.Integraciones24.helpDone) { dismiss() }
                        .accessibilityIdentifier("integraciones_help_done")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .presentationDetents([.medium, .large], selection: $selectedDetent)
        .accessibilityIdentifier("integraciones_help_sheet")
    }

    private func seccion(_ kind: IntegracionKind) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.md) {
                IntegracionIcono(kind: kind)
                Text(kind.esIA ? L10n.Integraciones24.helpIATitle : kind.nombre)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(kind.esIA ? L10n.Integraciones24.descIAGrupo : kind.descripcion)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, DS.Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("integraciones_help_\(kind.esIA ? "ia" : kind.rawValue)")
    }
}
