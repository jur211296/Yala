//
//  DevSeedGastoCompartidoRepartido.swift
//  Yala
//
//  `-uitest-seed gasto-compartido-repartido`: el estado de la Bandeja de Jürgen el 19-dic-2026 (card YAL-619), con datos
//  ficticios. Un gasto del grupo «Jurpi QA» que pagó Pia («SIP», S/ 510, tu parte entera), que ya repartiste con
//  «Partir» como recarga a la tarjeta «Sip QA»: tu pata de «Grupos» es la recarga, sin categoría. Después baja, como por
//  la sincronización, el «Falta: Categoría» de S/ -510 que otro dispositivo de la cuenta rehízo antes de tener la receta.
//  Con el arreglo, la Bandeja lo quita al abrirse.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedGastoCompartidoRepartido {

    enum UITest {
        static let profile = "gasto-compartido-repartido"
        static let groupName = "Jurpi QA"
        static let expense = "SIP"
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
        let sip = Account(name: "Sip QA", currencyCode: "PEN", colorHex: "#2F80ED", iconName: "tram", type: "card")
        context.insert(sip)

        let expense = SplitExpense(groupZoneID: zone, amount: 510, currencyCode: "PEN",
                                   expenseDescription: UITest.expense, paidByMemberID: pia.id.uuidString,
                                   splitType: "percentage", subcategoryName: nil)
        expense.date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: me.id.uuidString, amount: 510,
                                  isPaid: false, groupZoneID: zone))
        context.insert(SplitShare(expenseID: expense.id, memberID: pia.id.uuidString, amount: 0,
                                  isPaid: true, groupZoneID: zone))
        do { try context.save() } catch {
            print("DevSeedGastoCompartidoRepartido: save error: \(error)")
            return
        }

        let bridge = GroupTransactionBridge.shared
        guard bridge.isReady else { return }
        do {
            _ = try bridge.bridgeRemoteExpenses(ids: [expense.id])
            let expenseID = expense.id.uuidString
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == expenseID }))
            guard let pointer = drafts.first,
                  let leg = try context.fetch(FetchDescriptor<TransactionItem>(
                      predicate: #Predicate { $0.splitExpenseID == expenseID })).first(where: { $0.account?.isSystemAccount == true })
            else { return }
            let groupsAccount = pointer.account
            // «Partir» ayer: toda tu parte como recarga a la tarjeta.
            leg.splitLinesRaw = GroupSplitLinesRecipe.encode([.transfer(amount: 510, destinationAccountID: sip.shortcutID)])
            for draft in drafts { context.delete(draft) }
            try context.save()
            _ = try bridge.bridgeRemoteExpenses(ids: [expense.id])
            // Hoy baja el «Falta: Categoría» que otro dispositivo rehízo antes de tener la receta.
            let phantom = InboxDraft(
                note: UITest.expense, amount: -510, date: expense.date, account: groupsAccount, subcategory: nil,
                sourceType: .groupExpense, confidenceAmount: 1.0, confidenceDate: 1.0, confidenceMerchant: 1.0,
                confidenceSubcategory: nil, needsUserInput: [DraftInputRequirement.subcategory],
                splitExpenseID: expenseID, splitGroupZoneID: zone)
            context.insert(phantom)
            phantom.syncID = UUID()
            try context.save()
        } catch {
            print("DevSeedGastoCompartidoRepartido: bridge error: \(error)")
        }
    }
}
#endif
