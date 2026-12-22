//
//  CurvaDeSaldoEnProporcionTests.swift
//  YalaTests
//
//  La curva del widget de Saldo se dibuja en proporción a lo que vale el saldo (card YAL-688). Se mide la parte del alto
//  que ocupa el cambio.
//

import Foundation
import Testing

@testable import Yala

struct CurvaDeSaldoEnProporcionTests {

    /// Cuánto del alto de la gráfica ocupa la serie, de 0 a 1.
    private func share(_ values: [Double]) -> Double {
        let domain = WidgetInsightsLogic.balanceChartDomain(values)
        return ((values.max() ?? 0) - (values.min() ?? 0)) / (domain.upperBound - domain.lowerBound)
    }

    @Test func unaBajaDe02PorCiento_seVeCasiPlana() {
        #expect(share([79_604, 79_435]) < 0.02)
    }

    @Test func unCambioGrande_ocupaCasiTodoElAlto_yUnoMedianoLaMitad() {
        #expect(share([79_435, 40_000]) > 0.7)
        #expect((0.4...0.6).contains(share([88_007, 79_435])))
    }

    @Test func masCambio_nuncaSeDibujaMasChico() {
        let shares = [0.0, 0.002, 0.02, 0.1, 0.15, 0.3, 0.9].map { share([10_000, 10_000 * (1 - $0)]) }
        #expect(shares == shares.sorted())
    }

    @Test(arguments: [[0, 0], [500, 500], [-300, -300], []] as [[Double]])
    func unaSeriePlana_quedaAMediaAltura(_ values: [Double]) {
        let domain = WidgetInsightsLogic.balanceChartDomain(values)
        let value = values.first ?? 0
        #expect(domain.upperBound > domain.lowerBound)
        #expect(abs((value - domain.lowerBound) - (domain.upperBound - value)) < 0.001)
    }

    @Test func unaDeuda_seEscalaIgualQueUnSaldoAFavor() {
        #expect(abs(share([-79_604, -79_435]) - share([79_604, 79_435])) < 0.0001)
    }

    @Test func cruzarElCero_yElAcumuladoDeSoloGastos_ocupanCasiTodo() {
        #expect(share([-200, 150]) > 0.7)
        #expect(share([0, 40, 900, 4_250]) > 0.7)
    }

    @Test(arguments: [[79_604, 79_435], [-200, 150], [0, 4_250], [-10, -9_000], [0.4, 0.1]] as [[Double]])
    func todosLosPuntosCaben(_ values: [Double]) {
        let domain = WidgetInsightsLogic.balanceChartDomain(values)
        #expect(values.allSatisfy { domain.contains($0) })
    }

    @Test func elWidgetUsaEstaEscala_conLoProyectadoDentro() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: root.appending(path: "YalaWidgets/Widgets/BalanceWidget.swift"), encoding: .utf8)
        #expect(code.contains(
            #"WidgetInsightsLogic.balanceChartDomain(points.map(\.balance) + projected.map(\.balance))"#))
        #expect(code.contains(".chartYScale(domain: domain)"))
    }
}
