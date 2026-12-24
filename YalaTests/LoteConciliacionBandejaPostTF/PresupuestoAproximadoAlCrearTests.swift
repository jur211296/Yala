//
//  PresupuestoAproximadoAlCrearTests.swift
//  YalaTests
//
//  Al crear un presupuesto, «Te quedan» lleva «≈» cuando lo gastado sale de una tasa provisional, como en la lista de
//  Planificación (card YAL-742). Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct PresupuestoAproximadoAlCrearTests {

    /// 3.70 soles por dólar, con la calidad que se pida.
    private struct Tasa: CurrencyConverting {
        let calidad: RateQuality

        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal {
            convertWithLatestRate(amount, from: from, to: to)
        }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal {
            from == to ? amount : amount * Decimal(3.7)
        }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date) -> (amount: Decimal, quality: RateQuality) {
            convertCheckedWithLatestRate(amount, from: from, to: to)
        }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String) -> (amount: Decimal, quality: RateQuality) {
            (convertWithLatestRate(amount, from: from, to: to), calidad)
        }
    }

    private func gastado(_ montos: [(Double, String)], _ calidad: RateQuality) throws -> TutorialPlanningMath.BudgetSpent {
        let context = try makeTestContext()
        let categoria = Category(name: "Viajes", colorHex: "#5457E8", isIncome: false)
        context.insert(categoria)
        let sub = Subcategory(name: "Hoteles", category: categoria)
        context.insert(sub)
        let registros = montos.map { monto, moneda in
            let tx = TransactionItem(date: .now, amount: -monto, currencyCode: moneda)
            context.insert(tx)
            tx.subcategory = sub
            tx.category = categoria
            return tx
        }
        return TutorialPlanningMath.budgetSpentChecked(subcategoryIDs: [sub.shortcutID], period: .monthly, currencyCode: "PEN",
                                                       transactions: registros, converter: Tasa(calidad: calidad))
    }

    // Mutante: no pasar la magnitud aproximada → sin «≈».
    @Test("Con una tasa provisional, «Te quedan» y lo gastado llevan «≈»; con la exacta, no")
    func laMarca() throws {
        let provisional = try gastado([(100, "USD")], .staticFallback)
        #expect(abs(provisional.spent - 370) < 0.01 && abs(provisional.approximateMagnitude - 370) < 0.01)
        #expect(provisional.marks(limit: 1_000) == (true, true))
        #expect(provisional.marks(limit: nil) == (true, false), "Sin límite no hay «Te quedan».")
        #expect(try gastado([(100, "USD")], .exact).marks(limit: 1_000) == (false, false))
        #expect(try gastado([(370, "PEN")], .staticFallback).marks(limit: 1_000) == (false, false))
    }

    @Test("Es la misma regla que la fila de Planificación: lo que pesa poco no la lleva")
    func pesaPoco() throws {
        let mezcla = try gastado([(500, "PEN"), (1, "USD")], .staticFallback)
        let fila = BudgetsViewModel.rowApproximateMarks(limit: 1_000, spent: mezcla.spent,
                                                        approximateMagnitude: mezcla.approximateMagnitude)
        #expect(mezcla.marks(limit: 1_000) == fila)
        #expect(!fila.remaining)
    }

    /// Las tres pantallas en que se crea un presupuesto pasan la marca a su tarjeta.
    @Test func lasTresTarjetas() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for (ruta, marca) in [
            ("Yala/App/Views/Onboarding/PrimerosPasos/FirstBudgetFlowView.swift",
             "remainingIsApproximate: spentInDraft.marks(limit: draft.limit).remaining"),
            ("Yala/App/Views/Onboarding/PrimerosPasos/FirstBudgetFlowView.swift", "T.categoriesSpent(moneySpentThisMonth)"),
            ("Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift",
             "remainingIsApproximate: gastadoActual.marks(limit: estado.tope).remaining"),
            ("Yala/App/Views/Chat/Guiados/ChatGuidedFlowCard.swift",
             "isEstimate: spent.marks(limit: answers.amount).remaining"),
        ] {
            #expect(try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8).contains(marca), "\(ruta)")
        }
    }
}
