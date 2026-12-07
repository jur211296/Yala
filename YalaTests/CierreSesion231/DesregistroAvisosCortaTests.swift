//
//  DesregistroAvisosCortaTests.swift
//  YalaTests / CierreSesion231
//
//  Lote «cierre de sesión y pruebas» de 2.3.1, card «Esperas sin techo del cierre de sesión», hueco 1. El desregistro del
//  token de avisos tenía un plazo de 4 s dentro de un `withTaskGroup`, y el grupo espera a TODAS sus tareas al cerrar: una
//  petición que no atiende la cancelación dejaba «Cerrar sesión» de Ajustes colgado sin plazo. Aquí la petición se cuelga
//  sin atender la cancelación y se mide que `clearForSignOut` vuelve a los 4 s.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cierre de sesión 2.3.1 · el desregistro de avisos corta a los 4 s", .serialized)
@MainActor
struct DesregistroAvisosCortaTests {

    /// La petición que no vuelve y no atiende la cancelación: se queda colgada hasta que el test la suelta.
    private final class Hang {
        private var continuations: [CheckedContinuation<Void, Never>] = []
        private var released = false
        private(set) var calls = 0

        func wait() async {
            calls += 1
            guard !released else { return }
            await withCheckedContinuation { continuations.append($0) }
        }

        func release() {
            released = true
            continuations.forEach { $0.resume() }
            continuations.removeAll()
        }
    }

    /// Marca de cuándo volvió el cierre, o `nil` si sigue esperando.
    private final class Finish {
        var at: ContinuousClock.Instant?
    }

    @Test("MUTACIÓN: con la petición colgada, el desregistro vuelve a los 4 s y no después")
    func hungRequest_returnsAtTheTimeout() async throws {
        let saved = (PushTokenSignOutSeam.client, PushTokenSignOutSeam.hasSession, PushTokenSignOutSeam.storedToken,
                     PushTokenSignOutSeam.bankEmailSetUp)
        let hang = Hang()
        defer {
            hang.release()
            PushTokenSignOutSeam.client = saved.0
            PushTokenSignOutSeam.hasSession = saved.1
            PushTokenSignOutSeam.storedToken = saved.2
            PushTokenSignOutSeam.bankEmailSetUp = saved.3
        }
        PushTokenSignOutSeam.hasSession = { true }
        PushTokenSignOutSeam.storedToken = { "token-de-prueba" }
        PushTokenSignOutSeam.bankEmailSetUp = { true }  // el reenvío del banco registra el token sin depender de Grupos
        PushTokenSignOutSeam.client = PushTokenRegistrationClient(
            tokenProvider: {
                await hang.wait()
                return nil
            },
            attestProvider: { nil })

        let start = ContinuousClock.now
        let finish = Finish()
        let run = Task { @MainActor in
            await PushTokenSignOutSeam.clearForSignOut()
            finish.at = ContinuousClock.now
        }
        // Se espera como mucho 8 s: sin el arreglo el desregistro no vuelve nunca y el test no puede colgarse con él.
        let watchdog = start + .seconds(8)
        while finish.at == nil, ContinuousClock.now < watchdog {
            try await Task.sleep(for: .milliseconds(50))
        }
        hang.release()
        await run.value

        #expect(hang.calls == 1, "la petición tiene que haber empezado: si no, el test no colgó nada")
        let returnedAt = try #require(finish.at, "el desregistro no volvió con la petición colgada")
        let elapsed = returnedAt - start
        #expect(returnedAt < watchdog, "volvió solo al soltar la petición, no por su plazo")
        #expect(elapsed >= PushTokenSignOutSeam.unregisterTimeout - .milliseconds(100))
        #expect(elapsed < PushTokenSignOutSeam.unregisterTimeout + .seconds(2),
                "el desregistro tardó \(elapsed): el plazo de 4 s no corta")
    }
}
