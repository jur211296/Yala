//
//  RenovacionUnicaDeSesionTests.swift
//  YalaTests
//
//  Lote de estabilidad 2.3.1, punto 2. Una vez, tras cerrar Yala Dev a la fuerza mientras subía muchos cambios, la app
//  volvió con la sesión de la nube cerrada. La hipótesis más probable del ticket
//  `2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza`: dos renovaciones forzadas a la vez mandan el MISMO refresh token,
//  el servidor rota el token y rechaza el segundo canje con `refresh_token_already_used`, y el SDK resuelve ese rechazo
//  borrando la sesión guardada (`SupabaseSessionRenewalContractTests.terminalRejection_removesTheStoredSession`).
//
//  Aquí se prueba contra el `AuthClient` real, con un servidor falso que rota el token:
//   · que la cola única (`SessionRenewalSingleFlight`) junta dos renovaciones a la vez en un solo canje y la sesión sigue;
//   · que el SDK (2.50) ya lo hace por dentro sin la cola: medido aquí, y fijado como contrato;
//   · que la cola se suelta al terminar, y la siguiente renovación canjea el token ya rotado;
//   · el cableado: `forceRefreshAccessToken` pasa por la cola, y los cierres de Apple dicen quién los pidió.
//

import Auth
import Foundation
import Testing

@testable import Yala

@Suite("Estabilidad 2.3.1 · una sola renovación de sesión a la vez", .serialized)
@MainActor
struct RenovacionUnicaDeSesionTests {

    /// Almacén en memoria: el Keychain del simulador no se toca.
    final class MemoryStorage: AuthLocalStorage, @unchecked Sendable {
        private let lock = NSLock()
        private var values: [String: Data] = [:]

        func store(key: String, value: Data) throws { lock.withLock { values[key] = value } }
        func retrieve(key: String) throws -> Data? { lock.withLock { values[key] } }
        func remove(key: String) throws { lock.withLock { values[key] = nil } }
    }

    /// Servidor de auth que ROTA el refresh token, como Supabase: cada canje válido emite uno nuevo y el viejo deja de
    /// servir. Reusar uno viejo contesta 400 `refresh_token_already_used`. Cada respuesta tarda 50 ms, para que dos
    /// canjes lanzados a la vez estén en vuelo juntos.
    final class RotatingAuthServer: @unchecked Sendable {
        private let lock = NSLock()
        private var valid = "rt-0"
        private var issued = 0
        private var exchanges: [String] = []

        /// Los refresh tokens que llegaron, en orden (reintentos del SDK incluidos).
        var received: [String] { lock.withLock { exchanges } }

        func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
            guard let url = request.url else { throw URLError(.badURL) }
            let sent = Self.refreshToken(in: request)
            try await Task.sleep(for: .milliseconds(50))
            let next: String? = lock.withLock {
                exchanges.append(sent ?? "")
                guard sent == valid else { return nil }
                issued += 1
                valid = "rt-\(issued)"
                return valid
            }
            guard let next else {
                return (Data(#"{"code":"refresh_token_already_used","message":"Invalid Refresh Token: Already Used"}"#.utf8),
                        try Self.response(url, status: 400))
            }
            return (Self.sessionJSON(refreshToken: next), try Self.response(url, status: 200))
        }

        private static func refreshToken(in request: URLRequest) -> String? {
            guard let body = request.httpBody else { return nil }
            do {
                let json = try JSONSerialization.jsonObject(with: body) as? [String: Any]
                return json?["refresh_token"] as? String
            } catch {
                return nil  // cuerpo ilegible: el servidor lo trata como token que no casa (400)
            }
        }

        private static func response(_ url: URL, status: Int) throws -> HTTPURLResponse {
            guard let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "X-Supabase-Api-Version": "2024-01-01"])
            else { throw URLError(.badServerResponse) }
            return response
        }

        /// Una sesión vigente (caduca en 2100) con el refresh token recién emitido.
        private static func sessionJSON(refreshToken: String) -> Data {
            Data("""
                {"access_token":"at-\(refreshToken)","token_type":"bearer","expires_in":3600,"expires_at":4102444800,\
                "refresh_token":"\(refreshToken)","user":{"id":"7b5d3c8e-2f41-4c6a-9e0b-1a2b3c4d5e6f",\
                "aud":"authenticated","created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-01T00:00:00Z"}}
                """.utf8)
        }
    }

    /// Un `AuthClient` con una sesión guardada por el propio SDK tras un primer canje (`rt-0` → `rt-1`).
    private func clientWithSession() async throws -> (AuthClient, RotatingAuthServer) {
        let server = RotatingAuthServer()
        let url = try #require(URL(string: "https://auth.invalid/auth/v1"))
        let client = AuthClient(configuration: AuthClient.Configuration(
            url: url,
            localStorage: MemoryStorage(),
            fetch: { try await server.respond(to: $0) },
            autoRefreshToken: false))
        _ = try await client.refreshSession(refreshToken: "rt-0")
        try #require(client.currentSession?.refreshToken == "rt-1", "el alta no dejó la sesión guardada")
        return (client, server)
    }

    /// Lo que hace `forceRefreshAccessToken` dentro de la cola.
    private func renew(_ client: AuthClient) async -> String? {
        do {
            return try await client.refreshSession().accessToken
        } catch {
            return nil
        }
    }

    @Test("Dos renovaciones a la vez canjean el token una sola vez y la sesión sigue")
    func dosRenovacionesALaVez_unSoloCanje() async throws {
        let (client, server) = try await clientWithSession()
        let cola = SessionRenewalSingleFlight()

        async let primera = cola.run { await self.renew(client) }
        async let segunda = cola.run { await self.renew(client) }
        let (a, b) = await (primera, segunda)

        #expect(server.received == ["rt-0", "rt-1"], "La segunda renovación mandó otro canje: \(server.received)")
        #expect(a == "at-rt-2")
        #expect(b == a, "La que esperó no recibió el token de la renovación en vuelo.")
        #expect(client.currentSession?.refreshToken == "rt-2", "La sesión guardada se perdió o no rotó.")
    }

    /// Medido el 2026-12-06 con supabase-swift 2.50: el SDK ya junta por dentro dos `refreshSession()` a la vez en un
    /// solo canje. La carrera de la hipótesis 1 no sale de dos renovaciones del mismo proceso; la cola de
    /// `CloudAuthService` queda como red si una versión nueva del SDK deja de hacerlo, y este caso avisa cuando pase.
    @Test("Contrato del SDK: sin la cola, dos renovaciones a la vez ya hacen un solo canje")
    func sdk_juntaLasRenovacionesALaVez() async throws {
        let (client, server) = try await clientWithSession()

        async let primera = renew(client)
        async let segunda = renew(client)
        let (a, b) = await (primera, segunda)

        #expect(server.received == ["rt-0", "rt-1"], """
            El SDK mandó dos canjes con el mismo token (\(server.received)): ya no junta las renovaciones a la vez. La cola \
            de `forceRefreshAccessToken` cubre ese camino; revisa `accessToken()` y cualquier otro que renueve.
            """)
        #expect(a == "at-rt-2" && b == "at-rt-2")
        #expect(client.currentSession?.refreshToken == "rt-2")
    }

    @Test("La cola se suelta al terminar: la renovación siguiente canjea el token ya rotado")
    func renovacionSiguiente_canjeaDeNuevo() async throws {
        let (client, server) = try await clientWithSession()
        let cola = SessionRenewalSingleFlight()

        let primera = await cola.run { await self.renew(client) }
        let segunda = await cola.run { await self.renew(client) }

        #expect(primera == "at-rt-2")
        #expect(segunda == "at-rt-3", "La cola devolvió el resultado viejo en vez de renovar otra vez.")
        #expect(server.received == ["rt-0", "rt-1", "rt-2"])
        #expect(client.currentSession != nil)
    }

    /// El caso que discrimina la cola por sí sola: con el `AuthClient` real el SDK ya junta los canjes, así que el caso de
    /// arriba seguiría verde sin ella. Aquí la renovación es un contador.
    @Test("La cola arranca una sola renovación aunque lleguen dos a la vez")
    func cola_unaSolaRenovacion() async {
        let cola = SessionRenewalSingleFlight()
        var llamadas = 0
        let renovar: @MainActor () async -> String? = {
            llamadas += 1
            let mia = llamadas
            do { try await Task.sleep(for: .milliseconds(20)) } catch { return nil }
            return "token-\(mia)"
        }

        async let primera = cola.run(renovar)
        async let segunda = cola.run(renovar)
        let (a, b) = await (primera, segunda)

        #expect(llamadas == 1, "La cola dejó arrancar \(llamadas) renovaciones a la vez.")
        #expect(a == "token-1" && b == "token-1")
    }

    @Test("Una renovación fallida también suelta la cola")
    func renovacionFallida_sueltaLaCola() async throws {
        let cola = SessionRenewalSingleFlight()
        var llamadas = 0

        let fallida = await cola.run { llamadas += 1; return nil }
        let siguiente = await cola.run { llamadas += 1; return "nuevo" }

        #expect(fallida == nil)
        #expect(siguiente == "nuevo")
        #expect(llamadas == 2)
    }

    // MARK: - Cableado (source-scan)

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // Estabilidad231/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
    }

    /// Código sin líneas de comentario.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func body(of signature: String, in path: String) throws -> String {
        let source = try code(path)
        guard let start = source.range(of: signature) else {
            Issue.record("`\(signature)` desapareció o se renombró en \(path)")
            return ""
        }
        let tail = source[start.lowerBound...]
        guard let end = tail.range(of: "\n    }\n") else { return String(tail) }
        return String(tail[..<end.upperBound])
    }

    private static let authPath = "Yala/Services/CloudSync/CloudAuthService.swift"

    @Test("`forceRefreshAccessToken` canjea solo dentro de la cola única")
    func forceRefresh_pasaPorLaCola() throws {
        let body = try Self.body(of: "func forceRefreshAccessToken() async -> String? {", in: Self.authPath)
        let cola = try #require(body.range(of: "return await forcedRenewal.run {"), "ya no pasa por la cola única")
        let canje = try #require(body.range(of: "try await client.refreshSession()"))
        #expect(cola.lowerBound < canje.lowerBound, "el canje está fuera de la cola")
        #expect(body.components(separatedBy: "client.refreshSession(").count - 1 == 1)
        #expect(body.contains("CloudAuthRenewalBreadcrumb.forcedRenewalFailed("), "el fallo no deja rastro con su código")
    }

    @Test("El rastro del cierre lleva quién lo pidió, y los cierres de Apple lo dicen")
    func cierres_dicenQuienLosPidio() throws {
        let signOut = try Self.body(of: "func signOut(returningToPreviousAccount: Bool = false) async -> Bool {",
                                    in: Self.authPath)
        #expect(signOut.contains("CloudSyncBreadcrumb.authSignedOut(reason: Self.signOutReason)"))
        #expect(!signOut.contains(#"authSignedOut(reason: "user")"#), "el motivo vuelve a ser fijo")

        let check = try Self.body(of: "func refreshCredentialStateIfNeeded() async {", in: Self.authPath)
        #expect(check.contains(#"$signOutReason.withValue("apple-credential-revoked")"#))
        #expect(check.contains(#"$signOutReason.withValue("apple-credential-not-found")"#))
        let observer = try Self.body(of: "private func registerRevocationObserverIfNeeded() {", in: Self.authPath)
        #expect(observer.contains(#"$signOutReason.withValue("apple-revocation-notice")"#))
    }

    @Test("Sin motivo, el cierre se apunta como «user»")
    func motivoPorDefecto_esUser() {
        #expect(CloudAuthService.signOutReason == "user")
    }
}
