//
//  RecordsModels.swift
//  Yala
//
//  Created by Yala - Records Feature.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Transaction Nature (Income/Expense only)

/// Simple income/expense filter for Statistics views
/// Empty set = all transactions (like other filters)
enum TransactionNature: String, CaseIterable, Identifiable {
    case income
    case expense

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .income: return L10n.Transaction.TransactionType.income
        case .expense: return L10n.Transaction.TransactionType.expense
        }
    }

    var color: Color {
        switch self {
        case .income: return .incomeGraph
        case .expense: return .expenseGraph
        }
    }
}

// MARK: - Transaction Type Filter

/// Filter options for transaction type
enum TransactionTypeFilter: String, CaseIterable, Identifiable {
    case all
    case income
    case expense
    case transfer
    /// Gasto e ingreso marcados y Transferencia sin marcar: todo menos lo interno (REG-25).
    case expenseAndIncome

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: return L10n.Common.all
        case .income: return L10n.Transaction.TransactionType.income
        case .expense: return L10n.Transaction.TransactionType.expense
        case .transfer: return L10n.Transaction.TransactionType.transfer
        case .expenseAndIncome:
            return [L10n.Transaction.TransactionType.expense, L10n.Transaction.TransactionType.income]
                .formatted(.list(type: .and).locale(AppLocale.current))
        }
    }

    /// Icon for the filter option
    var iconName: String {
        switch self {
        case .all: return "arrow.left.arrow.right"
        case .income: return "arrow.down.circle"
        case .expense: return "arrow.up.circle"
        case .transfer: return "arrow.left.arrow.right.circle"
        case .expenseAndIncome: return "arrow.up.arrow.down"
        }
    }
}

// MARK: - Records Context

/// Context passed from Panel to pre-fill filters
struct RecordsFilterContext {
    var accountID: PersistentIdentifier?
    var categoryID: PersistentIdentifier?
    var subcategoryName: String?
    var need: SubcategoryNeed?
    var transactionType: TransactionTypeFilter?
    var period: DetailPeriod?
    var searchText: String?
    var isFromSearch: Bool = false  // Hide FAB when coming from global search

    static let empty = RecordsFilterContext()
}
