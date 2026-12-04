//
//  DeshacerApuntarPendienteTests.swift
//  YalaTests
//
//  Decisión 24 de la revisión 2.3 (lote 5 de 2.3): el deshacer de «Apuntarlo ahora» espera con su propio «Deshacer»,
//  como el borrado de Registros (`RecordPendingDeletion`). En fichero propio: `makeTestContext()` se comparte por fichero
//  y vacía el store en cada llamada (regla de `testing.md`).
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Planificación · el deshacer espera con «Deshacer», como en Registros (D1 + D2)", .serialized)
@MainActor
struct DeshacerApuntarPendienteTests {

    /// Cuántos registros hay; -1 si no se pudo leer (nunca se confunde con «ninguno»).
    private func recordCount(_ context: ModelContext) -> Int {
        do {
            return try context.fetchCount(FetchDescriptor<TransactionItem>())
        } catch {
            return -1
        }
    }

    private func reset(_ pending: RecordPendingDeletion) {
        pending.undoAll()
        pending.commitDelayForBatch = RecordPendingDeletion.commitDelay
        pending.batchSleep = { try await Task.sleep(for: $0) }
    }

    private func makeRecorded() throws -> (ModelContext, ScheduledPayment, ScheduledPaymentsViewModel, RecordedPaymentUndo) {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let category = makeTestCategory(context: context, name: "Hogar")
        let subcategory = makeTestSubcategory(context: context, name: "Internet", category: category)
        let today = Calendar.current.startOfDay(for: .now)
        let payment = ScheduledPayment(
            name: "Internet", amount: 99, currencyCode: "PEN", transactionType: "expense", isRecurring: true,
            recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1, nextDueDate: today,
            dayOfMonth: Calendar.current.component(.day, from: today))
        payment.account = account
        payment.subcategory = subcategory
        context.insert(payment)
        try context.save()
        DraftService.shared.setContext(context)
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        _ = try viewModel.recordPaymentNow(
            payment, occurrence: today, amount: 99, draftService: .shared, currencyConverter: CurrencyConverter())
        let undo = try #require(viewModel.takeRecordedPaymentAwaitingNotice())
        return (context, payment, viewModel, undo)
    }

    @Test func theNoticeIsConsumedOnce() throws {
        let (_, _, viewModel, _) = try makeRecorded()
        defer { DraftService.shared.setContext(nil) }
        #expect(viewModel.takeRecordedPaymentAwaitingNotice() == nil, "Un segundo cierre de la hoja no repite el aviso.")
    }

    @Test func undoWithinTheWindow_bringsTheRecordBack_andNothingIsDeleted() async throws {
        let pending = RecordPendingDeletion.shared
        defer { reset(pending); DraftService.shared.setContext(nil) }
        let timer = ManualBatchTimer()
        pending.batchSleep = { try await timer.sleep($0) }
        let (context, payment, viewModel, undo) = try makeRecorded()
        let paidUntil = payment.nextDueDate

        viewModel.requestUndoRecordedPayment(undo, name: "Internet · S/ 99", refresh: {})
        #expect(pending.hides(undo.transactionID, transferPairID: nil), "Mientras espera no se ve en ninguna pantalla.")
        // «Deshacer» del aviso «Eliminaste …».
        pending.undoAll()
        timer.fireAll()
        #expect(try context.fetch(FetchDescriptor<TransactionItem>()).count == 1, "Deshecho a tiempo, el registro sigue.")
        #expect(payment.nextDueDate == paidUntil, "Y el pago sigue pagado.")
    }

    @Test func withoutUndo_theRecordIsDeletedWhenTheWindowEnds() async throws {
        let pending = RecordPendingDeletion.shared
        defer { reset(pending); DraftService.shared.setContext(nil) }
        let timer = ManualBatchTimer()
        pending.batchSleep = { try await timer.sleep($0) }
        let (context, payment, viewModel, undo) = try makeRecorded()

        viewModel.requestUndoRecordedPayment(undo, name: "Internet · S/ 99", refresh: {})
        #expect(await timer.settle { timer.pendingCount == 1 })
        timer.fireAll()
        #expect(await timer.settle { recordCount(context) == 0 })
        #expect(payment.nextDueDate == undo.previousNextDueDate, "Al borrarse, el pago vuelve a esa fecha.")
    }

    @Test func cancellingTheQuestion_changesNothing() throws {
        // «Cancelar» de «Ya no está pagado» no llama a nada: lo fija el cableado de la alerta.
        let detail = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Planning/ScheduledPaymentDetailView.swift"), encoding: .utf8)
        #expect(detail.contains("Button(L10n.Action.cancel, role: .cancel) {}"), "«Cancelar» no hace nada.")
        #expect(detail.contains("askUnpaid(date: linkedTx?.date ?? date)"),
                "«Ya no está pagado» pregunta antes de tocar nada (antes desenlazaba en el acto).")
        #expect(!detail.contains("""
            Button(role: .destructive) {
                viewModel.unlinkTransactionsForDate
            """))
    }
}
