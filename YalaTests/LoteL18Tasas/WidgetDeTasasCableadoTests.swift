//
//  WidgetDeTasasCableadoTests.swift
//  YalaTests
//
//  Lote L18, card 4 — ticket `fx-widget-drops-missing-currency`. El cableado del arrastre.
//
//  `WidgetDeTasasArrastraLaDivisaTests` prueba el cálculo. Este fija las dos pasarelas que lo llevan a la pantalla, que
//  ningún test de comportamiento alcanza: el Panel le pasa al cálculo las filas anteriores y le entrega al widget lo
//  arrastrado, y la leyenda pinta «≈» para esas divisas. Borrar cualquiera de las dos apagaría la marca sin un rojo.
//
//  Mutantes verificados: pasar `previous: { [] }` en el Panel, no reenviar `carriedCurrencies` o pintar siempre «=»
//  en la leyenda tumba un caso cada uno.
//

import Foundation
import Testing

@Suite("L18 · el widget de tasas recibe y pinta lo arrastrado")
struct WidgetDeTasasCableadoTests {

    private static func code(_ relativa: String) throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(relativa)
        let texto = try String(contentsOf: url, encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .map { linea -> String in
                guard let comentario = linea.range(of: "//") else { return String(linea) }
                return String(linea[..<comentario.lowerBound])
            }
            .joined(separator: "\n")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
    }

    @Test func elPanelLeLasFilasAnterioresYEntregaLoArrastrado() throws {
        let panel = try Self.code("Yala/App/ViewModels/PanelViewModel.swift")
        #expect(panel.contains(
            "latest:ExchangeRateWidgetHelper.dayCopies(of:latestRate,context:context),"
                + "previous:{ExchangeRateWidgetHelper.rows(before:latestRate.dateKey,context:context)}"),
            "el widget lee todas las copias del día más reciente (como el converter) y las filas anteriores")
        #expect(panel.contains("currentRates:current.rates,"))
        #expect(panel.contains("carriedCurrencies:current.carried,"),
            "el widget tiene que recibir qué divisas salen de una fila anterior")
    }

    @Test func laLeyendaMarcaConAproximadoLoArrastrado() throws {
        let widget = try Self.code("Yala/App/Views/Panel/ExchangeRateWidget.swift")
        #expect(widget.contains(#"letsign=data.carriedCurrencies.contains(currency.rawValue)?"≈":"=""#))
        #expect(widget.contains(#"Text("1\(currency.rawValue)\(sign)\(formatRate(rate))\(preferredCurrency)")"#))
    }
}
