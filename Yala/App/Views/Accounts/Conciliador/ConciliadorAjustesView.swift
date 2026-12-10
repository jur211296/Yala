//
//  ConciliadorAjustesView.swift
//  Yala
//
//  Antes de leer: la cuenta, el mes y de dónde sale el estado de cuenta (PDF o fotos).
//

import SwiftUI

struct ConciliadorAjustesView: View {
    @Bindable var modelo: ConciliadorModelo
    let falloAlAbrir: String?
    let alElegirPDF: () -> Void
    let alElegirFotos: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(ConciliadorTexto.titulo)
                        .font(DS.Typography.title2)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("conciliador_setup_title")
                    Text(ConciliadorTexto.explicacion)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if modelo.acceso == .regalo { regalo }
                cuentaYMes
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    mosaico(icono: "doc.richtext", titulo: ConciliadorTexto.pdf,
                            detalle: ConciliadorTexto.pdfDetalle(10), id: "conciliador_pick_pdf", accion: alElegirPDF)
                    mosaico(icono: "photo.on.rectangle", titulo: ConciliadorTexto.fotos,
                            detalle: ConciliadorTexto.fotosDetalle, id: "conciliador_pick_photos", accion: alElegirFotos)
                }
                if let falloAlAbrir {
                    Label(falloAlAbrir, systemImage: "exclamationmark.triangle.fill")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityIdentifier("conciliador_open_error")
                }
                Label(ConciliadorTexto.privacidad, systemImage: "lock.fill")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(DS.Spacing.lg)
            .readableColumn()
        }
    }

    private var regalo: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            Text(ConciliadorTexto.regaloEtiqueta)
                .font(DS.Typography.badgeLabel)
                .foregroundStyle(Color.white)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.xxs)
                .background(Capsule().fill(Color.incomeFill))
            Text(ConciliadorTexto.regaloTexto)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("conciliador_gift_note")
    }

    private var cuentaYMes: some View {
        VStack(spacing: 0) {
            AdaptiveRowStack {
                Text(ConciliadorTexto.cuenta)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
            } trailing: {
                Text(modelo.cuenta.name)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
            }
            .padding(DS.Spacing.md)
            Divider()
            AdaptiveRowStack {
                Text(ConciliadorTexto.mes)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
            } trailing: {
                Picker(ConciliadorTexto.mes, selection: $modelo.mes) {
                    ForEach(ConciliadorLogica.mesesElegibles(), id: \.self) { mes in
                        Text(ConciliadorTexto.mesConAnio(mes)).tag(mes)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(Color.primary)
                .accessibilityIdentifier("conciliador_month_picker")
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)
        }
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
    }

    private func mosaico(icono: String, titulo: String, detalle: String, id: String,
                         accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Image(systemName: icono)
                    .font(DS.Typography.title3)
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(theme.accent))
                    .accessibilityHidden(true)
                Text(titulo)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detalle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.md)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
