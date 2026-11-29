//
//  CrearGrupoLecturaFallidaTests.swift
//  YalaTests / Finde23GruposYMonitoreo
//
//  Lote 4 de 2.3 · card «Grupos: "Crear grupo" inserta antes de leer y deja medio alta sucia si una lectura falla».
//
//  `GroupBackendMembershipService.createGroup` insertaba el grupo en el contexto COMPARTIDO y DESPUÉS leía al dueño por
//  (zona, `member_key`). Si esa lectura lanzaba tras el RPC, el grupo se quedaba insertado y sin guardar: el siguiente
//  `save()` de cualquier pantalla lo persistía con el autor normal, y el drain lo capturaba como una edición local. Ahora las
//  dos lecturas van antes del primer insert, como en `createPersonGroup`.
//
//  Se fija con el seam `_testThrowOnMemberFetch` (la lectura del dueño lanza un `CocoaError`, como un store ilegible):
//   1. `createGroup` lanza y el contexto queda limpio: sin cambios pendientes, y un `save()` ajeno no persiste nada;
//   2. control: sin el seam, el mismo montaje crea el grupo y su dueño (el fixture sí llega a materializar);
//   3. source-scan del orden: las dos lecturas antes del primer insert.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote 4 · Crear grupo no deja medio alta si una lectura falla", .serialized)
@MainActor
struct CrearGrupoLecturaFallidaTests {

    private let base = URL(string: "https://gw.test")!
    private let memberKey = "7f1d2c3b-4a5e-4f60-9182-0d3e4f5a6b7c"

    /// Responde el RPC `create_group` con éxito, como el servidor.
    final class OkRPCSession: SyncHTTPSession, @unchecked Sendable {
        let body: Data
        var calls = 0
        init(body: Data) { self.body = body }
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            calls += 1
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (body, response)
        }
    }

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CrearGrupoLectura-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration("CGL-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("CGL-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("CGL-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func makeService(_ session: OkRPCSession) -> GroupBackendMembershipService {
        let client = GroupsMembershipClient(baseURL: base, tokenProvider: { "jwt-token" }, urlSession: session)
        client.sleeper = { _ in }
        // Sin `sub`: no se apunta el intento de creación (`PendingGroupCreationStore`), que es estado de `UserDefaults`.
        return GroupBackendMembershipService(client: client, sessionCheck: { true }, currentUserID: { nil })
    }

    private var okBody: Data {
        Data(#"{"group_id":"echo","member_key":"\#(memberKey)"}"#.utf8)
    }

    // MARK: - (1) La lectura del dueño falla tras el RPC: nada queda en el contexto

    @Test func createGroup_whenTheOwnerReadFails_leavesTheSharedContextClean() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let session = OkRPCSession(body: okBody)
        let service = makeService(session)
        // El canal encendido, como en `GroupCreateRaceZoneTests`: con la scheme `Yala` (sin `DEV_BUILD`) viene apagado.
        defer { CloudSyncFlags._testResetGroupsBackendEnabledOverride() }
        CloudSyncFlags.groupsBackendEnabled = true

        GroupBackendMembershipService._testThrowOnMemberFetch = true
        defer { GroupBackendMembershipService._testThrowOnMemberFetch = false }

        await #expect(throws: (any Error).self) {
            _ = try await service.createGroup(name: "Viaje", currencyCode: "PEN", displayName: "Jur",
                                              context: context)
        }
        // El RPC sí corrió: el fallo es el de DESPUÉS del `await`, el que dejaba la medio alta.
        #expect(session.calls == 1)
        #expect(!context.hasChanges, "el contexto compartido se quedó con cambios sin guardar")
        #expect(context.insertedModelsArray.isEmpty, "quedó un insert pendiente en el contexto compartido")

        // Lo que hacía daño: el siguiente `save()` de cualquier pantalla. No puede persistir nada de esta alta.
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<SplitGroup>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SplitMember>()) == 0)
    }

    // MARK: - (2) Control: el mismo montaje, sin el seam, materializa el grupo y su dueño

    @Test func createGroup_control_withoutTheSeam_materializesTheGroupAndItsOwner() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let service = makeService(OkRPCSession(body: okBody))
        defer { CloudSyncFlags._testResetGroupsBackendEnabledOverride() }
        CloudSyncFlags.groupsBackendEnabled = true

        let group = try await service.createGroup(name: "Viaje", currencyCode: "PEN", displayName: "Jur",
                                                  context: context)
        #expect(group.isOwner)
        #expect(try context.fetchCount(FetchDescriptor<SplitGroup>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SplitMember>()) == 1)
    }

    // MARK: - (3) El orden, por source-scan: las dos lecturas antes del primer insert

    /// MUTACIÓN: bajar `let memberRows = try Self.memberRows(` por debajo de `context.insert(group)` → rojo aquí y en (1).
    @Test func sourceScan_createGroup_readsBothRowsBeforeTheFirstInsert() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(
            contentsOf: root.appendingPathComponent(
                "Yala/Services/CloudSync/Groups/GroupBackendMembershipService.swift"),
            encoding: .utf8)
        let start = try #require(source.range(of: "func createGroup("))
        let end = try #require(source.range(of: "func createPersonGroup("))
        let body = source[start.upperBound..<end.lowerBound]
        let groupRead = try #require(body.range(of: "let zoneRows = try Self.groupRows("))
        let memberRead = try #require(body.range(of: "let memberRows = try Self.memberRows("))
        let firstInsert = try #require(body.range(of: "context.insert("))
        #expect(groupRead.upperBound < firstInsert.lowerBound)
        #expect(memberRead.upperBound < firstInsert.lowerBound,
                "la lectura del dueño volvió detrás del primer insert: una lectura que falla deja medio alta sucia")
    }
}
