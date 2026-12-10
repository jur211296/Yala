//
//  ConciliadorListoView.swift
//  Yala
//
//  Al cerrar: si el mes cuadra, lo que se registró o fue a la Bandeja, el saldo y, si queda diferencia, «Ajustar».
//  «Ver noviembre en Registros» de la maqueta se sustituye por «Listo» (decidido sin consultar, 9-dic-2026: abrir
//  Registros con el filtro del mes desde una hoja es un camino nuevo que no está en el encargo).
//

import SwiftData
import SwiftUI

struct ConciliadorListoView: View {
    let modelo: ConciliadorModelo
    let alCerrar: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        ScrollView {
            if let resumen = modelo.resumen {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Image(systemName: resumen.cuadra ? "checkmark.seal.fill" : "equal.circle")
                        .font(DS.Typography.largeTitle)
                        .foregroundStyle(resumen.cuadra ? Color.incomeAmount : Color.conciliadorAmbarTexto)
                        .accessibilityHidden(true)
                    Text(resumen.cuadra ? ConciliadorTexto.listoCuadra(modelo.mes)
                                        : ConciliadorTexto.listoA(monto(abs(resumen.saldoBanco - resumen.saldoFinal))))
                        .font(DS.Typography.title2)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("conciliador_done_title")
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        ForEach(lineas(resumen), id: \.self) { linea in
                            Text(linea)
                                .font(DS.Typography.body)
                                .foregroundStyle(.thSecondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("conciliador_done_summary")
                    if resumen.ofreceAjuste {
                        Text(ConciliadorTexto.notaAjuste)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if resumen.ajustado {
                        Label(ConciliadorTexto.ajustado, systemImage: "checkmark.circle.fill")
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thPrimaryText)
                            .accessibilityIdentifier("conciliador_adjusted")
                    }
                    if resumen.fueRegalo {
                        Label(ConciliadorTexto.notaRegalo, systemImage: "gift")
                            .font(DS.Typography.caption)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("conciliador_gift_used")
                    }
                }
                .padding(DS.Spacing.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .readableColumn()
            }
        }
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { botones }
    }

    private var botones: some View {
        VStack(spacing: DS.Spacing.sm) {
            if let resumen = modelo.resumen, resumen.ofreceAjuste {
                YalaSecondaryButton(ConciliadorTexto.ajustar(monto(resumen.saldoBanco - resumen.saldoFinal))) {
                    modelo.ajustar(context: modelContext)
                }
                .accessibilityIdentifier("conciliador_adjust")
            }
            YalaPrimaryButton(ConciliadorTexto.listo, keepsDisabledToneInBar: true) { alCerrar() }
                .accessibilityIdentifier("conciliador_done")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.sm)
    }

    private func lineas(_ resumen: ConciliadorModelo.Resumen) -> [String] {
        var lineas: [String] = []
        if resumen.registrados > 0 {
            lineas.append(ConciliadorTexto.listoRegistre(resumen.registrados, cuenta: modelo.cuenta.name))
        }
        if resumen.aBandeja > 0 { lineas.append(ConciliadorTexto.listoBandeja(resumen.aBandeja)) }
        if resumen.montosCambiados > 0 { lineas.append(ConciliadorTexto.listoMontos(resumen.montosCambiados)) }
        if resumen.movidos > 0 { lineas.append(ConciliadorTexto.listoMovidos(resumen.movidos)) }
        if resumen.aBandeja > 0 {
            lineas.append(ConciliadorTexto.listoSaldoBandeja(monto(resumen.saldoFinal)))
        } else {
            lineas.append(ConciliadorTexto.listoSaldo(monto(resumen.ajustado ? resumen.saldoBanco : resumen.saldoFinal)))
        }
        return lineas
    }

    private func monto(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: modelo.monedaCuenta)
    }
}
