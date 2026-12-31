//
//  Paridad3SaludFinancieraTests.swift
//  YalaTests
//
//  La nota de salud dice lo mismo en el iPhone y en Yala web (YAL-893): el límite que propone, cuándo vuelve la tarjeta de tipo
//  de cambio tras la «X» y los colores del anillo. Los casos son los de `webapp/test/paridad3-salud-financiera/casos.json`, que
//  también corre la web: si un lado cambia de regla, cae el otro.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("Salud financiera · los mismos casos que Yala web")
struct Paridad3SaludFinancieraTests {

    private struct Casos: Decodable {
        struct Propuesta: Decodable { let veces: Int, periodos: Int, promedio: Double, limite: Double }
        struct Limite: Decodable { let que: String, historial: [Double], limite: Double, propuesta: Propuesta? }
        struct Cambio: Decodable { let que: String, cerrada: Decimal, ahora: Decimal, oculta: Bool }
        let limite: [Limite]
        let redondeo: [[Double]]
        let cambio: [Cambio]
        let anillo: [[Double]]
    }

    private static func fuente(_ ruta: String) throws -> Data {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: raiz.appendingPathComponent(ruta))
    }

    private static func casos() throws -> Casos {
        try JSONDecoder().decode(Casos.self, from: fuente("webapp/test/paridad3-salud-financiera/casos.json"))
    }

    private typealias Logica = SaludFinancieraDetalleLogica

    @Test("«Ajusta el límite a lo real» propone lo mismo (PANEL-28)")
    func limite() throws {
        for caso in try Self.casos().limite {
            let propuesta = Logica.propuestaDeLimite(historial: caso.historial, limite: caso.limite)
            #expect(propuesta?.vecesPasado == caso.propuesta?.veces, "\(caso.que)")
            #expect(propuesta?.periodos == caso.propuesta?.periodos, "\(caso.que)")
            #expect(propuesta?.limite == caso.propuesta?.limite, "\(caso.que)")
            if let promedio = propuesta?.promedio, let esperado = caso.propuesta?.promedio {
                #expect(abs(promedio - esperado) < 0.005, "\(caso.que)")
            }
        }
        for par in try Self.casos().redondeo {
            #expect(Logica.redondearHaciaArriba(par[0]) == par[1], "\(par[0])")
        }
    }

    @Test("La tarjeta de tipo de cambio cerrada vuelve con el mismo 2 % (PANEL-29)")
    func cambio() throws {
        for caso in try Self.casos().cambio {
            #expect(FXPnLDismissal.closing(resumen(caso.cerrada), after: nil).hides(resumen(caso.ahora)) == caso.oculta, "\(caso.que)")
        }
    }

    private func resumen(_ tasa: Decimal) -> FXPnLLogic.Summary {
        let fila = FXPnLLogic.CurrencyRow(
            code: "USD", nativeBalance: 1_000, averageEntryRate: 3, currentRate: tasa,
            valueToday: 1_000 * tasa, costBasis: 3_000, isApproximate: false)
        return FXPnLLogic.Summary(rows: [fila], totalPnL: fila.pnl, exposedBase: 3_000, preferredCurrencyCode: "PEN")
    }

    @Test("El anillo va de los mismos dos colores, con la misma mezcla (PANEL-49)", arguments: [ColorScheme.light, .dark])
    func anillo(esquema: ColorScheme) throws {
        let css = try #require(String(data: Self.fuente("webapp/src/client/styles.css"), encoding: .utf8))
        // El primer bloque del CSS es el claro; los demás, oscuros.
        let claro = esquema == .light
        let alta = try #require(colores(css, "--nota-alta").first.flatMap { claro ? $0 : colores(css, "--nota-alta").last })
        let baja = try #require(colores(css, "--nota-baja").first.flatMap { claro ? $0 : colores(css, "--nota-baja").last })
        var entorno = EnvironmentValues()
        entorno.colorScheme = esquema
        for par in try Self.casos().anillo {
            let app = FinancialScoreTint.color(for: Int(par[0])).resolve(in: entorno)
            let web = Color(hex: alta).mix(with: Color(hex: baja), by: par[1] / 100).resolve(in: entorno)
            for (a, b) in [(app.red, web.red), (app.green, web.green), (app.blue, web.blue)] {
                #expect(abs(a - b) < 0.02, "nota \(par[0]): app \(app) · web \(web)")
            }
        }
    }

    private func colores(_ css: String, _ nombre: String) -> [String] {
        css.components(separatedBy: "\(nombre): #").dropFirst().map { String($0.prefix(6)) }
    }
}
