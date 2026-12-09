//
//  HallazgosLimpiezaDosTests.swift
//  YalaTests
//
//  Limpieza técnica de 2.3.1, segunda tanda (4-dic-2026). Sin cambio visible; fija que seis tipos que usan las
//  pruebas ya no quedan aislados al actor principal (h-6b7eafcd72: avisos de `#IsolatedConformances` que Swift 6
//  convierte en error): el adjunto y el borrador del chat, la invitación pendiente, la elección de cuenta del
//  onboarding, las fases del cierre de sesión y el plazo del candado de adopción.
//

import Foundation
import Testing

@testable import Yala

/// Nonisolated a propósito: si alguno de estos tipos volviera a quedar aislado al actor principal, estas
/// comparaciones y codificaciones volverían a ser el aviso de `#IsolatedConformances` (error en Swift 6).
@Suite("Limpieza técnica dos · valores fuera del actor principal")
struct HallazgosLimpiezaDosValoresNoAisladosTests {

    private static func iguales<T: Equatable>(_ a: T, _ b: T) -> Bool { a == b }

    private static func idaYVuelta<T: Codable>(_ valor: T) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(valor))
    }

    private static let fecha = Date(timeIntervalSince1970: 1_796_000_000)

    @Test("El borrador y el adjunto del chat se codifican y comparan fuera del actor principal")
    func borradorYAdjuntoDelChat() throws {
        let borrador = ChatTransactionDraft(amount: 25, currencyCode: "PEN", isExpense: true,
                                            note: "almuerzo", date: Self.fecha)
        #expect(try Self.idaYVuelta(borrador) == borrador)
        let adjunto = ChatAttachment.drafts([borrador])
        #expect(try Self.idaYVuelta(adjunto) == adjunto)
        #expect(!Self.iguales(adjunto, ChatAttachment.drafts([])))
    }

    @Test("La invitación pendiente se codifica fuera del actor principal")
    func invitacionPendiente() throws {
        let json = #"{"zoneName":"Z","zoneOwnerName":"O","createdAt":1796000000}"#
        let entrada = try JSONDecoder().decode(PendingJoinEntry.self, from: Data(json.utf8))
        #expect(entrada.zoneName == "Z")
        #expect(try Self.idaYVuelta(entrada) == entrada)
    }

    @Test("La elección de cuenta y las fases del cierre de sesión se comparan fuera del actor principal")
    func eleccionDeCuentaYFasesDelCierre() {
        #expect(Self.iguales(OnboardingAccountChoice.single, .single))
        #expect(OnboardingAccountChoice.single != .type(.cash))
        #expect(Self.iguales(CloudSessionSignOut.Phase.idle, .idle))
        #expect(CloudSessionSignOut.Phase.working != .awaitingRelaunch)
    }

    @Test("El plazo del candado de adopción se lee fuera del actor principal y sigue en una hora")
    func plazoDelCandadoDeAdopcion() {
        #expect(CompleteAccountAdoptPending.ttl == 60 * 60)
        let desde = Self.fecha
        #expect(CompleteAccountAdoptPending.decide(armedSub: "a", armedSince: desde, sessionSub: "a",
                                                   now: desde.addingTimeInterval(CompleteAccountAdoptPending.ttl - 1)))
        #expect(!CompleteAccountAdoptPending.decide(armedSub: "a", armedSince: desde, sessionSub: "a",
                                                    now: desde.addingTimeInterval(CompleteAccountAdoptPending.ttl)))
    }
}

@Suite("Limpieza técnica dos · declaraciones nonisolated (source-scan)")
struct HallazgosLimpiezaDosDeclaracionesTests {

    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// Sin comentarios, para que documentar el invariante no lo cumpla.
    private static func codeOnly(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard let range = line.range(of: "//") else { return line }
                return line[..<range.lowerBound]
            }
            .joined(separator: "\n")
    }

    @Test("Los seis tipos (y la marca que lleva la invitación) se declaran nonisolated", arguments: [
        ("Yala/App/Models/ChatTransactionDraft.swift", "nonisolated struct ChatTransactionDraft: Identifiable, Codable, Equatable {"),
        ("Yala/App/Models/ChatAssistantModels.swift", "nonisolated enum ChatAttachment: Codable, Equatable {"),
        ("Yala/Services/Groups/PendingJoinStore.swift", "nonisolated struct PendingJoinEntry: Codable, Equatable {"),
        ("Yala/Services/Groups/InviteLinkService.swift", "nonisolated struct BrandedMetadata: Equatable, Sendable, Codable {"),
        ("Yala/App/Logic/OnboardingAccountChoiceLogic.swift", "nonisolated enum OnboardingAccountChoice: Equatable {"),
        ("Yala/Services/CloudSync/CloudSessionSignOut.swift", "nonisolated enum Phase: Equatable {"),
        ("Yala/Services/CloudSync/Groups/CompleteAccountAdoptPending.swift", "nonisolated static let ttl: TimeInterval = 60 * 60"),
    ])
    func declaracionNonisolated(fichero: String, declaracion: String) throws {
        let code = Self.codeOnly(try Self.source(fichero))
        #expect(code.contains(declaracion), "\(fichero) ya no declara: \(declaracion)")
    }
}
