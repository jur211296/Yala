//
//  GotaQueHablaTests.swift
//  YalaTests
//
//  Pieza 1 de 4 de la revisión profunda de la mascota (card YAL-620): la Gota que habla (56 pt, a la izquierda, globo
//  con cola) y la Gota viva sentada sobre el «+».
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct GotaQueHablaTests {

    // MARK: - La Gota que habla

    @Test
    func conLaMascotaEncendida_vaLaGotaDe56ALaIzquierda() {
        let forma = GotaQueHablaLogic.forma(muestraMascota: true, contexto: .uso, tipoDeLetra: .large)
        #expect(forma == .conGota(lado: 56))
    }

    @Test
    func conLaMascotaApagada_esLaTarjetaDeHoy_sinGotaNiGlobo() {
        for tamano in DynamicTypeSize.allCases {
            #expect(GotaQueHablaLogic.forma(muestraMascota: false, contexto: .uso, tipoDeLetra: tamano) == .tarjeta)
        }
    }

    @Test
    func elInterruptorDelSitioApagaLaGota() {
        // Presupuestos tiene interruptor propio: con él apagado, la pieza vuelve a la tarjeta aunque la maestra siga.
        let muestra = MascotaReglas.muestra(en: .presupuestosHitos, maestra: true, vaciosErroresCarga: true,
                                            presupuestosHitos: false, grupos: true)
        #expect(GotaQueHablaLogic.forma(muestraMascota: muestra, contexto: .uso, tipoDeLetra: .large) == .tarjeta)
    }

    @Test
    func conTextoDeAccesibilidad_laGotaSeEsconde_yElTextoSeQuedaConElSitio() {
        for tamano in DynamicTypeSize.allCases where tamano.isAccessibilitySize {
            #expect(GotaQueHablaLogic.forma(muestraMascota: true, contexto: .uso, tipoDeLetra: tamano) == .tarjeta,
                    "\(tamano)")
        }
    }

    @Test
    func nuncaPasaDelTopeDe64EnPantallasDeUso() {
        for tamano in DynamicTypeSize.allCases {
            if case .conGota(let lado) = GotaQueHablaLogic.forma(muestraMascota: true, contexto: .uso, tipoDeLetra: tamano) {
                #expect(lado <= MascotaReglas.topeEnUso, "\(tamano)")
                // Sigue proporcionada al texto (regla vigente): con letra menor que la de fábrica se achica; desde ella, 56.
                if tamano >= .large {
                    #expect(lado >= GotaQueHablaLogic.lado, "\(tamano): más chica que 56")
                }
            }
        }
    }

    private let dice = GotaDice(
        id: "presupuesto",
        partes: [.destacado("Comidas fuera va al 90 %."), .texto(" Te quedan "), .cifra("S/ 179.00"), .texto(".")]
    )

    @Test
    func conOcultarMontos_ningunaCifraEnLoQueDice() {
        let visto = GotaQueHablaLogic.texto(dice.partes.filter { if case .cifra = $0 { return true } else { return false } },
                                            ocultarMontos: true)
        let conNumeros = visto.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
        #expect(!conNumeros)
        #expect(visto.range(of: AmountPrivacy.mask) != nil)
        let hablado = GotaQueHablaLogic.hablado(GotaDice(id: "x", partes: [.cifra("S/ 179.00")]),
                                                conMascota: true, ocultarMontos: true)
        #expect(hablado.range(of: "179") == nil)
        #expect(hablado.range(of: L10n.Panel.amountHidden) != nil)
    }

    @Test
    func sinOcultarMontos_laCifraSeLee() {
        #expect(GotaQueHablaLogic.texto(dice.partes, ocultarMontos: false)
                == "Comidas fuera va al 90 %. Te quedan S/ 179.00.")
    }

    @Test
    func voiceOverLee_YalaIA_dosPuntos_yLoQueDice() {
        let hablado = GotaQueHablaLogic.hablado(dice, conMascota: true, ocultarMontos: false)
        #expect(hablado.hasPrefix(MascotaText.nombre))
        #expect(hablado.hasSuffix("Comidas fuera va al 90 %. Te quedan S/ 179.00."))
    }

    @Test
    func conLaMascotaApagada_voiceOverLeeSoloElTexto() {
        let hablado = GotaQueHablaLogic.hablado(dice, conMascota: false, ocultarMontos: false)
        #expect(hablado == "Comidas fuera va al 90 %. Te quedan S/ 179.00.")
    }

    @Test
    func laGotaEsDecoracion_paraVoiceOver() throws {
        // MascotaGota se marca oculta para VoiceOver en su propio cuerpo: lo fija el fuente, que es lo que se pinta.
        let fuente = try String(contentsOfFile: Self.ruta("Yala/App/DesignSystem/Mascota/MascotaGota.swift"), encoding: .utf8)
        #expect(fuente.contains(".accessibilityHidden(true)"))
    }

    @Test
    func elSaludoEsUnSoloSaltito_yDespuesQuieta() {
        let quieta = MascotaPose()
        #expect(MascotaPose.saludo(segundo: GotaQueHablaLogic.duracionSaludo + 0.1) == quieta)
        #expect(MascotaPose.saludo(segundo: 60) == quieta)
        let alto = (0..<14).map { MascotaPose.saludo(segundo: Double($0) / 10).desplazamientoY }.min() ?? 0
        #expect(alto < -10, "no saltó")
    }

    @Test
    func elGloboLlevaColaHaciaLaGota() {
        let rect = CGRect(x: 0, y: 0, width: 240, height: 80)
        let globo = GloboConCola(colaCentroY: 28).path(in: rect)
        // La punta de la cola está a la izquierda del cuerpo, a la altura del centro de la Gota.
        #expect(globo.contains(CGPoint(x: 2, y: 28)))
        #expect(!globo.contains(CGPoint(x: 2, y: 70)))
        #expect(globo.contains(CGPoint(x: 120, y: 40)))
    }

    // MARK: - La Gota viva del «+»

    private func opciones(chat: Bool, candado: Bool = false) -> [BotonMasOpcion] {
        var lista = [BotonMasOpcion(id: "fab_manual", icono: "square.and.pencil", texto: "Manual", relleno: .electricIndigo)]
        if chat {
            lista.append(BotonMasOpcion(id: "fab_chat", icono: "sparkles", texto: "Yala IA", relleno: .proGoldOnCard,
                                        conCandado: candado, esYalaIA: true))
        }
        return lista
    }

    @Test
    func laGotaDelMas_soloSiYalaIAEstaEnElMas() {
        #expect(GotaVivaSobreElMasLogic.opcion(en: opciones(chat: true), muestraMascota: true)?.id == "fab_chat")
        // Ajustes quitó Yala IA del «+» (`chatFABVisible`): no hay opción, no hay Gota.
        #expect(GotaVivaSobreElMasLogic.opcion(en: opciones(chat: false), muestraMascota: true) == nil)
    }

    @Test
    func laGotaDelMas_conLaMascotaApagada_noSale() {
        #expect(GotaVivaSobreElMasLogic.opcion(en: opciones(chat: true), muestraMascota: false) == nil)
    }

    @Test
    func laGotaDelMas_conservaElCandadoDePro() {
        let opcion = GotaVivaSobreElMasLogic.opcion(en: opciones(chat: true, candado: true), muestraMascota: true)
        #expect(opcion?.conCandado == true)
    }

    @Test
    func laGotaDelMas_quietaConReducirMovimiento() {
        #expect(!MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: true))
        #expect(MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: false))
    }

    @Test
    func laGotaDelMas_parpadeaCada4s_yDaUnSaltitoCada12s() {
        // Ojos cerrados en algún momento de cada ciclo de 4 s, y un solo saltito por ciclo de 12 s.
        for ciclo in 0..<3 {
            let base = Double(ciclo) * 4
            let cerrados = stride(from: base, to: base + 4, by: 0.02).contains {
                MascotaPose.vivaDelMas(segundo: $0).ojosEscalaY < 0.5
            }
            #expect(cerrados, "no parpadeó en el ciclo \(ciclo)")
        }
        let saltos = stride(from: 0.0, to: 12, by: 0.05).filter { MascotaPose.vivaDelMas(segundo: $0).desplazamientoY < -8 }
        #expect(!saltos.isEmpty)
        #expect((saltos.max() ?? 0) - (saltos.min() ?? 0) < GotaVivaSobreElMasLogic.duracionSalto)
    }

    @Test
    func laGotaDelMas_respirandoSeRepintaPoco_yEnSusGestosA30() {
        // Encuesta de 24 s (dos ciclos de salto). Entre gestos, 8 por segundo: a 30 fijos gastaba ~30 % de CPU con el
        // Panel quieto (iPhone 14, 29-dic-2026). Dentro de un gesto, nunca más lento que 30.
        let inicio = Date(timeIntervalSinceReferenceDate: 1_200)
        let entradas = CompasDeLaGotaViva().entries(from: inicio, mode: .normal).prefix { $0 < inicio.addingTimeInterval(24) }
        let segundos = entradas.map(\.timeIntervalSinceReferenceDate)
        #expect(segundos.count < 24 * 14, "se repinta \(segundos.count) veces en 24 s")
        for (antes, despues) in zip(segundos, segundos.dropFirst()) {
            #expect(despues > antes)
            #expect(despues - antes <= CompasDeLaGotaViva.respirando + 0.001)
            if CompasDeLaGotaViva.hastaElGesto(segundo: antes) == 0 {
                #expect(despues - antes <= CompasDeLaGotaViva.enUnGesto + 0.001, "un gesto a saltos en \(antes)")
            }
        }
        // Ningún gesto empieza en medio de una espera larga: el parpadeo se pinta con los ojos cerrados en cada ciclo.
        for ciclo in 0..<6 {
            let base = 1_200 + Double(ciclo) * MascotaPose.parpadeoViva
            #expect(segundos.contains {
                $0 >= base && $0 < base + MascotaPose.parpadeoViva && MascotaPose.vivaDelMas(segundo: $0).ojosEscalaY < 0.5
            }, "sin parpadeo en el ciclo \(ciclo)")
        }
    }

    @Test
    func laGotaDelMas_noCambiaDeTamano_niSaleDelCuadro() {
        for decima in 0..<240 {
            let p = MascotaPose.vivaDelMas(segundo: Double(decima) / 10)
            #expect(p.escalaX <= 1.1 && p.escalaY <= 1.1)
            // El cuerpo empieza en y 28 del lienzo: con el salto no sale por arriba.
            #expect(28 + p.desplazamientoY >= 0)
        }
    }

    @Test
    func laGotaDelMas_eligeLaMismaOpcion_queLaHoja() throws {
        // Tocar la Gota pasa por `elegir` con el id de la opción: así hereda el candado (mejora) y lo que decida quien
        // monta el «+». Lo fija el cableado.
        let fuente = try String(contentsOfFile: Self.ruta("Yala/App/Views/Shared/BotonMas.swift"), encoding: .utf8)
        #expect(fuente.contains("MascotaEscondible(opcion: opcion"))
        let escondible = try String(contentsOfFile: Self.ruta("Yala/App/Views/Shared/MascotaEscondible/MascotaEscondible.swift"),
                                    encoding: .utf8)
        #expect(escondible.contains("GotaVivaSobreElMas(opcion: opcion, tocar: abrirYalaIA)"))
        #expect(fuente.contains("elegir(opcion.id)"))
    }

    @Test
    func elFABMarcaYalaIA_comoLaOpcionDeLaGota() throws {
        let fuente = try String(contentsOfFile: Self.ruta("Yala/App/Views/Shared/FABStackView.swift"), encoding: .utf8)
        let chat = try #require(fuente.range(of: "id: \"fab_chat\""))
        let resto = fuente[chat.upperBound...].prefix(400)
        #expect(resto.contains("esYalaIA: true"))
        #expect(resto.contains("conCandado: isChatLocked"))
    }

    /// La ruta de un fichero del repo desde este test.
    private static func ruta(_ relativa: String) -> String {
        let aqui = URL(fileURLWithPath: #filePath)
        return aqui.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(relativa).path
    }
}
