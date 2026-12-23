//
//  WidgetConfigOptions.swift
//  YalaWidgets
//
//  Shared configuration options for widget customization.
//  Includes display mode options and what «Registrar» opens.
//

import AppIntents

// MARK: - Selection Mode Option

/// Selection mode for list-based widgets (Budgets, Scheduled Payments)
enum SelectionModeOption: String, AppEnum {
    case automatic  // Default logic (top 3 by critical/date)
    case custom     // User selects specific items

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "widget.selection.mode.type")
    }

    static var caseDisplayRepresentations: [SelectionModeOption: DisplayRepresentation] {
        [
            .automatic: DisplayRepresentation(title: "widget.selection.automatic"),
            .custom: DisplayRepresentation(title: "widget.selection.custom")
        ]
    }
}

// MARK: - Quick Entry Option

/// Qué abre «Registrar» en pequeño. Los `rawValue` quedan guardados en el widget puesto: no se renombran.
enum QuickEntryActionOption: String, AppEnum {
    case manual
    case voice
    case image

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "widget.quick.opens")
    }

    static var caseDisplayRepresentations: [QuickEntryActionOption: DisplayRepresentation] {
        [
            .manual: DisplayRepresentation(title: "widget.quick.manual"),
            .voice: DisplayRepresentation(title: "widget.quick.voice"),
            .image: DisplayRepresentation(title: "widget.quick.photo")
        ]
    }

    var action: QuickEntryAction {
        switch self {
        case .manual: return .manual
        case .voice: return .voice
        case .image: return .image
        }
    }
}

// MARK: - Spending Breakdown Option

/// Por qué reparte el gasto «En qué gastas». Los `rawValue` quedan guardados en el widget puesto: no se renombran.
enum SpendingBreakdownOption: String, AppEnum {
    case categories
    case subcategories

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "widget.spending.by")
    }

    static var caseDisplayRepresentations: [SpendingBreakdownOption: DisplayRepresentation] {
        [
            .categories: DisplayRepresentation(title: "widget.ui.categories"),
            .subcategories: DisplayRepresentation(title: "widget.ui.subcategories")
        ]
    }

    /// Estadísticas › Distribución, con las categorías o con las subcategorías a la vista.
    var path: String {
        switch self {
        case .categories: return "statistics/categories"
        case .subcategories: return WidgetDeepLink.subcategories
        }
    }

    var shortTitle: String {
        switch self {
        case .categories: return String(localized: "widget.ui.categories", bundle: .main)
        case .subcategories: return String(localized: "widget.ui.subcategories", bundle: .main)
        }
    }
}
