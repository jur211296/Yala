//
//  PulidoLote231IconoCombustibleTests.swift
//  YalaTests
//
//  Lote de pulido 2.3.1 (7-dic-2026), punto 3: la línea «Combustible» del Flujo de caja sale con el surtidor.
//  Medido ese día en el simulador (semilla `realista`, iPhone 17 Pro): ya salía. El «ícono genérico» del hallazgo era
//  la burbuja de la barra de pestañas encogida, que en la captura de noviembre tapaba el ícono de esa fila. Esto fija
//  las dos piezas de las que depende: la semilla le da `fuelpump.fill` y la fila prefiere el ícono de la subcategoría
//  al de su categoría (Vehículo, un coche).
//

import Foundation
import Testing

struct PulidoLote231IconoCombustibleTests {

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let texto = try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        return texto.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    @Test func laSemilla_leDaElSurtidorACombustible() throws {
        let semilla = try fuente("Yala/Seed/CategorySeed.swift")
        #expect(semilla.contains(
            "SubcategorySeedDefinition( name: L10n.Subcategory.fuel, natureRawValue: \"esencial\", iconName: \"fuelpump.fill\")"))
    }

    @Test func laFilaDeLinea_prefiereElIconoDeLaSubcategoria() throws {
        let fila = try fuente("Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift")
        #expect(fila.contains("let iconName = line?.subcategory?.iconName ?? line?.category?.iconName"))
    }

    @Test func laHojaDeNoConsiderados_prefiereElIconoDeLaSubcategoria() throws {
        let calculo = try fuente("Yala/App/Logic/Calculators/CashFlowProjectionCalculator.swift")
        #expect(calculo.contains("iconName: (subcategory?.iconName ?? readableCategory?.iconName) ?? AppConstants.uncategorizedIconName"))
    }
}
