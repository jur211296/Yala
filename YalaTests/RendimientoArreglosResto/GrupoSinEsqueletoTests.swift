//
//  GrupoSinEsqueletoTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 5)
//
//  Abrir un grupo que ya está en el teléfono: sus gastos entran sin esqueleto encima, y quién soy se resuelve una vez y no
//  en cada pregunta del `body`, sin quedarse viejo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Arreglos del resto · abrir un grupo", .serialized)
@MainActor
struct GrupoSinEsqueletoTests {

    /// El detalle lee por los servicios de Grupos, que guardan su propio contexto.
    private func almacen() throws -> ModelContext {
        let context = try makeTestContext()
        GroupService.shared.setContext(context)
        GroupExpenseService.shared.setContext(context)
        return context
    }

    @Test("Con los datos en el teléfono, las pestañas se montan ya listas: el esqueleto no llega a existir")
    func conDatos_sinEsqueleto() throws {
        let context = try almacen()
        let grupo = SplitGroup(name: "Viaje")
        context.insert(grupo)
        try context.save()
        let vm = GroupDetailViewModel(group: grupo)
        #expect(!vm.entradaIntentada, "sin cargar no se monta nada")

        vm.setContext(context)
        #expect(vm.entradaIntentada)
        #expect(vm.isReady)
    }

    @Test("El detalle no monta las pestañas antes de la carga")
    func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Groups/GroupDetailView.swift"), encoding: .utf8)
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
        #expect(fuente.contains("if viewModel.entradaIntentada { tabContent .yalaSkeleton(!viewModel.isReady)"))
    }

    @Test("Un cambio de rol o de estado se ve en el acto, sin otra carga")
    func identidad_noSeQuedaVieja() throws {
        let context = try almacen()
        let grupo = SplitGroup(name: "Casa")
        grupo.isOwner = false
        context.insert(grupo)
        let yo = SplitMember(groupZoneID: grupo.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        let otra = SplitMember(groupZoneID: grupo.cloudKitZoneID, displayName: "Ana")
        context.insert(yo)
        context.insert(otra)
        try context.save()
        let vm = GroupDetailViewModel(group: grupo)
        vm.setContext(context)
        #expect(vm.members.count == 2)
        #expect(vm.currentUserMember?.id == yo.id)
        #expect(!vm.isCurrentUserAdmin)
        #expect(vm.canCurrentUserParticipate)

        yo.role = "admin"
        #expect(vm.isCurrentUserAdmin)
        #expect(vm.isCurrentUserAdmin == GroupAdminPermissionLogic.isAdmin(group: grupo, members: vm.members))
        #expect(vm.isOpeningBalanceManager
                == OpeningBalancePermissionLogic.canManage(group: grupo, members: vm.members))

        yo.status = SplitMemberStatus.removed.rawValue
        #expect(!vm.canCurrentUserParticipate)
        #expect(!vm.isCurrentUserAdmin)

        yo.isCurrentUser = false
        otra.isCurrentUser = true
        #expect(vm.currentUserMember?.id == otra.id)
    }

    @Test("Soltado el grupo, no queda nadie")
    func soltado() throws {
        let context = try almacen()
        let grupo = SplitGroup(name: "Fin")
        context.insert(grupo)
        context.insert(SplitMember(groupZoneID: grupo.cloudKitZoneID, role: "admin", isCurrentUser: true))
        try context.save()
        let vm = GroupDetailViewModel(group: grupo)
        vm.setContext(context)
        #expect(vm.isCurrentUserAdmin)
        vm.releaseDeletedGroup()
        #expect(vm.currentUserMember == nil)
        #expect(!vm.isCurrentUserAdmin)
        #expect(!vm.isOpeningBalanceManager)
    }

    /// `signOut()` sube `sessionEpoch` antes de soltar la sesión: guardado con ella, seguiría como admin al terminar.
    @Test("Quién soy se vuelve a mirar con cada aviso de sesión, también el del final del cierre")
    func cierreDeSesion() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/ViewModels/GroupDetailViewModel.swift"), encoding: .utf8)
        #expect(fuente.contains("sesion: CloudSessionRevision.shared.value,"))
        #expect(!fuente.contains("CloudAuthService.shared.sessionEpoch"))
    }

    @Test("Leer la sesión una vez no cambia lo que se lee, también si se anida")
    func sesionUnaVez() {
        let sesion = CloudAuthService.shared
        let fuera = sesion.currentUserID
        let dentro = sesion.leyendoLaSesionUnaVez {
            [sesion.currentUserID, sesion.leyendoLaSesionUnaVez { sesion.currentUserID }, sesion.currentUserID]
        }
        #expect(dentro == [fuera, fuera, fuera])
        #expect(sesion.currentUserID == fuera)
    }
}
