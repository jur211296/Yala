//
//  MascotaBienvenidaTests.swift
//  YalaTests
//
//  Mascota Yala IA en la bienvenida, Primeros pasos y el primer registro (pieza 5, card YAL-451): cuándo es el primer
//  registro, qué paso enseña la línea de Primeros pasos y cuándo se calla, que cada paso del mazo tiene su línea, que los
//  textos están en los 16 idiomas y que las tres pantallas preguntan a la preferencia antes de pintar la mascota.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaBienvenidaTests {

    // MARK: - Primer registro (punto 7)

    @Test func primerRegistro_soloElPrimeroYSinOtrosEnElAlmacen() {
        #expect(TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 1, recordsInStore: 1, isTransfer: false))
        // Del segundo en adelante, la pantalla de siempre.
        #expect(!TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 2, recordsInStore: 2, isTransfer: false))
        // Reinstaló y trajo su historial: el primero de este dispositivo no es su primer registro.
        #expect(!TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 1, recordsInStore: 40, isTransfer: false))
        // El contador a cero (sin alta) tampoco cuenta.
        #expect(!TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 0, recordsInStore: 1, isTransfer: false))
    }

    @Test func primerRegistro_unaTransferenciaSonDosFilas() {
        #expect(TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 1, recordsInStore: 2, isTransfer: true))
        #expect(!TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 1, recordsInStore: 2, isTransfer: false))
        #expect(!TransactionSuccessFirstRecordLogic.isFirstRecord(savedOnThisDevice: 1, recordsInStore: 3, isTransfer: true))
    }

    // MARK: - Primeros pasos (punto 2)

    @Test func lineaDePrimerosPasos_sigueAlPasoEnCurso() {
        for paso in SetupStepID.deck {
            #expect(PrimerosPasosYalaIALinea.paso(muestraMascota: true, quedaMazo: true, pasoActual: paso) == paso)
        }
    }

    @Test func lineaDePrimerosPasos_seCalla() {
        // Con la mascota apagada, al terminar el mazo, sin paso o con una práctica que no es del mazo.
        #expect(PrimerosPasosYalaIALinea.paso(muestraMascota: false, quedaMazo: true, pasoActual: .firstAccount) == nil)
        #expect(PrimerosPasosYalaIALinea.paso(muestraMascota: true, quedaMazo: false, pasoActual: .firstAccount) == nil)
        #expect(PrimerosPasosYalaIALinea.paso(muestraMascota: true, quedaMazo: true, pasoActual: nil) == nil)
        #expect(PrimerosPasosYalaIALinea.paso(muestraMascota: true, quedaMazo: true, pasoActual: .tryVoiceInput) == nil)
    }

    @Test func cadaPasoDelMazo_tieneSuLineaPropia() throws {
        let claves = try SetupStepID.deck.map { try #require(MascotaBienvenidaText.claveDeLinea(paso: $0)) }
        #expect(Set(claves).count == SetupStepID.deck.count)
        #expect(MascotaBienvenidaText.claveDeLinea(paso: .tryImageInput) == nil)
        #expect(Set(claves).isSubset(of: Set(MascotaBienvenidaText.claves)))
    }

    // MARK: - Textos

    private var recursos: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
    }

    @Test func losTextos_estanEnLosDieciseisIdiomas() throws {
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaBienvenida.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaBienvenida.strings")
            for clave in MascotaBienvenidaText.claves {
                let valor = datos["mascotabienvenida.\(clave)"] ?? ""
                #expect(!valor.isEmpty, "\(idioma): falta \(clave)")
                // Sin cifras: con «Ocultar montos» no hay nada que esconder.
                #expect(valor.rangeOfCharacter(from: .decimalDigits) == nil, "\(idioma): \(clave) lleva cifras")
            }
            #expect((datos["mascotabienvenida.hola"] ?? "").contains("Yala IA"), "\(idioma): el nombre no se traduce")
        }
    }

    @Test func losTextosEnEspanol_sonLosDeLasMaquetas() throws {
        let tabla = recursos.appendingPathComponent("es-419.lproj/MascotaBienvenida.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        #expect(datos["mascotabienvenida.hola"] == "¡Hola! Soy Yala IA.")
        #expect(datos["mascotabienvenida.primerRegistro"] == "Tu primer registro quedó guardado")
        #expect(datos["mascotabienvenida.paso.cuenta"] == "Con tus cuentas sé de dónde sale cada gasto.")
    }

    // MARK: - Cableado: las tres pantallas preguntan antes de pintar

    private func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: recursos.deletingLastPathComponent().appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test func lasTresPantallas_preguntanALaPreferencia() throws {
        let bienvenida = try codigo("App/Views/Onboarding/WelcomeConversationView.swift")
        #expect(bienvenida.contains("muestraMascota(en: .bienvenida)"))
        #expect(bienvenida.contains("MascotaBienvenidaText.hola"))
        #expect(bienvenida.contains("L10n.Conversation.hello"), "apagada, el saludo de siempre")

        let mazo = try codigo("App/Views/Panel/SetupChecklistCard.swift")
        #expect(mazo.contains("muestraMascota: appPreferences.muestraMascota(en: .bienvenida)"))
        let panel = try codigo("App/Views/Panel/PanelView.swift")
        #expect(panel.contains("PrimerosPasosYalaIALinea(manager: SetupChecklistManager.shared)"))

        let exito = try codigo("App/Views/Transactions/TransactionSuccessView.swift")
        #expect(exito.contains("appPreferences.muestraMascota(en: .bienvenida) && midePrimerRegistro()"))
        #expect(exito.contains("esPrimerRegistro ? MascotaBienvenidaText.primerRegistro : savedTitle"))
    }
}
