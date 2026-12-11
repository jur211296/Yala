//
//  MontoEditableLocalTests.swift
//  YalaTests / ArregloX100AlEditar
//
//  Barrido QA 2.4 parte B (11-dic-2026): al editar una venta en cuotas el precio, y al editar una compra en cuotas con
//  intereses la TEA, se guardaban ×100 en las regiones de punto de miles. Los editores rellenaban el campo con
//  «1000.00» (en_US_POSIX) y lo leían con la región del teléfono, que tomaba el punto por miles.
//
//  Ida y vuelta: guardar → abrir para editar (texto del campo) → guardar sin tocar (lectura del campo) = mismo valor.
//

import Foundation
import Testing

@testable import Yala

@Suite("Arreglo ×100 al editar · ida y vuelta por región")
struct MontoEditableLocalTests {

    static let regiones = ["es_PE", "en_US", "es_ES", "pt_BR", "de_DE", "es_AR", "es_CO", "fr_FR", "de_CH", "it_IT"]

    @Test("El precio de una venta en cuotas no cambia al editar y guardar sin tocar", arguments: regiones)
    func precioDeVenta(region: String) {
        let locale = Locale(identifier: region)
        for precio in [1_000.0, 900, 1_234_567.89, 0.5, 99.99, 12_000] {
            let campo = MontoEditableLocal.texto(precio, locale: locale)
            let releido = abs(MontoEditableLocal.valor(campo, locale: locale))
            #expect(abs(releido - precio) < 0.005, "\(region): \(precio) → «\(campo)» → \(releido)")
        }
    }

    @Test("La TEA de una compra en cuotas no cambia al editar y guardar sin tocar", arguments: regiones)
    func teaDeCompra(region: String) {
        let locale = Locale(identifier: region)
        for tea in [0.65, 0.4599, 0.12, 1.0, 0.0825] {
            // El editor guarda la TEA como fracción y la enseña en porcentaje.
            let campo = MontoEditableLocal.texto(tea * 100, locale: locale)
            let releida = MontoEditableLocal.valor(campo, locale: locale) / 100
            #expect(abs(releida - tea) < 0.00005, "\(region): \(tea) → «\(campo)» → \(releida)")
        }
    }

    @Test("En la región de Perú el campo sale como siempre: «1000.00»")
    func peruSigueIgual() {
        #expect(MontoEditableLocal.texto(1_000, locale: Locale(identifier: "es_PE")) == "1000.00")
        #expect(MontoEditableLocal.texto(65, locale: Locale(identifier: "en_US")) == "65.00")
    }

    @Test("En las regiones de coma decimal el campo usa coma y no lleva miles")
    func comaDecimal() {
        #expect(MontoEditableLocal.texto(1_000, locale: Locale(identifier: "pt_BR")) == "1000,00")
        #expect(MontoEditableLocal.texto(1_234_567.89, locale: Locale(identifier: "es_ES")) == "1234567,89")
        #expect(MontoEditableLocal.texto(65, locale: Locale(identifier: "de_DE")) == "65,00")
    }

    @Test("Así fallaba: el texto POSIX leído en pt-BR multiplica por 100")
    func asiFallaba() {
        let posix = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), 1_000.0)
        #expect(AmountInputHelper.parseDecimal(posix, locale: Locale(identifier: "pt_BR")) == 100_000)
    }
}

@Suite("Arreglo ×100 al editar · cableado de los editores de cuotas")
struct MontoEditableLocalCableadoTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static let editores = [
        "Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift",
        "Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift",
        "Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift",
    ]

    @Test("Ningún editor de cuotas rellena sus campos con formato POSIX", arguments: editores)
    func sinPosix(ruta: String) throws {
        let codigo = try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
        #expect(!codigo.contains("en_US_POSIX"), "\(ruta) vuelve a rellenar con en_US_POSIX")
        #expect(!codigo.contains("String(format: \"%.2f\""), "\(ruta) vuelve a rellenar con String(format:)")
        #expect(codigo.contains("MontoEditableLocal.texto("), "\(ruta) no pasa por MontoEditableLocal")
    }
}
