//
//  ConnectedBrowsersSignOutTests.swift
//  YalaTests / LoteNocturno20261220
//
//  YAL-32 · Cerrar sesión en el iPhone cierra también las sesiones de Yala web. La petición es best-effort: con éxito se
//  hace una vez; sin red o colgada no traba el cierre local; y va ANTES de soltar la sesión del teléfono, porque después
//  ya no hay token con el que pedirlo.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote nocturno 20-dic · YAL-32 · cerrar sesión cierra Yala web", .serialized)
@MainActor
struct ConnectedBrowsersSignOutTests {

    private typealias Seams = (timeout: Duration, hasSession: @MainActor () -> Bool, isAvailable: @MainActor () -> Bool,
                               closeAll: @MainActor () async throws -> Void)

    private func saveSeams() -> Seams {
        (ConnectedBrowsersSignOut.timeout, ConnectedBrowsersSignOut.hasSession, ConnectedBrowsersSignOut.isAvailable,
         ConnectedBrowsersSignOut.closeAll)
    }

    private func restore(_ saved: Seams) {
        ConnectedBrowsersSignOut.timeout = saved.timeout
        ConnectedBrowsersSignOut.hasSession = saved.hasSession
        ConnectedBrowsersSignOut.isAvailable = saved.isAvailable
        ConnectedBrowsersSignOut.closeAll = saved.closeAll
    }

    /// La sesión fingida y lo que vio la petición.
    private final class SessionProbe {
        var signedIn = true
        var calls = 0
        var signedInWhenCalled: Bool?
    }

    /// La petición que no vuelve y no atiende la cancelación, hasta que el test la suelta.
    private final class Hang {
        private var continuations: [CheckedContinuation<Void, Never>] = []
        private var released = false

        func wait() async {
            guard !released else { return }
            await withCheckedContinuation { continuations.append($0) }
        }

        func release() {
            released = true
            continuations.forEach { $0.resume() }
            continuations.removeAll()
        }
    }

    @Test("con sesión y red, pide cerrar todas las sesiones web una vez, con la sesión todavía puesta")
    func success_closesAllOnce_whileTheSessionIsStillThere() async {
        let saved = saveSeams()
        defer { restore(saved) }
        let session = SessionProbe()
        ConnectedBrowsersSignOut.isAvailable = { true }
        ConnectedBrowsersSignOut.hasSession = { session.signedIn }
        ConnectedBrowsersSignOut.closeAll = {
            session.calls += 1
            session.signedInWhenCalled = session.signedIn
        }

        // El orden de `CloudSessionSignOut`: primero la web, después soltar la sesión del teléfono.
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        session.signedIn = false

        #expect(session.calls == 1)
        #expect(session.signedInWhenCalled == true, "la web se cierra con el token aún vivo")
    }

    @Test("sin red, el fallo no lanza ni traba: el cierre local sigue enseguida")
    func networkFailure_doesNotBlockTheLocalSignOut() async {
        let saved = saveSeams()
        defer { restore(saved) }
        var calls = 0
        ConnectedBrowsersSignOut.isAvailable = { true }
        ConnectedBrowsersSignOut.hasSession = { true }
        ConnectedBrowsersSignOut.timeout = .seconds(30)
        ConnectedBrowsersSignOut.closeAll = {
            calls += 1
            throw ConnectedBrowsersClientError.transient(status: -1)
        }

        let started = ContinuousClock.now
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        let elapsed = ContinuousClock.now - started

        #expect(calls == 1)
        #expect(elapsed < .seconds(5), "un fallo inmediato no espera al techo: \(elapsed)")
    }

    @Test("MUTACIÓN: con la petición colgada, vuelve al vencer el techo y no después")
    func hungRequest_returnsAtTheTimeout() async {
        let saved = saveSeams()
        let hang = Hang()
        defer {
            hang.release()
            restore(saved)
        }
        ConnectedBrowsersSignOut.isAvailable = { true }
        ConnectedBrowsersSignOut.hasSession = { true }
        ConnectedBrowsersSignOut.timeout = .milliseconds(300)
        ConnectedBrowsersSignOut.closeAll = { await hang.wait() }

        let started = ContinuousClock.now
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        let elapsed = ContinuousClock.now - started

        #expect(elapsed >= .milliseconds(250), "volvió antes del techo: \(elapsed)")
        #expect(elapsed < .seconds(3), "la petición colgada retuvo el cierre: \(elapsed)")
    }

    @Test("sin sesión (o sin web para este build) no pide nada")
    func withoutSessionOrWeb_sendsNothing() async {
        let saved = saveSeams()
        defer { restore(saved) }
        var calls = 0
        ConnectedBrowsersSignOut.closeAll = { calls += 1 }

        ConnectedBrowsersSignOut.isAvailable = { true }
        ConnectedBrowsersSignOut.hasSession = { false }
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        #expect(calls == 0, "con la sesión ya soltada no hay token: por eso va antes")

        ConnectedBrowsersSignOut.isAvailable = { false }
        ConnectedBrowsersSignOut.hasSession = { true }
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        #expect(calls == 0)

        ConnectedBrowsersSignOut.isAvailable = { true }
        await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()
        #expect(calls == 1, "control: con sesión y web, pide")
    }

    // MARK: - Cableado: antes de soltar las credenciales, en cada cierre

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // LoteNocturno20261220
            .deletingLastPathComponent()   // YalaTests
            .deletingLastPathComponent()   // repo
    }

    @Test("cada `CloudAuthService.shared.signOut()` del cierre va justo detrás del cierre de las sesiones web")
    func everySignOut_isPrecededByTheWebClose() throws {
        let src = try String(contentsOf: Self.repoRoot.appendingPathComponent(
            "Yala/Services/CloudSync/CloudSessionSignOut.swift"), encoding: .utf8)
        #expect(src.count > 10_000, "¿se movió o se vació el fichero?")
        let lines = src.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        var signOuts = 0
        for (index, line) in lines.enumerated()
        where !line.hasPrefix("//") && line.contains("await CloudAuthService.shared.signOut()") {
            signOuts += 1
            let previous = lines[..<index].last { !$0.isEmpty && !$0.hasPrefix("//") }
            #expect(previous?.hasPrefix("await ConnectedBrowsersSignOut.closeWebSessionsBestEffort()") == true, """
                La línea \(index + 1) suelta la sesión sin cerrar antes las sesiones de Yala web: «\(line)». Después de \
                soltarla ya no hay token con el que pedirlo.
                """)
        }
        #expect(signOuts == 6, "los seis cierres de `CloudSessionSignOut` (control del instrumento): \(signOuts)")
    }
}
