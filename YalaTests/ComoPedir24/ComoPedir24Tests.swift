//
//  ComoPedir24Tests.swift
//  YalaTests
//
//  «Cómo pedirle cosas a Yala IA» (tutoriales 2.4, parte 3, opción G1): qué hace tocar un ejemplo según desde dónde se
//  abre la hoja y con qué plan, la fila de la biblioteca, los textos en los 16 idiomas con la voz de marca, que los
//  ejemplos de verdad hagan lo que prometen en Yala IA, y el cableado del «?» y de la fila.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Cómo pedirle cosas a Yala IA")
struct ComoPedir24Tests {

    // MARK: - Tocar un ejemplo

    @Test("En el chat, tocar un ejemplo lo escribe en el campo; nunca lo envía")
    func chatWritesIntoTheField() {
        for pro in [true, false] {
            #expect(ComoPedir24Catalogo.alTocar(
                origen: .chat, tienePro: pro, permisoAceptado: true, presentacionVista: true) == .escribirEnElCampo)
        }
    }

    @Test("Desde la biblioteca: sin Pro, la oferta; con Pro, presentación, permiso y chat, en el orden del Panel")
    func libraryFollowsTheChatButtonOrder() {
        #expect(ComoPedir24Catalogo.alTocar(
            origen: .biblioteca, tienePro: false, permisoAceptado: true, presentacionVista: true) == .ofrecerPro)
        #expect(ComoPedir24Catalogo.alTocar(
            origen: .biblioteca, tienePro: true, permisoAceptado: false, presentacionVista: false) == .presentarYalaIA)
        #expect(ComoPedir24Catalogo.alTocar(
            origen: .biblioteca, tienePro: true, permisoAceptado: false, presentacionVista: true) == .pedirPermiso)
        #expect(ComoPedir24Catalogo.alTocar(
            origen: .biblioteca, tienePro: true, permisoAceptado: true, presentacionVista: true) == .abrirChatConElTexto)
    }

    @Test("La fila de la biblioteca deja «Pronto»: dice «Nuevo» y «Hecho» cuando los datos lo prueban")
    func libraryRowState() {
        #expect(ComoPedir24Catalogo.estadoDeLaFila(.pronto) == .nuevo)
        #expect(ComoPedir24Catalogo.estadoDeLaFila(.hecho) == .hecho)
        let conBorrador = Tutorial24Logica.estado(
            .yalaIA, datos: Tutorial24Datos(borradoresDeIA: 1), correoEsperaDesde: nil, ahora: .now)
        #expect(ComoPedir24Catalogo.estadoDeLaFila(conBorrador) == .hecho)
        let sinNada = Tutorial24Logica.estado(.yalaIA, datos: Tutorial24Datos(), correoEsperaDesde: nil, ahora: .now)
        #expect(ComoPedir24Catalogo.estadoDeLaFila(sinNada) == .nuevo)
    }

    @Test("Tres pestañas, en el orden de la maqueta, y la hoja abre en Anotar")
    func tabs() {
        #expect(ComoPedir24Pestana.allCases == [.anotar, .preguntar, .crear])
        #expect(ComoPedir24Catalogo.pestanaInicial == .anotar)
        for pestana in ComoPedir24Pestana.allCases {
            #expect(ComoPedir24Catalogo.buenos(pestana).count == 4)
            #expect(!ComoPedir24Catalogo.evita(pestana).isEmpty)
            // Todo «Mejor evita» lleva su porqué.
            #expect(ComoPedir24Catalogo.evita(pestana).allSatisfy { !($0.porQue ?? "").isEmpty })
        }
    }

    // MARK: - Los ejemplos hacen lo que prometen

    @Test("Los ejemplos de Crear abren el guiado que corresponde en Yala IA (español e inglés)")
    func createExamplesStartAGuidedFlow() {
        let esperado: [ChatGuidedKind] = [.budget, .scheduledPayment, .category, .group]
        for lang in ["es", "en"] {
            for (n, kind) in esperado.enumerated() {
                let texto = Self.valor("comoPedir24.crear.good.\(n + 1).text", lang: lang)
                #expect(ChatIntentClassifierService.guidedFlow(for: texto) == kind, "«\(texto)» (\(lang))")
            }
        }
    }

    @Test("Los ejemplos de Anotar no abren un guiado: se apuntan")
    func logExamplesAreNotGuidedFlows() {
        for lang in ["es", "en"] {
            for n in 1...4 {
                let texto = Self.valor("comoPedir24.anotar.good.\(n).text", lang: lang)
                #expect(ChatIntentClassifierService.guidedFlow(for: texto) == nil, "«\(texto)» (\(lang))")
            }
        }
    }

    @Test("Las preguntas con signo de pregunta salen por la ruta de preguntar")
    func askExamplesAreQuestions() {
        for lang in ["es", "en"] {
            for n in 1...3 {
                let texto = Self.valor("comoPedir24.preguntar.good.\(n).text", lang: lang)
                #expect(ChatIntentClassifierService.preRoute(texto) == .ask, "«\(texto)» (\(lang))")
            }
        }
    }

    // MARK: - Textos

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                                  "pt-BR", "pt-PT", "pt", "zh-Hans"]

    private static func tabla(_ lang: String) -> [String: String] {
        let url = repoRoot.appendingPathComponent("Yala/Resources/\(lang).lproj/ComoPedir24.strings")
        return (NSDictionary(contentsOf: url) as? [String: String]) ?? [:]
    }

    private static func valor(_ key: String, lang: String) -> String { tabla(lang)[key] ?? "" }

    private static var todasLasClaves: [String] {
        (L10n.ComoPedir24.clavesFijas + ComoPedir24Catalogo.clavesDeEjemplos).map { "comoPedir24.\($0)" }
    }

    @Test("Los 16 idiomas tienen todas las claves, ninguna vacía y ninguna de más")
    func parity() {
        let claves = Set(Self.todasLasClaves)
        for lang in Self.idiomas {
            let tabla = Self.tabla(lang)
            #expect(!tabla.isEmpty, "\(lang) sin tabla")
            #expect(Set(tabla.keys) == claves, "\(lang): claves distintas")
            for (key, value) in tabla {
                #expect(!value.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang) \(key) vacío")
            }
            #expect(tabla["comoPedir24.quoted"]?.contains("%@") == true, "\(lang): las comillas sin %@")
        }
    }

    @Test("Voz de marca en español: sin frases prohibidas ni «Me trabé»")
    func brandVoice() {
        let prohibidas = ["Debes", "Tienes que", "Es fácil", "Es simple", "transacción", "movimiento", "divisa",
                          "Me trabé", "trabe", "Obviamente", "Como ya sabes"]
        for lang in ["es", "es-419", "es-AR", "es-ES"] {
            for (key, value) in Self.tabla(lang) {
                for frase in prohibidas {
                    #expect(!value.localizedCaseInsensitiveContains(frase), "\(lang) \(key): «\(frase)»")
                }
            }
        }
    }

    @Test("El título de la hoja es el de su fila en la biblioteca, en cada idioma")
    func titleMatchesTheLibraryRow() {
        for lang in Self.idiomas {
            let url = Self.repoRoot.appendingPathComponent("Yala/Resources/\(lang).lproj/Tutoriales24.strings")
            let tutoriales = (NSDictionary(contentsOf: url) as? [String: String]) ?? [:]
            #expect(Self.valor("comoPedir24.title", lang: lang) == tutoriales["tutoriales24.row.yalaIA.title"], "\(lang)")
        }
    }

    // MARK: - Cableado

    private static func code(_ relative: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(relative), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test("El «?» del chat abre la hoja y escribe el ejemplo al cerrarse; la fila de la biblioteca abre la misma hoja")
    func wiring() throws {
        let chat = try Self.code("Yala/App/Views/Chat/ChatSheetView.swift")
        #expect(chat.contains("\"chat_como_pedir\""))
        #expect(chat.contains("ComoPedir24Sheet(origen: .chat"))
        #expect(chat.contains("onDismiss: writeComoPedirElegido"))
        // Escribe, no envía.
        let escribir = try #require(chat.range(of: "private func writeIntoInput"))
        #expect(!chat[escribir.lowerBound...].prefix(200).contains("sendQuestion"))
        // En la prueba de cortesía de Primeros pasos no hay «?».
        #expect(chat.contains("private var showsComoPedirButton: Bool { courtesyTrial == nil }"))

        let lista = try Self.code("Yala/App/Views/Settings/TutorialsListView.swift")
        #expect(lista.contains(".comoPedir24DesdeLaBiblioteca(isPresented: $muestraComoPedir)"))
        #expect(lista.contains("if tutorial == .yalaIA {"))
    }
}
