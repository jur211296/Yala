//
//  AbanicoNombresTests.swift
//  YalaTests
//
//  Card YAL-694 (pedido de Jürgen, 22-dic-2026): al mantener pulsado el «+», las cuatro opciones enseñan su nombre desde
//  que se abre el abanico. Estas pruebas miden el sitio de cada nombre: en cada idioma, a tamaño normal y a la letra más
//  grande que admite, en el iPhone más chico, girado y en iPad, ninguno sale de la pantalla, ni pisa a otro nombre, a un
//  círculo o a la X.
//  Mutante: poner a la izquierda el nombre de la opción de arriba las pone en rojo (pisa el círculo de Imagen).
//

import Testing
import UIKit

@testable import Yala

@Suite("El abanico del «+» · los nombres a la vista")
struct AbanicoNombresTests {

    static let contenedores = [
        CGSize(width: 375, height: 548), CGSize(width: 402, height: 708), CGSize(width: 667, height: 290),
        CGSize(width: 1032, height: 1290)
    ]
    static let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                          "pt-PT", "pt", "zh-Hans"]
    /// La letra de fábrica y la más grande que admite el nombre (`AX1`).
    static let letras: [UIContentSizeCategory] = [.large, .accessibilityMedium]

    private static func nombres(_ idioma: String) throws -> [String] {
        let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
        let bundle = try #require(Bundle(path: ruta))
        return ["panel.fabManual", "panel.fabVoice", "panel.fabImage", "chat.assistantName"].map {
            bundle.localizedString(forKey: $0, value: nil, table: nil)
        }
    }

    private static func medida(_ texto: String, _ letra: UIContentSizeCategory) -> CGSize {
        let puntos = UIFont.preferredFont(
            forTextStyle: .subheadline, compatibleWith: UITraitCollection(preferredContentSizeCategory: letra)).pointSize
        let fuente = UIFont.systemFont(ofSize: puntos, weight: .semibold)
        let texto = (texto as NSString).size(withAttributes: [.font: fuente])
        return CGSize(width: ceil(texto.width) + 2 * DS.Spacing.sm, height: ceil(texto.height) + 2 * DS.Spacing.xs)
    }

    /// El marco de un nombre, con el centro del «+» en el origen (como lo coloca `BotonMas.nombreDelAbanico`).
    private static func marco(_ medida: CGSize, en lugar: CGSize, radio: CGFloat, contenedor: CGSize) -> CGRect {
        let desde = BotonMasAbanico.ladoOpcion / 2 + BotonMasAbanico.aireEtiqueta
        if BotonMasAbanico.etiquetaArriba(lugar, radio: radio) {
            let corrimiento = BotonMasAbanico.corrimientoDeArriba(ancho: medida.width,
                                                                  derecha: BotonMasAbanico.sitioALaDerecha)
            return CGRect(x: lugar.width + corrimiento - medida.width / 2,
                          y: lugar.height - desde - medida.height, width: medida.width, height: medida.height)
        }
        let ancho = min(medida.width, BotonMasAbanico.anchoEtiqueta(lugar, contenedor: contenedor))
        let centroY = lugar.height + BotonMasAbanico.subidaEtiqueta(lugar, radio: radio)
        return CGRect(x: lugar.width - desde - ancho, y: centroY - medida.height / 2, width: ancho, height: medida.height)
    }

    /// Distancia del borde de un círculo a un marco; negativa si lo pisa.
    private static func aire(_ centro: CGSize, lado: CGFloat, _ marco: CGRect) -> CGFloat {
        let dx = max(marco.minX - centro.width, 0, centro.width - marco.maxX)
        let dy = max(marco.minY - centro.height, 0, centro.height - marco.maxY)
        return hypot(dx, dy) - lado / 2
    }

    @Test(arguments: idiomas)
    func losNombres_cabenYNoSePisan(_ idioma: String) throws {
        let todos = try Self.nombres(idioma)
        // Con Yala IA apagada en Ajustes quedan tres opciones.
        for nombres in [todos, Array(todos.prefix(3))] {
            for contenedor in Self.contenedores {
                for letra in Self.letras {
                    let caso = "\(idioma), \(nombres.count) opciones, \(contenedor), \(letra.rawValue)"
                    let radio = BotonMasAbanico.radio(para: contenedor)
                    let centros = nombres.indices.map { BotonMasAbanico.posicion($0, de: nombres.count, radio: radio) }
                    let marcos = nombres.indices.map {
                        Self.marco(Self.medida(nombres[$0], letra), en: centros[$0], radio: radio, contenedor: contenedor)
                    }
                    let centroDelMas = BotonMasAbanico.centroDelMas
                    let pantalla = CGRect(x: centroDelMas.width - contenedor.width,
                                          y: centroDelMas.height - contenedor.height,
                                          width: contenedor.width, height: contenedor.height)
                    for (i, marco) in marcos.enumerated() {
                        #expect(pantalla.contains(marco), "«\(nombres[i])» sale de la pantalla (\(caso)).")
                        #expect(Self.aire(.zero, lado: BotonMas.ladoGesto, marco) > 0, "«\(nombres[i])» pisa la X (\(caso)).")
                        for (j, centro) in centros.enumerated() {
                            #expect(Self.aire(centro, lado: BotonMasAbanico.ladoOpcion, marco) >= 1,
                                    "«\(nombres[i])» pisa el círculo de «\(nombres[j])» (\(caso)).")
                        }
                        for j in marcos.indices where j > i {
                            #expect(!marco.intersects(marcos[j]), "«\(nombres[i])» pisa a «\(nombres[j])» (\(caso)).")
                        }
                    }
                }
            }
        }
    }

    /// La letra se encoge para caber, y nunca por debajo de la mitad (`minimumScaleFactor`), donde se cortaría.
    @Test(arguments: idiomas)
    func ningunNombre_seCorta(_ idioma: String) throws {
        let nombres = try Self.nombres(idioma)
        for contenedor in Self.contenedores {
            let radio = BotonMasAbanico.radio(para: contenedor)
            for (indice, nombre) in nombres.enumerated() {
                let lugar = BotonMasAbanico.posicion(indice, de: nombres.count, radio: radio)
                guard !BotonMasAbanico.etiquetaArriba(lugar, radio: radio) else { continue }
                let sitio = BotonMasAbanico.anchoEtiqueta(lugar, contenedor: contenedor) - 2 * DS.Spacing.sm
                for letra in Self.letras {
                    let texto = Self.medida(nombre, letra).width - 2 * DS.Spacing.sm
                    #expect(texto * 0.5 < sitio, "«\(nombre)» se corta (\(idioma), \(contenedor)).")
                    if letra == .large {
                        #expect(texto * 0.9 <= sitio, "«\(nombre)» se encoge de más a tamaño normal (\(idioma)).")
                    }
                }
            }
        }
    }

    /// Solo la opción de arriba del todo lleva el nombre encima, con tres o con cuatro opciones.
    @Test(arguments: [3, 4])
    func soloLaDeArriba_llevaElNombreEncima(_ cantidad: Int) {
        let radio = BotonMasAbanico.radioMaximo
        let arriba = (0..<cantidad).map {
            BotonMasAbanico.etiquetaArriba(BotonMasAbanico.posicion($0, de: cantidad, radio: radio), radio: radio)
        }
        #expect(arriba == Array(repeating: false, count: cantidad - 1) + [true])
    }
}
