//
//  AsistenteOpcionContrasteTests.swift
//  YalaTests
//
//  Pulido 2.3 (30-nov-2026), punto 4: la frase de la opción elegida de un asistente («Se renueva cada mes» bajo
//  «Mensual» en «Nuevo presupuesto») pasa AA en tema claro. Medido en el iPhone SE: el relleno lavanda es (223, 224, 245)
//  y el gris secundario de antes daba 3,09:1.
//

import Foundation
import Testing
@testable import Yala

@Suite("Pulido 2.3 · contraste de la opción elegida")
@MainActor
struct AsistenteOpcionContrasteTests {

    private func luminancia(_ c: (Double, Double, Double)) -> Double {
        func canal(_ v: Double) -> Double {
            let x = v / 255
            return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * canal(c.0) + 0.7152 * canal(c.1) + 0.0722 * canal(c.2)
    }

    private func contraste(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let (x, y) = (luminancia(a), luminancia(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private let lavanda = (223.0, 224.0, 245.0)

    @Test func laFraseElegida_pasaAA() {
        let alfa = MascotaPreguntaOpcion.opacidadDetalleElegidaClaro
        // Negro (texto principal en claro) al `alfa` sobre el lavanda.
        let texto = (lavanda.0 * (1 - alfa), lavanda.1 * (1 - alfa), lavanda.2 * (1 - alfa))
        #expect(contraste(texto, lavanda) >= 4.5)
    }

    @Test func elGrisDeAntes_noPasaba() {
        // Control: el secundario medido en la captura de antes.
        #expect(contraste((125, 126, 138), lavanda) < 4.5)
    }

    @Test func soloCambiaLaElegidaEnClaro() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Views/Shared/MascotaPregunta/MascotaPreguntaOpcion.swift"), encoding: .utf8)
        #expect(fuente.contains("guard marcada, colorScheme == .light else { return estilo.secundario }"))
        #expect(fuente.contains(".foregroundStyle(colorDetalle(estilo))"))
    }
}
