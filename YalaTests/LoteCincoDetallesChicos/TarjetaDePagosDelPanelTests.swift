//
//  TarjetaDePagosDelPanelTests.swift
//  YalaTests
//
//  YAL-773: la tarjeta pequeña de Pagos planificados del Panel enseña la misma cifra que «Te falta pagar», así que lleva
//  «≈» en los mismos casos: cuando suma un pago de monto variable que aún no se pagó.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Panel · «≈» en lo que falta pagar", .serialized)
struct TarjetaDePagosDelPanelTests {

    /// El ViewModel la guarda en `weak`.
    private let session = SessionState()

    /// Un pago de una sola vez que vence hoy: cae siempre en el mes que calcula el Panel.
    private func datos(variable: Bool, saltado: Bool = false) async throws -> PanelScheduledPaymentsData {
        let context = try makeTestContext()
        let hoy = Date.now
        let pago = ScheduledPayment(name: "PRUEBA Internet", amount: 90, currencyCode: "PEN", isRecurring: false,
                                    nextDueDate: hoy, isVariableAmount: variable)
        context.insert(pago)
        if saltado { pago.skipDate(hoy) }
        try context.save()
        // `SessionState()` toma el período de `UserDefaults`, y otra suite puede haber dejado «Mes pasado».
        session.selectedPeriod = .thisMonth
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        viewModel.setContext(context, defaultCurrencyCode: "PEN", sessionState: session)
        let antes = viewModel.debugCalculationRuns
        viewModel.loadData()
        viewModel.exchangeRatesDidUpdate()
        for _ in 0..<150 where viewModel.debugCalculationRuns == antes || viewModel.scheduledPaymentsWidget.activeCount == 0 {
            try await Task.sleep(for: .milliseconds(20))
        }
        let datos = viewModel.scheduledPaymentsWidget
        try #require(datos.activeCount == 1, "El Panel no calculó la tarjeta de pagos.")
        return datos
    }

    // Mutante: no pasar `pendingIsEstimate` → el Panel dice «S/ 90» y Planificación «≈ S/ 90».
    @Test("Un monto variable pendiente la enciende; uno fijo o saltado, no")
    func marca() async throws {
        let flag = SessionState.shared.needsExchangeRateWidgetRefresh
        defer { SessionState.shared.needsExchangeRateWidgetRefresh = flag }
        let variable = try await datos(variable: true)
        #expect(variable.pendingIsEstimate && variable.pendingCount == 1)
        let fijo = try await datos(variable: false)
        #expect(!fijo.pendingIsEstimate && fijo.pendingCount == 1)
        let saltado = try await datos(variable: true, saltado: true)
        #expect(!saltado.pendingIsEstimate && saltado.pendingCount == 0)
    }

    @Test("La tarjeta le pasa la marca a su cifra")
    func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let vista = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Panel/ScheduledPaymentsWidget.swift"),
                               encoding: .utf8)
        #expect(vista.contains("isEstimate: data.pendingIsEstimate"))
    }
}
