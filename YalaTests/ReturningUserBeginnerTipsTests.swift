//
//  ReturningUserBeginnerTipsTests.swift
//  YalaTests
//
//  Card «Quien entra por "Ya tengo una cuenta" vuelve a ver todos los tips de principiante», decisión de Jürgen del
//  2026-10-22: si llega con datos, no los ve; si llega vacío, sí.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tips de principiante · quien vuelve con datos no los ve", .serialized)
struct ReturningUserBeginnerTipsTests {

    private func isolatedDefaults() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "ReturningUserBeginnerTipsTests.\(UUID().uuidString)"))
    }

    private let entrada = Date(timeIntervalSince1970: 1_800_000_000)

    private func movimiento(creadoEl fecha: Date, en context: ModelContext) {
        let tx = TransactionItem(date: fecha, amount: -10, currencyCode: "PEN", note: "", category: nil, account: nil,
                                 tags: [], amountInPreferredCurrency: -10)
        tx.createdAt = fecha
        context.insert(tx)
    }

    // MARK: - La regla

    @Test("Sin entrada pendiente no hay nada que decidir")
    func nothingPending() {
        #expect(ReturningUserBeginnerTips.decide(pendingSince: nil, broughtData: true, now: entrada) == .nothingPending)
    }

    @Test("Con datos traídos, los tips se dan por vistos")
    func broughtData() {
        #expect(ReturningUserBeginnerTips.decide(pendingSince: entrada, broughtData: true, now: entrada) == .markSeen)
    }

    @Test("Sin datos todavía, se espera; pasado el plazo, ve los tips como alguien nuevo")
    func waitsThenGivesUp() {
        let casiSiete = entrada.addingTimeInterval(ReturningUserBeginnerTips.patience - 1)
        let pasado = entrada.addingTimeInterval(ReturningUserBeginnerTips.patience + 1)
        #expect(ReturningUserBeginnerTips.decide(pendingSince: entrada, broughtData: false, now: casiSiete) == .keepWaiting)
        #expect(ReturningUserBeginnerTips.decide(pendingSince: entrada, broughtData: false, now: pasado) == .giveUp)
    }

    // MARK: - Contra el store

    @Test("Llegó un movimiento de antes de la entrada: todas las marcas de «visto» y la entrada resuelta")
    func settleMarksEverySeenKey() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        ReturningUserBeginnerTips.armOnReentry(now: entrada, defaults: defaults)
        movimiento(creadoEl: entrada.addingTimeInterval(-86_400 * 90), en: context)
        try context.save()

        var checklistDismissed = 0
        let decision = ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada, defaults: defaults, dismissSetupChecklist: { checklistDismissed += 1 })

        #expect(decision == .markSeen)
        // Card ds09: «Primeros pasos» se retira con los tips, una vez.
        #expect(checklistDismissed == 1)
        for key in ReturningUserBeginnerTips.seenKeys {
            #expect(defaults.bool(forKey: key), "\(key) no quedó como visto")
        }
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.pendingKey) == nil)
        #expect(defaults.bool(forKey: "guide.panel.dismissed"))
        #expect(defaults.bool(forKey: "hasSeenSettingsTour"))
    }

    @Test("Llegó vacío y la persona apunta su primer gasto: los tips siguen")
    func ownFirstExpenseDoesNotCount() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        ReturningUserBeginnerTips.armOnReentry(now: entrada, defaults: defaults)
        movimiento(creadoEl: entrada.addingTimeInterval(60), en: context)
        try context.save()

        var checklistDismissed = 0
        let decision = ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(120), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, downloadSettled: false)

        #expect(decision == .keepWaiting)
        #expect(checklistDismissed == 0)
        // Desde el segundo teléfono (tutoriales 2.4, parte 3) la guía queda APARTADA mientras se espera: no sale hasta saber
        // si la cuenta trae datos. Que vuelve si llega vacía lo fija `SegundoTelefonoGuiasTests`.
        #expect(defaults.bool(forKey: "guide.panel.dismissed"))
        #expect(defaults.stringArray(forKey: ReturningUserBeginnerTips.heldKey)?.contains("guide.panel.dismissed") == true)
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.pendingKey) != nil)
    }

    @Test("Sin entrada pendiente, nada se toca aunque haya datos (quien empieza de cero ve sus tips)")
    func freshInstallKeepsTheTips() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        movimiento(creadoEl: entrada.addingTimeInterval(-86_400), en: context)
        try context.save()

        var checklistDismissed = 0
        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada, defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }) == .nothingPending)
        #expect(checklistDismissed == 0)
        #expect(!defaults.bool(forKey: "guide.panel.dismissed"))
    }

    // MARK: - Cableado

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()

    private static func code(_ relative: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(relative), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test("La entrada por «Ya tengo una cuenta» la apunta y quien enseña tips pregunta antes")
    func wiring() throws {
        let content = try Self.code("Yala/App/ContentView.swift")
        let inicio = try #require(content.range(of: "fileprivate func completeOnboardingAsRestoreSkip() {"))
        #expect(content[inicio.upperBound...].prefix(400).contains("ReturningUserBeginnerTips.armOnReentry()"))

        #expect(try Self.code("Yala/App/AppBootstrapper.swift")
            .contains("ReturningUserBeginnerTips.settleIfPending(context: context)"))
        #expect(try Self.code("Yala/App/Views/Shared/ContextualGuideBanner.swift")
            .contains("ReturningUserBeginnerTips.settleIfPending(context: modelContext)"))
        #expect(try Self.code("Yala/App/Views/Profile/ProfileView.swift")
            .contains("ReturningUserBeginnerTips.settleIfPending(context: modelContext)"))

        // El borrado reinicia las mismas guías que esta regla marca, y suelta la entrada pendiente.
        let wipe = try Self.code("Yala/Utils/DataWipeService.swift")
        #expect(wipe.contains("for guideID in ReturningUserBeginnerTips.guideIDs"))
        #expect(wipe.contains("defaults.removeObject(forKey: ReturningUserBeginnerTips.pendingKey)"))
    }
}

// MARK: - Segundo teléfono (tutoriales 2.4, parte 3, opción S2)

@MainActor
@Suite("Segundo teléfono · las guías se deducen de los datos", .serialized)
struct SegundoTelefonoGuiasTests {

    private func isolatedDefaults() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "SegundoTelefonoGuiasTests.\(UUID().uuidString)"))
    }

    private let entrada = Date(timeIntervalSince1970: 1_800_000_000)

    private func movimiento(creadoEl fecha: Date, en context: ModelContext) {
        let tx = TransactionItem(date: fecha, amount: -10, currencyCode: "PEN", note: "", category: nil, account: nil,
                                 tags: [], amountInPreferredCurrency: -10)
        tx.createdAt = fecha
        context.insert(tx)
    }

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()

    // MARK: Todas las marcas

    @Test("Toda guía de pantalla que se cierra con «Entendido» está en las marcas (también las cuatro que faltaban)")
    func everyDismissibleGuideIsCovered() throws {
        let source = try String(
            contentsOf: Self.repoRoot.appendingPathComponent("Yala/App/Views/Shared/ContextualGuideBanner.swift"),
            encoding: .utf8)
        // Cada fábrica: `guideID: "x"` y, si es informativa, `isDismissible: false` antes del cierre de su llamada.
        let regex = try NSRegularExpression(pattern: #"guideID: "([A-Za-z]+)"([^)]*)\)"#, options: [.dotMatchesLineSeparators])
        let ns = source as NSString
        var dismissible: [String] = []
        for match in regex.matches(in: source, range: NSRange(location: 0, length: ns.length)) {
            let id = ns.substring(with: match.range(at: 1))
            let rest = ns.substring(with: match.range(at: 2))
            if !rest.contains("isDismissible: false") { dismissible.append(id) }
        }
        #expect(dismissible.count >= 15)
        for id in dismissible {
            #expect(ReturningUserBeginnerTips.guideIDs.contains(id), "La guía «\(id)» volvería a salir en el segundo teléfono")
        }
        for id in ["accountForm", "categoriesSettings", "tagsSettings", "favoritesManage"] {
            #expect(ReturningUserBeginnerTips.seenKeys.contains("guide.\(id).dismissed"))
        }
        // «Arma tu Panel» y «Tus gráficas viven en Más» son la misma guía de «días después».
        #expect(ReturningUserBeginnerTips.seenKeys.contains(LaterChartsGuideLogic.shownKey))
        // «Volver a ver las guías» devuelve las mismas.
        #expect(Set(GuiasDePantallaReinicio.claves).isSuperset(of: ReturningUserBeginnerTips.seenKeys))
    }

    // MARK: Mientras bajan los datos

    @Test("Al entrar, ninguna guía sale mientras bajan los datos; las que ya estaban vistas no se apuntan como apartadas")
    func holdsGuidesWhileDownloading() throws {
        let defaults = try isolatedDefaults()
        defaults.set(true, forKey: "guide.trends.dismissed")
        ReturningUserBeginnerTips.armOnReentry(now: entrada, defaults: defaults)

        for key in ReturningUserBeginnerTips.seenKeys {
            #expect(defaults.bool(forKey: key), "\(key) saldría mientras bajan los datos")
        }
        let held = Set(defaults.stringArray(forKey: ReturningUserBeginnerTips.heldKey) ?? [])
        #expect(!held.contains("guide.trends.dismissed"))
        #expect(held.contains("guide.panel.dismissed"))
    }

    @Test("Restauración a medias: primero no llega nada, luego llegan sus datos y las guías se quedan vistas")
    func halfRestoreThenData() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        ReturningUserBeginnerTips.armOnReentry(now: entrada, defaults: defaults)

        var checklistDismissed = 0
        let primero = ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(20), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, downloadSettled: false)
        #expect(primero == .keepWaiting)
        #expect(defaults.bool(forKey: "guide.panel.dismissed"))

        movimiento(creadoEl: entrada.addingTimeInterval(-86_400 * 200), en: context)
        try context.save()
        let despues = ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(600), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, downloadSettled: true)

        #expect(despues == .markSeen)
        #expect(checklistDismissed == 1)
        for key in ReturningUserBeginnerTips.seenKeys { #expect(defaults.bool(forKey: key)) }
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.heldKey) == nil)
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.pendingKey) == nil)
        #expect(defaults.bool(forKey: ReturningUserBeginnerTips.settledByDataKey))
    }

    @Test("Cuenta vacía: con la bajada terminada, al minuto las guías vuelven como para alguien nuevo")
    func emptyAccountGetsTheGuidesBack() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        defaults.set(true, forKey: "guide.trends.dismissed")
        ReturningUserBeginnerTips.armOnReentry(now: entrada, defaults: defaults)

        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(30), defaults: defaults,
            dismissSetupChecklist: {}, downloadSettled: true) == .keepWaiting)
        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(ReturningUserBeginnerTips.emptyAccountHold + 1),
            defaults: defaults, dismissSetupChecklist: {}, downloadSettled: true) == .giveUp)

        #expect(!defaults.bool(forKey: "guide.panel.dismissed"))
        #expect(!defaults.bool(forKey: LaterChartsGuideLogic.shownKey))
        // La que ya había cerrado antes de entrar sigue cerrada.
        #expect(defaults.bool(forKey: "guide.trends.dismissed"))
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.pendingKey) == nil)
        #expect(defaults.object(forKey: ReturningUserBeginnerTips.heldKey) == nil)
    }

    @Test("Sin la bajada terminada, una cuenta vacía sigue esperando hasta el plazo de 7 días")
    func waitsUntilPatienceWithoutSettledDownload() {
        let casiSiete = entrada.addingTimeInterval(ReturningUserBeginnerTips.patience - 1)
        #expect(ReturningUserBeginnerTips.decide(
            pendingSince: entrada, broughtData: false, now: casiSiete, downloadSettled: false) == .keepWaiting)
        #expect(ReturningUserBeginnerTips.decide(
            pendingSince: entrada, broughtData: false, now: entrada.addingTimeInterval(59), downloadSettled: true)
            == .keepWaiting)
        #expect(ReturningUserBeginnerTips.decide(
            pendingSince: entrada, broughtData: false, now: entrada.addingTimeInterval(60), downloadSettled: true)
            == .giveUp)
    }

    // MARK: El camino del 13-nov (restaurar por las tres preguntas)

    @Test("Instalación nueva con registros creados antes del primer arranque aquí: vinieron de otro teléfono")
    func restoredThroughTheQuestions() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        defaults.set(entrada, forKey: ReturningUserBeginnerTips.firstLaunchKey)
        movimiento(creadoEl: entrada.addingTimeInterval(-86_400 * 30), en: context)
        try context.save()

        var checklistDismissed = 0
        let decision = ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(300), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, isFreshInstall: true)

        #expect(decision == .markSeen)
        #expect(checklistDismissed == 1)
        for key in ReturningUserBeginnerTips.seenKeys { #expect(defaults.bool(forKey: key)) }
        #expect(defaults.bool(forKey: ReturningUserBeginnerTips.settledByDataKey))

        // «Volver a ver las guías» las devuelve de verdad: no se vuelve a deducir.
        GuiasDePantallaReinicio.volverAVer(defaults: defaults)
        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(400), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, isFreshInstall: true) == .nothingPending)
        #expect(!defaults.bool(forKey: "guide.panel.dismissed"))
        #expect(checklistDismissed == 1)
    }

    @Test("Alguien nuevo de verdad: sus registros son de después del primer arranque y ve sus guías")
    func genuinelyNewUserKeepsTheGuides() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        defaults.set(entrada, forKey: ReturningUserBeginnerTips.firstLaunchKey)
        movimiento(creadoEl: entrada.addingTimeInterval(120), en: context)
        // Un reloj algo movido no basta para darlo por traído (margen de una hora).
        movimiento(creadoEl: entrada.addingTimeInterval(-600), en: context)
        try context.save()

        var checklistDismissed = 0
        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada.addingTimeInterval(300), defaults: defaults,
            dismissSetupChecklist: { checklistDismissed += 1 }, isFreshInstall: true) == .nothingPending)
        #expect(checklistDismissed == 0)
        #expect(!defaults.bool(forKey: "guide.panel.dismissed"))
    }

    @Test("Quien venía de antes de 2.3 no es instalación nueva: la deducción no le toca nada")
    func legacyInstallIsLeftAlone() throws {
        let context = try makeTestContext()
        let defaults = try isolatedDefaults()
        defaults.set(entrada, forKey: ReturningUserBeginnerTips.firstLaunchKey)
        movimiento(creadoEl: entrada.addingTimeInterval(-86_400 * 300), en: context)
        try context.save()

        #expect(ReturningUserBeginnerTips.settleIfPending(
            context: context, now: entrada, defaults: defaults, dismissSetupChecklist: {}, isFreshInstall: false)
            == .nothingPending)
        #expect(!defaults.bool(forKey: "guide.panel.dismissed"))
    }
}
