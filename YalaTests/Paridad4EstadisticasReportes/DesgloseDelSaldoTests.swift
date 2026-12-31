//
//  DesgloseDelSaldoTests.swift
//  YalaTests
//
//  PANEL-33 (YAL-891): lo que pone cada cuenta en «Tu saldo hoy» suma el saldo grande, y lo que queda fuera dice por qué.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · Qué cuentas suman en el saldo")
struct DesgloseDelSaldoTests {

    private func cuenta(
        _ nombre: String, _ tipo: AccountType = .savings, divisa: String = "PEN", excluida: Bool = false
    ) -> Account {
        Account(name: nombre, currencyCode: divisa, colorHex: "#6366F1", iconName: "creditcard", type: tipo.rawValue,
                excludeFromStatistics: excluida)
    }

    private func movimiento(_ importe: Double, _ cuenta: Account, dias: Int = -1) -> TransactionItem {
        TransactionItem(
            date: Date.now.addingTimeInterval(TimeInterval(86_400 * dias)), amount: importe,
            currencyCode: cuenta.currencyCode, note: "", account: cuenta, tags: [],
            amountInPreferredCurrency: importe, preferredCurrencyCode: cuenta.currencyCode)
    }

    private func aportes(
        _ cuentas: [Account], total: [Account], _ movimientos: [TransactionItem],
        converter: MockCurrencyConverter? = nil
    ) -> [DesgloseDelSaldo.Aporte] {
        var suma = DesgloseDelSaldo.Suma(cuentas: cuentas, totalAccountIDs: Set(total.map(\.persistentModelID)))
        movimientos.forEach { suma.sumar($0) }
        return suma.aportes(cuentas: cuentas, divisaPrincipal: "PEN", converter: converter ?? MockCurrencyConverter())
    }

    /// Ahorros 2.000, tarjeta −300 y dólares: las filas dan el saldo grande, y lo de mañana no cuenta en ninguno.
    @Test func lasFilasSumanElSaldoGrande() {
        let ahorros = cuenta("Ahorros"), visa = cuenta("Visa", .creditCard), dolares = cuenta("Dólares", divisa: "USD")
        let cuentas = [ahorros, visa, dolares]
        let movimientos = [movimiento(2_000, ahorros), movimiento(-300, visa), movimiento(100, dolares),
                           movimiento(900, ahorros, dias: 3)]
        let converter = MockCurrencyConverter()
        let filas = aportes(cuentas, total: cuentas, movimientos, converter: converter)
        let grande = LiveBalanceCalculator.liveBalance(
            accounts: cuentas, transactions: movimientos, preferredCurrencyCode: "PEN", converter: converter)

        #expect(filas.map(\.nombre) == ["Ahorros", "Visa", "Dólares"])
        #expect(filas[0].importe == 2_000 && filas[1].importe == -300)
        #expect(abs(filas.map(\.importe).reduce(0, +) - grande) < 0.005)
        #expect(filas[0].nativo == nil, "En la divisa principal no se repite la cifra.")
        #expect(filas[2].nativo == .init(importe: 100, divisa: "USD", esAproximado: false))
    }

    /// Una cuenta en dólares con movimientos que siguen en soles: su cifra en dólares sale de una tasa, y lo dice.
    @Test func laCifraEnLaDivisaDeLaCuenta_diceSiEsAproximada() {
        let dolares = cuenta("Dólares", divisa: "USD")
        let enSoles = TransactionItem(
            date: Date.now.addingTimeInterval(-86_400), amount: 900, currencyCode: "PEN", note: "", account: dolares,
            tags: [], amountInPreferredCurrency: 900, preferredCurrencyCode: "PEN")
        let dudosa = MockCurrencyConverter(quality: .staticFallback)
        let conSoles = aportes([dolares], total: [dolares], [movimiento(100, dolares), enSoles], converter: dudosa)
        #expect(conSoles.first?.nativo?.esAproximado == true)
        let soloDolares = aportes([dolares], total: [dolares], [movimiento(100, dolares)], converter: dudosa)
        #expect(soloDolares.first?.nativo?.esAproximado == false && soloDolares.first?.esAproximado == true)
    }

    @Test func laTarjetaNoEsDinero_hastaQueLaPersonaLaEnciende() {
        let ahorros = cuenta("Ahorros"), visa = cuenta("Visa", .creditCard)
        let filas = aportes([ahorros, visa], total: [ahorros, visa], [movimiento(10, ahorros), movimiento(-5, visa)])
        #expect(filas.map { $0.esDinero([:]) } == [true, false])
        #expect(filas.map { $0.esDinero([visa.shortcutID: true, ahorros.shortcutID: false]) } == [false, true])
    }

    @Test func soloSumanLasDelSaldoDelPanel() {
        let ahorros = cuenta("Ahorros"), otra = cuenta("Otra")
        let filas = aportes([ahorros, otra], total: [ahorros], [movimiento(10, ahorros), movimiento(20, otra)])
        #expect(filas.map(\.nombre) == ["Ahorros"])
    }

    @Test func lasQueNoSuman_dicenPorQue() {
        let ahorros = cuenta("Ahorros"), vieja = cuenta("Vieja"), excluida = cuenta("Alcancía", excluida: true)
        vieja.isArchived = true
        let todas = [ahorros, vieja, excluida]
        let fuera = DesgloseDelSaldo.fuera(todas, totalAccountIDs: [ahorros.persistentModelID], filtro: .init())
        #expect(fuera.map(\.nombre) == ["Vieja", "Alcancía"])
        #expect(fuera.map(\.motivo) == [.archivada, .excluida])
    }

    /// Con el Panel filtrado, salen solo las cuentas del filtro.
    @Test func conFiltro_noSalenLasDemas() {
        let vieja = cuenta("Vieja"), excluida = cuenta("Alcancía", excluida: true)
        vieja.isArchived = true
        let fuera = DesgloseDelSaldo.fuera(
            [vieja, excluida], totalAccountIDs: [], filtro: .init(included: [excluida.persistentModelID]))
        #expect(fuera.map(\.nombre) == ["Alcancía"])
        let sinVieja = DesgloseDelSaldo.fuera(
            [vieja, excluida], totalAccountIDs: [], filtro: .init(excluded: [vieja.persistentModelID]))
        #expect(sinVieja.map(\.nombre) == ["Alcancía"])
    }
}
