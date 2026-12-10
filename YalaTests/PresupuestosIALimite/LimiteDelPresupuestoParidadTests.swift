//
//  LimiteDelPresupuestoParidadTests.swift
//  YalaTests
//
//  Un límite por regla CUADRA en todas las superficies (Presupuestos y avisos con IA 2.4, lote 2): Planificación, el
//  contexto de Yala IA y, por el cableado, el Panel, Salud financiera, la nota de salud, Insights, el widget y los
//  avisos. Dos mitades:
//   - con datos: un presupuesto «20 % de lo que ganas» con S/ 3,000 cobrados en el mes da S/ 600 en Planificación
//     (`BudgetsViewModel.buildSummary`) y en el contexto del chat (`FullFinancialContextBuilder`), lo mismo que la
//     función única; y un presupuesto de antes sigue dando su monto;
//   - el cableado: cada superficie lee el límite de `LimiteDelPresupuesto` y ninguna lee `limitAmount` a pelo para la
//     cifra (las lecturas que quedan, del respaldo, van listadas).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Límite del presupuesto · cuadra en todas las pantallas", .serialized)
@MainActor
struct LimiteDelPresupuestoParidadTests {

    /// S/ 3,000 cobrados el día 1 a las 00:00 del mes en curso (siempre en el pasado, sea cual sea la hora de la corrida)
    /// y un presupuesto mensual al 20 % de lo que ganas, con S/ 700 de respaldo.
    private func escenario(regla: LimiteDelPresupuesto.Regla) throws -> (ModelContext, Budget) {
        let context = try makeTestContext()
        let calendar = userConfiguredCalendar()
        let inicio = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        let cuenta = Account(name: "PRUEBA-Cuenta", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                             type: "checking")
        let sueldo = Yala.Category(name: "PRUEBA-Sueldo", colorHex: "#00C2CB", isIncome: true)
        context.insert(cuenta)
        context.insert(sueldo)
        context.insert(TransactionItem(date: inicio, amount: 3_000, currencyCode: "PEN", category: sueldo, account: cuenta))
        // S/ 60 gastados: con el límite de 600 es el 10 %; con el monto escrito (700), el 8,57 %.
        let comida = Yala.Category(name: "PRUEBA-Comida", colorHex: "#FF4DA6", isIncome: false)
        context.insert(comida)
        context.insert(TransactionItem(date: inicio, amount: -60, currencyCode: "PEN", category: comida, account: cuenta))
        let budget = Budget(currencyCode: "PEN", limitAmount: 700, name: "PRUEBA-Comida fuera")
        budget.limitRule = regla.rawValue
        budget.limitRulePercent = regla == .segunIngresos ? 20 : 0
        context.insert(budget)
        try context.save()
        return (context, budget)
    }

    private func contextoDelChat(_ budget: Budget, transacciones: [TransactionItem]) -> FullFinancialContext {
        FullFinancialContextBuilder().buildFromArrays(
            transactions: transacciones, budgets: [budget], accounts: [], tags: [], scheduledPayments: [],
            currencyCode: "PEN", currencyDisplay: "S/", converter: CurrencyConverter.shared, language: "es",
            country: "PE", includeAnomalies: false
        )
    }

    @Test func unaReglaDaLaMismaCifraEnPlanificacionYEnElChat() throws {
        let (context, budget) = try escenario(regla: .segunIngresos)
        let unica = LimiteDelPresupuesto.enCurso(budget)
        #expect(unica.siguioLaRegla)
        #expect(unica.limite == 600)

        let planificacion = BudgetsViewModel()
        planificacion.setContext(context)
        let summary = planificacion.buildSummary(for: budget, defaultCurrencyCode: "PEN")
        #expect(summary.limit == 600, "Planificación (fila, detalle y gráficas leen el resumen).")
        #expect(summary.limitResult == unica)

        let transacciones = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(contextoDelChat(budget, transacciones: transacciones).budgets.first?.limit == 600, "Yala IA.")

        // El widget: la foto que se publica al App Group (mismo `limitAmount` y mismo porcentaje que la fila).
        let foto = WidgetDataCache.buildSnapshot(context: context).widget
        let delWidget = try #require(foto.budgets.first { $0.name == budget.name })
        #expect(delWidget.limitAmount == 600, "Widget.")
        #expect(abs(delWidget.percentUsed - summary.percentage) < 0.0001)
        #expect(abs(summary.percentage - 10) < 0.0001, "El porcentaje usa el límite por regla, no el monto escrito.")
    }

    /// La predicción del lote 1 («cómo cierra el mes») compara contra el MISMO límite que la fila: con «20 % de lo que
    /// ganas», 600 y no los 700 escritos. Sin esto, la fila decía lo que queda de 600 y la predicción medía contra 700.
    @Test func laPrediccionComparaContraElLimiteDelMes() throws {
        let (context, budget) = try escenario(regla: .segunIngresos)
        let planificacion = BudgetsViewModel()
        planificacion.setContext(context)
        let summary = planificacion.buildSummary(for: budget, defaultCurrencyCode: "PEN")
        #expect(PrediccionGastoEntrada.limiteParaPrediccion(summary) == 600)
        #expect(PrediccionGastoEntrada.limiteParaPrediccion(summary) == summary.limit)

        let vistas = Self.codigo(try Self.fuente("Yala/App/Logic/PrediccionGasto/PrediccionGastoVistas.swift"))
        #expect(vistas.contains("limiteParaPrediccion(summary)"), "La fila y el detalle no leen el límite del mes.")
        #expect(!vistas.contains("budget.limitAmount"), "La predicción lee `limitAmount` a pelo.")
    }

    @Test func unPresupuestoDeAntesSigueIgualEnTodas() throws {
        let (context, budget) = try escenario(regla: .fijo)
        #expect(LimiteDelPresupuesto.enCurso(budget).limite == 700)
        let planificacion = BudgetsViewModel()
        planificacion.setContext(context)
        #expect(planificacion.buildSummary(for: budget, defaultCurrencyCode: "PEN").limit == 700)
        let transacciones = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(contextoDelChat(budget, transacciones: transacciones).budgets.first?.limit == 700)
    }

    // MARK: - Cableado

    private static func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Sin comentarios: documentar el invariante no puede ponerlo en rojo.
    private static func codigo(_ texto: String) -> String {
        texto.components(separatedBy: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? linea }
            .joined(separator: "\n")
    }

    /// Cada superficie y las lecturas de `limitAmount` que conserva a propósito (el respaldo con monto fijo).
    static let superficies: [(ruta: String, lecturasPermitidas: Int)] = [
        ("Yala/App/ViewModels/BudgetsViewModel.swift", 1),          // telemetría de filtros vacíos
        ("Yala/App/ViewModels/PanelViewModel.swift", 0),
        ("Yala/App/Views/Planning/BudgetRowView.swift", 1),          // VoiceOver del respaldo
        ("Yala/App/Views/Planning/BudgetDetailView.swift", 1),       // respaldo sin resumen
        ("Yala/App/Views/Planning/BudgetChartsView.swift", 0),
        ("Yala/App/Views/Planning/Components/DailyAllowanceLine.swift", 0),
        ("Yala/App/Views/Panel/BudgetWidgetRow.swift", 0),
        ("Yala/App/Views/Panel/BudgetsWidget.swift", 0),
        ("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleCargador.swift", 0),
        ("Yala/App/Logic/Calculators/FinancialScoreCalculator.swift", 1), // «¿tiene límite?» antes de la regla
        ("Yala/App/Logic/Calculators/InsightsCalculator.swift", 0),
        ("Yala/Services/BudgetAlertService.swift", 0),
        ("Yala/Services/WidgetDataCache.swift", 0),
        ("Yala/Services/Chat/FullFinancialContextBuilder.swift", 0),
    ]

    /// La fila y el detalle marcan «≈» en lo que queda con la MISMA regla (lo gastado y el límite por regla).
    @Test func filaYDetalleMarcanLoQueQuedaConLaMismaRegla() throws {
        for ruta in ["Yala/App/Views/Planning/BudgetRowView.swift", "Yala/App/Views/Planning/BudgetDetailView.swift"] {
            let codigo = Self.codigo(try Self.fuente(ruta))
            #expect(codigo.contains("rowApproximateMarks("), "\(ruta) no usa `rowApproximateMarks`.")
            #expect(codigo.contains("limitApproximateMagnitude: summary.limitResult?.magnitudAproximada"),
                    "\(ruta) no suma la parte aproximada del límite.")
        }
    }

    @Test(arguments: superficies.map(\.ruta))
    func cadaSuperficieLeeElLimiteDeLaFuncionUnica(_ ruta: String) throws {
        let codigo = Self.codigo(try Self.fuente(ruta))
        let permitidas = Self.superficies.first { $0.ruta == ruta }?.lecturasPermitidas ?? 0
        let lecturas = codigo.components(separatedBy: "budget.limitAmount").count - 1
        #expect(lecturas <= permitidas, "\(ruta) lee `limitAmount` a pelo \(lecturas) veces (permitidas \(permitidas)).")
        let usaLaFuncion = codigo.contains("LimiteDelPresupuesto.") || codigo.contains("summary.limit")
        #expect(usaLaFuncion, "\(ruta) no lee el límite de `LimiteDelPresupuesto`.")
    }
}
