//
//  ConciliadorAjustesView.swift
//  Yala
//
//  Antes de leer: la cuenta, el mes y de dónde sale el estado de cuenta (PDF o fotos). En una tarjeta con día de corte
//  se elige el ciclo («21 nov – 20 dic»), por defecto el último cerrado (card YAL-566).
//

import SwiftData
import SwiftUI

struct ConciliadorAjustesView: View {
    @Bindable var modelo: ConciliadorModelo
    let falloAlAbrir: String?
    let alElegirPDF: () -> Void
    let alElegirFotos: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.modelContext) private var modelContext

    /// Los períodos que se pueden elegir: ciclos si la tarjeta tiene día de corte (lo guarda su principal), meses si no.
    private var periodos: [DateInterval] {
        let principal = ConciliadorModelo.lineas(de: modelo.cuenta, context: modelContext).first ?? modelo.cuenta
        let elegibles = ConciliadorTarjeta.periodosElegibles(statementDay: principal.creditCardStatementDay,
                                                             paymentDay: principal.creditCardPaymentDay)
        return elegibles.contains(modelo.mes) ? elegibles : elegibles + [modelo.mes]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(ConciliadorTexto.titulo)
                        .font(DS.Typography.title2)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("conciliador_setup_title")
                    Text(ConciliadorTexto.explicacion(modelo.mes))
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
                            detalle: ConciliadorTexto.fotosDetalle(modelo.mes), id: "conciliador_pick_photos", accion: alElegirFotos)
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
                Text(ConciliadorTexto.rotuloPeriodo(modelo.mes))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityIdentifier("conciliador_period_label")
            } trailing: {
                selectorPeriodo
            }
            .padding(DS.Spacing.md)
        }
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
    }

    /// El período como menú con rótulo propio: el de un `Picker(.menu)` trae su relleno y parte «11 de nov. – 10 de dic.» en
    /// dos líneas, así que la fila no cuadraba con la de «Cuenta» (YAL-705). El `Picker` de dentro pone la marca.
    private var selectorPeriodo: some View {
        Menu {
            Picker(ConciliadorTexto.rotuloPeriodo(modelo.mes), selection: $modelo.mes) {
                ForEach(periodos, id: \.self) { mes in
                    Text(ConciliadorTexto.mesConAnio(mes)).tag(mes)
                }
            }
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Text(ConciliadorTexto.mesConAnio(modelo.mes))
                    .font(DS.Typography.bodyBold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.up.chevron.down")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.thPrimaryText)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(ConciliadorTexto.rotuloPeriodo(modelo.mes))
        .accessibilityValue(ConciliadorTexto.mesConAnio(modelo.mes))
        .accessibilityIdentifier("conciliador_month_picker")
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
