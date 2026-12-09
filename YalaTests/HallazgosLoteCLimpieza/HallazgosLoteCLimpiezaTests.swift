//
//  HallazgosLoteCLimpiezaTests.swift
//  YalaTests
//
//  Hallazgos de 2.3.1, lote C (limpieza técnica, 3-dic-2026). Sin cambio visible; fija lo arreglado:
//  - el widget pinta los pagos planificados con el criterio común de ícono, sin copia propia (h-087a4b4461);
//  - los valores de `GroupsSaveSyncTrigger` y del aviso de moneda no quedan aislados al actor principal
//    (h-c0159006ea, h-d10966a516: avisos que Swift 6 convierte en error);
//  - la vista de resultado de importación sin uso no vuelve (`ImportResultOverlay`).
//  El índice de tickets lo fija `scripts/indice_tickets_test.sh`.
//

import Foundation
import Testing

@testable import Yala

/// Nonisolated a propósito: si la conformidad volviera a quedar aislada al actor principal, estas comparaciones
/// serían el aviso de `#IsolatedConformances` (error en Swift 6).
@Suite("Hallazgos 2.3.1 · lote C · valores fuera del actor principal")
struct HallazgosLoteCValoresNoAisladosTests {

    private static func iguales<T: Equatable & Sendable>(_ a: T, _ b: T) -> Bool { a == b }

    @Test("El aviso de moneda y su foto se comparan fuera del actor principal")
    func avisoDeMonedaSeComparaFueraDelActorPrincipal() {
        let aviso = AmountCurrencyNotice(currencyCode: "USD", accountName: "Ahorros USD")
        #expect(aviso == AmountCurrencyNotice(currencyCode: "USD", accountName: "Ahorros USD"))
        #expect(aviso != AmountCurrencyNotice(currencyCode: "PEN", accountName: "Ahorros USD"))
        #expect(Self.iguales(AmountCurrencySnapshot(currencyCode: "PEN", amount: 45),
                             AmountCurrencySnapshot(currencyCode: "PEN", amount: 45)))
    }

    @Test("El handle del tiempo de fondo se compara fuera del actor principal")
    func handleDelTiempoDeFondoSeComparaFueraDelActorPrincipal() {
        #expect(GroupsBackgroundTaskID(rawValue: 7) != .invalid)
        #expect(Self.iguales(GroupsBackgroundTaskID.invalid, GroupsBackgroundTaskID.invalid))
    }
}

@Suite("Hallazgos 2.3.1 · lote C · cableado (source-scan)")
struct HallazgosLoteCCableadoTests {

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

    @Test("El widget pinta los pagos planificados con el criterio común de ícono, sin copia propia")
    func widgetUsaElCriterioComunDeIcono() throws {
        let code = Self.codeOnly(try Self.source("Yala/Services/WidgetDataCache.swift"))
        #expect(code.contains("ScheduledPaymentsViewModel.paymentDisplayProperties(for: payment)"))
        #expect(!code.contains("getPaymentDisplayProperties"))
        // Los íconos por tipo de pago solo los decide el criterio común.
        #expect(!code.contains("\"creditcard.and.123\""))
        #expect(!code.contains("\"arrow.trianglehead.2.clockwise.rotate.90\""))
    }

    @Test("GroupsSaveSyncTrigger: el handle es un valor nonisolated y los cierres de UIKit van en el actor principal")
    func groupsSaveSyncTriggerAislamiento() throws {
        let code = Self.codeOnly(try Self.source("Yala/Services/CloudSync/Groups/GroupsSaveSyncTrigger.swift"))
        #expect(code.contains("nonisolated struct GroupsBackgroundTaskID: Equatable, Sendable"))
        #expect(code.contains("typealias Begin = @MainActor"))
        #expect(code.contains("_ expiration: @escaping @MainActor @Sendable () -> Void"))
        #expect(code.contains("typealias End = @MainActor"))
    }

    @Test("El aviso de cambio de moneda y su foto son valores nonisolated")
    func avisoDeMonedaNoAislado() throws {
        let code = Self.codeOnly(try Self.source("Yala/App/Logic/AmountCurrencyNoticeLogic.swift"))
        #expect(code.contains("nonisolated struct AmountCurrencyNotice: Equatable"))
        #expect(code.contains("nonisolated struct AmountCurrencySnapshot: Equatable"))
    }

    @Test("La vista de resultado de importación sin uso no vuelve")
    func vistaDeResultadoDeImportacionRetirada() throws {
        let code = Self.codeOnly(try Self.source("Yala/App/Views/Import/ImportIntroSheet.swift"))
        #expect(!code.contains("ImportResultOverlay"))
    }
}
