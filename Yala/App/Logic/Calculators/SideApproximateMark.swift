//
//  SideApproximateMark.swift
//  Yala
//
//  La marca «≈» de los totales de ingresos y de gastos de un período, por lado. Misma regla que `CashFlowCalculator`
//  (la del hero y el flujo de caja): el numerador suma las magnitudes convertidas con una tasa dudosa de ese lado y el
//  denominador, las magnitudes del lado (`ApproximateMarkThreshold`). Una señal por lado, no una del período: un gasto
//  mal convertido no le pone «≈» al total de ingresos.
//
//  Lote B de hallazgos 2.3.1 (3-dic-2026): el KPI de ingresos y de gastos de Tendencias no llevaba marca.
//

import Foundation

struct SideApproximateMark: Equatable {
    private var incomeApproximate = 0.0
    private var incomeMagnitude = 0.0
    private var expenseApproximate = 0.0
    private var expenseMagnitude = 0.0

    /// Suma un movimiento ya resuelto (`CashFlowCalculator.resolvedAmount`) a su lado.
    mutating func add(isIncome: Bool, value: Double, approximateMagnitude: Double) {
        if isIncome {
            incomeApproximate += approximateMagnitude
            incomeMagnitude += abs(value)
        } else {
            expenseApproximate += approximateMagnitude
            expenseMagnitude += abs(value)
        }
    }

    var incomeIsApproximate: Bool {
        ApproximateMarkThreshold.marks(approximate: incomeApproximate, total: incomeMagnitude)
    }

    var expenseIsApproximate: Bool {
        ApproximateMarkThreshold.marks(approximate: expenseApproximate, total: expenseMagnitude)
    }
}
