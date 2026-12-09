//
//  CambioDeDivisaDeCuentaAvisaUnaVezTests.swift
//  YalaTests
//
//  Restos del lote de tasas 2.4, pieza 4 — ticket `account-currency-migration-posts-rates-notice-twice`.
//
//  Cambiar la divisa de una cuenta trae antes las tasas que hacen falta (`AccountCurrencyMigrationService.prepareRates`).
//  Desde el lote L18, `fetchRates` ya avisa con `.yalaExchangeRatesUpdated` cuando guarda filas
//  (`ExchangeRateService.announceRatesPersisted`), y `prepareRates` seguía posteando el mismo aviso a mano: salía doble,
//  y cada pantalla abierta recalculaba dos veces. Ahora sale uno por guardado, y ninguno si no se guardó nada.
//
//  El servicio de tasas se inyecta con un proveedor falso que devuelve filas (sin red) y con el centro por defecto, que
//  es donde posteaba el aviso manual: así se cuentan los dos caminos en el mismo sitio. El widget, con un contador.
//
//  Mutante verificado: volver a poner `NotificationCenter.default.post(name: .yalaExchangeRatesUpdated, …)` tras
//  `fetchRates` en `prepareRates` → caen los dos casos (2 avisos en vez de 1, y 1 en vez de 0).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Restos de tasas · cambiar la divisa de una cuenta avisa una sola vez", .serialized)
@MainActor
struct CambioDeDivisaDeCuentaAvisaUnaVezTests {

    /// Contexto en memoria solo con tasas: `prepareRates` lee de las filas su fecha y su divisa, nada más.
    private func makeContext() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Schema([ExchangeRate.self]), configurations: [config])
        return ModelContext(container)
    }

    /// Cuenta los avisos de tasas en el centro por defecto mientras dura `body`.
    private func countingRateNotices(_ body: () async throws -> Void) async rethrows -> Int {
        final class Counter: @unchecked Sendable { var value = 0 }
        let counter = Counter()
        let token = NotificationCenter.default.addObserver(
            forName: .yalaExchangeRatesUpdated, object: nil, queue: nil
        ) { _ in counter.value += 1 }
        defer { NotificationCenter.default.removeObserver(token) }
        try await body()
        return counter.value
    }

    private func makeService(returnsRows: Bool) -> (ExchangeRateService, LoteL18RecordingRateProvider) {
        let provider = LoteL18RecordingRateProvider()
        if returnsRows { provider.rowsPerDay = ["USD": 1.0, "PEN": 3.7, "EUR": 0.9, "JPY": 150.0] }
        let service = ExchangeRateService(provider: provider, notificationCenter: .default)
        service.widgetRefresh = { _ in }
        return (service, provider)
    }

    private func row() -> TransactionItem {
        TransactionItem(date: Date(timeIntervalSince1970: 1_757_000_000), amount: -20, currencyCode: "EUR")
    }

    @Test("un guardado de tasas da un solo aviso")
    func guardadoDeTasas_unSoloAviso() async throws {
        let context = try makeContext()
        let (service, provider) = makeService(returnsRows: true)

        var ready = false
        let notices = await countingRateNotices {
            ready = await AccountCurrencyMigrationService.prepareRates(
                rows: [row()], to: "PEN", context: context, service: service)
        }

        // Premisas: se pidió por la red falsa, se guardaron filas y quedaron cubiertas.
        #expect(!provider.timeseriesCalls.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<ExchangeRate>()) > 0)
        #expect(ready)
        #expect(notices == 1, "el aviso de tasas nuevas salió \(notices) veces por un solo guardado")
    }

    @Test("sin filas guardadas no hay aviso")
    func sinFilasGuardadas_ningunAviso() async throws {
        let context = try makeContext()
        let (service, provider) = makeService(returnsRows: false)

        var ready = true
        let notices = await countingRateNotices {
            ready = await AccountCurrencyMigrationService.prepareRates(
                rows: [row()], to: "PEN", context: context, service: service)
        }

        #expect(!provider.timeseriesCalls.isEmpty, "premisa: sí se pidió")
        #expect(!ready, "premisa: sin filas no hay cobertura")
        #expect(notices == 0, "no se guardó nada y aun así se avisó de tasas nuevas")
    }
}
