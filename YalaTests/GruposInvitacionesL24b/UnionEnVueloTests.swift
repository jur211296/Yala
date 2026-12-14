//
//  UnionEnVueloTests.swift
//  YalaTests
//
//  Lote L24b · YAL-74 (`groups-join-reconcile-can-clear-an-invite-while-its-join-is-in-flight`).
//
//  La carrera, reproducida con dobles: un miembro local RECHAZADO, la persona vuelve a pedir entrada con un enlace nuevo
//  y, mientras `join_group` está en vuelo, el paso a primer plano lanza el reconciler. Hasta este lote `attemptJoin`
//  gastaba el tap ANTES del `await`, así que esa pasada veía «miembro terminal sin tap» y borraba la invitación
//  (`.correctAndClear`); si la unión fallaba por algo pasajero, el tap se re-armaba sobre una invitación que ya no
//  existía y nada volvía a intentarlo.
//
//  Dos piezas y una prueba para cada una, para que cada mutante tenga quien lo mate:
//  - el tap sigue armado mientras la unión está en vuelo (`tapSigueArmadoMientrasLaUnionVuela`);
//  - el reconciler no decide sobre un grupo con la unión en vuelo (`reconcilerNoTocaUnaUnionEnVuelo`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

/// Compuerta para suspender el `join_group` doble hasta que la prueba lo suelte. Todo en el main actor.
@MainActor
final class CompuertaDeUnion {
    private var esperando: CheckedContinuation<Void, Never>?
    private(set) var abierta = false

    func esperar() async {
        if abierta { return }
        await withCheckedContinuation { esperando = $0 }
    }

    func abrir() {
        abierta = true
        esperando?.resume()
        esperando = nil
    }
}

@MainActor
@Suite("L24b · YAL-74 · la invitación no se pierde con la unión en vuelo", .serialized)
struct UnionEnVueloTests {

    final class Contador { var llamadas = 0 }

    /// El mundo del ticket: canal ON, sesión y consentimiento, y el miembro local del usuario en `rejected`.
    private func montarMundo(
        context: ModelContext, groupID: String, sub: String
    ) throws -> () -> Void {
        let suite = "test.l24b.vuelo.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        PendingJoinStore.defaults = defaults
        GroupJoinIntentTracker.shared.clear()
        let savedMirror = GroupBackendInviteEntryHandler.mountAttachesMirrorProvider
        let savedJoin = GroupBackendInviteEntryHandler.joinProvider
        let savedSession = GroupBackendInviteEntryHandler.hasSessionProvider
        let savedConsent = GroupBackendInviteEntryHandler.isConsentedProvider
        let savedUserID = GroupJoinReconciler.backendUserIDProvider

        GroupBackendInviteEntryHandler.mountAttachesMirrorProvider = { false }
        CloudSyncFlags.groupsBackendEnabled = true
        GroupBackendInviteEntryHandler.clearInviteTapArms()
        GroupBackendInviteEntryHandler.hasSessionProvider = { true }
        GroupBackendInviteEntryHandler.isConsentedProvider = { true }
        GroupJoinReconciler.backendUserIDProvider = { sub }

        let member = SplitMember()
        member.id = GroupBackendIdentityLogic.deterministicMemberID(groupID: groupID, memberKey: sub)
        member.groupZoneID = groupID
        member.memberKey = sub
        member.userID = sub
        member.displayName = "Pia"
        member.status = SplitMemberStatus.rejected.rawValue
        context.insert(member)
        try context.save()

        return {
            PendingJoinStore.defaults = .standard
            defaults.removePersistentDomain(forName: suite)
            GroupJoinIntentTracker.shared.clear()
            GroupBackendInviteEntryHandler.mountAttachesMirrorProvider = savedMirror
            GroupBackendInviteEntryHandler.joinProvider = savedJoin
            GroupBackendInviteEntryHandler.hasSessionProvider = savedSession
            GroupBackendInviteEntryHandler.isConsentedProvider = savedConsent
            GroupJoinReconciler.backendUserIDProvider = savedUserID
            GroupBackendInviteEntryHandler.clearInviteTapArms()
            CloudSyncFlags._testResetGroupsBackendEnabledOverride()
        }
    }

    /// Instala un `join_group` que se queda en vuelo hasta abrir la compuerta y entonces falla por algo pasajero
    /// (la red cayó). Las llamadas siguientes salen bien.
    private func instalarUnionQueFallaTrasEsperar(
        compuerta: CompuertaDeUnion, contador: Contador, groupID: String, sub: String
    ) {
        GroupBackendInviteEntryHandler.joinProvider = { _, _, _ in
            contador.llamadas += 1
            if contador.llamadas == 1 {
                await compuerta.esperar()
                throw GroupsRPCError.transient(status: 503)
            }
            return JoinGroupResult(groupID: groupID, memberKey: sub, status: "pendingApproval", rebound: false)
        }
    }

    /// Cede el main actor hasta que la unión esté en vuelo (el doble ya contó su llamada).
    private func esperarUnionEnVuelo(_ contador: Contador) async {
        for _ in 0..<200 where contador.llamadas == 0 {
            await Task.yield()
        }
    }

    /// La carrera entera: la pasada de primer plano cae DENTRO de la llamada y la unión falla después. La invitación
    /// sigue viva, el tap re-armado y el reconciler no lanzó una segunda unión.
    @Test func reconcilerNoTocaUnaUnionEnVuelo() async throws {
        let context = try makeTestContext()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let sub = "eeee1111-2222-3333-4444-555566667777"
        let limpiar = try montarMundo(context: context, groupID: groupID, sub: sub)
        defer { limpiar() }
        let compuerta = CompuertaDeUnion()
        let contador = Contador()
        instalarUnionQueFallaTrasEsperar(compuerta: compuerta, contador: contador, groupID: groupID, sub: sub)

        // El enlace nuevo: persiste la invitación y arma el tap.
        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        // «Unirme al grupo» en la hoja: confirma y lanza la unión, que se queda en vuelo.
        let union = Task { @MainActor in
            await GroupBackendInviteEntryHandler.drive(groupID: groupID, token: "tok", source: .userAction)
        }
        await esperarUnionEnVuelo(contador)
        #expect(contador.llamadas == 1)

        // Abrir Yala desde el enlace es un paso a `.active`: el reconciler corre con la unión en vuelo.
        await GroupJoinReconciler.reconcile(trigger: .foreground, context: context)
        #expect(PendingJoinStore.entry(zoneName: groupID) != nil,
                "La pasada de primer plano borró la invitación con su unión todavía en vuelo.")
        #expect(contador.llamadas == 1, "El reconciler lanzó una segunda unión sobre la que ya estaba en vuelo.")

        // La red falla: la unión vuelve con un error pasajero.
        compuerta.abrir()
        await union.value

        #expect(PendingJoinStore.entry(zoneName: groupID) != nil,
                "Tras el fallo pasajero no queda invitación que reintentar.")
        #expect(GroupBackendInviteEntryHandler.isInviteTapArmed(groupID: groupID))

        // Y el reintento de verdad sale: la siguiente pasada vuelve a pedir la entrada.
        await GroupJoinReconciler.reconcile(trigger: .foreground, context: context)
        #expect(contador.llamadas == 2)
    }

    /// «El tap no se gasta hasta que el intento termina»: mientras `join_group` está en vuelo, el tap sigue armado.
    @Test func tapSigueArmadoMientrasLaUnionVuela() async throws {
        let context = try makeTestContext()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let sub = "ffff1111-2222-3333-4444-555566667777"
        let limpiar = try montarMundo(context: context, groupID: groupID, sub: sub)
        defer { limpiar() }
        let compuerta = CompuertaDeUnion()
        let contador = Contador()
        instalarUnionQueFallaTrasEsperar(compuerta: compuerta, contador: contador, groupID: groupID, sub: sub)

        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        let union = Task { @MainActor in
            await GroupBackendInviteEntryHandler.drive(groupID: groupID, token: "tok", source: .userAction)
        }
        await esperarUnionEnVuelo(contador)
        #expect(GroupBackendInviteEntryHandler.isInviteTapArmed(groupID: groupID),
                "El tap se gastó antes de que la unión terminara.")
        compuerta.abrir()
        await union.value
    }

    /// Control: con la unión TERMINADA bien, el tap sí se gasta (a lo sumo un `join_group` por tap).
    @Test func tapSeGastaAlTerminarBien() async throws {
        let context = try makeTestContext()
        let groupID = "SplitGroup-\(UUID().uuidString)"
        let sub = "abab1111-2222-3333-4444-555566667777"
        let limpiar = try montarMundo(context: context, groupID: groupID, sub: sub)
        defer { limpiar() }
        let contador = Contador()
        GroupBackendInviteEntryHandler.joinProvider = { _, _, _ in
            contador.llamadas += 1
            return JoinGroupResult(groupID: groupID, memberKey: sub, status: "pendingApproval", rebound: false)
        }

        GroupBackendInviteEntryHandler.persistIntent(groupID: groupID, token: "tok")
        await GroupBackendInviteEntryHandler.drive(groupID: groupID, token: "tok", source: .userAction)
        #expect(contador.llamadas == 1)
        #expect(!GroupBackendInviteEntryHandler.isInviteTapArmed(groupID: groupID))
        await GroupJoinReconciler.reconcile(trigger: .foreground, context: context)
        #expect(contador.llamadas == 1)
    }
}
