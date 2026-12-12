//
//  BancoLogoCatalogoTests.swift
//  YalaTests
//
//  El logo del banco de un préstamo (YAL-395): el catálogo de bancos (países, fuentes y licencias), el orden del
//  selector, el banco sugerido, el buscador, el valor de la fila y el cableado con el formulario y el asistente.
//

import Foundation
import Testing
import UIKit

@testable import Yala

@Suite("Préstamo · logo del banco")
struct BancoLogoCatalogoTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    private func banco(_ id: String) throws -> Merchant {
        try #require(MerchantCatalog.merchant(id: id), "Falta \(id) en el catálogo")
    }

    // MARK: - Catálogo

    @Test("Hay bancos de Perú, de Latinoamérica y del mundo, casi todos con logo")
    func catalogoAmplio() {
        let bancos = BancoLogoCatalogo.bancos
        #expect(bancos.count >= 150, "Solo \(bancos.count) bancos")
        let peruanos = bancos.filter { $0.countries.contains("PE") }
        #expect(peruanos.count >= 30, "Solo \(peruanos.count) bancos de Perú")
        let paises = Set(bancos.flatMap(\.countries))
        #expect(paises.intersection(BancoLogoCatalogo.latinoamerica).count >= 15, "Latinoamérica: \(paises.sorted())")
        #expect(paises.subtracting(BancoLogoCatalogo.latinoamerica).count >= 15, "Resto del mundo: \(paises.sorted())")
        let conLogo = bancos.filter { $0.logo != nil }
        #expect(Double(conLogo.count) >= Double(bancos.count) * 0.75,
                "Solo \(conLogo.count) de \(bancos.count) bancos con logo")
        for banco in conLogo {
            #expect(UIImage(named: banco.logo ?? "") != nil, "No carga el logo de \(banco.id)")
        }
    }

    @Test("Cada banco dice en qué países presta, con códigos ISO de verdad")
    func cadaBancoTienePais() {
        let iso = Set(Locale.Region.isoRegions.map(\.identifier))
        for banco in BancoLogoCatalogo.bancos {
            #expect(!banco.countries.isEmpty, "\(banco.id) no tiene país")
            for pais in banco.countries {
                #expect(iso.contains(pais), "\(banco.id): «\(pais)» no es un país ISO")
            }
        }
    }

    @Test("Cada banco anota de dónde salió su logo y con qué licencia se usa")
    func fuentesYLicencias() throws {
        let datos = try Data(contentsOf: Self.raiz.appendingPathComponent(
            "Yala/App/Logic/MerchantLogos/MerchantCatalog.json"))
        let entradas = try #require(try JSONSerialization.jsonObject(with: datos) as? [[String: Any]])
        let bancos = entradas.filter { $0["category"] as? String == BancoLogoCatalogo.categoria }
        #expect(bancos.count >= 150)
        for banco in bancos {
            let id = banco["id"] as? String ?? "?"
            #expect(banco["license"] as? String == "marca-registrada-uso-nominativo", "\(id) sin licencia anotada")
            if banco["logo"] != nil {
                #expect(!(banco["source"] as? String ?? "").isEmpty, "\(id) tiene logo sin fuente anotada")
            }
        }
    }

    // MARK: - Orden del selector

    private let nombres: (String) -> String = { codigo in
        Locale(identifier: "es_PE").localizedString(forRegionCode: codigo) ?? codigo
    }

    @Test("Sin región conocida: Perú, luego Latinoamérica y luego el mundo, cada tramo por nombre")
    func ordenSinRegion() {
        let orden = BancoLogoCatalogo.ordenDePaises(["US", "MX", "PE", "ES", "AR"], region: nil, nombrePais: nombres)
        #expect(orden == ["PE", "AR", "MX", "ES", "US"])
    }

    @Test("La región de la persona va primero, y Perú detrás")
    func ordenConRegion() {
        #expect(BancoLogoCatalogo.ordenDePaises(["US", "MX", "PE", "CO"], region: "mx", nombrePais: nombres)
                == ["MX", "PE", "CO", "US"])
        #expect(BancoLogoCatalogo.ordenDePaises(["US", "MX", "PE"], region: "US", nombrePais: nombres)
                == ["US", "PE", "MX"])
        // Una región sin bancos no abre sección.
        #expect(BancoLogoCatalogo.ordenDePaises(["MX", "PE"], region: "FR", nombrePais: nombres) == ["PE", "MX"])
    }

    @Test("Un banco que presta en varios países sale en cada uno, y Perú abre la lista real")
    func seccionesConVariosPaises() throws {
        let secciones = BancoLogoCatalogo.secciones(BancoLogoCatalogo.bancos, region: nil, nombrePais: nombres)
        #expect(secciones.first?.pais == "PE")
        let bbva = try banco("bbva")
        #expect(bbva.countries.count > 1)
        for pais in bbva.countries {
            let seccion = try #require(secciones.first { $0.pais == pais })
            #expect(seccion.bancos.contains { $0.id == "bbva" }, "BBVA no sale en \(pais)")
        }
        let peru = try #require(secciones.first)
        #expect(peru.bancos.map(\.name) == peru.bancos.map(\.name).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        })
    }

    // MARK: - Sugerido y buscador

    @Test("Se sugiere el banco que nombra el préstamo o, si no, el de su cuenta")
    func sugerido() {
        #expect(BancoLogoCatalogo.sugerido(nombre: "Préstamo BCP", cuenta: "Interbank Soles")?.id == "bcp")
        #expect(BancoLogoCatalogo.sugerido(nombre: "Préstamo personal", cuenta: "Interbank Soles")?.id == "interbank")
        #expect(BancoLogoCatalogo.sugerido(nombre: "Préstamo personal", cuenta: "Efectivo") == nil)
        #expect(BancoLogoCatalogo.sugerido(nombre: "Préstamo personal", cuenta: nil) == nil)
        // «Ing.» de ingeniero no es el banco ING (revisor del gate, 12-dic-2026).
        #expect(PaymentLogoResolver.automatic(name: "Ing. Martínez clases") == nil)
        // Solo bancos: un comercio cualquiera no se sugiere como banco del préstamo.
        #expect(BancoLogoCatalogo.sugerido(nombre: "Netflix", cuenta: "Spotify") == nil)
    }

    @Test("El buscador pone los bancos primero y aparte, con techo, lo demás del catálogo")
    func buscador() {
        let bcp = BancoLogoCatalogo.buscar("bcp", en: MerchantCatalog.sortedForPicking)
        #expect(bcp.bancos.contains { $0.id == "bcp" })
        let netflix = BancoLogoCatalogo.buscar("netflix", en: MerchantCatalog.sortedForPicking)
        #expect(netflix.bancos.isEmpty)
        #expect(netflix.otros.contains { $0.id == "netflix" })
        let todo = BancoLogoCatalogo.buscar("a", en: MerchantCatalog.sortedForPicking)
        #expect(todo.otros.count <= BancoLogoCatalogo.techoDeOtros)
        #expect(todo.bancos.allSatisfy { BancoLogoCatalogo.esBanco($0) })
        // Sin tildes ni mayúsculas.
        #expect(BancoLogoCatalogo.buscar("CAJA RAIZ", en: MerchantCatalog.sortedForPicking).bancos
            .contains { $0.id == "cajaraiz" })
    }

    // MARK: - Valor de la fila

    @Test("La fila dice «Elegir» sin banco, el casado por el nombre, el elegido, ninguno o la foto")
    func valorFila() {
        #expect(BancoLogoCatalogo.valorFila(brandLogoID: nil, tieneFoto: false, nombre: "Préstamo personal")
                == BancoLogoText.elegir)
        #expect(BancoLogoCatalogo.valorFila(brandLogoID: nil, tieneFoto: false, nombre: "Préstamo BCP")
                == L10n.Scheduled.logoAutoNamed("BCP"))
        #expect(BancoLogoCatalogo.valorFila(brandLogoID: "interbank", tieneFoto: false, nombre: "Préstamo personal")
                == "Interbank")
        #expect(BancoLogoCatalogo.valorFila(brandLogoID: SubscriptionBrandCatalog.noneID, tieneFoto: false,
                                            nombre: "Préstamo BCP") == L10n.Scheduled.logoNone)
        #expect(BancoLogoCatalogo.valorFila(brandLogoID: SubscriptionBrandCatalog.noneID, tieneFoto: true,
                                            nombre: "Préstamo personal") == PagoLogoPropioText.yourPhoto)
    }

    @Test("Un préstamo con un banco elegido se pinta con su logo en la lista; sin logo, el icono de siempre")
    func laListaPintaElBanco() {
        #expect(PaymentLogoResolver.resolve(storedID: "chase", name: "Préstamo personal")?.id == "chase")
        #expect(PaymentLogoResolver.resolve(storedID: SubscriptionBrandCatalog.noneID, name: "Préstamo BCP") == nil)
        #expect(PaymentLogoResolver.resolve(storedID: nil, name: "Préstamo personal") == nil)
    }

    // MARK: - Cableado

    @Test("La foto del selector del banco entra por PhotoIntake")
    func fotoPorPhotoIntake() throws {
        let hoja = try codigo("Yala/App/Views/Planning/BancoLogo/BancoLogoPickerSheet.swift")
        #expect(!hoja.contains("UIImage(data:"))
        #expect(hoja.contains("PhotoIntake.image"))
    }

    @Test("El formulario y el resumen del asistente abren el selector del banco cuando es un préstamo")
    func cableado() throws {
        let formulario = try codigo("Yala/App/Views/Planning/ScheduledPaymentEditorView.swift")
        #expect(formulario.contains("BancoLogoPickerSheet("))
        #expect(formulario.contains("BancoLogoCatalogo.valorFila("))
        let asistente = try codigo("Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePasosPrestamo.swift")
        #expect(asistente.contains("BancoLogoPickerSheet("))
        #expect(asistente.contains("asistente_pago_resumen_banco"))
    }

    @Test("Los textos nuevos están en los 16 idiomas")
    func textos() throws {
        let claves = ["bancologo.titulo", "bancologo.elegir", "bancologo.sugerido", "bancologo.otros",
                      "bancologo.pieFoto", "bancologo.otrosPaises"]
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let texto = try String(contentsOf: recursos.appendingPathComponent("\(idioma)/Localizable.strings"),
                                   encoding: .utf8)
            for clave in claves {
                #expect(texto.contains("\"\(clave)\" = "), "\(idioma) no tiene \(clave)")
            }
        }
    }
}
