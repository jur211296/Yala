//
//  ApplePayPendienteEmparejadorTests.swift
//  YalaTests
//
//  La tabla de casos compartida con el gateway (`casos-emparejador.json`, en esta carpeta). El gateway decide si el correo
//  del banco es el mismo pago que uno de Apple Pay y, si lo es, calla su notificación (`gateway/src/mail/match.ts`). Esa
//  regla reproduce la parte FUERTE de `InboxMatchLogic`; esta prueba corre la misma tabla contra `InboxMatchLogic`, campo
//  a campo, para que las dos no se desfasen. Su gemela es `gateway/test/applepay-pendiente.test.ts`.
//
//  Una diferencia a propósito, y la tabla la fija: el servidor no conoce la cuenta de la app, así que una tarjeta que falta
//  en un lado no resta (aquí se lee como «la cuenta no contradice», `accountLevel != .none`).
//

import Foundation
import Testing
@testable import Yala

@Suite("Apple Pay y banco sin doble aviso · la tabla del emparejador, igual que el gateway")
struct ApplePayPendienteEmparejadorTests {

    struct Caso: CustomTestStringConvertible, Sendable {
        let nombre: String
        let pago: [String: JSONValor]
        let correo: [String: JSONValor]
        let casa: Bool
        var testDescription: String { nombre }
    }

    /// Lo justo de JSON para leer la tabla sin perder la diferencia entre «null» y «ausente».
    enum JSONValor: Sendable, Equatable {
        case numero(Double)
        case texto(String)
        case nulo

        init?(_ any: Any) {
            switch any {
            case is NSNull: self = .nulo
            case let n as NSNumber: self = .numero(n.doubleValue)
            case let s as String: self = .texto(s)
            default: return nil
            }
        }

        var numero: Double? { if case .numero(let n) = self { return n }; return nil }
        var texto: String? { if case .texto(let s) = self { return s }; return nil }
    }

    static let tabla: [Caso] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("casos-emparejador.json")
        do {
            let data = try Data(contentsOf: url)
            guard let raiz = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let base = raiz["base"] as? [String: Any],
                  let basePago = base["pago"] as? [String: Any],
                  let baseCorreo = base["correo"] as? [String: Any],
                  let casos = raiz["casos"] as? [[String: Any]] else { return [] }
            func valores(_ d: [String: Any]) -> [String: JSONValor] { d.compactMapValues(JSONValor.init) }
            return casos.compactMap { c in
                guard let nombre = c["nombre"] as? String, let casa = c["casa"] as? Bool else { return nil }
                let pago = valores(basePago).merging(valores(c["pago"] as? [String: Any] ?? [:])) { _, nuevo in nuevo }
                let correo = valores(baseCorreo).merging(valores(c["correo"] as? [String: Any] ?? [:])) { _, nuevo in nuevo }
                return Caso(nombre: nombre, pago: pago, correo: correo, casa: casa)
            }
        } catch {
            print("ApplePayPendienteEmparejadorTests: Error: \(error)")
            return []
        }
    }()

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// El veredicto con las piezas de `InboxMatchLogic`: lo que allí es fuerte en tipo, importe, tiempo y comercio, y una
    /// cuenta que no se contradice.
    static func casaSegunLaApp(_ caso: Caso) throws -> Bool {
        let offsetMin = Int(try #require(caso.pago["utcOffsetMin"]?.numero))
        let zona = try #require(TimeZone(secondsFromGMT: offsetMin * 60))
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = zona

        let textoPago = try #require(caso.pago["paidAt"]?.texto)
        let pagadoEn = try #require(iso.date(from: textoPago))
        let pago = InboxMatchLogic.Candidate(
            source: .applePay, amount: try #require(caso.pago["amount"]?.numero),
            currencyCode: caso.pago["currency"]?.texto, date: pagadoEn, hasExactTime: true,
            last4: caso.pago["last4"]?.texto, merchant: caso.pago["merchant"]?.texto)

        let importe = abs(try #require(caso.correo["amount"]?.numero))
        let firmado: Double
        switch caso.correo["kind"]?.texto {
        case "expense": firmado = -importe
        case "income": firmado = importe
        default: firmado = 0 // sin tipo: `kindLevel` no lo une
        }
        // El correo con solo el día lo pone a mediodía de ese día (`BankEmailDraftLogic`); sin día, cuenta su llegada.
        let fechaCorreo: Date
        let conHora: Bool
        if let dia = caso.correo["date"]?.texto {
            let partes = dia.split(separator: "-").compactMap { Int($0) }
            try #require(partes.count == 3)
            fechaCorreo = try #require(calendario.date(from: DateComponents(year: partes[0], month: partes[1], day: partes[2], hour: 12)))
            conHora = false
        } else {
            let textoLlegada = try #require(caso.correo["receivedAt"]?.texto)
            fechaCorreo = try #require(iso.date(from: textoLlegada))
            conHora = true
        }
        let correo = InboxMatchLogic.Candidate(
            source: .bankEmail, amount: firmado, currencyCode: caso.correo["currency"]?.texto, date: fechaCorreo,
            hasExactTime: conHora, last4: caso.correo["last4"]?.texto, merchant: caso.correo["merchant"]?.texto)

        return InboxMatchLogic.kindLevel(pago.amount, correo.amount) == .strong
            && InboxMatchLogic.amountLevel(correo, pago, converter: nil).level == .strong
            && InboxMatchLogic.timeLevel(pago, correo, calendar: calendario).level == .strong
            && InboxMatchLogic.merchantsLookAlike(pago.merchant, correo.merchant)
            && InboxMatchLogic.accountLevel(pago, correo) != .none
    }

    @Test func laTabla_seLee_yTraeCasosQueCasanYQueNo() {
        #expect(Self.tabla.count >= 20)
        #expect(Self.tabla.contains { $0.casa })
        #expect(Self.tabla.contains { !$0.casa })
    }

    @Test(arguments: tabla)
    func cadaCaso_daLoMismoQueElGateway(_ caso: Caso) throws {
        #expect(try Self.casaSegunLaApp(caso) == caso.casa, "\(caso.nombre)")
    }
}
