//
//  Paridad3GruposInvitarTests.swift
//  YalaTests
//
//  Quién puede invitar a un grupo (GRU-22, YAL-934): cualquier administrador, lo haya creado o no, como en Yala web y como
//  pide el servidor (`create_group_invite`). Bruno administra «Depa Miraflores», que creó Ana. Los mismos casos están en
//  `webapp/test/paridad3-grupos-administrar/pantallas.test.ts`: si cambias uno, cambia el otro.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Grupos: invita cualquier administrador, como en Yala web", .serialized)
struct Paridad3GruposInvitarTests {

    /// Un grupo de antes de la nube: quien puede invitar pasa el permiso y recibe el aviso de que ese grupo ya no admite
    /// enlaces, sin red. Quien no puede, nada.
    private func intentaInvitar(rol: String, loCreo: Bool, estado: SplitMemberStatus = .active) async throws -> Bool {
        let context = try makeTestContext()
        GroupService.shared.setContext(context)
        GroupExpenseService.shared.setContext(context)
        defer {
            GroupService.shared._testResetContext()
            GroupExpenseService.shared._testResetContext()
        }
        let grupo = SplitGroup(name: "Depa Miraflores")
        grupo.isOwner = loCreo
        context.insert(grupo)
        context.insert(SplitMember(
            groupZoneID: grupo.cloudKitZoneID, displayName: "Bruno", role: rol, status: estado, isCurrentUser: true))
        try context.save()
        let vm = GroupDetailViewModel(group: grupo)
        vm.setContext(context)
        #expect(vm.members.count == 1)
        await vm.createShareLink()
        #expect(vm.shareURL == nil)
        return vm.showActionError
    }

    @Test func quienCreoElGrupo_si() async throws {
        #expect(try await intentaInvitar(rol: "admin", loCreo: true))
    }

    @Test func unAdministradorQueNoLoCreo_si() async throws {
        #expect(try await intentaInvitar(rol: "admin", loCreo: false))
    }

    @Test func unMiembro_no() async throws {
        #expect(try await intentaInvitar(rol: "member", loCreo: false) == false)
    }

    @Test func unAdministradorQueYaSalio_no() async throws {
        #expect(try await intentaInvitar(rol: "admin", loCreo: false, estado: .removed) == false)
    }

    /// En la nube manda la fila del servidor: ser administrador basta y haberlo creado no hace falta.
    @Test func enLaNubeMandaElRol() {
        func administra(_ rol: String) -> Bool {
            GroupAdminPermissionLogic.isAdmin(
                groupIsOwner: false, isBackendGroup: true, currentUserID: "BRUNO",
                members: [.init(userID: "ana", isActive: true, role: "admin"), .init(userID: "bruno", isActive: true, role: rol)],
                canonical: nil)
        }
        #expect(administra("admin"))
        #expect(!administra("member"))
    }

    /// Las pantallas ofrecen invitar con el mismo permiso: ninguna vuelve a pedir haber creado el grupo, y Miembros sigue
    /// cerrada en un grupo congelado.
    @Test func lasPantallasNoPidenHaberCreadoElGrupo() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func codigo(_ ruta: String) throws -> String {
            try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        }
        let miembros = try codigo("Yala/App/Views/Groups/GroupMembersView.swift")
        #expect(!miembros.contains("group.isOwner"))
        #expect(miembros.contains("if canActAsAdmin {"))
        #expect(miembros.contains("canActAsAdmin && group.isBackendGroup && InvitarPorCorreo.encendido"))
        #expect(miembros.contains("viewModel.isCurrentUserAdmin && !group.isMigratedFrozen"))
        let detalle = try codigo("Yala/App/Views/Groups/GroupDetailView.swift")
        #expect(detalle.contains("onInvite: viewModel.isCurrentUserAdmin ? {"))
    }
}
