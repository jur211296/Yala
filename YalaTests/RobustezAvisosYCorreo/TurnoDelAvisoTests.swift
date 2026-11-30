//
//  TurnoDelAvisoTests.swift
//  YalaTests
//
//  Robustez de avisos y correo (29-nov-2026), punto 2: el aviso con «Deshacer» que se cierra no se lleva al aviso que
//  pidió su propia acción. La lógica se prueba pura (`TurnoDelAviso`); el componente vive en una `UIWindow` que un unit
//  test no monta, así que su cableado se fija leyendo el código: cada cierre de un botón, de ⌘Z y del temporizador pasa
//  por el turno, y el detalle de pagos ya no esquiva el cierre con una vuelta del main actor.
//

import Foundation
import Testing

@testable import Yala

@Suite("Robustez · el aviso «Deshacer» cierra solo su turno")
struct TurnoDelAvisoTests {

    @Test func elQueSeCierraNoSeLlevaAlQuePidioSuAccion() {
        var turnos = TurnoDelAviso()
        let apuntaste = turnos.abrir()
        // La acción de «Deshacer» de «Apuntaste…» pide «Eliminaste… · Deshacer».
        let eliminaste = turnos.abrir()
        // Después el botón de «Apuntaste…» cierra con SU turno: ya no puede.
        #expect(!turnos.puedeCerrar(apuntaste))
        #expect(turnos.puedeCerrar(eliminaste))
    }

    @Test func sinAvisoNuevo_elBotonCierraElSuyo() {
        var turnos = TurnoDelAviso()
        let unico = turnos.abrir()
        #expect(turnos.puedeCerrar(unico))
    }

    @Test func cadaAvisoTieneSuTurno_ySubeSiempre() {
        var turnos = TurnoDelAviso()
        let a = turnos.abrir()
        let b = turnos.abrir()
        let c = turnos.abrir()
        #expect(a < b && b < c)
        #expect(turnos.actual == c)
    }
}

@Suite("Robustez · el aviso «Deshacer» cablea su turno (source-scan)")
struct TurnoDelAvisoWiringTests {

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // YalaTests/RobustezAvisosYCorreo/
            .deletingLastPathComponent()  // YalaTests/
            .deletingLastPathComponent()  // raíz del repo
    }

    /// Las líneas de código, recortadas y sin comentarios enteros: los comentarios nombran los símbolos de los que hablan.
    private static func codeLines(_ path: String) throws -> [String] {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("//") }
    }

    private static let componente = "Yala/App/Views/Inbox/DraftDiscardUndoNotice.swift"

    /// Los dos botones, ⌘Z y el temporizador cierran con el turno; ninguno con el cierre a secas.
    @Test func losCuatroCierresVanPorElTurno() throws {
        let lines = try Self.codeLines(Self.componente)
        #expect(lines.contains("onSecondary: onSecondary.map { action in { action(); hide(turno: turno) } },"))
        #expect(lines.contains("onUndo: onUndo.map { action in { action(); hide(turno: turno) } }"))
        #expect(lines.filter { $0 == "hide(turno: turno)" }.count == 2, "⌘Z y el temporizador.")
        #expect(!lines.contains { $0.contains("action(); hide() }") }, "Un botón vuelve a cerrar el aviso que haya.")
    }

    /// El turno se abre después de retirar el aviso anterior y antes de montar los botones que lo capturan.
    @Test func elTurnoSeAbreAntesDeLosBotones() throws {
        let lines = try Self.codeLines(Self.componente)
        let retira = try #require(lines.firstIndex(of: "hide(animated: false)"))
        let abre = try #require(lines.firstIndex(of: "let turno = turnos.abrir()"))
        let botones = try #require(lines.firstIndex { $0.contains("hide(turno: turno) } },") })
        #expect(retira < abre && abre < botones)
    }

    /// El cierre por turno solo cierra si el turno sigue siendo el último.
    @Test func elCierrePorTurnoMiraElTurno() throws {
        let lines = try Self.codeLines(Self.componente)
        let firma = try #require(lines.firstIndex(of: "private static func hide(turno: Int) {"))
        #expect(lines[firma + 1] == "guard turnos.puedeCerrar(turno) else { return }")
    }

    /// El detalle de pagos pide el aviso del borrado en el acto: el rodeo de la vuelta del main actor se quitó.
    @Test func elDetalleDePagosYaNoEsquivaElCierre() throws {
        let lines = try Self.codeLines("Yala/App/Views/Planning/ScheduledPaymentDetailView.swift")
        let pide = try #require(lines.firstIndex { $0.hasPrefix("viewModel.requestUndoRecordedPayment(undo,") })
        #expect(!lines[pide - 1].hasPrefix("Task { @MainActor in"), "Volvió el rodeo de una vuelta del main actor.")
    }
}
