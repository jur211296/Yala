//
//  AvisoCambioRemotoTests.swift
//  YalaTests
//
//  Tirones de 2.3.1 · encargo 1 (5-dic-2026). Dos fuentes marcaban «cambio remoto pendiente» sin que cambiara nada que la
//  app enseñe, y la siguiente pantalla que aparecía subía `dataVersion` y recalculaba:
//   1. `NSPersistentStoreRemoteChange` del almacén de contabilidad de la nube (`YalaSyncMeta*`), que se guarda en cada
//      ciclo de 60 s. Ahora no cuenta; el personal y el de Grupos, sí (el personal es la única señal de lo que baja de
//      otro iPhone por iCloud).
//   2. El pull de Grupos, que marcaba con cada página aplicada, también si solo bajaba el eco de lo propio. Ahora marca
//      solo si la página cambió algo (`lastAppliedPageChangedData`).
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · el aviso de cambio remoto solo cuenta lo que la app enseña")
struct AvisoCambioRemotoTests {

    private static func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/X/Library/Application Support/\(name)")
    }

    @Test("La contabilidad de la nube no cuenta; el resto sí",
          arguments: [
            ("YalaSyncMeta.store", false),
            ("YalaSyncMeta-Dev.store", false),
            ("YalaSyncMeta-UITest.store", false),
            ("YalaModel.store", true),
            ("YalaModel-Dev.store", true),
            ("YalaModel-UITest.store", true),
            ("YalaGroups.store", true),
            ("YalaGroups-Dev.store", true),
          ])
    func porAlmacen(fichero: String, cuenta: Bool) {
        #expect(AvisoCambioRemoto.cuentaParaLaApp(storeURL: Self.url(fichero)) == cuenta)
    }

    @Test("Sin URL, o en memoria, cuenta: callarlo podría esconder un cambio de verdad")
    func sinURL_cuenta() {
        #expect(AvisoCambioRemoto.cuentaParaLaApp(storeURL: nil))
        #expect(AvisoCambioRemoto.cuentaParaLaApp(storeURL: URL(fileURLWithPath: "/dev/null")))
    }

    @Test("Leído del aviso tal como llega (`userInfo[NSPersistentStoreURLKey]`)")
    func delAviso() {
        let meta = Notification(name: .NSPersistentStoreRemoteChange, object: nil,
                                userInfo: [NSPersistentStoreURLKey: Self.url("YalaSyncMeta.store")])
        let personal = Notification(name: .NSPersistentStoreRemoteChange, object: nil,
                                    userInfo: [NSPersistentStoreURLKey: Self.url("YalaModel.store")])
        let vacio = Notification(name: .NSPersistentStoreRemoteChange, object: nil, userInfo: nil)
        #expect(!AvisoCambioRemoto.cuentaParaLaApp(meta))
        #expect(AvisoCambioRemoto.cuentaParaLaApp(personal))
        #expect(AvisoCambioRemoto.cuentaParaLaApp(vacio))
        #expect(NSPersistentStoreURLKey == "storeURL", "la clave que nombra el encargo")
    }

    @Test("El prefijo es el de los nombres que arma SwiftDataConfiguration, y no toca a los otros dos almacenes")
    func paridadConLosNombresReales() {
        let prefijo = AvisoCambioRemoto.prefijoContabilidadDeLaNube
        #expect(SwiftDataConfiguration.syncMetaDatabaseName.hasPrefix(prefijo))
        #expect(!SwiftDataConfiguration.databaseName.hasPrefix(prefijo))
        #expect(!SwiftDataConfiguration.databaseName.replacing("YalaModel", with: "YalaGroups").hasPrefix(prefijo))
    }
}

// MARK: - Grupos: el eco no marca pendiente

@Suite("Tirones 2.3.1 · el pull de Grupos marca pendiente solo si cambió algo", .serialized)
@MainActor
struct GruposMarcaPendienteSoloConCambiosTests {

    private let zone = "SplitGroup-CASCADA"
    private let me = "sub-cascada"
    private static let instante = Date(timeIntervalSince1970: 1_795_003_200.250)

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CascadaGrupos-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration("CG-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("CG-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("CG-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema, configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func makeClient(_ server: EcoDeGruposTests.EchoGroupsServer) -> GroupsSyncClient {
        let me = self.me
        return GroupsSyncClient(
            tokenProvider: { "jwt" }, urlSession: server,
            sessionCheck: { true },
            currentUserIDProvider: { me },
            signInLogProvider: { SessionSignInLog(entries: [.init(sub: me, at: .distantPast)]) },
            onRemoteChangesApplied: {},
            onRemoteChanges: { _ in })
    }

    /// El puente sin contexto y su intención en un almacén aparte (molde de `EcoDeGruposTests.isolateWorld`).
    private func isolateWorld() -> () -> Void {
        let previousDefaults = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = makeIsolatedDefaults(prefix: "cascada-grupos")
        GroupTransactionBridge.shared._testClearContext()
        return { GroupsPendingBridgeIntent.defaults = previousDefaults }
    }

    /// Un gasto de grupo con dos repartos, guardado como el formulario, y su movimiento enlazado (el puente local).
    private func saveBridgedExpense(_ context: ModelContext) throws -> SplitExpense {
        let group = SplitGroup(name: "Viaje")
        group.cloudKitZoneID = zone
        group.isBackendGroup = true
        context.insert(group)
        let expense = SplitExpense(groupZoneID: zone, amount: 40, currencyCode: "PEN",
                                   expenseDescription: "Cena", paidByMemberID: me)
        expense.date = Self.instante
        expense.createdAt = Self.instante
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: me, amount: 20, groupZoneID: zone))
        context.insert(SplitShare(expenseID: expense.id, memberID: "otro", amount: 20, groupZoneID: zone))
        let account = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        context.insert(account)
        let tx = TransactionItem(date: expense.date, amount: -20, currencyCode: "PEN", account: account)
        tx.splitExpenseID = expense.id.uuidString
        context.insert(tx)
        try context.save()
        return expense
    }

    @Test("El eco de un gasto propio no marca pendiente; la edición de otro miembro, sí")
    func ecoNoMarca_cambioAjenoSi() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EcoDeGruposTests.EchoGroupsServer(memberships: [zone])
        let client = makeClient(server)
        let session = SessionState.shared
        _ = session.applyPendingChangesIfNeeded()   // empezar limpio

        let expense = try saveBridgedExpense(context)
        client.drainOnce(context: context)
        _ = await client.pushPending(context: context)
        let outcome = await client.pullUntilExhausted(context: context)
        guard case .completed(_, let applied) = outcome else { Issue.record("el pull no terminó: \(outcome)"); return }
        #expect(applied == 3, "el servidor no devolvió el eco: la prueba no mide nada")
        #expect(!client.lastAppliedPageChangedData)
        #expect(!session.applyPendingChangesIfNeeded(), "el eco de lo propio marcó un cambio remoto pendiente")

        // Otro miembro edita el importe: eso sí lo enseña la app.
        let original = try #require(server.stored.last {
            ($0.delta["entity_type"] as? String) == GroupEntityEmissionMap.splitExpense.table
                && ($0.delta["sync_id"] as? String) == expense.id.uuidString.lowercased()
        })
        var delta = original.delta
        var fields = delta["fields"] as? [String: Any] ?? [:]
        fields["amount"] = "55"
        delta["fields"] = fields
        delta["hlc"] = "2026-11-28T20:00:00.000Z-0000-00000000000000ee"
        server.inject(delta)
        _ = await client.pullUntilExhausted(context: context)
        #expect(expense.amount == 55)
        #expect(session.applyPendingChangesIfNeeded(), "un cambio de otro miembro no marcó pendiente")
    }
}
