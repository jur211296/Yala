//
//  AvisoEjemploEnTuIdiomaTests.swift
//  YalaTests
//
//  «Probar con un aviso de ejemplo» (Ajustes › Avisos del banco), encargo del 29-nov-2026: el texto del ejemplo seguía en
//  español en los 16 idiomas. Ahora se ENSEÑA en el idioma de la app, también los de los bancos de Perú, y la prueba sigue
//  LEYENDO el original en español, porque las reglas del lector solo entienden español. Las dos versiones llevan las
//  mismas piezas (importe, comercio o persona, tarjeta), así que el resultado de la prueba casa con lo que se ve.
//

import Foundation
import Testing

@testable import Yala

@Suite("Aviso de ejemplo en el idioma de la app")
struct AvisoEjemploEnTuIdiomaTests {

    /// El texto de una clave en un idioma concreto, sin depender del idioma del simulador.
    private static func text(in code: String) -> (String, [String]) -> String {
        guard let path = Bundle.main.path(forResource: code, ofType: "lproj"), let bundle = Bundle(path: path) else {
            return { key, _ in "SIN-BUNDLE-\(code)-\(key)" }
        }
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: code))
        return { key, arguments in L10n.CapturaAtajoParte2.Bank.sample(key, arguments, resolution: resolution) }
    }

    /// Los casos: cada banco de Perú (con el sol) y «Tu banco o app» fuera de Perú (en dólares).
    private static let cases: [(bank: BankNoticeBank, region: String, currency: String)] =
        BankNoticeBank.allCases.map { ($0, "PE", "PEN") } + [(.other, "US", "USD")]

    @Test(arguments: SupportedLocale.allCases.map(\.code))
    func cadaIdioma_llevaLasMismasPiezasQueLoQueSeLee(_ code: String) {
        let text = Self.text(in: code)
        for item in Self.cases {
            let shown = BankNoticeChoiceLogic.displayText(
                for: item.bank, regionCode: item.region, mainCurrencyCode: item.currency, text: text)
            let read = BankNoticeChoiceLogic.sampleText(
                for: item.bank, regionCode: item.region, mainCurrencyCode: item.currency)
            let parts = item.region == "PE"
                ? BankNoticeSamples.parts(for: item.bank)
                : BankNoticeChoiceLogic.genericParts(regionCode: item.region, mainCurrencyCode: item.currency)
            for piece in [parts.amount, parts.who] + (parts.card.isEmpty ? [] : ["****" + parts.card]) {
                #expect(shown.contains(piece), "\(code)/\(item.bank): falta «\(piece)» en «\(shown)»")
                #expect(read.contains(piece), "\(item.bank): lo que se lee no lleva «\(piece)»: «\(read)»")
            }
            #expect(!shown.contains("atajoParte2."), "\(code)/\(item.bank): clave sin traducir: \(shown)")
            #expect(!shown.contains("%"), "\(code)/\(item.bank): formato sin rellenar: \(shown)")
            #expect(shown.split(separator: "\n").count == 2, "\(code)/\(item.bank): sin título y cuerpo: \(shown)")
        }
    }

    /// En español neutro, lo que se ve es exactamente lo que lee la prueba: el texto de siempre.
    @Test(arguments: ["es", "es-419"])
    func enEspanolNeutro_loQueSeVeEsLoQueSeLee(_ code: String) {
        let text = Self.text(in: code)
        for item in Self.cases {
            let shown = BankNoticeChoiceLogic.displayText(
                for: item.bank, regionCode: item.region, mainCurrencyCode: item.currency, text: text)
            let read = BankNoticeChoiceLogic.sampleText(
                for: item.bank, regionCode: item.region, mainCurrencyCode: item.currency)
            #expect(shown == read, "\(code)/\(item.bank)")
        }
    }

    /// Fuera del español, el ejemplo ya no está en español (el fallo que traía el encargo).
    @Test(arguments: SupportedLocale.allCases.map(\.code).filter { !$0.hasPrefix("es") })
    func fueraDelEspanol_elEjemploNoVaEnEspanol(_ code: String) {
        let text = Self.text(in: code)
        for item in Self.cases {
            let shown = BankNoticeChoiceLogic.displayText(
                for: item.bank, regionCode: item.region, mainCurrencyCode: item.currency, text: text)
            for spanish in ["Realizaste", "te envió", "Plineaste", "Compra por", "Compra aprobada",
                            "Consumo de", "con tu tarjeta", "Tu banco"] {
                #expect(!shown.contains(spanish), "\(code)/\(item.bank): sigue en español: \(shown)")
            }
        }
    }

    @Test func enIngles_elDeEstadosUnidosSeLeeComoUnAvisoNormal() {
        let shown = BankNoticeChoiceLogic.displayText(
            for: .other, regionCode: "US", mainCurrencyCode: "USD", text: Self.text(in: "en"))
        #expect(shown == "Your bank\nYou paid USD 25.00 at CAFE CENTRAL with your card ****3456.")
    }

    /// La prueba sigue entendiendo lo que lee: el texto en español que casa con las reglas, con las mismas piezas.
    @Test(arguments: BankNoticeBank.allCases)
    func loQueSeLee_loEntiendenLasReglas_conElImporteDeLasPiezas(_ bank: BankNoticeBank) throws {
        let read = BankNoticeChoiceLogic.sampleText(for: bank, regionCode: "PE", mainCurrencyCode: "PEN")
        let reading = try #require(BankNoticeParser.read(read, bankHint: bank))
        guard case .movement(let movement, _) = reading else {
            Issue.record("\(bank): las reglas no leyeron un movimiento en «\(read)»")
            return
        }
        let amount = BankNoticeSamples.parts(for: bank).amount.replacingOccurrences(of: "S/ ", with: "")
        #expect(movement.amount == Decimal(string: amount), "\(bank): \(movement.amount) frente a \(amount)")
    }
}
