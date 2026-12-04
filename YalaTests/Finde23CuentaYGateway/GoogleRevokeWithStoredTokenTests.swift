//
//  GoogleRevokeWithStoredTokenTests.swift
//  YalaTests / Finde23CuentaYGateway
//
//  Lote «Cuenta y gateway 2.3», punto 7 (decisión de Jürgen del 2026-10-26: «revocar por el token guardado»).
//  Quien crea su cuenta con la credencial de Google reusada nace sin sesión del SDK, y al borrar la cuenta la
//  revocación hacía el skip `no-sdk-session`: el permiso de Google quedaba vivo. Ahora, sin sesión del SDK, se
//  revoca con el refresh token guardado junto al par, solo si es del MISMO par.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Finde 2.3 · revocar Google con el token guardado")
struct GoogleRevokeWithStoredTokenTests {

    final class Ctrl {
        var events: [String] = []
        var pair: GoogleUserPairStore.Pair? = .init(googleUserID: "google-A", sub: "sub-a")
        var currentSub: String? = "sub-a"
        var sdkUserID: String?
        var stored: GoogleRevocationTokenStore.Entry?
        var unreadable = false
        var revokedTokens: [String] = []
        var revokeSucceeds = true
    }

    private func makeDeps(_ c: Ctrl) -> GoogleTokenRevocation.Dependencies {
        GoogleTokenRevocation.Dependencies(
            readPair: { c.events.append("read"); return c.pair },
            currentSub: { c.currentSub },
            sdkUserID: { c.events.append("sdk"); return c.sdkUserID },
            disconnect: { c.events.append("disconnect"); return true },
            clearPair: { c.events.append("clearPair") },
            readStoredToken: {
                c.events.append("readToken")
                if c.unreadable { return .unreadable }
                return c.stored.map { .entry($0) } ?? .absent
            },
            revokeStoredToken: { token in
                c.events.append("revokeToken")
                c.revokedTokens.append(token)
                return c.revokeSucceeds
            },
            clearStoredToken: { c.events.append("clearToken") }
        )
    }

    // MARK: - Sin sesión del SDK

    /// El caso del ticket: alta con la credencial reusada (o reinstalación), token guardado del mismo par.
    @Test func noSDKSession_storedTokenOfSamePair_revokesWithIt_andClearsBoth() async {
        let c = Ctrl()
        c.stored = .init(token: "1//refresh-A", googleUserID: "google-A", sub: "sub-a")

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.revokedTokens == ["1//refresh-A"])
        #expect(c.events == ["read", "sdk", "readToken", "revokeToken", "clearPair", "clearToken"])
        #expect(!c.events.contains("disconnect"))
    }

    /// Control: sin token guardado sigue el skip de siempre, sin limpiar nada.
    @Test func noSDKSession_noStoredToken_skipsAsBefore() async {
        let c = Ctrl()

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.events == ["read", "sdk", "readToken"])
        #expect(c.revokedTokens.isEmpty)
    }

    /// El match doble manda también aquí: un token de otro humano de Google o de otra cuenta de Yala no se usa.
    @Test func noSDKSession_storedTokenOfAnotherPair_isNeverUsed() async {
        for other in [
            GoogleRevocationTokenStore.Entry(token: "t", googleUserID: "google-B", sub: "sub-a"),
            GoogleRevocationTokenStore.Entry(token: "t", googleUserID: "google-A", sub: "sub-b"),
        ] {
            let c = Ctrl()
            c.stored = other
            await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))
            #expect(c.revokedTokens.isEmpty)
            #expect(!c.events.contains("clearPair"))
            #expect(!c.events.contains("clearToken"))
        }
    }

    /// El Keychain no deja leer el token: es un fallo, no «no hay token» (revisor del lote). Nada se revoca ni se
    /// limpia, para que un reintento del borrado vuelva a probar.
    @Test func noSDKSession_unreadableKeychain_isAFailure_notASkip() async throws {
        let c = Ctrl()
        c.unreadable = true

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.events == ["read", "sdk", "readToken"])
        #expect(c.revokedTokens.isEmpty)
        // Lo que lo separa del skip es la rama: se fija en el código (el rastro no tiene sink en los tests).
        let source = try FindeSource.read("Yala/Services/CloudSync/GoogleTokenRevocation.swift")
        #expect(source.contains("case .unreadable:\n                        return .storedTokenUnreadable"))
        #expect(source.contains("googleRevokeFailed(reason: \"stored-token-unreadable\")"))
    }

    /// Google rechaza el token: nada se limpia, para que un reintento del borrado vuelva a probar.
    @Test func noSDKSession_revokeRejected_keepsPairAndToken() async {
        let c = Ctrl()
        c.stored = .init(token: "1//refresh-A", googleUserID: "google-A", sub: "sub-a")
        c.revokeSucceeds = false

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.revokedTokens == ["1//refresh-A"])
        #expect(!c.events.contains("clearPair"))
        #expect(!c.events.contains("clearToken"))
    }

    // MARK: - Con sesión del SDK

    /// Con sesión del SDK del mismo humano manda el `disconnect()` de siempre; el token guardado ni se lee, y se
    /// borra con el par porque el permiso ya no existe.
    @Test func sdkSession_disconnects_andClearsTheStoredTokenToo() async {
        let c = Ctrl()
        c.sdkUserID = "google-A"
        c.stored = .init(token: "1//refresh-A", googleUserID: "google-A", sub: "sub-a")

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.events == ["read", "sdk", "disconnect", "clearPair", "clearToken"])
        #expect(c.revokedTokens.isEmpty)
    }

    /// Fuera del alcance del encargo: con la sesión del SDK de OTRO humano sigue el skip de siempre.
    @Test func staleSDKSession_staysASkip() async {
        let c = Ctrl()
        c.sdkUserID = "google-B"
        c.stored = .init(token: "1//refresh-A", googleUserID: "google-A", sub: "sub-a")

        await GoogleTokenRevocation.revokeIfNeeded(deps: makeDeps(c))

        #expect(c.revokedTokens.isEmpty)
        #expect(!c.events.contains("clearPair"))
    }

    // MARK: - La petición a Google

    @Test func revokeRequest_postsTheTokenInTheBody_neverInTheURL() throws {
        let token = "1//0gAbc+/=&x y"
        let request = try #require(GoogleTokenRevocation.revokeRequest(token: token))
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://oauth2.googleapis.com/revoke")
        #expect(request.url?.query == nil)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
        let body = try #require(request.httpBody.flatMap { String(data: $0, encoding: .utf8) })
        // Todo lo que no es seguro en un formulario va codificado: «+», «/», «=», «&» y el espacio.
        #expect(body == "token=1%2F%2F0gAbc%2B%2F%3D%26x%20y")
    }

    // MARK: - El almacén

    @Test func store_roundTrip_andHalfEntryReadsAsNone() throws {
        let storage = CloudAuthKeychainStorage(service: "test.cloudauth.\(UUID().uuidString)")
        let store = GoogleRevocationTokenStore(storage: storage)
        defer { store.clear() }

        #expect(store.read() == .absent)
        let entry = GoogleRevocationTokenStore.Entry(token: "1//t", googleUserID: "google-A", sub: "sub-a")
        try store.write(entry)
        #expect(store.read() == .entry(entry))

        // Otro inicio de sesión sobrescribe la entrada entera.
        let next = GoogleRevocationTokenStore.Entry(token: "1//u", googleUserID: "google-B", sub: "sub-b")
        try store.write(next)
        #expect(store.read() == .entry(next))

        // Una entrada a medias (kill entre escrituras) no vale nada.
        try storage.remove(key: GoogleRevocationTokenStore.subKey)
        #expect(store.read() == .absent)

        store.clear()
        #expect(try storage.retrieve(key: GoogleRevocationTokenStore.tokenKey) == nil)
    }

    // MARK: - Cableado

    /// El token se guarda donde se guarda el par, en los dos canjes (interactivo y reusado), y nunca se imprime.
    @Test func wiring_tokenTravelsWithThePair_andIsNeverLogged() throws {
        let auth = try FindeSource.read("Yala/Services/CloudSync/CloudAuthService.swift")
        #expect(auth.contains("refreshToken: result.user.refreshToken.tokenString)"))
        #expect(auth.contains("try await completeGoogleSignIn(credential, refreshToken: refreshToken)"))
        #expect(auth.contains(
            "storeRevocationToken(refreshToken, pairWritten: pairWritten, googleUserID: googleUserID, sub: currentUserID)"))
        // El guardado va DESPUÉS de escribir el par (sin par, se borra).
        let pairWrite = try #require(auth.range(of: ".write(.init(googleUserID: googleUserID, sub: sub))"))
        let tokenWrite = try #require(auth.range(of: "storeRevocationToken(refreshToken,"))
        #expect(pairWrite.lowerBound < tokenWrite.lowerBound)

        let revocation = try FindeSource.read("Yala/Services/CloudSync/GoogleTokenRevocation.swift")
        for source in [auth, revocation] {
            #expect(!source.contains("\\(token"))
            #expect(!source.contains("\\(refreshToken"))
            #expect(!source.contains("\\(stored.token"))
            #expect(!source.contains("\\(entry.token"))
        }
        #expect(revocation.contains("revokeStoredToken: { await GoogleTokenRevocation.revokeAtGoogle($0) }"))
    }
}
