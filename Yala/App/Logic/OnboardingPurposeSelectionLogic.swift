//
//  OnboardingPurposeSelectionLogic.swift
//  Yala
//
//  El modo de uso del alta. Hasta el 1-dic-2026 vivía aquí también la selección del paso «Propósito» del onboarding
//  de pasos, que se retiró con él.
//

import Foundation

/// Modo de uso elegido al darse de alta: solo gastos, todo junto en una cuenta o cada cuenta por separado. Lo usan
/// la conversación de la bienvenida 2.3 y la elección de cuenta (`OnboardingAccountChoiceLogic`).
///
/// No se persiste: vive en el estado de quien pregunta. Por eso retirar `.groupsOnly` (2026-09-10) no necesitó
/// migración de preferencias.
nonisolated enum OnboardingUsageMode: String {
    case expensesOnly, dayToDay, fullControl
}
