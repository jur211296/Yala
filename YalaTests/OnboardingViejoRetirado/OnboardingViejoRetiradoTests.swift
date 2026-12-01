//
//  OnboardingViejoRetiradoTests.swift
//  YalaTests / OnboardingViejoRetirado
//
//  Card «Retirar el onboarding de pasos viejo y no dar por hecho el paso 5 del mazo para quien ya usa Grupos»
//  (1-dic-2026). Dos mitades:
//   · El onboarding de pasos (`OnboardingView`) ya no se alcanzaba: su único uso era el recorrido `.legacyOnboarding`
//     de «Activar Yala completo», que pide una sesión privada viva, y la hoja de activación solo monta esa pantalla sin
//     sesión privada (con ella abre la vuelta). Se retiró con su lógica, sus pruebas y sus 55 textos en los 16 idiomas.
//   · El paso 5 del mazo se da por hecho para quien ya está en un grupo, al tocarlo y al volver al Panel.
//

import Foundation
import Testing

@testable import Yala

@Suite("Onboarding de pasos retirado")
struct OnboardingViejoRetiradoTests {

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func code(_ relative: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(relative), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func swiftFiles(under folder: String) -> [URL] {
        let root = repoRoot.appendingPathComponent(folder)
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        var files: [URL] = []
        while let url = enumerator?.nextObject() as? URL {
            if url.pathExtension == "swift" { files.append(url) }
        }
        return files
    }

    /// Las 55 claves que solo usaba el onboarding de pasos.
    static let retiredKeys: [String] = [
        "onboarding.accountBalanceLabel",
        "onboarding.accountCurrencyLabel",
        "onboarding.accountName.allTogether",
        "onboarding.accountNameLabel",
        "onboarding.accountNamePlaceholder",
        "onboarding.accountType.subtitle",
        "onboarding.accountType.title",
        "onboarding.accounts.single",
        "onboarding.accounts.singleDesc",
        "onboarding.balance.requiredHint",
        "onboarding.balance.subtitle",
        "onboarding.balance.title",
        "onboarding.balanceGuidedIncompleteHint",
        "onboarding.balanceManualHint",
        "onboarding.balanceManualOption",
        "onboarding.categories.viewSubs",
        "onboarding.categoriesCustom",
        "onboarding.categoriesDefault",
        "onboarding.categoriesInfo",
        "onboarding.categoriesNo",
        "onboarding.categoriesRecommended",
        "onboarding.categoriesSubtitle",
        "onboarding.categoriesTitle",
        "onboarding.categoriesYes",
        "onboarding.confirm.motivationDayToDay",
        "onboarding.confirm.motivationExpenses",
        "onboarding.confirm.motivationFullControl",
        "onboarding.confirm.title",
        "onboarding.currencyName.subtitleExpenses",
        "onboarding.currencyName.subtitleSeparate",
        "onboarding.currencyName.subtitleSingle",
        "onboarding.currencyName.titleExpenses",
        "onboarding.currencyName.titleSeparate",
        "onboarding.currencyName.titleSingle",
        "onboarding.currencyTitle",
        "onboarding.nameHint",
        "onboarding.nameLabel",
        "onboarding.namePlaceholder",
        "onboarding.privacyAIDetail",
        "onboarding.privacyAIShort",
        "onboarding.privacyIcloudShort",
        "onboarding.privacyLocalShort",
        "onboarding.privacyNoTrackingShort",
        "onboarding.privacyTitle",
        "onboarding.progress.step",
        "onboarding.purpose.changeLaterHint",
        "onboarding.purpose.control",
        "onboarding.purpose.controlDesc",
        "onboarding.purpose.expenses",
        "onboarding.purpose.expensesDesc",
        "onboarding.purpose.title",
        "onboarding.recommended",
        "onboarding.startUsingYala",
        "onboarding.welcomeSubtitle",
        "onboarding.welcomeTitle",
    ]

    // MARK: - Por qué no se alcanzaba

    /// La hoja de activación monta `FullModeActivationView` solo con la shell de solo Grupos y sin «Solo grupos» elegido
    /// (`ContentView`, `.presentFullModeActivation`). En las cuatro combinaciones del eje y la vista, eso implica que no
    /// hay sesión privada, y sin sesión privada la activación nunca abre `.legacyOnboarding`.
    @Test(arguments: [false, true], [false, true])
    func laActivacion_soloSeAbreSinSesionPrivada(hasPrivateSession: Bool, prefersGroupsOnlyView: Bool) {
        let shell = ShellModeLogic.effective(hasPrivateSession: hasPrivateSession,
                                             prefersGroupsOnlyView: prefersGroupsOnlyView)
        let isGroupsOnlyByChoice = hasPrivateSession && prefersGroupsOnlyView
        let opensActivation = shell == .groupsFocused && !isGroupsOnlyByChoice
        guard opensActivation else { return }
        #expect(!hasPrivateSession)
        for resume in [nil] + FullModeActivationResumeStore.Step.allCases.map(Optional.some) {
            for legacy in [false, true] {
                let screen = FullModeActivationFlowLogic.initialScreen(
                    isGroupsOnlySession: !hasPrivateSession, resume: resume, isLegacyMirroredInstall: legacy,
                    visibleOptions: WelcomeAccountChoiceLogic.NewOption.allCases)
                #expect(screen != .legacyOnboarding, "Con \(String(describing: resume)) y legacy \(legacy).")
            }
        }
    }

    /// El cableado que hace verdad la prueba de arriba: con sesión privada y «Solo grupos» es la vuelta; la activación,
    /// solo con la shell de solo Grupos.
    @Test func elIntentDeActivar_conSesionPrivadaAbreLaVuelta() throws {
        let content = try Self.code("Yala/App/ContentView.swift")
        let start = try #require(content.range(of: "case .presentFullModeActivation:"))
        let body = content[start.upperBound...].prefix(600)
        #expect(body.contains("if SessionState.shared.isGroupsOnlyByChoice {"))
        #expect(body.contains("beginReturnToFull()"))
        #expect(body.contains("} else if SessionState.shared.isGroupsFocusedShell {"))
        #expect(body.contains("showFullModeActivation = true"))
    }

    // MARK: - Retirado entero

    @Test func laVistaYSuLogica_yaNoExisten() {
        for path in [
            "Yala/App/Views/Onboarding/OnboardingView.swift",
            "Yala/App/Logic/OnboardingNextEnablement.swift",
            "Yala/App/Logic/OnboardingPrefillResolver.swift",
            "Yala/App/Logic/OnboardingAccountNameLogic.swift",
            "Yala/App/Logic/OnboardingTelemetryEventBuilder.swift",
        ] {
            #expect(!FileManager.default.fileExists(atPath: Self.repoRoot.appendingPathComponent(path).path), "\(path)")
        }
    }

    /// Nadie monta `OnboardingView(`: el carácter de antes no puede ser letra, dígito ni `_`, que es lo que separa la
    /// vista retirada de `GroupInviteOnboardingView(`, `YalaAIOnboardingView(` y `GroupsOnboardingView(`.
    @Test func nadieMontaElOnboardingDePasos() throws {
        let files = Self.swiftFiles(under: "Yala")
        #expect(files.count > 100, "Solo \(files.count) ficheros: ¿cambió la ruta?")
        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            var mounts = 0
            var rest = text[...]
            while let hit = rest.range(of: "OnboardingView(") {
                let before = hit.lowerBound == text.startIndex ? nil : text[text.index(before: hit.lowerBound)]
                if let c = before, c.isLetter || c.isNumber || c == "_" {} else { mounts += 1 }
                rest = text[hit.upperBound...]
            }
            #expect(mounts == 0, "\(url.lastPathComponent) monta el onboarding de pasos.")
        }
    }

    /// `.legacyOnboarding` queda como red: cierra la hoja sin montar nada.
    @Test func laRedDeLaActivacion_cierraLaHoja() throws {
        let view = try Self.code("Yala/App/Views/Groups/FullModeActivationView.swift")
        let start = try #require(view.range(of: "case .legacyOnboarding:"))
        let body = view[start.upperBound...].prefix(200)
        #expect(body.contains(".onAppear { onComplete() }"))
        #expect(!body.contains("completeFullActivation"))
    }

    /// Las 55 claves se fueron de los 16 idiomas y del catálogo de `L10n`, sin quedar a medias en ningún sitio.
    @Test func losTextosSeFueronDeLosDieciseisIdiomas() throws {
        let resources = Self.repoRoot.appendingPathComponent("Yala/Resources")
        let locales = try FileManager.default.contentsOfDirectory(atPath: resources.path)
            .filter { $0.hasSuffix(".lproj") && $0 != "Base.lproj" }
        #expect(locales.count == 16)
        for locale in locales {
            let url = resources.appendingPathComponent(locale).appendingPathComponent("Localizable.strings")
            let dict = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(locale)")
            for key in Self.retiredKeys { #expect(dict[key] == nil, "\(locale) conserva \(key)") }
        }
        let l10n = try Self.code("Yala/Utils/L10n.swift")
        for key in Self.retiredKeys { #expect(!l10n.contains("\"\(key)\""), "L10n.swift conserva \(key)") }
    }

    /// Lo que compartía con otros sigue: el modo de uso (la conversación de la bienvenida) y los nombres de los pasos
    /// en el embudo del alta.
    @Test func loCompartidoSigue() {
        #expect(OnboardingUsageMode(rawValue: "dayToDay") == .dayToDay)
        for step in OnboardingStep.allCases {
            #expect(MetricsUseFeature.onboardingStep(trackingName: step.trackingName) != nil, "\(step)")
        }
    }
}

@Suite("Paso 5 · quien ya está en un grupo")
struct Paso5ConGruposTests {

    @Test(arguments: [
        (false, 0, GroupsTutorialLogic.Entry.showTutorial),
        (true, 0, .alreadySeen),
        (false, 1, .alreadySeen),
        (false, 3, .alreadySeen),
        (true, 2, .alreadySeen),
    ])
    func entrada(seen: Bool, groups: Int, expected: GroupsTutorialLogic.Entry) {
        #expect(GroupsTutorialLogic.entry(hasShownGroupsOnboarding: seen, groupCount: groups) == expected)
    }

    private static func panel() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Yala/App/Views/Panel/PanelView.swift"), encoding: .utf8)
    }

    /// Al tocar el paso 5 el Panel le pasa los grupos en los que está, no solo la marca de la intro.
    @Test func alTocarElPaso_cuentanLosGrupos() throws {
        let panel = try Self.panel()
        #expect(panel.contains("""
            GroupsTutorialLogic.entry(hasShownGroupsOnboarding: appPreferences.hasShownGroupsOnboarding,
                                                     groupCount: setupGroupCount())
            """))
    }

    /// Al volver al Panel desde otra pestaña vuelve a mirar los pasos: la página sigue montada y el `onAppear` no corre.
    @Test func alVolverAlPanel_vuelveAMirar() throws {
        let panel = try Self.panel()
        #expect(panel.contains(".modifier(SetupStepsRedetectOnShow(isPageShown: isRootPageShown, detect: detectSetupSteps))"))
        #expect(panel.contains("content.onChange(of: isPageShown) { _, shown in redetect(shown) }"))
    }
}
