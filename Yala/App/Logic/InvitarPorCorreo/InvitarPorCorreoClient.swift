//
//  InvitarPorCorreoClient.swift
//  Yala
//
//  `POST /groups/invite-email` (YAL-40): Yala manda el correo con el enlace de invitación de siempre. La ruta va por
//  `requireUserAndAttest`, así que lleva App Attest como `GroupsMembershipClient`. Sin reintento propio: un correo que
//  quizá salió no se repite solo.
//

import Foundation

enum InvitarPorCorreoError: Error, Equatable {
    case sinConexion
    case limite(quedan: Int)
    case sinPermiso
    case noDisponible
}

struct InvitarPorCorreoResultado: Equatable, Decodable {
    /// Los que salieron.
    let sent: [String]
    /// Los que el proveedor de correo no aceptó. El servidor no mira si alguno tiene cuenta.
    let failed: [String]
}

@MainActor
final class InvitarPorCorreoClient {
    private let baseURL: URL
    private let tokenProvider: @MainActor () async -> String?
    private let canRenewSession: @MainActor () -> Bool
    private let attestProvider: @MainActor () async -> String?
    private let urlSession: SyncHTTPSession

    /// `attestProvider` no tiene valor por defecto: sin él, producción contesta 401.
    init(
        baseURL: URL = ProxyConfig.baseURL,
        tokenProvider: @escaping @MainActor () async -> String? = { await CloudAuthService.shared.accessToken() },
        canRenewSession: @escaping @MainActor () -> Bool = { CloudAuthService.shared.canRenewSession },
        attestProvider: @escaping @MainActor () async -> String?,
        urlSession: SyncHTTPSession = URLSession.shared
    ) {
        self.baseURL = baseURL
        self.tokenProvider = tokenProvider
        self.canRenewSession = canRenewSession
        self.attestProvider = attestProvider
        self.urlSession = urlSession
    }

    func enviar(groupID: String, correos: [String], idioma: String) async throws -> InvitarPorCorreoResultado {
        guard let token = await tokenProvider(), !token.isEmpty else {
            // La sesión guardada que no se renueva es casi siempre la red (mismo criterio que `GroupsMembershipClient`).
            guard canRenewSession() else { throw GroupsRPCError.sessionExpired }
            throw InvitarPorCorreoError.sinConexion
        }
        var request = URLRequest(url: baseURL.appendingPathComponent("groups/invite-email"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let attest = await attestProvider(), !attest.isEmpty {
            request.setValue("Bearer \(attest)", forHTTPHeaderField: "X-Yala-Attest-Session")
        }
        request.httpBody = try JSONSerialization.data(
            withJSONObject: ["group_id": groupID, "emails": correos, "language": idioma], options: [.sortedKeys])

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let error as URLError where Self.esFaltaDeRed(error.code) {
            throw InvitarPorCorreoError.sinConexion
        } catch {
            throw InvitarPorCorreoError.noDisponible
        }
        guard let http = response as? HTTPURLResponse else { throw InvitarPorCorreoError.noDisponible }

        switch http.statusCode {
        case 200:
            GroupsAttestStreakStore.recordAcceptance()
            do {
                return try JSONDecoder().decode(InvitarPorCorreoResultado.self, from: data)
            } catch {
                #if DEBUG
                print("InvitarPorCorreoClient: Error: \(error)")
                #endif
                throw InvitarPorCorreoError.noDisponible
            }
        case 401 where GatewayErrorEnvelope.isAttestRequired(data):
            AttestSessionProvider.reportRejected(sentIn: request)
            GroupsSyncBreadcrumb.groupsAttestRequired(edge: "invite-email")
            GroupsAttestStreakStore.recordRejection()
            throw GroupsRPCError.transient(status: 401)
        case 401:
            throw GroupsRPCError.sessionExpired
        case 403 where Self.codigo(data) == "yala_invite_not_allowed":
            throw InvitarPorCorreoError.sinPermiso
        case 429 where Self.codigo(data) == "yala_quota_daily":
            let quedan = http.value(forHTTPHeaderField: "X-Yala-Remaining").flatMap(Int.init) ?? 0
            throw InvitarPorCorreoError.limite(quedan: max(0, quedan))
        default:
            throw InvitarPorCorreoError.noDisponible
        }
    }

    /// El `error.type` del sobre de error del gateway, o `nil` si el cuerpo no es suyo.
    private static func codigo(_ data: Data) -> String? {
        do {
            return try JSONDecoder().decode(GatewayErrorEnvelope.self, from: data).error?.type
        } catch {
            return nil
        }
    }

    private static func esFaltaDeRed(_ code: URLError.Code) -> Bool {
        [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost,
         .dnsLookupFailed].contains(code)
    }
}
