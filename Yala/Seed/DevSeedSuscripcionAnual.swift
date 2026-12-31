//
//  DevSeedSuscripcionAnual.swift
//  Yala
//
//  Fixture de `-uitest-seed-suscripcion-anual` (PAGO-42 y PAGO-44): una suscripción anual de S/ 120 que se cobra hoy, con
//  nota y dos avisos. En su mes la lista enseña S/ 120; al mes equivale a S/ 10. Aditivo al perfil, solo en DEBUG.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum DevSeedSuscripcionAnual {
    /// Nombre y nota fijos (no localizados), para que el XCUITest los encuentre en cualquier idioma.
    static let nombre = "PRUEBA-Dominio web"
    static let nota = "Se renueva sola con la tarjeta de la casa"

    static func create(in context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let hoy = calendar.startOfDay(for: now)
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>(predicate: #Predicate { $0.isSystemAccount == false }))
            let pago = ScheduledPayment(
                name: nombre,
                amount: 120,
                currencyCode: "PEN",
                transactionType: TransactionType.expense.rawValue,
                account: cuentas.first { $0.currencyCode == "PEN" } ?? cuentas.first,
                subcategory: nil,
                isRecurring: true,
                recurrenceType: RecurrenceType.yearly.rawValue,
                recurrenceInterval: 1,
                nextDueDate: hoy,
                dayOfMonth: calendar.component(.day, from: hoy),
                paymentCategory: PaymentCategory.subscription.rawValue,
                notifyOnDueDate: true,
                notifyDaysBefore: 3,
                isVariableAmount: false
            )
            pago.note = nota
            pago.createdAt = hoy
            context.insert(pago)
            try context.save()
        } catch {
            print("DevSeedSuscripcionAnual: Error: \(error)")
        }
        SessionState.shared.incrementDataVersion()
    }
}
#endif
