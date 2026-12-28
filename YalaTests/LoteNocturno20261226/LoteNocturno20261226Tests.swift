//
//  LoteNocturno20261226Tests.swift
//  YalaTests / LoteNocturno20261226
//
//  Lote nocturno del 26-dic-2026: el Panel no enseña su vacío mientras calcula (YAL-779) y la marca «≈» en «Resumen del
//  mes» (YAL-776), en las filas del camino de emergencia de los widgets (YAL-417) y en la tarjeta «Saldo» de Tendencias
//  (YAL-426). `YalaTests` no compila `YalaWidgets`: lo de los widgets se fija leyendo su código.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

private func fuente(_ ruta: String) throws -> String {
    let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()
    return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.hasPrefix("//") && !$0.isEmpty }.joined(separator: " ")
}

@Suite("Lote 26-dic · el Panel distingue «cargando» de «sin datos» (YAL-779)", .serialized)
@MainActor
struct PanelCargandoNoEsSinDatosTests {

    private let session = SessionState()

    /// La señal que quita el bloque gris tiene que llegar siempre: con datos y con el almacén vacío, o el vacío de verdad
    /// no saldría nunca.
    @Test("El primer cálculo sube la señal, con datos y sin ellos", arguments: [0, 40])
    func laSenalLlegaSiempre(movimientos: Int) async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        if movimientos > 0 { try CuelguesFixture.seed(container, count: movimientos, now: .now) }
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        #expect(!viewModel.hasCalculatedBalance)
        viewModel.setContext(ModelContext(container), defaultCurrencyCode: "PEN", sessionState: session)
        viewModel.reloadAndRecalculate()

        var vueltas = 0
        while !viewModel.hasCalculatedBalance, vueltas < 400 {
            vueltas += 1
            // Con datos y sin la señal, la tendencia aún está vacía: es el hueco en que salía «Aquí aparecerán tus datos».
            #expect(viewModel.processedTrendPoints.isEmpty)
            try await Task.sleep(for: .milliseconds(25))
        }
        #expect(viewModel.hasCalculatedBalance)
        #expect(viewModel.isReady)
        // Presupuestos y pagos salen una etapa después, con su propia señal.
        while !viewModel.hasCalculatedPlanning, vueltas < 400 {
            vueltas += 1
            try await Task.sleep(for: .milliseconds(25))
        }
        #expect(viewModel.hasCalculatedPlanning)
        // Con datos, la tendencia sale con la señal: al quitarse el bloque gris no queda un vacío detrás.
        if movimientos > 0 { #expect(!viewModel.processedTrendPoints.isEmpty) }
    }

    @Test("Todos los widgets del Panel pasan por la espera, con esa señal")
    func cableado() throws {
        let panel = try fuente("Yala/App/Views/Panel/PanelWidgetSection.swift")
        #expect(panel.contains(
            "widget.modifier(WidgetsAntesDelPrimerCalculo(viewModel: viewModel, type: config.type, small: config.size == .small))"))
        #expect(panel.contains("case .budgets, .scheduledPayments: !viewModel.hasCalculatedPlanning default: !viewModel.hasCalculatedBalance"))
        #expect(panel.contains(".opacity(calculando ? 0 : 1) .allowsHitTesting(!calculando) .accessibilityHidden(calculando)"))
    }
}

@Suite("Lote 26-dic · «≈» en los widgets y en Tendencias")
struct AproximadoLote20261226Tests {

    @Test("«Resumen del mes»: la fila lleva su marca, y «Otros» la de lo que no se ve (YAL-776)")
    func resumenDelMes() throws {
        let widget = try fuente("YalaWidgets/Widgets/MonthSummaryWidget.swift")
        #expect(widget.contains("isEstimate: category.isApproximate ?? false"))
        // Lo dudoso sale de las mismas categorías que suma la fila: la foto trae 20, y la 21 no está en la cifra.
        #expect(widget.contains("let othersAmount = categories.dropFirst(limit).reduce(0) { $0 + $1.amount }"))
        #expect(widget.contains("let othersMagnitudes = categories.dropFirst(limit).compactMap(\\.approximateMagnitude)"))
        #expect(widget.contains("""
            isApproximate: WidgetDataService.othersIsApproximate( total: othersApproximate, shown: [], amount: othersAmount)
            """))
        // El extragrande vertical pinta las mismas filas: una lista propia volvería a perder la marca.
        #expect(try fuente("YalaWidgets/Widgets/MonthSummaryPortraitView.swift").contains("MonthSummaryCategories("))
    }

    @Test("Lo aproximado de «Otros» es lo del período menos lo de las filas que se ven")
    func magnitudDeOtros() {
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: 50, shown: [20, 0, 0, 0]) == 30)
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: 20, shown: [20, 0, 0, 0]) == 0)
        // Una foto vieja no lo sabe: sin marca, no inventada.
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: nil, shown: [20]) == nil)
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: 50, shown: [20, nil]) == nil)
    }

    @Test("Camino de emergencia: cada fila mide lo que salió de una tasa provisional contra su importe (YAL-417)")
    func caminoDeEmergencia() throws {
        let servicio = try fuente("YalaWidgets/Services/WidgetDataService.swift")
        #expect(servicio.contains("""
            if tx.isExchangeRateProvisional ?? false { approximates[key, default: 0] += abs(tx.amountInPreferredCurrency) }
            """))
        #expect(servicio.contains("""
            isApproximate: marksApproximate(approximate: item.approximate, total: abs(item.amount)), \
            approximateMagnitude: item.approximate
            """))
    }

    @Test("Tarjeta «Saldo» de Tendencias: las tres cifras llevan la marca del saldo final (YAL-426)")
    func tarjetaSaldo() throws {
        let carrusel = try fuente("Yala/App/Views/Panel/TrendsCarouselWidget.swift")
        #expect(carrusel.contains("case .balance: return viewModel.trendFinalBalanceIsApproximate"))
        // Con el dedo sobre la gráfica la cifra es la de un punto, con la marca de ese punto (YAL-787).
        #expect(carrusel.contains("guard let focusedPoint else { return trendTotalIsApproximate }"))
        #expect(carrusel.components(separatedBy: "isEstimate: currentKPIIsApproximate").count == 3, "cabecera normal y accesible")
        #expect(carrusel.components(separatedBy: "isEstimate: trendTotalIsApproximate").count == 2, "tarjeta pequeña")
        #expect(carrusel.components(separatedBy: "value: currentKPIValue,").count == 3, "ninguna otra cifra del total sin marca")
    }
}
