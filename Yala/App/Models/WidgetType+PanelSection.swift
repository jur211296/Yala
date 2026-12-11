//
//  WidgetType+PanelSection.swift
//  Yala
//
//  Maps every WidgetType to its thematic Panel section.
//

import Foundation

/// Thematic sections of the Panel. Each widget belongs to exactly one.
///
/// `health` is the P20-06 Salud Financiera section. It already appears in the
/// P20-02 config sheet so the user can toggle it, and its render code picks up
/// the persisted state from the sections-hidden list.
enum PanelSectionKind: String, CaseIterable, Hashable {
    // Declaration order drives the Panel's visual order via `allCases`.
    case accounts
    case health
    case tendencias
    case distribucion
    case planificacion
    case latestRecords
    case tools

    var localizedTitle: String {
        switch self {
        case .health:        return L10n.Panel.sectionHealth
        case .accounts:      return L10n.Panel.accounts
        case .tendencias:    return L10n.Panel.sectionTendencias
        case .distribucion:  return L10n.Panel.sectionDistribucion
        case .planificacion: return L10n.Panel.sectionPlanificacion
        case .latestRecords: return L10n.Panel.sectionLatestRecords
        case .tools:         return L10n.Panel.sectionTools
        }
    }

    /// SF Symbol used in the sections-config sheet.
    var iconName: String {
        switch self {
        case .health:        return "heart.text.square"
        case .accounts:      return "creditcard"
        case .tendencias:    return "chart.line.uptrend.xyaxis"
        case .distribucion:  return "chart.pie"
        case .planificacion: return "calendar"
        case .latestRecords: return "list.bullet.rectangle"
        case .tools:         return "wrench.and.screwdriver"
        }
    }

    /// Nombre en «Configurar Panel». Igual que `localizedTitle` salvo las cuentas, que en el Panel viven bajo
    /// «Tus finanzas»: con dos nombres la persona no reconocía la sección (UX 2.2 · L3-6).
    var configTitle: String {
        self == .accounts ? L10n.Panel.panoramaTitle : localizedTitle
    }

    /// Una línea de qué hay en cada sección, para atreverse a encender lo que no se conoce (UX 2.2 · L3-6).
    var configDescription: String {
        switch self {
        case .accounts:      return L10n.Panel.SectionsConfig.descAccounts
        case .health:        return L10n.Panel.SectionsConfig.descHealth
        case .tendencias:    return L10n.Panel.SectionsConfig.descTrends
        case .distribucion:  return L10n.Panel.SectionsConfig.descDistribution
        case .planificacion: return L10n.Panel.SectionsConfig.descPlanning
        case .latestRecords: return L10n.Panel.SectionsConfig.descLatestRecords
        case .tools:         return L10n.Panel.SectionsConfig.descTools
        }
    }

    /// Sections the user can hide from the config sheet. P20-11 flipped
    /// `.latestRecords` to toggleable so the user can customize every section.
    var canBeHidden: Bool { true }

    /// True when the section has ≥2 widgets — only these show the per-section
    /// preferences gear in the Panel header (P20-03). Single-widget sections
    /// have nothing to reorder or toggle.
    var hasMultipleWidgets: Bool {
        WidgetType.defaultWidgets(in: self).count >= 2
    }

    /// Toggleable sections shown in the config sheet, in display order.
    static var toggleableSections: [PanelSectionKind] {
        Self.allCases.filter(\.canBeHidden)
    }

    /// Sections that participate in the global Panel reorder. Excludes anchored
    /// sections (`accounts`, `health`) which always render first in the Panorama.
    static var reorderableSections: [PanelSectionKind] {
        Self.allCases.filter { $0 != .accounts && $0 != .health }
    }
}

// MARK: - Identifiable

/// Enables `.sheet(item: $binding)` patterns where the section kind itself
/// identifies which per-section preferences sheet to present (P20-03).
extension PanelSectionKind: Identifiable {
    var id: String { rawValue }
}

extension WidgetType {

    var panelSection: PanelSectionKind {
        switch self {
        case .trend, .cashFlow, .weekdayBar:
            return .tendencias
        case .categoriesPie, .subcategoriesPie, .topSpending, .topSubcategories, .tagsPie, .expensesByNeed,
             .gastoDelMes:
            return .distribucion
        case .budgets, .scheduledPayments:
            return .planificacion
        case .latestRecords:
            return .latestRecords
        case .exchangeRate:
            return .tools
        }
    }

    static func defaultWidgets(in section: PanelSectionKind) -> [WidgetType] {
        WidgetType.allCases.filter { $0.panelSection == section }
    }

    /// Whether this widget renders a distinct layout at `.medium` vs `.large`
    /// size. Only types with real visual variants expose the M/L picker in
    /// `PanelSectionPreferencesSheet`. Types without variants (single-layout
    /// widgets or widgets with their own dedicated sub-picker like
    /// `scheduledPayments`) return `false`.
    var supportsSize: Bool {
        switch self {
        case .cashFlow, .expensesByNeed, .topSpending, .topSubcategories,
             .categoriesPie, .subcategoriesPie, .budgets, .scheduledPayments,
             .trend, .weekdayBar, .tagsPie:
            return true
        case .latestRecords, .exchangeRate, .gastoDelMes:
            return false
        }
    }
}
