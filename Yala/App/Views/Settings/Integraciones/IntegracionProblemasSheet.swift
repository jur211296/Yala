//
//  IntegracionProblemasSheet.swift
//  Yala
//
//  «¿Tienes problemas?» (sustituye a «Me trabé»): la guía de la web de esa integración, su PDF y «Escribirle a Yala»
//  (el formulario de ayuda que ya existe). Siri no tiene guía propia: lleva al índice de las guías. Las direcciones
//  salen de `IntegracionesGuiasWeb`.
//

import SwiftUI

struct IntegracionProblemasSheet: View {
    let kind: IntegracionKind

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var muestraFormulario = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Text(IntegracionesGuiasWeb.slug(kind) == nil
                         ? L10n.Integraciones24.problemsSiriBody : L10n.Integraciones24.problemsBody)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: DS.Spacing.sm) {
                        if let guia = IntegracionesGuiasWeb.guia(kind) {
                            YalaPrimaryButton(L10n.Integraciones24.problemsWeb) { openURL(guia) }
                                .accessibilityIdentifier("integracion_problems_web")
                        }
                        if let pdf = IntegracionesGuiasWeb.pdf(kind) {
                            YalaSecondaryButton(L10n.Integraciones24.problemsPDF) { openURL(pdf) }
                                .accessibilityIdentifier("integracion_problems_pdf")
                        }
                        YalaSecondaryButton(L10n.Integraciones24.problemsWrite) { muestraFormulario = true }
                            .accessibilityIdentifier("integracion_problems_write")
                    }
                }
                .padding(DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(L10n.Integraciones24.problems)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.Integraciones24.problemsClose) { dismiss() }
                        .accessibilityIdentifier("integracion_problems_close")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $muestraFormulario) {
            SupportFormSheet()
        }
        .accessibilityIdentifier("integracion_problems_sheet")
    }
}
