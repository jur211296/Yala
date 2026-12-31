//
//  RegistrosQueCuentan.swift
//  Yala
//
//  Los registros que suman en un presupuesto (PRE-20, YAL-889): los mismos que `BudgetsViewModel.calculateSpending`, del más
//  reciente al más antiguo, con lo que pesa cada uno en la divisa del presupuesto. Como «Registros que cuentan» de Yala web.
//

import Foundation
import SwiftData

struct RegistroQueCuenta: Identifiable, Equatable {
    let id: PersistentIdentifier
    let fecha: Date
    let titulo: String
    /// La subcategoría, solo si el título es la descripción: si no, ya es el título.
    let subcategoria: String?
    let cuenta: String?
    /// Lo que cuenta en el presupuesto, en su divisa: un gasto en positivo, una devolución en negativo.
    let importe: Double
    let esAproximado: Bool
    /// El importe del registro, si no es el que cuenta: otra divisa, o tu parte de un gasto compartido.
    let original: Original?
    /// Los nombres de su fila de «Por categoría», que es lo que filtra la lista.
    let filaDeCategoria: String
    let filaDeSubcategoria: String

    struct Original: Equatable {
        let importe: Double
        let divisa: String
    }
}

enum RegistrosQueCuentan {
    /// Cuántos se ven antes de «Ver todos».
    static let aLaVista = 6
    /// Tope de filas pintadas; el resto se dice y se ve en Registros.
    static let tope = 200

    static func calcular(
        budget: Budget,
        transactions: [TransactionItem],
        interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> [RegistroQueCuenta] {
        BudgetsViewModel.filterTransactions(transactions, forBudget: budget, in: interval, adjustment: adjustment)
            .sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
            .map { tx in
                let checked = BudgetsViewModel.budgetAmountChecked(
                    of: tx, in: budget.currencyCode, adjustment: adjustment, converter: converter)
                let importe = BudgetsViewModel.spentContribution(checked.value)
                let nota = tx.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let subcategoria = tx.subcategory?.name
                let distinto = tx.currencyCode != budget.currencyCode || abs(abs(tx.amount) - abs(importe)) > 0.005
                // Los mismos nombres que `BudgetsViewModel.combinedBreakdown`: la categoría manda.
                let categoria = tx.category?.name
                return RegistroQueCuenta(
                    id: tx.persistentModelID,
                    fecha: tx.date,
                    titulo: nota.isEmpty ? subcategoria ?? L10n.Subcategory.noSubcategory : nota,
                    subcategoria: nota.isEmpty ? nil : subcategoria,
                    cuenta: tx.account?.name,
                    importe: importe,
                    esAproximado: checked.approximateMagnitude > 0,
                    original: distinto ? .init(importe: tx.amount, divisa: tx.currencyCode) : nil,
                    filaDeCategoria: categoria ?? L10n.Report.uncategorized,
                    filaDeSubcategoria: categoria == nil
                        ? L10n.Report.uncategorized : subcategoria ?? L10n.Subcategory.noSubcategory
                )
            }
    }

    /// Los de una categoría o de una de sus subcategorías; sin categoría elegida, todos.
    static func filtrar(
        _ registros: [RegistroQueCuenta], categoria: String?, subcategoria: String?
    ) -> [RegistroQueCuenta] {
        guard let categoria else { return registros }
        return registros.filter {
            $0.filaDeCategoria == categoria && (subcategoria == nil || $0.filaDeSubcategoria == subcategoria)
        }
    }

    /// Los que se pintan. Con una categoría elegida se ven de una vez, como en la web.
    static func visibles(_ registros: [RegistroQueCuenta], hayFiltro: Bool, todos: Bool) -> [RegistroQueCuenta] {
        Array(registros.prefix(hayFiltro || todos ? tope : aLaVista))
    }
}
