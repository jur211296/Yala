//
//  LiveActivityBandejaSonElMismoTests.swift
//  YalaTests
//
//  Card YAL-635 (resto de P2, hallazgo H6 de la auditoría de Live Activities): marcar «Es el mismo» en la Bandeja cierra
//  las tarjetas de los dos gastos, cancela su respaldo y avisa al servidor del correo. Si la unión falla, no cierra nada.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct LiveActivityBandejaSonElMismoClavesTests {

    @Test func lasClavesSonLasDeLosDosBorradores() {
        let llegaEn = Date(timeIntervalSinceReferenceDate: 800_000.25)
        let quedaEn = Date(timeIntervalSinceReferenceDate: 700_000.5)
        let llega = InboxDraft(amount: 10, date: llegaEn, sourceType: .applePay)
        llega.createdAt = llegaEn
        let queda = InboxDraft(amount: 10, date: quedaEn, sourceType: .applePay)
        queda.createdAt = quedaEn
        let par = InboxSameExpensePair(holder: queda, arriving: llega)
        #expect(InboxView.liveCardKeys(of: par) == [ClaveBorrador.de(llegaEn), ClaveBorrador.de(quedaEn)])
    }
}

/// El cableado de `InboxView.joinSameExpense`: claves leídas antes de unir, cierre solo tras unir con éxito.
struct LiveActivityBandejaSonElMismoCableadoTests {

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El cuerpo de `joinSameExpense` hasta la siguiente declaración o docblock del mismo nivel, sin comentarios.
    private static func cuerpo() throws -> String {
        let texto = try String(contentsOf: repoRoot.appendingPathComponent("Yala/App/Views/Inbox/InboxView.swift"),
                               encoding: .utf8)
        let lineas = texto.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let inicio = lineas.firstIndex(where: { $0.contains("func joinSameExpense(") }) else { return "" }
        var fin = inicio + 1
        while fin < lineas.count {
            let l = lineas[fin]
            if l.hasPrefix("    func ") || l.hasPrefix("    private func ") || l.hasPrefix("    static func ")
                || l.hasPrefix("    // MARK") || l.hasPrefix("    /// ") { break }
            fin += 1
        }
        return lineas[inicio..<fin].filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test func lasClavesSeLeenAntesDeUnir() throws {
        let c = try Self.cuerpo()
        let lectura = try #require(c.range(of: "Self.liveCardKeys(of: pair)"))
        let union = try #require(c.range(of: "InboxArrivalJoin.joinPending("))
        #expect(lectura.lowerBound < union.lowerBound)
    }

    @Test func cierraSoloTrasUnirConExito() throws {
        let c = try Self.cuerpo()
        let cierre = try #require(c.range(of: "LiveActivities24CierreBandeja.cerrar(deBorradores: liveCardKeys, aprobado: false)"))
        // El `guard` que sale si la unión falla termina en su `return`; el cierre va después.
        let salidaPorFallo = try #require(c.range(of: "return\n"))
        #expect(salidaPorFallo.upperBound <= cierre.lowerBound)
        #expect(c.components(separatedBy: "LiveActivities24CierreBandeja.cerrar(").count == 2)
    }

    @Test func sonDistintosNoCierraNada() throws {
        let texto = try String(contentsOf: Self.repoRoot.appendingPathComponent("Yala/App/Views/Inbox/InboxView.swift"),
                               encoding: .utf8)
        let inicio = try #require(texto.range(of: "private func markDistinct("))
        let resto = texto[inicio.upperBound...]
        let fin = resto.range(of: "\n    }\n")?.lowerBound ?? resto.endIndex
        #expect(!resto[..<fin].contains("LiveActivities24CierreBandeja"))
    }
}
