//
//  VozHuerfanaTests.swift
//  YalaTests
//
//  YAL-684: la tarjeta «Escuchando…» de un dictado que murió con su proceso se cierra al arrancar Yala, y solo al
//  arrancar: en una vuelta de segundo plano el dictado en pausa sigue vivo.
//

import Foundation
import Testing
@testable import Yala

@Suite("Tarjeta de voz huérfana")
struct VozHuerfanaTests {

    @Test("La de un proceso anterior se cierra")
    func otroProceso() {
        #expect(LiveActivities24Gestor.esVozHuerfana(enMarcha: true, id: "vieja", idPropio: nil))
        #expect(LiveActivities24Gestor.esVozHuerfana(enMarcha: true, id: "vieja", idPropio: "nueva"))
    }

    @Test("La del dictado de este arranque se queda")
    func dictadoPropio() {
        #expect(!LiveActivities24Gestor.esVozHuerfana(enMarcha: true, id: "nueva", idPropio: "nueva"))
    }

    @Test("La que ya terminó la retira iOS a su hora")
    func terminada() {
        #expect(!LiveActivities24Gestor.esVozHuerfana(enMarcha: false, id: "vieja", idPropio: nil))
    }

    /// El cableado: `barrer` corre también al volver de segundo plano, y ahí no toca la voz.
    @Test("Solo la primera activación del proceso la pide")
    func soloEnElArranque() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func leer(_ ruta: String) throws -> String {
            try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        }
        #expect(try leer("Yala/App/AppBootstrapper.swift")
            .contains("LiveActivities24Gestor.barrer(alArrancar: !isWarmStart)"))
        #expect(try leer("Yala/App/Logic/LiveActivities24/LiveActivities24Gestor.swift")
            .contains("if alArrancar { await cerrarVozHuerfana() }"))
    }
}
