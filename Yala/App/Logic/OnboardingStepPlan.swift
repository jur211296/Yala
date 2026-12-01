//
//  OnboardingStepPlan.swift
//  Yala
//
//  Los pasos del onboarding de pasos y su nombre en el embudo del alta (`MetricsUseFeature.onboardingStep`). Ese
//  onboarding se retiró el 1-dic-2026: ya no se alcanzaba desde ningún camino. Quedan los nombres, que el embudo
//  sigue reconociendo y que la conversación de la bienvenida 2.3 reusa para sus preguntas.
//

import Foundation

/// Los pasos del onboarding retirado, por su nombre en el embudo.
enum OnboardingStep: Int, CaseIterable {
    case name = 0
    case purpose = 1       // "¿Qué te gustaría hacer?" (binary)
    /// «¿Dónde está tu dinero?»: «Todo junto en una sola cuenta» o un tipo de cuenta — skip if expensesOnly.
    /// Hasta 2.2 eran dos pasos (`accounts` «¿Cómo organizas?» + este); se fusionaron (UX 2.2 · L1-9).
    case accountType = 2
    case currencyName = 3
    case balance = 4       // skip if expensesOnly
    case categories = 5
    case confirmation = 6  // Resumen + privacidad (último paso)

    /// String estable para telemetría — desacoplado del rawValue Int.
    var trackingName: String {
        switch self {
        case .name:         return "name"
        case .purpose:      return "purpose"
        case .accountType:  return "accountType"
        case .currencyName: return "currencyName"
        case .balance:      return "balance"
        case .categories:   return "categories"
        case .confirmation: return "confirmation"
        }
    }
}
