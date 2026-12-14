//
//  ReintentoAlVolverLaRedTests.swift
//  YalaTests
//
//  Lote L24b · YAL-73 (`groups-join-is-not-retried-when-the-network-returns`).
//
//  Sin red, la persona toca «Unirme al grupo»; la pantalla le dice que seguimos conectando «en segundo plano» y que el
//  grupo aparecerá «apenas esté listo» (`groups.invite.slow.body`). Hasta este lote nada reaccionaba a que volviera la
//  red: la unión solo se reintentaba al volver a primer plano o al relanzar. Desde aquí el reconciler escucha la
//  conexión (`NetworkMonitor`) y, al pasar de sin red a con red, reintenta las invitaciones que la persona ya confirmó,
//  con la misma guarda de unión en vuelo de YAL-74. La red se simula: el doble de `join_group` falla mientras está caída.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("L24b · YAL-73 · la unión se reintenta al volver la red", .serialized)
struct ReintentoAlVolverLaRedTests {

    final class Red {
        var arriba = false
        var llamadas = 0
    }

    private func montarMundo(red: Red, groupID: String) throws -> () -> Void {
        let suite = "test.l24b.red.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        PendingJoinStore.defaults = defaults
        GroupJoinIntentTracker.shared.clear()
        GroupJoinReconciler._testResetConnectivity()
        let savedMirror = GroupBackendInviteEntryHandler.mountAttachesMirrorProvider
        let savedJoin = GroupBackendInviteEntryHandler.joinProvider
        let savedSession = GroupBackendInviteEntryHandler.hasSessionProvider
        let savedConsent = GroupBackendInviteEntryHandler.isConsentedProvider

        GroupBackendInviteEntryHandler.mountAttachesMirrorProvider = { false }
        CloudSyncFlags.groupsBackendEnabled = true
        GroupBackendInviteEntryHandler.clearInviteTapArms()
        GroupBackendInviteEntryHandler.hasSessionProvider = { true }
        GroupBackendInviteEntryHandler.isConsentedProvider = { true }
        GroupBackendInviteEntryHandler.joinProvider = { _, _, _ in
            red.llamadas += 1
            guard red.arriba else { throw GroupsRPCError.transient(status: 0) }
            return JoinGroupResult(groupID: groupID, memberKey: "sub-l24b", status: "pendingApproval", rebound: false)
        }
        return {
            PendingJoinStore.defaults = .standard
            defaults.removePersistentDomain(forName: suite)
            GroupJoinIntentTracker.shared.clear()
            GroupJoinReconciler._testResetConnectivity()
            GroupBackendInviteEntryHandler.mountAttachesMirrorProvider = savedMirror
            GroupBackendInviteEntryHandler.joinProvider = savedJoin
            GroupBackendInviteEntryHandler.hasSessionProvider = savedSession
            GroupBackendInviteEntryHandler.isConsentedProvider = savedConsent
            GroupBackendInviteEntryHandler.clearInviteTapArms()
            CloudSyncFlags._testResetGroupsBackendEnabledOverride()
        }
    }

    /// El recorrido del ticket: la red cae, «Unirme» falla en silencio y, al volver la red con la app abierta, la unión
    /// sale sola.
    @Test func alVolverLaRed_seReintentaLaUnionConfirmada() async throws {
        let red = Red()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let limpiar = try montarMundo(red: red, groupID: groupID); defer { limpiar() }

        await GroupJoinReconciler.connectivityChanged(isConnected: true)   // arranque con red
        await GroupJoinReconciler.connectivityChanged(isConnected: false)  // se cae
        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        await GroupBackendInviteEntryHandler.drive(groupID: groupID, token: "tok", source: .userAction)
        #expect(red.llamadas == 1)
        #expect(PendingJoinStore.entry(zoneName: groupID) != nil, "Un fallo pasajero no puede borrar la invitación.")

        red.arriba = true
        await GroupJoinReconciler.connectivityChanged(isConnected: true)   // vuelve

        #expect(red.llamadas == 2, "Volvió la red y nadie reintentó la unión.")
        #expect(GroupJoinIntentTracker.shared.phase == .pendingApproval)
    }

    /// Avisos de conexión sin cambio (el monitor repite «con red») no lanzan pasadas.
    @Test func sinCambioDeConexion_noReintenta() async throws {
        let red = Red()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let limpiar = try montarMundo(red: red, groupID: groupID); defer { limpiar() }

        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        PendingJoinStore.markInviteConfirmed(zoneName: groupID)
        red.arriba = true
        await GroupJoinReconciler.connectivityChanged(isConnected: true)
        await GroupJoinReconciler.connectivityChanged(isConnected: true)
        #expect(red.llamadas == 0)
    }

    /// Una invitación que la persona todavía no confirmó no se toca al volver la red: reintentarla abriría su hoja de
    /// golpe, con la persona usando otra parte de la app. Esa la retoma el paso a primer plano, como siempre.
    @Test func sinConfirmar_noSeTocaAlVolverLaRed() async throws {
        let red = Red()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let limpiar = try montarMundo(red: red, groupID: groupID); defer { limpiar() }

        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        red.arriba = true
        await GroupJoinReconciler.connectivityChanged(isConnected: false)
        await GroupJoinReconciler.connectivityChanged(isConnected: true)
        #expect(red.llamadas == 0)
        #expect(PendingJoinStore.entry(zoneName: groupID)?.isInviteConfirmed == false)
    }

    /// La regla de qué se reintenta, en su función pura.
    @Test func reglaDeQueSeReintenta() {
        let confirmada = PendingJoinEntry(zoneName: "g", zoneOwnerName: "", backendGroupID: "g", inviteToken: "t",
                                          inviteConfirmedAt: Date(timeIntervalSince1970: 0))
        let sinConfirmar = PendingJoinEntry(zoneName: "g", zoneOwnerName: "", backendGroupID: "g", inviteToken: "t")
        let cloudKit = PendingJoinEntry(zoneName: "z", zoneOwnerName: "o")
        #expect(GroupJoinReconciler.retriesOnNetworkRestored(confirmada))
        #expect(!GroupJoinReconciler.retriesOnNetworkRestored(sinConfirmar))
        #expect(!GroupJoinReconciler.retriesOnNetworkRestored(cloudKit))
    }

    /// El cableado de producción: el arranque pone a escuchar la conexión, y la escucha lee el `NetworkMonitor`.
    @Test func elArranqueEscuchaLaConexion() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let arranque = try String(contentsOf: raiz.appendingPathComponent("Yala/App/AppBootstrapper.swift"), encoding: .utf8)
        #expect(arranque.contains("GroupJoinReconciler.startWatchingConnectivity()"))
        let reconciler = try String(contentsOf: raiz.appendingPathComponent("Yala/Services/Groups/GroupJoinReconciler.swift"),
                                    encoding: .utf8)
        #expect(reconciler.contains("NetworkMonitor.shared.isConnected"))
    }
}
