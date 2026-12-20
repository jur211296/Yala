//
//  TuYalaEstaListoLogic.swift
//  Yala
//
//  Las reglas sin efectos de «Tu Yala está listo» (card YAL-639): qué cuenta la tarjeta de lo configurado, qué manera
//  de Pro enseña la fila de ejemplo, «Hoy pagas S/ 0.00» con el formato del precio de la tienda y la línea de tiempo en
//  orden de calendario.
//

import Foundation

enum TuYalaEstaListoLogic {

    // MARK: - Lo que configuró

    /// Lo que la persona dejó listo en Primeros pasos, en el orden del mazo. Las maneras de Pro probadas en el paso 2 van
    /// justo después de «Aprendiste a registrar», que es donde las probó.
    enum Item: String, CaseIterable, Equatable, Sendable {
        case account
        case records
        case voice
        case photo
        case ai
        case budget
        case payments
        case group
        case whereMoneyGoes
        case homeScreen

        /// El paso del mazo que lo deja listo; `nil` para lo que se probó dentro del paso 2.
        var step: SetupStepID? {
            switch self {
            case .account: .firstAccount
            case .records: .firstExpense
            case .budget: .firstBudget
            case .payments: .scheduledPayment
            case .group: .groups
            case .whereMoneyGoes: .whereMoneyGoes
            case .homeScreen: .homeScreen
            case .voice, .photo, .ai: nil
            }
        }

        /// La manera de Pro que prueba; `nil` para un paso del mazo.
        var method: RecordTutorialLogic.Method? {
            switch self {
            case .voice: .voice
            case .photo: .photo
            case .ai: .ai
            default: nil
            }
        }

        /// SF Symbol de la fila.
        var icon: String {
            if let step { return step.icon }
            switch self {
            case .voice: return "mic.fill"
            case .photo: return "camera.fill"
            default: return "sparkles"
            }
        }
    }

    /// Los pasos HECHOS (un «Ahora no» no cuenta) y las maneras de Pro probadas. Vacío = no hizo nada, y la hoja vuelve a
    /// la de siempre.
    static func items(completedSteps: Set<SetupStepID>, triedMethods: [RecordTutorialLogic.Method]) -> [Item] {
        Item.allCases.filter { item in
            if let step = item.step { return completedSteps.contains(step) }
            if let method = item.method { return triedMethods.contains(method) }
            return false
        }
    }

    /// Si la hoja cuenta lo configurado («Tu Yala está listo») o vuelve a la de hoy.
    static func showsReady(_ items: [Item]) -> Bool { !items.isEmpty }

    // MARK: - La fila de lo que Pro haría

    /// La manera que la persona probó primero (voz, foto, Yala IA); si no probó ninguna, la voz.
    static func demoMethod(_ tried: [RecordTutorialLogic.Method]) -> RecordTutorialLogic.Method {
        SetupCompleteTrialOfferLogic.headlineMethod(tried) ?? .voice
    }

    /// El importe de ejemplo de cada manera, en la moneda principal de la persona.
    static func demoAmount(_ method: RecordTutorialLogic.Method) -> Double {
        switch method {
        case .photo: 86.40
        case .ai: 12
        case .voice, .manual: 25
        }
    }

    /// El icono de la categoría de la fila de ejemplo.
    static func demoCategoryIcon(_ method: RecordTutorialLogic.Method) -> String {
        switch method {
        case .photo: "cart.fill"
        case .ai: "car.fill"
        case .voice, .manual: "fork.knife"
        }
    }

    // MARK: - Hoy pagas

    /// Si se enseña «Hoy pagas S/ 0.00»: solo con prueba y con la fecha del primer cobro. Sin prueba, hoy se paga.
    static func showsTodayCard(trialDays: Int?, firstChargeDate: Date?) -> Bool {
        trialDays != nil && firstChargeDate != nil
    }

    /// Cero con el mismo formato que el precio de la tienda: «S/ 99.90» → «S/ 0.00», «29,99 €» → «0,00 €», «¥1,200» →
    /// «¥0». Se cambia solo la cifra; el símbolo, los espacios y los decimales se quedan como los da la App Store. Un
    /// separador seguido de 1 o 2 cifras es el decimal; de 3, es de miles. `nil` si el precio no trae cifras.
    static func zeroAmount(like displayPrice: String) -> String? {
        let characters = Array(displayPrice)
        guard let first = characters.firstIndex(where: \.isWholeNumberDigit),
              let last = characters.lastIndex(where: \.isWholeNumberDigit) else { return nil }
        let number = characters[first...last]
        var zero = "0"
        if let separator = number.lastIndex(where: { $0 == "." || $0 == "," }) {
            let decimals = number[(separator + 1)...]
            if (1...2).contains(decimals.count) {
                zero += String(characters[separator]) + String(repeating: "0", count: decimals.count)
            }
        }
        return String(characters[..<first]) + zero + String(characters[(last + 1)...])
    }

    /// Si «Hoy pagas» promete el aviso: solo con permiso de avisos y con la fecha del aviso por llegar (como la línea de
    /// tiempo).
    static func promisesReminder(chargeDate: Date, canRemind: Bool, now: Date, calendar: Calendar) -> Bool {
        guard canRemind else { return false }
        let reminder = SetupCompleteTrialOfferLogic.reminderDate(chargeDate: chargeDate, calendar: calendar)
        return SetupCompleteTrialOfferLogic.schedulesReminder(at: reminder, now: now)
    }

    // MARK: - Línea de tiempo

    /// Un punto de la línea de tiempo.
    enum TimelineStep: Equatable, Sendable {
        /// Hoy: empieza la prueba.
        case today
        /// El aviso, dos días antes del cobro.
        case reminder(Date)
        /// El primer cobro.
        case charge(Date)
    }

    /// En orden de calendario: hoy, el aviso (solo si de verdad se puede agendar) y el primer cobro.
    static func timeline(chargeDate: Date, canRemind: Bool, now: Date, calendar: Calendar) -> [TimelineStep] {
        var steps: [TimelineStep] = [.today]
        if promisesReminder(chargeDate: chargeDate, canRemind: canRemind, now: now, calendar: calendar),
           let reminder = SetupCompleteTrialOfferLogic.reminderDate(chargeDate: chargeDate, calendar: calendar) {
            steps.append(.reminder(reminder))
        }
        steps.append(.charge(chargeDate))
        return steps
    }
}

private extension Character {
    /// Una cifra de 0 a 9 (de cualquier escritura): `isNumber` también acepta fracciones como «½».
    var isWholeNumberDigit: Bool { wholeNumberValue != nil }
}
