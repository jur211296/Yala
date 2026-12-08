//
//  AvisoImporteSinCuentaTests.swift
//  YalaTests
//
//  Decisiones de Jürgen del 8-dic (puntos 1 y 4, opción A). El aviso «el importe cambió» de una liquidación ya aprobada
//  nace SIN cuenta ni categoría: un build anterior a la marca de aprobación lo leía como un borrador de liquidación listo
//  y, aprobado, creaba una segunda transacción (ticket `settlement-amount-change-notice-on-a-build-before-the-approval-mark`).
//  La fila y la hoja leen cuenta, categoría e icono por la marca (`GroupTransactionBridge.amountChangeTarget`). Y en
//  Archivados, el aviso rechazado dice qué pasó («Cambió el monto · …») en vez de parecer un pago rechazado
//  (ticket `settlement-amount-change-notice-archived-row-reads-as-a-rejected-payment`).
//
//  Harness on-disk de `SettlementAmountChangeBehaviourTests` (tres stores, sin autosave), en fichero propio: dos suites con
//  store en el mismo fichero comparten contenedor.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos 8-dic · el aviso de importe cambiado no lleva cuenta ni categoría", .serialized, .privateSessionMarksIsolated)
@MainActor
struct AvisoImporteSinCuentaTests {

    // MARK: - Infra

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AvisoImporteSinCuenta-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "AISC-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "AISC-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "AISC-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Fixture {
        let group: SplitGroup
        let me: SplitMember
        let ana: SplitMember
        let bank: Account
        let dinner: Subcategory
    }

    private func makeFixture(_ context: ModelContext) throws -> Fixture {
        let group = SplitGroup(name: "Viaje", currencyCode: "USD")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        context.insert(me)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(ana)
        let bank = Account(name: "Banco", currencyCode: "USD", colorHex: "#222222",
                           iconName: "building.columns", type: "bank")
        context.insert(bank)
        let category = makeTestCategory(context: context, name: "Comida")
        let dinner = makeTestSubcategory(context: context, name: "Cenas", category: category)
        try context.save()
        return Fixture(group: group, me: me, ana: ana, bank: bank, dinner: dinner)
    }

    private func withEnvironment(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        GroupTransactionBridge.shared.setContext(context)
        DraftService.shared.setContext(context)
        let previousPrivateSession = SessionState.shared.hasPrivateSession
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = previousPrivateSession
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            DraftService.shared.setContext(nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        SessionState.shared.hasPrivateSession = true
        try body()
    }

    /// Ana me pagó `amount`, confirmada.
    private func received(_ context: ModelContext, _ f: Fixture, _ amount: Double) throws -> SplitSettlement {
        let s = SplitSettlement(groupZoneID: f.group.cloudKitZoneID, fromMemberID: f.ana.id.uuidString,
                                toMemberID: f.me.id.uuidString, amount: amount, currencyCode: "USD", note: "Cena")
        s.isConfirmed = true
        context.insert(s)
        try context.save()
        return s
    }

    private func drafts(_ context: ModelContext, _ s: SplitSettlement) throws -> [InboxDraft] {
        let id = s.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.splitSettlementID == id }))
    }

    private func pendingNotice(_ context: ModelContext, _ s: SplitSettlement) throws -> InboxDraft {
        try #require(try drafts(context, s).first { $0.isSettlementAmountChangeNotice && $0.status == .pending },
                     "la corrección no avisó en la Bandeja")
    }

    /// La persona aprueba el pago a su banco por el camino real, y la transacción queda clasificada en «Cenas».
    @discardableResult
    private func bridgeAndApprove(_ context: ModelContext, _ s: SplitSettlement, _ f: Fixture) throws -> TransactionItem {
        try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [s.id])
        let pending = try #require(try drafts(context, s).first { $0.status == .pending })
        pending.account = f.bank
        let real = try DraftService.shared.approveDraft(pending, currencyConverter: CurrencyConverter())
        real.subcategory = f.dinner
        real.category = f.dinner.safeCategory
        try context.save()
        return real
    }

    private func remoteEdit(_ context: ModelContext, _ s: SplitSettlement, amount: Double) throws {
        s.amount = amount
        try context.save()
        try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [s.id])
    }

    private func bankRows(_ context: ModelContext, _ f: Fixture) throws -> [Double] {
        try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.account?.persistentModelID == f.bank.persistentModelID }
            .map(\.amount)
    }

    // MARK: - Punto 1

    @Test("el aviso nace sin cuenta ni categoría, y aun así se ve completo y ajusta la transacción")
    func noticeIsBornWithoutAccountOrCategory() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let s = try received(context, f, 25)
            try bridgeAndApprove(context, s, f)
            try remoteEdit(context, s, amount: 30)

            let notice = try pendingNotice(context, s)
            #expect(notice.account == nil, "con cuenta, un build anterior a la marca lo aprobaría y crearía otro cobro")
            #expect(notice.subcategory == nil)
            #expect(!notice.isReadyToApprove, "listo para aprobar es justo lo que un build anterior leería")
            #expect(notice.hasAllRequiredFields, "la fila lo pintaría como un borrador al que le falta la cuenta")
            #expect(notice.needsUserInput.isEmpty, "no le pide nada a la persona: la cuenta es la de la marca")

            // Ajustar sigue funcionando: la cuenta se resuelve por la marca, no por el aviso.
            _ = try DraftService.shared.approveDraft(notice, currencyConverter: CurrencyConverter())
            #expect(try bankRows(context, f) == [30])
        }
    }

    @Test("un aviso pendiente de antes, con cuenta y categoría, las pierde en el siguiente re-puente")
    func pendingNoticeFromBefore_losesAccountAndCategory() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let s = try received(context, f, 25)
            try bridgeAndApprove(context, s, f)
            try remoteEdit(context, s, amount: 30)
            // Como lo dejaba la versión anterior.
            let notice = try pendingNotice(context, s)
            notice.account = f.bank
            notice.subcategory = f.dinner
            try context.save()
            let id = notice.persistentModelID

            try remoteEdit(context, s, amount: 35)

            let updated = try pendingNotice(context, s)
            #expect(updated.persistentModelID == id, "es el mismo aviso puesto al día, no otro")
            #expect(updated.amount == 35)
            #expect(updated.account == nil && updated.subcategory == nil)
        }
    }

    @Test("la fila y la hoja leen la categoría por la marca: la de la transacción, o la de la marca si no tiene")
    func categoryIsReadThroughTheMark() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let s = try received(context, f, 25)
            let real = try bridgeAndApprove(context, s, f)
            try remoteEdit(context, s, amount: 30)
            let notice = try pendingNotice(context, s)

            let shown = try #require(notice.settlementAmountChangeSubcategory(in: context),
                                     "la hoja se quedaría sin categoría")
            #expect(shown.persistentModelID == f.dinner.persistentModelID)

            // La transacción sin categoría: la de la marca.
            real.subcategory = nil
            let mark = try #require(try drafts(context, s).first { $0.status == .approved })
            mark.subcategory = f.dinner
            try context.save()
            #expect(notice.settlementAmountChangeSubcategory(in: context)?.persistentModelID
                    == f.dinner.persistentModelID)
            // Un borrador que no es el aviso no resuelve nada por la marca.
            #expect(mark.settlementAmountChangeSubcategory(in: context) == nil)
        }
    }

    @Test("la hoja del aviso pinta la categoría resuelta por la marca, no la del aviso (cableado)")
    func sheetReadsTheCategoryThroughTheMark() throws {
        let source = try String(contentsOfFile: sourcePath("Yala/App/Views/Inbox/GroupSettlementAmountChangeSheet.swift"),
                                encoding: .utf8)
        #expect(source.contains("settlementAmountChangeSubcategory(in: modelContext)"))
        #expect(!source.contains("draft.subcategory"), "el aviso ya no lleva categoría: la hoja saldría sin ella")
        let row = try String(contentsOfFile: sourcePath("Yala/App/Views/Inbox/InboxDraftRowView.swift"), encoding: .utf8)
        #expect(row.contains("settlementAmountChangeSubcategory(in: modelContext)"))
    }

    // MARK: - Punto 4

    @Test("en Archivados el aviso dejado como estaba dice qué pasó, con la cuenta y lo que tiene; pendiente, sin título")
    func archivedNoticeSaysWhatHappened() {
        let title = L10n.Inbox.GroupSettlementAmountChange.title
        let detail = L10n.Inbox.GroupSettlementAmountChange.rowDetail("Banco", "$25.00")
        #expect(InboxDraftRowView.amountChangeDetail(status: .pending, accountName: "Banco", inAccount: "$25.00")
                == detail)
        #expect(InboxDraftRowView.amountChangeDetail(status: .rejected, accountName: "Banco", inAccount: "$25.00")
                == "\(title) · \(detail)")
        #expect(InboxDraftRowView.amountChangeDetail(status: .rejected, accountName: nil, inAccount: nil) == title,
                "sin transacción que leer, al menos dice que fue un cambio de importe")
    }

    @Test("un aviso rechazado sin nada en caché sigue saliendo completo en Archivados")
    func rejectedNoticeWithoutCache_isComplete() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let s = try received(context, f, 25)
            try bridgeAndApprove(context, s, f)
            try remoteEdit(context, s, amount: 30)
            try DraftService.shared.rejectDraft(try pendingNotice(context, s))

            let rejected = try #require(try drafts(context, s).first {
                $0.isSettlementAmountChangeNotice && $0.status == .rejected })
            #expect(rejected.cachedAccountName == nil, "sin cuenta no hay nada que guardar en caché")
            #expect(rejected.isShownInArchive)
            #expect(rejected.hasAllRequiredFields, "saldría como un borrador incompleto, sin decir qué fue")
        }
    }

    // MARK: - Ruta de fuentes

    private func sourcePath(_ relative: String) -> String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(relative).path
    }
}
