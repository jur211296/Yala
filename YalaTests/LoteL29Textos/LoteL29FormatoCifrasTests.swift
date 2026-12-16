//
//  LoteL29FormatoCifrasTests.swift
//  YalaTests
//
//  Lote L29 · YAL-104: las cifras agrupan los miles desde 4 cifras en todos los idiomas, como los campos de monto.
//  Medido el 15-dic-2026: con idioma español de España y región Perú (`es_ES@rg=pezzzz`) y en español de España, CLDR no
//  agrupa hasta 5 cifras y la app escribía «1049.50» mientras el campo decía «1,049.50». es-PE, es-419, en-US y pt-BR ya
//  agrupaban: no cambian.
//

import Foundation
import Testing

@testable import Yala

struct LoteL29FormatoCifrasTests {

    private func cifras(_ id: String) -> [String] {
        let formatter = CurrencyFormattingHelper.makeFormatter(decimals: 2, locale: Locale(identifier: id))
        return [999.0, 1000, 12480.5].map { formatter.string(from: NSNumber(value: $0)) ?? "" }
    }

    @Test("es-PE: miles desde 4 cifras", arguments: ["es_PE", "es_ES@rg=pezzzz"])
    func espanolDePeru(_ id: String) {
        #expect(cifras(id) == ["999.00", "1,000.00", "12,480.50"])
    }

    @Test("es-419 sigue igual")
    func espanolDeLatinoamerica() {
        #expect(cifras("es_419") == ["999.00", "1,000.00", "12,480.50"])
    }

    @Test("en-US sigue igual")
    func inglesDeEstadosUnidos() {
        #expect(cifras("en_US") == ["999.00", "1,000.00", "12,480.50"])
    }

    @Test("pt-BR sigue igual")
    func portuguesDeBrasil() {
        #expect(cifras("pt_BR") == ["999,00", "1.000,00", "12.480,50"])
    }

    @Test("es-ES también agrupa desde 4 cifras")
    func espanolDeEspana() {
        #expect(cifras("es_ES") == ["999,00", "1.000,00", "12.480,50"])
    }

    @Test("Las cifras de la app salen del mismo formateador que se prueba arriba")
    func formateadoresDeLaApp() throws {
        // El simulador del CI va en inglés de EE. UU., que ya agrupa desde 4 cifras: con el idioma del teléfono no se puede
        // distinguir el arreglo. Lo que se fija es que la caché de la app no construye su propio formateador.
        let raiz = URL(fileURLWithPath: "\(#filePath)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appending(path: "Yala/Utils/CurrencyFormattingHelper.swift"), encoding: .utf8
        )
        #expect(codigo.components(separatedBy: "NumberFormatter()").count == 2)
        #expect(codigo.contains("dict[decimals] = makeFormatter(decimals: decimals)"))
    }
}
