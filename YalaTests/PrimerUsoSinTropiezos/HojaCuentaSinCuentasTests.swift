//
//  HojaCuentaSinCuentasTests.swift
//  YalaTests
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026). Un usuario nuevo sin cuentas tocaba «Cuenta» en Nuevo registro o en
//  Nuevo gasto de un grupo y la hoja solo decía «Aún no tienes cuentas», sin botón: la salida era descartar lo escrito e
//  ir al Panel. Ahora, sin ninguna cuenta, la hoja ofrece «Crea tu primera cuenta» y vuelve con la cuenta puesta.
//
//  Se fija la decisión (`AccountSelectorEmptyOffer`) y el cableado de la hoja, leído del código porque las vistas no se
//  montan aquí. El recorrido entero lo fija `HojaCuentaSinCuentasUITests`.
//

import Foundation
import Testing
@testable import Yala

@Suite("Hoja «Cuenta» sin cuentas")
struct HojaCuentaSinCuentasTests {

    // MARK: - Qué ofrece la hoja vacía

    @Test func sinNingunaCuenta_ofreceCrearLaPrimera() {
        #expect(AccountSelectorEmptyOffer.decide(
            showsNoAccount: true, hasAnyActiveAccount: false, offersCreatingAccount: false) == .createFirst)
    }

    @Test func conCuentasQueNoPasanElFiltro_elVacioDeSiempre() {
        #expect(AccountSelectorEmptyOffer.decide(
            showsNoAccount: true, hasAnyActiveAccount: true, offersCreatingAccount: false) == .empty)
    }

    @Test func destinoDeTransferencia_sigueOfreciendoOtraCuenta() {
        #expect(AccountSelectorEmptyOffer.decide(
            showsNoAccount: true, hasAnyActiveAccount: true, offersCreatingAccount: true) == .createAnother)
        #expect(AccountSelectorEmptyOffer.decide(
            showsNoAccount: true, hasAnyActiveAccount: false, offersCreatingAccount: true) == .createAnother)
    }

    @Test func conFilas_laLista() {
        for any in [true, false] {
            for offers in [true, false] {
                #expect(AccountSelectorEmptyOffer.decide(
                    showsNoAccount: false, hasAnyActiveAccount: any, offersCreatingAccount: offers) == .list)
            }
        }
    }

    // MARK: - La cuenta creada

    @Test func sinDivisaFija_laCuentaCreadaSePone() {
        #expect(AccountSelectorEmptyOffer.acceptsCreated(currencyCode: "USD", currencyFilter: nil))
    }

    @Test func conDivisaFija_soloSiCasa() {
        #expect(AccountSelectorEmptyOffer.acceptsCreated(currencyCode: "PEN", currencyFilter: "PEN"))
        #expect(AccountSelectorEmptyOffer.acceptsCreated(currencyCode: "pen", currencyFilter: "PEN"))
        #expect(!AccountSelectorEmptyOffer.acceptsCreated(currencyCode: "USD", currencyFilter: "PEN"))
    }

    // MARK: - Cableado

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func code(_ relative: String) throws -> String {
        let source = try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
        return source.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") && !$0.hasPrefix("///") }
            .joined(separator: " ")
    }

    private static let sheet = "Yala/App/Views/Transactions/AccountSelectorSheet.swift"

    /// La hoja decide con la lógica, mirando TODAS las cuentas activas (no las filtradas), y su botón abre el mismo
    /// formulario que «Crear otra cuenta».
    @Test func laHoja_ofreceLaPrimeraCuentaConElBotonDeCrear() throws {
        let code = try Self.code(Self.sheet)
        #expect(code.contains("hasAnyActiveAccount: !viewModel.activeAccounts.isEmpty"))
        let rama = try #require(code.range(of: "} else if emptyOffer == .createFirst {"))
        let cuerpo = String(code[rama.upperBound...].prefix(420))
        #expect(cuerpo.contains("actionTitle: L10n.Panel.createFirstAccount"))
        #expect(cuerpo.contains("action: startCreatingAccount"))
        #expect(cuerpo.contains("actionAccessibilityIdentifier: \"account_selector_create_first\""))
    }

    /// Con divisa fija solo se pone una cuenta de esa divisa: el gasto de grupo no puede quedar con otra.
    @Test func laCuentaCreada_respetaLaDivisaFija() throws {
        let code = try Self.code(Self.sheet)
        let pick = try #require(code.range(of: "private func pickCreatedAccount() {"))
        let cuerpo = String(code[pick.upperBound...].prefix(600))
        let guarda = try #require(cuerpo.range(of: "AccountSelectorEmptyOffer.acceptsCreated("))
        let pone = try #require(cuerpo.range(of: "selectedAccount = created"))
        #expect(guarda.lowerBound < pone.lowerBound)
        #expect(cuerpo.contains("currencyFilter: currencyFilter"))
    }
}
