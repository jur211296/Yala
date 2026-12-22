//
//  Build7Lote2MascotaYalaIATests.swift
//  YalaTests
//
//  Build 7 · Lote 2 (card YAL-678): la Gota flota separada del «+» sin pisar su zona de toque y el final de cada página
//  le deja sitio; el botón de Yala IA de la hoja y del abanico va sin dorado con la Gota; el globo de la nota de salud
//  tiene tres niveles; y lo de Yala IA en Personalización va en una sola sección sin nombres repetidos.
//  La frase de Compartido, en `MascotaGruposFraseTests`.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct Build7Lote2MascotaYalaIATests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    // MARK: - La Gota y el «+»

    @Test func laGota_esMasGrande_yNoPisaElGestoDelMas() {
        #expect(GotaVivaSobreElMasLogic.lado > 48)
        // Su cuadro cuelga del borde de arriba del hueco del gesto: sube más que su propio lado, así que no se cruzan.
        #expect(GotaVivaSobreElMasLogic.subida > GotaVivaSobreElMasLogic.lado)
        // Y entre el suelo y el círculo se ve aire.
        #expect(GotaVivaSobreElMasLogic.aire(ladoGesto: BotonMas.ladoGesto, ladoCirculo: DS.Button.compactFabSize) == 8)
    }

    @Test func elFinalDeLaPagina_subePorEncimaDeLaGota() {
        let altoDeTodo = DS.Button.compactFabLift + DS.Button.compactFabSize
            + GotaVivaSobreElMasLogic.alto(ladoGesto: BotonMas.ladoGesto, ladoCirculo: DS.Button.compactFabSize)
        #expect(DS.Button.compactFabClearance(conGota: true) == altoDeTodo + DS.Spacing.sm)
    }

    @Test func elMargen_sigueALaMascota() throws {
        let nombre = "Build7Lote2-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: nombre))
        defer { defaults.removePersistentDomain(forName: nombre) }
        #expect(GotaVivaSobreElMasLogic.reservaSitio(defaults: defaults), "Encendida de fábrica.")
        defaults.set(false, forKey: "mascotaVisible")
        #expect(!GotaVivaSobreElMasLogic.reservaSitio(defaults: defaults))
        defaults.set(true, forKey: "mascotaVisible")
        #expect(GotaVivaSobreElMasLogic.reservaSitio(defaults: defaults))
        // La clave es la de `AppPreferences`: si cambia allí, el margen dejaría de seguirla.
        #expect(try Self.fuente("Yala/App/Services/AppPreferences.swift")
            .contains("static let mascotaVisible = \"mascotaVisible\""))
    }

    // MARK: - El botón de Yala IA

    @Test func soloYalaIA_yConLaMascotaEncendida_dejaElDorado() {
        let ia = BotonMasOpcion(id: "fab_chat", icono: "sparkles", texto: "Yala IA", relleno: .proGoldOnCard, esYalaIA: true)
        let voz = BotonMasOpcion(id: "fab_voice", icono: "waveform", texto: "Voz", relleno: .hotPink)
        #expect(ia.llevaGota(true))
        #expect(!ia.llevaGota(false), "Con la mascota apagada, la chispa sobre su dorado de siempre.")
        #expect(!voz.llevaGota(true))
    }

    // MARK: - La nota de salud

    @Test func laNotaDeSalud_tieneTresNiveles() throws {
        let score = FinancialScore(total: 82, budget: 92, activity: 60, bills: 75,
                                   alerts: FinancialScoreAlerts(negativeAccounts: ["Efectivo"]))
        let partes = FinancialScoreCompactCard.dice(score, isExpensesOnlyMode: false).partes
        let niveles = partes.compactMap { parte -> AttributedString? in
            if case .rico(let texto) = parte { return texto } else { return nil }
        }
        #expect(niveles.count == partes.count)
        #expect(niveles.count == 3)
        #expect(niveles.map(\.font) == [DS.Typography.headline, DS.Typography.subheadline, DS.Typography.caption])
        #expect(niveles.first?.foregroundColor == .primary)
        #expect(niveles.dropFirst().allSatisfy { $0.foregroundColor == .secondary && $0.characters.first == "\n" },
                "Cada nivel en su línea, y los de apoyo en gris.")
    }

    // MARK: - Personalización

    @Test func yalaIA_enUnaSolaSeccion_laPrimera() throws {
        let vista = try Self.fuente("Yala/App/Views/Settings/PersonalizationSettingsView.swift")
        let inicio = try #require(vista.range(of: "YalaSettingsSection(L10n.Chat.assistantName)"))
        let interfaz = try #require(vista.range(of: "YalaSettingsSection(L10n.Settings.sectionInterface)"))
        #expect(inicio.lowerBound < interfaz.lowerBound)
        let bloque = vista[inicio.lowerBound..<interfaz.lowerBound]
        for fila in ["chat_fab", "yala_ia_mascota", "ai_tone", "ai_summary"] {
            #expect(bloque.contains("\"personalization_row_\(fila)\""), "\(fila) no está en la sección de Yala IA.")
            #expect(vista.components(separatedBy: "\"personalization_row_\(fila)\"").count == 2)
        }
    }

    @Test func losNombres_noSeRepiten_enNingunIdioma() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            func tabla(_ nombre: String) throws -> [String: String] {
                try #require(NSDictionary(contentsOf: recursos.appendingPathComponent("\(idioma)/\(nombre).strings"))
                    as? [String: String])
            }
            let mascota = try tabla("MascotaVacios"), general = try tabla("Localizable")
            let nombres = [
                general["chat.assistantName"], mascota["mascotavacios.ajustes.boton"],
                mascota["mascotavacios.ajustes.mascota"], general["aiSettings.title"],
                general["settings.customizeAISummary"],
            ].compactMap { $0 }
            #expect(nombres.count == 5, "\(idioma): falta un nombre")
            #expect(Set(nombres).count == 5, "\(idioma): \(nombres)")
        }
    }
}
