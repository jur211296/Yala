//
//  WidgetsOjoCerradoTests.swift
//  YalaTests
//
//  Los widgets obedecen al ojo de «Ocultar montos» (card YAL-688): la app lo copia al App Group al tocarlo y en cada foto,
//  y con él cerrado ningún widget escribe ni lee en voz alta una cifra. `YalaTests` no compila `YalaWidgets`: el lado del
//  widget se fija leyendo su fuente.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct WidgetsOjoCerradoTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// La fuente sin comentarios: una regla cumplida solo en un comentario no cuenta.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func isolated() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "test.widgetsOjo.\(UUID().uuidString)"))
    }

    // MARK: - La copia

    @Test func cerrarlo_loCopia_yAbrirlo_loDejaComoDeFabrica() throws {
        let defaults = try Self.isolated()
        let key = WidgetDataCache.amountsHiddenKey
        #expect(!WidgetDataCache.publishAmountsHidden(false, in: defaults), "abierto de fábrica no escribe nada")
        #expect(WidgetDataCache.publishAmountsHidden(true, in: defaults))
        #expect(defaults.bool(forKey: key))
        #expect(!WidgetDataCache.publishAmountsHidden(true, in: defaults), "el mismo valor no recarga los widgets")
        #expect(WidgetDataCache.publishAmountsHidden(false, in: defaults))
        #expect(defaults.object(forKey: key) == nil)
    }

    @Test func borrarLosDatos_loDejaComoDeFabrica() throws {
        let defaults = try Self.isolated()
        WidgetDataCache.publishAmountsHidden(true, in: defaults)
        WidgetDataCache.clearCache(in: defaults)
        #expect(defaults.object(forKey: WidgetDataCache.amountsHiddenKey) == nil)
    }

    @Test func laClaveEsLaMismaEnLosDosLados() throws {
        #expect(WidgetDataCache.amountsHiddenKey == "panelAmountsHidden")
        #expect(try Self.code("YalaWidgets/Services/WidgetDataService.swift")
            .contains(#"sharedDefaults?.bool(forKey: "panelAmountsHidden") ?? false"#))
    }

    @Test func tocarElOjoYGuardarLaFoto_loCopian() throws {
        let prefs = try Self.code("Yala/App/Services/AppPreferences.swift")
        let ojo = try #require(prefs.range(of: "var panelAmountsHidden: Bool = false {"))
        #expect(prefs[ojo.upperBound...].prefix(500)
            .contains("if publishesToSync { WidgetDataCache.mirrorAmountsHidden(panelAmountsHidden) }"))

        let cache = try Self.code("Yala/Services/WidgetDataCache.swift")
        let mirror = try #require(cache.range(of: "static func mirrorAmountsHidden("))
        #expect(cache[mirror.upperBound...].prefix(250).contains("WidgetCenter.shared.reloadAllTimelines()"),
                "Sin la recarga, el widget sigue enseñando la cifra hasta la próxima foto.")
        let save = try #require(cache.range(of: "private static func saveSnapshot("))
        #expect(cache[save.upperBound...].prefix(2_500).contains("publishAmountsHidden(UserDefaults.standard.bool("),
                "Quien ya lo tenía cerrado al actualizar vería sus cifras en los widgets.")
    }

    // MARK: - La máscara

    @Test func laMascaraEsLaDeLaApp() {
        #expect(WidgetInsightsLogic.amountMask == AmountPrivacy.mask)
    }

    @Test func unMontoOculto_conservaElSimbolo_yNadaMas() {
        #expect(WidgetInsightsLogic.hiddenAmount(symbol: "S/") == "S/\u{00A0}•••••")
        #expect(WidgetInsightsLogic.hiddenAmount(symbol: "USD", isEstimate: true) == "≈\u{00A0}USD\u{00A0}•••••")
        #expect(WidgetInsightsLogic.hiddenAmount(symbol: "") == "•••••")
    }

    @Test func voiceOver_diceMontoOculto_enCadaMascaraDeLaFrase() {
        let frase = "En setiembre: S/ ••••• + $ •••••"
        #expect(WidgetInsightsLogic.spokenHiddenAmounts(frase, label: "Monto oculto")
                == "En setiembre: S/ Monto oculto + $ Monto oculto")
        #expect(WidgetInsightsLogic.spokenHiddenAmounts("Te quedan S/ 120", label: "Monto oculto") == "Te quedan S/ 120")
    }

    // MARK: - Ningún widget escribe un monto por su cuenta

    /// Los únicos que tocan la cifra son la pieza de privacidad y `WidgetAmountText`, que la tapan. En los demás solo vale
    /// `WidgetAmountSplitter.shownSign` (hacia dónde apunta la flecha) y `signedText`, que mira el ojo antes.
    @Test func todoMontoPasaPorLaPiezaDePrivacidad() throws {
        let widgets = Self.root.appending(path: "YalaWidgets")
        let files = try #require(FileManager.default.enumerator(at: widgets, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 20)
        let allowed = ["WidgetAmountPrivacy.swift", "WidgetAmountText.swift"]
        for file in files where !allowed.contains(file.lastPathComponent) {
            let relative = try #require(file.path().components(separatedBy: "/YalaWidgets/").last)
            let code = try Self.code("YalaWidgets/" + relative)
            #expect(!code.contains(".accessibilityFormatted"), "\(file.lastPathComponent) escribe un monto sin mirar el ojo")
            #expect(!code.contains("compactAmount("), "\(file.lastPathComponent) escribe un monto sin mirar el ojo")
            let splits = code.components(separatedBy: "WidgetAmountSplitter.split(").count - 1
            #expect(splits == (file.lastPathComponent == "CashFlowWidget.swift" ? 1 : 0),
                    "\(file.lastPathComponent) parte un monto por su cuenta")
        }
        let flow = try Self.code("YalaWidgets/Widgets/CashFlowWidget.swift")
        let signed = try #require(flow.range(of: "func signedText("))
        let body = flow[signed.upperBound...].prefix(500)
        let guardAt = try #require(body.range(of: "guard !WidgetAmountPrivacy.isHidden"))
        let splitAt = try #require(body.range(of: "WidgetAmountSplitter.split("))
        #expect(guardAt.lowerBound < splitAt.lowerBound)
    }

    /// Una frase con monto pintada con `Text(...)` a secas se leería «viñeta, viñeta…»: va en `WidgetAmountPhrase`.
    @Test func lasFrasesConMonto_vanEnWidgetAmountPhrase() throws {
        for name in ["BalanceWidget", "ExpenseWidget", "CashFlowWidget", "BudgetsWidget", "GroupsWidget", "AccessoryWidgets"] {
            let code = try Self.code("YalaWidgets/Widgets/\(name).swift")
            let flat = code.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            for match in flat.matches(of: /(\w*)\(String\( ?format: [^{}]*?(?:perDay|previousToDate|spentOfLimit|archivedOwedLine|archivedOweLine)"/)
            where match.1 == "Text" {
                Issue.record("\(name): una frase con monto va en Text y no en WidgetAmountPhrase")
            }
            #expect(!flat.contains(" Text(GroupsWidgetText.amounts("))
            #expect(!flat.contains(" Text(WidgetAmountPrivacy.text("))
        }
        let amount = try Self.code("YalaWidgets/Views/WidgetAmountText.swift")
        #expect(amount.contains(".accessibilityLabel(isHidden ? WidgetAmountPrivacy.hiddenLabel : runs.accessibilityFormatted)"))
        #expect(amount.contains("if let decimal = runs.decimal, !isHidden"))
    }

    @Test func elTextoDeVoiceOver_estaEnTodosLosIdiomas_yEsElDeLaApp() throws {
        let resources = Self.root.appending(path: "YalaWidgets/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(languages.count == 16)
        for language in languages {
            let widget = try #require(NSDictionary(contentsOf: resources.appending(path: "\(language)/Localizable.strings")))
            let app = try #require(NSDictionary(
                contentsOf: Self.root.appending(path: "Yala/Resources/\(language)/Localizable.strings")))
            let text = try #require(widget["widget.ui.amountHidden"] as? String, "\(language) no lo tiene")
            #expect(text == app["panel.amountHidden"] as? String, "\(language) no dice lo mismo que la app")
        }
    }
}
