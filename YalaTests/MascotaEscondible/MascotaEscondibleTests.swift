//
//  MascotaEscondibleTests.swift
//  YalaTests
//
//  La mascota del «+» que se esconde en el borde derecho (card YAL-771): el umbral del gesto, lo que se recuerda y los
//  textos de VoiceOver en los 16 idiomas.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("Mascota escondible")
struct MascotaEscondibleTests {

    private func cambia(_ escondida: Bool, _ x: CGFloat, _ y: CGFloat = 0, prevista: CGFloat? = nil) -> Bool {
        MascotaEscondibleLogic.cambia(escondida: escondida, traslacion: CGSize(width: x, height: y),
                                      prevista: CGSize(width: prevista ?? x, height: y))
    }

    @Test func seEsconde_soloAlEmpujarlaLoBastanteALaDerecha() {
        let umbral = MascotaEscondibleLogic.umbral
        #expect(cambia(false, umbral))
        #expect(!cambia(false, umbral - 1))
        #expect(!cambia(false, -200), "Hacia la izquierda no se esconde.")
        #expect(!cambia(false, umbral, 60), "Un arrastre vertical es de la página.")
    }

    @Test func vuelve_soloAlTraerlaALaIzquierda() {
        let umbral = MascotaEscondibleLogic.umbral
        #expect(cambia(true, -umbral))
        #expect(!cambia(true, -(umbral - 1)))
        #expect(!cambia(true, 200))
        #expect(!cambia(true, -umbral, -60))
    }

    @Test func unGestoRapidoYCorto_tambienVale() {
        let impulso = MascotaEscondibleLogic.umbralDelImpulso
        #expect(cambia(false, 15, prevista: impulso))
        #expect(cambia(true, -15, prevista: -impulso))
        #expect(!cambia(false, 5, prevista: impulso), "Casi no se movió: es un toque.")
        #expect(!cambia(false, 15, prevista: impulso - 1))
    }

    @Test func conElDedoPuesto_soloSeMueveHaciaDondePuedeIr() {
        let tope = MascotaEscondibleLogic.recorrido
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: false, traslacion: 20) == 20)
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: false, traslacion: -20) == 0)
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: false, traslacion: 500) == tope)
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: true, traslacion: -20) == -20)
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: true, traslacion: 20) == 0)
        #expect(MascotaEscondibleLogic.desplazamiento(escondida: true, traslacion: -500) == -tope)
    }

    @Test func laPestana_seTocaBienYAsomaPoco() {
        #expect(MascotaEscondibleLogic.toque.width >= 44 && MascotaEscondibleLogic.toque.height >= 44)
        // Lo que asoma no llega a donde empiezan los importes: margen de la página más el de la tarjeta.
        #expect(MascotaEscondibleLogic.pestana.width < DS.Spacing.lg * 2)
        #expect(MascotaEscondibleLogic.pestana.width < MascotaEscondibleLogic.ladoGota, "Se ve asomada, no entera.")
    }

    /// De fábrica a la vista; lo elegido se relee del disco y «Vaciar mis datos» la devuelve a su sitio.
    @Test func seRecuerda_yElVaciadoLaDevuelve() throws {
        let nombre = "MascotaEscondible-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: nombre))
        defer { defaults.removePersistentDomain(forName: nombre) }
        let clave = MascotaEscondibleLogic.clave

        #expect(!AppStorage(wrappedValue: false, clave, store: defaults).wrappedValue)
        AppStorage(wrappedValue: false, clave, store: defaults).wrappedValue = true
        let releido = try #require(testDefaults(suiteName: nombre))
        #expect(AppStorage(wrappedValue: false, clave, store: releido).wrappedValue)

        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(!AppStorage(wrappedValue: false, clave, store: defaults).wrappedValue)
    }

    @Test func losTextos_estanEnLos16Idiomas() throws {
        let recursos = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(at: recursos, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "lproj" }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = try #require(
                NSDictionary(contentsOf: idioma.appendingPathComponent("MascotaEscondible.strings")) as? [String: String],
                "Falta la tabla en \(idioma.lastPathComponent).")
            let esconder = tabla["mascotaEscondible.esconder"] ?? ""
            let mostrar = tabla["mascotaEscondible.mostrar"] ?? ""
            #expect(!esconder.isEmpty && !mostrar.isEmpty && esconder != mostrar, "\(idioma.lastPathComponent)")
            let nuevos = ["subir", "bajar", "cerrar", "burbujaPrimera", "burbujaSegunda"]
                .compactMap { tabla["mascotaEscondible.\($0)"] }.filter { !$0.isEmpty }
            #expect(Set(nuevos).count == 5, "\(idioma.lastPathComponent)")
        }
        #expect(!MascotaEscondibleText.esconder.hasPrefix("mascotaEscondible"))
    }
}
