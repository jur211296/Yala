//
//  ScheduledPaymentReminderText.swift
//  Yala
//
//  Cuándo avisa un pago planificado, en una línea: «El mismo día · 3 días antes» (PAGO-44). Los textos son los del aviso de
//  una tarjeta. En la web es la fila «Aviso» de `PagoDetalle.tsx`.
//

import Foundation

enum ScheduledPaymentReminderText {

    /// `nil` si el pago no avisa.
    static func text(onDueDate: Bool, daysBefore: Int) -> String? {
        var parts: [String] = []
        if onDueDate { parts.append(L10n.Account.CreditCard.reminderSameDay) }
        if daysBefore == 1 {
            parts.append(L10n.Account.CreditCard.reminderOneDayBefore)
        } else if daysBefore > 1 {
            parts.append(L10n.Account.CreditCard.reminderDaysBefore(daysBefore))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
