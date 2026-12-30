//
//  ConciliadorListoView.swift
//  Yala
//
//  Al cerrar: si el mes cuadra, lo que se registró o fue a la Bandeja, el saldo y, si queda diferencia, «Ajustar».
//  «Ver noviembre en Registros» de la maqueta se sustituye por «Listo» (decidido sin consultar, 9-dic-2026: abrir
//  Registros con el filtro del mes desde una hoja es un camino nuevo que no está en el encargo).
//
//  En una tarjeta con dos monedas (card YAL-566) el cierre va por línea: «Soles: cuadra con tu banco» o «Dólares: quedó a
//  US$ Z del banco», cada una con su saldo y su «Ajustar» (la regla de siempre: solo si no cuadra y nada quedó en la
//  Bandeja). Con una sola línea, como siempre.
//

import SwiftData
import SwiftUI

struct ConciliadorListoView: View {
    let modelo: ConciliadorModelo
    let alCerrar: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    /// Con más de una línea, el cierre va moneda por moneda.
    private func porLinea(_ resumen: ConciliadorModelo.Resumen) -> Bool { resumen.lineas.count > 1 }

    /// Cuadra la tarjeta entera: todas sus líneas (una cuenta normal: la suya).
    private func cuadraTodo(_ resumen: ConciliadorModelo.Resumen) -> Bool {
        porLinea(resumen) ? resumen.lineas.allSatisfy(\.cuadra) : resumen.cuadra
    }

    private func titulo(_ resumen: ConciliadorModelo.Resumen) -> String {
        if cuadraTodo(resumen) { return ConciliadorTexto.listoCuadra(modelo.mes) }
        if porLinea(resumen) { return L10n.ConciliadorTarjeta.listoAlgunaNoCuadra }
        return ConciliadorTexto.listoA(monto(abs(resumen.saldoBanco - resumen.saldoFinal),
                                               aproximado: resumen.aproximado.diferencia))
    }

    var body: some View {
        ScrollView {
            if let resumen = modelo.resumen {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    Image(systemName: cuadraTodo(resumen) ? "checkmark.seal.fill" : "equal.circle")
                        .font(DS.Typography.largeTitle)
                        .foregroundStyle(cuadraTodo(resumen) ? Color.incomeAmount : Color.conciliadorAmbarTexto)
                        .accessibilityHidden(true)
                    Text(titulo(resumen))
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
                    if porLinea(resumen) {
                        ForEach(resumen.lineas, id: \.lineaID) { linea in
                            bloqueLinea(linea, destino: resumen.destino, aBandeja: resumen.aBandeja)
                        }
                    }
                    if ofreceAlgunAjuste(resumen) {
                        Text(ConciliadorTexto.notaAjuste)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thSecondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if resumen.ajustado && !porLinea(resumen) {
                        Label(ConciliadorTexto.ajustado, systemImage: "checkmark.circle.fill")
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.thPrimaryText)
                            .accessibilityIdentifier("conciliador_adjusted")
                    }
                    if resumen.fueRegalo {
                        Label(ConciliadorTexto.notaRegalo(), systemImage: "gift")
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
            if let resumen = modelo.resumen, !porLinea(resumen), resumen.ofreceAjuste {
                YalaSecondaryButton(ConciliadorTexto.ajustar(monto(resumen.saldoBanco - resumen.saldoFinal,
                                                                   aproximado: resumen.aproximado.diferencia))) {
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

    private func ofreceAlgunAjuste(_ resumen: ConciliadorModelo.Resumen) -> Bool {
        porLinea(resumen) ? resumen.lineas.contains { $0.ofreceAjuste(destino: resumen.destino) } : resumen.ofreceAjuste
    }

    /// Una moneda de la tarjeta: si cuadra o a cuánto quedó, su saldo y, si toca, su «Ajustar».
    private func bloqueLinea(_ linea: ConciliadorModelo.ResumenLinea, destino: ConciliadorLogica.Destino,
                             aBandeja: Int) -> some View {
        let nombre = ConciliadorTexto.nombreDeMoneda(linea.moneda)
        let saldo = linea.ajustado ? linea.saldoBanco : linea.saldoFinal
        let aproximado = linea.ajustado ? linea.aproximado.banco : linea.aproximado.final
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label(linea.cuadra ? L10n.ConciliadorTarjeta.lineaCuadra(nombre)
                               : L10n.ConciliadorTarjeta.lineaA(nombre, monto: monto(abs(linea.saldoBanco - linea.saldoFinal),
                                                                                     moneda: linea.moneda,
                                                                                     aproximado: linea.aproximado.diferencia)),
                  systemImage: linea.cuadra ? "checkmark.circle.fill" : "equal.circle")
                .font(DS.Typography.bodyBold)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(comoQuedo(saldo, moneda: linea.moneda, aproximado: aproximado, aBandeja: aBandeja))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if linea.ajustado {
                Label(ConciliadorTexto.ajustado, systemImage: "checkmark.circle.fill")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("conciliador_adjusted_\(linea.moneda)")
            } else if linea.ofreceAjuste(destino: destino) {
                YalaSecondaryButton(ConciliadorTexto.ajustar(monto(linea.saldoBanco - linea.saldoFinal,
                                                                   moneda: linea.moneda,
                                                                   aproximado: linea.aproximado.diferencia))) {
                    modelo.ajustar(linea: linea.lineaID, context: modelContext)
                }
                .accessibilityIdentifier("conciliador_adjust_\(linea.moneda)")
            }
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("conciliador_done_line_\(linea.moneda)")
    }

    private func lineas(_ resumen: ConciliadorModelo.Resumen) -> [String] {
        var lineas: [String] = []
        if resumen.registrados > 0 {
            lineas.append(ConciliadorTexto.listoRegistre(resumen.registrados, cuenta: modelo.cuenta.name))
        }
        if resumen.aBandeja > 0 { lineas.append(ConciliadorTexto.listoBandeja(resumen.aBandeja)) }
        if resumen.montosCambiados > 0 { lineas.append(ConciliadorTexto.listoMontos(resumen.montosCambiados)) }
        if resumen.pasadosACuotas > 0 { lineas.append(L10n.ConciliadorTarjeta.listoPasados(resumen.pasadosACuotas)) }
        if resumen.movidos > 0 { lineas.append(ConciliadorTexto.listoMovidos(resumen.movidos)) }
        // Con varias monedas, cada saldo va en el bloque de su línea.
        guard !porLinea(resumen) else { return lineas }
        let delBanco = resumen.aBandeja == 0 && resumen.ajustado
        lineas.append(comoQuedo(delBanco ? resumen.saldoBanco : resumen.saldoFinal, moneda: nil,
                                aproximado: delBanco ? resumen.aproximado.banco : resumen.aproximado.final, aBandeja: resumen.aBandeja))
        return lineas
    }

    private func comoQuedo(_ saldo: Double, moneda: String?, aproximado: Bool, aBandeja: Int) -> String {
        ConciliadorTexto.listoComoQuedo(
            saldo, esTarjeta: AccountType(rawValue: modelo.cuenta.type) == .creditCard, aBandeja: aBandeja > 0,
            monto: { monto($0, moneda: moneda, aproximado: aproximado) })
    }

    private func monto(_ valor: Double, moneda: String? = nil, aproximado: Bool = false) -> String {
        appPreferences.currency(valor, currencyCode: moneda ?? modelo.monedaCuenta, isEstimate: aproximado)
    }
}
