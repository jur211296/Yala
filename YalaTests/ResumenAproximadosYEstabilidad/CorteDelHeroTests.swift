//
//  CorteDelHeroTests.swift
//  YalaTests / ResumenAproximadosYEstabilidad
//
//  Card `tablero-un-ciclo-de-la-nube-a-mitad-del-calculo-g4a6` (medido el 21-nov-2026 con 20.000 movimientos): si el
//  ciclo de la nube coincidía con el hero del Panel por tramos, el aviso de cambio remoto que llega con CUALQUIER
//  guardado del proceso cortaba el hero y pedía una recarga entera (unos 2,9 s más). Ahora el hero solo corta con lo
//  que de verdad puede borrar lo que tiene en la mano: un guardado que borró movimientos, o avisos del almacén de los
//  movimientos que ningún guardado del proceso explica (el espejo de iCloud).
//
//  Se fija: (1) con 20.000 movimientos, un guardado de otro contexto a mitad del hero (el eco de un ciclo) no lo corta ni
//  abre un segundo recálculo; (2) un guardado que borra un movimiento sí corta; (3) un aviso remoto sin guardado (el
//  espejo) sí corta, y uno de otro almacén no.
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("El corte del hero solo salta con algo que pudo borrar lo que tiene en la mano", .serialized)
@MainActor
struct CorteDelHeroTests {

    /// El Panel la guarda `weak`: sin alguien que la retenga, no calcula nada.
    private let session = SessionState()

    private func panel(_ container: ModelContainer, slice: Int) -> PanelViewModel {
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        viewModel.heroSliceSize = slice
        viewModel.setContext(ModelContext(container), defaultCurrencyCode: "PEN", sessionState: session)
        return viewModel
    }

    private func waitUntilSettled(_ viewModel: PanelViewModel, count: Int) async throws {
        for _ in 0..<3_000 {
            if viewModel.transactions.count == count, viewModel.lastHeroSlices > 0, !viewModel.isHeroCalculating {
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("el Panel no terminó: \(viewModel.transactions.count) de \(count)")
    }

    private func waitForHeroToStart(_ viewModel: PanelViewModel) async throws {
        for _ in 0..<400 where !viewModel.isHeroCalculating {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(viewModel.isHeroCalculating, "el hero no se calculó por tramos")
    }

    private func waitForHeroToStop(_ viewModel: PanelViewModel) async throws {
        for _ in 0..<1_500 where viewModel.isHeroCalculating {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    /// Un Panel asentado sobre `count` movimientos, con el hero recalculándose por tramos.
    private func panelConHeroAMedias(_ container: ModelContainer, count: Int, slice: Int) async throws -> PanelViewModel {
        try CuelguesFixture.seed(container, count: count, now: .now, spacing: 900)
        let viewModel = panel(container, slice: slice)
        viewModel.reloadAndRecalculate()
        try await waitUntilSettled(viewModel, count: count)
        viewModel.recalculateData()
        try await waitForHeroToStart(viewModel)
        return viewModel
    }

    // MARK: - 1. El eco de un ciclo de la nube no corta

    @Test func conVeinteMil_unGuardadoDeOtroContextoAMitadDelHero_noAbreUnSegundoRecalculo() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        let count = 20_000
        let viewModel = try await panelConHeroAMedias(container, count: count, slice: 200)
        let windows = viewModel.debugRecalculationWindowsOpened
        let cuts = viewModel.debugHeroCutsByRemoteChange
        let expected = viewModel.heroPeriodWidget

        // Lo que guarda un ciclo de la nube en su propio contexto: cambia una fila, no borra movimientos. El guardado
        // publica `didSave` y el aviso de cambio remoto del almacén (medido: los dos, en cada `save()`).
        let engine = ModelContext(container)
        engine.autosaveEnabled = false
        let account = try #require(try engine.fetch(FetchDescriptor<Account>()).first)
        account.name = "A (sincronizada)"
        try engine.save()

        try await waitForHeroToStop(viewModel)
        #expect(viewModel.debugHeroCutsByRemoteChange == cuts, "el eco del guardado cortó el hero")
        #expect(viewModel.debugRecalculationWindowsOpened == windows, "con el bug: un segundo recálculo entero")
        #expect(viewModel.heroPeriodWidget == expected, "el hero terminó con las cifras de siempre")
    }

    // MARK: - 2. Un guardado que borra un movimiento sí corta

    @Test func unGuardadoQueBorraUnMovimientoAMitad_corta() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        let viewModel = try await panelConHeroAMedias(container, count: 3_000, slice: 10)
        let cuts = viewModel.debugHeroCutsByRemoteChange

        let other = ModelContext(container)
        other.autosaveEnabled = false
        let victim = try #require(try CuelguesFixture.allTransactions(other).last)
        other.delete(victim)
        try other.save()

        for _ in 0..<400 where viewModel.debugHeroCutsByRemoteChange == cuts {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(viewModel.debugHeroCutsByRemoteChange == cuts + 1, "el hero siguió con un movimiento borrado en la mano")
    }

    // MARK: - 3. El espejo de iCloud sí corta; otro almacén, no

    @Test func unAvisoDelAlmacenSinGuardado_corta_yUnoDeOtroAlmacen_no() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        let viewModel = try await panelConHeroAMedias(container, count: 3_000, slice: 10)
        let cuts = viewModel.debugHeroCutsByRemoteChange
        let store = try #require(viewModel.transactions.first?.persistentModelID.storeIdentifier)

        // Un aviso de otro almacén (sync-meta, Grupos) no dice nada de los movimientos.
        NotificationCenter.default.post(
            name: .NSPersistentStoreRemoteChange, object: nil, userInfo: [NSStoreUUIDKey: "otro-almacen"])
        for _ in 0..<40 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(viewModel.debugHeroCutsByRemoteChange == cuts, "un aviso de otro almacén cortó el hero")
        #expect(viewModel.isHeroCalculating)

        // Lo que funde el espejo: un aviso del almacén de los movimientos sin ningún guardado del proceso detrás.
        NotificationCenter.default.post(
            name: .NSPersistentStoreRemoteChange, object: nil, userInfo: [NSStoreUUIDKey: store])
        for _ in 0..<400 where viewModel.debugHeroCutsByRemoteChange == cuts {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(viewModel.debugHeroCutsByRemoteChange == cuts + 1, "el hero siguió tras un cambio del espejo")
    }

    // MARK: - La regla, sin Panel

    @Test func elVigia_aisladoDeLasNotificacionesReales() {
        let center = NotificationCenter()
        let watch = HeroStoreChangeWatch(storeIdentifier: "P", center: center)
        defer { watch.stop() }
        #expect(!watch.shouldCut())
        // Un aviso del almacén sin guardado: hacen falta dos comprobaciones seguidas (el guardado puede llegar detrás).
        center.post(name: .NSPersistentStoreRemoteChange, object: nil, userInfo: [NSStoreUUIDKey: "P"])
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        #expect(!watch.shouldCut(), "la primera vez espera a ver si llega su guardado")
        #expect(watch.shouldCut(), "la segunda, sin guardado que lo explique, corta")
    }
}
