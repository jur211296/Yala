//
//  BudgetModels.swift
//  Yala
//
//  Budget-related enums and data structures
//

import Foundation
import SwiftData

// MARK: - Budget Period Type

enum BudgetPeriodType: String, CaseIterable, Identifiable {
    case weekly = "weekly"
    case monthly = "monthly"
    case yearly = "yearly"
    case unique = "unique"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .weekly:
            return NSLocalizedString("budgets.period.weekly", comment: "Weekly budget period")
        case .monthly:
            return NSLocalizedString("budgets.period.monthly", comment: "Monthly budget period")
        case .yearly:
            return NSLocalizedString("budgets.period.yearly", comment: "Yearly budget period")
        case .unique:
            return NSLocalizedString("budgets.period.unique", comment: "One-time budget period")
        }
    }
}

// MARK: - Budget Status

enum BudgetStatus: String, Identifiable {
    case exceeded = "exceeded"
    case active = "active"
    case inactive = "inactive"

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .exceeded:
            return NSLocalizedString("budgets.status.exceeded", comment: "Exceeded budgets section")
        case .active:
            return NSLocalizedString("budgets.status.active", comment: "Active budgets section")
        case .inactive:
            return NSLocalizedString("budgets.status.inactive", comment: "Inactive budgets section")
        }
    }

    var sortOrder: Int {
        switch self {
        case .exceeded: return 0
        case .active: return 1
        case .inactive: return 2
        }
    }
}

// MARK: - Budget Summary

struct BudgetSummary: Identifiable, Equatable {
    let budget: Budget
    let spent: Double
    let percentage: Double
    let daysRemaining: Int
    let status: BudgetStatus
    let icon: String
    let color: String
    /// Lo gastado HOY dentro del período (el cupo del día, `DailyAllowanceLogic`). 0 si el período no está en curso.
    var spentToday: Double = 0
    /// El límite del período con la regla del presupuesto (`LimiteDelPresupuesto.delPeriodo`). Sin él, el monto fijo.
    var limitResult: LimiteDelPresupuesto.Resultado? = nil

    /// El límite que enseñan la fila, el detalle y el Panel: el de la regla, o el monto fijo.
    var limit: Double { limitResult?.limite ?? budget.limitAmount }

    /// El límite lleva «≈»: salió, en lo que pesa, de una tasa aproximada (`ApproximateMarkThreshold`).
    var limitIsApproximate: Bool {
        ApproximateMarkThreshold.marks(approximate: limitResult?.magnitudAproximada ?? 0, total: limit)
    }

    var id: PersistentIdentifier {
        budget.persistentModelID
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.budget.persistentModelID == rhs.budget.persistentModelID
            && lhs.spent == rhs.spent
            && lhs.percentage == rhs.percentage
            && lhs.daysRemaining == rhs.daysRemaining
            && lhs.status == rhs.status
            && lhs.icon == rhs.icon
            && lhs.color == rhs.color
            && lhs.spentToday == rhs.spentToday
            && lhs.limitResult == rhs.limitResult
    }
}

// MARK: - Budget Navigation ID

/// Wrapper for budget PersistentIdentifier to avoid conflict with ScheduledPayment's
/// `.navigationDestination(for: PersistentIdentifier.self)` in the shared PlanningView NavigationStack.
struct BudgetNavigationID: Hashable {
    let id: PersistentIdentifier
}

/// Las gráficas de un presupuesto, empujadas desde su detalle por VALOR. El destino lo registra el propio detalle, que
/// vive en la pila que lleva la columna de detalle de Planificación (`PlanningView`). Sin esa pila, el
/// `navigationDestination(isPresented:)` de antes no empujaba nada: el botón de gráficas no hacía nada (auditoría
/// UX 2.2, lote 9).
struct BudgetChartsNavigationID: Hashable {
    let id: PersistentIdentifier
}

// MARK: - Period Option

struct PeriodOption: Identifiable {
    let date: Date
    let title: String
    let subtitle: String
    let isCurrent: Bool
    var isSelected: Bool = false

    var id: Date { date }
}
