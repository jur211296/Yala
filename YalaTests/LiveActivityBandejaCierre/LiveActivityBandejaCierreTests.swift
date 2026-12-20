//
//  LiveActivityBandejaCierreTests.swift
//  YalaTests
//
//  Card YAL-631 (hallazgos H5 y H6 de la auditoría de Live Activities): aprobar, descartar o borrar un gasto en la
//  Bandeja cierra sus tarjetas (Apple Pay y correo), cancela su respaldo y avisa al servidor del correo. Un gasto que
//  sigue pendiente conserva la suya.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct LiveActivityBandejaCierreTests {

    typealias L = LiveActivities24CierreBandejaLogica

    // MARK: Qué tarjetas son de esos borradores

    @Test func laDeApplePayEsDeSuBorrador() {
        let vinculos = ["applepay:aaa": ["k1"], "applepay:bbb": ["k2"], "siri:ccc": ["k1"]]
        let t = L.tarjetas(deBorradores: ["k1"], vinculos: vinculos, correos: [:])
        #expect(t.applePay == ["applepay:aaa"])
        #expect(t.correo.isEmpty)
    }

    @Test func laDelCorreoEsDeSuBorrador() {
        let t = L.tarjetas(deBorradores: ["k2"], vinculos: [:], correos: ["m1": "k1", "m2": "k2"])
        #expect(t.correo == ["m2"])
        #expect(t.applePay.isEmpty)
    }

    @Test func lasDosTarjetasDelMismoGastoSeCierranJuntas() {
        // El pago de Apple Pay y el correo del banco unidos en un borrador: los dos vínculos llevan su clave.
        let t = L.tarjetas(deBorradores: ["k1"], vinculos: ["applepay:aaa": ["k1", "k9"]], correos: ["m1": "k1"])
        #expect(t.applePay == ["applepay:aaa"])
        #expect(t.correo == ["m1"])
    }

    @Test func unaEntradaConVariosBorradoresSeCierraSiSeResuelveUnoDeEllos() {
        let t = L.tarjetas(deBorradores: ["k9"], vinculos: ["applepay:aaa": ["k1", "k9"]], correos: [:])
        #expect(t.applePay == ["applepay:aaa"])
    }

    @Test func sinBorradoresNoSeCierraNada() {
        let t = L.tarjetas(deBorradores: [], vinculos: ["applepay:aaa": ["k1"]], correos: ["m1": "k1"])
        #expect(t == L.Tarjetas())
    }

    @Test func otroBorradorNoCierraTarjetasAjenas() {
        let t = L.tarjetas(deBorradores: ["kX"], vinculos: ["applepay:aaa": ["k1"]], correos: ["m1": "k1"])
        #expect(t == L.Tarjetas())
    }

    @Test func laReferenciaSeComparaEnMinusculas() {
        let t = L.tarjetas(deBorradores: ["k1"], vinculos: ["ApplePay:AAA": ["k1"]], correos: ["M1": "k1"])
        #expect(t.applePay == ["applepay:aaa"])
        #expect(t.correo == ["m1"])
    }

    // MARK: El servidor del correo

    @Test func elServidorSoloAceptaGuardadoOEditado() {
        #expect(L.resultadoParaElServidor(aprobado: true) == "guardado")
        #expect(L.resultadoParaElServidor(aprobado: false) == "editado")
    }

    @Test func seAvisaAlServidorConLaTarjetaEnLaListaOElBorradorReciente() {
        let ahora = Date(timeIntervalSinceReferenceDate: 1_000_000)
        #expect(L.avisarServidor(hayTarjeta: true, creadoEn: nil, ahora: ahora))
        #expect(L.avisarServidor(hayTarjeta: false, creadoEn: ahora.addingTimeInterval(-60), ahora: ahora))
        #expect(!L.avisarServidor(hayTarjeta: false, creadoEn: ahora.addingTimeInterval(-3600), ahora: ahora))
        #expect(!L.avisarServidor(hayTarjeta: false, creadoEn: nil, ahora: ahora))
    }

    // MARK: Los lotes

    @Test func enUnLoteSoloSeCierranLosQueYaNoEstanPendientes() {
        let resueltas = DraftService.resolvedKeys(["a", "b", "c"], stillPending: ["b", "z"])
        #expect(resueltas == ["a", "c"])
    }

    @Test func laClaveDeUnBorradorEsLaDeSusAvisos() {
        let creado = Date(timeIntervalSinceReferenceDate: 123_456.789)
        let draft = InboxDraft(amount: 10, date: creado, sourceType: .applePay)
        draft.createdAt = creado
        #expect(DraftService.draftKeys([draft]) == [ClaveBorrador.de(creado)])
    }
}

/// Que cada camino de la Bandeja que resuelve un gasto cierre sus tarjetas, y que guardar editado no lo haga.
struct LiveActivityBandejaCierreCableadoTests {

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El cuerpo de `func <nombre>(` hasta la siguiente declaración, marca o docblock del mismo nivel, sin comentarios.
    private static func cuerpo(_ nombre: String) throws -> String {
        let texto = try String(contentsOf: repoRoot.appendingPathComponent("Yala/Services/DraftService.swift"),
                               encoding: .utf8)
        let lineas = texto.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let inicio = lineas.firstIndex(where: { $0.hasPrefix("    func \(nombre)(") }) else { return "" }
        var fin = inicio + 1
        while fin < lineas.count {
            let l = lineas[fin]
            if l.hasPrefix("    func ") || l.hasPrefix("    private func ") || l.hasPrefix("    static func ")
                || l.hasPrefix("    // MARK") || l.hasPrefix("    @discardableResult") || l.hasPrefix("    /// ") { break }
            fin += 1
        }
        return lineas[inicio..<fin].filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test(arguments: ["approveDraft", "approveDraftAsTransfer", "rejectDraft", "deleteDraft"])
    func unoAUnoCierraSusTarjetas(_ nombre: String) throws {
        let c = try Self.cuerpo(nombre)
        #expect(!c.isEmpty, "no encontré \(nombre)")
        #expect(c.contains("closeLiveCards(ofDraftKeys:"))
    }

    @Test(arguments: ["bulkApproveOutcome", "bulkReject", "bulkDelete"])
    func enLoteCierraSoloLoResuelto(_ nombre: String) throws {
        let c = try Self.cuerpo(nombre)
        #expect(!c.isEmpty, "no encontré \(nombre)")
        #expect(c.contains("closeLiveCards(ofResolvedAmong:"))
        // Las claves se leen antes de aprobar o borrar: después, el `@Model` puede estar borrado.
        let lectura = try #require(c.range(of: "Self.draftKeys(drafts)"))
        let guardado = try #require(c.range(of: "try context.save()"))
        #expect(lectura.lowerBound < guardado.lowerBound)
    }

    @Test func aprobarCierraConGuardadoYDescartarConEditado() throws {
        #expect(try Self.cuerpo("approveDraft").contains("approved: true"))
        #expect(try Self.cuerpo("bulkApproveOutcome").contains("approved: true"))
        #expect(try Self.cuerpo("rejectDraft").contains("approved: false"))
        #expect(try Self.cuerpo("deleteDraft").contains("approved: false"))
    }

    @Test func guardarEditadoConservaLaTarjeta() throws {
        let c = try Self.cuerpo("saveDraft")
        #expect(!c.isEmpty)
        #expect(!c.contains("closeLiveCards"))
    }
}
