//
//  ManifiestoDePrivacidadTests.swift
//  YalaTests
//
//  Lote Legal y privacidad 2.3.1 (3-dic-2026): el manifiesto de privacidad de la app declara lo mismo que la etiqueta de
//  App Store (`marketing/App Store/privacidad-2.3.md`): contenido del usuario con correos (el reenvío del correo del
//  banco, que el servidor lee con IA), fotos, audio y otro, vinculado; diagnóstico con fallos, rendimiento y otros, no
//  vinculado (Sentry con un id aleatorio de la instalación). El widget no recoge nada: no tiene red ni Sentry.
//
//  Cambiar la lista exige cambiar este test Y la etiqueta de App Store Connect, que carga Dan.
//

import Foundation
import Testing
@testable import Yala

@Suite("Legal 2.3.1 · manifiesto de privacidad")
struct ManifiestoDePrivacidadTests {

    private struct Tipo: Hashable, CustomStringConvertible {
        let nombre: String
        let vinculado: Bool
        let propositos: Set<String>
        var description: String { "\(nombre) vinculado=\(vinculado) \(propositos.sorted())" }
    }

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let funcionalidad: Set<String> = ["AppFunctionality"]

    /// Lo que la etiqueta de App Store declara, con su propósito y si va vinculado a la persona.
    private static let esperadoApp: Set<Tipo> = [
        Tipo(nombre: "Name", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "EmailAddress", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "OtherFinancialInfo", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "PhotosorVideos", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "AudioData", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "EmailsOrTextMessages", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "OtherUserContent", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "UserID", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "DeviceID", vinculado: true, propositos: ["AppFunctionality", "Analytics"]),
        Tipo(nombre: "PurchaseHistory", vinculado: true, propositos: funcionalidad),
        Tipo(nombre: "ProductInteraction", vinculado: false, propositos: ["Analytics"]),
        Tipo(nombre: "CrashData", vinculado: false, propositos: funcionalidad),
        Tipo(nombre: "PerformanceData", vinculado: false, propositos: funcionalidad),
        Tipo(nombre: "OtherDiagnosticData", vinculado: false, propositos: ["AppFunctionality", "Analytics"]),
    ]

    private static func leer(_ ruta: String) throws -> [String: Any] {
        let data = try Data(contentsOf: raiz.appendingPathComponent(ruta))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: Any])
    }

    private static func tipos(_ plist: [String: Any]) throws -> [Tipo] {
        let lista = try #require(plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        return try lista.map { item in
            let nombre = try #require(item["NSPrivacyCollectedDataType"] as? String)
            let propositos = try #require(item["NSPrivacyCollectedDataTypePurposes"] as? [String])
            #expect(item["NSPrivacyCollectedDataTypeTracking"] as? Bool == false, "\(nombre) no rastrea")
            return Tipo(
                nombre: String(nombre.dropFirst("NSPrivacyCollectedDataType".count)),
                vinculado: try #require(item["NSPrivacyCollectedDataTypeLinked"] as? Bool),
                propositos: Set(propositos.map { String($0.dropFirst("NSPrivacyCollectedDataTypePurpose".count)) }))
        }
    }

    @Test func laApp_declaraLoMismoQueLaEtiqueta() throws {
        let tipos = try Self.tipos(Self.leer("Yala/Resources/PrivacyInfo.xcprivacy"))
        #expect(tipos.count == Set(tipos).count, "un tipo repetido")
        #expect(Set(tipos) == Self.esperadoApp)
    }

    @Test func correosFallosYRendimiento_estanDeclarados() throws {
        let nombres = Set(try Self.tipos(Self.leer("Yala/Resources/PrivacyInfo.xcprivacy")).map(\.nombre))
        #expect(nombres.isSuperset(of: ["EmailsOrTextMessages", "CrashData", "PerformanceData"]))
    }

    @Test func elWidget_noRecogeNada_niRastrea() throws {
        let plist = try Self.leer("YalaWidgets/PrivacyInfo.xcprivacy")
        #expect(try Self.tipos(plist).isEmpty)
        #expect(plist["NSPrivacyTracking"] as? Bool == false)
    }

    @Test func ningunoRastrea() throws {
        #expect(try Self.leer("Yala/Resources/PrivacyInfo.xcprivacy")["NSPrivacyTracking"] as? Bool == false)
    }

    /// El que viaja dentro de la app es el mismo fichero: si el build dejara de copiarlo, la tienda no vería nada.
    @Test func elManifiestoViajaEnLaApp() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let dentro = try Self.tipos(try #require(
            PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any]))
        #expect(Set(dentro) == Self.esperadoApp)
    }
}
