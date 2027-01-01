//
//  GastadoHastaHoyLogica.swift
//  Yala
//
//  Con «Solo gastos», Editar cuenta no enseña saldos: enseña lo gastado en la cuenta hasta hoy.
//  La regla de qué cuenta es la de la tarjeta de cuenta del Panel (`AccountSpendingLogic`): sin ajustes ni
//  transferencias, la categoría manda y una devolución resta. «Hasta hoy» corta como el saldo vivo
//  (`LiveBalanceCalculator.TodayCutoff`): lo fechado mañana no cuenta.
//

import Foundation

nonisolated enum GastadoHastaHoyLogica {

    struct Fila: Equatable, Sendable {
        let fecha: Date
        let importe: Double
        /// Lo que cuenta si no es su importe: «mi parte» de un gasto con devoluciones.
        var importeAjustado: Double? = nil
        let tipoAjuste: String?
        let categoriaEsIngreso: Bool?
    }

    struct Resumen: Equatable, Sendable {
        /// Lo gastado hasta hoy, en la moneda de la cuenta.
        let total: Double
        /// La fecha del primer gasto que cuenta; `nil` si no hay ninguno.
        let desde: Date?
        /// Lo gastado en el mes en curso, hasta hoy.
        let esteMes: Double
    }

    static func resumen(_ filas: [Fila], ahora: Date = .now, calendario: Calendar = .current) -> Resumen {
        let corte = LiveBalanceCalculator.TodayCutoff(asOf: ahora, calendar: calendario)
        // El mes como intervalo semiabierto [inicio, inicio del siguiente): el día 1 a medianoche es de este mes y
        // no del anterior (`DateInterval.contains` es cerrado en los dos extremos).
        let mes = calendario.dateInterval(of: .month, for: ahora)
        var total = 0.0
        var esteMes = 0.0
        var desde: Date?
        for fila in filas where corte.counts(fila.fecha) {
            guard let gasto = AccountSpendingLogic.spending(
                amount: fila.importe, adjusted: fila.importeAjustado, adjustmentType: fila.tipoAjuste,
                categoryIsIncome: fila.categoriaEsIngreso
            ) else { continue }
            total += gasto
            if let mes, fila.fecha >= mes.start, fila.fecha < mes.end { esteMes += gasto }
            if desde.map({ fila.fecha < $0 }) ?? true { desde = fila.fecha }
        }
        return Resumen(total: total, desde: desde, esteMes: esteMes)
    }
}

/// La escala de las barras de «Entradas y salidas». Con «Solo gastos» los ingresos no se pintan, así que la barra de
/// gastos se mide contra sí misma; si se midiera contra los ingresos ocultos, saldría a una fracción de su ancho.
nonisolated enum CashFlowBarScale {
    static func maximum(income: Double, expense: Double, isExpensesOnlyMode: Bool) -> Double {
        isExpensesOnlyMode ? expense : max(income, expense)
    }
}
