//
//  LoteL18RateProviders.swift
//  YalaTests
//
//  Proveedores de tasas falsos del lote L18: uno que solo apunta lo que se le pide y otro que además devuelve una fila
//  por día pedido, para que el servicio llegue a GUARDAR (y por tanto a avisar).
//

import Foundation

@testable import Yala

/// Apunta cada `fetchTimeseries` y devuelve lo que diga `rowsPerDay`: `nil` = nada (el servicio no guarda ninguna fila).
final class LoteL18RecordingRateProvider: ExchangeRateProviderProtocol {
    private(set) var timeseriesCalls: [(start: Date, end: Date, symbols: [String])] = []
    /// Las tasas que se devuelven para CADA día del rango pedido. `nil` devuelve un diccionario vacío.
    var rowsPerDay: [String: Double]?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    func fetchLatest(base: String, symbols: [String]) async throws -> LiveRateResult {
        LiveRateResult(rates: rowsPerDay ?? [:], timestamp: nil)
    }

    func fetchTimeseries(
        base: String, symbols: [String], startDate: Date, endDate: Date
    ) async throws -> [String: [String: Double]] {
        timeseriesCalls.append((startDate, endDate, symbols))
        guard let rowsPerDay else { return [:] }
        var out: [String: [String: Double]] = [:]
        var day = startDate
        while day <= endDate {
            out[Self.dateFormatter.string(from: day)] = rowsPerDay
            day = day.addingTimeInterval(86_400)
        }
        out[Self.dateFormatter.string(from: endDate)] = rowsPerDay
        return out
    }
}
