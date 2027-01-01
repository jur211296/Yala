//
//  OrdenDeLasDeudasDeGrupoTests.swift
//  YalaTests
//
//  Las deudas de un grupo sin simplificar salen siempre en el mismo orden: quien debe, a quién, moneda. Salían en el orden
//  de un `Dictionary`, que cambia en cada lanzamiento, y las filas de Saldos podían saltar de sitio al recalcular.
//

import Foundation
import Testing

@testable import Yala

@Suite("Deudas de grupo · siempre en el mismo orden")
struct OrdenDeLasDeudasDeGrupoTests {

    /// Cada persona debe a las que van detrás en la lista, en dos monedas: 30 deudas. Que un `Dictionary` las devuelva
    /// ordenadas por casualidad es una posibilidad entre 30!.
    private static let personas = ["ana", "beto", "carla", "dani", "eva", "fer"]
    private static let monedas = ["PEN", "USD"]

    private static let esperadas: [String] = personas.flatMap { debe in
        personas.filter { $0 > debe }.flatMap { cobra in
            monedas.map { "\(debe)-\(cobra)-\($0)" }
        }
    }

    private func gastos() -> (gastos: [SplitExpense], partes: [SplitShare]) {
        var gastos: [SplitExpense] = []
        var partes: [SplitShare] = []
        for moneda in Self.monedas {
            for paga in Self.personas {
                let deudores = Self.personas.filter { $0 < paga }
                guard !deudores.isEmpty else { continue }
                let gasto = SplitExpense(
                    groupZoneID: "zona", amount: Double(deudores.count) * 10, currencyCode: moneda,
                    expenseDescription: "Cena", paidByMemberID: paga)
                gastos.append(gasto)
                partes += deudores.map { SplitShare(expenseID: gasto.id, memberID: $0, amount: 10) }
            }
        }
        return (gastos, partes)
    }

    private func deudas(_ gastos: [SplitExpense], _ partes: [SplitShare]) -> [Debt] {
        GroupBalanceService.calculateDebts(expenses: gastos, shares: partes, settlements: [], simplifyDebts: false)
    }

    @Test func salenPorQuienDebe_aQuien_yMoneda() {
        let (gastos, partes) = gastos()
        #expect(deudas(gastos, partes).map(\.id) == Self.esperadas)
    }

    @Test func conLosGastosEnOtroOrden_salenIgual() {
        let (gastos, partes) = gastos()
        for _ in 0..<20 {
            #expect(deudas(gastos.shuffled(), partes.shuffled()).map(\.id) == Self.esperadas)
        }
    }

    /// El sentido de la deuda cuenta, no el orden interno de la pareja: «fer debe a ana» va detrás de «beto debe a carla».
    @Test func cuentaQuienDebe_noElPrimeroDeLaPareja() {
        let pagaAna = SplitExpense(
            groupZoneID: "zona", amount: 10, currencyCode: "PEN", expenseDescription: "Taxi", paidByMemberID: "ana")
        let pagaCarla = SplitExpense(
            groupZoneID: "zona", amount: 10, currencyCode: "PEN", expenseDescription: "Cine", paidByMemberID: "carla")
        let partes = [
            SplitShare(expenseID: pagaAna.id, memberID: "fer", amount: 10),
            SplitShare(expenseID: pagaCarla.id, memberID: "beto", amount: 10),
        ]
        #expect(deudas([pagaAna, pagaCarla], partes).map(\.id) == ["beto-carla-PEN", "fer-ana-PEN"])
    }

    @Test func convertidasAUnaMoneda_tambienSalenEnOrden() {
        let (gastos, partes) = gastos()
        let enSoles = deudas(gastos, partes).filter { $0.currencyCode == "PEN" }
        let convertidas = GroupBalanceService.consolidatedDebts(from: enSoles.shuffled(), targetCurrency: "PEN")
        #expect(convertidas.map(\.id) == Self.esperadas.filter { $0.hasSuffix("PEN") })
        #expect(convertidas.allSatisfy { $0.amount == 10 })
    }
}
