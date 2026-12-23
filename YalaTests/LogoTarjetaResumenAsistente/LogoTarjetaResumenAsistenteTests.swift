//
//  LogoTarjetaResumenAsistenteTests.swift
//  YalaTests
//
//  La tarjeta del resumen del asistente de pago planificado pinta el logo que se va a guardar (opción B de Jürgen,
//  2026-12-09). La regla vive en `MerchantLogoRowValue.logo`, junto a la del texto de la fila «Logo»: la foto propia gana,
//  «Ninguno» deja el icono de la categoría y, si no, el mismo `PaymentLogoResolver` que pinta la lista. El cableado
//  (el asistente pasa el logo; Primeros pasos y los flujos guiados no) se fija leyendo la fuente.
//

import Foundation
import Testing
import UIKit
@testable import Yala

@MainActor
@Suite("Tarjeta del resumen del asistente · qué logo pinta")
struct LogoTarjetaResumenAsistenteTests {

    /// Un PNG de 8×8 cualquiera, como la foto que guarda el pago.
    private static func fotoDePrueba() throws -> Data {
        let imagen = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { contexto in
            UIColor.systemOrange.setFill()
            contexto.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return try #require(imagen.pngData())
    }

    @Test("el logo elegido en la hoja es el que recibe la tarjeta")
    func elegido() throws {
        let esperado = try #require(PaymentLogoResolver.logo(id: "movistar"), "«movistar» tiene que existir en el banco.")
        let logo = MerchantLogoRowValue.logo(brandLogoID: "movistar", customLogoData: nil, paymentName: "Internet")
        #expect(logo?.id == esperado.id)
        #expect(logo?.name == esperado.name)
    }

    @Test("sin elegir, la tarjeta recibe el automático que propone el nombre (el de «Automático: …»)")
    func automatico() throws {
        let esperado = try #require(PaymentLogoResolver.automatic(name: "Netflix"), "«Netflix» tiene que casar con el banco.")
        let logo = MerchantLogoRowValue.logo(brandLogoID: nil, customLogoData: nil, paymentName: "Netflix")
        #expect(logo?.id == esperado.id)
        #expect(MerchantLogoRowValue.text(brandLogoID: nil, hasCustomPhoto: false, paymentName: "Netflix")
            .contains(esperado.name), "La fila y la tarjeta hablan del mismo logo.")
    }

    @Test("con foto propia, la tarjeta recibe la foto (gana aunque el id guardado sea «sin logo»)")
    func fotoPropia() throws {
        let logo = MerchantLogoRowValue.logo(brandLogoID: SubscriptionBrandCatalog.noneID,
                                             customLogoData: try Self.fotoDePrueba(), paymentName: "Netflix")
        #expect(logo?.id == PaymentLogo.customPhotoID)
        #expect(logo?.photo != nil)
    }

    @Test("con «Ninguno» la tarjeta no recibe logo y sigue con el icono de la categoría, aunque el nombre case")
    func ninguno() {
        #expect(MerchantLogoRowValue.logo(brandLogoID: SubscriptionBrandCatalog.noneID, customLogoData: nil,
                                          paymentName: "Netflix") == nil)
    }

    @Test("sin logo posible (nombre que no casa y sin elegir) la tarjeta no recibe logo")
    func sinLogoPosible() {
        #expect(PaymentLogoResolver.automatic(name: "Colegio San Martín") == nil)
        #expect(MerchantLogoRowValue.logo(brandLogoID: nil, customLogoData: nil, paymentName: "Colegio San Martín") == nil)
    }
}

/// El fichero sin las líneas de comentario: documentar lo que el test busca no lo pone en verde.
private enum FuenteLogoTarjeta {
    static var raiz: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // LogoTarjetaResumenAsistente/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
    }

    static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// La llamada `FirstPaymentCardPreview( … )` de un fichero, hasta su paréntesis de cierre.
    static func llamadaALaTarjeta(en codigo: String) throws -> String {
        let inicio = try #require(codigo.range(of: "FirstPaymentCardPreview("), "No se encontró la tarjeta.")
        var profundidad = 1
        var fin = inicio.upperBound
        while fin < codigo.endIndex, profundidad > 0 {
            if codigo[fin] == "(" { profundidad += 1 }
            if codigo[fin] == ")" { profundidad -= 1 }
            fin = codigo.index(after: fin)
        }
        return String(codigo[inicio.lowerBound..<fin])
    }
}

@Suite("Tarjeta del resumen del asistente · cableado")
struct LogoTarjetaResumenAsistenteCableadoTests {

    @Test("el resumen del asistente pasa a la tarjeta el logo de lo elegido (marca y foto)")
    func elAsistentePasaElLogo() throws {
        let codigo = try FuenteLogoTarjeta.codigo(
            "Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift")
        let llamada = try FuenteLogoTarjeta.llamadaALaTarjeta(en: codigo)
        let plana = llamada.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(plana.contains("logo: MerchantLogoRowValue.logo("), "La tarjeta del resumen no recibe el logo.")
        #expect(plana.contains("brandLogoID: estado.extras.brandLogoID"))
        #expect(plana.contains("customLogoData: estado.extras.customLogoData"))
    }

    @Test("la tarjeta y su fila llevan el logo opcional con nil por defecto, y la tarjeta se lo da a la fila")
    func parametrosPorDefecto() throws {
        let tarjeta = try FuenteLogoTarjeta.codigo("Yala/App/Views/Onboarding/PrimerosPasos/FirstScheduledPaymentFlowView.swift")
        let cuerpo = try #require(tarjeta.range(of: "struct FirstPaymentCardPreview")).lowerBound
        let deLaTarjeta = String(tarjeta[cuerpo...])
        #expect(deLaTarjeta.contains("var logo: PaymentLogo? = nil"))
        #expect(deLaTarjeta.contains("logo: logo"), "La tarjeta no pasa el logo a su fila.")
        let fila = try FuenteLogoTarjeta.codigo("Yala/App/Views/Onboarding/PrimerosPasos/PlanningIntroPages.swift")
        let deLaFila = String(fila[try #require(fila.range(of: "struct FirstPaymentRowPreview")).lowerBound...])
        #expect(deLaFila.contains("var logo: PaymentLogo? = nil"))
    }

    @Test("Primeros pasos y los flujos guiados no pasan logo: se ven como siempre")
    func lasOtrasDosNoCambian() throws {
        let ruta = "Yala/App/Views/Onboarding/PrimerosPasos/FirstScheduledPaymentFlowView.swift"
        let llamada = try FuenteLogoTarjeta.llamadaALaTarjeta(en: try FuenteLogoTarjeta.codigo(ruta))
        #expect(!llamada.contains("logo:"), "\(ruta) pasa un logo a la tarjeta.")
        // El chat enseña el pago en su tira (card YAL-726), que no lleva logo.
        let chat = try FuenteLogoTarjeta.codigo("Yala/App/Views/Chat/Guiados/ChatGuidedFlowCard.swift")
        #expect(!chat.contains("logo:"))
    }
}
