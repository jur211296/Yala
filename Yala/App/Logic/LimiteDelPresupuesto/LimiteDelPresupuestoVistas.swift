//
//  LimiteDelPresupuestoVistas.swift
//  Yala
//
//  Lo que la fila y el detalle de un presupuesto dicen de su regla: «20 % de lo que ganas» o «Según lo que gastas»
//  bajo el límite, y el aviso de un ingreso fijo que no llegó («Sueldo no llegó el día 28: el límite bajó S/ 960.00»).
//  Gris, nunca rojo: no es una alerta, es por qué cambió la cifra. Con monto fijo no pinta nada.
//

import SwiftUI

struct LimiteReglaNota: View {
    let summary: BudgetSummary
    /// Identificador de la línea de la regla; el aviso del ingreso lleva el mismo con `_missing_income`.
    let identificador: String
    var font: Font = DS.Typography.captionSmall
    var alineacion: HorizontalAlignment = .leading

    @Environment(AppPreferences.self) private var appPreferences

    private typealias T = L10n.PresupuestosIALimite

    var body: some View {
        if let resultado = summary.limitResult, resultado.reglaElegida != .fijo,
           LimiteDelPresupuesto.admiteRegla(periodType: summary.budget.periodType),
           let regla = Self.lineaDeLaRegla(resultado, porcentaje: summary.budget.limitRulePercent,
                                           fijo: monto(summary.budget.limitAmount)) {
            VStack(alignment: alineacion, spacing: DS.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .accessibilityHidden(true)
                    Text(regla)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(identificador)
                }
                if case .ingresoNoLlego(let nombre, let total, let dia, let bajada)? = resultado.ingresoQueNoLlego {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .accessibilityHidden(true)
                        Text(T.ingresoNoLlego(nombre: nombre, monto: monto(total), dia: dia, bajada: monto(bajada)))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("\(identificador)_missing_income")
                    }
                }
            }
            .font(font)
            .foregroundStyle(Color.secondary)
        }
    }

    private func monto(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: summary.budget.currencyCode)
    }

    /// La línea de la regla: la etiqueta si la siguió, o por qué aún usa el monto fijo.
    static func lineaDeLaRegla(_ resultado: LimiteDelPresupuesto.Resultado, porcentaje: Double, fijo: String) -> String? {
        if let etiqueta = T.etiqueta(resultado, porcentaje: porcentaje) { return etiqueta }
        switch resultado.notas.first {
        case .sinIngresos: return T.ingresosSinDatos(fijo)
        case .sinHistoria: return T.gastoSinDatos(fijo)
        default: return nil
        }
    }

    /// Para VoiceOver de una fila que combina sus hijos con etiqueta propia.
    static func textoHablado(_ summary: BudgetSummary, fijo: String) -> String? {
        guard let resultado = summary.limitResult, resultado.reglaElegida != .fijo,
              LimiteDelPresupuesto.admiteRegla(periodType: summary.budget.periodType) else { return nil }
        return lineaDeLaRegla(resultado, porcentaje: summary.budget.limitRulePercent, fijo: fijo)
    }
}
