//
//  InstalacionNuevaSinCambiosFalsosTests.swift
//  YalaTests / PrimerUsoSinTropiezos
//
//  Lote L07 · card «Instalación nueva por «Dividir gastos con amigos»: un minuto de espera y el aviso de que se perderán
//  82 cambios que la persona no hizo» (2-dic-2026). Medido en el iPhone 14 con la consola de una instalación nueva sobre
//  un iCloud con datos: el contador del cierre privado daba 679 «pendientes», todos del mantenimiento que la app hace sola
//  tras importar (copias `tagIDs` reconstruidas, `Tag.id` reparados, avisos de serie deduplicados, el borrador de un pago
//  programado y su anotación en la cuenta y la subcategoría). La vuelta al neutro esperaba al export de todo eso y, si no
//  llegaba en 45 s, avisaba de que «se perderán». Aquí se reproduce esa anatomía con historial REAL y se fija que no cuenta,
//  y que lo que sí es de la persona sigue contando.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Instalación nueva: el mantenimiento de la app no son cambios de la persona", .serialized)
@MainActor
struct InstalacionNuevaSinCambiosFalsosTests {

    // MARK: - Andamio (el de `CerrarSesionCuentaVaciaTests`: tres stores on-disk, el historial es por container)

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PrimerUso-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "PU-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "PU-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "PU-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func count(_ context: ModelContext, since anchor: Date?) -> Int? {
        PersonalExportPendingCounter.pendingChangeCount(context: context, confirmedExportStart: anchor)
    }

    private struct Imported {
        let account: Account
        let subcategory: Subcategory
        let tag: Yala.Tag
        let otherTag: Yala.Tag
        let transaction: TransactionItem
        let payment: ScheduledPayment
        let importedNotification: NotificationItem
    }

    /// Lo que baja de iCloud, firmado por el espejo (su autor no cuenta como escritura local).
    private func importFromICloud(_ context: ModelContext) throws -> Imported {
        context.author = PrivateSignOutExportGateLogic.mirrorAuthorPrefix + ".import"
        defer { context.author = nil }
        let account = makeTestAccount(context: context, name: "Banco", currencyCode: "PEN")
        let category = makeTestCategory(context: context, name: "Comida")
        let subcategory = makeTestSubcategory(context: context, name: "Restaurantes", category: category)
        let tag = Yala.Tag(name: "viaje")
        let otherTag = Yala.Tag(name: "trabajo")
        context.insert(tag)
        context.insert(otherTag)
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: -40, currencyCode: "PEN")
        tx.account = account
        tx.subcategory = subcategory
        tx.tags = [tag]
        context.insert(tx)
        let payment = ScheduledPayment(
            name: "Alquiler", amount: 800, currencyCode: "PEN", transactionType: "expense",
            isRecurring: true, recurrenceType: "monthly", recurrenceInterval: 1,
            nextDueDate: Date(timeIntervalSince1970: 1_700_000_000), paymentCategory: "recurring", isActive: true)
        payment.account = account
        context.insert(payment)
        let notification = try #require(NotificationItem.createDefaults().first)
        context.insert(notification)
        try context.save()
        return Imported(account: account, subcategory: subcategory, tag: tag, otherTag: otherTag, transaction: tx,
                        payment: payment, importedNotification: notification)
    }

    /// El mantenimiento medido en el iPhone tras importar, sin autor, como lo escribe la app.
    private func appMaintenanceAfterImport(_ context: ModelContext, _ imported: Imported) throws {
        // `migrateShortcutIDsAndRebuildCSVMirrors`: id repetido reparado y la copia CSV reconstruida.
        imported.tag.id = UUID()
        imported.transaction.tagIDs = CSVMirrorCodec.encode((imported.transaction.tags ?? []).map(\.id))
        try context.save()
        // `seedDefaultNotifications` + `deduplicateNotifications`: el de serie se siembra y se borra por duplicado.
        let seeded = try #require(NotificationItem.createDefaults().first)
        context.insert(seeded)
        try context.save()
        context.author = PrivateSignOutExportGateLogic.appMaintenanceAuthor
        context.delete(seeded)
        try context.save()
        context.author = nil
        // `ScheduledPaymentDraftService`: el borrador del pago vencido, con su cuenta y subcategoría.
        let draft = InboxDraft(note: "Alquiler", amount: -800, date: .now, account: imported.account,
                               subcategory: imported.subcategory, needsUserInput: [])
        draft.sourceScheduledPaymentID = imported.payment.id.uuidString
        context.insert(draft)
        try context.save()
    }

    // MARK: - El caso medido

    @Test("tras importar, el mantenimiento de la app no deja nada por subir")
    func maintenanceAfterImport_countsNothing() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let imported = try importFromICloud(context)
        try appMaintenanceAfterImport(context, imported)

        #expect(count(context, since: .distantPast) == 0, "contó \(String(describing: count(context, since: .distantPast)))")
        // Sin ancla (aún no terminó ningún export): cero honesto, así que la vuelta al neutro no espera.
        #expect(count(context, since: nil) == 0, "contó \(String(describing: count(context, since: nil)))")
    }

    // MARK: - Lo de la persona sigue contando

    @Test("cambiar las etiquetas de un registro cuenta, aunque la copia CSV vaya con ella")
    func personChangingTags_counts() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let imported = try importFromICloud(context)
        imported.transaction.tags = [imported.tag, imported.otherTag]
        imported.transaction.tagIDs = CSVMirrorCodec.encode((imported.transaction.tags ?? []).map(\.id))
        try context.save()

        #expect((count(context, since: .distantPast) ?? 0) >= 1)
    }

    @Test("borrar un aviso que bajó de iCloud cuenta")
    func personDeletingAnImportedNotification_counts() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let imported = try importFromICloud(context)
        context.delete(imported.importedNotification)
        try context.save()

        #expect(count(context, since: .distantPast) == 1)
    }

    @Test("el mismo borrado sin la firma de la deduplicación cuenta: es de la persona")
    func unsignedDeleteOfASeed_counts() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        _ = try importFromICloud(context)
        let seeded = try #require(NotificationItem.createDefaults().first)
        context.insert(seeded)
        try context.save()
        context.delete(seeded)
        try context.save()

        #expect(count(context, since: .distantPast) == 1)
    }

    @Test("las deduplicaciones de la app firman su guardado")
    func dedups_signTheirSave() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        // Solo firman sin cambios de la persona pendientes: si no, el guardado se los llevaría firmados (review L07).
        let firmas = [
            "Yala/Services/NotificationService.swift":
                "if !hadChangesBeforeDedup { context.author = PrivateSignOutExportGateLogic.appMaintenanceAuthor }",
            "Yala/App/Services/CategoryDeduplicationService.swift":
                "if !context.hasChanges { context.author = PrivateSignOutExportGateLogic.appMaintenanceAuthor }",
        ]
        for (path, firma) in firmas {
            let code = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            #expect(code.contains(firma), "\(path)")
        }
        #expect(!PrivateSignOutExportGateLogic.isPendingLocalWrite(
            timestamp: .now, author: PrivateSignOutExportGateLogic.appMaintenanceAuthor, confirmedExportStart: nil))
    }

    @Test("el borrador del pago programado que la persona tocó cuenta")
    func personEditingTheScheduledDraft_counts() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let imported = try importFromICloud(context)
        try appMaintenanceAfterImport(context, imported)
        let draft = try #require(try context.fetch(FetchDescriptor<InboxDraft>()).first)
        draft.amount = -750
        try context.save()

        #expect((count(context, since: .distantPast) ?? 0) >= 1)
    }

    @Test("un movimiento nuevo cuenta, con su anotación en la cuenta o sin ella")
    func personAddingARecord_counts() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let imported = try importFromICloud(context)
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_100_000), amount: -12, currencyCode: "PEN")
        tx.account = imported.account
        context.insert(tx)
        try context.save()

        #expect(count(context, since: .distantPast) == 1)
    }

    // MARK: - Las piezas

    @Test("el lado «muchos» de un uno-a-muchos anota; un muchos-a-muchos no")
    func inverseSides_fromTheSchema() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let sides = PersonalExportPendingCounter.oneToManyInverseSides(context: context)
        #expect(sides["Account"]?.contains("inboxDrafts") == true)
        #expect(sides["Subcategory"]?.contains("inboxDrafts") == true)
        #expect(sides["TransactionItem"]?.contains("tags") != true)
        #expect(sides["Tag"]?.contains("transactions") != true)
    }

    @Test("el nombre de un keypath de historial")
    func attributeName_isTheLastComponent() {
        #expect(PersonalExportPendingCounter.attributeName(\Account.inboxDrafts) == "inboxDrafts")
        #expect(PersonalExportPendingCounter.attributeName(\TransactionItem.tagIDs) == "tagIDs")
    }
}
