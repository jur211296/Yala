//
//  GastoSinCuentaTrasVaciarTests.swift
//  YalaTests
//
//  Card YAL-5 (ticket `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted`, opción B de Jürgen: resucitar).
//  Vacío los datos en el iPhone; el iPad, sin red, sigue usándose y apunto un gasto en una cuenta y una categoría que ya
//  existían, con una etiqueta de antes. Cuando el iPad procesa la señal, el gasto se quedaba sin etiqueta (el corte se la
//  llevaba por fecha y el espejo CSV del gasto apuntaba a una etiqueta borrada) y, en cuanto bajaba el borrado del origen,
//  sin cuenta ni categoría.
//
//  Ahora el receptor re-crea con identidad nueva lo viejo que usa algo que se queda y re-apunta el gasto. Con el bug
//  dentro: la etiqueta del gasto nuevo desaparece y la cuenta que conserva es la VIEJA, la que el origen ya borró.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("YAL-5 · la decisión de resucitar")
struct GastoSinCuentaTrasVaciarLogicTests {

    private typealias Logic = RemoteWipeCutLogic
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("lo sin fecha se resucita solo si está probado que es viejo y lo usa algo que se queda; lo de sistema, nunca")
    func undated() {
        #expect(Logic.resurrectsUndated(usedByKept: true, usedByTaken: true, isSystem: false))
        #expect(!Logic.resurrectsUndated(usedByKept: true, usedByTaken: false, isSystem: false),
                "lo que solo usa lo nuevo puede ser la cuenta nueva del origen: copiarla la duplicaría")
        #expect(!Logic.resurrectsUndated(usedByKept: false, usedByTaken: true, isSystem: false))
        #expect(!Logic.resurrectsUndated(usedByKept: true, usedByTaken: true, isSystem: true),
                "las de sistema del puente de Grupos las encuentra o las crea el puente")
    }

    @Test("una etiqueta de antes de la señal que usa algo que se queda se resucita; la de después, no hace falta")
    func tags() throws {
        let cut = try #require(Logic.cut(signaledAt: t0, fleetStartedOver: true))
        #expect(Logic.resurrectsTag(createdAt: t0.addingTimeInterval(-60), usedByKept: true, cut: cut))
        #expect(!Logic.resurrectsTag(createdAt: t0.addingTimeInterval(-60), usedByKept: false, cut: cut))
        #expect(!Logic.resurrectsTag(createdAt: t0.addingTimeInterval(60), usedByKept: true, cut: cut))
    }
}

@Suite("YAL-5 · el gasto apuntado sin red tras vaciar conserva su cuenta, su categoría y su etiqueta", .serialized,
       .wipeAppGroupMirrorIsolated)
@MainActor
struct GastoSinCuentaTrasVaciarBehaviourTests {

    private func freshContext() throws -> (ModelContext, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GastoSinCuenta-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let personal = ModelConfiguration(
            "GSC-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "GSC-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "GSC-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return (context, dir)
    }

    /// El borrado resetea preferencias de `.standard` (el host de test es la app): se restauran al salir.
    private func withStandardRestored(_ body: () throws -> Void) rethrows {
        let standard = UserDefaults.standard
        let domain = Bundle.main.bundleIdentifier ?? "com.yala.app"
        let snapshot = standard.persistentDomain(forName: domain) ?? [:]
        defer { standard.setPersistentDomain(snapshot, forName: domain) }
        try body()
    }

    /// El «ahora» del test es fijo (checklist `ahora-fijo-en-pruebas`): la señal, y lo de antes y después a una hora.
    private let signaledAt = Date(timeIntervalSince1970: 1_790_000_000)
    private var before: Date { signaledAt.addingTimeInterval(-3600) }
    private var after: Date { signaledAt.addingTimeInterval(3600) }

    private func tx(_ context: ModelContext, _ amount: Double, createdAt: Date, account: Account?,
                    category: Yala.Category?, subcategory: Subcategory?, tags: [Yala.Tag] = []) -> TransactionItem {
        let tx = TransactionItem(date: createdAt, amount: amount, currencyCode: "USD", note: "gasto \(amount)",
                                 category: category, subcategory: subcategory, account: account)
        tx.setTags(from: tags)
        tx.createdAt = createdAt
        context.insert(tx)
        return tx
    }

    private func all<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) throws -> [T] {
        try context.fetch(FetchDescriptor<T>())
    }

    @Test("el gasto nuevo queda en copias nuevas de su cuenta, categoría y etiqueta; lo viejo se va")
    func newExpenseKeepsWhatItUses() throws {
        let (context, dir) = try freshContext()
        defer { discardTestStoreDirectory(dir) }
        try withStandardRestored {
            // Lo de antes del vaciado: la cuenta, la categoría, la etiqueta y un gasto viejo que los usa.
            let bank = Account(name: "Banco", currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "bank")
            context.insert(bank)
            let food = Yala.Category(name: "Comida", colorHex: "#222222", isIncome: false)
            context.insert(food)
            let lunch = Subcategory(name: "Almuerzo", category: food)
            context.insert(lunch)
            let trip = Yala.Tag(name: "Viaje", createdAt: before)
            context.insert(trip)
            let oldExpense = tx(context, -10, createdAt: before, account: bank, category: food, subcategory: lunch,
                                tags: [trip])
            // Lo de después, apuntado sin red en este dispositivo: el gasto nuevo con lo viejo, y una cuenta nueva.
            let wallet = Account(name: "Billetera", currencyCode: "USD", colorHex: "#333333", iconName: "wallet.pass",
                                 type: "cash")
            context.insert(wallet)
            let newExpense = tx(context, -25, createdAt: after, account: bank, category: food, subcategory: lunch,
                                tags: [trip])
            let walletExpense = tx(context, -5, createdAt: after, account: wallet, category: nil, subcategory: nil)
            try context.save()
            let oldIDs = (bank: bank.shortcutID, sub: lunch.shortcutID, tag: trip.id)
            let bankID = bank.persistentModelID, foodID = food.persistentModelID, tripID = trip.persistentModelID
            let walletID = wallet.persistentModelID

            try DataWipeService.wipeLocallyForRemoteWipeSignal(
                in: context, signaledAt: signaledAt, fleetStartedOver: true, defaults: makeIsolatedDefaults(),
                rescheduleReminders: { _ in })

            let transactions = try all(TransactionItem.self, context)
            #expect(!transactions.contains { $0.persistentModelID == oldExpense.persistentModelID }, "lo viejo se va")
            let kept = try #require(transactions.first { $0.persistentModelID == newExpense.persistentModelID })

            // La cuenta: una copia, con su nombre, y la vieja ya no está (el origen la borró; su borrado no deja huérfano).
            let account = try #require(kept.account, "el gasto nuevo se quedó sin cuenta")
            #expect(account.name == "Banco")
            #expect(account.persistentModelID != bankID && account.shortcutID != oldIDs.bank,
                    "el gasto sigue en la cuenta VIEJA: cuando baje el borrado del origen se quedará sin cuenta")
            #expect(!(try all(Account.self, context)).contains { $0.persistentModelID == bankID })
            #expect(try all(Account.self, context).filter { $0.name == "Banco" }.count == 1, "una sola copia")

            // La categoría y la subcategoría, igual.
            let subcategory = try #require(kept.subcategory, "el gasto nuevo se quedó sin categoría")
            #expect(subcategory.name == "Almuerzo" && subcategory.shortcutID != oldIDs.sub)
            #expect(subcategory.category?.name == "Comida" && subcategory.category?.persistentModelID != foodID)
            #expect(kept.category?.persistentModelID == subcategory.category?.persistentModelID)

            // La etiqueta: copia nueva, en la relación y en el espejo CSV; la vieja se fue.
            let tags = kept.tags ?? []
            #expect(tags.map(\.name) == ["Viaje"], "el gasto nuevo perdió su etiqueta")
            let copyID = try #require(tags.first?.id)
            #expect(copyID != oldIDs.tag)
            #expect(kept.tagIDsSet == [copyID], "el espejo CSV del gasto apunta a una etiqueta borrada")
            #expect(try #require(tags.first).createdAt > signaledAt, "la copia nace después de la señal")
            #expect(!(try all(Yala.Tag.self, context)).contains { $0.persistentModelID == tripID })

            // Control: la cuenta que solo usa lo nuevo no se copia (podría ser la nueva del origen).
            let walletRow = try #require(transactions.first { $0.persistentModelID == walletExpense.persistentModelID })
            #expect(walletRow.account?.persistentModelID == walletID)
            #expect(try all(Account.self, context).filter { $0.name == "Billetera" }.count == 1)
        }
    }

    @Test("control: sin nada nuevo que use lo viejo, no se re-crea nada")
    func nothingNew_nothingResurrected() throws {
        let (context, dir) = try freshContext()
        defer { discardTestStoreDirectory(dir) }
        try withStandardRestored {
            let bank = Account(name: "Banco", currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "bank")
            context.insert(bank)
            let trip = Yala.Tag(name: "Viaje", createdAt: before)
            context.insert(trip)
            _ = tx(context, -10, createdAt: before, account: bank, category: nil, subcategory: nil, tags: [trip])
            try context.save()

            try DataWipeService.wipeLocallyForRemoteWipeSignal(
                in: context, signaledAt: signaledAt, fleetStartedOver: true, defaults: makeIsolatedDefaults(),
                rescheduleReminders: { _ in })

            #expect(try all(Account.self, context).isEmpty)
            #expect(try all(Yala.Tag.self, context).isEmpty)
            #expect(try all(TransactionItem.self, context).isEmpty)
        }
    }
}
