//
//  BotonMasTests.swift
//  YalaTests
//
//  El «+» único de la variante B (encargo «Fluidez del panel y del scroll», 2-dic-2026): mantenerlo abre un abanico de un
//  cuarto de círculo y soltar el dedo elige la opción más cercana (`BotonMasAbanico.cercana`); su tabla de textos propia
//  (`BotonMas.strings`) está completa en los 16 idiomas, porque iOS no hace el respaldo por clave con el idioma del
//  sistema (`.claude/rules/l10n.md`).
//

import CoreGraphics
import Foundation
import Testing

@testable import Yala

// MARK: - El abanico

@Suite("El «+» · soltar en el abanico elige la opción más cercana")
struct BotonMasAbanicoTests {

    static let ids = ["fab_manual", "fab_voice", "fab_image", "fab_chat"]
    static let radio: CGFloat = 104

    /// Las mismas posiciones que pinta `BotonMas`: de la izquierda (180°) hasta arriba (90°), en el orden de la hoja.
    static func posicion(_ indice: Int) -> CGSize {
        let paso = 90.0 / Double(ids.count - 1)
        let radianes = (180.0 - paso * Double(indice)) * .pi / 180
        return CGSize(width: cos(radianes) * radio, height: -sin(radianes) * radio)
    }

    static func cercana(_ dedo: CGSize) -> String? {
        BotonMasAbanico.cercana(a: dedo, de: ids, posicion: posicion, radio: radio)
    }

    @Test func sobreCadaOpcion_eligeEsaOpcion() {
        for (indice, id) in Self.ids.enumerated() {
            #expect(Self.cercana(Self.posicion(indice)) == id)
        }
    }

    @Test func aLaIzquierda_esManual_yArriba_esYalaIA() {
        #expect(Self.cercana(CGSize(width: -120, height: 4)) == "fab_manual")
        #expect(Self.cercana(CGSize(width: 2, height: -130)) == "fab_chat")
    }

    /// Soltar casi encima del «+» no elige nada: así se cancela el abanico sin lanzar una opción por error.
    @Test func cercaDelMas_noEligeNada() {
        #expect(Self.cercana(.zero) == nil)
        #expect(Self.cercana(CGSize(width: -30, height: -30)) == nil)
        #expect(Self.cercana(CGSize(width: -48, height: 0)) != nil, "pasado casi medio radio ya elige")
    }

    @Test func sinOpciones_noEligeNada() {
        #expect(BotonMasAbanico.cercana(a: CGSize(width: -104, height: 0), de: [], posicion: { _ in .zero }) == nil)
    }
}

// MARK: - Los textos

@Suite("El «+» · sus textos en los 16 idiomas")
struct BotonMasStringsParityTests {

    static let locales = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                          "pt-BR", "pt-PT", "pt", "zh-Hans"]

    private static func table(_ locale: String, file: StaticString = #filePath) throws -> [String: String] {
        let repoRoot = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = repoRoot.appending(path: "Yala/Resources/\(locale).lproj/BotonMas.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: String])
    }

    @Test(arguments: locales)
    func cadaIdioma_tieneCadaClave_conTexto(_ locale: String) throws {
        let reference = try Self.table("es-419")
        let strings = try Self.table(locale)
        #expect(Set(strings.keys) == Set(reference.keys), "\(locale): claves distintas de es-419.")
        for (key, value) in strings {
            #expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "\(locale): \(key) vacía.")
        }
    }

    /// `es` y `pt` sirven a quien habla esos idiomas fuera de sus regiones: copian a `es-419` y `pt-BR`.
    @Test func losAlias_copianSuReferencia() throws {
        #expect(try Self.table("es") == Self.table("es-419"))
        #expect(try Self.table("pt") == Self.table("pt-BR"))
    }

    /// Las variantes hablan a su manera: voseo en es-AR, «premido» de Portugal en pt-PT.
    @Test func lasVariantes_hablanASuManera() throws {
        #expect(try Self.table("es-AR")["botonMas.holdHint"]?.hasPrefix("Mantené") == true)
        #expect(try Self.table("pt-PT")["botonMas.holdHint"]?.contains("premido") == true)
    }

    /// La app empaqueta la tabla y la lee con la cadena de idioma de Yala, no con la del sistema.
    @Test(arguments: locales)
    func elBundleDeLaApp_resuelveLaTabla(_ locale: String) throws {
        let path = try #require(Bundle.main.path(forResource: locale, ofType: "lproj"), "\(locale).lproj no está.")
        let bundle = try #require(Bundle(path: path))
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: locale))
        let title = BotonMasText.string("groupTitle", resolution: resolution)
        #expect(title == (try Self.table(locale)["botonMas.groupTitle"]))
        #expect(!title.hasPrefix("botonMas."))
    }

    @Test func unaClaveQueFalta_vuelveCruda() {
        #expect(BotonMasText.string("no.existe") == "botonMas.no.existe")
    }
}
