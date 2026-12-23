//
//  AbanicoMasDisenoTests.swift
//  YalaTests
//
//  Card YAL-710 (diseño aprobado por Jürgen, 22-dic-2026): al mantener pulsado el «+», el nombre de cada opción sale de
//  detrás de su círculo, a la izquierda y del color del botón. Estas pruebas miden el sitio de cada etiqueta en los 16
//  idiomas, a tamaño normal y a la letra más grande que admite, en el iPhone más chico, girado y en iPad: ninguna sale de la
//  pantalla, se corta ni pisa a otra, a un círculo ajeno o a la X. Y que la letra se lea sobre su color en todos los temas.
//  Mutantes: repartir los círculos a pasos iguales (el nombre de Yala IA pisa el de Imagen) y usar el color del círculo de
//  etiqueta (el blanco sobre el turquesa no se lee).
//

import SwiftUI
import Testing
import UIKit

@testable import Yala

@Suite("El abanico del «+» · la etiqueta sale del botón")
@MainActor
struct AbanicoMasDisenoTests {

    static let contenedores = [
        CGSize(width: 375, height: 548), CGSize(width: 402, height: 708), CGSize(width: 667, height: 290),
        CGSize(width: 1032, height: 1290)
    ]
    static let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                          "pt-PT", "pt", "zh-Hans"]
    /// La letra de fábrica y la más grande que admite el nombre (`AX1`).
    static let letras: [UIContentSizeCategory] = [.large, .extraExtraLarge, .accessibilityMedium]

    private static func nombres(_ idioma: String) throws -> [String] {
        let ruta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
        let bundle = try #require(Bundle(path: ruta))
        return ["panel.fabManual", "panel.fabVoice", "panel.fabImage", "chat.assistantName"].map {
            bundle.localizedString(forKey: $0, value: nil, table: nil)
        }
    }

    private static func base(_ letra: UIContentSizeCategory) -> CGFloat {
        UIFont.preferredFont(forTextStyle: .subheadline,
                             compatibleWith: UITraitCollection(preferredContentSizeCategory: letra)).pointSize
    }

    private static func ancho(_ texto: String, _ letra: CGFloat) -> CGFloat {
        ceil((texto as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: letra, weight: .semibold)]).width)
    }

    /// Una etiqueta, con el centro del «+» en el origen (como la coloca `BotonMas.opcionDelAbanico`).
    private static func marco(_ nombre: String, letra: CGFloat, en lugar: CGSize) -> CGRect {
        let ancho = ancho(nombre, letra) + BotonMasAbanico.rellenoIzquierdo + BotonMasAbanico.rellenoDerecho
        let alto = BotonMasAbanico.altoEtiqueta(letra: letra)
        return CGRect(x: lugar.width - ancho,
                      y: lugar.height - BotonMasAbanico.subidaEtiqueta(lugar, letra: letra) - alto / 2,
                      width: ancho, height: alto)
    }

    /// Del borde de un círculo al de una cápsula; negativa si la pisa.
    private static func aire(_ centro: CGSize, lado: CGFloat, _ capsula: CGRect) -> CGFloat {
        let r = capsula.height / 2
        let x = min(max(centro.width, capsula.minX + r), capsula.maxX - r)
        return hypot(centro.width - x, centro.height - capsula.midY) - r - lado / 2
    }

    @Test(arguments: idiomas)
    func losNombres_cabenYNoSePisan(_ idioma: String) throws {
        let todos = try Self.nombres(idioma)
        // Con Yala IA apagada en Ajustes quedan tres opciones.
        for nombres in [todos, Array(todos.prefix(3))] {
            for contenedor in Self.contenedores {
                for categoria in Self.letras {
                    let caso = "\(idioma), \(nombres.count) opciones, \(contenedor), \(categoria.rawValue)"
                    let radio = BotonMasAbanico.radio(para: contenedor)
                    let letra = BotonMasAbanico.letra(nombres, base: Self.base(categoria), radio: radio, contenedor: contenedor)
                    let centros = nombres.indices.map { BotonMasAbanico.posicion($0, de: nombres.count, radio: radio) }
                    let marcos = nombres.indices.map { Self.marco(nombres[$0], letra: letra, en: centros[$0]) }
                    let centroDelMas = BotonMasAbanico.centroDelMas
                    let pantalla = CGRect(x: centroDelMas.width - contenedor.width,
                                          y: centroDelMas.height - contenedor.height,
                                          width: contenedor.width, height: contenedor.height)
                    for (i, marco) in marcos.enumerated() {
                        #expect(pantalla.contains(marco), "«\(nombres[i])» sale de la pantalla (\(caso)).")
                        #expect(Self.aire(.zero, lado: BotonMas.ladoGesto, marco) > 0, "«\(nombres[i])» pisa la X (\(caso)).")
                        for (j, centro) in centros.enumerated() where j != i {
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

    /// A tamaño normal nadie se encoge más de un 10 %; con letra grande, nunca llega al tope de la mitad.
    @Test(arguments: idiomas)
    func laLetra_seLee(_ idioma: String) throws {
        let nombres = try Self.nombres(idioma)
        for contenedor in Self.contenedores {
            let radio = BotonMasAbanico.radio(para: contenedor)
            for categoria in Self.letras {
                let base = Self.base(categoria)
                let letra = BotonMasAbanico.letra(nombres, base: base, radio: radio, contenedor: contenedor)
                #expect(letra > base * 0.5, "Un nombre se corta (\(idioma), \(contenedor), \(categoria.rawValue)).")
                if categoria == .large {
                    #expect(letra >= base * 0.9, "La letra se encoge de más a tamaño normal (\(idioma), \(contenedor)).")
                }
            }
        }
    }

    // MARK: - El color

    private static func luminancia(_ color: Color, _ esquema: ColorScheme) -> Double {
        var entorno = EnvironmentValues()
        entorno.colorScheme = esquema
        let c = color.resolve(in: entorno)
        return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
    }

    private static func contraste(_ a: Color, _ b: Color, _ esquema: ColorScheme) -> Double {
        let (x, y) = (luminancia(a, esquema), luminancia(b, esquema))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    static let rellenos: [Color] = [.electricIndigo, .hotPink, .teal, .proGoldOnCard]

    @Test func elNombre_seLeeSobreSuColor_enTodosLosTemas() {
        let temas: [YalaTheme] = [.light, .dark, .indigo, .rosa, .teal, .minimalist]
        for (i, tema) in temas.enumerated() {
            let esquema = tema.baseColorScheme
            for relleno in Self.rellenos {
                let opcion = BotonMasOpcion(id: "x", icono: "plus", texto: "x", relleno: relleno)
                let c = opcion.coloresDelNombre(conGota: true, theme: tema)
                #expect(Self.contraste(c.fondo, c.texto, esquema) >= 4.5, "Tema \(i), relleno \(relleno).")
            }
            let ia = BotonMasOpcion(id: "ia", icono: "sparkles", texto: "x", relleno: .proGoldOnCard, esYalaIA: true)
            let c = ia.coloresDelNombre(conGota: true, theme: tema)
            #expect(Self.contraste(c.fondo, c.texto, esquema) >= 4.5, "Tema \(i), Yala IA con la Gota.")
        }
    }

    /// Cada etiqueta es de su botón, no una cápsula igual para todas (lo que Jürgen rechazó).
    @Test func cadaEtiqueta_tieneSuColor() {
        let fondos = Self.rellenos.map {
            BotonMasOpcion(id: "x", icono: "plus", texto: "x", relleno: $0).coloresDelNombre(conGota: true, theme: .light).fondo
        }
        #expect(Set(fondos).count == Self.rellenos.count)
    }
}
