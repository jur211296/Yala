//
//  BandejaIACorreoYConfigTests.swift
//  YalaTests
//
//  Capa de IA liviana de la Bandeja (2.3.1): el nombre limpio que trae la lectura del correo del banco
//  (`merchant_name`) y el interruptor que publica `/config` (`ai.bandejaIA`).
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja con IA · el nombre limpio del correo y el interruptor de /config")
struct BandejaIACorreoYConfigTests {

    private func dto(merchant: String?, merchantName: String?) throws -> BankEmailDraftDTO {
        var json: [String: Any] = [
            "id": "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "received_at_ms": 1_793_800_000_000.0, "kind": "expense",
            "amount": 14.8, "currency": "USD", "date": "2026-12-01", "bank": "BCP", "account_last4": "4321",
        ]
        if let merchant { json["merchant"] = merchant }
        if let merchantName { json["merchant_name"] = merchantName }
        return try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
    }

    @Test("Con el nombre limpio, la descripción es el limpio y el comercio original se guarda para la memoria")
    func correo_conNombreLimpio() throws {
        let f = BankEmailDraftLogic.fields(from: try dto(merchant: "APPLE.COM/BILL", merchantName: "Apple"))
        #expect(f.note == "Apple")
        #expect(f.rawMerchant == "APPLE.COM/BILL")
    }

    @Test("Sin nombre limpio (lo encolado antes), o uno que no vale, la descripción es la de siempre")
    func correo_sinNombreLimpio() throws {
        #expect(BankEmailDraftLogic.fields(from: try dto(merchant: "TAMBO SAN ISIDRO", merchantName: nil)).note
                == "TAMBO SAN ISIDRO")
        #expect(BankEmailDraftLogic.fields(from: try dto(merchant: "TAMBO SAN ISIDRO", merchantName: "  ")).note
                == "TAMBO SAN ISIDRO")
        #expect(BankEmailDraftLogic.fields(from: try dto(merchant: "WONG", merchantName: "9999")).note == "WONG")
        #expect(BankEmailDraftLogic.fields(from: try dto(merchant: nil, merchantName: "Apple")).note == "",
                "sin comercio, nada: el nombre limpio no inventa uno")
    }

    @Test("El wire trae ai.bandejaIA; un gateway o un snapshot de antes, sin el campo, la dejan apagada")
    func config_bandejaIA() throws {
        let on = Data(#"{"v":1,"flags":{},"ai":{"photoMaxEdge":1536,"bandejaIA":true}}"#.utf8)
        #expect(try JSONDecoder().decode(RemoteConfigWireResponse.self, from: on).ai?.bandejaIA == true)
        let old = Data(#"{"v":1,"flags":{},"ai":{"photoMaxEdge":1536}}"#.utf8)
        #expect(try JSONDecoder().decode(RemoteConfigWireResponse.self, from: old).ai?.bandejaIA == nil)
        let oldSnapshot = Data(#"{"cloudModeRolloutPercent":100,"fetchedAt":0}"#.utf8)
        #expect(try JSONDecoder().decode(RemoteFlagsSnapshot.self, from: oldSnapshot).bandejaIA == nil)
    }

    @Test("En el host de los tests, sin fijarlo, el interruptor está apagado")
    @MainActor
    func interruptor_apagadoEnTests() {
        #expect(BandejaIAInterruptor.forzada == nil)
        #expect(!BandejaIAInterruptor.encendida)
    }
}
