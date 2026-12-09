//
//  ReparacionRefrescaElWidgetTests.swift
//  YalaTests
//
//  Restos del lote de tasas 2.4, pieza 2 — ticket `fx-repair-outside-boot-does-not-refresh-the-home-widget`.
//
//  Reparar importes provisionales fuera del arranque («Empezar de cero», importar) corregía el Panel y Estadísticas,
//  pero el widget de la pantalla de inicio —otro proceso, que solo relee su foto— seguía con las cifras de antes. Ahora
//  `TransactionUpdateService.updateProvisionalTransactions` pide la foto nueva con el MISMO hook que usa
//  `ExchangeRateService.announceRatesPersisted` (`ExchangeRateService.widgetRefresh`), y solo si guardó algo.
//
//  El hook es del singleton: se sustituye por un contador y se restaura al salir (suite `.serialized`).
//  Sin red: la fila de tasas del día ya cubre las dos divisas (molde de `ProvisionalRepairWakesPanelTests`).
//
//  Mutantes verificados:
//  - quitar `service.widgetRefresh(context)` del reparador → caen `reparacionQueGuarda_pideLaFotoUnaVez` y el cableado;
//  - sacarlo del `if changedCount > 0` (pedirla tras recorrer la cola, siempre) → cae solo el cableado: los dos
//    controles de comportamiento salen por la cola vacía antes de ese punto, y «cola con filas pero nada que cambiar»
//    solo se alcanza pidiendo tasas por red. Medido: ese mutante sobrevivía sin el caso de cableado.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Restos de tasas · reparar importes refresca el widget de inicio", .serialized)
struct ReparacionRefrescaElWidgetTests {

    private static let dayKey = "2026-01-15"
    private static let day: Date = {
        var c = DateComponents()
        c.year = 2026; c.month = 1; c.day = 15; c.hour = 12
        c.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: c) ?? .distantPast
    }()

    /// Una transacción en divisa ajena con el 1:1 provisional, y la fila de ese día ya en disco con las dos divisas.
    @discardableResult
    private func seedProvisional(_ context: ModelContext) throws -> TransactionItem {
        let preferred = CurrencyDefaults.currentPreferred
        let foreign = preferred == "USD" ? "EUR" : "USD"
        // Por asignación: un literal con `preferred` como clave atrapa si la preferida es USD (`testing.md`).
        var rates: [String: Double] = ["USD": 1.0, "EUR": 0.92, "PEN": 3.75]
        rates[preferred] = rates[preferred] ?? 2.0
        _ = try makeTestExchangeRate(context: context, dateKey: Self.dayKey, rates: rates)

        let tx = TransactionItem(
            date: Self.day, amount: -100, currencyCode: foreign, exchangeRate: 1.0,
            amountInPreferredCurrency: -100, preferredCurrencyCode: preferred,
            isExchangeRateProvisional: true)
        context.insert(tx)
        try context.save()
        return tx
    }

    /// Cuenta las fotos pedidas al widget mientras dura `body` y deja el hook como estaba.
    private func countingWidgetRefreshes(_ body: () async throws -> Void) async rethrows -> Int {
        let service = ExchangeRateService.shared
        let original = service.widgetRefresh
        var count = 0
        service.widgetRefresh = { _ in count += 1 }
        defer { service.widgetRefresh = original }
        try await body()
        return count
    }

    @Test("una reparación que guarda importes pide la foto del widget exactamente una vez")
    func reparacionQueGuarda_pideLaFotoUnaVez() async throws {
        let context = try makeTestContext()
        let tx = try seedProvisional(context)
        let defaults = makeIsolatedDefaults(prefix: "ReparacionRefrescaElWidget")

        let refreshes = await countingWidgetRefreshes {
            await TransactionUpdateService.updateProvisionalTransactions(context: context, defaults: defaults)
        }

        // Premisa: la reparación curó la fila de verdad (si no, no se mediría nada).
        #expect(!tx.isExchangeRateProvisional)
        #expect(tx.amountInPreferredCurrency != -100)
        #expect(refreshes == 1, "el widget de inicio sigue con las cifras de antes: nadie le pidió la foto")
    }

    @Test("control: con la cola vacía no se pide ninguna foto")
    func colaVacia_noPideFoto() async throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults(prefix: "ReparacionRefrescaElWidget")

        let refreshes = await countingWidgetRefreshes {
            await TransactionUpdateService.updateProvisionalTransactions(context: context, defaults: defaults)
        }

        #expect(refreshes == 0)
    }

    @Test("control: una segunda pasada sobre lo ya curado no pide otra foto")
    func segundaPasada_noPideOtraFoto() async throws {
        let context = try makeTestContext()
        try seedProvisional(context)
        let defaults = makeIsolatedDefaults(prefix: "ReparacionRefrescaElWidget")

        // Las dos pasadas con el contador puesto: la primera no debe pedir la foto de verdad sobre el store de test.
        let refreshes = await countingWidgetRefreshes {
            await TransactionUpdateService.updateProvisionalTransactions(context: context, defaults: defaults)
            await TransactionUpdateService.updateProvisionalTransactions(context: context, defaults: defaults)
        }

        #expect(refreshes == 1, "la segunda pasada no cambió nada y aun así pidió otra foto")
    }

    /// El caso «la cola tiene filas pero nada cambió» solo se alcanza pidiendo tasas por red (la fecha sin cubrir), y un
    /// test no debe salir a la red: el «solo si se reparó algo» se fija en el cableado. La foto se pide UNA vez, dentro de
    /// `if savedCleanly`, pegada a `incrementDataVersion()` (que ya vive dentro de `if changedCount > 0`).
    @Test("cableado: la foto se pide solo tras un guardado que cambió algo")
    func cableado_soloTrasUnGuardadoQueCambio() throws {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Services/TransactionUpdateService.swift").path
        let lines = try String(contentsOfFile: path, encoding: .utf8)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("//") }

        let changed = try #require(lines.firstIndex(of: "if changedCount > 0 {"))
        let saved = try #require(lines.firstIndex(of: "if savedCleanly {"))
        #expect(changed < saved)
        #expect(lines[saved + 1] == "SessionState.shared.incrementDataVersion()")
        #expect(lines[saved + 2] == "service.widgetRefresh(context)",
                "la foto del widget ya no se pide pegada al aviso del guardado que cambió algo")
        #expect(lines[saved + 3] == "}", "la foto del widget se pide fuera de `if savedCleanly`")
        #expect(lines.filter { $0.contains("widgetRefresh(") }.count == 1, "la foto del widget se pide en otro sitio")
    }
}
