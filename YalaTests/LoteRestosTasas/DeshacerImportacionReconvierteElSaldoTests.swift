//
//  DeshacerImportacionReconvierteElSaldoTests.swift
//  YalaTests
//
//  Restos del lote de tasas 2.4, pieza 3 — ticket `import-undo-restores-initial-balance-date-without-reconverting`.
//
//  Importar registros más antiguos que el saldo inicial retrasa su fecha, y «Deshacer importación» la devuelve
//  (`ImportUndoService.performUndo`, paso 2). La fecha es una entrada de la conversión: sin reconvertir, el saldo de una
//  cuenta en otra divisa quedaba convertido con la tasa del día al que lo movió la importación. Lo encontró el detector
//  `EntradaDeConversionSinRecalcularTests` del lote L18, que lo tenía exento hasta este arreglo.
//
//  El registro de deshacer se escribe a mano: así el caso no depende del import de CSV (que reconvierte por su lado) y
//  solo mide el paso 2. Su único movimiento no casa con nada del store, a propósito: el paso 1 no borra nada.
//
//  Mutante verificado: quitar `transaction.recalculatePreferredCurrency(context: context)` de `performUndo` → cae
//  `deshacer_reconvierteConLaTasaDeLaFechaDevuelta` (el importe conserva la tasa del día de la importación). Sin el
//  arreglo, el detector del L18 sin la exención también cae.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Restos de tasas · deshacer una importación reconvierte el saldo inicial", .serialized)
@MainActor
struct DeshacerImportacionReconvierteElSaldoTests {

    private static func noonUTC(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var c = DateComponents()
        c.year = year; c.month = month; c.day = day; c.hour = 12
        c.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: c) ?? .distantPast
    }

    /// La fecha que tenía el saldo inicial antes del import, y la que le puso el import (más antigua).
    private static let originalDay = noonUTC(2026, 3, 10)
    private static let importDay = noonUTC(2025, 6, 2)

    /// Las tasas de cada día, con la preferida del entorno siempre presente y DISTINTA entre los dos días: si
    /// coincidieran, el importe convertido sería el mismo con el bug dentro. Por asignación (`testing.md`).
    private static func rates(original: Bool) -> [String: Double] {
        var r: [String: Double] = original
            ? ["USD": 1.0, "EUR": 0.9, "PEN": 3.5]
            : ["USD": 1.0, "EUR": 0.5, "PEN": 3.9]
        let preferred = CurrencyDefaults.currentPreferred
        r[preferred] = r[preferred] ?? (original ? 2.0 : 4.0)
        return r
    }

    private var foreign: String { CurrencyDefaults.currentPreferred == "USD" ? "EUR" : "USD" }

    private func withUndoFile(_ body: () async throws -> Void) async throws {
        let previous = ImportUndoService.fileURL
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("undo-restos-\(UUID().uuidString)")
        ImportUndoService.fileURL = dir.appendingPathComponent("ultimo.json")
        defer {
            ImportUndoService.fileURL = previous
            do { try FileManager.default.removeItem(at: dir) } catch { /* puede no existir */ }
        }
        try await body()
    }

    @Test("el saldo inicial devuelto a su fecha se convierte con la tasa de esa fecha, no la del import")
    func deshacer_reconvierteConLaTasaDeLaFechaDevuelta() async throws {
        try await withUndoFile {
            let context = try makeTestContext()
            let ratesOriginal = Self.rates(original: true)
            let ratesImport = Self.rates(original: false)
            _ = try makeTestExchangeRate(context: context, dateKey: "2026-03-10", rates: ratesOriginal)
            _ = try makeTestExchangeRate(context: context, dateKey: "2025-06-02", rates: ratesImport)

            let account = Account(name: "Cuenta ajena", currencyCode: foreign, colorHex: "#6366F1",
                                  iconName: "creditcard", type: "General")
            context.insert(account)
            // El saldo tal como lo deja el import: movido al día del import y convertido con su tasa.
            let saldo = TransactionItem(date: Self.importDay, amount: 100, currencyCode: foreign)
            saldo.account = account
            saldo.balanceAdjustmentType = "initial_balance"
            context.insert(saldo)
            try context.save()
            saldo.recalculatePreferredCurrency(context: context)
            try context.save()

            let preferred = CurrencyDefaults.currentPreferred
            let atImportRate = try 100 * #require(ratesImport[preferred]) / #require(ratesImport[foreign])
            let atOriginalRate = try 100 * #require(ratesOriginal[preferred]) / #require(ratesOriginal[foreign])
            // Premisas: el saldo sale convertido con la tasa del import, y las dos tasas separan los dos casos.
            #expect(abs(saldo.amountInPreferredCurrency - atImportRate) < 0.001)
            #expect(abs(atImportRate - atOriginalRate) > 1)

            let now = Date.now
            ImportUndoService.save(ImportUndoRecord(
                importedAt: now,
                windowStart: now.addingTimeInterval(-3_600),
                windowEnd: now.addingTimeInterval(-3_599),
                transactions: [.init(createdAt: now.addingTimeInterval(-3_600), date: Self.importDay, amount: -1)],
                categories: [], subcategoryIDs: [], tagIDs: [], accountIDs: [],
                initialBalanceDates: [.init(accountID: account.shortcutID, previousDate: Self.originalDay)]))

            try await ImportUndoService.undo(in: context, now: now)

            #expect(saldo.date == Self.originalDay, "premisa: el deshacer devolvió la fecha")
            #expect(abs(saldo.amountInPreferredCurrency - atOriginalRate) < 0.001,
                    "el saldo devuelto sigue convertido con la tasa del día de la importación")
            #expect(abs(saldo.exchangeRate - atOriginalRate / 100) < 0.000_01)
            #expect(!saldo.isExchangeRateProvisional, "había tasa exacta para la fecha devuelta")
        }
    }
}
