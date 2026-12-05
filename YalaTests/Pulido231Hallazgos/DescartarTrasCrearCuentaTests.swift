//
//  DescartarTrasCrearCuentaTests.swift
//  YalaTests
//
//  Pulido 2.3.1, punto 3: cerrar «Nuevo gasto» (Grupos) o «Nuevo registro» sin haber cambiado nada no pregunta, aunque
//  la hoja de cuentas haya creado una cuenta. Con algo cambiado, sigue preguntando.
//

import Foundation
import Testing

@testable import Yala

struct DescartarTrasCrearCuentaTests {

    /// Una foto mínima con la misma forma que las del formulario: campos que la persona escribe y la cuenta.
    private struct Foto: Equatable {
        var amount: Double
        var note: String
        var account: String?
    }

    private let abierta = Foto(amount: 0, note: "", account: nil)

    // MARK: - Sin cambios: no pregunta

    @Test func sinCambios_cerrarNoPregunta() {
        #expect(!GroupFormDiscardLogic.asksBeforeDiscarding(current: abierta, baseline: abierta))
    }

    @Test func sinCambios_trasCrearCuenta_cerrarNoPregunta() {
        var ahora = abierta
        let antes = ahora
        ahora.account = "cuenta-nueva"
        let foto = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: abierta, beforePick: antes, afterPick: ahora)
        #expect(foto == ahora)
        #expect(!GroupFormDiscardLogic.asksBeforeDiscarding(current: ahora, baseline: foto))
    }

    // MARK: - Con cambios: pregunta

    @Test func conCambios_cerrarPregunta() {
        var ahora = abierta
        ahora.amount = 25
        #expect(GroupFormDiscardLogic.asksBeforeDiscarding(current: ahora, baseline: abierta))
    }

    @Test func conCambios_trasCrearCuenta_cerrarSiguePreguntando() {
        var ahora = abierta
        ahora.note = "Taxi"
        let antes = ahora
        ahora.account = "cuenta-nueva"
        let foto = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: abierta, beforePick: antes, afterPick: ahora)
        #expect(foto == abierta)
        #expect(GroupFormDiscardLogic.asksBeforeDiscarding(current: ahora, baseline: foto))
    }

    @Test func trasCrearCuenta_escribirDespues_pregunta() {
        var ahora = abierta
        let antes = ahora
        ahora.account = "cuenta-nueva"
        let foto = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: abierta, beforePick: antes, afterPick: ahora)
        ahora.amount = 10
        #expect(GroupFormDiscardLogic.asksBeforeDiscarding(current: ahora, baseline: foto))
    }

    @Test func sinFotoDePartida_sigueSinFoto() {
        let foto = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: Foto?.none, beforePick: abierta, afterPick: abierta)
        #expect(foto == nil)
    }

    // MARK: - Cableado

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// La hoja avisa ANTES de poner la cuenta creada: así el formulario lee la foto de antes.
    @Test func laHojaAvisaAntesDePonerLaCuenta() throws {
        let s = try source("Yala/App/Views/Transactions/AccountSelectorSheet.swift")
        let aviso = try #require(s.range(of: "onCreatedAccount?(created)"))
        let pone = try #require(s.range(of: "selectedAccount = created"))
        #expect(aviso.lowerBound < pone.lowerBound)
    }

    @Test func nuevoGastoDeGrupos_usaElAviso() throws {
        let s = try source("Yala/App/Views/Groups/GroupExpenseFormView.swift")
        #expect(s.contains("onCreatedAccount: adoptCreatedAccount"))
        #expect(s.contains("GroupFormDiscardLogic.baselineAfterCreatedAccount("))
    }

    @Test func nuevoRegistro_usaElAvisoEnLasTresHojas() throws {
        let s = try source("Yala/App/Views/Transactions/NewTransactionView.swift")
        #expect(s.contains("adoptCreatedAccount($0, into: \\.selectedAccount)"))
        #expect(s.contains("adoptCreatedAccount($0, into: \\.sourceAccount)"))
        #expect(s.contains("adoptCreatedAccount($0, into: \\.destinationAccount)"))
        // La foto del borrador va con la del formulario: si no, al volver a abrirlo preguntaría por la cuenta.
        let cuerpo = try #require(s.range(of: "private func adoptCreatedAccount("))
        let resto = s[cuerpo.lowerBound...].prefix(700)
        #expect(resto.contains("draft?.baseline = formBaseline"))
    }
}
