//
//  CorreoBancoGratisTests.swift
//  YalaTests
//
//  Correo del banco gratis y sin cupo para todos (decisión de Jürgen, 29-nov-2026). Lo que fija:
//   - la app lee la dirección con la respuesta de un servidor VIEJO (que aún manda el cupo agotado y correos sin leer),
//     con la del gateway de hoy (los cuatro campos fijos) y con una que ya no los mande: no depende de ellos;
//   - la pantalla «Correo del banco» ya no tiene cupo, «Correos que llegaron sin leerse» ni «Ver Yala Pro», ni ninguna
//     mención a que el correo sea de Pro. Se lee en el código de la vista porque ningún test unitario puede pintarla; lo
//     que se ve lo fija el XCUITest `CorreoBancoGratisUITests`;
//   - el modo de prueba `-uitest-bank-email` contesta como un servidor VIEJO con el cupo agotado, para que ese XCUITest
//     distinga: con la vista de antes saldrían el cupo agotado y «Ver Yala Pro».
//

import Foundation
import Testing
@testable import Yala

@Suite("Correo del banco gratis · la dirección sin cupo")
@MainActor
struct CorreoBancoGratisAddressTests {
    private func decode(_ json: String) throws -> BankEmailAddressInfo {
        try JSONDecoder().decode(BankEmailAddressInfo.self, from: Data(json.utf8))
    }

    /// Lo que mandaba el gateway hasta el 29-nov a una cuenta sin Pro con el cupo gastado: el caso de la captura de Jürgen.
    @Test func respuestaVieja_conElCupoAgotado_seLeeIgual() throws {
        let info = try decode("""
        {"address":"auto+abcdefghjk@yalainbox.com","pro":false,"trial_limit":5,"trial_used":5,"skipped_quota":10,
         "last_received_at_ms":1795927287291,"gmail_confirmation":null,"gmail_link":null}
        """)
        #expect(info.address == "auto+abcdefghjk@yalainbox.com")
        #expect(info.lastReceivedAtMs == 1_795_927_287_291)
    }

    /// Lo que manda el gateway desde el 29-nov (`LEGACY_COMPAT_QUOTA` en `gateway/src/mail/routes.ts`).
    @Test func respuestaDeHoy_conElCupoFijo_seLee() throws {
        let info = try decode("""
        {"address":"auto+abcdefghjk@yalainbox.com","pro":true,"trial_limit":2147483647,"trial_used":0,"skipped_quota":0,
         "last_received_at_ms":null,"gmail_confirmation":null,"gmail_link":null}
        """)
        #expect(info.address == "auto+abcdefghjk@yalainbox.com")
    }

    /// Cuando el gateway deje de mandar los cuatro campos, la app no se rompe. Con el modelo de antes, que los pedía
    /// obligatorios, esta respuesta no decodificaba y la pantalla se quedaba en «No pudimos cargar tu dirección».
    @Test func respuestaSinCupo_seLee() throws {
        let info = try decode(#"{"address":"auto+abcdefghjk@yalainbox.com","last_received_at_ms":null,"gmail_confirmation":null}"#)
        #expect(info.address == "auto+abcdefghjk@yalainbox.com")
        #expect(info.gmailLink == nil)
    }

    /// El modo de prueba contesta como un servidor viejo con el cupo agotado (ver la cabecera).
    @Test func elModoDePrueba_contestaConElCupoViejoAgotado() throws {
        let view = try CorreoBancoGratisSource.read("Yala/App/Views/Settings/BankEmailForwardingView.swift")
        #expect(view.contains(#""pro":false"#) && view.contains(#""trial_used":5"#) && view.contains(#""skipped_quota":10"#),
                "`uiTestInfo` tiene que decodificar la respuesta vieja con el cupo agotado, o el XCUITest no distingue.")
        let info = BankEmailModel.uiTestInfo(withGmailCode: true)
        #expect(info.address == "auto+k7m2xq9wpb@yalainbox.com")
        #expect(info.gmailConfirmation?.code == "482913765")
    }
}

@Suite("Correo del banco gratis · la pantalla sin cupo ni Pro")
struct CorreoBancoGratisScreenTests {
    /// Lo que pintaba el cupo y la salida a Yala Pro. Ninguno puede volver a la vista.
    private static let forbiddenInView = [
        "L10n.BankEmail.seePro", "L10n.BankEmail.proLine", "L10n.BankEmail.trialExhausted", "L10n.BankEmail.skipped",
        "L10n.BankEmail.trialUsed", "SubscriptionView", "bank_email_quota", "bank_email_see_pro", "BankEmailCopy",
        "info.pro", "trialUsed", "trialLimit", "skippedQuota",
    ]

    @Test func laVista_noPintaCupoNiSinLeerNiYalaPro() throws {
        // Integraciones 2.4 (parte 2): la dirección de Yala y los correos se pintan en el paso de la guía nueva.
        let view = CorreoBancoGratisSource.codeOnly(try CorreoBancoGratisSource.read(
            "Yala/App/Views/Settings/IntegracionesGuia/IntegracionGuiaPasoView.swift"))
        for forbidden in Self.forbiddenInView {
            #expect(!view.contains(forbidden), "La pantalla del correo del banco vuelve a mirar el cupo o Pro: \(forbidden).")
        }
        // Control: la lectura es del fichero bueno (sigue pintando la dirección y las guías).
        #expect(view.contains("integracion_guia_address") && view.contains("BankEmailProvider.allCases"))
    }

    @Test func elModelo_noDependeDelCupo() throws {
        let client = CorreoBancoGratisSource.codeOnly(try CorreoBancoGratisSource.read("Yala/Services/BankEmail/BankEmailClient.swift"))
        for forbidden in ["let pro:", "trialLimit", "trialUsed", "skippedQuota", "\"trial_limit\"", "\"skipped_quota\""] {
            #expect(!client.contains(forbidden), "`BankEmailAddressInfo` vuelve a leer el cupo: \(forbidden).")
        }
        #expect(client.contains("struct BankEmailAddressInfo"))
    }

    /// Las claves quedan en `Localizable.strings` hasta su ticket (`tickets/backlog/2026-11-29-textos-sin-uso-cupo-correo-banco.md`),
    /// pero nadie las lee: sin accesor no hay camino para pintarlas.
    @Test func losTextosDelCupo_yaNoTienenAccesor() throws {
        let l10n = CorreoBancoGratisSource.codeOnly(try CorreoBancoGratisSource.read("Yala/Utils/L10n+BankEmail.swift"))
        for key in ["bankEmail.seePro", "bankEmail.proLine", "bankEmail.trialExhausted", "bankEmail.skipped", "bankEmail.trialUsed"] {
            #expect(!l10n.contains("\"\(key)\""), "\(key) vuelve a tener accesor.")
        }
        #expect(l10n.contains("\"bankEmail.title\""))
    }
}

enum CorreoBancoGratisSource {
    /// `YalaTests/CorreoBancoGratis/<este>.swift` → raíz del repo.
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func read(_ relative: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    /// Sin comentarios de línea: documentar lo retirado no puede poner rojo el scan.
    static func codeOnly(_ code: String) -> String {
        code.split(separator: "\n").map { line -> Substring in
            if let range = line.range(of: "//") { return line[..<range.lowerBound] }
            return line
        }.joined(separator: "\n")
    }
}
