//
//  OfertaFinalEnPantallaBajaTests.swift
//  YalaTests
//
//  Robustez de avisos y correo (29-nov-2026), punto 5: en pantalla baja (iPhone SE) y con texto normal, la oferta de la
//  tarjeta final va delante de lo que quedó para después. En los demás iPhone, y con texto grande, todo queda como estaba.
//

import CoreGraphics
import Testing

@testable import Yala

@Suite("Robustez · la oferta final sube en pantalla baja")
struct OfertaFinalEnPantallaBajaTests {

    private func primero(oferta: Bool = true, pendientes: Bool = true, alto: CGFloat, accesible: Bool = false) -> Bool {
        OfertaFinalEnPantallaBaja.ofertaPrimero(
            conOferta: oferta, conPendientes: pendientes, altoDelPanel: alto, textoDeAccesibilidad: accesible)
    }

    @Test func enElSE_yElDuoCerrado_subeLaOferta() {
        #expect(primero(alto: 667))
        #expect(primero(alto: 678))
    }

    @Test func enLosDemasIPhone_quedaComoEstaba() {
        #expect(!primero(alto: 844))
        #expect(!primero(alto: 874))
        #expect(!primero(alto: 956))
    }

    @Test func conTextoDeAccesibilidad_seDesplaza_yNoSeReordena() {
        #expect(!primero(alto: 667, accesible: true))
    }

    @Test func sinOferta_sinPendientes_oSinMedir_noCambiaNada() {
        #expect(!primero(oferta: false, alto: 667))
        #expect(!primero(pendientes: false, alto: 667))
        #expect(!primero(alto: 0))
    }
}
