//
//  PrimerGrupoTrasRelanzarTests.swift
//  YalaTests
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026).
//
//  (1) Ticket `groups-organizer-intent-is-lost-on-relaunch`: quien entraba por «Crear mi primer grupo» con una cuenta de
//      Yala completo y tenía que reabrir la app aterrizaba en el Panel; la intención vivía en memoria. Ahora queda en
//      disco (`GroupsOrganizerRelaunchIntent`) y el arranque abre Grupos con el formulario.
//  (2) Ticket `invite-neutral-gate-reopens-the-welcome-without-recomputing-readiness`: medido en el código, ya resuelto
//      desde el 13-oct (el drenaje termina re-midiendo la matriz). Se fija el cableado para que no vuelva.
//

import Foundation
import Testing
@testable import Yala

@Suite("Venía a crear su primer grupo: sobrevive al relanzamiento")
struct PrimerGrupoTrasRelanzarTests {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func conLaIntencion_elArranqueLaRetomaUnaSolaVez() {
        let d = makeIsolatedDefaults(prefix: "organizador.retoma")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        #expect(GroupsOrganizerRelaunchIntent.consume(defaults: d, now: now.addingTimeInterval(30)))
        #expect(!GroupsOrganizerRelaunchIntent.consume(defaults: d, now: now.addingTimeInterval(31)))
    }

    @Test func sinIntencion_noRetomaNada() {
        let d = makeIsolatedDefaults(prefix: "organizador.sin")
        #expect(!GroupsOrganizerRelaunchIntent.consume(defaults: d, now: now))
    }

    @Test func caducada_noRetomaYSeBorra() {
        let d = makeIsolatedDefaults(prefix: "organizador.caducada")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        let later = now.addingTimeInterval(GroupsOrganizerRelaunchIntent.lifetime + 1)
        #expect(!GroupsOrganizerRelaunchIntent.consume(defaults: d, now: later))
        #expect(d.object(forKey: GroupsOrganizerRelaunchIntent.dateKey) == nil)
    }

    @Test func elAdoptQueTerminaSinRelanzar_laRetira() {
        let d = makeIsolatedDefaults(prefix: "organizador.retira")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        GroupsOrganizerRelaunchIntent.clear(defaults: d)
        #expect(!GroupsOrganizerRelaunchIntent.consume(defaults: d, now: now))
    }

    // MARK: - Cableado

    private static var contentView: String {
        get throws {
            let root = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            let source = try String(contentsOf: root.appendingPathComponent("Yala/App/ContentView.swift"), encoding: .utf8)
            return source.split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.hasPrefix("//") }
                .joined(separator: " ")
        }
    }

    private static func body(after marker: String, length: Int, in code: String) throws -> String {
        let start = try #require(code.range(of: marker), "no está \(marker)")
        return String(code[start.upperBound...].prefix(length))
    }

    @Test func elAdoptDelOrganizador_apuntaLaIntencion() throws {
        let adopt = try Self.body(after: "private func adoptCompleteAccountFromGroups() {", length: 400, in: Self.contentView)
        #expect(adopt.contains("navigation.selectedMainTab = .groups GroupsOrganizerRelaunchIntent.record()"))
    }

    @Test func elArranque_laConsumeYAbreElFormulario() throws {
        let checks = try Self.body(after: "private func runReturningUserPostChecks() {", length: 700, in: Self.contentView)
        #expect(checks.contains(
            "if GroupsOrganizerRelaunchIntent.consume() { navigation.selectedMainTab = .groups navigation.pendingNewGroupForm = true }"))
    }

    /// H2 del barrido de 2.3.1: cerrar la entrada en el mismo proceso ya no retira la marca a secas; la consume si la
    /// persona entra en la app (lo fija `PrimerGrupoSinRelanzarTests`).
    @Test func cerrarLaEntradaEnElMismoProceso_laConsumeSiEntraEnLaApp() throws {
        let dismiss = try Self.body(after: "private func welcomeCoverDidDismiss() {", length: 900, in: Self.contentView)
        #expect(dismiss.contains("resetCloudSignInEntry()"))
        #expect(dismiss.contains("GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm("))
        #expect(!dismiss.contains("GroupsOrganizerRelaunchIntent.clear()"))
    }

    // MARK: - (2) La invitación con la bienvenida delante

    /// El manejador de la puerta del invitado reabre la bienvenida DENTRO del drenaje, y el drenaje termina re-midiendo la
    /// matriz: con la bienvenida otra vez arriba, `.contentView` queda bloqueado en esa misma vuelta y el siguiente aviso
    /// de la cola espera. Medido el 2-dic-2026 en el código: lo trajo el ticket
    /// `drained-notice-lets-the-next-intent-drain-before-the-matrix-blocks` (13-oct).
    @Test func laPuertaDelInvitado_bloqueaLaColaEnLaMismaVuelta() throws {
        let code = try Self.contentView
        let drain = try #require(code.range(of: "private func drainContentViewIntents() {"))
        let deferLine = try #require(code.range(
            of: "defer { updateContentViewReadiness() }", range: drain.upperBound..<code.endIndex))
        let gate = try #require(code.range(
            of: "case .presentGroupsInviteNeutralGate(let zone):", range: deferLine.upperBound..<code.endIndex))
        let reopen = try #require(code.range(of: "showWelcomeFlow = true", range: gate.upperBound..<code.endIndex))
        // El `defer` y el manejador viven en la misma función: nada se declara entre ellos.
        #expect(!code[deferLine.upperBound..<gate.lowerBound].contains("private func "))
        #expect(deferLine.lowerBound < gate.lowerBound && gate.lowerBound < reopen.lowerBound)
    }
}
