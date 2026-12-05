//
//  PaginaOcultaEsperaTests.swift
//  YalaTests
//
//  Tirones de 2.3.1 (5-dic-2026): una página montada pero oculta no recalcula; apunta el trabajo y lo hace al aparecer.
//  Medido en el iPhone 14 con la cuenta real (TestFlight 2.3.1, 3.078 registros): abrir Flujo de caja recargaba a la
//  vez Registros, Estadísticas y el Panel ocultos (1,7 s de hilo principal). Con 3.100 registros en Yala Dev, cambiar
//  el período en Registros pasó de 4,8-5,7 s de hilo principal (bloqueo máx. 1,56 s) a 2,4-2,5 s (máx. 0,41 s).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · la página oculta espera")
struct PaginaOcultaEsperaDecisionTests {

    @Test("A la vista, calcula; oculta, apunta; la aparición siempre calcula",
          arguments: [
            (true, false, PaginaOcultaEspera.Decision.calcularAhora),
            (false, false, .apuntarParaAlAparecer),
            (false, true, .calcularAhora),
            (true, true, .calcularAhora),
          ])
    func decision(visible: Bool, desdeLaEntrada: Bool, esperado: PaginaOcultaEspera.Decision) {
        #expect(PaginaOcultaEspera.decidir(paginaVisible: visible, desdeLaEntrada: desdeLaEntrada) == esperado)
    }
}

@MainActor
@Suite("Tirones 2.3.1 · el Panel oculto no recalcula", .serialized)
struct PanelOcultoNoRecalculaTests {

    /// El ViewModel guarda `sessionState` en `weak`: el test la retiene.
    private let session = SessionState()

    private func makePanel() throws -> PanelViewModel {
        let context = try makeTestContext()
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        viewModel.setContext(context, defaultCurrencyCode: "PEN", sessionState: session)
        return viewModel
    }

    private func waitForRuns(_ viewModel: PanelViewModel, reaching target: Int) async throws {
        for _ in 0..<100 where viewModel.debugCalculationRuns < target {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    /// Deja pasar la espera de 150 ms con margen, para afirmar que NO hubo cálculo.
    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(400))
    }

    private func appearOnce(_ viewModel: PanelViewModel) async throws -> Int {
        let before = viewModel.debugCalculationRuns
        viewModel.setPageShown(true)
        viewModel.reloadOnAppearIfStale()
        try await waitForRuns(viewModel, reaching: before + 1)
        return viewModel.debugCalculationRuns
    }

    @Test("Control: a la vista, un aviso de datos calcula")
    func visible_calculates() async throws {
        let viewModel = try makePanel()
        let runs = try await appearOnce(viewModel)
        viewModel.reloadAndRecalculate()
        try await waitForRuns(viewModel, reaching: runs + 1)
        #expect(viewModel.debugCalculationRuns == runs + 1)
    }

    @Test("Oculto: los avisos no calculan ni abren espera, y la vuelta hace UNO con recarga")
    func hidden_defersToTheReturn() async throws {
        let viewModel = try makePanel()
        let runs = try await appearOnce(viewModel)
        let windows = viewModel.debugRecalculationWindowsOpened
        viewModel.setPageShown(false)
        viewModel.recalculateData()          // un filtro que cambió en Registros
        viewModel.reloadAndRecalculate()     // un aviso de datos (lo que bajó la nube, un guardado)
        viewModel.recalculateData()
        try await settle()
        #expect(viewModel.debugCalculationRuns == runs, "oculto no calcula")
        #expect(viewModel.debugRecalculationWindowsOpened == windows, "oculto tampoco abre la espera de 150 ms")
        #expect(viewModel.hasInterruptedWork, "lo pedido queda apuntado")

        viewModel.setPageShown(true)
        viewModel.reloadOnAppearIfStale()
        try await waitForRuns(viewModel, reaching: runs + 1)
        try await settle()
        #expect(viewModel.debugCalculationRuns == runs + 1, "la vuelta lo hace, y una sola vez")
        #expect(!viewModel.hasInterruptedWork)
    }
}
