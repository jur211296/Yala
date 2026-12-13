//
//  TopSpendingCategoriesCalculator.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import Foundation
import SwiftData

struct TopSpendingCategoriesCalculator {
    /// Calculates the top spending categories for a given set of transactions and time interval.
    /// - Parameters:
    ///   - transactions: List of transactions
    ///   - interval: Date interval for filtering
    ///   - currencyCode: Target currency code
    ///   - transactionNatures: Filter by transaction nature (nil = expense only for backwards compatibility)
    ///   - context: ModelContext for fetching exchange rates
    /// - Returns: Sorted list of CategorySpendingSummary
    static func calculateTopSpending(
        transactions: [TransactionItem],
        interval: DateInterval,
        currencyCode: String,
        transactionNatures: Set<TransactionNature>? = nil,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [CategorySpendingSummary] {

        // Determine which natures to include
        let naturesToInclude = transactionNatures ?? [.expense]

        // 1. Filter Transactions
        // - Within interval
        // - Matches requested transaction natures (ingreso o gasto con la regla de toda la app: la categoría manda y,
        //   sin categoría, el signo). Un movimiento sin categoría entra en el trozo «Sin categoría» (decisión A de
        //   Jürgen, 2026-10-23): hasta entonces quedaba fuera y la tarta sumaba menos que el gasto del período.
        // - Excludes balance adjustments and transfers
        // - Excludes bridge-derived loan legs (préstamo a grupos): no son gasto/ingreso propio.
        let filteredTransactions = transactions.filter { transaction in
            guard !adjustment.isSuppressed(transaction) else { return false }
            // Exclude balance adjustments and transfers
            guard transaction.balanceAdjustmentType == nil else { return false }
            let nature: TransactionNature = TransactionClassificationLogic.isIncome(transaction) ? .income : .expense
            guard naturesToInclude.contains(nature) else { return false }
            return interval.contains(transaction.date)
        }

        // 2. Group by Category (Parent) and Sum Amounts
        // Note: Logic says "Group by category parent".
        // If the transaction has a subcategory, it still belongs to the parent category.
        // transaction.category IS the category (parent if direct assignment, or parent of subcategory?)
        // Let's assume transaction.category is the main grouping entity.

        var categoryTotals: [PersistentIdentifier: Double] = [:]
        var categoryMap: [PersistentIdentifier: Category] = [:]
        // «Sin categoría», con signo y POR LADO: con los filtros Ingresos y Gastos a la vez, un ingreso y un gasto sin
        // categoría no se restan entre sí (lo cazó la review del 2026-10-24). Su lado lo dice el signo, así que el de
        // ingresos nunca baja de 0 ni el de gastos sube de 0.
        var uncategorizedIncome = 0.0
        var uncategorizedExpense = 0.0
        // `Σ|parte dudosa|` de cada fila (lote L19, YAL-69): magnitudes, nunca netos (`ApproximateMarkThreshold`).
        var categoryApproximates: [PersistentIdentifier: Double] = [:]
        var uncategorizedApproximate = 0.0

        for transaction in filteredTransactions {
            let category = transaction.category

            // La regla de la app (`CashFlowCalculator.resolvedAmount`), con signo: `adjustment` proyecta un gasto de
            // grupo Caso A a "mi parte" (neto) en vez del total que pagué, y con el importe viaja la parte dudosa de su
            // conversión, que marca la FILA de su categoría (lote L19, YAL-69).
            let resolved = CashFlowCalculator.resolvedAmount(
                transaction, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            let doubleAmount = resolved.value

            guard let category else {
                if TransactionClassificationLogic.isIncome(transaction) {
                    uncategorizedIncome += doubleAmount
                } else {
                    uncategorizedExpense += doubleAmount
                }
                uncategorizedApproximate += resolved.approximateMagnitude
                continue
            }
            let categoryID = category.persistentModelID
            categoryTotals[categoryID, default: 0] += doubleAmount
            categoryApproximates[categoryID, default: 0] += resolved.approximateMagnitude
            categoryMap[categoryID] = category
        }

        // Cada trozo: su clave (`nil` = «Sin categoría»), su importe con signo (para el total) y su magnitud (lo que se
        // pinta). En una categoría la magnitud es la del neto; en «Sin categoría», la suma de las de cada lado.
        var entries: [(id: PersistentIdentifier?, signed: Double, magnitude: Double)] = categoryTotals.map {
            (id: $0.key, signed: $0.value, magnitude: abs($0.value))
        }
        if uncategorizedIncome != 0 || uncategorizedExpense != 0 {
            entries.append((
                id: nil,
                signed: uncategorizedIncome + uncategorizedExpense,
                magnitude: abs(uncategorizedIncome) + abs(uncategorizedExpense)
            ))
        }

        // 3. Calculate Total Expense (Using ABS of the net negative sum)
        let netTotalSigned = entries.reduce(0) { $0 + $1.signed }
        let totalExpense = abs(netTotalSigned)

        // 4. Sort (All categories)
        // Sort by magnitude; a igual importe, «Sin categoría» detrás de cualquier categoría.
        let sortedCategories = entries.sorted {
            if $0.magnitude != $1.magnitude { return $0.magnitude > $1.magnitude }
            return $0.id != nil && $1.id == nil
        }

        // Return all categories (Consumers like TopSpendingCardView can prefix(5) themselves)
        let topCategories = sortedCategories

        // 5. Create Summaries
        return topCategories.compactMap { entry -> CategorySpendingSummary? in
            let category: Category?
            if let id = entry.id {
                guard let found = categoryMap[id] else { return nil }
                category = found
            } else {
                category = nil
            }

            let absAmount = entry.magnitude
            let percentage = totalExpense > 0 ? (absAmount / totalExpense) * 100 : 0
            // La marca de la FILA se mide con lo suyo contra lo que la fila enseña: una categoría exacta no se marca
            // aunque el total del desglose sí (lote L19, YAL-69).
            let approximate = entry.id.map { categoryApproximates[$0, default: 0] } ?? uncategorizedApproximate

            return CategorySpendingSummary(
                category: category,
                amount: absAmount,
                percentage: percentage,
                isApproximate: ApproximateMarkThreshold.marks(approximate: approximate, total: absAmount)
            )
        }
    }
}
