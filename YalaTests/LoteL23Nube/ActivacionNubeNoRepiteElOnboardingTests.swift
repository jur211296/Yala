//
//  ActivacionNubeNoRepiteElOnboardingTests.swift
//  YalaTests / LoteL23Nube
//
//  Card «Si la app se cierra justo después de guardar el onboarding de la nube, repetir la activación puede duplicar cuentas
//  y categorías» (ticket `claim-replay-after-a-kill-mid-commit-can-duplicate-the-onboarding`).
//
//  El plan de la nube guarda [P] (cuentas, categorías…) y el motor lo sube después. Con un cierre forzado entre medias, el
//  servidor ve la cuenta vacía y el reintento del mismo teléfono recibe `created`: el plan guardaba [P] otra vez, con
//  identidades nuevas. Ahora una marca durable por cuenta salta ese paso en el reintento.
//
//  La pantalla no se monta en un unit test: la decisión es pura y el cableado se fija por source-scan (molde de
//  `BornCloudRelaunchZeroTests`). Mutantes: `skipsPersistOnboarding` devolviendo siempre `false` tumba el primer caso;
//  quitar el `if … skipsPersistOnboarding` del paso (o la escritura de la marca tras `pendingCommit?()`) tumba el scan.
//

import Foundation
import Testing

@testable import Yala

@Suite("L23 · el reintento de la activación en la nube no guarda dos veces el onboarding", .serialized)
struct ActivacionNubeNoRepiteElOnboardingTests {

    private typealias L = FullModeActivationFlowLogic

    @Test func reintentoDeLaMismaCuenta_saltaElGuardado() {
        #expect(L.skipsPersistOnboarding(source: .freshCloud, markedAccount: "hash-a", currentAccount: "hash-a", storeHasOwnAccounts: true))
    }

    @Test func otraCuenta_sinMarca_oRamaPrivada_guardanComoSiempre() {
        #expect(!L.skipsPersistOnboarding(source: .freshCloud, markedAccount: "hash-a", currentAccount: "hash-b", storeHasOwnAccounts: true))
        #expect(!L.skipsPersistOnboarding(source: .freshCloud, markedAccount: nil, currentAccount: "hash-a", storeHasOwnAccounts: true))
        #expect(!L.skipsPersistOnboarding(source: .freshCloud, markedAccount: "hash-a", currentAccount: nil, storeHasOwnAccounts: true))
        // Con la marca puesta pero sin nada de [P] en el teléfono (un guardado que falló, un borrado de lo local), se guarda.
        #expect(!L.skipsPersistOnboarding(source: .freshCloud, markedAccount: "hash-a", currentAccount: "hash-a",
                                          storeHasOwnAccounts: false))
        #expect(!L.skipsPersistOnboarding(source: .freshPrivate, markedAccount: "hash-a", currentAccount: "hash-a", storeHasOwnAccounts: true))
    }

    @Test func laMarcaSobreviveYSeRetira() {
        let defaults = makeIsolatedDefaults()
        #expect(L.CloudOnboardingPersistedMark.read(defaults) == nil)
        L.CloudOnboardingPersistedMark.write(account: "hash-a", defaults)
        #expect(L.CloudOnboardingPersistedMark.read(defaults) == "hash-a")
        L.CloudOnboardingPersistedMark.clear(defaults)
        #expect(L.CloudOnboardingPersistedMark.read(defaults) == nil)
    }

    /// El cableado de la pantalla: el paso consulta la marca ANTES de `pendingCommit?()`, la escribe DESPUÉS solo en la rama
    /// de la nube, y `completeFullActivation` la retira.
    @Test func cableadoDeLaPantalla() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("Yala/App/Views/Groups/FullModeActivationView.swift"),
                                encoding: .utf8)
        let step = try #require(source.range(of: "case .persistOnboarding:"))
        let tail = String(source[step.upperBound...].prefix(1_200))
        let check = try #require(tail.range(of: "FullModeActivationFlowLogic.skipsPersistOnboarding("))
        #expect(tail.contains("storeHasOwnAccounts: hasOwnAccounts()"))
        let commit = try #require(tail.range(of: "pendingCommit?()"))
        let mark = try #require(tail.range(of: "CloudOnboardingPersistedMark.write(account:"))
        #expect(check.lowerBound < commit.lowerBound && commit.lowerBound < mark.lowerBound)
        #expect(tail.contains("pendingSource == .freshCloud"))
        let complete = try #require(source.range(of: "private func completeFullActivation() {"))
        #expect(source[complete.upperBound...].prefix(300).contains("CloudOnboardingPersistedMark.clear()"))
    }
}
