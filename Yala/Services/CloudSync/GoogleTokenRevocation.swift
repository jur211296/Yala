//
//  GoogleTokenRevocation.swift
//  Yala
//
//  Revocación del grant OAuth de Google al ELIMINAR la cuenta (sesión 3 del brief congelado
//  BRIEF-GOOGLE-SIGNIN-V1, decisión owner #4) — espejo estructural de `SIWATokenRevocation` (paso 4a).
//  Guideline 5.1.1(v) formalmente solo exige el revoke de SIWA; Google entra por la frase "credentials
//  or tokens off of the device" + simetría ante App Review. A diferencia de SIWA no hay canje ni Worker:
//  el SDK GoogleSignIn custodia sus propios tokens y `GIDSignIn.disconnect()` revoca el grant COMPLETO
//  (y firma out) en un solo paso — el par custodiado (`GoogleUserPairStore`, sesión 1) solo aporta el
//  MATCH, no el token.
//
//  MATCH DOBLE (§0 del plan — endurece el molde B1, que matchea solo por appleUserID):
//    (1) `pair.sub == currentSub` — el par es de ESTA cuenta Supabase (la que se está borrando). Cierra
//        el hazard cross-cuenta M1: un par residual del DUEÑO bajo la secundaria jamás revoca al dueño.
//    (2) `sdkUserID == pair.googleUserID` — la sesión del SDK es DEL MISMO humano que el par. Cierra el
//        hazard que el sub NO cubre: tras un sign-out de A, el `signIn` del SDK de B puede TRIUNFAR con
//        el exchange de Supabase FALLIDO (el catch re-lanza sin deshacer la sesión SDK) ⇒ sesión SDK =
//        B, par = A. Si A borra su cuenta después, `disconnect()` sin este match revocaría el grant de B.
//  Cualquier mismatch ⇒ no-op SIN disconnect y SIN limpiar el par.
//
//  Contrato best-effort INTACTO (molde B1): jamás lanza ni bloquea el borrado. El par NO se limpia en
//  skip/fallo (retry posible vía `.failed(.localClose)` del borrado — mismo matiz que SIWA); solo el
//  disconnect exitoso lo limpia. Ciclo de vida del par: sobrevive el sign-out normal (credencial del
//  PROVIDER, no de la sesión — verificado 2026-07-16: `CloudSessionSignOut` no toca
//  `GoogleUserPairStore`/`com.yala.cloudauth`); re-sign-in lo
//  sobreescribe (clear-before-write). Residual documentado (D1 del plan de sesión 1): post-reinstalación
//  no hay sesión SDK restaurable ⇒ skip `no-sdk-session` — el grant queda vivo pero el token es inerte.
//
//  TOKEN GUARDADO (lote «Cuenta y gateway 2.3», decisión de Jürgen del 2026-10-26: «revocar por el token
//  guardado»). Quien crea su cuenta con la credencial de Google reusada (vb1f) nace SIN sesión del SDK: la
//  pantalla de entrar soltó la del intento con `GIDSignIn.signOut()`. Para ese caso, y para la reinstalación,
//  el refresh token de Google del inicio interactivo se guarda junto al par (`GoogleRevocationTokenStore`,
//  mismo Keychain y accesibilidad) y, sin sesión del SDK, se revoca con él en el endpoint de Google
//  (`revokeAtGoogle`). Revocar el refresh token retira el permiso entero. Solo actúa con la entrada atada al
//  MISMO par (googleUserID y sub): el match doble sigue mandando. El token jamás sale a un log ni a la URL.
//

import Foundation
import GoogleSignIn

@MainActor
enum GoogleTokenRevocation {

    /// Tope del revoke best-effort (offline → se abandona sin limpiar el par; un retry del borrado —
    /// idempotente — lo reintenta; en el peor caso el grant queda vivo con token inerte, jamás filtrado).
    static let revokeTimeout: Duration = .seconds(4)

    /// Dependencias inyectables (molde `SIWATokenRevocation.Dependencies` — tests sin singleton).
    struct Dependencies {
        var readPair: @MainActor () -> GoogleUserPairStore.Pair?
        /// `sub` de la sesión Supabase VIGENTE (match #1). En el paso 4b del borrado la sesión sigue
        /// viva (el JWT no muere con el HARD DELETE — verificación stateless).
        var currentSub: @MainActor () -> String?
        /// `userID` del usuario del SDK: `currentUser`, o el restaurado si `hasPreviousSignIn()` — el
        /// restore refresca tokens si expiraron (VA A RED, por eso corre DENTRO del tope de 4s).
        var sdkUserID: @MainActor () async -> String?
        /// `disconnect()` del SDK (revoca el grant OAuth completo y firma out) → `true` solo si no lanzó.
        var disconnect: @MainActor () async -> Bool
        var clearPair: @MainActor () -> Void
        /// El refresh token guardado con el par (lote «Cuenta y gateway 2.3»). Por defecto, ninguno: así los
        /// tests que no lo nombran siguen describiendo el teléfono sin token guardado. Un Keychain que no se deja
        /// leer es `.unreadable`, nunca `.absent`: leído como «no hay», el token se perdería con la purga del borrado.
        var readStoredToken: @MainActor () -> GoogleRevocationTokenStore.Read = { .absent }
        /// Revoca ese token en Google → `true` solo con 200.
        var revokeStoredToken: @MainActor (String) async -> Bool = { _ in false }
        var clearStoredToken: @MainActor () -> Void = {}

        nonisolated static let live = Dependencies(
            readPair: { GoogleUserPairStore().read() },
            currentSub: { CloudAuthService.shared.currentUserID },
            sdkUserID: {
                if let userID = GIDSignIn.sharedInstance.currentUser?.userID {
                    return userID
                }
                guard GIDSignIn.sharedInstance.hasPreviousSignIn() else { return nil }
                do {
                    // Restaura (y deja como `currentUser`, sobre el que opera `disconnect()`) la sesión
                    // SDK persistida. Firma verificada contra GIDSignIn.h 9.2.0.
                    return try await GIDSignIn.sharedInstance.restorePreviousSignIn().userID
                } catch {
                    // Traducción EXPLÍCITA fallo→nil del contrato best-effort (no un silenciamiento):
                    // sin sesión restaurable el flujo hace skip documentado (`no-sdk-session`).
                    #if DEBUG
                    print("GoogleTokenRevocation: restorePreviousSignIn falló: \(error)")
                    #endif
                    return nil
                }
            },
            disconnect: {
                do {
                    try await GIDSignIn.sharedInstance.disconnect()
                    return true
                } catch {
                    #if DEBUG
                    print("GoogleTokenRevocation: disconnect falló: \(error)")
                    #endif
                    return false
                }
            },
            clearPair: { GoogleUserPairStore().clear() },
            readStoredToken: { GoogleRevocationTokenStore().read() },
            revokeStoredToken: { await GoogleTokenRevocation.revokeAtGoogle($0) },
            clearStoredToken: { GoogleRevocationTokenStore().clear() }
        )
    }

    /// Revoca el grant OAuth de Google si aplica (paso 4b del borrado, tras el 4a de SIWA). Best-effort
    /// por diseño — JAMÁS lanza ni bloquea el borrado de cuenta hacia el caller.
    static func revokeIfNeeded() async {
        await revokeIfNeeded(deps: .live)
    }

    /// Cuerpo testeable con deps inyectadas.
    static func revokeIfNeeded(deps: Dependencies) async {
        guard let pair = deps.readPair() else {
            // Sin par custodiado: sesión previa al capture, capture saltado (googlePairCaptureSkipped)
            // o cuenta que jamás firmó con Google (el caso masivo — el 4b tiene skip natural).
            CloudSyncBreadcrumb.googleRevokeSkipped(reason: "no-pair")
            return
        }

        // Match #1 (§0): el par debe ser de ESTA cuenta Supabase. Par de OTRA cuenta (p.ej. residuo del
        // dueño bajo la secundaria M1) → no-op SIN disconnect y SIN limpiar (sigue válido para su dueño).
        guard let currentSub = deps.currentSub(), currentSub == pair.sub else {
            CloudSyncBreadcrumb.googleRevokeSkipped(reason: "stale-pair")
            return
        }

        // Carrera (sdkUserID [posible restore con red] + disconnect) vs timeout 4s — molde EXACTO de
        // `SIWATokenRevocation.revokeIfNeeded`. AJUSTE A2 del /review-plan: el enum distingue skip ≠
        // fallo — un skip es estado legítimo (sin canario, sin limpiar); solo `.failed` (disconnect
        // rechazado o timeout) dispara el canario.
        let result: RevokeRace = await withTaskGroup(of: RevokeRace.self) { group in
            group.addTask { @MainActor in
                guard let sdkUserID = await deps.sdkUserID() else {
                    // Sin sesión del SDK (alta con la credencial reusada, reinstalación): el token guardado, solo
                    // si es del MISMO par. Una entrada de otro par no revoca nada (match doble, como el SDK).
                    switch deps.readStoredToken() {
                    case .absent:
                        return .skippedNoSDKSession
                    case .unreadable:
                        return .storedTokenUnreadable
                    case .entry(let stored):
                        guard stored.googleUserID == pair.googleUserID, stored.sub == pair.sub else {
                            return .skippedNoSDKSession
                        }
                        return await deps.revokeStoredToken(stored.token) ? .revokedWithStoredToken : .failedStoredToken
                    }
                }
                // Match #2 (§0): la sesión SDK debe ser DEL MISMO humano que el par — JAMÁS disconnect
                // sobre la sesión de otro (revocaría SU grant, no el de la cuenta que se borra).
                guard sdkUserID == pair.googleUserID else { return .skippedStaleSDKSession }
                // AJUSTE A3: si el disconnect falla tras un restore EXITOSO, la sesión SDK restaurada
                // (de la cuenta ya borrada) no queda huérfana — la barre el paso 4c del borrado (cierre
                // local → `CloudAuthService.signOut()` → `GIDSignIn.signOut()` local).
                return await deps.disconnect() ? .disconnected : .failed
            }
            group.addTask {
                try? await Task.sleep(for: revokeTimeout)
                return .failed
            }
            let first = await group.next() ?? .failed
            group.cancelAll()
            return first
        }

        switch result {
        case .disconnected, .revokedWithStoredToken:
            // Éxito → el par y su token mueren con la cuenta (NO limpiar en fallo: quedan para un retry).
            deps.clearPair()
            deps.clearStoredToken()
            CloudSyncBreadcrumb.googleDisconnected()
        case .failedStoredToken:
            CloudSyncBreadcrumb.googleRevokeFailed(reason: "stored-token")
            MetricsService.googleRevokeFailed(reason: "stored-token")
        case .storedTokenUnreadable:
            // El Keychain no dejó leer el token: es un fallo, no «no hay token» (revisor del lote, ítem
            // `lectura-fallida-no-es-vacio`). Nada se limpia: un reintento del borrado vuelve a probar.
            CloudSyncBreadcrumb.googleRevokeFailed(reason: "stored-token-unreadable")
            MetricsService.googleRevokeFailed(reason: "stored-token-unreadable")
        case .skippedNoSDKSession:
            // Post-reinstalación / SDK sin sesión persistida: grant vivo pero token inerte (residual
            // documentado). Estado legítimo — sin canario, sin limpiar.
            CloudSyncBreadcrumb.googleRevokeSkipped(reason: "no-sdk-session")
        case .skippedStaleSDKSession:
            CloudSyncBreadcrumb.googleRevokeSkipped(reason: "stale-sdk-session")
        case .failed:
            // Rechazo del SDK o timeout — colapsados en un solo reason (la carrera no los distingue;
            // paridad con SIWA, que colapsa ambos en `revoke`).
            CloudSyncBreadcrumb.googleRevokeFailed(reason: "disconnect")
            MetricsService.googleRevokeFailed(reason: "disconnect")
        }
    }

    /// Resultado interno de la carrera (AJUSTE A2): skip ≠ fallo — los skips son estados legítimos que
    /// JAMÁS disparan el canario; `.failed` = disconnect rechazado o timeout.
    private enum RevokeRace: Sendable {
        case skippedNoSDKSession
        case skippedStaleSDKSession
        case disconnected
        case revokedWithStoredToken
        case failedStoredToken  // Google rechazó el token guardado
        case storedTokenUnreadable  // el Keychain no dejó leerlo
        case failed  // disconnect rechazado / timeout
    }

    // MARK: - Revocación con el token guardado

    /// Endpoint de revocación de Google (OAuth 2.0). Revocar un refresh token retira el permiso entero.
    nonisolated static let revokeEndpoint = URL(string: "https://oauth2.googleapis.com/revoke")

    /// La petición de revocación. El token va en el CUERPO (`application/x-www-form-urlencoded`), nunca en la URL:
    /// una query acaba en logs de proxies y en el historial de `URLSession`.
    nonisolated static func revokeRequest(token: String) -> URLRequest? {
        guard let endpoint = revokeEndpoint else { return nil }
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let encoded = token.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("token=\(encoded)".utf8)
        return request
    }

    /// Revoca `token` en Google. `true` solo con 200. Sin logs del token, tampoco en DEBUG.
    static func revokeAtGoogle(_ token: String, session: URLSession = .shared) async -> Bool {
        guard let request = revokeRequest(token: token) else { return false }
        do {
            let (_, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            #if DEBUG
            print("GoogleTokenRevocation: revoke con el token guardado → HTTP \(status)")
            #endif
            return status == 200
        } catch {
            #if DEBUG
            print("GoogleTokenRevocation: revoke con el token guardado falló: \(type(of: error))")
            #endif
            return false
        }
    }
}

/// **El refresh token de Google con que se revoca el permiso sin sesión del SDK** (lote «Cuenta y gateway 2.3»).
/// Keychain propio de auth (`com.yala.cloudauth`, AfterFirstUnlockThisDeviceOnly — `CloudAuthKeychainStorage`), atado
/// al par (googleUserID, sub) que lo produjo. Lo escribe `CloudAuthService` en el MISMO punto que el par, con
/// clear-before-write (molde `GoogleUserPairStore`): todo estado intermedio es vacío o una entrada completa del mismo
/// inicio de sesión. Lo borra la revocación que sale bien.
nonisolated struct GoogleRevocationTokenStore {

    static let tokenKey = "cloudauth.googleRevokeToken"
    static let userIDKey = "cloudauth.googleRevokeToken.googleUserID"
    static let subKey = "cloudauth.googleRevokeToken.sub"

    struct Entry: Equatable {
        let token: String
        let googleUserID: String
        let sub: String
    }

    /// Lo que dio la lectura. `unreadable` (el Keychain lanzó) no es `absent`: quien decide algo con el token lo
    /// trata como fallo.
    enum Read: Equatable {
        case absent
        case entry(Entry)
        case unreadable
    }

    private let storage: CloudAuthKeychainStorage

    init(storage: CloudAuthKeychainStorage = CloudAuthKeychainStorage()) {
        self.storage = storage
    }

    /// La entrada completa; `.absent` si falta cualquiera de las tres keys (una entrada a medias por un kill entre
    /// escrituras); `.unreadable` si el Keychain falla al leer.
    func read() -> Read {
        do {
            guard
                let tokenData = try storage.retrieve(key: Self.tokenKey),
                let userData = try storage.retrieve(key: Self.userIDKey),
                let subData = try storage.retrieve(key: Self.subKey),
                let token = String(data: tokenData, encoding: .utf8), !token.isEmpty,
                let user = String(data: userData, encoding: .utf8), !user.isEmpty,
                let sub = String(data: subData, encoding: .utf8), !sub.isEmpty
            else { return .absent }
            return .entry(Entry(token: token, googleUserID: user, sub: sub))
        } catch {
            #if DEBUG
            print("GoogleRevocationTokenStore.read: \(type(of: error))")
            #endif
            return .unreadable
        }
    }

    /// Clear de la entrada previa y luego token → user → sub. Lanza si el Keychain falla al escribir.
    func write(_ entry: Entry) throws {
        clear()
        try storage.store(key: Self.tokenKey, value: Data(entry.token.utf8))
        try storage.store(key: Self.userIDKey, value: Data(entry.googleUserID.utf8))
        try storage.store(key: Self.subKey, value: Data(entry.sub.utf8))
    }

    /// Borra las tres keys. Best-effort (itemNotFound es éxito en el storage).
    func clear() {
        for key in [Self.tokenKey, Self.userIDKey, Self.subKey] {
            do {
                try storage.remove(key: key)
            } catch {
                #if DEBUG
                print("GoogleRevocationTokenStore.clear: \(type(of: error))")
                #endif
            }
        }
    }
}
