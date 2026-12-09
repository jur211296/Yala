//
//  PrimerGrupoSinRelanzarTests.swift
//  YalaTests
//
//  H2 del barrido de 2.3.1 (card `tablero-crear-mi-primer-grupo-con-una-cuenta-com-raqp`). Quien entraba por «Crear mi
//  primer grupo» con una cuenta de Yala completo veía el formulario solo si la app se relanzaba: si el adopt terminaba en
//  el mismo proceso, el cierre de la entrada a la cuenta retiraba la marca y la persona quedaba en Compartido sin
//  formulario. Ahora la consume si entra en la app, y la marca sigue caducando.
//

import Foundation
import Testing
@testable import Yala

@Suite("Venía a crear su primer grupo: también sin relanzar")
struct PrimerGrupoSinRelanzarTests {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func entraEnLaAppSinRelanzar_abreElFormularioUnaSolaVez() {
        let d = makeIsolatedDefaults(prefix: "organizador.sinRelanzar")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        #expect(GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(
            entersApp: true, defaults: d, now: now.addingTimeInterval(90)))
        // Consumida: ni un segundo cierre ni el arranque siguiente vuelven a abrirlo.
        #expect(!GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(
            entersApp: true, defaults: d, now: now.addingTimeInterval(91)))
        #expect(!GroupsOrganizerRelaunchIntent.consume(defaults: d, now: now.addingTimeInterval(92)))
    }

    @Test func abandonaLaEntrada_noAbreNadaYLaRetira() {
        let d = makeIsolatedDefaults(prefix: "organizador.abandona")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        #expect(!GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(entersApp: false, defaults: d, now: now))
        #expect(d.object(forKey: GroupsOrganizerRelaunchIntent.dateKey) == nil)
    }

    @Test func marcaCaducada_noReabreElFormularioDiasDespues() {
        let d = makeIsolatedDefaults(prefix: "organizador.caduca")
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)
        let dosDiasDespues = now.addingTimeInterval(2 * 24 * 3600)
        #expect(!GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(entersApp: true, defaults: d, now: dosDiasDespues))
        #expect(d.object(forKey: GroupsOrganizerRelaunchIntent.dateKey) == nil)
    }

    @Test func sinMarca_entrarNoAbreNada() {
        let d = makeIsolatedDefaults(prefix: "organizador.sinMarca")
        #expect(!GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm(entersApp: true, defaults: d, now: now))
    }

    // MARK: - Cableado del arranque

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

    /// El cierre de la entrada a la cuenta abre Grupos con el formulario cuando la marca se consume, y solo cuenta como
    /// «entra en la app» con el onboarding completo en disco y ninguna otra pantalla de la bienvenida pedida.
    @Test func elCierreDeLaEntrada_abreGruposConElFormulario() throws {
        let code = try Self.contentView
        let start = try #require(code.range(of: "private func welcomeCoverDidDismiss() {"))
        let dismiss = String(code[start.upperBound...].prefix(900))
        #expect(dismiss.contains(
            "if GroupsOrganizerIntentOnCoverDismiss.opensNewGroupForm( entersApp: onboardingCompletedAtDismiss && "
            + "!showOnboarding && !showWelcomeFlow && !showGroupInviteOnboarding) { navigation.selectedMainTab = .groups "
            + "navigation.pendingNewGroupForm = true }"))
        #expect(dismiss.contains(
            "let onboardingCompletedAtDismiss = UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)"))
    }

    /// El camino con relanzamiento sigue igual: el arranque la consume y abre el formulario.
    @Test func elArranqueTrasRelanzar_sigueConsumiendola() throws {
        let code = try Self.contentView
        let start = try #require(code.range(of: "private func runReturningUserPostChecks() {"))
        let checks = String(code[start.upperBound...].prefix(700))
        #expect(checks.contains(
            "if GroupsOrganizerRelaunchIntent.consume() { navigation.selectedMainTab = .groups navigation.pendingNewGroupForm = true }"))
    }
}
