//
//  GruposReabrirConservaElCaminoTests.swift
//  YalaTests
//
//  Card «Grupos › tras «Vuelve a abrir Yala» en la puerta de Grupos se pierden Google preelegido y «Solo crear mi
//  cuenta» (sale «Nuevo grupo»)» (iPhone 14, 1-dic-2026). La puerta pide reabrir la app y el arranque retoma la puerta,
//  pero el proveedor tocado y el camino elegido vivían solo en memoria: la hoja salía con los dos botones y la rama
//  terminaba en «Nuevo grupo». Ahora el camino se guarda en disco al elegirlo (`WelcomeGroupsOrganizerResume`).
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote barrido build 15 · Grupos: el camino del organizador sobrevive a reabrir")
struct GruposReabrirConservaElCaminoTests {

    private typealias Resume = WelcomeGroupsOrganizerResume
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Lo guardado al elegir «Solo crear mi cuenta» con Google vuelve tras reabrir")
    func guardaYRecupera() {
        let defaults = makeIsolatedDefaults()
        Resume.remember(.init(accountOnly: true, provider: .google), defaults: defaults, now: now)
        let stored = Resume.load(defaults: defaults, now: now.addingTimeInterval(40))
        #expect(stored == .init(accountOnly: true, provider: .google))
        // El Welcome que nace en la puerta no eligió nada ni trae proveedor: manda lo guardado.
        #expect(Resume.path(chosenAccountOnly: nil, provider: nil, stored: stored)
                == .init(accountOnly: true, provider: .google))
    }

    @Test("Lo elegido en este Welcome manda sobre lo guardado")
    func loElegidoManda() {
        let stored = Resume.Path(accountOnly: true, provider: .google)
        #expect(Resume.path(chosenAccountOnly: false, provider: .apple, stored: stored)
                == .init(accountOnly: false, provider: .apple))
    }

    @Test("Sin nada guardado ni elegido, crear un grupo con el proveedor que haya")
    func sinNada() {
        #expect(Resume.path(chosenAccountOnly: nil, provider: nil, stored: nil) == .init(accountOnly: false, provider: nil))
    }

    @Test("Caduca a la hora, y se borra")
    func caducaYSeBorra() {
        let defaults = makeIsolatedDefaults()
        Resume.remember(.init(accountOnly: true, provider: .apple), defaults: defaults, now: now)
        #expect(Resume.load(defaults: defaults, now: now.addingTimeInterval(Resume.lifetime + 1)) == nil)
        #expect(Resume.load(defaults: defaults, now: now.addingTimeInterval(-60)) == nil, "un reloj que vuelve atrás no vale")
        Resume.forget(defaults: defaults)
        #expect(Resume.load(defaults: defaults, now: now) == nil)
    }

    @Test("Sin proveedor guardado, vuelve sin proveedor")
    func sinProveedor() {
        let defaults = makeIsolatedDefaults()
        Resume.remember(.init(accountOnly: false, provider: nil), defaults: defaults, now: now)
        #expect(Resume.load(defaults: defaults, now: now) == .init(accountOnly: false, provider: nil))
    }

    // MARK: - Cableado del Welcome

    @Test("Las dos filas guardan el camino, la puerta lo lee al seguir y lo borra al seguir y al volver")
    func cableado() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let code = try String(contentsOf: root.appendingPathComponent(
            "Yala/App/Views/Onboarding/WelcomeFlowContainer.swift"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(code.contains("WelcomeGroupsOrganizerResume.remember(.init(accountOnly: false, provider: groupsProvider))"))
        #expect(code.contains("WelcomeGroupsOrganizerResume.remember(.init(accountOnly: true, provider: groupsProvider))"))
        #expect(code.contains("let path = WelcomeGroupsOrganizerResume.path("))
        #expect(code.contains("chosenAccountOnly: organizerAccountOnly, provider: groupsProvider,"))
        #expect(code.contains("stored: WelcomeGroupsOrganizerResume.load())"),
                "la puerta sigue con lo que había en memoria, sin mirar lo guardado")
        #expect(code.contains("leaveWelcome(to: .groupsOrganizer) { onSelectGroupsOrganizer(path.accountOnly, path.provider) }"))
        #expect(!code.contains("onSelectGroupsOrganizer(organizerAccountOnly, groupsProvider)"))
        #expect(code.contains("if purpose == .createGroup { WelcomeGroupsOrganizerResume.forget() }"))
        #expect(code.contains("@State private var organizerAccountOnly: Bool?"),
                "con `false` por defecto no se distingue «eligió crear un grupo» de «no eligió nada»")
    }
}
