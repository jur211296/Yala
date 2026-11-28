//
//  AvisoBancoPushTests.swift
//  YalaTests
//
//  La notificación del aviso del banco (2.3, aviso-banco-push): el token se registra también con el reenvío del banco,
//  el push y el enlace se reconocen, el localizador lleva del id del servidor al borrador, el permiso se pide solo si iOS
//  no preguntó, y la lista para la IA viaja por el mismo transporte con attest.
//

import Foundation
import Testing
@testable import Yala

private let draftID = "cccccccc-cccc-4ccc-8ccc-cccccccccccc"

@Suite("Aviso del banco · push")
struct AvisoBancoPushLogicTests {

    @Test func elToken_seRegistraConGrupos_oConElReenvio() {
        #expect(AvisoBancoPush.registraToken(gruposEncendido: true, reenvioConfigurado: false))
        #expect(AvisoBancoPush.registraToken(gruposEncendido: false, reenvioConfigurado: true))
        #expect(!AvisoBancoPush.registraToken(gruposEncendido: false, reenvioConfigurado: false))
    }

    @Test func elEnlace_yElPush_traenElIdDelBorrador() {
        #expect(AvisoBancoPush.mailDraftID(fromDeepLink: "inbox/mail/\(draftID)") == draftID)
        #expect(AvisoBancoPush.mailDraftID(fromDeepLink: "inbox") == nil)
        #expect(AvisoBancoPush.mailDraftID(fromDeepLink: "inbox/mail/no-es-uuid") == nil)
        let push: [AnyHashable: Any] = ["yala": ["kind": "bank-mail", "mailDraftId": draftID]]
        #expect(AvisoBancoPush.mailDraftID(fromPush: push) == draftID)
        let grupos: [AnyHashable: Any] = ["yala": ["kind": "group-activity", "mailDraftId": draftID]]
        #expect(AvisoBancoPush.mailDraftID(fromPush: grupos) == nil)
    }

    @Test func elEnlace_abreLaBandeja() {
        #expect(NotificationService.parseDestination("inbox/mail/\(draftID)") == .inbox)
    }

    @Test func elKind_noDisparaElCicloDeGrupos() {
        #expect(!GroupsPushKind.triggersGroupsSync(kind: AvisoBancoPush.kind))
    }

    @Test func elPermiso_sePideSoloSiIOSNoPregunto() {
        #expect(AvisoBancoPush.pidePermiso(estado: .sinPreguntar))
        #expect(!AvisoBancoPush.pidePermiso(estado: .concedido))
        #expect(!AvisoBancoPush.pidePermiso(estado: .denegado))
    }
}

@Suite("Aviso del banco · localizador", .serialized)
struct AvisoBancoLocalizadorTests {

    @Test func llevaDelIdDelServidor_alInstanteDelBorrador_sinDistinguirMayusculas() {
        let defaults = makeIsolatedDefaults(prefix: "localizador")
        let fecha = Date(timeIntervalSince1970: 1_800_000_000.5)
        AvisoBancoPush.Localizador.apuntar(mailDraftID: draftID.uppercased(), createdAt: fecha, defaults: defaults)
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: draftID, defaults: defaults) == fecha)
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: "otro", defaults: defaults) == nil)
    }

    @Test func guardaSoloLosUltimos() {
        let defaults = makeIsolatedDefaults(prefix: "localizadorTope")
        for i in 0...AvisoBancoPush.Localizador.limite {
            AvisoBancoPush.Localizador.apuntar(mailDraftID: "id-\(i)", createdAt: Date(timeIntervalSince1970: Double(i)), defaults: defaults)
        }
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: "id-0", defaults: defaults) == nil)
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: "id-\(AvisoBancoPush.Localizador.limite)", defaults: defaults) != nil)
    }
}

@Suite("Aviso del banco · apertura al tocar", .serialized)
@MainActor
struct AvisoBancoAperturaTests {

    /// La clave de `DeferredIntentBuffer.shared` en `.standard`: el toque aplaza su `.navigate` ahí (el host de tests no
    /// arranca), así que se aparta y se repone al salir (molde de `NotificationColdLaunchTapTests`).
    private static let bufferKey = "Yala.RoutingDeferredIntentBuffer.v1"

    @Test func tocarLaNotificacion_pideAbrirEseBorrador() {
        let savedBuffer = UserDefaults.standard.data(forKey: Self.bufferKey)
        AvisoBancoApertura.shared.consumir()
        AppRouter.shared._testReset()
        defer {
            AvisoBancoApertura.shared.consumir()
            UserDefaults.standard.set(savedBuffer, forKey: Self.bufferKey)
            AppRouter.shared._testReset()
        }
        NotificationService.routeTap(deepLink: "inbox/mail/\(draftID)", targetSessionID: nil)
        #expect(AvisoBancoApertura.shared.pendiente == draftID)
    }
}

private final class ContextStubSession: SyncHTTPSession, @unchecked Sendable {
    private(set) var requests: [URLRequest] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (Data(#"{"saved":true}"#.utf8), response)
    }
}

@Suite("Aviso del banco · subir la lista", .serialized)
@MainActor
struct AvisoBancoContextoTransporteTests {
    private let base = URL(fileURLWithPath: "/") // nunca sale a la red: la sesión es un stub

    @Test func attestVivo_viajaEnLaCabecera_yNil_noViaja() async throws {
        let session = ContextStubSession()
        let con = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, attestProvider: { "tok" }, urlSession: session)
        try await con.uploadContext(["expenseSubcategories": ["Comida"], "incomeSubcategories": [], "accounts": []])
        let request = try #require(session.requests.last)
        #expect(request.url?.path == "/mail/context")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer tok")

        let sin = BankEmailClient(baseURL: base, tokenProvider: { "jwt" }, urlSession: session)
        try await sin.uploadContext(["expenseSubcategories": [], "incomeSubcategories": [], "accounts": []])
        #expect(session.requests.last?.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
    }

    @Test func elBorrador_leeLaClaseYLoPropuesto() throws {
        let json = #"{"id":"x","received_at_ms":1,"amount":69,"account_kind":"credit_card","suggested_subcategory":"Restaurantes","suggested_subcategory_confidence":0.7,"suggested_account":"BCP Crédito","suggested_account_confidence":0.9}"#
        let dto = try JSONDecoder().decode(BankEmailDraftDTO.self, from: Data(json.utf8))
        #expect(dto.accountKind == "credit_card")
        #expect(dto.suggestedSubcategory == "Restaurantes")
        #expect(dto.suggestedAccount == "BCP Crédito")
        #expect(dto.suggestedAccountConfidence == 0.9)
        // Un borrador encolado antes (sin los campos nuevos) se sigue leyendo.
        let viejo = try JSONDecoder().decode(BankEmailDraftDTO.self, from: Data(#"{"id":"x","received_at_ms":1,"amount":5}"#.utf8))
        #expect(viejo.accountKind == nil)
    }
}

@Suite("Aviso del banco · claves del texto en los 16 idiomas")
struct AvisoBancoPushKeysTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Las `loc-key` que emite el gateway, leídas de `BANK_MAIL_LOC_KEYS` en `gateway/src/mail/notify.ts`.
    private static func workerKeys() throws -> [String: Int] {
        let ts = try String(contentsOf: root.appendingPathComponent("gateway/src/mail/notify.ts"), encoding: .utf8)
        let start = try #require(ts.range(of: "export const BANK_MAIL_LOC_KEYS: Record<string, number> = {"))
        let rest = ts[start.upperBound...]
        let end = try #require(rest.range(of: "};"))
        var keys: [String: Int] = [:]
        for line in rest[..<end.lowerBound].split(separator: "\n") {
            let parts = line.split(separator: ":").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \",")) }
            guard parts.count == 2, let n = Int(parts[1]) else { continue }
            keys[parts[0]] = n
        }
        return keys
    }

    @Test func cadaClave_estaEnCadaIdioma_conSusHuecos() throws {
        let keys = try Self.workerKeys()
        #expect(keys.count == 5, "el escáner no leyó el bloque: \(keys)")
        let resources = Self.root.appendingPathComponent("Yala/Resources")
        let locales = try FileManager.default.contentsOfDirectory(atPath: resources.path).filter { $0.hasSuffix(".lproj") }
        #expect(locales.count == 16)
        let spec = try Regex("%([0-9]+\\$)?@")
        for locale in locales {
            let url = resources.appendingPathComponent(locale).appendingPathComponent("Localizable.strings")
            let dict = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(locale)")
            for (key, count) in keys {
                let value = try #require(dict[key], "\(locale) no tiene \(key)")
                #expect(value.matches(of: spec).count == count, "\(locale) \(key): \(value)")
            }
        }
    }
}
