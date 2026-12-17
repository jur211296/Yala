//
//  PrefijoPasarelaTests.swift
//  YalaTests
//
//  Card YAL-363: el registro del 10-dic quedó «IZI* Beik Cafe» aunque el prompt le pide al modelo quitar los prefijos de
//  pasarela. Ahora la app los quita de forma determinista (`MerchantCanonicalizer.quitarPrefijoPasarela`) en el nombre
//  limpio de la IA y en el respaldo del aviso del banco, y la lista es la misma que la del gateway.
//

import Foundation
import Testing
@testable import Yala

@Suite("Prefijo de pasarela en el comercio")
struct PrefijoPasarelaTests {

    @Test("El caso real: «IZI* Beik Cafe» → «Beik Cafe», con y sin espacio, en minúsculas")
    func elCasoReal() {
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela("IZI* Beik Cafe") == "Beik Cafe")
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela("IZI*Beik Cafe") == "Beik Cafe")
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela("izi* beik cafe") == "beik cafe")
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela("  IZI *  Beik Cafe ") == "Beik Cafe")
    }

    @Test("Prefijos que se quitan", arguments: [
        ("DP*Starbucks Coffee", "Starbucks Coffee"),
        ("MP*BENINO", "BENINO"),
        ("MPOS*Bodega Juanita", "Bodega Juanita"),
        ("PAYPAL *SPOTIFY", "SPOTIFY"),
        ("SQ *BLUE BOTTLE", "BLUE BOTTLE"),
        ("DLC*UBER RIDES", "UBER RIDES"),
        ("TSP*Cineplanet", "Cineplanet"),
        ("PAY*Netflix", "Netflix"),
        ("PAGO*Luz del Sur", "Luz del Sur"),
        ("TST* La Lucha", "La Lucha"),
        ("WPY*Hotel Lima", "Hotel Lima"),
        ("POS WONG SAN ISIDRO", "WONG SAN ISIDRO"),
        ("PAYPAL *SQ *CAFE", "CAFE"),
    ])
    func seQuitan(_ caso: (String, String)) {
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela(caso.0) == caso.1)
    }

    @Test("Lo que NO se toca: marcas, asteriscos de marca y nombres que quedarían vacíos", arguments: [
        "Pago Efectivo",
        "Mercado Pago",
        "Payless",
        "PAYPAL",
        "Paypal Holdings",
        "Pos Hostal",
        "POS",
        "UBER *TRIP",
        "RAPPI*RESTAURANTES",
        "IZI*",
        "IZI* 1234",
        "Spotify",
        "Beik Cafe",
    ])
    func noSeTocan(_ nombre: String) {
        #expect(MerchantCanonicalizer.quitarPrefijoPasarela(nombre) == nombre)
    }

    @Test("El nombre limpio de la IA sale sin el prefijo")
    func nombreValidoDeLaIA() {
        #expect(BandejaIALogica.nombreValido("IZI* Beik Cafe") == "Beik Cafe")
        #expect(BandejaIALogica.nombreValido("IZI*  Beik\nCafe") == "Beik Cafe")
        #expect(BandejaIALogica.nombreValido("IZI*") == "IZI*", "Sin nada tras el prefijo, el nombre se deja como estaba.")
        #expect(BandejaIALogica.nombreValido("Mercado Pago") == "Mercado Pago")
    }

    @Test("La descripción del aviso del banco: con nombre limpio y sin él, sin el prefijo")
    func notaDelAvisoDelBanco() throws {
        func dto(_ merchantName: String?) throws -> BankEmailDraftDTO {
            var json: [String: Any] = ["id": "x", "received_at_ms": 1_765_000_000_000.0, "kind": "expense", "amount": 16.0,
                                       "currency": "PEN", "merchant": "IZI* BEIK CAFE", "date": "2026-12-10"]
            if let merchantName { json["merchant_name"] = merchantName }
            return try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
        }
        #expect(BankEmailDraftLogic.fields(from: try dto("IZI* Beik Cafe")).note == "Beik Cafe")
        #expect(BankEmailDraftLogic.fields(from: try dto(nil)).note == "BEIK CAFE")
        #expect(BankEmailDraftLogic.fields(from: try dto(nil)).rawMerchant == "IZI* BEIK CAFE",
                "Lo que llegó se guarda tal cual: sirve para reconocer el comercio.")
    }

    @Test("La clave de gastos hormiga y memoria de comercios no cambia para lo que ya salía bien", arguments: [
        ("DP*Starbucks Coffee #123", "STARBUCKS COFFEE 123"),
        ("IZI*BEIK CAFE", "BEIK CAFE"),
        ("Tambo+ Miraflores", "TAMBO MIRAFLORES"),
        ("Mercado Pago", "MERCADO PAGO"),
        ("Wong", "WONG"),
    ])
    func canonicalizeNoCambia(_ caso: (String, String)) {
        #expect(MerchantCanonicalizer.canonicalize(caso.0) == caso.1)
    }
}

@Suite("Prefijo de pasarela · la app y el gateway usan la misma lista")
struct PrefijoPasarelaParidadTests {

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Las cadenas entre comillas del arreglo `export const <nombre> = [ … ]` del gateway.
    private func lista(_ nombre: String, en ts: String) throws -> [String] {
        let inicio = try #require(ts.range(of: "export const \(nombre) = ["))
        let resto = ts[inicio.upperBound...]
        let fin = try #require(resto.range(of: "]"))
        let cuerpo = String(resto[..<fin.lowerBound])
        let regex = try NSRegularExpression(pattern: "\"([^\"]*)\"")
        return regex.matches(in: cuerpo, range: NSRange(cuerpo.startIndex..., in: cuerpo)).compactMap { m in
            Range(m.range(at: 1), in: cuerpo).map { String(cuerpo[$0]) }
        }
    }

    @Test func lasDosListasCoinciden() throws {
        let ts = try fuente("gateway/src/mail/read.ts")
        #expect(try lista("PREFIJOS_PASARELA", en: ts) == MerchantCanonicalizer.prefijosPasarela)
        #expect(try lista("PALABRAS_PASARELA_AL_INICIO", en: ts) == MerchantCanonicalizer.palabrasPasarelaAlInicio)
    }

    @Test func elGatewayLimpiaAlArmarElNombre() throws {
        let ts = try fuente("gateway/src/mail/read.ts")
        #expect(ts.contains("merchantName: str(raw.merchant) ? limpiarNombre(str(raw.merchant_name, 40)) : null"))
    }
}
