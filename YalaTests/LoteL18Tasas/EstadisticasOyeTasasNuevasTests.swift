//
//  EstadisticasOyeTasasNuevasTests.swift
//  YalaTests
//
//  Lote L18, card 2 — ticket `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas`.
//
//  El Panel ya recalculaba al llegar `.yalaExchangeRatesUpdated`; Estadísticas no lo oía y seguía con los importes y el
//  «≈» de antes hasta el siguiente guardado. `DetailContainerView` es una vista: su cableado solo se puede fijar por
//  source-scan, así que se fija la PIEZA entera (el observer, a qué llama) y que esté puesto en la cadena del body.
//
//  Mutantes verificados: quitar `.modifier(StatisticsExchangeRateObserver(…))` del body, o hacer que el observer llame
//  a otra cosa que `recalculateData()`, tumba un caso cada uno.
//

import Foundation
import Testing

@testable import Yala

@Suite("L18 · Estadísticas recalcula con tasas nuevas")
struct EstadisticasOyeTasasNuevasTests {

    private static func source() throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Yala/App/Views/Statistics/DetailContainerView.swift")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Código sin comentarios de línea: documentar el cableado no puede ponerlo en verde.
    private static func codeOnly(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                guard let range = line.range(of: "//") else { return String(line) }
                return String(line[..<range.lowerBound])
            }
            .joined(separator: "\n")
    }

    @Test func elObserverRecalculaAlLlegarElAviso() throws {
        let code = Self.codeOnly(try Self.source())
        let compact = code.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\n", with: "")
        #expect(
            compact.contains(
                ".onReceive(NotificationCenter.default.publisher(for:.yalaExchangeRatesUpdated)){_inrecalculateData()}"),
            "el observer de Estadísticas tiene que recalcular con el aviso de tasas")
    }

    @Test func elObserverEstaEnLaCadenaDelBody() throws {
        let code = Self.codeOnly(try Self.source())
        #expect(code.contains(".modifier(StatisticsExchangeRateObserver(recalculateData: recalculateData))"))
    }
}
