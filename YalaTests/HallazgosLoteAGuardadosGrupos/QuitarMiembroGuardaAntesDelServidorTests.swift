//
//  QuitarMiembroGuardaAntesDelServidorTests.swift
//  YalaTests
//
//  Hallazgo h-7e12bb881c (lote A de 2.3.1, 2026-12-03): en un grupo del servidor, `GroupService.removeMember` mandaba
//  `remove_member` ANTES de la guarda local que impide quitarse a uno mismo. Hoy la pantalla de miembros no ofrece
//  «quitar» en tu fila, así que no hay camino real; pero un llamador nuevo te sacaba del grupo en el servidor y después
//  fallaba en local. Ahora las guardas locales van primero y el servidor no recibe nada.
//
//  Molde de `GroupRejectMemberBackendTests` (container ON-DISK con los 3 stores, `.serialized`: togglea
//  `CloudSyncFlags.groupsBackendEnabled` e inyecta `GroupService.shared`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Quitar a un miembro: la guarda local antes del servidor (h-7e12bb881c)", .serialized)
@MainActor
struct QuitarMiembroGuardaAntesDelServidorTests {

    private let base = URL(string: "https://gw.test")!

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuitarMiembro-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("No se pudo crear el directorio del test: \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "QMG-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "QMG-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "QMG-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func makeService(_ session: GroupsSyncClientTests.StubHTTPSession) -> GroupBackendMembershipService {
        let client = GroupsMembershipClient(baseURL: base, tokenProvider: { "jwt" }, urlSession: session)
        client.sleeper = { _ in }
        return GroupBackendMembershipService(client: client, sessionCheck: { true })
    }

    private func stub() -> GroupsSyncClientTests.StubHTTPSession {
        GroupsSyncClientTests.StubHTTPSession(
            responseData: Data(#"{"group_id":"g","member_key":"mk","status":"removed"}"#.utf8), statusCode: 200)
    }

    /// Grupo del servidor del que soy admin (no dueño), con Bob.
    private func seed(_ context: ModelContext) throws -> (group: SplitGroup, me: SplitMember, bob: SplitMember) {
        let group = SplitGroup(name: "Depa")
        group.isOwner = true
        group.isBackendGroup = true
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", cloudKitUserRecordID: "",
                             role: "admin", status: .active)
        me.isCurrentUser = true
        me.memberKey = "mk-me"
        context.insert(me)
        let bob = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Bob", cloudKitUserRecordID: "",
                              role: "member", status: .active)
        bob.memberKey = "mk-bob"
        context.insert(bob)
        try context.save()
        return (group, me, bob)
    }

    private func wire(_ session: GroupsSyncClientTests.StubHTTPSession, context: ModelContext) -> () -> Void {
        GroupService.shared.setContext(context)
        let prevFactory = GroupService.shared.backendMembershipFactory
        CloudSyncFlags.groupsBackendEnabled = true
        GroupService.shared.backendMembershipFactory = { self.makeService(session) }
        return {
            GroupService.shared.backendMembershipFactory = prevFactory
            CloudSyncFlags._testResetGroupsBackendEnabledOverride()
            GroupService.shared._testResetContext()
        }
    }

    @Test("Quitarse a uno mismo en un grupo del servidor falla sin llamar al servidor")
    func removingYourself_neverReachesTheServer() async throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let s = stub()
        let restore = wire(s, context: context); defer { restore() }
        let (group, me, _) = try seed(context)

        var thrown: Error?
        do {
            try await GroupService.shared.removeMember(me, from: group)
        } catch {
            thrown = error
        }
        guard case .cannotRemoveSelf? = thrown as? GroupServiceError else {
            Issue.record("Tenía que fallar con «no puedes quitarte a ti»: \(String(describing: thrown))")
            return
        }
        #expect(s.callCount == 0, "La orden de quitar salió al servidor antes de la guarda local.")
        #expect(me.memberStatus == .active)
    }

    @Test("Control: quitar a otro miembro sigue yendo al servidor y lo marca quitado")
    func removingSomeoneElse_goesToTheServer() async throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let s = stub()
        let restore = wire(s, context: context); defer { restore() }
        let (group, _, bob) = try seed(context)

        try await GroupService.shared.removeMember(bob, from: group)

        #expect(s.callCount == 1)
        #expect(s.lastRequest?.url?.absoluteString.hasSuffix("remove_member") == true)
        #expect(bob.memberStatus == .removed)
    }
}
