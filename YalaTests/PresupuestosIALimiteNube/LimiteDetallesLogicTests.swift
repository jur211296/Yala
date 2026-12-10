//
//  LimiteDetallesLogicTests.swift
//  YalaTests
//
//  Presupuestos y avisos con IA 2.4, lote 4 · los detalles: la marca «≈» del límite por regla (fila, Panel, gráfica y
//  predicción), el límite de cada mes pasado en la gráfica y «Ajustar a S/ X» del aviso abriendo el editor.
//

import Foundation
import Testing

@testable import Yala

@Suite("Presupuestos · lote 4 · «≈», historial y editor desde el aviso")
@MainActor
struct LimiteDetallesLogicTests {

    private func resultado(limite: Double, aproximado: Double) -> LimiteDelPresupuesto.Resultado {
        LimiteDelPresupuesto.Resultado(
            limite: limite, reglaElegida: .segunIngresos, siguioLaRegla: true, notas: [],
            magnitudAproximada: aproximado)
    }

    // MARK: - «≈» del límite

    @Test func limite_esAproximado_porElUmbralDeSiempre() {
        #expect(resultado(limite: 1_000, aproximado: 100).esAproximado, "10 % aproximado: «≈»")
        #expect(!resultado(limite: 1_000, aproximado: 10).esAproximado, "1 %: por debajo del umbral")
        #expect(!LimiteDelPresupuesto.Resultado.fijo(1_000).esAproximado, "un monto fijo nunca lleva «≈»")
    }

    /// Lo que queda suma lo aproximado de lo gastado y del límite: el Panel usa la misma regla que la fila.
    @Test func panel_marcas_lasDeLaFila_conLaParteDelLimite() {
        let soloGastado = BudgetsViewModel.rowApproximateMarks(
            limit: 1_000, spent: 900, approximateMagnitude: 0, limitApproximateMagnitude: 0)
        #expect(soloGastado == (false, false))
        let conLimite = BudgetsViewModel.rowApproximateMarks(
            limit: 1_000, spent: 900, approximateMagnitude: 0, limitApproximateMagnitude: 50)
        #expect(conLimite.spent == false, "lo gastado no tiene nada aproximado")
        #expect(conLimite.remaining == true, "lo que queda (100) carga 50 aproximados del límite")
    }

    // MARK: - Predicción

    @Test func prediccion_diferencia_llevaMarcaSegunSuValorAbsoluto() {
        #expect(PrediccionGastoTexto.diferenciaEsAproximada(cierre: 1_260, planeado: 1_000, magnitudAproximada: 30),
                "30 de 260 es más del 5 %")
        #expect(PrediccionGastoTexto.diferenciaEsAproximada(cierre: 860, planeado: 1_000, magnitudAproximada: 30),
                "por debajo también: cuenta el valor absoluto")
        #expect(!PrediccionGastoTexto.diferenciaEsAproximada(cierre: 1_260, planeado: 1_000, magnitudAproximada: 5))
        #expect(!PrediccionGastoTexto.diferenciaEsAproximada(cierre: 860, planeado: 1_000, magnitudAproximada: 5),
                "5 de 140 no marca: el denominador es la diferencia, no el cierre ni lo planeado")
        #expect(!PrediccionGastoTexto.diferenciaEsAproximada(cierre: 1_260, planeado: 1_000, magnitudAproximada: 0))
    }

    // MARK: - Historial de la gráfica

    @Test func historial_conElMismoLimite_esUnaSolaLinea() {
        let bars = (0..<3).map { BudgetsViewModel.HistoryBar(label: "m\($0)", spent: 100, limit: 800,
                                                              limitIsApproximate: false) }
        #expect(BudgetsViewModel.historyLimitIsUniform(bars))
        #expect(BudgetsViewModel.historyLimitIsUniform([]))
    }

    @Test func historial_conLimitesPorMes_marcaCadaBarra() {
        let bars = [
            BudgetsViewModel.HistoryBar(label: "oct", spent: 100, limit: 800, limitIsApproximate: false),
            BudgetsViewModel.HistoryBar(label: "nov", spent: 100, limit: 950, limitIsApproximate: false),
        ]
        #expect(!BudgetsViewModel.historyLimitIsUniform(bars))
        let soloMarca = [
            BudgetsViewModel.HistoryBar(label: "oct", spent: 100, limit: 800, limitIsApproximate: false),
            BudgetsViewModel.HistoryBar(label: "nov", spent: 100, limit: 800, limitIsApproximate: true),
        ]
        #expect(!BudgetsViewModel.historyLimitIsUniform(soloMarca), "el «≈» de un mes también lo distingue")
    }

    // MARK: - Editor desde el aviso

    @Test func editorDesdeElAviso_prefill_conMontoYReglaFija() throws {
        let prefill = try #require(EditorDesdeElAviso.prefill(ajuste: 1_050, nombre: "Comida", periodo: .monthly))
        #expect(prefill.limit == 1_050)
        #expect(prefill.limitRule == LimiteDelPresupuesto.Regla.fijo.rawValue)
        #expect(prefill.limitRulePercent == nil)
    }

    @Test func editorDesdeElAviso_sinDatos_noAbreNada() {
        #expect(EditorDesdeElAviso.prefill(ajuste: nil, nombre: "Comida", periodo: .monthly) == nil)
        #expect(EditorDesdeElAviso.prefill(ajuste: 0, nombre: "Comida", periodo: .monthly) == nil)
        #expect(EditorDesdeElAviso.prefill(ajuste: .nan, nombre: "Comida", periodo: .monthly) == nil)
    }

    @Test func editorDesdeElAviso_peticion_unaVezYDeEsePresupuesto() {
        let peticion = EditorDesdeElAviso()
        let id = UUID()
        let otro = UUID()
        let ahora = Date(timeIntervalSince1970: 1_700_000_000)
        peticion.pedir(id, now: ahora)
        #expect(!peticion.consumir(para: otro, now: ahora), "otro presupuesto no la consume")
        #expect(peticion.consumir(para: id, now: ahora))
        #expect(!peticion.consumir(para: id, now: ahora), "una sola vez")

        peticion.pedir(id, now: ahora)
        #expect(!peticion.consumir(para: id, now: ahora.addingTimeInterval(EditorDesdeElAviso.maxAge + 1)),
                "caducada no abre el editor horas después")
    }

    /// La entrada de la notificación: el botón «Ajustar a S/ X» apunta la petición; el toque a secas, no.
    @Test func notificacion_botonAjustar_apuntaLaPeticion() {
        let id = UUID()
        let enlace = BudgetAlertRouting.deepLink(for: id)
        defer { _ = EditorDesdeElAviso.shared.consumir(para: id) }
        NotificationService.noteAction("com.apple.UNNotificationDefaultActionIdentifier", deepLink: enlace)
        #expect(EditorDesdeElAviso.shared.pendingBudgetID == nil, "el toque a secas no abre el editor")
        NotificationService.noteAction(Avisos24Categorias.verEnQueSeFue, deepLink: enlace)
        #expect(EditorDesdeElAviso.shared.pendingBudgetID == nil, "«Ver en qué se fue» tampoco")
        NotificationService.noteAction(Avisos24Categorias.ajustarPresupuesto, deepLink: enlace)
        #expect(EditorDesdeElAviso.shared.pendingBudgetID == id)
        #expect(EditorDesdeElAviso.shared.consumir(para: id))
    }
}

/// El cableado que ninguna lógica pura ve: quién pasa la parte aproximada del límite a cada pantalla.
@Suite("Presupuestos · lote 4 · cableado de «≈» y del editor desde el aviso (source-scan)")
struct LimiteDetallesWiringTests {

    private static func code(_ relativePath: String, file: StaticString = #filePath) throws -> String {
        let repoRoot = URL(fileURLWithPath: "\(file)").deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: repoRoot.appending(path: relativePath), encoding: .utf8)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") && !$0.hasPrefix("///") }
            .joined(separator: " ")
    }

    @Test func fila_pasaElLimiteAproximadoALaLineaDeGastado() throws {
        #expect(try Self.code("Yala/App/Views/Planning/BudgetRowView.swift")
            .contains("limitIsEstimate: summary.limitIsApproximate"))
        #expect(try Self.code("Yala/App/Views/Planning/Components/BudgetRemainingViews.swift")
            .contains("isEstimate: limitIsEstimate"))
    }

    @Test func panel_marcaLimiteYLoQueQueda() throws {
        let row = try Self.code("Yala/App/Views/Panel/BudgetWidgetRow.swift")
        #expect(row.contains("limitIsEstimate: summary.limitIsApproximate"))
        #expect(row.contains("isEstimate: approximateMarks.remaining"))
        let widget = try Self.code("Yala/App/Views/Panel/BudgetsWidget.swift")
        #expect(widget.contains("limitApproximateMagnitude: summary.limitResult?.magnitudAproximada"))
        #expect(try Self.code("Yala/App/Views/Panel/PanelWidgetSection.swift")
            .contains("spentApproximateMagnitudes: viewModel.budgetSpentApproximateMagnitudes"))
    }

    @Test func grafica_marcaElLimiteEnTarjetaLineaYVoiceOver() throws {
        let charts = try Self.code("Yala/App/Views/Planning/BudgetChartsView.swift")
        #expect(charts.contains("isEstimate: summary.limitIsApproximate"))
        // Lo gastado de la tarjeta lleva «≈» con la misma regla que la fila (revisor del lote 4).
        #expect(charts.contains("viewModel.spentApproximateMagnitudes[budget.persistentModelID]"))
        #expect(charts.contains("isEstimate: spentIsEstimate"))
        #expect(charts.contains("esAproximado"))
        #expect(charts.contains("historyLimitIsUniform"))
    }

    @Test func prediccion_recibeLoAproximadoDeGastadoYLimite() throws {
        let vistas = try Self.code("Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift")
        #expect(vistas.contains("gastadoAproximado + (summary.limitResult?.magnitudAproximada ?? 0)"))
        #expect(try Self.code("Yala/App/Views/Planning/BudgetRowView.swift")
            .contains("gastadoAproximado: spentApproximateMagnitude"))
    }

    @Test func avisoAbreElEditor_enElTapYEnElDetalle() throws {
        let service = try Self.code("Yala/Services/NotificationService.swift")
        #expect(service.contains("Self.noteAction(accion, deepLink: destination)"))
        let detalle = try Self.code("Yala/App/Views/Planning/BudgetDetailView.swift")
        #expect(detalle.contains("abrirEditorDelAvisoSiToca()"))
        #expect(detalle.contains("BudgetEditorView(budget: budget, prefill: pedido.prefill)"))
        // «El límite ya lo cubre» se mide contra el límite que se ve, no contra el monto fijo.
        #expect(detalle.contains("vigente(para: budget.id, limite: limiteVisible)"))
        #expect(!detalle.contains("vigente(para: budget.id, limite: budget.limitAmount)"))
    }
}
