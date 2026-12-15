//
//  DevSeedGastoCompartidoDoble.swift
//  Yala
//
//  `-uitest-seed gasto-compartido-doble`: el estado de la Bandeja de Jürgen el 14-dic-2026 (card YAL-442), con datos
//  ficticios. Un gasto del grupo «Jurpi QA» que pagó Pia («sip», S/ 510, tu parte entera), puenteado por la pasada
//  REMOTA del puente: deja tu pata en «Grupos» y el borrador «Falta: Categoría». Después llega, como por la
//  sincronización, el borrador que el OTRO dispositivo de la cuenta creó para el mismo gasto antes de ver el tuyo: misma
//  forma, otra identidad, 45 s más nuevo. Quedan dos filas idénticas en Pendientes.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedGastoCompartidoDoble {

    enum UITest {
        static let profile = "gasto-compartido-doble"
        static let groupName = "Jurpi QA"
        static let expense = "sip"
    }

    @MainActor
    static func create(in context: ModelContext) {
        let group = SplitGroup(name: UITest.groupName, iconName: "heart", currencyCode: "PEN", isOwner: true)
        group.isBackendGroup = true
        context.insert(group)
        let zone = group.cloudKitZoneID
        let me = SplitMember(groupZoneID: zone, displayName: "Tú", cloudKitUserRecordID: "uitest-current-user",
                             role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true)
        let pia = SplitMember(groupZoneID: zone, displayName: "Pia", cloudKitUserRecordID: "uitest-member-pia",
                              status: .active)
        context.insert(me)
        context.insert(pia)

        let expense = SplitExpense(groupZoneID: zone, amount: 510, currencyCode: "PEN",
                                   expenseDescription: UITest.expense, paidByMemberID: pia.id.uuidString,
                                   splitType: "exact", subcategoryName: nil)
        expense.date = Calendar.current.date(byAdding: .day, value: -2, to: .now) ?? .now
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: me.id.uuidString, amount: 510,
                                  isPaid: false, groupZoneID: zone))
        context.insert(SplitShare(expenseID: expense.id, memberID: pia.id.uuidString, amount: 0,
                                  isPaid: true, groupZoneID: zone))
        do { try context.save() } catch {
            print("DevSeedGastoCompartidoDoble: save error: \(error)")
            return
        }

        let bridge = GroupTransactionBridge.shared
        guard bridge.isReady else { return }
        do {
            _ = try bridge.bridgeRemoteExpenses(ids: [expense.id])
            let expenseID = expense.id.uuidString
            guard let mine = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == expenseID })).first else { return }
            // El del otro dispositivo: la misma pasada del puente, hecha allí 45 s después y bajada por la sincronización.
            let other = InboxDraft(
                note: mine.note, amount: mine.amount, date: mine.date, account: mine.account, subcategory: nil,
                sourceType: .groupExpense, confidenceAmount: 1.0, confidenceDate: 1.0, confidenceMerchant: 1.0,
                confidenceSubcategory: nil, needsUserInput: mine.needsUserInput,
                splitExpenseID: mine.splitExpenseID, splitGroupZoneID: mine.splitGroupZoneID)
            context.insert(other)
            other.createdAt = mine.createdAt.addingTimeInterval(45)
            other.updatedAt = other.createdAt
            other.syncID = UUID()
            try context.save()
        } catch {
            print("DevSeedGastoCompartidoDoble: bridge error: \(error)")
        }
    }
}
#endif
