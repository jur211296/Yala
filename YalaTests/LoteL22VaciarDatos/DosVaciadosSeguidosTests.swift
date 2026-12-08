//
//  DosVaciadosSeguidosTests.swift
//  YalaTests
//
//  Lote L22 · card «Vaciar los datos en dos dispositivos seguidos puede duplicar gastos de grupo en tus cuentas» (ticket
//  `consecutive-wipes-whole-convergence-ignores-the-second-division`).
//
//  Vacío en el iPhone y, antes de que converja, vacío también el iPad. El iPhone recibe la señal del iPad en el orden
//  normal y espera su reparto, pero su convergencia ENTERA, pedida por su propio vaciado, ganaba al reparto: los dos
//  reponían todo. Desde el lote, la entera de un borrado cede (pasa a una petición con exclusión vacía, que repone lo
//  mismo) y el reparto la sustituye al llegar. La entera del restaurar de «Activar Yala completo» no se toca.
//
//  Mutantes que estas pruebas tumban: quitar la llamada a `yieldWholeConvergenceToIncomingDivision` en
//  `wipeLocallyForRemoteWipeSignal`, vaciar su cuerpo, quitar su guard de la marca del restaurar, y quitar
//  `markRestore()` de `FullModeActivationView`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L22 · dos vaciados seguidos: la entera de un borrado cede ante el reparto nuevo")
@MainActor
struct DosVaciadosSeguidosTests {

    typealias Store = GroupsBridgeRestoreConvergenceStore

    private let signal = Date(timeIntervalSince1970: 1_800_000_000)

    /// El reparto del iPad: repone el gasto «a» y la liquidación «s».
    private func ipadDivision(_ kv: L22DivisionKeyValueStore) {
        kv.stored = #"{"expenseIDs":["a"],"settlementIDs":["s"],"signaledAt":1800000000}"#
    }

    /// El vaciado del iPhone deja su entera, con las liquidaciones, como `wipePersonalDataKeepingGroups`.
    private func ownWipeRequest(_ defaults: UserDefaults) {
        GroupsWholeConvergenceOrigin.markWipe(defaults)
        Store.markSettlementLegsPending(defaults)
        Store.markPending(defaults)
    }

    @Test("la entera de un borrado anterior queda sustituida por el reparto del vaciado que llega")
    func wipeWhole_isReplacedByTheIncomingDivision() throws {
        let defaults = makeIsolatedDefaults()
        let kv = L22DivisionKeyValueStore()
        ownWipeRequest(defaults)

        // Lo que hace el receptor en el orden normal, antes de borrar.
        DataWipeService.yieldWholeConvergenceToIncomingDivision(defaults)
        GroupsRemoteWipeDivision.awaitOrigin(signaledAt: signal, defaults: defaults, now: signal)

        #expect(Store.isPending(defaults), "la petición del borrado se perdió al ceder")
        #expect(!Store.isWholePending(defaults), "la entera del borrado sigue ganando a cualquier reparto")
        #expect(Store.exclusion(defaults) == .init(expenseIDs: [], settlementIDs: []),
                "mientras el reparto no llega, la petición tiene que reponer todo, como la entera")

        ipadDivision(kv)
        GroupsRemoteWipeDivision.resolveIfArrived(kv: kv, defaults: defaults, now: signal)

        #expect(Store.exclusion(defaults) == .init(expenseIDs: ["a"], settlementIDs: ["s"]), """
            el iPhone sigue reponiendo lo que el iPad prometió: si los dos convergen antes de cruzarse por el espejo, esos \
            gastos de grupo salen dos veces
            """)
        #expect(Store.isSettlementLegsPending(defaults), "las liquidaciones que pidió el borrado se perdieron")
        #expect(GroupsRemoteWipeDivisionStore.awaiting(defaults) == nil)
    }

    @Test("si el reparto no llega nunca, la petición sigue reponiendo todo: ceder no pierde nada")
    func wipeWhole_withoutDivisionEver_stillConvergesEverything() throws {
        let defaults = makeIsolatedDefaults()
        let kv = L22DivisionKeyValueStore()
        ownWipeRequest(defaults)

        DataWipeService.yieldWholeConvergenceToIncomingDivision(defaults)
        GroupsRemoteWipeDivision.awaitOrigin(signaledAt: signal, defaults: defaults, now: signal)
        GroupsRemoteWipeDivision.resolveIfArrived(
            kv: kv, defaults: defaults, now: signal.addingTimeInterval(GroupsRemoteWipeDivisionLogic.lifetime))

        #expect(GroupsRemoteWipeDivisionStore.awaiting(defaults) == nil, "el plazo no soltó la espera")
        #expect(Store.isPending(defaults) && Store.exclusion(defaults) == .init(expenseIDs: [], settlementIDs: []), """
            al soltar la espera la petición del borrado desapareció o quedó recortada: los gastos de grupo no vuelven
            """)
        #expect(Store.isSettlementLegsPending(defaults))
        #expect(GroupsBridgeRestoreConvergenceLogic.expensesToConverge(
            local: [UUID(), UUID()], excluded: Store.exclusion(defaults)?.expenseIDs ?? []).count == 2,
                "la exclusión vacía no repone lo mismo que la entera")
    }

    @Test("la entera del restaurar de la activación no cede: no pide liquidaciones a propósito")
    func restoreWhole_doesNotYield() throws {
        let defaults = makeIsolatedDefaults()
        let kv = L22DivisionKeyValueStore()
        GroupsWholeConvergenceOrigin.markRestore(defaults)
        Store.markPending(defaults)

        DataWipeService.yieldWholeConvergenceToIncomingDivision(defaults)
        GroupsRemoteWipeDivision.awaitOrigin(signaledAt: signal, defaults: defaults, now: signal)
        ipadDivision(kv)
        GroupsRemoteWipeDivision.resolveIfArrived(kv: kv, defaults: defaults, now: signal)

        #expect(Store.isWholePending(defaults), "la entera del restaurar quedó recortada por un reparto")
        #expect(!Store.isSettlementLegsPending(defaults), """
            el reparto pidió las liquidaciones encima del restaurar: con el corpus bajando, el re-puente borraría las reales \
            que vuelven
            """)
    }

    @Test("un borrado propio retira la marca del restaurar, y el relevo de persona también")
    func ownWipe_andPersonHandover_clearTheRestoreMark() throws {
        let defaults = makeIsolatedDefaults()
        GroupsWholeConvergenceOrigin.markRestore(defaults)
        ownWipeRequest(defaults)
        #expect(!GroupsWholeConvergenceOrigin.isFromRestore(defaults))

        GroupsWholeConvergenceOrigin.markRestore(defaults)
        DataWipeService.removeGroupsDomainPreferenceKeys(from: defaults)
        #expect(!GroupsWholeConvergenceOrigin.isFromRestore(defaults), "la marca del restaurar sobrevivió al relevo de persona")
    }

    @Test("sin entera puesta, ceder no inventa una petición")
    func withoutWhole_yieldDoesNothing() throws {
        let defaults = makeIsolatedDefaults()
        DataWipeService.yieldWholeConvergenceToIncomingDivision(defaults)
        #expect(!Store.isPending(defaults) && Store.exclusion(defaults) == nil)

        try Store.markPending(excluding: .init(expenseIDs: ["x"], settlementIDs: []), defaults)
        DataWipeService.yieldWholeConvergenceToIncomingDivision(defaults)
        #expect(Store.exclusion(defaults) == .init(expenseIDs: ["x"], settlementIDs: []),
                "ceder pisó una petición que ya tenía su exclusión")
    }

    @Test("el restaurar de la activación apunta su marca antes de pedir la entera")
    func activationRestore_marksBeforeRequesting() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let code = try String(contentsOf: root.appendingPathComponent("Yala/App/Views/Groups/FullModeActivationView.swift"),
                              encoding: .utf8)
        let mark = try #require(code.range(of: "GroupsWholeConvergenceOrigin.markRestore()"),
                                "el restaurar ya no apunta que su entera es suya: un vaciado posterior la recortaría")
        let request = try #require(code.range(of: "GroupsBridgeRestoreConvergenceStore.markPending()"))
        #expect(mark.lowerBound < request.lowerBound, "la marca va antes de la petición: al revés, un corte deja la entera sin dueño")
    }
}

/// El recorrido real del receptor contra un store en disco: `wipeLocallyForRemoteWipeSignal` en el orden normal.
@Suite("L22 · dos vaciados seguidos: el receptor real cede su entera", .serialized, .privateSessionMarksIsolated,
       .wipeAppGroupMirrorIsolated)
@MainActor
struct DosVaciadosSeguidosReceptorTests {

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "L22-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "L22-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "L22-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    @Test("tras su propio vaciado, la señal del otro dispositivo deja la petición lista para su reparto")
    func receiver_afterItsOwnWipe_yieldsToTheIncomingDivision() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("L22Receptor-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let standard = UserDefaults.standard
        let domain = Bundle.main.bundleIdentifier ?? "com.yala.app"
        let snapshot = standard.persistentDomain(forName: domain) ?? [:]
        defer { standard.setPersistentDomain(snapshot, forName: domain) }

        let context = try makeContext(dir)
        let defaults = makeIsolatedDefaults()
        // El vaciado propio del iPhone, que todavía no convergió.
        GroupsWholeConvergenceOrigin.markWipe(defaults)
        GroupsBridgeRestoreConvergenceStore.markSettlementLegsPending(defaults)
        GroupsBridgeRestoreConvergenceStore.markPending(defaults)

        // La señal del iPad, en el orden normal: aquí no hay ninguna fila puenteada posterior a ella.
        let signaledAt = Date.now.addingTimeInterval(60)
        try DataWipeService.wipeLocallyForRemoteWipeSignal(in: context, signaledAt: signaledAt, fleetStartedOver: true,
                                                           defaults: defaults, rescheduleReminders: { _ in })

        #expect(GroupsRemoteWipeDivisionStore.awaiting(defaults) != nil, "el receptor no espera el reparto: el caso no mide nada")
        #expect(!GroupsBridgeRestoreConvergenceStore.isWholePending(defaults), """
            la entera del vaciado anterior sigue ganando: cuando llegue el reparto del iPad, este dispositivo repondrá también \
            lo suyo y los gastos de grupo saldrán dos veces
            """)
        #expect(GroupsBridgeRestoreConvergenceStore.isPending(defaults), "la petición del vaciado anterior se perdió")

        let kv = L22DivisionKeyValueStore()
        kv.stored = String(format: #"{"expenseIDs":["a"],"settlementIDs":[],"signaledAt":%.6f}"#,
                           signaledAt.timeIntervalSince1970)
        GroupsRemoteWipeDivision.resolveIfArrived(kv: kv, defaults: defaults, now: .now)
        #expect(GroupsBridgeRestoreConvergenceStore.exclusion(defaults) == .init(expenseIDs: ["a"], settlementIDs: []))
    }
}

/// Un iCloud-KV con, como mucho, un reparto.
final class L22DivisionKeyValueStore: OwnerKeyValueWriting {
    var stored: String?
    func setBool(_ value: Bool, forKey key: String) {}
    func setString(_ value: String, forKey key: String) {}
    func setDouble(_ value: Double, forKey key: String) {}
    func setInt(_ value: Int, forKey key: String) {}
    func removeObject(forKey key: String) {}
    func bool(forKey key: String) -> Bool { false }
    func string(forKey key: String) -> String? { key == GroupsRemoteWipeDivisionStore.kvKey ? stored : nil }
    func double(forKey key: String) -> Double { 0 }
    func longLong(forKey key: String) -> Int64 { 0 }
    func object(forKey key: String) -> Any? { nil }
    @discardableResult func synchronize() -> Bool { true }
}
