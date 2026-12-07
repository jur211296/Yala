//
//  NeutralReturnCeilingTests.swift
//  YalaTests
//
//  Fallas visibles 2.3.1 · H1 del barrido tras los tirones (5-dic-2026, iPhone 14): «Crear mi primer grupo» giró más de
//  7 min en la pantalla de progreso de la puerta de Grupos, sin botón. La puerta pinta el progreso mientras el cierre de
//  sesión que lanza siga en `.working`, y ese cierre tiene esperas sin techo efectivo. Aquí se reproduce una real: el
//  desregistro del token de avisos (`PushTokenSignOutSeam`) cuya petición no vuelve nunca, porque su grupo de tareas
//  espera a todas aunque venza su plazo de 4 s. Sin red: el token de sesión del cliente es el que se cuelga.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Fallas visibles 2.3.1 · el techo de la vuelta al neutro, lógica")
struct NeutralReturnCeilingLogicTests {

    @Test("Solo se abandona lo que sigue trabajando y aún no soltó la sesión")
    func abandonsOnlyWhileWorkingBeforeTheCredentials() {
        #expect(GroupsGateNeutralReturnCeiling.abandons(phaseIsWorking: true, credentialsReleased: false))
        #expect(!GroupsGateNeutralReturnCeiling.abandons(phaseIsWorking: false, credentialsReleased: false))
        #expect(!GroupsGateNeutralReturnCeiling.abandons(phaseIsWorking: true, credentialsReleased: true),
                "con la sesión ya suelta, abandonar dejaría a la persona sin sesión y sin borrado")
    }

    @Test("Una corrida abandonada se reconoce por su número; fuera de una vuelta al neutro, nunca")
    func runIsAbandoned() {
        #expect(GroupsGateNeutralReturnCeiling.runIsAbandoned(3, abandoned: [3]))
        #expect(!GroupsGateNeutralReturnCeiling.runIsAbandoned(4, abandoned: [3]))
        #expect(!GroupsGateNeutralReturnCeiling.runIsAbandoned(nil, abandoned: [3]))
    }

    @Test("El techo queda por encima de la suma de los techos legítimos y por debajo de lo medido")
    func ceilingSitsBetweenTheLegitimateBudgetsAndTheMeasuredHang() {
        let legitimate = Duration.seconds(60 + 45 + 45)  // quiescencia + subida de grupos + copia a iCloud
        #expect(GroupsGateNeutralReturnCeiling.ceiling > legitimate)
        #expect(GroupsGateNeutralReturnCeiling.ceiling < .seconds(7 * 60))
    }
}

@Suite("Fallas visibles 2.3.1 · la puerta de Grupos nunca gira sin salida", .serialized, .privateSessionCellPinned)
@MainActor
struct NeutralReturnCeilingTests {

    private let coordinator = CloudSessionSignOut.shared

    /// La petición que no vuelve: se queda colgada hasta que el test la suelta, y entonces contesta sin token (el cliente
    /// lanza antes de tocar la red).
    private final class Hang {
        private var continuations: [CheckedContinuation<Void, Never>] = []
        private(set) var released = false
        private(set) var calls = 0

        func wait() async {
            calls += 1
            guard !released else { return }
            await withCheckedContinuation { continuations.append($0) }
        }

        func release() {
            released = true
            continuations.forEach { $0.resume() }
            continuations = []
        }
    }

    private static func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "NR-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "NR-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "NR-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private static let atRest = MigrationRestReading(
        controllerState: nil, controllerIsWorking: false, journalRead: .phase(.notStarted),
        journalHasPendingEffects: false, persistedStorageMode: .icloud, mirrorOffArmed: false, mountedDecision: .iCloudMirror)

    /// El canal de Grupos, hermético: nada que capturar ni que subir.
    private static func hermeticWitness() -> CloudSessionSignOut.GroupsExitWitness {
        var witness = CloudSessionSignOut.GroupsExitWitness(
            capture: { _ in true }, mirrorPending: { _, _ in 0 }, mirrorPendingKeys: { _, _ in [] })
        witness.mirrorPendingMutationIDs = { _, _ in [] }
        witness.uncapturedChanges = { _ in [] }
        return witness
    }

    /// Cuelga el desregistro del token de avisos y devuelve con qué soltarlo.
    private static func hangThePushTokenUnregister(_ hang: Hang) {
        PushTokenSignOutSeam.hasSession = { true }
        PushTokenSignOutSeam.storedToken = { "token-de-prueba" }
        PushTokenSignOutSeam.bankEmailSetUp = { true }
        PushTokenSignOutSeam.client = PushTokenRegistrationClient(
            tokenProvider: {
                await hang.wait()
                return nil
            },
            attestProvider: { nil })
    }

    private func restore(_ saved: (PushTokenRegistrationClient, @MainActor () -> Bool, @MainActor () -> String?,
                                   @MainActor () -> Bool)) {
        PushTokenSignOutSeam.client = saved.0
        PushTokenSignOutSeam.hasSession = saved.1
        PushTokenSignOutSeam.storedToken = saved.2
        PushTokenSignOutSeam.bankEmailSetUp = saved.3
        coordinator.neutralReturnCeilingOverride = nil
        coordinator.exitWitnessOverride = nil
        coordinator.migrationRestReadingOverride = nil
        coordinator.acknowledgeBlocked()
        if StorageModePersistence.isSignOutWipeArmed() {
            StorageModePersistence.clearSignOutWipeArm()
            StorageModePersistence.clearSignOutWipeIncludesGroups()
        }
    }

    /// Espera, con un plazo, a que se cumpla `condition`. Sondea cada 20 ms: no hay señal que esperar sin tocar producción.
    private func wait(upTo limit: Duration, until condition: () -> Bool) async {
        let deadline = ContinuousClock.now + limit
        while !condition(), ContinuousClock.now < deadline {
            do {
                try await Task.sleep(for: .milliseconds(20))
            } catch {
                return
            }
        }
    }

    private func requirePrivateOnlyCell() throws {
        let path = CloudSignOutFlowLogic.path(
            for: CloudSyncFlags.storageMode, hasLiveSession: CloudAuthService.shared.hasSession,
            groupsBackendEnabled: CloudSyncFlags.groupsBackendCompiledCapability,
            hasPrivateSession: PrivateSessionMark.hasPrivateSession())
        try #require(path == .privateSignOut, "el host de test no está en la celda C (\(path)): este test no mediría nada")
    }

    @Test("MUTACIÓN: con un paso que no vuelve, la puerta pasa al aviso con «Volver» y la corrida tardía no arma el borrado")
    func aStuckStep_endsInTheNoticeWithAButton_andTheLateRunNeverArms() async throws {
        let saved = (PushTokenSignOutSeam.client, PushTokenSignOutSeam.hasSession, PushTokenSignOutSeam.storedToken,
                     PushTokenSignOutSeam.bankEmailSetUp)
        defer { restore(saved) }
        try #require(coordinator.phase == .idle, "el coordinador venía ocupado de otro test")
        try requirePrivateOnlyCell()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NeutralReturnCeiling-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let context = try Self.makeContext(dir)

        // Un borrado armado que dejó otra corrida en el simulador haría pasar o caer la aserción por herencia.
        if StorageModePersistence.isSignOutWipeArmed() {
            StorageModePersistence.clearSignOutWipeArm()
            StorageModePersistence.clearSignOutWipeIncludesGroups()
        }
        let hang = Hang()
        Self.hangThePushTokenUnregister(hang)
        coordinator.exitWitnessOverride = Self.hermeticWitness()
        coordinator.migrationRestReadingOverride = { Self.atRest }
        coordinator.neutralReturnCeilingOverride = .milliseconds(300)

        let run = Task { @MainActor in
            await coordinator.signOut(context: context, confirmedPath: .privateSignOut,
                                      confirmedWithoutICloudCopy: true, neutralReturnFromGroupsGate: true)
        }
        // Primero, que el cierre llegue al paso colgado: el `Task` aún no ha corrido y la fase sigue en reposo.
        await wait(upTo: .seconds(10)) { hang.calls >= 1 }
        defer { hang.release() }  // si algo falla antes, que la corrida no se quede colgada para el resto de la suite
        await wait(upTo: .seconds(10)) { coordinator.phase != .working }

        // Control: el cierre llegó de verdad al paso colgado (sin esto, un bloqueo anterior daría verde sin medir nada).
        #expect(hang.calls == 1, "el cierre no llegó al desregistro del token: el escenario no es el del ticket")
        #expect(coordinator.phase == .blocked(pendingCount: 0, reason: .transient),
                "pasado el techo, la puerta tenía que enseñar su aviso con «Volver» (\(coordinator.phase))")
        #expect(!StorageModePersistence.isSignOutWipeArmed())

        // La petición vuelve tarde: la corrida abandonada sigue, y no puede ni volver a `.working` ni armar el borrado.
        hang.release()
        await run.value
        #expect(coordinator.phase == .blocked(pendingCount: 0, reason: .transient))
        #expect(!StorageModePersistence.isSignOutWipeArmed(), "la corrida abandonada armó el borrado al despertar")

        // «Volver» deja el coordinador listo para otro intento.
        coordinator.acknowledgeBlocked()
        #expect(coordinator.phase == .idle)
    }
}
