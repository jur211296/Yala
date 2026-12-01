//
//  ActivarParteConversacionTests.swift
//  YalaTests / ActivarParteQAGuiado23
//
//  Card «Activar la parte personal desde una cuenta de solo Grupos usa el onboarding viejo de 4 pasos, no la bienvenida
//  2.3» (30-nov-2026). La activación monta la conversación de la bienvenida (Y23-04) y no el onboarding de pasos; el
//  guardado de la conversación se lo entrega a la activación, que lo corre en su orden (la promoción a la nube va
//  antes de escribir nada personal); y una activación nueva termina en la llegada con el mazo de Primeros pasos (Y23-05).
//

import Foundation
import Testing
@testable import Yala

@Suite("Activar la parte personal · la lógica de la conversación")
struct ActivarParteConversacionLogicTests {

    private let summary = ICloudAccountSummary(
        userName: "Lucía del iCloud", accountsCount: 1, transactionsCount: 3, budgetsCount: 0, groupsCount: 0,
        primaryCurrencyCode: "EUR", categoriesCount: 2)

    @Test("solo la cuenta en la nube vive en la cuenta de Yala")
    func livesInYalaAccount_onlyTheCloud() {
        #expect(FullModeActivationFlowLogic.livesInYalaAccount(.freshCloud))
        #expect(!FullModeActivationFlowLogic.livesInYalaAccount(.freshPrivate))
        #expect(!FullModeActivationFlowLogic.livesInYalaAccount(.restored(summary)))
    }

    @Test("el nombre del proveedor gana; sin él, el de Grupos en una activación nueva")
    func proposedName_providerFirst_thenGroups() {
        #expect(FullModeActivationFlowLogic.proposedName(
            source: .freshPrivate, providerName: "Ana García", groupsName: "Anita") == "Ana García")
        #expect(FullModeActivationFlowLogic.proposedName(
            source: .freshPrivate, providerName: nil, groupsName: "Anita") == "Anita")
        #expect(FullModeActivationFlowLogic.proposedName(
            source: .freshCloud, providerName: nil, groupsName: "Anita") == "Anita")
    }

    /// Tras restaurar, la conversación pregunta todo (decisión del 13-nov): ni el nombre recordado se propone.
    @Test("tras restaurar no se propone el nombre de otra fuente que el proveedor")
    func proposedName_restored_onlyTheProvider() {
        #expect(FullModeActivationFlowLogic.proposedName(
            source: .restored(summary), providerName: nil, groupsName: "Anita") == nil)
        #expect(FullModeActivationFlowLogic.proposedName(
            source: .restored(summary), providerName: "Ana García", groupsName: "Anita") == "Ana García")
    }

    @Test("el mazo sale tras una activación nueva, no tras restaurar ni sin onboarding")
    func opensPrimerosPasos_onlyFresh() {
        #expect(FullModeActivationFlowLogic.opensPrimerosPasos(.freshPrivate))
        #expect(FullModeActivationFlowLogic.opensPrimerosPasos(.freshCloud))
        #expect(!FullModeActivationFlowLogic.opensPrimerosPasos(.restored(summary)))
        #expect(!FullModeActivationFlowLogic.opensPrimerosPasos(nil))
    }

    @Test("el guardado de la activación no cuenta como alta nueva")
    func fullActivation_isNotASignUp() {
        #expect(!MetricsUseFeature.closesSignUp(mode: OnboardingFlowMode.fullActivation.rawValue))
        #expect(MetricsUseFeature.closesSignUp(mode: OnboardingFlowMode.initial.rawValue))
    }
}

@Suite("Activar la parte personal · cableado")
struct ActivarParteConversacionWiringTests {

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    /// El fichero sin las líneas de comentario entero: un docblock que nombre la llamada no puede cumplir el test.
    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
        #expect(!text.isEmpty, "el escáner no pudo leer `\(path)`")
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func body(of marker: String, in source: String) throws -> String {
        let start = try #require(source.range(of: marker), "no se encontró `\(marker)`")
        let open = try #require(source[start.lowerBound...].firstIndex(of: "{"))
        var depth = 0
        var index = open
        while index < source.endIndex {
            if source[index] == "{" { depth += 1 }
            if source[index] == "}" {
                depth -= 1
                if depth == 0 { return String(source[open...index]) }
            }
            index = source.index(after: index)
        }
        Issue.record("bloque sin cerrar tras `\(marker)`")
        return ""
    }

    private static func expectOrder(_ first: String, before second: String, in text: String, _ why: String) throws {
        let a = try #require(text.range(of: first), "no se encontró `\(first)`")
        let b = try #require(text.range(of: second), "no se encontró `\(second)`")
        #expect(a.lowerBound < b.lowerBound, "\(why)")
    }

    private static let activation = "Yala/App/Views/Groups/FullModeActivationView.swift"
    private static let conversation = "Yala/App/Views/Onboarding/WelcomeConversationView.swift"

    @Test("el onboarding de la activación es la conversación, con su guardado en manos de la activación")
    func activationMountsTheConversation() throws {
        let onboarding = try Self.body(of: "private func onboarding(_ source:", in: try Self.code(Self.activation))
        #expect(onboarding.contains("WelcomeConversationView("))
        #expect(!onboarding.contains("OnboardingView("))
        #expect(onboarding.contains("registrationMode: .fullActivation"))
        #expect(onboarding.contains("onCancel: { cancelActivation() }"))
        #expect(onboarding.contains("beforeCommit: { commit in onboardingFinished(source: source, commit: commit) }"))
        #expect(onboarding.contains("livesInYalaAccount: FullModeActivationFlowLogic.livesInYalaAccount(source)"))
    }

    /// Sin entregar el guardado, la conversación escribiría lo personal ANTES de que la activación promocione la cuenta
    /// a la nube: lo que la decisión de Jürgen prohíbe («si abandona a mitad, sigue siendo solo-grupos»).
    @Test("la conversación entrega su guardado si se lo piden, y si no lo hace ella")
    func conversationHandsItsCommit() throws {
        let complete = try Self.body(of: "private func complete() {", in: try Self.code(Self.conversation))
        #expect(complete.contains("if let beforeCommit { beforeCommit(commit) } else { commit() }"))
        #expect(complete.contains("mode: mode"))
        let commit = try Self.body(of: "static func commit(", in: try Self.code(Self.conversation))
        #expect(commit.contains("MetricsService.localRegistrationCompleted(mode: mode.rawValue)"))
        #expect(!commit.contains("OnboardingFlowMode.initial.rawValue"))
    }

    @Test("el embudo del alta no cuenta los pasos de una activación")
    func conversationFunnel_skipsTheActivation() throws {
        let record = try Self.body(of: "private func recordStepReached(", in: try Self.code(Self.conversation))
        try Self.expectOrder("MetricsUseFeature.closesSignUp(mode: registrationMode.rawValue)",
                             before: "MetricsService.used(feature)", in: record, "el filtro va antes de contar")
    }

    /// Las marcas del mazo van antes de pasar a la app: el Panel decide si enseña Primeros pasos al aparecer.
    @Test("una activación nueva marca la instalación para Primeros pasos antes de entrar al Panel")
    func completion_marksTheDeckBeforeThePanel() throws {
        let complete = try Self.body(of: "private func completeFullActivation() {", in: try Self.code(Self.activation))
        let gate = "if FullModeActivationFlowLogic.opensPrimerosPasos(pendingSource) {"
        let block = try Self.body(of: gate, in: complete)
        #expect(block.contains("SetupChecklistManager.shared.markAsNewInstall()"))
        #expect(block.contains("TabBarDefaultsMigration.markStartedWithWelcome23()"))
        try Self.expectOrder(gate, before: "navigation.selectMainTab(.panel)", in: complete,
                             "con el Panel ya elegido, el mazo se decidiría sin la marca")
    }

    /// Guardar la barra por defecto en la misma vuelta que el eje cerraba la app con la barra de antes de 2.3 guardada
    /// (`_UITabModel _setSelectedItem`, medido en `ActivarParteConversacionUITests`): la escritura va aplazada, después
    /// de encender el eje y tras la espera.
    @Test("la barra por defecto se guarda después de que la shell pase a completa, no en la misma vuelta")
    func completion_savesTheTabBarAfterTheShellFlips() throws {
        let complete = try Self.body(of: "private func completeFullActivation() {", in: try Self.code(Self.activation))
        let deferred = try Self.body(of: "Task { @MainActor in", in: complete)
        try Self.expectOrder("await FullModeActivationTabBarReset.afterShellSettles()",
                             before: "TabBarConfiguration.default.toJSON()", in: deferred, "primero la espera")
        try Self.expectOrder("sessionState.hasPrivateSession = true", before: "Task { @MainActor in", in: complete,
                             "la espera cuenta desde el eje")
        let outside = complete.replacingOccurrences(of: deferred, with: "")
        #expect(!outside.contains("TabBarConfiguration.default.toJSON()"), "la barra se guarda también en la misma vuelta")
        #expect(FullModeActivationTabBarReset.settleDelay > .zero)
    }
}
