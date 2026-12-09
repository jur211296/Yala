//
//  DebtSimplificationService.swift
//  Yala
//
//  Minimum cash flow algorithm for debt simplification.
//  Reduces the number of transfers needed to settle debts in a group.
//

import Foundation

/// A debt between two members in a specific currency.
///
/// `nonisolated` (2026-09-07): un value type `Sendable` de cuatro campos no necesita actor, y sin la
/// anotación el default del target (`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`) aísla también su `id`
/// computado — con lo que la lógica pura que lo usa como clave de dedup
/// (`SettlementReminderLogic`, `nonisolated`) no puede leerlo: warning hoy, error en Swift 6. La
/// alternativa era duplicar el formato de `id` en el consumidor, que es peor: dos fuentes de verdad
/// para la misma clave, y el desajuste sería silencioso.
nonisolated struct Debt: Equatable, Sendable, Identifiable {
    var id: String { "\(fromMemberID)-\(toMemberID)-\(currencyCode)" }
    let fromMemberID: String
    let toMemberID: String
    let amount: Double
    let currencyCode: String
}

enum DebtSimplificationService {

    private static let epsilon: Double = 0.01

    /// Simplifies debts using the minimum cash flow algorithm.
    /// Groups debts by currency and simplifies each group independently.
    /// - Parameter debts: Raw debts (one per expense-share pair).
    /// - Returns: Simplified debts (minimum transfers).
    static func simplify(debts: [Debt]) -> [Debt] {
        guard !debts.isEmpty else { return [] }

        let grouped = Dictionary(grouping: debts, by: \.currencyCode)
        var result: [Debt] = []

        // Por código de moneda, no en el orden del `Dictionary`: ese orden cambia en cada lanzamiento.
        for currencyCode in grouped.keys.sorted() {
            guard let currencyDebts = grouped[currencyCode] else { continue }
            result.append(contentsOf: simplifyForCurrency(currencyDebts, currencyCode: currencyCode))
        }

        return result
    }

    /// Greedy minimum cash flow O(n^2) for a single currency.
    private static func simplifyForCurrency(_ debts: [Debt], currencyCode: String) -> [Debt] {
        // 1. Calculate net balance per member
        var netBalance: [String: Double] = [:]

        for debt in debts {
            netBalance[debt.fromMemberID, default: 0] -= debt.amount
            netBalance[debt.toMemberID, default: 0] += debt.amount
        }

        // Remove near-zero balances
        netBalance = netBalance.filter { abs($0.value) > epsilon }

        var result: [Debt] = []

        // 2. Iteratively settle: match max creditor with max debtor
        while true {
            guard let maxCreditor = pick(.creditor, in: netBalance),
                  maxCreditor.value > epsilon,
                  let maxDebtor = pick(.debtor, in: netBalance),
                  maxDebtor.value < -epsilon else {
                break
            }

            let transferAmount = min(maxCreditor.value, abs(maxDebtor.value))
            let rounded = roundToTwoDecimals(transferAmount)

            if rounded > 0 {
                result.append(Debt(
                    fromMemberID: maxDebtor.key,
                    toMemberID: maxCreditor.key,
                    amount: rounded,
                    currencyCode: currencyCode
                ))
            }

            netBalance[maxDebtor.key, default: 0] += transferAmount
            netBalance[maxCreditor.key, default: 0] -= transferAmount

            // Clean up near-zero balances
            if abs(netBalance[maxDebtor.key] ?? 0) <= epsilon {
                netBalance.removeValue(forKey: maxDebtor.key)
            }
            if abs(netBalance[maxCreditor.key] ?? 0) <= epsilon {
                netBalance.removeValue(forKey: maxCreditor.key)
            }
        }

        return result
    }

    private enum Side { case creditor, debtor }

    /// El mayor acreedor o el mayor deudor, con un desempate determinista. `max`/`min` sobre el `Dictionary` se quedaban
    /// con el primero que encontraban, y ese orden depende de la semilla de hash del proceso: ante un empate, «quién paga
    /// a quién» salía distinto en cada apertura y en cada resumen compartido (card del lote L08, 2.3.1). Se compara en
    /// céntimos redondeados —dos saldos iguales que llegan sumados en otro orden pueden diferir en el último bit— y, a
    /// igual importe, gana el menor `memberID`, que es el mismo en todos los dispositivos.
    private static func pick(_ side: Side, in balances: [String: Double]) -> (key: String, value: Double)? {
        balances.min { lhs, rhs in
            let left = cents(lhs.value)
            let right = cents(rhs.value)
            if left != right {
                return side == .creditor ? left > right : left < right
            }
            return lhs.key < rhs.key
        }
    }

    private static func cents(_ value: Double) -> Int {
        Int((value * 100).rounded())
    }

    /// Rounds to 2 decimal places using banker's rounding.
    private static func roundToTwoDecimals(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }
}
