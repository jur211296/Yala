//
//  MenuRapidoMasGrandeTests.swift
//  YalaTests
//
//  Refinamientos 2.4 · 1 (pedido de Jürgen del 7-dic-2026): los círculos del abanico del «+» eran pequeños (48 pt) y
//  quedaban pegados (~6 pt entre uno y otro, a 104 pt del «+»), así que el dedo tapaba la opción que quería elegir.
//  Estas pruebas fijan el tamaño mínimo, la separación mínima y que el arco quepa en la pantalla más chica y girada.
//  Mutante: volver a 48 pt o a 104 pt de radio pone en rojo `elCirculo_*` y `losCirculos_*`.
//

import CoreGraphics
import Testing

@testable import Yala

@Suite("Refinamientos 2.4 · el abanico del «+» más grande y separado")
struct MenuRapidoMasGrandeTests {

    /// Contenedores del «+» (la página encima de la barra de pestañas), a la baja: en vertical, girado y en iPad.
    static let iPhoneSE = CGSize(width: 375, height: 548)
    static let iPhone17Pro = CGSize(width: 402, height: 708)
    static let iPhoneSEGirado = CGSize(width: 667, height: 290)
    static let contenedorBajo = CGSize(width: 667, height: 270)
    static let iPad13 = CGSize(width: 1032, height: 1290)

    static func distancia(_ a: CGSize, _ b: CGSize) -> CGFloat { hypot(a.width - b.width, a.height - b.height) }

    @Test func elCirculo_superaConHolguraElMinimoDeApple() {
        #expect(BotonMasAbanico.ladoOpcion >= 60, "Apple pide 44 pt; el abanico va bastante más arriba.")
    }

    @Test(arguments: [iPhoneSE, iPhone17Pro, iPhoneSEGirado, iPad13])
    func losCirculos_dejanAireEntreUnoYOtro(_ contenedor: CGSize) {
        let radio = BotonMasAbanico.radio(para: contenedor)
        for cantidad in [3, 4] {
            for indice in 1..<cantidad {
                let a = BotonMasAbanico.posicion(indice - 1, de: cantidad, radio: radio)
                let b = BotonMasAbanico.posicion(indice, de: cantidad, radio: radio)
                let hueco = Self.distancia(a, b) - BotonMasAbanico.ladoOpcion
                #expect(hueco >= 20, "Entre dos círculos quedan \(hueco) pt (con \(cantidad) opciones).")
            }
        }
    }

    /// El círculo más cercano queda lejos del «+»: el dedo, apoyado en el «+», no lo tapa.
    @Test func elArco_seAlejaDelDedo() {
        let radio = BotonMasAbanico.radio(para: Self.iPhone17Pro)
        #expect(radio - BotonMasAbanico.ladoOpcion / 2 >= 120)
    }

    /// Nada sale del contenedor: ni a la izquierda ni arriba, contando el círculo resaltado y su nombre encima.
    @Test(arguments: [iPhoneSE, iPhone17Pro, iPhoneSEGirado, contenedorBajo, iPad13])
    func elArco_cabeEnElContenedor(_ contenedor: CGSize) {
        let radio = BotonMasAbanico.radio(para: contenedor)
        let centro = BotonMasAbanico.centroDelMas
        let mitadResaltada = BotonMasAbanico.ladoOpcion * BotonMasAbanico.escalaResaltada / 2
        #expect(centro.width + radio + mitadResaltada <= contenedor.width)
        #expect(centro.height + radio + mitadResaltada + BotonMasAbanico.altoEtiqueta <= contenedor.height)
    }

    /// Sin medida todavía (primer cuadro), el radio grande; en un contenedor más bajo se encoge sin juntar los círculos.
    @Test func elRadio_seAdaptaSinJuntarLosCirculos() {
        #expect(BotonMasAbanico.radio(para: .zero) == BotonMasAbanico.radioMaximo)
        #expect(BotonMasAbanico.radio(para: Self.contenedorBajo) < BotonMasAbanico.radioMaximo)
        #expect(BotonMasAbanico.radio(para: CGSize(width: 200, height: 150)) == BotonMasAbanico.radioMinimo)
        let a = BotonMasAbanico.posicion(0, de: 4, radio: BotonMasAbanico.radioMinimo)
        let b = BotonMasAbanico.posicion(1, de: 4, radio: BotonMasAbanico.radioMinimo)
        #expect(Self.distancia(a, b) > BotonMasAbanico.ladoOpcion, "Ni con el radio mínimo se tocan.")
    }

    /// Soltar sobre cada círculo, con el radio nuevo, elige ese círculo; también en su borde más cercano al «+».
    @Test(arguments: [iPhoneSE, contenedorBajo, iPad13])
    func soltarSobreCadaCirculo_eligeEse(_ contenedor: CGSize) {
        let ids = ["fab_manual", "fab_voice", "fab_image", "fab_chat"]
        let radio = BotonMasAbanico.radio(para: contenedor)
        let posicion = { BotonMasAbanico.posicion($0, de: ids.count, radio: radio) }
        let acercar = 1 - BotonMasAbanico.ladoOpcion / 2 / radio
        for (indice, id) in ids.enumerated() {
            let centro = posicion(indice)
            #expect(BotonMasAbanico.cercana(a: centro, de: ids, posicion: posicion, radio: radio) == id)
            let borde = CGSize(width: centro.width * acercar, height: centro.height * acercar)
            #expect(BotonMasAbanico.cercana(a: borde, de: ids, posicion: posicion, radio: radio) == id)
        }
    }

    /// En la mitad derecha del arco, el nombre de la opción se alinea al borde derecho del círculo y no sale de pantalla.
    @Test func laEtiqueta_seAlineaSegunElLadoDelArco() {
        let radio = BotonMasAbanico.radioMaximo
        #expect(BotonMasAbanico.etiquetaAlDerecho(BotonMasAbanico.posicion(3, de: 4, radio: radio), radio: radio))
        #expect(!BotonMasAbanico.etiquetaAlDerecho(BotonMasAbanico.posicion(0, de: 4, radio: radio), radio: radio))
    }
}
