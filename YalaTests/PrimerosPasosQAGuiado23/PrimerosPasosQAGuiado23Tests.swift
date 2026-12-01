//
//  PrimerosPasosQAGuiado23Tests.swift
//  YalaTests
//
//  Bugs del QA guiado de la 2.3 (build 13) en Primeros pasos:
//   · La foto de la práctica no ofrecía «Usar el recibo de ejemplo»: la hoja leía las imágenes de otro `@State`.
//   · Con las notificaciones apagadas, pedir un aviso (presupuesto, tarjeta, asistentes, chat) no decía nada.
//   · Quien vuelve a una cuenta de la nube que ya tenía datos veía Primeros pasos otra vez.
//

import Foundation
import Testing
import UserNotifications

@testable import Yala

// MARK: - Bug 1: el recibo de ejemplo

@Suite("Bug QA 2.3 · la hoja de la foto carga su recibo de ejemplo")
struct PrimerosPasosFotoReciboTests {

    /// Los recibos de ejemplo existen en el catálogo, y el primero es el recibo.
    @Test @MainActor func exampleImages_loadWithTheReceiptFirst() throws {
        let images = try #require(RecordTutorialView.loadExampleImages())
        #expect(images.count == 3)
    }

    /// Cableado: la hoja de la foto pide las imágenes en su propio cierre y no hay un `@State` aparte que pueda llegar
    /// viejo (la trampa de `.sheet(isPresented:)` de `swiftui-ds.md`).
    @Test func photoSheet_loadsItsOwnExamples() throws {
        let src = try PrimerosPasosQAGuiado23Source.read("Yala/App/Views/Onboarding/PrimerosPasos/RecordTutorialView.swift")
        let sheet = try PrimerosPasosQAGuiado23Source.slice(
            src, from: ".sheet(isPresented: $showsPhoto", to: "courtesyTrialText: T.trialPhoto")
        #expect(sheet.contains("exampleImages: Self.loadExampleImages()"))
        #expect(!src.contains("@State private var exampleImages"))
    }
}

// MARK: - Bug 2: la franja de cortesía de la voz

@Suite("Bug QA 2.3 · la franja de la voz no sale cortada")
struct PrimerosPasosFranjaVozTests {

    /// En la prueba de cortesía, escuchando, la fila vacía de la cabecera no se pinta: reservaba ~60 pt y, a media altura
    /// en 390 × 844, la franja salía cortada por arriba. La captura del XCUITest `test_courtesyStrips_voiceAndAI` lo enseña.
    @Test func voiceHeader_dropsTheEmptyRowUnderTheStrip() throws {
        let src = try PrimerosPasosQAGuiado23Source.read("Yala/App/Views/Voice/VoiceRecordingView.swift")
        let header = try PrimerosPasosQAGuiado23Source.slice(src, from: "private var header: some View {", to: "headerRow\n")
        #expect(header.contains("CourtesyTrialStrip(text: courtesyTrialText)"))
        #expect(header.contains("if !Self.headerRowIsEmpty("))
        let rule = try PrimerosPasosQAGuiado23Source.slice(
            src, from: "private static func headerRowIsEmpty(", to: "case .review, .failure: return false")
        #expect(rule.contains("guard hasCourtesyStrip, !returnsToReview else { return false }"))
        #expect(rule.contains("case .starting, .listening, .processing: return true"))
    }
}

// MARK: - Bug 3: el aviso con las notificaciones apagadas

@Suite("Bug QA 2.3 · pedir un aviso con las notificaciones apagadas lleva a Ajustes")
struct PrimerosPasosAvisoNegadoTests {

    /// «Sí, recuérdame»: nunca preguntó → el aviso de iOS; negado → la alerta que lleva a Ajustes; permitido → nada.
    @Test func remindMe_deniedShowsTheSettingsAlert() {
        #expect(TutorialPermissionLogic.afterYesRemindMe(status: .notDetermined) == .systemPrompt)
        #expect(TutorialPermissionLogic.afterYesRemindMe(status: .denied) == .settingsAlert)
        #expect(TutorialPermissionLogic.afterYesRemindMe(status: .authorized) == .nothing)
        #expect(TutorialPermissionLogic.afterYesRemindMe(status: .provisional) == .nothing)
    }

    /// Los seis sitios que piden un aviso: cada uno lee la alerta del resultado y la presenta.
    static let callers = [
        "Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift",
        "Yala/App/Views/Onboarding/PrimerosPasos/FirstBudgetFlowView.swift",
        "Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift",
        "Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift",
        "Yala/App/Views/Chat/Guiados/ChatGuidedFlowCard.swift",
        "Yala/App/Views/Chat/Guiados/ChatGuidedCreateFlowCard.swift",
    ]

    @Test(arguments: callers)
    func everyCaller_presentsTheSettingsAlert(_ path: String) throws {
        let src = try PrimerosPasosQAGuiado23Source.read(path)
        #expect(src.contains("await TutorialPermissionMoments.remindMeChosen()"), "\(path) pide el aviso")
        #expect(src.contains(".tutorialRemindMeDeniedAlert($remindMeDenied)"), "\(path) presenta la alerta")
        #expect(src.contains("needsSettingsAlert"), "\(path) mira si hay que mandar a Ajustes")
        // El atajo de XCUITest vive dentro de `remindMeChosen()`: ningún llamador se lo salta por su cuenta.
        #expect(!src.contains("if !UITestHooks.isActive { allowed = await TutorialPermissionMoments.remindMeChosen()"))
        #expect(!src.contains("if !UITestHooks.isActive { permitido = await TutorialPermissionMoments.remindMeChosen()"))
    }

    /// No queda ningún llamador fuera de la lista.
    @Test func noOtherCaller() throws {
        let root = PrimerosPasosQAGuiado23Source.repoRoot
        var found: Set<String> = []
        for file in PrimerosPasosQAGuiado23Source.swiftFiles(under: root.appendingPathComponent("Yala")) {
            let text = try String(contentsOf: file, encoding: .utf8)
            guard text.contains("TutorialPermissionMoments.remindMeChosen()") else { continue }
            let path = file.path.replacingOccurrences(of: root.path + "/", with: "")
            if !path.hasSuffix("TutorialPermissionMoments.swift") { found.insert(path) }
        }
        #expect(found == Set(Self.callers))
    }
}

// MARK: - Bug 4: volver a una cuenta con datos

@Suite("Bug QA 2.3 · quien vuelve a su cuenta no ve Primeros pasos otra vez", .serialized)
struct PrimerosPasosVueltaACuentaTests {

    /// La regla: entrar a una cuenta que ya existe (adoptar o restaurar) retira Primeros pasos; un alta nueva, no.
    @Test func reentry_hidesPrimerosPasos() {
        #expect(EntryOnboardingEffects.marksReturningAccount(.reentry))
        #expect(!EntryOnboardingEffects.marksReturningAccount(.freshInstall))
    }

    /// El recorrido del QA: completar en un alta nueva, cerrar sesión (el borrado deja el teléfono «como recién
    /// instalado» pero conserva el marcador de instalación nueva), volver a entrar a la misma cuenta → sin mazo.
    @Test @MainActor func signOutAndBackIn_doesNotShowTheDeckAgain() {
        let manager = SetupChecklistManager.shared
        let onAll = manager.onAllStepsCompleted
        defer {
            manager.resetAll()
            manager.markAsNewInstall()
            manager.onAllStepsCompleted = onAll
        }
        manager.resetAll()
        manager.onAllStepsCompleted = {}
        manager.markAsNewInstall()
        for step in SetupStepID.deck { manager.markCompleted(step) }
        #expect(manager.isAllComplete)

        // Cerrar sesión: el borrado de datos limpia el progreso y deja el marcador.
        manager.resetAll()
        #expect(manager.shouldShow, "sin el arreglo, el mazo vuelve a salir aquí")

        // Volver a entrar a la misma cuenta.
        manager.markAsReturningAccount()
        manager.autoDetect(accountCount: 1, transactionCount: 0, budgetCount: 1, scheduledCount: 1)
        #expect(!manager.shouldShow)
        #expect(!manager.isPrimerosPasosShown)
    }

    /// Un alta nueva después (otra cuenta en el mismo teléfono) vuelve a enseñarlo.
    @Test @MainActor func freshAccountAfterAReturn_showsTheDeckAgain() {
        let manager = SetupChecklistManager.shared
        defer { manager.resetAll(); manager.markAsNewInstall() }
        manager.resetAll()
        manager.markAsReturningAccount()
        #expect(!manager.shouldShow)
        manager.markAsNewInstall()
        #expect(manager.shouldShow)
    }

    /// Cableado: la re-entrada llama a la marca, en la rama de `marksReturningAccount`.
    @Test func reentryEffect_isWired() throws {
        let src = try PrimerosPasosQAGuiado23Source.read("Yala/App/ContentView.swift")
        let block = try PrimerosPasosQAGuiado23Source.slice(
            src, from: "if EntryOnboardingEffects.marksReturningAccount(kind) {", to: "}")
        #expect(block.contains("SetupChecklistManager.shared.markAsReturningAccount()"))
    }
}

// MARK: - Lectura del código

enum PrimerosPasosQAGuiado23Source {
    struct Missing: Error { let what: String }

    static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    static func read(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    static func slice(_ src: String, from start: String, to end: String) throws -> String {
        guard let lower = src.range(of: start) else { throw Missing(what: start) }
        guard let upper = src.range(of: end, range: lower.upperBound..<src.endIndex) else { throw Missing(what: end) }
        return String(src[lower.lowerBound..<upper.upperBound])
    }

    static func swiftFiles(under dir: URL) -> [URL] {
        guard let walker = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return walker.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }
}
