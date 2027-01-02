//
//  PrestamosCanalTests.swift
//  YalaTests / Paridad2PrestamosPersonas
//
//  YAL-857 (prestamos_2_4, manifest de Grupos v6): la marca de préstamo y su fecha viajan por el canal de Grupos. Se fija:
//   · contra un Worker v5 no viajan ni se hashean, y el recordatorio no viaja nunca;
//   · con la key manda el servidor, también al quitar la fecha; sin ella, la marca de este teléfono se queda;
//   · un préstamo apuntado en Yala web llega como préstamo;
//   · al subir de versión, los préstamos de antes vuelven a subir con su marca, una sola vez.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Préstamos con personas · la marca y la fecha viajan por el canal de Grupos (YAL-857)", .serialized)
@MainActor
struct PrestamosCanalTests {

    private let zone = "SplitGroup-Diego"
    private let hlc = "2026-12-30T12:00:00.000Z-0000-00000000000000ab"
    private let yo = "MEMBER-ANA"
    private let diego = "MEMBER-DIEGO"
    private let para = "2027-02-01T17:00:00.000Z"

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PrestamosCanal-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "P857-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "P857-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "P857-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func withIsolatedCapability(_ body: () throws -> Void) throws {
        let previous = GroupsSyncCapability.defaults
        GroupsSyncCapability.defaults = try #require(testDefaults(suiteName: "test.p857.groups.\(UUID().uuidString)"))
        defer { GroupsSyncCapability.defaults = previous }
        try body()
    }

    private func pago(prestamo: WireValue?, para: WireValue?) -> [String: WireValue] {
        var f: [String: WireValue] = [
            "from_member_key": .string(yo), "to_member_key": .string(diego), "amount": .string("500.0000"),
            "currency_code": .string("PEN"), "date": .string("2026-12-28T17:00:00.000Z"), "is_confirmed": .bool(true),
        ]
        if let prestamo { f["is_loan"] = prestamo }
        if let para { f["loan_due_date"] = para }
        return f
    }

    private func bajar(_ id: UUID, seq: Int64, _ fields: [String: WireValue], _ client: GroupsSyncClient,
                       _ context: ModelContext) throws -> SplitSettlement {
        let delta = GroupPulledDelta(entityType: "split_settlements", groupID: zone, rawSyncID: id.uuidString, syncID: id,
                                     op: .upsert, fields: fields, fieldHlcs: [:], hlc: hlc, serverSeq: seq, schemaVersion: 1)
        let page = GroupPulledPage(deltas: [delta], cursors: [zone: seq], memberships: [zone])
        #expect(client.applyPulledPage(page, cursor: try client.loadOrCreateCursor(context), context: context))
        return try #require(try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == id })).first)
    }

    @Test("son columnas de la v6: contra un Worker v5 no viajan, y el recordatorio no viaja nunca")
    func columnasDeLaV6() {
        let emision = GroupEntityEmissionMap.splitSettlement
        #expect(GroupsSyncCapability.clientManifestVersion >= 6)
        #expect(GroupsSyncCapability.keptColumns(of: emision, level: 5).isDisjoint(with: ["is_loan", "loan_due_date"]))
        #expect(GroupsSyncCapability.keptColumns(of: emision, level: 6).isSuperset(of: ["is_loan", "loan_due_date"]))
        #expect(emision.columnKeyPaths[\SplitSettlement.isLoan] == ["is_loan"])
        #expect(emision.columnKeyPaths[\SplitSettlement.loanDueDate] == ["loan_due_date"])
        #expect(emision.columnKeyPaths[\SplitSettlement.loanRemindMe] == nil)
    }

    @Test("un préstamo apuntado en la web llega como préstamo, con su fecha y sin encender el recordatorio")
    func llegaDeLaWeb() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let s = try bajar(UUID(), seq: 1, pago(prestamo: .bool(true), para: .string(para)), GroupsSyncClient(), context)
        #expect(s.isLoan)
        #expect(s.loanDueDate == WireValueDecoder.date(.string(para)))
        #expect(!s.loanRemindMe)
        let prestamos = PrestamosLogic.prestamos(PrestamosFichaDatos.pagos(
            settlements: [s], myMemberID: yo, personMemberIDs: [diego]))
        #expect(prestamos.map(\.sentido) == [.lePreste])
        #expect(prestamos.map(\.pendienteCentimos) == [50_000])
    }

    @Test("mover o quitar la fecha en la web la cambia aquí; sin las keys, lo de este teléfono se queda")
    func conLaKeyMandaElServidor() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let client = GroupsSyncClient()
        let id = UUID()
        let s = try bajar(id, seq: 1, pago(prestamo: .bool(true), para: .string(para)), client, context)
        s.loanRemindMe = true
        try context.save()

        #expect(try bajar(id, seq: 2, pago(prestamo: nil, para: nil), client, context).isLoan)
        #expect(s.loanDueDate == WireValueDecoder.date(.string(para)))

        #expect(try bajar(id, seq: 3, pago(prestamo: .bool(true), para: .null), client, context).loanDueDate == nil)
        #expect(s.isLoan)
        #expect(s.loanRemindMe, "el recordatorio es de este teléfono: el servidor no lo toca")

        // Un servidor que aún lo tiene como pago normal no le quita la marca.
        #expect(try bajar(id, seq: 4, pago(prestamo: .bool(false), para: .null), client, context).isLoan)
    }

    @Test("mover la fecha en la web no vuelve a pasar por el puente: el registro de la cuenta elegida se queda")
    func laFechaNoRehaceElRegistro() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let previo = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = try #require(testDefaults(suiteName: "test.p857.puente.\(UUID().uuidString)"))
        defer { GroupsPendingBridgeIntent.defaults = previo }
        let client = GroupsSyncClient()
        let id = UUID()
        _ = try bajar(id, seq: 1, pago(prestamo: .bool(false), para: .null), client, context)
        // El registro que la persona dejó en su cuenta al apuntar el préstamo.
        let cuenta = Account(name: "BCP", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        context.insert(cuenta)
        let registro = TransactionItem(date: .now, amount: -500, currencyCode: "PEN", account: cuenta)
        registro.splitSettlementID = id.uuidString
        context.insert(registro)
        try context.save()
        GroupsPendingBridgeIntent.clearAll()
        _ = try bajar(id, seq: 2, pago(prestamo: .bool(true), para: .string(para)), client, context)
        _ = try bajar(id, seq: 3, pago(prestamo: .bool(true), para: .null), client, context)
        #expect(!GroupsPendingBridgeIntent.pending.settlementIDs.contains(id))
        // Control: un importe distinto sí pide el puente.
        var otro = pago(prestamo: .bool(true), para: .null)
        otro["amount"] = .string("400.0000")
        _ = try bajar(id, seq: 4, otro, client, context)
        #expect(GroupsPendingBridgeIntent.pending.settlementIDs.contains(id))
    }

    @Test("apuntar un préstamo sube su marca y su fecha")
    func subeLaMarca() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try withIsolatedCapability {
            GroupsSyncCapability.recordBackendManifestVersion(6)
            try grupo(context)
            let client = GroupsSyncClient(currentUserIDProvider: { "ana" })
            client.drainOnce(context: context)
            let s = try prestamo(context)
            client.drainOnce(context: context)
            let fila = try #require(try filas(context, de: s.id).last)
            #expect(fila.fieldsJSON.contains("is_loan"))
            #expect(fila.fieldsJSON.contains("2027-02-01"))
            #expect(!fila.fieldsJSON.contains("remind"))
        }
    }

    @Test("al pasar a la v6, los préstamos de antes vuelven a subir con su marca, y una subida posterior no los repite")
    func losDeAntesVuelvenASubir() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try withIsolatedCapability {
            GroupsSyncCapability.recordBackendManifestVersion(5)
            GroupsSyncCapability.clearUpgrade(level: 5)
            try grupo(context)
            let client = GroupsSyncClient(currentUserIDProvider: { "ana" })
            let s = try prestamo(context)
            client.drainOnce(context: context)
            #expect(try filas(context, de: s.id).allSatisfy { !$0.fieldsJSON.contains("is_loan") })
            // Lo apuntó un build que no conocía las columnas: nadie dejó nota de que faltaran.
            GroupsSyncCapability.clearSuppressed(Array(GroupsSyncCapability.suppressedRows.values))

            // La app se actualiza con el Worker ya en la v6: habla la v6 antes de recibir ningún anuncio.
            GroupsSyncCapability.defaults.set(6, forKey: GroupsSyncCapability.backendManifestVersionKey)
            #expect(!GroupsSyncCapability.upgradeDue)

            // Si los préstamos no se dejan leer, no se da por hecho.
            client._testThrowOnSplitFetch = true
            #expect(throws: (any Error).self) { try client.applyCapabilityUpgradeIfPending(context: context) }
            #expect(!GroupsSyncCapability.oldLoansNoted)
            client._testThrowOnSplitFetch = false

            #expect(try client.applyCapabilityUpgradeIfPending(context: context))
            #expect(!GroupsSyncCapability.upgradeDue, "el anuncio de la primera página no pide otra subida")
            GroupsSyncCapability.recordBackendManifestVersion(6)
            #expect(!GroupsSyncCapability.upgradeDue)
            let subidas = try filas(context, de: s.id).filter { $0.fieldsJSON.contains("is_loan") }
            #expect(subidas.count == 1)
            #expect(subidas.first?.fieldsJSON.contains("2027-02-01") == true)
            #expect(subidas.first?.ownerUserID == "ana")

            GroupsSyncCapability.defaults.set(6, forKey: GroupsSyncCapability.upgradePendingLevelKey)
            #expect(try client.applyCapabilityUpgradeIfPending(context: context))
            #expect(try filas(context, de: s.id).filter { $0.fieldsJSON.contains("is_loan") }.count == 1)
        }
    }

    // MARK: - Montaje

    private func grupo(_ context: ModelContext) throws {
        let group = SplitGroup(name: "Diego")
        group.cloudKitZoneID = zone
        group.isBackendGroup = true
        group.isPerson = true
        context.insert(group)
        try context.save()
    }

    private func prestamo(_ context: ModelContext) throws -> SplitSettlement {
        let s = SplitSettlement(groupZoneID: zone, fromMemberID: yo, toMemberID: diego, amount: 500, currencyCode: "PEN")
        s.isConfirmed = true
        s.isLoan = true
        s.loanDueDate = WireValueDecoder.date(.string(para))
        s.loanRemindMe = true
        context.insert(s)
        try context.save()
        return s
    }

    private func filas(_ context: ModelContext, de id: UUID) throws -> [GroupSyncOutbox] {
        try context.fetch(FetchDescriptor<GroupSyncOutbox>(predicate: #Predicate { $0.syncID == id }))
    }
}
