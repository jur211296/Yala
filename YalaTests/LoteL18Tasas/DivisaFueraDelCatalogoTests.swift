//
//  DivisaFueraDelCatalogoTests.swift
//  YalaTests
//
//  Lote L18, card 5 — ticket `fx-unknown-currency-code-collapses-to-usd`.
//
//  `normalizeCurrencyCode` lleva a "USD" todo código que no reconoce. Una transacción en BTC (o ISK, VES: lo que llegue
//  de un import o de un dispositivo con otra versión) se convertía como si fueran dólares y salía EXACTA: 1000 BTC → USD
//  entraba por la identidad y daba 1000 sin «≈». El importe no puede mejorar (no hay tasa de esa divisa), pero la
//  calidad sí tiene que decir que es una aproximación, en las dos rutas y también sin contexto.
//
//  Mutante verificado: hacer que `CurrencyConverter.outsideCatalogQuality` devuelva siempre `nil` tumba los cinco
//  casos de «no exacto»; los controles (alias, mayúsculas, mismo código) siguen verdes.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("L18 · una divisa fuera del catálogo no es una conversión exacta")
struct DivisaFueraDelCatalogoTests {

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    /// Fila de hoy COMPLETA para USD, PEN y JPY: lo único dudoso de cada caso es el código fuera del catálogo.
    private func makeConverter() throws -> CurrencyConverter {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(for: Schema([ExchangeRate.self]), configurations: [config]))
        context.insert(
            try ExchangeRate(
                dateKey: Self.dateFormatter.string(from: Date.now), base: "USD",
                ratesDictionary: ["USD": 1.0, "PEN": 3.75, "JPY": 150.0]))
        try context.save()
        let converter = CurrencyConverter(notificationCenter: NotificationCenter())
        converter.setContext(context)
        return converter
    }

    @Test func btcADolares_noEsExacto_enLasDosRutas() throws {
        let converter = try makeConverter()

        let onDate = converter.convertChecked(1000, from: "BTC", to: "USD", on: Date.now)
        let latest = converter.convertCheckedWithLatestRate(1000, from: "BTC", to: "USD")

        #expect(onDate.quality != .exact, "BTC no está en el catálogo: 1000 BTC → 1000 USD no puede ir sin «≈»")
        #expect(latest.quality != .exact)
        #expect(onDate.quality == latest.quality, "las dos rutas sobre los mismos datos dicen lo mismo")
    }

    @Test func btcASoles_conLaFilaCompleta_noEsExacto() throws {
        let converter = try makeConverter()

        let onDate = converter.convertChecked(1000, from: "BTC", to: "PEN", on: Date.now)
        let latest = converter.convertCheckedWithLatestRate(1000, from: "BTC", to: "PEN")

        #expect(onDate.quality != .exact, "la tasa de USD→PEN es exacta, pero la de BTC no existe")
        #expect(latest.quality != .exact)
        #expect(onDate.quality == latest.quality)
        #expect(onDate.amount == latest.amount, "el importe no cambia: no hay tasa mejor con la que hacerlo")
    }

    @Test func sinContexto_tampocoEsExacto() {
        let converter = CurrencyConverter(notificationCenter: NotificationCenter())
        #expect(converter.convertChecked(1000, from: "BTC", to: "USD", on: Date.now).quality != .exact)
        #expect(converter.convertCheckedWithLatestRate(1000, from: "USD", to: "BTC").quality != .exact)
    }

    /// La ruta en bloque (`rateFactors`, la de las curvas de saldo, el flujo de caja y la foto de widgets) da la misma
    /// calidad que `convertChecked` fecha a fecha. Lo cazó el revisor del gate: el degradado estaba en las otras dos
    /// rutas y aquí BTC → USD seguía saliendo exacto, así que el punto de hoy de una curva llevaba «≈» y los pasados no.
    @Test func rutaEnBloque_coincideConLaDeUnaFecha() throws {
        let converter = try makeConverter()
        let today = Date.now

        let batch = try #require(converter.rateFactors(for: ["BTC", "PEN"], to: "USD", on: [today])[today])
        let btc = try #require(batch["BTC"])
        #expect(btc.quality != .exact, "identidad por normalización: BTC → USD no es exacto tampoco en bloque")
        #expect(btc.quality == converter.convertChecked(1, from: "BTC", to: "USD", on: today).quality)
        #expect(batch["PEN"]?.quality == .exact, "control: una divisa del catálogo con su tasa sigue exacta")

        let toSoles = try #require(converter.rateFactors(for: ["BTC"], to: "PEN", on: [today])[today]?["BTC"])
        let single = converter.convertChecked(1, from: "BTC", to: "PEN", on: today)
        #expect(toSoles.quality != .exact)
        #expect(toSoles.quality == single.quality)
        #expect(toSoles.factor == single.amount)
    }

    // MARK: - Controles: lo que SÍ es exacto sigue siéndolo

    @Test func mismoCodigo_aliasYMayusculas_siguenExactos() throws {
        let converter = try makeConverter()

        #expect(converter.convertChecked(50, from: "BTC", to: "BTC", on: Date.now).quality == .exact)
        #expect(converter.convertCheckedWithLatestRate(50, from: "usd", to: "USD").quality == .exact)
        #expect(converter.convertCheckedWithLatestRate(50, from: "PEN", to: "JPY").quality == .exact)
        #expect(CurrencyConverter.outsideCatalogQuality("S/", "PEN") == nil, "un alias del catálogo no es divisa ajena")
        #expect(CurrencyConverter.outsideCatalogQuality("", "PEN") == nil, "sin divisa es la de reserva, no una ajena")
    }
}
