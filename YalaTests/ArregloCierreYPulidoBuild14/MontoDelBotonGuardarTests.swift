//
//  MontoDelBotonGuardarTests.swift
//  YalaTests
//
//  Pulido de la build 14: en Nuevo registro el botón decía «Guardar S/ 1049.50» y el campo «1,049.50». El botón usaba
//  el formateador del idioma, que en español no agrupa 4 cifras (CLDR); el campo agrupa cada 3 siempre. La prueba
//  compara con lo que deja el propio campo (`AmountInputHelper.filterAmountInput`) para 4, 5 y 7 cifras, y fija el caso
//  del iPhone de Jürgen (`es_ES@rg=pezzzz`): con la regla vieja daba «1049.50».
//

import Foundation
import Testing

@testable import Yala

@Suite("Pulido 1 · el botón Guardar enseña el monto igual que el campo")
struct MontoDelBotonGuardarTests {

    @Test("4, 5 y 7 cifras: igual que lo que deja el campo al escribirlas", arguments: [
        (1049.5, "1049.50"), (10495.0, "10495.00"), (1049500.0, "1049500.00"),
    ])
    func igualQueElCampo(valor: Double, tecleado: String) {
        let decimal = Locale.current.decimalSeparator ?? "."
        let campo = AmountInputHelper.filterAmountInput(tecleado.replacingOccurrences(of: ".", with: decimal))
        #expect(MontoDelBotonGuardar.numero(valor) == campo)
    }

    /// La configuración del iPhone de Jürgen, medida en el evento de Sentry: idioma español (España), región Perú. El
    /// idioma pone la regla de agrupar desde 5 cifras y la región el punto decimal: «1049.50» pero «10,495.00».
    @Test("con español de idioma y Perú de región, 4 cifras llevan separador de miles, como el campo")
    func espanolConRegionPeru() {
        let peru = Locale(identifier: "es_ES@rg=pezzzz")
        #expect(MontoDelBotonGuardar.numero(1049.5, locale: peru) == "1,049.50")
        #expect(MontoDelBotonGuardar.numero(10495, locale: peru) == "10,495.00")
        #expect(MontoDelBotonGuardar.numero(1049500, locale: peru) == "1,049,500.00")
        // Control: el formateador del idioma (el de antes) no agrupa las 4 cifras. Si un día lo hace, este caso deja
        // de discriminar y hay que buscar otro.
        let antes = NumberFormatter()
        antes.locale = peru
        antes.numberStyle = .decimal
        antes.minimumFractionDigits = 2
        antes.maximumFractionDigits = 2
        #expect(antes.string(from: NSNumber(value: 1049.5)) == "1049.50")
    }

    @Test("con los separadores de un idioma que usa coma decimal")
    func comaDecimal() {
        let aleman = Locale(identifier: "de_DE")
        #expect(MontoDelBotonGuardar.numero(1049.5, locale: aleman) == "1.049,50")
    }

    @Test("el importe lleva el identificador de la moneda delante, como antes")
    func importeConMoneda() {
        let peru = Locale(identifier: "es_ES@rg=pezzzz")
        #expect(MontoDelBotonGuardar.importe(1049.5, identificador: "S/", locale: peru) == "S/ 1,049.50")
        #expect(MontoDelBotonGuardar.importe(45.5, identificador: "PEN", locale: peru) == "PEN 45.50")
        #expect(MontoDelBotonGuardar.numero(0.5, locale: peru) == "0.50")
    }

    @Test("el botón de Nuevo registro usa esta regla")
    func cableado() throws {
        let vista = try FuenteDelLote.codigo("Yala/App/Views/Transactions/NewTransactionView.swift")
        let titulo = try FuenteDelLote.cuerpo(de: "private var registerButtonTitle: String {", en: vista)
        #expect(titulo.contains("MontoDelBotonGuardar.importe("))
        #expect(!titulo.contains("formattedAmount("))
    }
}
