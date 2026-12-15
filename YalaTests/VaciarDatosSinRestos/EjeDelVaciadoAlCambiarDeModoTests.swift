//
//  EjeDelVaciadoAlCambiarDeModoTests.swift
//  YalaTests
//
//  Card YAL-2 (tickets `remote-wipe-signal-is-burned-even-when-the-session-ignores-it` y
//  `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`, opción C de Jürgen). Si «Vaciar datos» llegaba de otro
//  dispositivo mientras este cambiaba de modo —la ida a la nube hasta el relanzamiento, o la vuelta a iCloud tras montar el
//  espejo—, la sesión era privada y sus filas las del Apple ID, pero el eje leía solo `storageMode == .icloud` y decía «no
//  obedezco». La detección consume la señal igual, así que ese teléfono no se vaciaba nunca.
//
//  Con el bug dentro (eje solo por el modo), `privateSessionInTheModeWindow_obeysAndEnqueues` encola cero intents.
//

import Foundation
import Testing
@testable import Yala

private final class SenalDeVaciadoEspia: OwnerKeyValueWriting {
    var values: [String: Any] = [:]
    func setBool(_ value: Bool, forKey key: String) { values[key] = value }
    func setString(_ value: String, forKey key: String) { values[key] = value }
    func setDouble(_ value: Double, forKey key: String) { values[key] = value }
    func setInt(_ value: Int, forKey key: String) { values[key] = Int64(value) }
    func removeObject(forKey key: String) { values[key] = nil }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func string(forKey key: String) -> String? { values[key] as? String }
    func double(forKey key: String) -> Double { values[key] as? Double ?? 0 }
    func longLong(forKey key: String) -> Int64 { values[key] as? Int64 ?? 0 }
    func object(forKey key: String) -> Any? { values[key] }
    @discardableResult func synchronize() -> Bool { true }
}

@Suite("YAL-2 · el eje del vaciado remoto: el modo O el espejo montado")
struct EjeDelVaciadoAlCambiarDeModoLogicTests {

    private func obeys(_ privateSession: Bool, _ mode: StorageMode, mirror: Bool) -> Bool {
        DestructiveScopeLogic.wipeSignalObeyedByThisSession(
            confirmedPrivateSession: privateSession, storageMode: mode, personalMountAttachesMirror: mirror)
    }

    @Test("en la ventana del cambio de modo (`.cloud` con el espejo vivo) la sesión privada obedece")
    func modeWindow_privateSessionObeys() {
        #expect(obeys(true, .cloud, mirror: true), "la ida a la nube y la vuelta a iCloud dejaban de obedecer")
        // Control: fuera de la ventana nada cambia.
        #expect(obeys(true, .icloud, mirror: true))
        #expect(obeys(true, .icloud, mirror: false), "un mount sin espejo no apaga lo que ya obedecía por el modo")
        #expect(!obeys(true, .cloud, mirror: false), "la nube asentada (espejo apagado) sigue sin obedecer")
    }

    @Test("sin sesión privada confirmada no obedece nunca, con espejo o sin él")
    func withoutPrivateSession_neverObeys() {
        for mode in [StorageMode.icloud, .cloud] {
            for mirror in [true, false] {
                #expect(!obeys(false, mode, mirror: mirror), "\(mode) espejo=\(mirror)")
            }
        }
    }

    @Test("el emisor y el receptor responden lo mismo en las ocho celdas")
    func emitterAndReceiverAgree() {
        for privateSession in [true, false] {
            for mode in [StorageMode.icloud, .cloud] {
                for mirror in [true, false] {
                    #expect(DestructiveScopeLogic.wipeSignalsAppleIDDevices(
                        confirmedPrivateSession: privateSession, storageMode: mode,
                        personalMountAttachesMirror: mirror) == obeys(privateSession, mode, mirror: mirror))
                }
            }
        }
    }
}

@MainActor
@Suite("YAL-2 · la detección real en la ventana del cambio de modo", .serialized)
struct EjeDelVaciadoAlCambiarDeModoDetectionTests {

    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    /// Un teléfono con sesión privada confirmada y el onboarding hecho, con una señal de otro dispositivo sin procesar y la
    /// marca del parque ya llegada (el vaciado que se queda en el Panel): sin espera.
    private func phone() throws -> (store: SenalDeVaciadoEspia, local: UserDefaults) {
        let local = try #require(testDefaults(suiteName: "EjeDelVaciadoAlCambiarDeModo.\(UUID().uuidString)"))
        local.set(true, forKey: AppPreferences.Keys.hasCompletedOnboarding)
        local.set(1_000.0, forKey: "lastKnownWipeTimestamp")
        PrivateSessionMark.set(true, local)
        let store = SenalDeVaciadoEspia()
        store.values["lastWipeTimestamp"] = 2_000.0
        store.values["lastOnboardingTimestamp"] = 2_000.001
        return (store, local)
    }

    private func detect(_ store: SenalDeVaciadoEspia, _ local: UserDefaults, mode: StorageMode,
                        mirror: Bool?) -> [RouterIntent] {
        CloudSyncFlags.storageMode = mode
        RemoteWipeMirrorWitness.override = mirror
        defer {
            CloudSyncFlags._testResetStorageModeOverride()
            RemoteWipeMirrorWitness.override = nil
        }
        var intents: [RouterIntent] = []
        PreferenceSyncService.checkForRemoteWipeSignal(
            iKV: store, local: local, isWipingData: false,
            submit: { intents.append($0) }, postRemoteOnboardingCompleted: {}, now: t0, scheduleRecheck: { _ in })
        return intents
    }

    @Test("sesión privada en la ventana del cambio de modo: obedece y encola el vaciado")
    func privateSessionInTheModeWindow_obeysAndEnqueues() throws {
        let (store, local) = try phone()
        #expect(detect(store, local, mode: .cloud, mirror: true) == [.remoteWipe(skipOnboarding: true)],
                "la señal se consumía sin encolar nada y este teléfono no se vaciaba nunca")
        #expect(local.double(forKey: "lastKnownWipeTimestamp") == 2_000)
    }

    @Test("control: la nube asentada (espejo apagado) sigue sin obedecer")
    func settledCloud_stillIgnores() throws {
        let (store, local) = try phone()
        #expect(detect(store, local, mode: .cloud, mirror: false).isEmpty)
    }

    @Test("el testigo del espejo dice `false` en un host de test sin que nadie lo fije")
    func mirrorWitness_defaultsToTheTestHostTruth() {
        RemoteWipeMirrorWitness.override = nil
        #expect(!RemoteWipeMirrorWitness.mountAttachesMirror(),
                "el testigo del mount miente en los hosts de test: sin el seam toda sesión en la nube obedecería")
    }
}
