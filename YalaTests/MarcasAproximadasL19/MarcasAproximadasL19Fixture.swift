//
//  MarcasAproximadasL19Fixture.swift
//  YalaTests
//
//  Piezas comunes del lote L19 (marcas «≈» y cifras que cuadran): dos monedas, una con la conversión exacta y otra
//  con una tasa dudosa. La fecha y el calendario son fijos: ninguna prueba depende de `.now`.
//

import Foundation
import SwiftData
@testable import Yala

@MainActor
enum MarcasL19 {
    /// Calendario fijo (gregoriano, zona de Lima, la semana empieza el lunes).
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        cal.firstWeekday = 2
        return cal
    }()

    /// El conversor de la prueba: USD → PEN a 4, con calidad de tabla estática (aproximada).
    static let dudoso = MockCurrencyConverter(fixedRate: 4, quality: .staticFallback)
    /// El mismo conversor con la tasa exacta: el control positivo de cada caso.
    static let exacto = MockCurrencyConverter(fixedRate: 4, quality: .exact)

    static func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour)) ?? Date(timeIntervalSince1970: 0)
    }

    /// Mes entero, cerrado en 23:59:59 del último día (la regla de `DateInterval` del CLAUDE.md).
    static func month(_ y: Int, _ m: Int) -> DateInterval {
        let start = calendar.date(from: DateComponents(year: y, month: m, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    /// Gasto en soles, guardado en soles: no pasa por el conversor y es exacto.
    static func gastoEnSoles(
        _ context: ModelContext, _ amount: Double, on date: Date, category: YalaCategory?, account: Account
    ) -> TransactionItem {
        let tx = TransactionItem(
            date: date, amount: -amount, currencyCode: "PEN", note: "",
            category: category, account: account, tags: [],
            amountInPreferredCurrency: -amount, preferredCurrencyCode: "PEN",
            isExchangeRateProvisional: false
        )
        context.insert(tx)
        return tx
    }

    /// Gasto en dólares que se guardó convertido a OTRA divisa preferida: sumado en soles se reconvierte desde el nativo
    /// con el conversor, y la duda es la de esa conversión (`CashFlowCalculator.resolvedAmount`, segunda rama).
    static func gastoEnDolares(
        _ context: ModelContext, _ amount: Double, on date: Date, category: YalaCategory?, account: Account
    ) -> TransactionItem {
        let tx = TransactionItem(
            date: date, amount: -amount, currencyCode: "USD", note: "",
            category: category, account: account, tags: [],
            amountInPreferredCurrency: -amount, preferredCurrencyCode: "USD",
            isExchangeRateProvisional: false
        )
        context.insert(tx)
        return tx
    }
}
