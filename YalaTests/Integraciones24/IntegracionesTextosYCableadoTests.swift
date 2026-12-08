//
//  IntegracionesTextosYCableadoTests.swift
//  YalaTests
//
//  Integraciones 2.4 (parte 1): la tabla `Integraciones24.strings` en los 16 idiomas (mismas claves, mismos marcadores,
//  ninguna frase prohibida por la voz de marca) y el cableado de Ajustes (Preferencias termina en Integraciones y las
//  cuatro filas viejas ya no están).
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct IntegracionesTextosYCableadoTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func tabla(_ idioma: String) throws -> [String: String] {
        let url = repo.appendingPathComponent("Yala/Resources/\(idioma).lproj/Integraciones24.strings")
        guard let dict = NSDictionary(contentsOf: url) as? [String: String] else {
            throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        return dict
    }

    private static func leer(_ ruta: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(ruta), encoding: .utf8)
    }

    private static func marcadores(_ texto: String) -> [String] {
        let patron = /%(\d+\$)?[@d]/
        return texto.matches(of: patron).map { String($0.output.0) }.sorted()
    }

    @Test func losDieciseisIdiomasTienenTodasLasClaves() throws {
        let base = try Self.tabla("es")
        #expect(base.count > 80)
        for locale in SupportedLocale.allCases {
            let tabla = try Self.tabla(locale.code)
            let faltan = Set(base.keys).subtracting(tabla.keys)
            #expect(faltan.isEmpty, "\(locale.code) no tiene \(faltan.sorted())")
            let sobran = Set(tabla.keys).subtracting(base.keys).filter { !$0.hasSuffix(".few") }
            #expect(sobran.isEmpty, "\(locale.code) tiene de más \(sobran.sorted())")
            for (clave, valor) in tabla where !valor.isEmpty {
                let esperado = Self.marcadores(base[clave] ?? base[clave.replacingOccurrences(of: ".few", with: ".other")] ?? "")
                #expect(Self.marcadores(valor) == esperado, "\(locale.code) \(clave): marcadores distintos")
            }
        }
    }

    @Test func elPolacoTieneSusPluralesFew() throws {
        let pl = try Self.tabla("pl")
        for base in ["chip.apps", "chip.leyendo", "app.silent"] {
            #expect(pl["integraciones24.\(base).few"] != nil, "pl sin \(base).few")
        }
    }

    @Test func elEspanolNoUsaFrasesProhibidas() throws {
        let prohibidas = ["movimiento", "me trabé", "trabe", "debes", "tienes que", "es fácil", "es simple",
                          "transacción", "divisa", "borrador"]
        for idioma in ["es", "es-419", "es-AR", "es-ES"] {
            for (clave, valor) in try Self.tabla(idioma) {
                for palabra in prohibidas {
                    #expect(!valor.lowercased().contains(palabra), "\(idioma) \(clave) usa «\(palabra)»")
                }
            }
        }
    }

    @Test func losTextosClaveDeLaRonda2() {
        #expect(L10n.Integraciones24.string("integraciones24.title", resolution: Self.espanol) == "Integraciones")
        #expect(L10n.Integraciones24.string("integraciones24.group.solo", resolution: Self.espanol) == "Se anotan solos")
        #expect(L10n.Integraciones24.string("integraciones24.problems", resolution: Self.espanol) == "¿Tienes problemas?")
        #expect(L10n.Integraciones24.string("integraciones24.lock", resolution: Self.espanol)
                == "Yala solo lee lo que le llega. No puede pagar ni mover tu dinero.")
    }

    private static var espanol: LocaleResolution {
        let bundle = Bundle.main.path(forResource: "es", ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        return LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: "es"))
    }

    // MARK: Cableado de Ajustes

    @Test func preferenciasTerminaEnIntegraciones_ySinLasCuatroFilasViejas() throws {
        let perfil = try Self.leer("Yala/App/Views/Profile/ProfileView.swift")
        let inicio = try #require(perfil.range(of: "private var preferenciasSection: some View {"))
        let fin = try #require(perfil.range(of: "private var datosSection: some View {"))
        let prefs = String(perfil[inicio.upperBound..<fin.lowerBound])
        let integraciones = try #require(prefs.range(of: "destination: .integraciones"))
        #expect(!prefs[integraciones.upperBound...].contains("profileRow("), "Integraciones es la última fila.")
        for vieja in ["destination: .siriShortcuts", "destination: .bankNotices", "destination: .bankEmail",
                      "profile_siri_shortcuts", "profile_bank_notices", "profile_bank_email"] {
            #expect(!perfil.contains(vieja), "Sigue en Ajustes: \(vieja)")
        }
        #expect(!perfil.contains("settingsLink(ProfileDestination.conectaTuIA)"), "Tu IA sigue en Ajustes.")
        #expect(perfil.contains("case .integracion(let kind):\n                IntegracionDetalleView(kind: kind)"))
    }

    @Test func laPaginaYElDetalleNoLlevanInterruptoresEnLaLista() throws {
        let pagina = try Self.leer("Yala/App/Views/Settings/Integraciones/IntegracionesView.swift")
        #expect(!pagina.contains("Toggle("), "La lista no lleva interruptores.")
        #expect(!pagina.contains("IntegracionInterruptor("), "La lista no lleva interruptores.")
        #expect(pagina.contains("NavigationLink(value: ProfileDestination.integracion(kind))"), "La fila abre su detalle.")
        let detalle = try Self.leer("Yala/App/Views/Settings/Integraciones/IntegracionDetalleView.swift")
        #expect(detalle.contains("IntegracionInterruptor("), "El interruptor vive en el detalle.")
        #expect(!detalle.contains("Binding(get:"), "Sin Binding(get:set:) en el body.")
    }
}
