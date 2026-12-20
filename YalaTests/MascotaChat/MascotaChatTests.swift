//
//  MascotaChatTests.swift
//  YalaTests
//
//  La mascota «Yala IA» en el chat (pieza 2, card YAL-448): el avatar solo donde el chat de Yala IA lo pide, la
//  sangría de lo que cuelga de sus mensajes, la burbuja que baja a su línea con texto grande, la voz que mueve a la
//  mascota (y no con «Reducir movimiento»), las píldoras del saludo, la cara de «Uy» en el error y los textos.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaChatTests {

    // MARK: - Dónde va el avatar

    @Test
    func porDefecto_ningunChatPideElAvatar() {
        // El chat de Grupos y la vista previa de la bienvenida comparten burbuja e indicador: sin pedirlo, como antes.
        #expect(EnvironmentValues().chatMuestraAvatarYalaIA == false)
    }

    @Test
    func conTextoDeAccesibilidad_laBurbujaBajaASuLinea() {
        #expect(ChatYalaIALayout.apila(.large) == false)
        #expect(ChatYalaIALayout.apila(.xxxLarge) == false)
        for tamano in [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5] {
            #expect(ChatYalaIALayout.apila(tamano), "\(tamano): el avatar debería ir encima")
        }
    }

    @Test
    func laSangria_sigueAlAvatarVisible() {
        // Sin avatar (mascota apagada), las opciones van donde siempre.
        #expect(ChatYalaIALayout.sangria(muestraAvatar: false, tipoDeLetra: .large) == 0)
        // A tamaño normal: la cara que firma (40 pt desde la pieza 3) y su separación.
        #expect(ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .large) == ChatYalaIALayout.ladoFirma + DS.Spacing.sm)
        // Con texto más grande el avatar crece con la letra, y la sangría con él.
        let grande = ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .xxxLarge)
        #expect(grande > ChatYalaIALayout.ladoFirma + DS.Spacing.sm)
        #expect(grande <= MascotaReglas.topeEnUso + DS.Spacing.sm)
        // Con la burbuja en su línea no hay nada que alinear.
        #expect(ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .accessibility2) == 0)
    }

    @Test
    func elAvatar_seEscondeSiNoCabe() {
        // La regla del componente que la burbuja hereda: a AX5 la Gota chica pediría más de 64 pt y se esconde.
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.chico, contexto: .uso, tipoDeLetra: .accessibility5) == nil)
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.chico, contexto: .uso, tipoDeLetra: .large) == MascotaLado.chico)
    }

    // MARK: - La voz

    @Test
    func conLaVoz_creceUnPoco() {
        #expect(EscuchaConLaVoz.escala(nivel: 0, reducirMovimiento: false) == 1)
        #expect(abs(EscuchaConLaVoz.escala(nivel: 1, reducirMovimiento: false) - 1.12) < 0.0001)
        // Fuera de 0…1 no se desborda.
        #expect(abs(EscuchaConLaVoz.escala(nivel: 3, reducirMovimiento: false) - 1.12) < 0.0001)
        #expect(EscuchaConLaVoz.escala(nivel: -1, reducirMovimiento: false) == 1)
    }

    @Test
    func conReducirMovimiento_noSeMueveConLaVoz() {
        for nivel in [0.0, 0.5, 1.0] {
            #expect(EscuchaConLaVoz.escala(nivel: nivel, reducirMovimiento: true) == 1)
        }
        // La mascota misma tampoco anima: lo decide el componente.
        #expect(MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: true) == false)
    }

    @Test
    func losEstadosDelChat_sonDeLaIA_yNoSeApaganPorSitio() {
        for estado in [MascotaEstado.pensando, .escucha, .iaNoPudo] {
            #expect(estado.esDeLaIA)
        }
        // Solo la maestra apaga el sitio de la IA.
        #expect(MascotaReglas.muestra(en: .ia, maestra: true, vaciosErroresCarga: false, presupuestosHitos: false, grupos: false))
        #expect(MascotaReglas.muestra(en: .ia, maestra: false, vaciosErroresCarga: true, presupuestosHitos: true, grupos: true) == false)
    }

    // MARK: - Cableado (lectura del código)

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func codigo(_ ruta: String) throws -> String {
        let texto = try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
        // Sin comentarios: documentar el invariante no debe ponerlo en verde.
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .map { linea -> String in
                let l = String(linea)
                guard let r = l.range(of: "//") else { return l }
                return String(l[..<r.lowerBound])
            }
            .joined(separator: "\n")
    }

    @Test
    func soloElChatDeYalaIA_pideElAvatar_conLaMaestra() throws {
        let chat = try codigo("Yala/App/Views/Chat/ChatSheetView.swift")
        #expect(chat.contains(".environment(\\.chatMuestraAvatarYalaIA, appPreferences.muestraMascota(en: .ia))"))
        let grupos = try codigo("Yala/App/Views/Groups/Captura/GroupAIChatView.swift")
        #expect(!grupos.contains("chatMuestraAvatarYalaIA"), "El chat de Grupos no entra en esta pieza")
    }

    @Test
    func lasTresPiezasDelHilo_llevanElAvatar() throws {
        #expect(try codigo("Yala/App/Views/Chat/ChatMessageBubble.swift").contains("ChatYalaIARow(isUser: isUser, conNombre: true)"))
        let carga = try codigo("Yala/App/Views/Chat/ChatLoadingIndicator.swift")
        #expect(carga.contains("ChatYalaIARow(estado: .pensando, animada: true)"))
        #expect(carga.contains("MascotaChatText.pensando"))
        #expect(try codigo("Yala/App/Views/Chat/ChatGreetingBubble.swift").contains("ChatYalaIARow(lado: MascotaLado.chico) {"))
        #expect(try codigo("Yala/App/Views/Chat/Inicio/ChatInicioOptionsView.swift").contains(".alineadoConBurbujaDeYalaIA()"))
    }

    @Test
    func elSaludo_sonPildorasGrises_ySaludaUnaVez() throws {
        let saludo = try codigo("Yala/App/Views/Chat/Inicio/ChatInicioGreeting.swift")
        #expect(saludo.contains("FlowLayout("))
        #expect(saludo.contains(".contentControlFill(Capsule())"))
        // Ya no son botones grandes de color con texto blanco.
        #expect(!saludo.contains("Color.white"))
        #expect(!saludo.contains("SolidIconTile"))
        #expect(saludo.contains("saludoTerminado ? .reposo : .bienvenida"))
        // Los identificadores que leen la guía de foco y los XCUITest siguen.
        for id in ["chat_log_expense", "chat_start_ask", "chat_start_create"] {
            #expect(saludo.contains("\"\(id)\""))
        }
    }

    @Test
    func siElServicioFalla_caraDeUy_yConLaMascotaApagadaElTriangulo() throws {
        let chat = try codigo("Yala/App/Views/Chat/ChatSheetView.swift")
        guard let inicio = chat.range(of: "private var unavailableState") else {
            Issue.record("No encontré el estado de «no disponible»")
            return
        }
        let tramo = String(chat[inicio.lowerBound...].prefix(900))
        #expect(tramo.contains("appPreferences.muestraMascota(en: .ia)"))
        #expect(tramo.contains("estado: .iaNoPudo"))
        #expect(tramo.contains("exclamationmark.triangle"))
    }

    @Test
    func laVoz_ponLaOrejaEnLosDosDictados() throws {
        #expect(try codigo("Yala/App/Views/Chat/VoiceListeningPanel.swift").contains("YalaIAEscuchaTitulo("))
        #expect(try codigo("Yala/App/Views/Voice/VoiceRecordingView.swift").contains("YalaIAEscuchaTitulo("))
        let pieza = try codigo("Yala/App/Views/Voice/EntryPhaseFeedback.swift")
        #expect(pieza.contains("appPreferences.muestraMascota(en: .ia)"))
        #expect(pieza.contains("transcribiendo ? .pensando : .escucha"))
    }

    // MARK: - Textos

    @Test
    func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaChat.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaChat.strings")
            let pensando = datos["mascotaChat.pensando"] ?? ""
            #expect(pensando.contains("Yala IA"), "\(idioma): «Yala IA» no se traduce")
        }
    }

    @Test
    func elTextoDePensando_seResuelve() {
        #expect(MascotaChatText.pensando != "mascotaChat.pensando")
    }
}
