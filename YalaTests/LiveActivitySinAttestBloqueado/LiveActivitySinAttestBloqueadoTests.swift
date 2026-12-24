//
//  LiveActivitySinAttestBloqueadoTests.swift
//  YalaTests
//
//  Con el iPhone bloqueado, un pago de Apple Pay y su correo del banco abrían dos tarjetas (YAL-714): el registro del pago
//  pedía App Attest antes de enviarse, la llave no se lee con el teléfono bloqueado y el límite vencía sin que saliera nada.
//  Lo que fija:
//   - las rutas que el gateway acepta solo con la sesión NI PIDEN el token de App Attest ni mandan su cabecera;
//   - las que lo exigen (`usada`, `address`, `drafts`, `ack`, `context`) lo siguen pidiendo y mandando;
//   - con un App Attest colgado, el registro del pago y los tokens de las tarjetas salen igual.
//

import Foundation
import Synchronization
import Testing
@testable import Yala

/// Contesta 200 a todo sin salir a la red y guarda lo que habría salido del teléfono.
private final class SinAttestURLProtocol: URLProtocol, @unchecked Sendable {
    private static let enviadas = Mutex<[URLRequest]>([])
    /// Un solo cuerpo que saben leer todas las rutas.
    private static let respuesta = Data(
        #"{"registered":true,"expired":false,"cierre_por_push":true,"ok":true,"drafts":[],"address":"auto+x@example.com"}"#.utf8)

    static var peticiones: [URLRequest] { enviadas.withLock { $0 } }

    static func sesion() -> URLSession {
        enviadas.withLock { $0 = [] }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SinAttestURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.enviadas.withLock { $0.append(request) }
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.respuesta)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
private final class AttestContado {
    private(set) var llamadas = 0
    /// El iPhone bloqueado: no contesta hasta que cancelen la petición.
    let colgado: Bool

    init(colgado: Bool = false) {
        self.colgado = colgado
    }

    func token() async -> String? {
        llamadas += 1
        guard colgado else { return "tok" }
        let (nunca, continuacion) = AsyncStream.makeStream(of: Never.self)
        for await _ in nunca {}
        continuacion.finish() // la mantiene viva hasta aquí: sin ella el stream acabaría solo
        return nil
    }
}

private enum LlamadaSoloSesion: String, CaseIterable, Sendable {
    case pagoApplePay = "mail/applepay-pendiente"
    case tokenApplePay = "mail/applepay-pendiente (token)"
    case inicio = "mail/liveactivity/inicio-token"
    case actividad = "mail/liveactivity/actividad-token"

    var ruta: String { self == .tokenApplePay ? Self.pagoApplePay.rawValue : rawValue }

    /// `true` si el servidor la recibió y contestó bien.
    @MainActor func enviar(_ client: BankEmailClient) async -> Bool {
        switch self {
        case .pagoApplePay:
            let registro = ApplePayPendienteRegistro(
                id: "applepay:prueba", amount: -10, currency: "PEN", merchant: "Tienda de prueba", last4: nil,
                paidAtMs: 1_797_066_300_000, utcOffsetMin: -300)
            return await client.registerApplePayPending(registro) == .registrado
        case .tokenApplePay:
            return await client.registerLiveActivityToken(["id": "applepay:prueba", "activity_push_token": "0aff01"])
        case .inicio:
            return await client.avisarTarjetaCorreo(.inicio, ["token": "0aff01"]) == true
        case .actividad:
            return await client.avisarTarjetaCorreo(.actividad, ["draftId": "prueba", "token": "0aff01"]) == true
        }
    }
}

private enum LlamadaConAttest: String, CaseIterable, Sendable {
    case usada = "mail/liveactivity/usada"
    case address = "mail/address"
    case drafts = "mail/drafts"
    case ack = "mail/drafts/ack"
    case context = "mail/context"

    @MainActor func enviar(_ client: BankEmailClient) async throws {
        switch self {
        case .usada: _ = await client.avisarTarjetaCorreo(.usada, ["draftId": "prueba", "resultado": "guardado"])
        case .address: _ = try await client.address()
        case .drafts: _ = try await client.drafts()
        case .ack: try await client.ack(ids: ["prueba"])
        case .context: try await client.uploadContext([:])
        }
    }
}

@Suite("Tarjetas en vivo · sin App Attest con el iPhone bloqueado", .serialized)
@MainActor
struct LiveActivitySinAttestBloqueadoTests {
    private func cliente(_ attest: AttestContado) throws -> BankEmailClient {
        BankEmailClient(
            baseURL: try #require(URL(string: "https://gateway.invalid")), tokenProvider: { "jwt" },
            attestProvider: { await attest.token() }, urlSession: SinAttestURLProtocol.sesion())
    }

    @Test(arguments: LlamadaSoloSesion.allCases)
    private func soloSesion_niPideElAttest_niMandaLaCabecera(_ llamada: LlamadaSoloSesion) async throws {
        let attest = AttestContado()
        #expect(await llamada.enviar(try cliente(attest)))
        let enviada = try #require(SinAttestURLProtocol.peticiones.last)
        #expect(enviada.httpMethod == "POST")
        #expect(enviada.url?.path == "/" + llamada.ruta)
        #expect(enviada.value(forHTTPHeaderField: "Authorization") == "Bearer jwt")
        #expect(enviada.value(forHTTPHeaderField: "X-Yala-Attest-Session") == nil)
        #expect(attest.llamadas == 0)
    }

    @Test(arguments: LlamadaConAttest.allCases)
    private func lasQueLoExigen_loPiden_yLoMandan(_ llamada: LlamadaConAttest) async throws {
        let attest = AttestContado()
        try await llamada.enviar(try cliente(attest))
        let enviada = try #require(SinAttestURLProtocol.peticiones.last)
        #expect(enviada.url?.path == "/" + llamada.rawValue)
        #expect(enviada.value(forHTTPHeaderField: "X-Yala-Attest-Session") == "Bearer tok")
        #expect(attest.llamadas == 1)
    }

    /// El bug: el attest no contesta y el límite vencía antes de enviar nada.
    @Test(arguments: [LlamadaSoloSesion.pagoApplePay, .tokenApplePay])
    private func conElAttestColgado_laPeticionSaleIgual(_ llamada: LlamadaSoloSesion) async throws {
        let attest = AttestContado(colgado: true)
        #expect(await llamada.enviar(try cliente(attest)))
        #expect(SinAttestURLProtocol.peticiones.count == 1)
    }
}
