//
//  GruposSoloCrearCuentaTests.swift
//  YalaTests / GruposSoloCrearCuenta
//
//  «Solo crear mi cuenta» (y «Crear mi primer grupo») con Google se quedaba en «Conecta tu cuenta» girando sin fin
//  (barrido de la 2.3 en el iPhone 14, 1-dic-2026). Medido con el log del teléfono: al presentarse con el proveedor
//  elegido en la vitrina, la hoja hace `onAppear` → `onDisappear` → `onAppear` en ~40 ms, y aquel `onDisappear` cancelaba
//  la tarea del inicio de sesión. Google seguía abierto, el canje con Supabase salía «Operación cancelada» y la tarea
//  terminaba en un `guard !Task.isCancelled` sin apagar el indicador.
//
//  Tres cosas fijan el arreglo: (1) un parpadeo de la hoja no cancela la tarea y un cierre de verdad sí; (2) la espera
//  tras firmar tiene techo y, vencido, la hoja sale con su error reintentable; (3) el cableado de la vista pasa por las
//  dos piezas. Las dos primeras fallaban sin el arreglo porque no existían; la tercera lee el código de la vista.
//

import Foundation
import Testing

@testable import Yala

// MARK: - (1) Quién cancela la tarea

@MainActor
@Suite("Grupos · solo crear cuenta · el parpadeo de la hoja no cancela el inicio de sesión")
struct GruposSoloCrearCuentaTaskOwnerTests {

    /// Una tarea que espera mucho y anota si la cancelaron.
    @MainActor
    private final class Probe {
        var cancelled = false
        var finished = false
    }

    private func longWork(_ probe: Probe) -> @MainActor () async -> Void {
        return {
            do {
                try await Task.sleep(for: .seconds(10))
                probe.finished = true
            } catch {
                probe.cancelled = true
            }
        }
    }

    private func pause(_ duration: Duration) async {
        do {
            try await Task.sleep(for: duration)
        } catch {
            Issue.record("la pausa del test se canceló: \(error)")
        }
    }

    @Test("desaparecer y reaparecer dentro del plazo (el parpadeo medido) deja la tarea viva")
    func blip_keepsTheTaskAlive() async {
        let owner = GroupsSignInTaskOwner(grace: .milliseconds(80))
        let probe = Probe()
        owner.appeared()
        owner.start(longWork(probe))
        // El orden medido en el iPhone 14: onDisappear a los 7 ms y onAppear a los 32 ms.
        owner.disappeared()
        owner.appeared()
        await pause(.milliseconds(300))
        #expect(owner.task != nil)
        #expect(owner.task?.isCancelled == false)
        #expect(!probe.cancelled)
        owner.cancel()
    }

    @Test("dejar de verse de verdad cancela la tarea al vencer el plazo, no antes")
    func realDisappearance_cancelsAfterTheGrace() async {
        let owner = GroupsSignInTaskOwner(grace: .milliseconds(120))
        let probe = Probe()
        owner.appeared()
        owner.start(longWork(probe))
        let task = owner.task
        owner.disappeared()
        // Dentro del plazo todavía no se decidió nada.
        #expect(task?.isCancelled == false)
        await pause(.milliseconds(400))
        #expect(task?.isCancelled == true)
        #expect(owner.task == nil)
        #expect(probe.cancelled)
        #expect(!probe.finished)
    }

    @Test("un parpadeo seguido de un cierre real cancela: el plazo cuenta desde la última desaparición")
    func blipThenRealDisappearance_cancels() async {
        let owner = GroupsSignInTaskOwner(grace: .milliseconds(80))
        let probe = Probe()
        owner.appeared()
        owner.start(longWork(probe))
        owner.disappeared()
        owner.appeared()
        await pause(.milliseconds(200))
        #expect(!probe.cancelled)
        owner.disappeared()
        await pause(.milliseconds(300))
        #expect(probe.cancelled)
    }

    @Test("«Cancelar» corta en el acto, sin esperar al plazo")
    func explicitCancel_isImmediate() async {
        let owner = GroupsSignInTaskOwner(grace: .seconds(5))
        let probe = Probe()
        owner.appeared()
        owner.start(longWork(probe))
        let task = owner.task
        owner.cancel()
        #expect(task?.isCancelled == true)
        #expect(owner.task == nil)
        await pause(.milliseconds(100))
        #expect(probe.cancelled)
    }

    @Test("arrancar otra tarea cancela la anterior")
    func start_cancelsThePrevious() async {
        let owner = GroupsSignInTaskOwner(grace: .seconds(5))
        let first = Probe()
        let second = Probe()
        owner.appeared()
        owner.start(longWork(first))
        owner.start(longWork(second))
        await pause(.milliseconds(100))
        #expect(first.cancelled)
        #expect(!second.cancelled)
        owner.cancel()
    }

    @Test("el plazo de producción está muy por encima del parpadeo medido (~40 ms) y por debajo de un segundo")
    func productionGrace_isBetweenTheBlipAndASecond() {
        #expect(GroupsSignInTaskOwner.disappearGrace >= .milliseconds(300))
        #expect(GroupsSignInTaskOwner.disappearGrace < .seconds(1))
    }
}

// MARK: - (2) El techo de la espera tras firmar

@MainActor
@Suite("Grupos · solo crear cuenta · la espera tras firmar tiene techo")
struct GruposSoloCrearCuentaCeilingTests {

    @Test("lo que vuelve antes del techo se devuelve tal cual")
    func quickWork_returnsItsValue() async {
        let value = await GroupsSignInCeiling.bounded(.seconds(5)) { 42 }
        #expect(value == 42)
    }

    @Test("lo que no vuelve devuelve nil al vencer el techo, sin esperar a que termine")
    func stuckWork_returnsNilAtTheCeiling() async {
        let start = ContinuousClock.now
        let value: Int? = await GroupsSignInCeiling.bounded(.milliseconds(150)) {
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                return -1
            }
            return 1
        }
        let elapsed = ContinuousClock.now - start
        #expect(value == nil)
        #expect(elapsed < .seconds(5))
    }

    @Test("el techo de producción da margen a una red lenta y no deja girar más de medio minuto")
    func productionCeiling_isReasonable() {
        #expect(GroupsSignInCeiling.discovery >= .seconds(10))
        #expect(GroupsSignInCeiling.discovery <= .seconds(30))
    }
}

// MARK: - (3) El cableado de la vista

@Suite("Grupos · solo crear cuenta · cableado de la hoja «Conecta tu cuenta» (source-scan)")
struct GruposSoloCrearCuentaWiringTests {

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // YalaTests/GruposSoloCrearCuenta/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz
    }

    /// El código de la vista sin comentarios de línea.
    private static func viewCode() throws -> String {
        let text = try String(
            contentsOf: repoRoot.appendingPathComponent("Yala/App/Views/Groups/GroupsSignInView.swift"),
            encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                return trimmed.hasPrefix("//") ? "" : trimmed
            }
            .joined(separator: "\n")
    }

    /// El cuerpo entre la llave que abre tras `marker` y su cierre.
    private static func block(after marker: String, in code: String) -> String? {
        guard let start = code.range(of: marker),
              let open = code[start.upperBound...].firstIndex(of: "{") else { return nil }
        var depth = 0
        var index = open
        while index < code.endIndex {
            if code[index] == "{" { depth += 1 }
            if code[index] == "}" {
                depth -= 1
                if depth == 0 { return String(code[open...index]) }
            }
            index = code.index(after: index)
        }
        return nil
    }

    @Test("el onDisappear de la hoja no cancela la tarea: se lo cuenta a quien decide con el plazo")
    func onDisappear_delegatesToTheOwner() throws {
        let code = try Self.viewCode()
        let body = try #require(Self.block(after: ".onDisappear", in: code))
        #expect(body.contains("taskOwner.disappeared()"))
        #expect(!body.contains(".cancel()"))
    }

    @Test("el onAppear avisa al dueño de la tarea antes de decidir nada")
    func onAppear_tellsTheOwnerFirst() throws {
        let code = try Self.viewCode()
        let body = try #require(Self.block(after: ".onAppear", in: code))
        let lines = body.split(separator: "\n").map(String.init).filter { !$0.isEmpty && $0 != "{" }
        #expect(lines.first == "taskOwner.appeared()")
    }

    @Test("ya no hay una tarea suelta en un @State que cualquier onDisappear pueda cancelar")
    func noLooseSignInTask() throws {
        let code = try Self.viewCode()
        #expect(!code.contains("signInTask"))
        #expect(code.contains("@State private var taskOwner = GroupsSignInTaskOwner()"))
    }

    @Test("«Cancelar» corta la tarea en el acto antes de cerrar la hoja")
    func cancelButton_cancelsBeforeDismissing() throws {
        let code = try Self.viewCode()
        let body = try #require(Self.block(after: "YalaToolbarTextButton(L10n.Common.cancel)", in: code))
        let cancel = try #require(body.range(of: "taskOwner.cancel()"))
        let dismiss = try #require(body.range(of: "dismiss()", range: cancel.upperBound..<body.endIndex))
        #expect(cancel.upperBound <= dismiss.lowerBound)
    }

    @Test("el descubrimiento solo se espera a través del techo, y con techo vencido la hoja enseña su error")
    func discovery_goesThroughTheCeiling() throws {
        let code = try Self.viewCode()
        // Una sola espera del descubrimiento, y es la que va dentro del techo.
        #expect(code.components(separatedBy: "await resolveDestination()").count - 1 == 1)
        let finish = try #require(Self.block(after: "private func discoverWithCeiling", in: code))
        #expect(finish.contains("GroupsSignInCeiling.bounded(GroupsSignInCeiling.discovery)"))
        #expect(finish.contains("await resolveDestination()"))
        #expect(finish.contains("signInFailed = true"))
        // Las dos entradas (la sesión recién firmada y la que ya estaba) pasan por ahí, cada una con su origen.
        #expect(code.components(separatedBy: "await discoverWithCeiling(origin:").count - 1 == 2)
        #expect(code.contains("guard let destino = await discoverWithCeiling(origin: .signedInHere) else { return }"))
        #expect(code.contains("guard let destino = await discoverWithCeiling(origin: .alreadyOpen) else { return }"))
    }

    @Test("reintentar con la sesión ya abierta no vuelve a firmar")
    func retryWithALiveSession_doesNotSignInAgain() throws {
        let code = try Self.viewCode()
        let start = try #require(Self.block(after: "private func startSignIn(provider: CloudSignInProvider)", in: code))
        // La sesión que ya estaba vuelve por el cinturón, antes de cualquier firma.
        let belt = try #require(start.range(of: "return resumeAlreadyOpenSession()"))
        let guardRange = try #require(start.range(of: "if signsIn {"))
        let signIn = try #require(start.range(of: "CloudAuthService.shared.signIn(with: provider)"))
        #expect(belt.upperBound <= guardRange.lowerBound)
        #expect(guardRange.upperBound <= signIn.lowerBound)
        #expect(start.contains("let signsIn = !CloudAuthService.shared.hasSession"))
    }
}
