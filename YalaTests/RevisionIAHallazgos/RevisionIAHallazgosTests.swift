//
//  RevisionIAHallazgosTests.swift
//  YalaTests
//
//  Los dos hallazgos reales de la prueba de revisión de código con IA (YAL-519, arreglados en YAL-607):
//  «Deseleccionar todo» con un filtro activo y sin nada visible marcado, y el doble toque que podía crear dos veces la
//  primera cuenta de Primeros pasos.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

struct RevisionIAAllRecordsSelectedTests {

    private func makeTransaction() -> TransactionItem {
        TransactionItem(date: Date(timeIntervalSince1970: 1_765_000_000), amount: -100, currencyCode: "USD", note: "")
    }

    /// Con el bug dentro, este caso daba `true`: tres ids elegidos con otro filtro contra tres registros visibles.
    @MainActor @Test func mismoConteoSinLosVisibles_noEsTodo() {
        let vm = RecordsViewModel()
        let visibles = [makeTransaction(), makeTransaction(), makeTransaction()]
        let deOtroFiltro = [makeTransaction(), makeTransaction(), makeTransaction()]
        vm.groupedRecords = [(date: Date(timeIntervalSince1970: 1_765_000_000), records: visibles)]
        vm.selectedRecordIDs = Set(deOtroFiltro.map(\.persistentModelID))
        #expect(vm.selectedRecordIDs.count >= vm.selectableRecordCount)
        #expect(vm.allRecordsSelected == false)
    }

    /// Más elegidos que visibles, pero falta uno de los visibles: tampoco es «todo».
    @MainActor @Test func faltaUnVisible_noEsTodo() {
        let vm = RecordsViewModel()
        let a = makeTransaction(), b = makeTransaction(), c = makeTransaction(), fuera = makeTransaction()
        vm.groupedRecords = [
            (date: Date(timeIntervalSince1970: 1_765_000_000), records: [a, b]),
            (date: Date(timeIntervalSince1970: 1_764_900_000), records: [c]),
        ]
        vm.selectedRecordIDs = [a.persistentModelID, b.persistentModelID, fuera.persistentModelID, makeTransaction().persistentModelID]
        #expect(vm.allRecordsSelected == false)
    }

    /// Todos los visibles elegidos (más alguno de fuera): sí es «todo».
    @MainActor @Test func todosLosVisibles_esTodo() {
        let vm = RecordsViewModel()
        let a = makeTransaction(), b = makeTransaction(), c = makeTransaction()
        vm.groupedRecords = [
            (date: Date(timeIntervalSince1970: 1_765_000_000), records: [a, b]),
            (date: Date(timeIntervalSince1970: 1_764_900_000), records: [c]),
        ]
        vm.selectAll()
        #expect(vm.allRecordsSelected)
        vm.selectedRecordIDs.insert(makeTransaction().persistentModelID)
        #expect(vm.allRecordsSelected)
    }

    @MainActor @Test func sinRegistros_noEsTodo() {
        let vm = RecordsViewModel()
        vm.groupedRecords = []
        vm.selectedRecordIDs = [makeTransaction().persistentModelID]
        #expect(vm.allRecordsSelected == false)
    }
}

struct RevisionIAFirstAccountAdvanceTests {

    /// La raíz del doble toque: después de «¡Lista!» la siguiente pregunta vuelve a ser «¡Lista!», así que un segundo
    /// `advance()` sin guarda llamaría otra vez a `createAccount()`.
    @Test func trasLista_laSiguienteVuelveASerLista() {
        let next = FirstAccountFlowLogic.next(
            after: .done, kind: .cash, currencyCount: 1, paymentDay: nil, asksBalance: true)
        #expect(next == .done)
    }

    @Test func desdeLista_noSeAvanza() {
        #expect(FirstAccountFlowView.canAdvance(from: .done, isCreatingAccount: false) == false)
    }

    @Test func creandoLaCuenta_noSeAvanza() {
        #expect(FirstAccountFlowView.canAdvance(from: .kind, isCreatingAccount: true) == false)
    }

    @Test func enUnaPreguntaSinCrear_seAvanza() {
        #expect(FirstAccountFlowView.canAdvance(from: .kind, isCreatingAccount: false))
    }

    /// Cableado: `advance()` consulta la guarda antes de calcular el paso siguiente, y la marca se suelta al fallar y en
    /// «Crear otra cuenta».
    @Test func advance_usaLaGuarda() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift"),
            encoding: .utf8)
        let lines = code.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }
        let start = try #require(lines.firstIndex(of: "private func advance() {"))
        #expect(lines[start + 1] == "guard Self.canAdvance(from: step, isCreatingAccount: isCreatingAccount) else { return }")
        let another = try #require(lines.firstIndex(of: "private func createAnother() {"))
        #expect(lines[another...].prefix(4).contains("isCreatingAccount = false"))
        let body = lines[start...].prefix(20).joined(separator: " ")
        #expect(body.contains("isCreatingAccount = true guard createAccount() else { isCreatingAccount = false return }"))
    }
}
