//
//  CanarioDelBarridoUnoAUnoTests.swift
//  YalaTests
//
//  Restos del lote de tasas 2.4, pieza 1 — ticket `fx-repair-sweep-has-no-canary`.
//
//  El barrido one-shot `fxOneToOneRepairSweep.v2` corrige tasas en todo el parque y solo dejaba un `print` bajo
//  `#if DEBUG`: no había forma de saber cuántas filas curó, cuántas devolvió a la cola ni si se selló sin haber visto
//  el corpus. Ahora emite `fxRepairSweepOutcome` con el reparto (solo conteos) y, aparte, el caso del store vacío.
//
//  Se observa el canario donde lo deja el servicio de verdad: el spool, con `MetricsService` arrancado contra un
//  `UserDefaults` aislado y una red que responde 500 (el envío falla y el evento se queda en la cola para leerlo).
//
//  Mutantes verificados:
//  - quitar el `MetricsService.canary(.fxRepairSweepOutcome, detail: "sealed …")` → caen los tres casos que sellan;
//  - quitar el del store vacío → cae `storeVacio_emiteElCasoNoSellado`;
//  - contar `candidates` sin las provisionales (`fixedCount + reopenedCount`) → cae el reparto (`candidates=3`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Restos de tasas · el barrido 1:1 deja su canario", .serialized)
struct CanarioDelBarridoUnoAUnoTests {

    /// Una red que siempre falla: el drain no retira nada del spool y el test puede leer lo encolado.
    private final class FailingSession: SyncHTTPSession, @unchecked Sendable {
        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            let url = request.url ?? URL(fileURLWithPath: "/")
            let response = HTTPURLResponse(url: url, statusCode: 500, httpVersion: nil, headerFields: nil)
            return (Data(), response ?? URLResponse())
        }
    }

    /// Arranca el servicio contra un almacén aislado y lo deja como estaba al salir.
    private func withMetrics(_ body: (UserDefaults) throws -> Void) rethrows {
        let metricsDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.metrics")
        MetricsService._testReset()
        MetricsService.start(
            client: MetricsClient(baseURL: URL(fileURLWithPath: "/"), urlSession: FailingSession()),
            defaults: metricsDefaults)
        defer { MetricsService._testReset() }
        try body(metricsDefaults)
    }

    private func sweepCanaries(_ metricsDefaults: UserDefaults) -> [MetricsEvent] {
        MetricsSpool.pending(metricsDefaults).filter { $0.e == "canary" && $0.n == "fxRepairSweepOutcome" }
    }

    /// Una divisa que no es la preferida del entorno (molde de `FXOneToOneRepairSweepTests`).
    private var foreignCode: String { CurrencyDefaults.currentPreferred == "JPY" ? "PEN" : "JPY" }

    private func insertRow(
        exchangeRate: Double = 1.0, amountInPreferred: Double, isProvisional: Bool = false, context: ModelContext
    ) {
        context.insert(TransactionItem(
            date: Date(timeIntervalSince1970: 1_757_000_000), amount: -50, currencyCode: foreignCode,
            exchangeRate: exchangeRate, amountInPreferredCurrency: amountInPreferred,
            preferredCurrencyCode: CurrencyDefaults.currentPreferred, isExchangeRateProvisional: isProvisional))
    }

    @Test("al sellar emite el reparto: curadas en el sitio, reabiertas y candidatas totales")
    func alSellar_emiteElReparto() throws {
        let context = try makeTestContext()
        // Curable en el sitio: convirtió de verdad (-50 × 3,72) y plantó 1.0 al lado.
        insertRow(amountInPreferred: -186, context: context)
        // Sin conversión que deducir (el convertido es el crudo): vuelve a la cola.
        insertRow(amountInPreferred: -50, context: context)
        // Ya en la cola: es candidata, pero el barrido no la toca.
        insertRow(amountInPreferred: -50, isProvisional: true, context: context)
        // No es candidata (tasa real): no cuenta.
        insertRow(exchangeRate: 3.72, amountInPreferred: -186, context: context)
        try context.save()
        let sweepDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.sweep")

        withMetrics { metricsDefaults in
            let result = TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: true)

            #expect(result.fixed == 1 && result.reopened == 1, "premisa: el barrido curó una y reabrió otra")
            #expect(sweepCanaries(metricsDefaults) == [
                .canary(name: "fxRepairSweepOutcome", detail: "sealed fixed=1 reopened=1 candidates=3", value: 2),
            ])
        }
    }

    @Test("sale una sola vez: el segundo arranque, ya sellado, no vuelve a emitir")
    func soloUnaVez() throws {
        let context = try makeTestContext()
        insertRow(amountInPreferred: -186, context: context)
        try context.save()
        let sweepDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.sweep")

        withMetrics { metricsDefaults in
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: true)
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: true)

            #expect(sweepCanaries(metricsDefaults).map(\.d) == ["sealed fixed=1 reopened=0 candidates=1"])
        }
    }

    @Test("con corpus y nada que curar también sella y lo dice (no es lo mismo que «no miró»)")
    func conCorpusSinDano_sellaConCeros() throws {
        let context = try makeTestContext()
        insertRow(exchangeRate: 3.72, amountInPreferred: -186, context: context)
        try context.save()
        let sweepDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.sweep")

        withMetrics { metricsDefaults in
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: true)

            #expect(sweepCanaries(metricsDefaults) == [
                .canary(name: "fxRepairSweepOutcome", detail: "sealed fixed=0 reopened=0 candidates=0", value: 0),
            ])
        }
    }

    @Test("store vacío: no sella y emite el caso que avisaría de un sellado prematuro")
    func storeVacio_emiteElCasoNoSellado() throws {
        let context = try makeTestContext()
        let sweepDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.sweep")

        withMetrics { metricsDefaults in
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: true)

            #expect(sweepCanaries(metricsDefaults) == [
                .canary(name: "fxRepairSweepOutcome", detail: "emptyStore", value: 0),
            ])
        }
    }

    @Test("control: con el import en vuelo no mira nada y no emite")
    func sinQuiescencia_noEmite() throws {
        let context = try makeTestContext()
        insertRow(amountInPreferred: -186, context: context)
        try context.save()
        let sweepDefaults = makeIsolatedDefaults(prefix: "CanarioDelBarrido.sweep")

        withMetrics { metricsDefaults in
            TransactionUpdateService.repairLegacyOneToOneRatesIfNeeded(
                context: context, defaults: sweepDefaults, isQuiescent: false)

            #expect(sweepCanaries(metricsDefaults).isEmpty)
        }
    }
}
