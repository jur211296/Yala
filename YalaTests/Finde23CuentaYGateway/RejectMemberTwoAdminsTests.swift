//
//  RejectMemberTwoAdminsTests.swift
//  YalaTests / Finde23CuentaYGateway
//
//  Lote «Cuenta y gateway 2.3», punto 6: «Rechazar» una solicitud en un grupo de la nube podía expulsar a alguien que
//  otro admin ya aprobó. El rechazo iba por `remove_member`, que deja `removed` a un activo. Ahora va por
//  `reject_member` (g23), que solo escribe si la persona sigue pendiente en el servidor. Aquí, el lado de la app: el
//  teléfono del segundo admin, con el estado viejo, rechaza; el servidor contesta que ya está activa y la app no
//  inventa un rechazo. La regla del servidor la prueban el banco SQL y `gateway/test/finde23-cuenta-y-gateway.test.ts`.
//
//  Molde de `GroupRejectMemberBackendTests` (container ON-DISK con los 3 stores, `.serialized`: togglea
//  `CloudSyncFlags.groupsBackendEnabled` e inyecta `GroupService.shared`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Finde 2.3 · rechazar sin expulsar a quien otro admin aprobó", .serialized)
@MainActor
struct RejectMemberTwoAdminsTests {

    private let base = URL(string: "https://gw.test")!

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Finde23Reject-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "F23R-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "F23R-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "F23R-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func stub(_ json: String) -> GroupsSyncClientTests.StubHTTPSession {
        GroupsSyncClientTests.StubHTTPSession(responseData: Data(json.utf8), statusCode: 200)
    }

    private func wire(_ session: GroupsSyncClientTests.StubHTTPSession, context: ModelContext) -> () -> Void {
        GroupService.shared.setContext(context)
        let prevFactory = GroupService.shared.backendMembershipFactory
        CloudSyncFlags.groupsBackendEnabled = true
        GroupService.shared.backendMembershipFactory = {
            let client = GroupsMembershipClient(baseURL: self.base, tokenProvider: { "jwt" }, urlSession: session)
            client.sleeper = { _ in }
            return GroupBackendMembershipService(client: client, sessionCheck: { true })
        }
        return {
            GroupService.shared.backendMembershipFactory = prevFactory
            CloudSyncFlags._testResetGroupsBackendEnabledOverride()
        }
    }

    /// Un grupo de la nube con DOS admins (este teléfono es el segundo) y la solicitud de Bea, que AQUÍ sigue pendiente.
    private func seedTwoAdminsWithAPendingRequest(_ context: ModelContext) throws -> (SplitGroup, SplitMember) {
        let group = SplitGroup(name: "Depa compartido")
        group.isOwner = true
        group.isBackendGroup = true
        context.insert(group)
        let otherAdmin = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana",
                                     cloudKitUserRecordID: "", role: "admin", status: .active)
        otherAdmin.memberKey = "mk-ana"
        context.insert(otherAdmin)
        let bea = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Bea",
                              cloudKitUserRecordID: "", role: "member", status: .pendingApproval)
        bea.memberKey = "mk-bea"
        context.insert(bea)
        try context.save()
        return (group, bea)
    }

    /// El caso del ticket: Ana aprobó a Bea en su teléfono; aquí aún sale pendiente y este admin la rechaza después.
    /// Sale `reject_member` (no `remove_member`), el servidor contesta que Bea está activa y la app NO la marca
    /// rechazada ni expulsada: la persona sigue dentro y el pull trae su estado.
    @Test func secondAdminRejectsAfterTheFirstApproved_personStaysIn() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let s = stub(#"{"group_id":"g","member_key":"mk-bea","status":"active","changed":false}"#)
        let restore = wire(s, context: context); defer { restore() }
        let (group, bea) = try seedTwoAdminsWithAPendingRequest(context)

        try await GroupService.shared.rejectMember(bea, in: group)

        #expect(s.callCount == 1)
        #expect(s.lastRequest?.url?.absoluteString == "https://gw.test/groups/rpc/reject_member")
        let body = try #require(s.lastRequest?.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["p_group_id"] as? String == group.cloudKitZoneID)
        #expect(json["p_member_key"] as? String == "mk-bea")
        #expect(bea.memberStatus != .rejected)
        #expect(bea.memberStatus != .removed)
        #expect(bea.memberStatus == .pendingApproval)  // sin inventar: el `active` lo baja el pull
    }

    /// Control: si sigue pendiente en el servidor, el rechazo entra y se marca en local, como siempre.
    @Test func stillPendingOnTheServer_isRejected() async throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let s = stub(#"{"group_id":"g","member_key":"mk-bea","status":"rejected","changed":true}"#)
        let restore = wire(s, context: context); defer { restore() }
        let (group, bea) = try seedTwoAdminsWithAPendingRequest(context)

        try await GroupService.shared.rejectMember(bea, in: group)

        #expect(s.lastRequest?.url?.lastPathComponent == "reject_member")
        #expect(bea.memberStatus == .rejected)
    }

    // MARK: - Transporte (regla de `gateway-attest.md`: todo método nuevo lleva su par)

    @Test func rejectMember_sendsAttest_whenProviderIsLive() async throws {
        let session = stub(#"{"group_id":"g","member_key":"mk","status":"rejected","changed":true}"#)
        let client = GroupsMembershipClient(
            baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "attest-tok" }, urlSession: session)
        client.sleeper = { _ in }

        let result = try await client.rejectMember(groupID: "g", memberKey: "mk")

        #expect(result.status == "rejected")
        #expect(session.lastRequest?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer attest-tok")
    }

    @Test func rejectMember_omitsAttest_whenProviderIsNil() async throws {
        let session = stub(#"{"group_id":"g","member_key":"mk","status":"rejected","changed":true}"#)
        let client = GroupsMembershipClient(
            baseURL: base, tokenProvider: { "jwt" }, attestProvider: { nil }, urlSession: session)
        client.sleeper = { _ in }

        _ = try await client.rejectMember(groupID: "g", memberKey: "mk")

        #expect(session.lastRequest?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
    }

    // MARK: - Cableado

    /// «Rechazar» no vuelve a `remove_member`: ese RPC expulsa a un activo y es el de «Expulsar».
    @Test func wiring_rejectGoesThroughRejectMember() throws {
        let source = try FindeSource.read("Yala/Services/Groups/GroupService.swift")
        let start = try #require(source.range(of: "func rejectMember(_ member: SplitMember, in group: SplitGroup)"))
        let body = String(source[start.upperBound...].prefix(700))
        #expect(body.contains("backendMembershipFactory().reject("))
        #expect(!body.contains("backendMembershipFactory().remove("))
    }
}
