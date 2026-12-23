//
//  PanelAlAbrirConversionTests.swift
//  YalaTests
//
//  Al abrir, el Panel podía convertir con la tabla de reserva (1 USD = 3,72 PEN) en vez de con el tipo de cambio guardado,
//  y nada lo recalculaba hasta navegar. El conversor recibía el almacén después de dos esperas del arranque, con el Panel
//  ya calculando.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Dinero 2/2 · la conversión del Panel al abrir", .serialized)
@MainActor
struct PanelAlAbrirConversionTests {

    @Test("Sin el almacén sale la tabla de reserva; con él, el tipo de cambio guardado")
    func conYSinAlmacen() throws {
        let schema = Schema([ExchangeRate.self, TransactionItem.self, Account.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(for: schema, configurations: [config]))
        let dayKey = DateFormatter()
        dayKey.dateFormat = "yyyy-MM-dd"
        dayKey.timeZone = TimeZone(identifier: "UTC")
        context.insert(try ExchangeRate(dateKey: dayKey.string(from: .now), base: "USD",
                                        ratesDictionary: ["USD": 1.0, "PEN": 3.55, "EUR": 0.92]))
        let cuenta = Account(name: "Dólares", currencyCode: "USD", colorHex: "#6366F1", iconName: "creditcard.fill",
                             type: "bank")
        context.insert(cuenta)
        let ingreso = TransactionItem(date: .now, amount: 100, currencyCode: "USD", account: cuenta)
        context.insert(ingreso)
        try context.save()

        let converter = CurrencyConverter()
        func saldo() -> Decimal {
            LiveBalanceCalculator.liveBalanceBreakdown(accounts: [cuenta], transactions: [ingreso],
                                                       preferredCurrencyCode: "PEN", converter: converter).convertedTotal
        }
        #expect(abs((saldo() as NSDecimalNumber).doubleValue - 372) < 0.01)
        converter.setContext(context)
        #expect(abs((saldo() as NSDecimalNumber).doubleValue - 355) < 0.01)
    }

    @Test("El arranque da el almacén al conversor antes de su primera espera")
    func elConversorVaAntesDeLaPrimeraEspera() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let codigo = try String(contentsOf: raiz.appendingPathComponent("Yala/App/AppBootstrapper.swift"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        let inicio = try #require(codigo.range(of: "func bootstrap(container: ModelContainer) async {"))
        let cuerpo = codigo[inicio.upperBound...]
        let conversor = try #require(cuerpo.range(of: "currencyConverter.setContext(context)"))
        let espera = try #require(cuerpo.range(of: "await "))
        #expect(conversor.lowerBound < espera.lowerBound)
    }
}
