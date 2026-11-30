//
//  DividirBoletaPersonalizadoCableadoTests.swift
//  YalaTests
//
//  Lo que el encargo del 29-nov-2026 fija en el código y en los textos de «Dividir una boleta»: «Personalizado» en vez de
//  «Por líneas», textos que no hablan solo de comida en los 16 idiomas, nada en el acento índigo en la entrada ni en la
//  revisión, y el dictado que reutiliza la transcripción de recibos sin candado Pro.
//

import Foundation
import Testing

@Suite("Dividir una boleta · Personalizado y voz: cableado y textos")
struct DividirBoletaPersonalizadoCableadoTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// El código sin comentarios, para que documentar una regla no la cumpla ni la rompa.
    private func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard let range = line.range(of: "//") else { return line }
                return line[..<range.lowerBound]
            }
            .joined(separator: "\n")
    }

    private static let languages = ["es", "es-419", "es-ES", "es-AR", "en", "en-GB", "pt", "pt-BR", "pt-PT", "fr", "de", "it",
                                    "nl", "pl", "ja", "zh-Hans"]

    private func table(_ language: String) throws -> [String: String] {
        let url = Self.root.appendingPathComponent("Yala/Resources/\(language).lproj/DividirBoleta.strings")
        let dictionary = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(language)")
        return dictionary
    }

    @Test("«Por líneas» es «Personalizado» y la frase ya no pregunta quién comió qué")
    func personalizadoYSinComida() throws {
        let es = try table("es")
        #expect(es["dividirBoleta.mode.byLines"] == "Personalizado")
        for (key, value) in es where key.hasPrefix("dividirBoleta.who.") || key.hasPrefix("dividirBoleta.review.")
            || key.hasPrefix("dividirBoleta.mode.") {
            #expect(!value.contains("Por líneas"), "\(key)")
            #expect(!value.localizedCaseInsensitiveContains("comió"), "\(key): \(value)")
        }
    }

    @Test("Los textos nuevos están en los 16 idiomas", arguments: languages)
    func textosEnTodosLosIdiomas(language: String) throws {
        let values = try table(language)
        for key in ["who.voiceButton", "voice.hint", "voice.failed", "review.whoPays", "review.whoPaysMenu",
                    "review.extrasFooter", "extra.name", "extra.percent", "extra.amount", "extra.equivalent",
                    "extra.share", "extra.value", "extra.editHint"] {
            let value = values["dividirBoleta.\(key)"]
            #expect(value?.isEmpty == false, "\(language): falta \(key)")
        }
        #expect(values["dividirBoleta.review.whoPays"]?.contains("%@") == true, "\(language)")
        #expect(values["dividirBoleta.extra.equivalent"]?.contains("%@") == true, "\(language)")
    }

    @Test("Nada en el acento índigo en la entrada, la revisión, la hoja de propina ni el dictado")
    func sinIndigo() throws {
        let steps = try read("Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift")
        let start = try #require(steps.range(of: "struct DividirBoletaWhoStep"))
        let end = try #require(steps.range(of: "struct DividirBoletaModePicker"))
        let who = codeOnly(String(steps[start.lowerBound..<end.lowerBound]))
        var sources = ["entrada": who]
        for file in ["DividirBoletaReviewStep", "DividirBoletaExtraSheet", "DividirBoletaDictation"] {
            sources[file] = codeOnly(try read("Yala/App/Views/DividirBoleta/\(file).swift"))
        }
        for (name, source) in sources {
            for accent in ["theme.accent", ".thAccent", "accentText", ".tint(.accentColor)"] {
                #expect(!source.contains(accent), "\(name) usa \(accent)")
            }
        }
    }

    @Test("El dictado reutiliza la transcripción de recibos, no abre el registro de voz y no pide Pro")
    func dictadoReutilizaSinPro() throws {
        let source = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaDictation.swift"))
        #expect(source.contains("VoiceTranscriptionService.shared.transcribe("))
        #expect(source.contains("task: .receiptTranscribe"))
        #expect(!source.contains("VoiceRecordingView("))
        // El único Pro que se lee es para elegir el texto del cupo agotado, nunca para cerrar el paso.
        #expect(!source.contains("guard FeatureGateService"))
        #expect(!source.contains("if !FeatureGateService"))
        let flow = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaFlowView.swift"))
        #expect(flow.contains("DividirBoletaDictationSheet { model.appendDictated($0) }"))
        let model = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaModel.swift"))
        #expect(model.contains("includesSaidExtras: true"), "La propina dicha tiene que entrar en «Dividir una boleta».")
    }

    @Test("Cada fila de la revisión recibe sus textos hechos y se compara: el reparto no se pide por fila")
    func revisionSinRepartoPorFila() throws {
        let source = codeOnly(try read("Yala/App/Views/DividirBoleta/DividirBoletaReviewStep.swift"))
        #expect(source.components(separatedBy: ".equatable()").count - 1 == 3)
        #expect(!source.contains("model.shareCents"), "Cada lectura de `shareCents` en una fila volvía a calcular el reparto.")
        #expect(source.contains("let calculation = model.calculation"))
    }
}
