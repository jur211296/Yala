//
//  ArreglosFinde23FlujoTests.swift
//  YalaTests
//
//  Arreglos 2.3 (2 de 3), 28-nov-2026: lo que el Flujo de caja dice con sus textos.
//  - «Ingresos/Gastos no considerados» del mes en curso: lo real y lo que falta, coherente con el total de la sección.
//  - Un ingreso por debajo de lo planeado en un mes cerrado dice «Te faltó recibir», en pasado.
//  - «Ver proyectado» sin plan nombra los ingresos fijos detectados en su rótulo.
//  - Los textos nuevos existen en los 16 idiomas.
//

import Foundation
import Testing
@testable import Yala

struct ArreglosFinde23FlujoTests {

    // MARK: - Fila «no considerados»

    @Test func filaNoConsiderados_mesEnCurso_conFijoPorLlegar_diceLoRealYLoQueFalta() {
        // Un sueldo fijo detectado de 3.000 que aún no llega: lo real es 0 y el total de Ingresos ya suma 3.000.
        let figures = CashFlowOthersRowLogic.figures(real: 0, planned: 3_000, left: 3_000, monthIsCurrent: true)
        #expect(figures.shown == 0)
        #expect(figures.left == 3_000)
        #expect(figures.shown + (figures.left ?? 0) == 3_000, "La fila suma lo mismo que cuenta el total")
    }

    @Test func filaNoConsiderados_mesEnCurso_sinNadaPorLlegar_noDiceFaltan() {
        let figures = CashFlowOthersRowLogic.figures(real: 420, planned: 420, left: 0, monthIsCurrent: true)
        #expect(figures == .init(shown: 420, left: nil))
    }

    @Test func filaNoConsiderados_mesPasado_soloLoReal() {
        // En un mes cerrado no falta nada que llegar, aunque el cálculo dejara un resto.
        let figures = CashFlowOthersRowLogic.figures(real: 1_200, planned: 1_500, left: 300, monthIsCurrent: false)
        #expect(figures == .init(shown: 1_200, left: nil))
    }

    @Test func filaNoConsiderados_mesQueViene_loEsperado() {
        let figures = CashFlowOthersRowLogic.figures(real: nil, planned: 3_000, left: 3_000, monthIsCurrent: false)
        #expect(figures == .init(shown: 3_000, left: nil))
    }

    @Test func filaNoConsiderados_gastos_mismaRegla() {
        // Gastos no considerados del mes en curso: lo gastado y lo variable que falta.
        let figures = CashFlowOthersRowLogic.figures(real: 350, planned: 390, left: 40, monthIsCurrent: true)
        #expect(figures == .init(shown: 350, left: 40))
    }

    // MARK: - «Te faltó recibir»

    @Test func ingresoPorDebajo_mesCerrado_diceEnPasado() {
        #expect(CashFlowDetailLineRow.incomeLabel(isOver: false, monthIsPast: true) == L10n.UXL18.toReceivePast)
        #expect(L10n.UXL18.toReceivePast != L10n.UXL18.toReceive)
    }

    @Test func ingresoPorDebajo_mesNoCerrado_diceTeFaltaRecibir() {
        #expect(CashFlowDetailLineRow.incomeLabel(isOver: false, monthIsPast: false) == L10n.UXL18.toReceive)
    }

    @Test func ingresoDeMas_diceRecibisteDeMas_enCualquierMes() {
        #expect(CashFlowDetailLineRow.incomeLabel(isOver: true, monthIsPast: true) == L10n.UXL18.receivedExtra)
        #expect(CashFlowDetailLineRow.incomeLabel(isOver: true, monthIsPast: false) == L10n.UXL18.receivedExtra)
    }

    @Test func gastoGemelo_sigueIgual() {
        #expect(CashFlowDetailLineRow.expenseLabel(isOver: false, monthIsPast: true) == L10n.UXL9.leftoverLabel)
        #expect(CashFlowDetailLineRow.expenseLabel(isOver: false, monthIsPast: false) == L10n.UXL9.remainingLabel)
    }

    // MARK: - Fuente de «Ver proyectado»

    private func result(_ income: ProjectedFlowCalculator.Source, _ expense: ProjectedFlowCalculator.Source)
        -> ProjectedFlowBuilder.Result {
        ProjectedFlowBuilder.Result(flows: [:], incomeSource: income, expenseSource: expense, isApproximate: false)
    }

    @Test func fuente_ingresosFijosSinGastoVariable_nombraLosIngresos() {
        let r = result(.detectedIncome, .scheduledOnly)
        #expect(r.source(for: .income) == .detectedIncome)
        #expect(r.source(for: .balance) == .detectedIncome, "El saldo sin gasto variable también los nombra")
        #expect(r.source(for: .expense) == .scheduledOnly)
    }

    @Test func fuente_ritmoYIngresosFijos_enElSaldo_nombraLosDos() {
        let r = result(.detectedIncome, .rhythm)
        #expect(r.source(for: .balance) == .rhythmAndDetectedIncome)
        #expect(r.source(for: .expense) == .rhythm)
        #expect(r.source(for: .income) == .detectedIncome)
    }

    @Test func fuente_conPlan_mandaElPlan() {
        #expect(result(.plan, .plan).source(for: .balance) == .plan)
        #expect(result(.detectedIncome, .plan).source(for: .balance) == .plan)
    }

    @Test func fuente_soloRitmo_yNada_sinCambios() {
        #expect(result(.scheduledOnly, .rhythm).source(for: .balance) == .rhythm)
        #expect(result(.scheduledOnly, .scheduledOnly).source(for: .balance) == .scheduledOnly)
    }

    @Test func fuente_cadaRotuloEsDistinto() {
        let all: [ProjectedFlowCalculator.Source] = [.plan, .rhythm, .scheduledOnly, .detectedIncome,
                                                     .rhythmAndDetectedIncome]
        let texts = all.map { L10n.ProjectedFlow.source($0) }
        #expect(Set(texts).count == all.count)
        #expect(texts.allSatisfy { !$0.hasPrefix("trend.projected.") }, "Ningún rótulo sale como clave")
    }

    // MARK: - Los 16 idiomas

    private static let keys = [
        "trend.projected.source.detectedIncome",
        "trend.projected.source.rhythmAndDetectedIncome",
        "cashflow.l18.row.toReceivePast",
        "cashflow.l18.others.left",
    ]

    private static func strings(_ lang: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil,
                                                 forLocalization: lang), "Falta Localizable.strings de \(lang)")
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func textosNuevos_enLos16Idiomas() throws {
        let langs = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR",
                     "pt-PT", "zh-Hans"]
        for lang in langs {
            let dict = try Self.strings(lang)
            for key in Self.keys {
                let value = try #require(dict[key], "\(lang) no tiene \(key)")
                #expect(!value.isEmpty)
                if key == "cashflow.l18.others.left" { #expect(value.contains("%@"), "\(lang): \(key) lleva la cifra") }
            }
        }
        // Español neutro en es y es-419.
        #expect(try Self.strings("es")["cashflow.l18.row.toReceivePast"] == "Te faltó recibir")
        #expect(try Self.strings("es-419")["cashflow.l18.row.toReceivePast"] == "Te faltó recibir")
    }
}
