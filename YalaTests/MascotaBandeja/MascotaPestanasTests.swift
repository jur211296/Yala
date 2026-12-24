//
//  MascotaPestanasTests.swift
//  YalaTests
//
//  Pieza 4 de la revisión de la mascota (opción 7A, card YAL-623): Yala IA habla en cada pestaña. La nota de salud del
//  Panel, «Para decidir hoy», el aviso de presupuesto y «Presupuestos para ti», la frase de Compartido y la Bandeja (su
//  explicación y su vacío) los dice la Gota de 56 pt con su globo; con la mascota apagada, cada pieza vuelve a lo de hoy.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct MascotaPestanasTests {

    /// Las claves nuevas de `MascotaBandeja.strings` (las cuenta también la prueba de los 16 idiomas de la Bandeja).
    nonisolated static let claves = [
        "pestanas.salud.nota", "pestanas.salud.sinNota",
        "pestanas.decidir.verPresupuesto", "pestanas.decidir.verPagos", "pestanas.decidir.verTendencias",
        "pestanas.paraTi.verPropuesta", "pestanas.paraTi.verSugerencias",
        "pestanas.bandeja.explicacion", "pestanas.bandeja.vacio",
    ]

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// La fuente sin las líneas de comentario.
    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    // MARK: - Textos

    @Test
    func losTextos_hablanEnPrimeraPersona_yLaNotaLlevaSuNumero() throws {
        let tabla = Self.raiz.appendingPathComponent("Yala/Resources/es-419.lproj/MascotaBandeja.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        let explicacion = try #require(datos["mascotaBandeja.pestanas.bandeja.explicacion"])
        #expect(explicacion.contains("apunté por ti"), "La Bandeja la explica Yala IA, en primera persona.")
        #expect(!explicacion.contains("Yala apuntó"))
        let vacio = try #require(datos["mascotaBandeja.pestanas.bandeja.vacio"])
        #expect(vacio.contains("apunte por ti") && !vacio.contains("Yala apunte"))
        #expect(MascotaBandejaText.Pestanas.saludNota(80).contains("80"))
        #expect(!MascotaBandejaText.Pestanas.bandejaExplicacion.hasPrefix("mascotaBandeja."), "La tabla no se carga.")
    }

    /// Cada idioma lleva el `%d` de la nota: sin él, la Gota diría la frase sin el número.
    @Test
    func laNota_llevaSuNumero_enLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaBandeja.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
            let nota = datos["mascotaBandeja.pestanas.salud.nota"] ?? ""
            #expect(nota.components(separatedBy: "%d").count == 2, "\(idioma): «\(nota)» sin un solo %d")
        }
    }

    // MARK: - Lo que dice la Gota

    @Test
    func laNotaDeSalud_laDiceLaGota_conElPaso_ySinMontos() {
        let dice = FinancialScoreCompactCard.dice(FinancialScore(total: 80, budget: 92, activity: 60, bills: 75),
                                                  isExpensesOnlyMode: false)
        let texto = GotaQueHablaLogic.texto(dice.partes, ocultarMontos: true)
        #expect(texto.hasPrefix(MascotaBandejaText.Pestanas.saludNota(80)))
        #expect(texto.contains(FinancialScoreCopy.cardMessage(for: FinancialScore(total: 80, budget: 92, activity: 60,
                                                                                    bills: 75))))
        #expect(dice.identificador == "health_compact_message", "Las pruebas de interfaz leen ese texto.")
        #expect(!dice.partes.contains { if case .cifra = $0 { return true } else { return false } },
                "La nota no es un monto: nada que enmascarar.")

        let sinNota = FinancialScoreCompactCard.dice(FinancialScore(total: nil, budget: nil, activity: nil, bills: nil),
                                                     isExpensesOnlyMode: false)
        #expect(GotaQueHablaLogic.texto(sinNota.partes, ocultarMontos: false)
            .hasPrefix(MascotaBandejaText.Pestanas.saludSinNota))
    }

    @Test
    func laGotaGrande_soloFueraDeLasPantallasDeUso() {
        let grande = GotaQueHablaLogic.forma(muestraMascota: true, contexto: .bienvenida, tipoDeLetra: .large,
                                             base: MascotaLado.grande)
        #expect(grande == .conGota(lado: MascotaLado.grande))
        let enUso = GotaQueHablaLogic.forma(muestraMascota: true, contexto: .uso, tipoDeLetra: .large,
                                            base: MascotaLado.grande)
        #expect(enUso == .conGota(lado: MascotaReglas.topeEnUso), "En una pantalla de uso, el tope de 64.")
        #expect(GotaQueHablaLogic.forma(muestraMascota: false, contexto: .bienvenida, tipoDeLetra: .large,
                                        base: MascotaLado.grande) == .tarjeta)
    }

    // MARK: - Cableado: con la mascota, la Gota; apagada, lo de hoy

    @Test
    func cadaPestana_tieneSuGotaQueHabla_yVuelveALoDeHoyConLaMascotaApagada() throws {
        let salud = try Self.codigo("Yala/App/Views/Panel/FinancialScoreCompactCard.swift")
        #expect(salud.contains("if appPreferences.muestraMascota(en: Self.sitio) {\n                GotaQueHabla("))
        #expect(salud.contains(".solidCard(padding: DS.Spacing.lg, radius: DS.Panel.widgetRadius)"), "Apagada, la tarjeta.")

        let decidir = try Self.codigo("Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift")
        #expect(decidir.contains("GotaQueHabla(sitio: Self.sitio, globos: actions.map(dice))"))
        #expect(decidir.contains("ForEach(actions) { action in\n                    row(action)"), "Apagada, las filas.")

        let aviso = try Self.codigo("Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift")
        #expect(aviso.contains("GotaQueHabla(sitio: .presupuestosHitos"))
        #expect(!aviso.contains("lado: 36"), "Crece de 36 a 56 pt.")

        let paraTi = try Self.codigo("Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift")
        #expect(paraTi.contains("GotaQueHabla(sitio: .presupuestosHitos"))
        #expect(!paraTi.contains("lado: 36"))
        #expect(paraTi.contains("Image(systemName: \"sparkles\")"), "Apagada, la chispa de siempre.")

        let grupos = try Self.codigo("Yala/App/Views/Groups/GroupSummaryHeader.swift")
        #expect(grupos.contains("GotaQueHabla(sitio: .grupos"))
        #expect(!grupos.contains("MascotaLado.chico"), "Ya no es una viñeta de 28 pt.")

        let bandeja = try Self.codigo("Yala/App/Views/Inbox/InboxView.swift")
        #expect(bandeja.contains("identificador: \"inbox_explainer\""))
        #expect(bandeja.contains("} else if muestraTextoExplicativo {\n            Text(L10n.Inbox.explainer)"),
                "Apagada, el texto de las tres primeras aperturas.")
        #expect(bandeja.contains("hablaElVacio: emptyStateSpeaks) {"), "Con el vacío hablando, una sola Gota.")
    }

    /// Ninguna de las Gotas que hablan se anima sin parar: la única es la del «+». Las que hablan saludan una vez.
    @Test
    func ningunaGotaDeLasPestanas_seAnimaSinParar() throws {
        for ruta in ["Yala/App/Views/Panel/FinancialScoreCompactCard.swift",
                     "Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift",
                     "Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift",
                     "Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift",
                     "Yala/App/Views/Groups/GroupSummaryHeader.swift",
                     "Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift"] {
            let fuente = try Self.codigo(ruta)
            #expect(!fuente.contains("animada: true"), "\(ruta) anima una Gota")
            #expect(!fuente.contains("MascotaGota("), "\(ruta) pinta una Gota suelta en vez de la que habla")
        }
    }
}
