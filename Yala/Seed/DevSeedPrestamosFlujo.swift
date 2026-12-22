//
//  DevSeedPrestamosFlujo.swift
//  Yala
//
//  Fixture de QA de los préstamos en el flujo de caja (`-uitest-seed-person-loans-flujo`, YAL-126). Sobre Diego
//  (`-uitest-seed-person-loans`) y con el plan ya creado: «Le presté» S/ 500 con abono de S/ 150 y fecha el último día de
//  este mes (faltan S/ 350), «Me prestó» S/ 200 con la misma fecha y «Le presté» S/ 120 sin fecha. Pasan por el puente de
//  Grupos, como en la app: lo prestado queda en «Grupos PEN» y sale de la cuenta.
//

#if DEBUG
import Foundation
import SwiftData

@MainActor
enum DevSeedPrestamosFlujo {

    static func create(in context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        do {
            let groups = try context.fetch(FetchDescriptor<SplitGroup>())
            guard let group = groups.first(where: { $0.isPerson && $0.name == UITestHooks.seededLoanPersonName }) else {
                return
            }
            let zone = group.cloudKitZoneID
            let members = try context.fetch(FetchDescriptor<SplitMember>(predicate: #Predicate { $0.groupZoneID == zone }))
            guard let me = members.first(where: \.isCurrentUser), let diego = members.first(where: { !$0.isCurrentUser }),
                  let month = calendar.dateInterval(of: .month, for: now),
                  let lastDay = calendar.date(byAdding: .day, value: -1, to: month.end) else { return }
            let account = try context.fetch(FetchDescriptor<Account>())
                .first { !$0.isSystemAccount && !$0.isArchived && $0.currencyCode == "PEN" }

            GroupTransactionBridge.shared.setContext(context)
            func pago(mio: Bool, _ amount: Double, hoursAgo: Double, loan: Bool, due: Date?) throws {
                let settlement = SplitSettlement(
                    groupZoneID: zone, fromMemberID: (mio ? me : diego).id.uuidString,
                    toMemberID: (mio ? diego : me).id.uuidString, amount: amount, currencyCode: "PEN",
                    date: now.addingTimeInterval(-hoursAgo * 3_600))
                settlement.recordedByMemberID = me.id.uuidString
                settlement.isConfirmed = true
                settlement.isLoan = loan
                settlement.loanDueDate = due
                context.insert(settlement)
                try context.save()
                try GroupTransactionBridge.shared.bridgeSettlement(settlement, in: group, accountForCurrentUser: account)
            }
            try pago(mio: true, 500, hoursAgo: 4, loan: true, due: lastDay)
            try pago(mio: false, 150, hoursAgo: 3, loan: false, due: nil)
            try pago(mio: false, 200, hoursAgo: 2, loan: true, due: lastDay)
            try pago(mio: true, 120, hoursAgo: 1, loan: true, due: nil)
            DevSeedCashFlow.create(in: context, currencyCode: "PEN")
        } catch {
            print("DevSeedPrestamosFlujo: Error: \(error)")
        }
    }
}
#endif
