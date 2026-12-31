//
//  RecordarYMarcarTodoLogic.swift
//  Yala
//
//  Saldos de un grupo (YAL-892, GRU-30), como en Yala web:
//  - «Recordar» manda a quien te debe un mensaje con lo que falta.
//  - «Marcar todo como pagado» apunta de una vez los pagos de quienes te deben, y quedan a mano.
//
//  Lógica pura: la vista solo la llama.
//

import Foundation

nonisolated enum RecordarYMarcarTodoLogic {

    /// Los pagos que apuntaría «Marcar todo como pagado», o ninguno si no toca ofrecerlo. Toca cuando no debes nada, te deben
    /// dos pagos o más (con uno, «Saldar» ya es un toque) y todos siguen en el grupo.
    ///
    /// No se ofrece en dos casos en que «quedaron a mano» no sería verdad:
    /// - Alguna de esas deudas tiene un pago por confirmar: primero se contesta «¿Lo recibiste?», o quedaría pagado de más.
    /// - Las deudas vienen convertidas a una sola moneda: el importe es aproximado y no es lo que se debe en la suya.
    static func pagosPorMarcar(
        debts: [Debt], currentUserMemberID: String?, activeMemberIDs: Set<String>,
        payments: [GroupPendingSettlementLogic.Payment], debtsWereConverted: Bool
    ) -> [Debt] {
        guard let me = currentUserMemberID, !debtsWereConverted else { return [] }
        guard !debts.contains(where: { $0.fromMemberID == me }) else { return [] }
        let toMe = debts.filter { $0.toMemberID == me }
        guard toMe.count >= 2,
              toMe.allSatisfy({
                  activeMemberIDs.contains($0.fromMemberID)
                      && GroupPendingSettlementLogic.pending(on: $0, payments: payments) == nil
              }) else { return [] }
        return toMe
    }

    /// Lo que se apunta suma por moneda, en el orden en que salen: nunca se mezclan monedas.
    static func totales(_ debts: [Debt]) -> [GroupBalancesPresentationLogic.CurrencyAmount] {
        var orden: [String] = []
        var suma: [String: Double] = [:]
        for debt in debts {
            if suma[debt.currencyCode] == nil { orden.append(debt.currencyCode) }
            suma[debt.currencyCode, default: 0] += debt.amount
        }
        return orden.map { .init(currencyCode: $0, amount: suma[$0] ?? 0) }
    }

    /// Entre la pregunta y el «sí» pudo entrar algo desde otro teléfono: solo se apunta si lo que se puede marcar ahora
    /// (`pagosPorMarcar`) es justo lo que se preguntó, ni más ni menos.
    static func siguenIgual(_ pedidas: [Debt], ahora: [Debt]) -> Bool {
        !pedidas.isEmpty && pedidas.count == ahora.count && pedidas.allSatisfy { ahora.contains($0) }
    }
}
