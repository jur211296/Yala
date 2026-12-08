//
//  CambioDeDivisaPideLaDeDestinoTests.swift
//  YalaTests
//
//  Lote L18, card 1 — ticket `currency-change-asks-rates-for-the-old-currency`.
//
//  Al cambiar de divisa preferida, `CurrencySettingsView` guarda la divisa nueva DESPUÉS de migrar. Mientras migra,
//  `getRequiredCurrencies` sigue leyendo la vieja, así que la pregunta «¿falta alguna tasa?» se hacía sin la divisa de
//  destino: con la fila del día sin ella, la respuesta era «no falta nada», no se pedía nada y todos los registros
//  quedaban provisionales hasta el arranque siguiente.
//
//  Mutante verificado: volver en `CurrencyChangeService.updateAllTransactions` a
//  `ensureRates(for: dateInterval, context: context)` deja `timeseriesCalls` en 0 y este caso cae.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L18 · el cambio de divisa pide la de destino", .serialized)
@MainActor
struct CambioDeDivisaPideLaDeDestinoTests {

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    /// Las que la app ya pide sin el arreglo: la preferida y las secundarias del widget. Se leen (no se escriben) para
    /// que la fila del fixture las cubra todas y la ÚNICA que falte sea la de destino: si no, el código viejo también
    /// pediría por otra divisa y el caso no distinguiría.
    private var alreadyRequired: Set<String> {
        var codes: Set<String> = [CurrencyDefaults.currentPreferred, "USD"]
        if let raw = UserDefaults.standard.string(forKey: "secondaryCurrencies") {
            codes.formUnion(raw.split(separator: ",").map(String.init))
        }
        return codes
    }

    @Test func cambioDeDivisa_conLaFilaDelDiaSinLaDeDestino_laPide() async throws {
        let context = try makeTestContext()
        let today = Date.now
        let required = alreadyRequired
        let destination = try #require(
            ["CHF", "SEK", "NOK", "DKK", "PLN"].first { !required.contains($0) },
            "premisa: alguna divisa candidata no está ya entre las que la app pide")

        // Fila de hoy con todo lo que la app ya pedía y SIN la divisa de destino. Por asignación, nunca como literal con
        // una clave del entorno (`testing.md`).
        var rates: [String: Double] = [:]
        for code in required { rates[code] = code == "USD" ? 1.0 : 3.5 }
        context.insert(
            try ExchangeRate(
                dateKey: Self.dateFormatter.string(from: today), base: "USD", ratesDictionary: rates))
        context.insert(
            TransactionItem(date: today, amount: 100, currencyCode: CurrencyDefaults.currentPreferred))
        try context.save()

        let provider = LoteL18RecordingRateProvider()
        let rateService = ExchangeRateService(provider: provider, notificationCenter: NotificationCenter())
        rateService.widgetRefresh = { _ in }
        let service = CurrencyChangeService.shared
        let previousOverride = service.exchangeRateServiceOverride
        service.exchangeRateServiceOverride = rateService
        defer { service.exchangeRateServiceOverride = previousOverride }

        try await service.updateAllTransactions(to: destination, context: context)

        #expect(
            provider.timeseriesCalls.count >= 1,
            """
            La fila del día no trae \(destination) y la migración va a convertir a \(destination): tiene que pedirla. \
            En cero, la pregunta se hizo con la divisa VIEJA y todo queda provisional hasta el próximo arranque.
            """)
        let pedido = try #require(provider.timeseriesCalls.first)
        #expect(Self.dateFormatter.string(from: pedido.start) == Self.dateFormatter.string(from: today))
    }

    /// Control: con la de destino ya en la fila no se pide nada. Sin esto, un servicio que pidiera SIEMPRE pasaría
    /// el caso de arriba.
    @Test func cambioDeDivisa_conLaDeDestinoYaEnLaFila_noPideNada() async throws {
        let context = try makeTestContext()
        let today = Date.now
        let required = alreadyRequired
        let destination = try #require(["CHF", "SEK", "NOK", "DKK", "PLN"].first { !required.contains($0) })

        var rates: [String: Double] = [:]
        for code in required { rates[code] = code == "USD" ? 1.0 : 3.5 }
        rates[destination] = 0.9
        context.insert(
            try ExchangeRate(
                dateKey: Self.dateFormatter.string(from: today), base: "USD", ratesDictionary: rates))
        context.insert(
            TransactionItem(date: today, amount: 100, currencyCode: CurrencyDefaults.currentPreferred))
        try context.save()

        let provider = LoteL18RecordingRateProvider()
        let rateService = ExchangeRateService(provider: provider, notificationCenter: NotificationCenter())
        rateService.widgetRefresh = { _ in }
        let service = CurrencyChangeService.shared
        let previousOverride = service.exchangeRateServiceOverride
        service.exchangeRateServiceOverride = rateService
        defer { service.exchangeRateServiceOverride = previousOverride }

        try await service.updateAllTransactions(to: destination, context: context)

        #expect(provider.timeseriesCalls.isEmpty, "la fila ya cubre la divisa de destino: pedirla es trabajo por nada")
    }
}
