//
//  TechoTrasElArmTests.swift
//  YalaTests / CierreSesion231
//
//  Lote «cierre de sesión y pruebas» de 2.3.1, card «Esperas sin techo del cierre de sesión», hueco 2. Tras armar el
//  borrado, el cambio de almacén en caliente (`PersonalContainerSwap.attemptSignOutSwap`) encadena el re-arranque, que
//  puede tardar minutos con la pantalla de progreso puesta. Ahora quien lo pide lo espera como mucho
//  `signOutSwapCeiling`: con el almacén nuevo ya montado sale `.swapped` (la persona entra en la app), y sin él
//  `.ceilingReached` (los cuatro cierres dejan la fase en `.awaitingRelaunch` y la pantalla pide reabrir).
//

import Foundation
import Testing

@testable import Yala

@Suite("Cierre de sesión 2.3.1 · el cambio en caliente tras el arm tiene techo", .serialized)
@MainActor
struct TechoTrasElArmTests {

    /// Un cambio que no vuelve hasta que el test lo suelta.
    private final class StuckSwap {
        private var continuation: CheckedContinuation<Void, Never>?
        private var released = false

        func run() async -> PersonalContainerSwap.Outcome {
            if !released { await withCheckedContinuation { continuation = $0 } }
            return .swapped
        }

        func release() {
            released = true
            continuation?.resume()
            continuation = nil
        }
    }

    private let ceiling: Duration = .milliseconds(300)

    @Test("MUTACIÓN: un cambio atascado sin remonte termina en la pantalla de reabrir al llegar al techo")
    func stuckBeforeTheRemount_endsInRelaunch() async {
        let stuck = StuckSwap()
        defer { stuck.release() }
        let start = ContinuousClock.now
        let outcome = await PersonalContainerSwap.awaitBounded(
            ceiling: ceiling, remountInFlight: { false }, swap: { await stuck.run() })
        let elapsed = ContinuousClock.now - start
        #expect(outcome == .ceilingReached)
        #expect(elapsed >= ceiling && elapsed < ceiling + .seconds(2), "tardó \(elapsed)")
    }

    @Test("con el almacén nuevo ya montado, el techo deja entrar en la app (el re-arranque sigue detrás)")
    func stuckDuringTheRebootstrap_landsInTheApp() async {
        let stuck = StuckSwap()
        defer { stuck.release() }
        let outcome = await PersonalContainerSwap.awaitBounded(
            ceiling: ceiling, remountInFlight: { true }, swap: { await stuck.run() })
        #expect(outcome == .swapped)
    }

    @Test("un cambio que termina antes del techo devuelve lo suyo sin esperar al techo")
    func finishingSwap_returnsItsOwnOutcome_withoutWaiting() async {
        let start = ContinuousClock.now
        let outcome = await PersonalContainerSwap.awaitBounded(
            ceiling: .seconds(30), remountInFlight: { true }, swap: { .abortedRemount })
        #expect(outcome == .abortedRemount, "el resultado real manda: el techo no lo pisa")
        #expect(ContinuousClock.now - start < .seconds(5))
    }

    @Test("el techo es fijo, de un minuto, y la entrada real del cambio pasa por él")
    func theRealEntry_goesThroughTheCeiling() throws {
        #expect(PersonalContainerSwap.signOutSwapCeiling == .seconds(60))
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Services/CloudSync/PersonalContainerSwap.swift")
        let src = try String(contentsOf: url, encoding: .utf8)
        let entry = try #require(src.range(of: "static func attemptSignOutSwap() async -> Outcome {"))
        let body = src[entry.upperBound...].prefix(1_400)
        #expect(body.contains("await awaitBounded(ceiling: signOutSwapCeiling, remountInFlight: { inPlaceRemountInFlight }) {"),
                "la entrada del cambio dejó de esperar con techo")
    }
}
