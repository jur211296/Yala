//
//  AvisoPresupuestoAproximadoTests.swift
//  YalaTests / ArreglosChicosApp
//
//  YAL-698: el aviso de un presupuesto marca con «≈» lo gastado y el límite cuando lo que salió de una tasa aproximada pesa
//  en esa cifra, con el umbral de las pantallas (`ApproximateMarkThreshold`).
//

import Foundation
import Testing

@testable import Yala

@Suite("Aviso de presupuesto · montos aproximados")
@MainActor
struct AvisoPresupuestoAproximadoTests {

    private func cuerpo(gastado: Double = 90, limite: Double = 100, dudosoGastado: Double = 0, dudosoLimite: Double = 0,
                        umbral: Int = 90) -> String {
        BudgetAlertService.notificationBody(
            budgetName: "Comida", threshold: umbral, spent: gastado, limit: limite, currencyCode: "PEN",
            approximateMagnitude: dudosoGastado, limitApproximateMagnitude: dudosoLimite)
    }

    private func marcas(_ texto: String) -> Int { texto.components(separatedBy: "≈").count - 1 }

    @Test func sinConversiones_noLlevaMarca() {
        #expect(marcas(cuerpo()) == 0)
    }

    @Test func cadaCifraLlevaSuMarca() {
        let simbolo = CurrencyUtils.symbol(for: "PEN")
        let gastado = cuerpo(dudosoGastado: 40)
        #expect(marcas(gastado) == 1)
        #expect(gastado.contains("≈ \(simbolo)90"))
        let limite = cuerpo(dudosoLimite: 100)
        #expect(marcas(limite) == 1)
        #expect(limite.contains("≈ \(simbolo)100"))
        #expect(marcas(cuerpo(dudosoGastado: 40, dudosoLimite: 100)) == 2)
    }

    /// Por debajo del 5 % de su propia cifra no hay marca, como en la fila de Presupuestos.
    @Test func pocoPeso_noMarca() {
        #expect(marcas(cuerpo(dudosoGastado: 4, dudosoLimite: 4)) == 0)
        #expect(marcas(cuerpo(dudosoGastado: 4.5, dudosoLimite: 5)) == 2)
    }

    @Test(arguments: [50, 75, 90, 100])
    func losCuatroUmbralesLaLlevan(umbral: Int) {
        #expect(marcas(cuerpo(dudosoGastado: 90, dudosoLimite: 100, umbral: umbral)) == 2)
    }

    /// El servicio le pasa las dos magnitudes de su propio cálculo: sin ese cable, el texto saldría siempre sin marca.
    @Test func elServicioPasaLasMagnitudes() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: root.appending(path: "Yala/Services/BudgetAlertService.swift"), encoding: .utf8)
        #expect(fuente.contains("approximateMagnitude: checked.approximateMagnitude"))
        #expect(fuente.contains("limitApproximateMagnitude: limite.magnitudAproximada"))
        #expect(fuente.contains(
            "approximateMagnitude: approximateMagnitude, limitApproximateMagnitude: limitApproximateMagnitude)"))
    }
}
