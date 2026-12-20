//
//  MascotaPieza3Tests.swift
//  YalaTests
//
//  Pieza 3 de la revisión profunda de la mascota (card YAL-622): las salidas de IA las dice la Gota (4A) y el chat de
//  Yala IA se presenta grande y firma cada respuesta con cara de 40 pt y su nombre (5C). Con la mascota apagada, lo de
//  siempre.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaPieza3Tests {

    // MARK: - La pieza base: texto de IA con formato

    @Test
    func elTextoDeIA_conFormato_seLeeYSeDiceEntero() throws {
        let rico = try AttributedString(markdown: "Gastaste **más** en comida.")
        let dice = GotaDice(id: "x", titulo: MascotaText.nombre, partes: [.rico(rico), .texto(" Bien.")])
        #expect(GotaQueHablaLogic.texto(dice.partes, ocultarMontos: false) == "Gastaste más en comida. Bien.")
        // VoiceOver: «Yala IA: …», sin los asteriscos del markdown.
        let hablado = GotaQueHablaLogic.hablado(dice, conMascota: true, ocultarMontos: false)
        #expect(hablado.hasPrefix(MascotaText.nombre))
        #expect(!hablado.contains("**"))
        #expect(hablado.contains("Gastaste más en comida."))
    }

    @Test
    func elResumenDeIA_vaConSuConsejo_enElMismoGlobo() throws {
        let insight = InsightResult(
            id: "r", icon: "sparkles", text: try AttributedString(markdown: "Uno."), sentiment: .neutral, isProOnly: true,
            tip: try AttributedString(markdown: "Dos."))
        let dice = InsightCard.dice(insight)
        #expect(dice.titulo == MascotaText.nombre)
        #expect(GotaQueHablaLogic.texto(dice.partes, ocultarMontos: false) == "Uno.\n\nDos.")
    }

    @Test
    func losIdsDeSiempre_siguenEnLosBotonesDeLaGota() {
        let presupuesto = SugerenciaPresupuestoTarjeta.dice(
            propuesta: "Te propongo S/ 300", porque: "Es tu promedio.", consejo: nil, usar: "Usar S/ 300",
            alUsar: {}, alPosponer: {})
        #expect(presupuesto.identificador == "presupuestosIA_sugerencia_titulo")
        #expect(presupuesto.acciones.map(\.identificador) == ["presupuestosIA_usar", "presupuestosIA_ahoraNo"])
        #expect(presupuesto.acciones.first?.estilo == .principal)

        let bandeja = BandejaIAAvisoView.dice(activar: {}, cerrar: {})
        #expect(bandeja.acciones.map(\.identificador) == ["inbox_ai_notice_activate", "inbox_ai_notice_dismiss"])
    }

    @Test
    func elErrorDeIA_conCaraDeUy_yReintentarSoloSiSirve() {
        let conRed = AIInsightCardComponents.gotaDelError(.offline, onRetry: {})
        #expect(conRed.estado == .iaNoPudo)
        #expect(conRed.acciones.map(\.identificador) == ["ai_insight_retry"])
        let sinReintento = AIInsightCardComponents.gotaDelError(.offline, onRetry: nil)
        #expect(sinReintento.acciones.isEmpty)
    }

    @Test
    func elTituloDelAvisoDeLaBandeja_cierraSuFrase() {
        #expect(BandejaIAAvisoView.conPunto("La IA puede ordenar estos cargos por ti") == "La IA puede ordenar estos cargos por ti.")
        #expect(BandejaIAAvisoView.conPunto("¿Ya?") == "¿Ya?")
        #expect(BandejaIAAvisoView.conPunto("AIがこれらの請求を整理できます") == "AIがこれらの請求を整理できます。")
    }

    // MARK: - El chat (5C)

    @Test
    func cadaRespuesta_firmaConCaraDe40() {
        #expect(ChatYalaIALayout.ladoFirma == 40)
        #expect(ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .large) == 40 + DS.Spacing.sm)
        // Bajo el saludo, la cara chica.
        #expect(ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .large, lado: MascotaLado.chico)
                == MascotaLado.chico + DS.Spacing.sm)
        // Con texto grande la cara crece, pero nunca pasa del tope en uso.
        #expect(ChatYalaIALayout.sangria(muestraAvatar: true, tipoDeLetra: .xxxLarge) <= MascotaReglas.topeEnUso + DS.Spacing.sm)
    }

    @Test
    func laPresentacionGrande_seEscondeConTextoDeAccesibilidad() {
        #expect(ChatPresentacionLogic.ladoGrande(tipoDeLetra: .large) == MascotaLado.grande)
        #expect(ChatPresentacionLogic.ladoGrande(tipoDeLetra: .xxxLarge) == MascotaLado.grande)
        #expect(ChatPresentacionLogic.ladoGrande(tipoDeLetra: .accessibility1) == nil)
    }

    @Test
    func elSaludo_conLaMascotaSePresenta_ySinEllaEsElDeSiempre() {
        #expect(ChatPresentacionLogic.saludo(conMascota: true, conCrear: true) == MascotaChatText.presentacion)
        #expect(ChatPresentacionLogic.saludo(conMascota: false, conCrear: true) == L10n.IAGuiados.greeting)
        #expect(ChatPresentacionLogic.saludo(conMascota: false, conCrear: false) == L10n.UXL14.greetingTwoUses)
    }

    // MARK: - Cableado (sin comentarios)

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func codigo(_ ruta: String) throws -> String {
        let texto = try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .map { linea -> String in
                let l = String(linea)
                guard let r = l.range(of: "//") else { return l }
                return String(l[..<r.lowerBound])
            }
            .joined(separator: "\n")
    }

    @Test
    func lasSalidasDeIA_preguntanAlInterruptor_yConservanLaVistaVieja() throws {
        let casos: [(String, String)] = [
            ("Yala/App/Views/Statistics/Components/InsightCard.swift", "muestraMascota(en: .presupuestosHitos)"),
            ("Yala/App/Views/Statistics/InsightsTabView.swift", "muestraMascota(en: InsightCard.sitio)"),
            ("Yala/App/Views/Shared/AIInsightCardComponents.swift", "muestraMascota(en: InsightCard.sitio)"),
            ("Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift", "muestraMascota(en: Self.sitio)"),
            ("Yala/App/Views/Inbox/BandejaIAAviso/BandejaIAAvisoView.swift", "muestraMascota(en: .ia)"),
        ]
        for (ruta, interruptor) in casos {
            let fuente = try codigo(ruta)
            #expect(fuente.contains(interruptor), "\(ruta) no pregunta al interruptor")
            #expect(fuente.contains("GotaQueHabla("), "\(ruta) no habla con la Gota")
        }
        // Dos observaciones seguidas son dos globos de la MISMA Gota.
        #expect(try codigo("Yala/App/Views/Statistics/InsightsTabView.swift")
            .contains("GotaQueHabla(sitio: InsightCard.sitio, globos: observaciones.map(InsightCard.dice))"))
    }

    @Test
    func elChat_firmaConNombre_ySePresentaUnaVez() throws {
        #expect(try codigo("Yala/App/Views/Chat/ChatMessageBubble.swift").contains("ChatYalaIARow(isUser: isUser, conNombre: true)"))
        let saludo = try codigo("Yala/App/Views/Chat/Inicio/ChatInicioGreeting.swift")
        #expect(saludo.contains("ChatPresentacionLogic.ladoGrande(tipoDeLetra: tipoDeLetra)"))
        #expect(saludo.contains(".mascotaContexto(.bienvenida)"))
        #expect(saludo.contains("muestraAvatar ?"), "Sin el avatar del chat, ni Gota grande ni presentación")
    }

    @Test
    func losTextosNuevos_estanEnLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = ["mascotaChat.presentacion", "mascotaChat.ahoraNo", "mascotaChat.juntarNombres.propuesta",
                      "mascotaChat.juntarNombres.accion", "mascotaChat.juntarNombres.hecho"]
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaChat.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
            for clave in claves {
                #expect(!(datos[clave] ?? "").isEmpty, "\(idioma): falta \(clave)")
            }
            #expect((datos["mascotaChat.presentacion"] ?? "").contains("Yala IA"), "\(idioma): «Yala IA» no se traduce")
        }
    }
}
