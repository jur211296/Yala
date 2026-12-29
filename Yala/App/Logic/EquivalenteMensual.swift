//
//  EquivalenteMensual.swift
//  Yala
//
//  Por cuánto se multiplica un pago planificado para saber lo que cuesta al mes: diario × 30/n, semanal × 4,33/n,
//  mensual × 1/n, anual × 1/(12·n). Un pago único cuenta una vez. Lo usan Yala IA y «Suscripciones» de Estadísticas; en la
//  web y el conector es `monthlyMultiplier` (`shared-core/src/logic/recurring.ts`). Si cambias uno, cambia el otro.
//

import Foundation

enum EquivalenteMensual {

    static func multiplicador(de payment: ScheduledPayment) -> Double {
        guard payment.isRecurring else { return 1.0 }
        let interval = Double(max(1, payment.recurrenceInterval))
        switch RecurrenceType(rawValue: payment.recurrenceType) ?? .monthly {
        case .daily: return 30.0 / interval
        case .weekly: return 4.33 / interval
        case .monthly: return 1.0 / interval
        case .yearly: return 1.0 / (12.0 * interval)
        }
    }
}
