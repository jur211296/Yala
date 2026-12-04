//
//  AvisoBancoPushUITestSeed.swift
//  Yala
//
//  Solo XCUITest (`-uitest-bank-mail-draft`): un borrador del correo del banco como el del caso real (BCP, ****9523), con
//  la cuenta que propuso la IA de la lectura, creado por el camino de verdad (`BankEmailDraftService.materialize`). Con
//  él, el toque fingido de la notificación (`-uitest-inbox-notification-tap cold -uitest-notification-tap-link
//  inbox/mail/<id>`) abre ESE borrador, la fila enseña «Sugerido por Yala IA» y la hoja ofrece guardar los 4 dígitos.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum AvisoBancoPushUITestSeed {
    static let argument = "-uitest-bank-mail-draft"
    /// El id del borrador del servidor que siembra (y que el enlace del toque nombra).
    static let mailDraftID = "dddddddd-dddd-4ddd-8ddd-dddddddddddd"

    static var isRequested: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argument)
    }

    static func create(in context: ModelContext) {
        context.insert(Account(
            name: "BCP Crédito", currencyCode: "PEN", colorHex: "#E11D48", iconName: "creditcard",
            type: AccountType.creditCard.rawValue))
        context.insert(Account(
            name: "BCP Débito", currencyCode: "PEN", colorHex: "#2563EB", iconName: "creditcard",
            type: AccountType.checking.rawValue))
        do {
            try context.save()
        } catch {
            print("AvisoBancoPushUITestSeed: Error: \(error)")
            return
        }
        let json: [String: Any] = [
            "id": mailDraftID, "received_at_ms": Date.now.timeIntervalSince1970 * 1000, "kind": "expense", "amount": 25.9,
            "currency": "PEN", "merchant": "TAMBO SAN ISIDRO", "bank": "BCP", "account_last4": "9523",
            "suggested_account": "BCP Crédito", "suggested_account_confidence": 0.9,
        ]
        do {
            let dto = try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
            _ = BankEmailDraftService.materialize([dto], context: context)
        } catch {
            print("AvisoBancoPushUITestSeed: Error: \(error)")
        }
    }
}
#endif
