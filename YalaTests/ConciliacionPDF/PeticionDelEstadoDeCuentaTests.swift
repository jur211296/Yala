//
//  PeticionDelEstadoDeCuentaTests.swift
//  YalaTests
//
//  La petición que sale DE VERDAD por una página de un estado de cuenta (YAL-707): tarea `statement.read`, 90 s de espera y
//  el texto sin imagen o la imagen sola. Y la foto suelta, igual que siempre.
//

import Foundation
import OpenAI
import Testing
import UIKit

@testable import Yala

/// Contesta como el gateway: una lectura vacía o, con `rechazaTexto`, el 400 de uno que todavía pide una imagen.
private final class GatewayFalso: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var peticiones: [(request: URLRequest, cuerpo: String)] = []
    nonisolated(unsafe) static var rechazaTexto = false

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        var cuerpo = request.httpBody ?? Data()
        if cuerpo.isEmpty, let flujo = request.httpBodyStream {
            flujo.open()
            var trozo = [UInt8](repeating: 0, count: 64 * 1024)
            while case let leidos = flujo.read(&trozo, maxLength: trozo.count), leidos > 0 { cuerpo.append(trozo, count: leidos) }
            flujo.close()
        }
        let texto = String(decoding: cuerpo, as: UTF8.self)
        Self.peticiones.append((request, texto))
        let rechaza = Self.rechazaTexto && !texto.contains("image_url")
        let json = rechaza
            ? #"{"error":{"message":"La tarea photo.read necesita una imagen.","type":"yala_bad_request","param":null,"code":"yala_bad_request"}}"#
            : #"{"id":"x","object":"chat.completion","created":1,"model":"stub","choices":[{"index":0,"message":{"role":"assistant","content":"{\"imageType\":\"list\",\"transactions\":[],\"confidence\":{\"overall\":1,\"imageType\":1}}"},"finish_reason":"stop"}],"usage":{"prompt_tokens":1,"completion_tokens":1,"total_tokens":2}}"#
        guard let url = request.url,
              let respuesta = HTTPURLResponse(url: url, statusCode: rechaza ? 400 : 200, httpVersion: nil,
                                              headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: respuesta, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
@Suite(.serialized)
struct PeticionDelEstadoDeCuentaTests {

    private let imagen = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).image { _ in
        UIColor.white.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: 40, height: 40))
    }

    private func conGateway(rechazaTexto: Bool = false, _ cuerpo: () async throws -> Void) async throws
        -> [(request: URLRequest, cuerpo: String)] {
        GatewayFalso.peticiones = []
        GatewayFalso.rechazaTexto = rechazaTexto
        let configuracion = URLSessionConfiguration.ephemeral
        configuracion.protocolClasses = [GatewayFalso.self]
        ProxyClientFactory.testTransport = ("test-token", URLSession(configuration: configuracion))
        defer { ProxyClientFactory.testTransport = nil }
        try await cuerpo()
        return GatewayFalso.peticiones
    }

    @Test func conTexto_viajaElTextoSinImagen_yEspera90() async throws {
        let salidas = try await conGateway {
            _ = try await ImageVisionService().analyzeStatementPage(
                text: "05/11   COMERCIO INVENTADO 1   11.50", image: imagen,
                currency: VisionCurrencyContext(mainCurrency: "MXN", accountCurrencies: []))
        }
        let salida = try #require(salidas.first)
        #expect(salidas.count == 1)
        #expect(salida.request.value(forHTTPHeaderField: "X-Yala-Task") == "statement.read")
        #expect(salida.request.value(forHTTPHeaderField: "X-Yala-Category") == "vision")
        #expect(salida.request.timeoutInterval == 90)
        #expect(salida.cuerpo.contains("COMERCIO INVENTADO 1   11.50"))
        #expect(!salida.cuerpo.contains("image_url"))
        // La tabla de compras en cuotas se pide aparte (YAL-715).
        #expect(salida.cuerpo.contains("installments"))
        // Lo que el gateway exige a una página sin imagen, y la regla del «$» de la foto.
        let json = try #require(try JSONSerialization.jsonObject(with: Data(salida.cuerpo.utf8)) as? [String: Any])
        let mensajes = try #require(json["messages"] as? [[String: Any]])
        let sistema = try #require(mensajes.first?["content"] as? String)
        #expect(sistema.hasPrefix("You are a financial transaction extractor."))
        #expect(sistema.contains("\"$\" symbol alone → \"MXN\""))
    }

    @Test func escaneada_viajaLaImagen_yEspera90() async throws {
        let salidas = try await conGateway {
            _ = try await ImageVisionService().analyzeStatementPage(text: nil, image: imagen)
        }
        #expect(salidas.count == 1)
        #expect(salidas.first?.cuerpo.contains("image_url") == true)
        #expect(salidas.first?.cuerpo.contains("installments") == true)
        #expect(salidas.first?.request.timeoutInterval == 90)
        #expect(salidas.first?.request.value(forHTTPHeaderField: "X-Yala-Task") == "statement.read")
    }

    @Test("Un gateway sin desplegar rechaza el texto: la página se lee por su imagen")
    func gatewayAnterior_leePorImagen() async throws {
        let salidas = try await conGateway(rechazaTexto: true) {
            _ = try await ImageVisionService().analyzeStatementPage(text: "05/11 INVENTADO 1.00", image: imagen)
        }
        #expect(salidas.map { $0.cuerpo.contains("image_url") } == [false, true])
    }

    @Test func laFotoSuelta_sigueCon20Segundos() async throws {
        let salidas = try await conGateway { _ = try await ImageVisionService().analyze(image: imagen) }
        #expect(salidas.first?.request.timeoutInterval == 20)
        #expect(salidas.first?.request.value(forHTTPHeaderField: "X-Yala-Task") == "photo.read")
        #expect(ProxyClientFactory.defaultTimeout == 20)
        #expect(salidas.first?.cuerpo.contains("installments") == false)
    }
}
