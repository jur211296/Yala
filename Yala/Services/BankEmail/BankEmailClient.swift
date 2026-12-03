//
//  BankEmailClient.swift
//  Yala
//
//  Cliente HTTP del correo del banco por reenvío (2.3) contra el gateway (`gateway/src/mail/routes.ts`):
//    - `POST /mail/address`     → la dirección `auto+<código>@yalainbox.com` y la confirmación de Gmail (el código, que
//                                 Gmail ya no manda, o el enlace de confirmación).
//    - `GET  /mail/drafts`      → los movimientos que el gateway leyó de los avisos reenviados.
//    - `POST /mail/drafts/ack`  → la app ya los creó en la Bandeja: el gateway los borra.
//    - `POST /mail/context`     → los nombres de subcategorías y cuentas para que la lectura proponga (2.3,
//                                 `AvisoBancoContexto`).
//
//  La cola es COMÚN (decisión D9 del plan de Yala web): por `/mail/drafts` llega también lo apuntado en Yala web
//  (`source: "web"`) y lo que apuntó la IA de la persona por el conector (`source: "ai"`, `apuntar_movimiento`).
//
//  Las cuatro rutas pasan por `requireUserAndAttest` (`gateway/src/mail/routes.ts`, que reusa la guard de
//  `groups/routes.ts`): producción pasa `AttestSessionProvider.live`; el default `{ nil }` es solo para tests
//  (`AttestWiringTests` cuenta la construcción). Sin logging de datos: logs bajo `#if DEBUG`.
//

import Foundation

enum BankEmailClientError: Error, Equatable {
    /// 401 que no es de attest, o sin token de sesión (no se manda nada).
    case sessionExpired
    /// 401 `yala_attest_required`: sesión buena, attest ausente. Pasajero.
    case attestRequired
    /// 4xx (≠ 401). `-2` = el cuerpo no serializó.
    case serverRejected(status: Int)
    /// 5xx, transporte o respuesta ilegible. `-1` = sin respuesta HTTP.
    case transient(status: Int)
}

/// Lo que devuelve `POST /mail/address`.
///
/// Sin cupo desde el 2026-11-29: el correo del banco es gratis y sin límite para todos. El gateway sigue mandando `pro`,
/// `trial_limit`, `trial_used` y `skipped_quota` (fijos) para las builds viejas, que los piden; esta no los declara, así
/// que una respuesta con ellos, sin ellos o con el cupo viejo agotado se lee igual (`CorreoBancoGratisTests`).
struct BankEmailAddressInfo: Decodable, Equatable, Sendable {
    struct GmailConfirmation: Decodable, Equatable, Sendable {
        let code: String
        let receivedAtMs: Double

        enum CodingKeys: String, CodingKey {
            case code
            case receivedAtMs = "received_at_ms"
        }
    }

    /// El enlace con que Gmail confirma la dirección (`gmail_link`, desde el 2026-11-24). Medido ese día: el correo de
    /// Gmail ya no trae código, solo este enlace, y Ajustes › Reenvío de Gmail ya no tiene recuadro para escribirlo.
    struct GmailLink: Decodable, Equatable, Sendable {
        let url: String
        let receivedAtMs: Double

        enum CodingKeys: String, CodingKey {
            case url
            case receivedAtMs = "received_at_ms"
        }
    }

    let address: String
    let lastReceivedAtMs: Double?
    let gmailConfirmation: GmailConfirmation?
    /// Opcional también en el JSON: un gateway sin desplegar no lo manda.
    var gmailLink: GmailLink? = nil

    enum CodingKeys: String, CodingKey {
        case address
        case lastReceivedAtMs = "last_received_at_ms"
        case gmailConfirmation = "gmail_confirmation"
        case gmailLink = "gmail_link"
    }
}

/// Un movimiento leído de un aviso reenviado (`GET /mail/drafts`).
nonisolated struct BankEmailDraftDTO: Decodable, Equatable, Sendable {
    let id: String
    let receivedAtMs: Double
    let kind: String?
    let amount: Double
    let currency: String?
    let merchant: String?
    /// El nombre comercial limpio que dio la lectura (capa de IA liviana, 2.3.1): «Apple» para «APPLE.COM/BILL». Ausente
    /// en lo encolado antes y en lo de Yala web o tu IA: la descripción usa `merchant`.
    var merchantName: String? = nil
    let date: String?
    let bank: String?
    let accountLast4: String?
    /// Yala web (lote 1): `"web"` en lo apuntado desde el navegador, que entra por esta misma cola (`WebDraftLogic`).
    /// Con la cuenta y la subcategoría elegidas, por su id de la nube (`shortcutID`). El correo no los manda.
    var source: String? = nil
    var accountRef: String? = nil
    var subcategoryRef: String? = nil
    /// Tu IA registra en Yala (2.3): `source: "ai"` en lo que apuntó la IA por el conector (`AIConnectorDraftLogic`). Trae
    /// además el nombre de la cuenta y de la subcategoría (por si el id aún no casa aquí) y qué IA lo apuntó («Claude»).
    var accountName: String? = nil
    var subcategoryName: String? = nil
    var client: String? = nil
    /// Aviso del banco (2.3): con qué se hizo, si el aviso lo dice (`credit_card`, `debit_card`, `account`, `wallet`).
    var accountKind: String? = nil
    /// Lo que propuso la IA de la lectura con la lista de la persona (para todos desde el 2026-11-29). Nombres de esa lista.
    var suggestedSubcategory: String? = nil
    var suggestedSubcategoryConfidence: Double? = nil
    var suggestedAccount: String? = nil
    var suggestedAccountConfidence: Double? = nil

    enum CodingKeys: String, CodingKey {
        case id, kind, amount, currency, merchant, date, bank, source, client
        case accountKind = "account_kind"
        case merchantName = "merchant_name"
        case suggestedSubcategory = "suggested_subcategory"
        case suggestedSubcategoryConfidence = "suggested_subcategory_confidence"
        case suggestedAccount = "suggested_account"
        case suggestedAccountConfidence = "suggested_account_confidence"
        case receivedAtMs = "received_at_ms"
        case accountLast4 = "account_last4"
        case accountRef = "account_ref"
        case subcategoryRef = "subcategory_ref"
        case accountName = "account_name"
        case subcategoryName = "subcategory_name"
    }
}

@MainActor
final class BankEmailClient {
    private let baseURL: URL
    private let tokenProvider: @MainActor () async -> String?
    private let attestProvider: @MainActor () async -> String?
    private let urlSession: SyncHTTPSession

    /// El default `{ nil }` de `attestProvider` es **SOLO PARA TESTS**: las cuatro rutas exigen attest
    /// (`gateway/src/mail/routes.ts`, `requireUserAndAttest`). Producción pasa `AttestSessionProvider.live`.
    init(
        baseURL: URL = ProxyConfig.baseURL,
        tokenProvider: @escaping @MainActor () async -> String? = { await CloudAuthService.shared.accessToken() },
        attestProvider: @escaping @MainActor () async -> String? = { nil },
        urlSession: SyncHTTPSession = URLSession.shared
    ) {
        self.baseURL = baseURL
        self.tokenProvider = tokenProvider
        self.attestProvider = attestProvider
        self.urlSession = urlSession
    }

    func address() async throws -> BankEmailAddressInfo {
        let data = try await send(method: "POST", path: "mail/address", body: [:])
        return try decode(BankEmailAddressInfo.self, from: data)
    }

    func drafts() async throws -> [BankEmailDraftDTO] {
        struct Envelope: Decodable { let drafts: [BankEmailDraftDTO] }
        let data = try await send(method: "GET", path: "mail/drafts", body: nil)
        return try decode(Envelope.self, from: data).drafts
    }

    func ack(ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        _ = try await send(method: "POST", path: "mail/drafts/ack", body: ["ids": ids])
    }

    /// Sube la lista de nombres para la IA de la lectura (`AvisoBancoContexto.Lista.cuerpo`). Pasa por el mismo `send`,
    /// así que lleva el attest como las demás.
    func uploadContext(_ body: [String: Any]) async throws {
        _ = try await send(method: "POST", path: "mail/context", body: body)
    }


    // MARK: - Red

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            #if DEBUG
            print("BankEmailClient: Error: \(error)")
            #endif
            throw BankEmailClientError.transient(status: -1)
        }
    }

    private func send(method: String, path: String, body: [String: Any]?) async throws -> Data {
        guard let token = await tokenProvider(), !token.isEmpty else { throw BankEmailClientError.sessionExpired }
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let attest = await attestProvider(), !attest.isEmpty {
            request.setValue("Bearer \(attest)", forHTTPHeaderField: "X-Yala-Attest-Session")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
            } catch {
                #if DEBUG
                print("BankEmailClient: Error: \(error)")
                #endif
                throw BankEmailClientError.serverRejected(status: -2)
            }
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw BankEmailClientError.transient(status: -1)
        }
        guard let http = response as? HTTPURLResponse else { throw BankEmailClientError.transient(status: -1) }
        switch http.statusCode {
        case 200...299:
            return data
        case 401 where GatewayErrorEnvelope.isAttestRequired(data):
            AttestSessionProvider.reportRejected(sentIn: request)
            throw BankEmailClientError.attestRequired
        case 401:
            throw BankEmailClientError.sessionExpired
        case 400...499:
            throw BankEmailClientError.serverRejected(status: http.statusCode)
        default:
            throw BankEmailClientError.transient(status: http.statusCode)
        }
    }
}
