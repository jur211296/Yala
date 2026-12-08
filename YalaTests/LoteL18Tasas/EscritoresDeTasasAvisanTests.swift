//
//  EscritoresDeTasasAvisanTests.swift
//  YalaTests
//
//  Lote L18, cards 3 y 2 — tickets `escritores-de-tasas-que-no-avisan` y
//  `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas`.
//
//  `fetchRates` (el que usan `ensureRates`, el reparador de arranque y el cambio de divisa) guardaba filas sin avisar:
//  con la app abierta el Panel, Estadísticas y el widget seguían con la tasa de antes y su «≈». Ahora todo escritor
//  pasa por `ExchangeRateService.announceRatesPersisted`, que postea `.yalaExchangeRatesUpdated` y pide la foto nueva
//  del widget de inicio (que vive en otro proceso y no oye el aviso).
//
//  Cada servicio recibe su propio `NotificationCenter` (`testing.md`: un `save()` del fixture postea en el centro real y
//  en otro hilo). El widget se cuenta con el hook `widgetRefresh`.
//
//  Mutantes verificados:
//  - quitar el `defer` de `fetchRates` → caen los dos casos de `fetchRates`/`ensureRates`;
//  - quitar `widgetRefresh(context)` de `announceRatesPersisted` → caen todas las aserciones del widget;
//  - volver a avisar SIEMPRE en `forceRefreshRates` → cae el control sin filas.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L18 · todo escritor de tasas avisa", .serialized)
@MainActor
struct EscritoresDeTasasAvisanTests {

    /// Contexto in-memory solo con tasas. Sin relaciones en el schema, pero con `cloudKitDatabase: .none` igualmente
    /// (`testing.md`).
    private func makeContext() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Schema([ExchangeRate.self]), configurations: [config])
        return ModelContext(container)
    }

    /// El servicio bajo test con su centro propio y los dos contadores.
    @MainActor
    private final class Harness {
        let center = NotificationCenter()
        let provider = LoteL18RecordingRateProvider()
        var posts = 0
        var widgetRefreshes = 0
        private var token: NSObjectProtocol?
        let service: ExchangeRateService

        init(returnsRows: Bool) {
            if returnsRows { provider.rowsPerDay = ["USD": 1.0, "PEN": 3.7, "JPY": 150.0] }
            service = ExchangeRateService(provider: provider, notificationCenter: center)
            // `announceRatesPersisted` es del actor principal y postea en su hilo: el observador entra ahí mismo.
            token = center.addObserver(forName: .yalaExchangeRatesUpdated, object: nil, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.posts += 1 }
            }
            service.widgetRefresh = { [weak self] _ in self?.widgetRefreshes += 1 }
        }

        deinit { if let token { center.removeObserver(token) } }
    }

    @Test func fetchRates_queGuardaFilas_avisaUnaVezYPideElWidget() async throws {
        let context = try makeContext()
        let harness = Harness(returnsRows: true)

        await harness.service.fetchRates(for: [Date.now], context: context)

        #expect(try context.fetchCount(FetchDescriptor<ExchangeRate>()) == 1, "premisa: la fila se guardó")
        #expect(harness.posts == 1, "guardó una fila de tasas sin avisar: las pantallas abiertas siguen con la vieja")
        #expect(harness.widgetRefreshes == 1, "el widget de inicio no oye el aviso: hay que pedirle la foto")
    }

    @Test func ensureRates_conLaDivisaQueFalta_avisaAlGuardarla() async throws {
        let context = try makeContext()
        let harness = Harness(returnsRows: true)
        let today = Date.now

        await harness.service.ensureRates(
            for: DateInterval(start: today, end: today), needing: ["PEN", "JPY"], context: context)

        #expect(harness.provider.timeseriesCalls.count == 1, "premisa: no había fila y la pidió")
        #expect(harness.posts == 1)
        #expect(harness.widgetRefreshes == 1)
    }

    @Test func forceRefreshRates_queGuardaFilas_avisaYPideElWidget() async throws {
        let context = try makeContext()
        let harness = Harness(returnsRows: true)
        let today = Date.now

        await harness.service.forceRefreshRates(for: DateInterval(start: today, end: today), context: context)

        #expect(try context.fetchCount(FetchDescriptor<ExchangeRate>()) >= 1, "premisa: la fila se guardó")
        #expect(harness.posts == 1)
        #expect(harness.widgetRefreshes == 1)
    }

    /// Control: si el proveedor no devuelve nada no hay nada que contar. Avisar igual repintaría Panel y Estadísticas y
    /// rehará la foto del widget por nada (`forceRefreshRates` avisaba siempre).
    @Test func sinFilasNuevas_ningunEscritorAvisa() async throws {
        let context = try makeContext()
        let harness = Harness(returnsRows: false)
        let today = Date.now

        await harness.service.fetchRates(for: [today], context: context)
        await harness.service.forceRefreshRates(for: DateInterval(start: today, end: today), context: context)

        #expect(harness.provider.timeseriesCalls.count == 2, "premisa: los dos pidieron")
        #expect(harness.posts == 0)
        #expect(harness.widgetRefreshes == 0)
    }

    /// El cableado con el widget en producción: el hook por defecto pide la foto a `WidgetDataCache`. Source-scan
    /// porque llamarlo de verdad rehace la foto del App Group del simulador.
    @Test func elHookPorDefecto_pideLaFotoDelWidget() throws {
        let source = try String(contentsOfFile: Self.sourcePath("Yala/Services/ExchangeRateService.swift"), encoding: .utf8)
        #expect(source.contains("var widgetRefresh: (ModelContext) -> Void = { WidgetDataCache.updateCache(context: $0) }"))
        // Ningún escritor postea por su cuenta: todos pasan por el aviso único.
        #expect(!source.contains("NotificationCenter.default.post(name: .yalaExchangeRatesUpdated"))
    }

    static func sourcePath(_ relative: String, file: String = #filePath) -> String {
        // YalaTests/LoteL18Tasas/<archivo> → raíz del repo
        URL(fileURLWithPath: file).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(relative).path
    }
}
