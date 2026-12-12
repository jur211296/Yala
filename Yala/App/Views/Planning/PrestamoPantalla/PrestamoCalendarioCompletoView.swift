//
//  PrestamoCalendarioCompletoView.swift
//  Yala
//
//  «Ver las N cuotas» de la pantalla del préstamo (YAL-394): todas las cuotas, con su fecha, lo que se paga y cuánto es
//  capital y cuánto interés. Las pagadas en gris con ✓ y la próxima resaltada, como en la pantalla. Y la fila que
//  comparten las dos.
//

import SwiftUI

struct PrestamoCalendarioCompletoView: View {
    @Environment(\.dismiss) private var dismiss

    let payment: ScheduledPayment
    let datos: PrestamoBancoLogic.Datos
    let pagadas: Int

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: DS.Spacing.none) {
                        let filas = PrestamoBancoLogic.calendario(datos, calendar: .current)
                        ForEach(filas, id: \.fila.numero) { fila in
                            PrestamoCalendarioFila(fila: fila, total: datos.cuotas, pagadas: pagadas,
                                                   moneda: payment.currencyCode, showsSplit: true)
                                .id(fila.fila.numero)
                            if fila.fila.numero != filas.count { Divider() }
                        }
                    }
                    .solidCard()
                    .padding(DS.Spacing.lg)
                }
                .onAppear {
                    // Abre en la cuota que toca, no en la primera.
                    proxy.scrollTo(min(pagadas + 1, datos.cuotas), anchor: .center)
                }
            }
            .scrollContentBackground(.hidden)
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.PrestamoPantalla.allTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                }
            }
        }
        // Sin identificador en la raíz: pisaría el de cada fila (`prestamo_pantalla_row_<n>`).
    }
}

/// Una cuota del calendario: «✓ Cuota 8 · 15 dic 2026» y lo que se paga; con `showsSplit`, debajo el capital y el
/// interés. Pagada, en gris; la próxima, resaltada.
struct PrestamoCalendarioFila: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    let fila: PrestamoBancoLogic.FilaCalendario
    let total: Int
    let pagadas: Int
    let moneda: String
    let showsSplit: Bool

    private var estado: PrestamoTerminarLogic.EstadoFila {
        PrestamoTerminarLogic.estado(numero: fila.fila.numero, pagadas: pagadas)
    }

    var body: some View {
        AdaptiveRowStack {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                Image(systemName: icon)
                    .font(DS.Typography.caption)
                    .foregroundStyle(estado == .proxima ? theme.accentText : .secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.PrestamoPantalla.rowTitle(fila.fila.numero, Cuotas24Text.day(fila.fecha)))
                        .font(estado == .proxima ? DS.Typography.bodyBold : DS.Typography.label)
                        .foregroundStyle(estado == .pagada ? .secondary : .primary)
                    if showsSplit {
                        Text("\(Cuotas24Text.prestamoDetailCapital) \(money(fila.fila.capital)) · "
                             + "\(Cuotas24Text.prestamoDetailInterest) \(money(fila.fila.interes))")
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } trailing: {
            Text(money(fila.pago))
                .font(DS.Typography.label)
                .monospacedDigit()
                .foregroundStyle(estado == .pagada ? .secondary : .primary)
        }
        .padding(DS.Spacing.md)
        .background(estado == .proxima ? theme.accent.opacity(DS.Opacity.subtle) : Color.clear)
        .accessibilityElement(children: .combine)
        .accessibilityValue(estadoText)
        .accessibilityIdentifier("prestamo_pantalla_row_\(fila.fila.numero)")
    }

    private var icon: String {
        switch estado {
        case .pagada: return "checkmark.circle.fill"
        case .proxima: return "circle.inset.filled"
        case .pendiente: return "circle"
        }
    }

    private var estadoText: String {
        switch estado {
        case .pagada: return L10n.PrestamoPantalla.rowPaid
        case .proxima: return L10n.PrestamoPantalla.rowNext
        case .pendiente: return ""
        }
    }

    private func money(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: moneda, forceFullPrecision: true)
    }
}
