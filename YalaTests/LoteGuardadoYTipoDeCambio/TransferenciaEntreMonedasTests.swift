//
//  TransferenciaEntreMonedasTests.swift
//  YalaTests / LoteGuardadoYTipoDeCambio
//
//  YAL-775 (decisión de Jürgen, 27-dic-2026): pasar soles a la cuenta en dólares cuenta como comprar dólares, al tipo de
//  cambio de la transferencia. Antes el cálculo la saltaba, los lotes no cubrían el saldo y la tarjeta «Pérdida por tipo de
//  cambio» desaparecía del Panel. El par lo crea `TransferPairFactory`, la pieza del formulario.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct TransferenciaEntreMonedasTests {

    /// El dólar de hoy a 3.50, el del día de la transferencia a 3.70 y el euro siempre a 4.
    nonisolated private struct Tasas: CurrencyConverting {
        func tasa(_ code: String, hoy: Bool) -> Decimal {
            switch code {
            case "USD": return Decimal(hoy ? 350 : 370) / 100
            case "EUR": return 4
            default: return 1
            }
        }
        func convert(_ a: Decimal, from: String, to: String, on date: Date) -> Decimal {
            convertChecked(a, from: from, to: to, on: date).amount
        }
        func convertWithLatestRate(_ a: Decimal, from: String, to: String) -> Decimal {
            convertCheckedWithLatestRate(a, from: from, to: to).amount
        }
        func convertChecked(_ a: Decimal, from: String, to: String, on date: Date) -> (amount: Decimal, quality: RateQuality) {
            (a * tasa(from, hoy: false) / tasa(to, hoy: false), .exact)
        }
        func convertCheckedWithLatestRate(_ a: Decimal, from: String, to: String) -> (amount: Decimal, quality: RateQuality) {
            (a * tasa(from, hoy: true) / tasa(to, hoy: true), .exact)
        }
    }

    @MainActor
    private struct Escena {
        let context: ModelContext
        let soles: Account
        let dolares: Account
        let otra: Account
        let subcategoria: Subcategory

        func resumen(ocultando ocultas: Set<PersistentIdentifier> = []) throws -> FXPnLLogic.Summary? {
            let filas = try context.fetch(FetchDescriptor<TransactionItem>())
            let desglose = LiveBalanceCalculator.liveBalanceBreakdown(
                accounts: try context.fetch(FetchDescriptor<Account>()), transactions: filas,
                preferredCurrencyCode: "PEN", excludedAccountIDs: ocultas, converter: Tasas())
            return FXPnLLogic.summary(transactions: filas, breakdown: desglose, converter: Tasas())
        }

        /// Una transferencia como la crea el formulario: el importe que sale y el que entra los pone la persona.
        func transfiere(_ sale: Decimal, de origen: Account, _ entra: Decimal, a destino: Account, dia: Int) {
            func pata(_ monto: Decimal, _ cuenta: Account) -> (monto: Double, preferido: Double) {
                let preferido = Tasas().convert(monto, from: cuenta.currencyCode, to: "PEN", on: .now)
                return ((monto as NSDecimalNumber).doubleValue, (preferido as NSDecimalNumber).doubleValue)
            }
            let out = pata(-sale, origen), entrada = pata(entra, destino)
            TransferPairFactory.insertNewPair(
                TransferPairFactory.Legs(
                    outflowSubcategory: subcategoria, inflowSubcategory: subcategoria, preferredCode: "PEN",
                    outAmount: out.monto, outAmountInPreferred: out.preferido, outRate: 1, outIsExact: true,
                    inAmount: entrada.monto, inAmountInPreferred: entrada.preferido, inRate: 1, inIsExact: true),
                source: origen, destination: destino, date: TransferenciaEntreMonedasTests.dia(dia), note: "", tags: [],
                context: context)
        }

        func movimiento(_ monto: Double, en cuenta: Account, dia: Int, enSoles: Double) {
            let tx = TransactionItem(
                date: TransferenciaEntreMonedasTests.dia(dia), amount: monto, currencyCode: cuenta.currencyCode,
                account: cuenta, amountInPreferredCurrency: enSoles, preferredCurrencyCode: "PEN")
            context.insert(tx)
        }
    }

    private static func dia(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_700_000_000 + Double(n) * 86_400) }

    private func escena(otraMoneda: String = "EUR") throws -> Escena {
        let context = try makeTestContext()
        func cuenta(_ nombre: String, _ moneda: String) -> Account {
            let cuenta = Account(name: nombre, currencyCode: moneda, colorHex: "#000000", iconName: "x", type: "bank")
            context.insert(cuenta)
            return cuenta
        }
        let categoria = Yala.Category(name: "Otros", colorHex: "#FF0000", isIncome: false)
        context.insert(categoria)
        let subcategoria = Subcategory(name: "Transferencia", category: categoria)
        context.insert(subcategoria)
        let escena = Escena(context: context, soles: cuenta("Soles", "PEN"), dolares: cuenta("Dólares", "USD"),
                            otra: cuenta("Otra", otraMoneda), subcategoria: subcategoria)
        try context.save()
        return escena
    }

    private func casi(_ a: Decimal, _ b: Decimal) -> Bool { abs(a - b) <= Decimal(1) / 100 }

    @Test("Pasar soles a dólares es una compra al cambio de la transferencia, y la tarjeta sale")
    func desdeSoles_esUnaCompra() throws {
        let e = try escena()
        e.movimiento(100, en: e.dolares, dia: 1, enSoles: 360)
        // 380 soles por 100 dólares: a 3.80, no al 3.70 del mercado de ese día.
        e.transfiere(380, de: e.soles, 100, a: e.dolares, dia: 2)
        try e.context.save()
        let resumen = try #require(try e.resumen())
        let fila = try #require(resumen.rows.first)
        #expect(resumen.rows.count == 1)
        #expect(fila.nativeBalance == 200)
        #expect(casi(fila.costBasis, 740))
        #expect(casi(resumen.totalPnL, -40))
        #expect(FXPnLLogic.shouldPresent(resumen))
    }

    @Test("Con la cuenta en soles oculta en el Panel sigue siendo una compra")
    func desdeUnaCuentaOculta_sigueSiendoCompra() throws {
        let e = try escena()
        e.transfiere(380, de: e.soles, 100, a: e.dolares, dia: 2)
        try e.context.save()
        let resumen = try #require(try e.resumen(ocultando: [e.soles.persistentModelID]))
        #expect(casi(resumen.totalPnL, -30))
    }

    @Test("Desde una tercera moneda, cuesta lo que valían los euros que salieron")
    func desdeOtraMonedaExtranjera_cuestaLoQueSalio() throws {
        let e = try escena()
        e.transfiere(95, de: e.otra, 100, a: e.dolares, dia: 2)
        try e.context.save()
        let fila = try #require(try e.resumen()?.rows.first { $0.code == "USD" })
        #expect(casi(fila.costBasis, 380))
    }

    @Test("Entre dos cuentas en dólares no se compra nada: el coste es el de la primera entrada")
    func entreCuentasDeLaMismaMoneda_noCuenta() throws {
        let e = try escena(otraMoneda: "USD")
        e.movimiento(100, en: e.otra, dia: 1, enSoles: 360)
        e.transfiere(100, de: e.otra, 100, a: e.dolares, dia: 2)
        try e.context.save()
        let fila = try #require(try e.resumen()?.rows.first)
        #expect(casi(fila.costBasis, 360))
        // Y si la otra cuenta está oculta, no se sabe qué costaron: la divisa no sale, como antes.
        #expect(try e.resumen(ocultando: [e.otra.persistentModelID]) == nil)
    }

    @Test("Pagar una deuda en dólares desde la cuenta en soles la reduce")
    func pagarUnaDeudaEnDolares_laReduce() throws {
        let e = try escena()
        e.movimiento(-300, en: e.dolares, dia: 1, enSoles: -1_080)
        e.transfiere(380, de: e.soles, 100, a: e.dolares, dia: 2)
        try e.context.save()
        let fila = try #require(try e.resumen()?.rows.first)
        #expect(fila.nativeBalance == -200)
        #expect(casi(fila.costBasis, -720))
    }

    @Test("Sin la pata que sale no se sabe de qué moneda vino: no se inventa una compra")
    func sinLaOtraPata_noSeInventa() throws {
        let e = try escena()
        e.transfiere(380, de: e.soles, 100, a: e.dolares, dia: 2)
        try e.context.save()
        for tx in try e.context.fetch(FetchDescriptor<TransactionItem>()) where tx.amount < 0 { e.context.delete(tx) }
        try e.context.save()
        #expect(try e.resumen() == nil)
    }
}
