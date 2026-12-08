//
//  IntegracionGuiaTextosTests.swift
//  YalaTests
//
//  Integraciones 2.4, parte 2: los textos de las guías en los 16 idiomas (mismas claves, mismos marcadores, cada paso con
//  su título y su texto), la voz de marca en español (sin «Me trabé», sin «movimiento» salvo el nombre exacto de la
//  acción de Atajos), los dos nombres de iOS corregidos y el cableado: las pantallas viejas abren la guía nueva.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct IntegracionGuiaTextosTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func tabla(_ idioma: String) throws -> [String: String] {
        let url = repo.appendingPathComponent("Yala/Resources/\(idioma).lproj/IntegracionesGuias24.strings")
        guard let dict = NSDictionary(contentsOf: url) as? [String: String] else {
            throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        return dict
    }

    private static func leer(_ ruta: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(ruta), encoding: .utf8)
    }

    private static func marcadores(_ texto: String) -> [String] {
        texto.matches(of: /%(\d+\$)?[@d]/).map { String($0.output.0) }.sorted()
    }

    static var espanol: LocaleResolution {
        let bundle = Bundle.main.path(forResource: "es", ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        return LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: "es"))
    }

    /// Todas las variantes de pasos: cada guía con cada correo y cada IA, en los dos sistemas.
    private static var todosLosPasos: [IntegracionGuiaPaso] {
        var pasos: [IntegracionGuiaPaso] = []
        for guia in IntegracionGuiaID.allCases {
            for correo in BankEmailProvider.allCases {
                for ia in ConectaTuIALogic.Provider.allCases {
                    var eleccion = IntegracionGuiaEleccionHecha()
                    eleccion.correo = correo
                    eleccion.ia = ia
                    pasos += IntegracionGuiaCatalogo.pasos(guia, eleccion: eleccion, sistema: .ios27)
                }
            }
        }
        return pasos.filter { !$0.esEscucha }
    }

    @Test func losDieciseisIdiomasTienenTodasLasClaves() throws {
        let base = try Self.tabla("es")
        #expect(base.count > 100)
        for locale in SupportedLocale.allCases {
            let tabla = try Self.tabla(locale.code)
            let faltan = Set(base.keys).subtracting(tabla.keys)
            #expect(faltan.isEmpty, "\(locale.code) no tiene \(faltan.sorted())")
            #expect(Set(tabla.keys).subtracting(base.keys).isEmpty, "\(locale.code) tiene claves de más")
            for (clave, valor) in tabla {
                #expect(!valor.isEmpty, "\(locale.code) \(clave) vacío")
                #expect(Self.marcadores(valor) == Self.marcadores(base[clave] ?? ""), "\(locale.code) \(clave): marcadores")
            }
        }
    }

    @Test func cadaPasoTieneTituloYTexto() throws {
        let base = try Self.tabla("es")
        for paso in Self.todosLosPasos {
            let clave = L10n.IntegracionesGuias24.clave(paso)
            #expect(base["integracionesGuia.paso.\(clave).titulo"] != nil, "\(paso.id) sin título")
            // En iOS 26 dos cuerpos salen de los textos de Atajos de siempre; en iOS 27, de esta tabla.
            #expect(base["integracionesGuia.paso.\(clave).cuerpo"] != nil, "\(paso.id) sin texto")
        }
    }

    @Test func elEspanolSigueLaVozDeMarca() throws {
        let prohibidas = ["me trabé", "trabe", "debes", "tienes que", "es fácil", "es simple", "transacción", "divisa",
                          "borrador"]
        // El nombre exacto de la acción de Atajos lleva «movimiento» y no se cambia (decisión 16 de la ronda 2).
        let accion = "Registrar movimiento desde texto"
        for idioma in ["es", "es-419", "es-AR", "es-ES"] {
            for (clave, valor) in try Self.tabla(idioma) {
                let texto = valor.replacingOccurrences(of: accion, with: "").lowercased()
                for palabra in prohibidas + ["movimiento"] {
                    #expect(!texto.contains(palabra), "\(idioma) \(clave) usa «\(palabra)»")
                }
            }
        }
    }

    @Test func losNombresDeIOSCorregidos() throws {
        let es = try Self.tabla("es")
        #expect(es["integracionesGuia.paso.avisos.previsualizacion.cuerpo"]?.contains("«Previsualización»") == true)
        #expect(es["integracionesGuia.paso.applePay.cartera.titulo"] == "Elige «Cartera»")
        for (clave, valor) in es {
            #expect(!valor.contains("Mostrar vista previa") && !valor.contains("Wallet"), "\(clave)")
        }
    }

    @Test func losTextosClaveDeLaRonda2() {
        let s = { (clave: String) in L10n.IntegracionesGuias24.string("integracionesGuia.\(clave)", resolution: Self.espanol) }
        #expect(s("back") == "Atrás" && s("next") == "Siguiente" && s("exit") == "Salir")
        #expect(s("listen.title") == "Esperando tu primer gasto")
        #expect(s("arrived.title") == "¡Tu primer gasto llegó solo!")
        #expect(s("listen.later") == "Lo pruebo después")
        #expect(s("exit.hint") == "Guardamos tu avance. Cuando vuelvas, sigues aquí.")
        #expect(s("fac.copyYala") == "Copiar «Yala»" && s("fac.sendLink") == "Mandarme el enlace")
        #expect(s("paso.avisos.app.titulo") == "¿De qué app quieres leer los avisos?")
    }

    // MARK: - Cableado

    /// Las pantallas viejas de cada guía abren la nueva; «¿Tienes problemas?» es la hoja de la parte 1.
    @Test func lasPantallasViejasAbrenLaGuiaNueva() throws {
        let entradas = [
            ("Yala/App/Views/Settings/AtajoBanco/BankNoticesView.swift", "IntegracionGuiaView(.avisos)"),
            ("Yala/App/Views/Settings/ApplePayAutomationGuideView.swift", "IntegracionGuiaView(.applePay)"),
            ("Yala/App/Views/Settings/BankEmailForwardingView.swift", "IntegracionGuiaView(.correos)"),
            ("Yala/App/Views/Settings/ConectaTuIA/ConectaTuIAView.swift", "IntegracionGuiaView(.ia"),
            ("Yala/App/Views/Settings/SiriShortcutsView.swift", "IntegracionGuiaView(.siri)"),
            ("Yala/App/Views/Settings/AtajoBanco/BankNoticeBankView.swift", "IntegracionGuiaView(.avisos, eleccion:"),
            ("Yala/App/Views/Settings/TutorialsListView.swift", "IntegracionGuiaView(guia)"),
        ]
        for (ruta, llamada) in entradas {
            #expect(try Self.leer(ruta).contains(llamada), "\(ruta) no abre la guía nueva")
        }
        let guia = try Self.leer("Yala/App/Views/Settings/IntegracionesGuia/IntegracionGuiaView.swift")
        #expect(guia.contains("IntegracionProblemasSheet(kind:"))
        #expect(!guia.contains("YalaStepGuide("), "Un paso por pantalla, no la lista con hilo")
        let ayudas = try Self.leer("Yala/App/Views/Settings/IntegracionesGuia/IntegracionGuiaPasoView.swift")
        #expect(ayudas.contains("ShareLink(item:"), "«Mandarme el enlace» es la hoja de compartir")
        #expect(!ayudas.contains("Me trabé") && !guia.contains("StepGuide.stuck"))
    }

    /// `DesignSystem/StepGuide.swift` no se toca (lo usan los tutoriales): la guía nueva solo usa su almacén.
    @Test func laGuiaUsaElMismoAlmacenDeAvance() throws {
        let progreso = try Self.leer("Yala/App/Logic/IntegracionesGuia/IntegracionGuiaProgreso.swift")
        #expect(progreso.contains("StepGuideProgressStore.key("))
    }
}
