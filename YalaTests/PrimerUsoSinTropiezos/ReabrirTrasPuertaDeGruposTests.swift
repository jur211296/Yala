//
//  ReabrirTrasPuertaDeGruposTests.swift
//  YalaTests
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026). Tras entrar por «Dividir gastos con amigos» en una instalación nueva,
//  «Ya casi está» decía «Sesión cerrada», de una sesión que la persona nunca abrió. Tras la puerta de Grupos ahora dice
//  que el teléfono quedó listo para su grupo; los demás cierres siguen diciendo «Sesión cerrada».
//

import Foundation
import Testing
@testable import Yala

@Suite("Ya casi está tras la puerta de Grupos")
struct ReabrirTrasPuertaDeGruposTests {

    @Test func crearOInvitacion_dicenListoParaTuGrupo() {
        #expect(SignOutRelaunchDoneLine.kind(after: .groupsOrganizer) == .groupsReady)
        #expect(SignOutRelaunchDoneLine.kind(after: .groupsInvite) == .groupsReady)
    }

    /// El camino medido en el iPhone 14: «Dividir gastos con amigos» › Google › «Solo crear mi cuenta».
    @Test func soloCrearMiCuenta_diceListoParaEntrarATuCuenta() {
        #expect(SignOutRelaunchDoneLine.kind(after: .cloudSignInGoogleKeepingICloudAside) == .accountReady)
        #expect(SignOutRelaunchDoneLine.kind(after: .cloudSignInAppleKeepingICloudAside) == .accountReady)
    }

    @Test func elRestoDeCierres_siguenConSesionCerrada() {
        #expect(SignOutRelaunchDoneLine.kind(after: nil) == .signedOut)
        let puerta: Set<WelcomeMirrorRelaunchLogic.Destination> = [
            .groupsOrganizer, .groupsInvite, .cloudSignInAppleKeepingICloudAside, .cloudSignInGoogleKeepingICloudAside]
        for destination in WelcomeMirrorRelaunchLogic.Destination.allCases where !puerta.contains(destination) {
            #expect(SignOutRelaunchDoneLine.kind(after: destination) == .signedOut, "\(destination)")
        }
    }

    @Test func elTexto_existeEnLos16Idiomas() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let resources = root.appendingPathComponent("Yala/Resources")
        let lprojs = try FileManager.default.contentsOfDirectory(atPath: resources.path).filter { $0.hasSuffix(".lproj") }
        #expect(lprojs.count == 16)
        for lproj in lprojs {
            let url = resources.appendingPathComponent("\(lproj)/Localizable.strings")
            let table = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(lproj)")
            for key in ["l07.relaunch.doneGroupsReady", "l07.relaunch.doneAccountReady"] {
                let text = try #require(table[key], "falta \(key) en \(lproj)")
                #expect(!text.isEmpty)
            }
        }
    }

    @Test func laPantalla_eligeLaLineaPorElDestino() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: root.appendingPathComponent("Yala/App/Views/Settings/SignOutRelaunchView.swift"),
                              encoding: .utf8)
        #expect(code.contains("switch SignOutRelaunchDoneLine.kind(after: WelcomePendingDestinationStore.peek()) {"))
        #expect(code.contains("case .groupsReady: return L10n.UXL20N.relaunchDoneGroupsReady"))
        #expect(code.contains("case .accountReady: return L10n.UXL20N.relaunchDoneAccountReady"))
        #expect(code.contains("case .signedOut: return L10n.UXL20N.relaunchDoneSignedOut"))
    }
}
