//
//  WidgetDeTasasArrastraLaDivisaTests.swift
//  YalaTests
//
//  Lote L18, card 4 — ticket `fx-widget-drops-missing-currency`.
//
//  La fila más reciente puede existir sin traer una de las divisas elegidas, y el widget de tasas la quitaba de la
//  leyenda sin explicación. Ahora toma la última tasa conocida de una fila anterior y la marca para que la leyenda
//  ponga «≈». Lo que no cambia, y también se fija: sin ninguna fila que la traiga no se inventa un 1:1.
//
//  Mutante verificado: devolver en `ExchangeRateWidgetHelper.currentRates` solo lo de la fila más reciente (sin
//  recorrer `previous`) tumba los dos primeros casos. Leer solo la primera copia del día en vez de fundirlas tumba
//  `dosCopiasDelDia_seFunden_yNadaSeArrastra`, y volver al `> 0` en vez de `CurrencyConverter.isUsableRate` tumba
//  `unaTasaInservibleHoy_cuentaComoAusente` (lo pidió el revisor del gate: la misma pregunta que la conversión).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("L18 · el widget de tasas no pierde la divisa que falta hoy")
struct WidgetDeTasasArrastraLaDivisaTests {

    private func makeContext(_ rows: [(String, [String: Double])]) throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(for: Schema([ExchangeRate.self]), configurations: [config]))
        for (key, rates) in rows {
            context.insert(try ExchangeRate(dateKey: key, base: "USD", ratesDictionary: rates))
        }
        try context.save()
        return context
    }

    private func latest(_ context: ModelContext) throws -> ExchangeRate {
        var d = FetchDescriptor<ExchangeRate>(sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)])
        d.fetchLimit = 1
        return try #require(try context.fetch(d).first)
    }

    @Test func laDivisaQueFaltaHoy_saleDeLaFilaAnterior_yVaMarcada() throws {
        let context = try makeContext([
            ("2026-12-06", ["USD": 1.0, "PEN": 3.70, "EUR": 0.90]),
            ("2026-12-07", ["USD": 1.0, "PEN": 3.72, "EUR": 0.93]),
            ("2026-12-08", ["USD": 1.0, "PEN": 3.75]),  // hoy, sin EUR
        ])
        let row = try latest(context)

        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: [row],
            previous: { ExchangeRateWidgetHelper.rows(before: row.dateKey, context: context) })

        #expect(current.rates["USD"] == 3.75, "USD está en la fila de hoy: su tasa es la de hoy")
        let eur = try #require(current.rates["EUR"], "EUR no puede desaparecer del widget porque hoy no vino")
        #expect(abs(eur - 3.72 / 0.93) < 0.000_001, "la última conocida es la de ayer, no la de antes de ayer")
        #expect(current.carried == ["EUR"], "solo EUR va con «≈»: USD es de hoy")
    }

    @Test func laPreferidaQueFaltaHoy_tambienSeArrastra() throws {
        let context = try makeContext([
            ("2026-12-07", ["USD": 1.0, "PEN": 3.72, "EUR": 0.93]),
            ("2026-12-08", ["USD": 1.0, "EUR": 0.95]),  // hoy, sin la preferida
        ])
        let row = try latest(context)

        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: [row],
            previous: { ExchangeRateWidgetHelper.rows(before: row.dateKey, context: context) })

        #expect(current.rates.keys.sorted() == ["EUR", "USD"])
        #expect(current.carried == ["EUR", "USD"])
    }

    /// Dos dispositivos escribieron la fila de hoy: una copia parcial (sin EUR) y otra completa. El converter las funde y
    /// convierte EUR con la tasa de hoy, exacta; el widget tiene que decir lo mismo, no arrastrar la de ayer con «≈».
    @Test func dosCopiasDelDia_seFunden_yNadaSeArrastra() throws {
        let context = try makeContext([
            ("2026-12-07", ["USD": 1.0, "PEN": 3.72, "EUR": 0.93]),
            ("2026-12-08", ["USD": 1.0, "PEN": 3.75]),
            ("2026-12-08", ["USD": 1.0, "PEN": 3.75, "EUR": 0.95]),
        ])
        let partial = try #require(
            try context.fetch(FetchDescriptor<ExchangeRate>()).first { $0.dateKey == "2026-12-08" && $0.decodedRates()["EUR"] == nil })
        let copies = ExchangeRateWidgetHelper.dayCopies(of: partial, context: context)
        #expect(copies.count == 2)

        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: copies,
            previous: { ExchangeRateWidgetHelper.rows(before: partial.dateKey, context: context) })

        let eur = try #require(current.rates["EUR"])
        #expect(abs(eur - 3.75 / 0.95) < 0.000_001, "EUR de hoy, de la copia completa")
        #expect(current.carried.isEmpty)
    }

    /// Una tasa a 0 en la fila de hoy no sirve para convertir: cuenta como ausente y sale de la anterior con «≈», la misma
    /// regla que la conversión (`CurrencyConverter.isUsableRate`).
    @Test func unaTasaInservibleHoy_cuentaComoAusente() throws {
        let rates = ExchangeRateWidgetHelper.ratesFromPreferred(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"],
            rates: ["USD": 1.0, "PEN": 3.75, "EUR": .infinity])
        #expect(rates["EUR"] == nil, "una tasa no finita no se pinta: cuenta como ausente")
        #expect(rates["USD"] == 3.75)

        let context = try makeContext([
            ("2026-12-07", ["USD": 1.0, "PEN": 3.72, "EUR": 0.93]),
            ("2026-12-08", ["USD": 1.0, "PEN": 3.75, "EUR": 0]),
        ])
        let row = try latest(context)
        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: [row],
            previous: { ExchangeRateWidgetHelper.rows(before: row.dateKey, context: context) })
        #expect(current.carried == ["EUR"])
    }

    /// Control: con todo en la fila de hoy no se lee ninguna anterior y nada va marcado.
    @Test func conLaFilaCompleta_nadaVaMarcado_niSeLeeLoAnterior() throws {
        let context = try makeContext([("2026-12-08", ["USD": 1.0, "PEN": 3.75, "EUR": 0.95])])
        let row = try latest(context)
        var readPrevious = false

        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: [row],
            previous: { readPrevious = true; return [] })

        #expect(current.carried.isEmpty)
        #expect(current.rates.count == 2)
        #expect(readPrevious == false, "sin nada que falte no se paga la lectura del histórico")
    }

    /// Lo que no cambia: sin ninguna fila que la traiga, la divisa sigue fuera. Nunca un 1:1 inventado.
    @Test func sinNingunaFilaQueLaTraiga_noSeInventa() throws {
        let context = try makeContext([
            ("2026-12-07", ["USD": 1.0, "PEN": 3.72]),
            ("2026-12-08", ["USD": 1.0, "PEN": 3.75]),
        ])
        let row = try latest(context)

        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: "PEN", targetCurrencies: ["USD", "EUR"], latest: [row],
            previous: { ExchangeRateWidgetHelper.rows(before: row.dateKey, context: context) })

        #expect(current.rates["EUR"] == nil)
        #expect(current.carried.isEmpty)
    }
}
