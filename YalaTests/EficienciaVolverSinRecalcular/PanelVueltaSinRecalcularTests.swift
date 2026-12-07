//
//  PanelVueltaSinRecalcularTests.swift
//  YalaTests
//
//  El Panel al volver a primer plano (lote 1 de eficiencia): con su firma igual no vuelve a calcular, y con lo que sí
//  cambió —un guardado, `dataVersion`, o un recálculo que el freno cortó o descartó con la app fuera— sí. Antes la vuelta
//  llamaba a `reloadAndRecalculate()` siempre; ahora llama a `reloadOnAppearIfStale()` (`VueltaAPrimerPlano`).
//
//  Espera a condiciones, no a relojes (pruebas inestables del CI de 2.3.1, 7-dic-2026). Hasta ese día `settle` dormía
//  250 ms y la vuelta 400 ms antes de contar: en el runner cargado el recálculo no había acabado (o el de la carga
//  inicial caía dentro de la ventana) y el CI la rescató 24 veces en una semana. Ahora la carga inicial se da por
//  asentada cuando cada espera abierta acabó en un cálculo, «recalcula» espera a que el cálculo termine (con tope) y «no
//  recalcula» mira que la vuelta no abrió ninguna espera, que se decide en el acto.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Volver sin recalcular · Panel", .serialized)
@MainActor
struct PanelVueltaSinRecalcularTests {

    /// El ViewModel guarda `sessionState` en `weak`: el test la retiene.
    private let session = SessionState()

    private func makePanel() throws -> (PanelViewModel, ModelContext) {
        let context = try makeTestContext()
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        viewModel.setContext(context, defaultCurrencyCode: "PEN", sessionState: session)
        return (viewModel, context)
    }

    /// Nada en vuelo: cada espera de 150 ms que se abrió acabó en un cálculo terminado y no hay carga a medias. Sin
    /// cancelaciones de por medio (la app está delante), cada espera abierta produce un cálculo.
    private func isSettled(_ viewModel: PanelViewModel) -> Bool {
        viewModel.isReady
            && viewModel.debugCalculationRuns >= viewModel.debugRecalculationWindowsOpened
            && !viewModel.debugHayCargaEnCurso
    }

    /// Carga inicial asentada: el Panel listo y sin nada en vuelo.
    private func settle(_ viewModel: PanelViewModel) async throws {
        viewModel.reloadAndRecalculate()
        let asentado = await EsperaConTope.hasta { isSettled(viewModel) }
        try #require(asentado, "la carga inicial del Panel no se asentó")
    }

    /// Lo que la vuelta pidió: esperas abiertas y cálculos terminados desde que la app se fue.
    private struct Vuelta {
        let windows: Int
        let runs: Int
    }

    /// Irse y volver como hace la vista: freno puesto, freno suelto y la firma decide. Si la vuelta abrió una espera, se
    /// espera a que cada espera abierta desde la vuelta acabe en un cálculo terminado (también la que un cálculo pida
    /// detrás de otro); si no la abrió, no hay nada que esperar: la vuelta decide en el acto. Las esperas se cuentan desde
    /// la VUELTA y no desde la ida: una que el freno cortó al irse no produce cálculo.
    private func goAwayAndComeBack(_ viewModel: PanelViewModel, whileAway: () throws -> Void = {}) async throws -> Vuelta {
        let runsBefore = viewModel.debugCalculationRuns
        viewModel.setBackground(true)
        try whileAway()
        viewModel.setBackground(false)
        let windowsAtReturn = viewModel.debugRecalculationWindowsOpened
        viewModel.reloadOnAppearIfStale()
        let windows = viewModel.debugRecalculationWindowsOpened - windowsAtReturn
        if windows > 0 {
            let termino = await EsperaConTope.hasta {
                viewModel.debugCalculationRuns - runsBefore >= viewModel.debugRecalculationWindowsOpened - windowsAtReturn
                    && !viewModel.debugHayCargaEnCurso
            }
            #expect(termino, "la vuelta abrió una espera y su cálculo no terminó")
        }
        return Vuelta(windows: windows, runs: viewModel.debugCalculationRuns - runsBefore)
    }

    @Test func volverSinQueNadaCambie_noRecalcula() async throws {
        let (viewModel, _) = try makePanel()
        try await settle(viewModel)
        let vuelta = try await goAwayAndComeBack(viewModel)
        #expect(vuelta.windows == 0, "volver sin cambios pidió \(vuelta.windows) recálculos")
        #expect(vuelta.runs == 0, "volver sin cambios recalculó \(vuelta.runs) veces")
    }

    @Test func unGuardadoMientrasEstabaFuera_recalcula() async throws {
        let (viewModel, context) = try makePanel()
        try await settle(viewModel)
        let vuelta = try await goAwayAndComeBack(viewModel) {
            let account = Account(name: "Nueva", currencyCode: "PEN", colorHex: "#000000", iconName: "banknote", type: "bank")
            context.insert(account)
            try context.save()
        }
        #expect(vuelta.runs >= 1, "un guardado con la app fuera no recalculó al volver")
    }

    @Test func dataVersionQueSubioFuera_recalcula() async throws {
        let (viewModel, _) = try makePanel()
        try await settle(viewModel)
        let vuelta = try await goAwayAndComeBack(viewModel) { session.dataVersion += 1 }
        #expect(vuelta.runs >= 1)
    }

    @Test func unRecalculoDescartadoConLaAppFuera_seRehaceAlVolver() async throws {
        // Cambiar un filtro o llegar tasas con la app fuera no mueve la firma: lo apunta el freno.
        let (viewModel, _) = try makePanel()
        try await settle(viewModel)
        let vuelta = try await goAwayAndComeBack(viewModel) { viewModel.recalculateData() }
        #expect(viewModel.debugRecalculationWindowsOpened > 0)
        #expect(vuelta.runs >= 1, "el recálculo pedido con la app fuera se perdió")
    }

    @Test func unRecalculoEnVueloCortadoAlIrse_seRehaceAlVolver() async throws {
        let (viewModel, _) = try makePanel()
        try await settle(viewModel)
        viewModel.recalculateData()
        // Sin esperar los 150 ms: el freno lo corta en su espera.
        let vuelta = try await goAwayAndComeBack(viewModel)
        #expect(vuelta.runs >= 1, "el recálculo cortado por el freno no se rehízo")
    }

    @Test func elFrenoApuntaLoQueDescarta() {
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        #expect(!viewModel.hasInterruptedWork)
        viewModel.setBackground(true)
        viewModel.recalculateData()
        #expect(viewModel.hasInterruptedWork)
    }
}
