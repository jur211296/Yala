//
//  MoreAccess+Presentacion.swift
//  Yala
//
//  Cómo se ve cada acceso de la vista Más (ícono, título, frase corta y color propio). Los mismos que tenían las
//  tarjetas de antes de la opción B: no cambia ningún nombre ni ningún ícono.
//

import SwiftUI

extension MoreAccess {
    var icon: String {
        switch self {
        case .panel: return ConfigurableTab.panel.iconName
        case .records: return ConfigurableTab.records.iconName
        case .insights: return DetailViewTab.insights.icon
        case .trends: return DetailViewTab.trends.icon
        case .categories: return DetailViewTab.categories.icon
        case .budgets: return PlanningTab.budgets.icon
        case .scheduledPayments: return PlanningTab.scheduledPayments.icon
        case .installments: return PlanningTab.installments.icon
        case .goals: return PlanningTab.goals.icon
        case .comparativa: return ReportTab.comparativa.icon
        case .flujoDeCaja: return ReportTab.flujoDeCaja.icon
        case .groups: return ConfigurableTab.groups.iconName
        case .profile: return "person.crop.circle.fill"
        }
    }

    var title: String {
        switch self {
        case .panel: return L10n.Tab.panel
        case .records: return ConfigurableTab.records.displayName
        case .insights: return DetailViewTab.insights.title
        case .trends: return DetailViewTab.trends.title
        case .categories: return DetailViewTab.categories.title
        case .budgets: return PlanningTab.budgets.displayName
        case .scheduledPayments: return PlanningTab.scheduledPayments.displayName
        case .installments: return PlanningTab.installments.displayName
        case .goals: return PlanningTab.goals.displayName
        case .comparativa: return ReportTab.comparativa.title
        case .flujoDeCaja: return ReportTab.flujoDeCaja.title
        case .groups: return ConfigurableTab.groups.displayName
        case .profile: return L10n.Profile.title
        }
    }

    /// La frase corta: solo la llevan las dos tarjetas grandes de arriba (las filas van con el título solo).
    var subtitle: String {
        switch self {
        case .panel: return L10n.More.Subtitle.panel
        case .records: return L10n.More.Subtitle.records
        case .insights: return L10n.More.Subtitle.insights
        case .trends: return L10n.More.Subtitle.trends
        case .categories: return L10n.More.Subtitle.distribution
        case .budgets: return L10n.More.Subtitle.budgets
        case .scheduledPayments: return L10n.More.Subtitle.scheduledPayments
        case .installments: return L10n.More.Subtitle.installments
        case .goals: return L10n.More.Subtitle.goals
        case .comparativa: return L10n.More.Subtitle.comparative
        case .flujoDeCaja: return L10n.More.Subtitle.cashFlow
        case .groups: return L10n.More.Subtitle.groups
        case .profile: return L10n.More.Subtitle.profile
        }
    }

    /// El color propio del ícono cuando «Íconos coloridos» está encendido.
    var colorfulTint: Color {
        switch self {
        case .panel: return .electricIndigo
        case .records: return .yellow
        case .insights: return .blue
        case .trends: return .green
        case .categories: return .orange
        case .budgets: return .purple
        case .scheduledPayments: return .mint
        case .installments: return .indigo
        case .goals: return .teal
        case .comparativa: return .brown
        case .flujoDeCaja: return .cyan
        case .groups: return .hotPink
        case .profile: return .gray
        }
    }

    /// El identificador de siempre: lo usan las pruebas de interfaz y las guías de lugar.
    var cardIdentifier: String { "more_card_\(rawValue)" }
}
