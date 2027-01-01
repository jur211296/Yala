//
//  RecordRowContextMenu.swift
//  Yala
//
//  Menú contextual de una fila de registro (fase 3 del carril adaptativo): clic secundario en el iPad, pulsación
//  larga en cualquier iPhone. Qué ofrece lo decide `RecordContextActionLogic`; aquí solo se cablea.
//

import SwiftData
import SwiftUI

extension RecordContextActionLogic.Shape {
    init(record: TransactionItem) {
        self.init(
            hasBalanceAdjustmentType: record.balanceAdjustmentType != nil,
            hasSplitExpenseID: record.splitExpenseID != nil,
            hasSplitSettlementID: record.splitSettlementID != nil,
            accountIsNil: record.account == nil,
            accountIsSystem: record.account?.isSystemAccount ?? false,
            subcategoryIsSystem: record.subcategory?.isAnySystem ?? false,
            // Las patas de una venta —por cobrar (card 8) y cobradas (card 10)— también las escribe entera el puente.
            isSplitLineLeg: GroupSplitLinesBridgeLogic.isDerivedMarker(record.splitLinesRaw)
                || GroupCollectedLegLogic.isBridgeWrittenSaleLeg(
                    adjustmentType: record.balanceAdjustmentType, splitLinesRaw: record.splitLinesRaw),
            holdsSplitRecipe: record.splitExpenseID != nil && GroupSplitLinesEntryLogic.holdsRecipe(record.splitLinesRaw))
    }
}

extension RecordBulkActionLogic.DeleteDialog {
    var titleText: String {
        switch title {
        case .deleteCount(let count): L10n.Records.deleteConfirmTitle(count)
        case .onlyGroupRecords: L10n.Records.groupRecordsOnlyTitle
        }
    }

    /// «Del 8 nov 2024 al 7 nov 2026 · S/ 477,091 en total. Tendrás unos segundos para deshacerlo.» (decisión 18 de
    /// 2.3, E1 + E2). Sin resumen (uno solo, o nada que borrar), solo lo de los grupos y el plazo para deshacer.
    func messageText(preferences: AppPreferences) -> String {
        switch message {
        case .undoable:
            return [summaryText(preferences: preferences), L10n.UXL08D.undoSeconds].compactMap { $0 }.joined(separator: " ")
        case .undoableKeepingGroupRecords(let count):
            return [summaryText(preferences: preferences), L10n.Records.groupRecordsKept(count), L10n.UXL08D.undoSeconds]
                .compactMap { $0 }.joined(separator: " ")
        case .deleteFromGroup:
            return L10n.Records.groupRecordsDeleteFromGroup
        }
    }

    private func summaryText(preferences: AppPreferences) -> String? {
        guard let summary else { return nil }
        let style = Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLocale.current)
        let first = summary.firstDate.formatted(style)
        let last = summary.lastDate.formatted(style)
        var parts = [Calendar.current.isDate(summary.firstDate, inSameDayAs: summary.lastDate)
            ? L10n.RecordsBulkUndo.deleteOnDay(first)
            : L10n.RecordsBulkUndo.deleteSpan(from: first, to: last)]
        if let total = summary.total, let currencyCode = summary.currencyCode {
            let amount = preferences.currency(total, currencyCode: currencyCode)
            parts.append(L10n.RecordsBulkUndo.deleteTotal(summary.isApproximate ? "≈ \(amount)" : amount))
        }
        return parts.joined(separator: " · ") + "."
    }
}

/// La pregunta de borrado de un registro, igual en el menú, ⌫, el detalle, el modo selección y el editor (auditoría UX
/// 2.2, L8-7, opción B): dice qué se borra y sale centrada, con Cancelar a la vista.
enum RecordDeleteConfirmationText {
    /// «¿Eliminar «Uber · S/ 26»?». Sin nota ni categoría, solo el importe.
    static func title(for record: TransactionItem, preferences: AppPreferences) -> String {
        let amount = preferences.currency(abs(record.amount), currencyCode: record.currencyCode)
        let summary = RecordDeleteConfirmationLogic.displayName(
            note: record.note,
            subcategoryName: record.subcategory?.name,
            categoryName: record.category?.name
        ).map { RecordDeleteConfirmationLogic.summary(name: $0, amount: amount) } ?? amount
        return L10n.UXL8.deleteNamedTitle(summary)
    }

    /// Una transferencia se borra con su otra mitad: se dice. `undoable`: el borrado espera unos segundos con «Deshacer»
    /// (UX 2.2 · L15-13: menú, ⌫ y el detalle), y la pregunta no puede decir que no se puede deshacer.
    /// `refunds`: las devoluciones que se quedarían sin este gasto; la pregunta dice qué pasa con su dinero.
    static func message(
        for record: TransactionItem, undoable: Bool = false, refunds: DevolucionesAlEliminar? = nil
    ) -> String {
        let tail = undoable ? L10n.UXL08D.undoSeconds : L10n.Common.cannotUndo
        if let refunds { return "\(refunds.mensaje) \(tail)" }
        guard record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer else { return tail }
        return "\(L10n.UXL8.deleteTransferAlsoPair) \(tail)"
    }

    /// Cómo se llama el registro en el aviso «Eliminaste «Uber · S/ 26»»: como en la pregunta, sin los signos.
    static func undoName(for record: TransactionItem, preferences: AppPreferences) -> String {
        let amount = preferences.currency(abs(record.amount), currencyCode: record.currencyCode)
        return RecordDeleteConfirmationLogic.displayName(
            note: record.note,
            subcategoryName: record.subcategory?.name,
            categoryName: record.category?.name
        ).map { RecordDeleteConfirmationLogic.summary(name: $0, amount: amount) } ?? amount
    }
}

/// Los botones de la pregunta por un registro. Un gasto con devoluciones ofrece las dos salidas de la propuesta E: eliminar solo
/// el gasto o también sus devoluciones.
enum RecordDeleteButtons {
    @MainActor @ViewBuilder
    static func buttons(
        refunds: DevolucionesAlEliminar?, delete: @escaping (DevolucionesService.AlcanceDelBorrado) -> Void
    ) -> some View {
        if refunds != nil {
            Button(DevolucionesEEdicionText.soloGasto, role: .destructive) { delete(.soloElGasto) }
                .accessibilityIdentifier("record_delete_only_expense")
            Button(DevolucionesEEdicionText.todo, role: .destructive) { delete(.conSusDevoluciones) }
                .accessibilityIdentifier("record_delete_with_refunds")
            Button(L10n.Action.cancel, role: .cancel) {}
        } else {
            Button(L10n.Action.cancel, role: .cancel) {}
            Button(L10n.Action.delete, role: .destructive) { delete(.soloElGasto) }
                .accessibilityIdentifier("new_transaction_delete_confirm")
        }
    }
}

/// La confirmación del borrado en lote (modo selección), en una alerta centrada como la de un registro (L8-7). Con un
/// solo registro elegido que se puede borrar, lo nombra; con varios, los cuenta. Va en los dos sitios con modo
/// selección: Registros y Estadísticas › Registros.
struct RecordsBulkDeleteAlert: ViewModifier {
    @Environment(AppPreferences.self) private var appPreferences
    @Binding var isPresented: Bool
    let viewModel: RecordsViewModel
    /// Recibe cómo se llama cada registro, para el aviso «Eliminaste «Uber · S/ 26» · Deshacer» si se borra uno solo.
    let onDelete: (DevolucionesService.AlcanceDelBorrado, (TransactionItem) -> String) -> Void

    func body(content: Content) -> some View {
        content.alert(title, isPresented: $isPresented) {
            // Solo con algo que borrar: si todo lo elegido viene de un grupo, el aviso explica dónde se borra.
            if viewModel.bulkDeleteDialog.offersDelete {
                if let refunds = viewModel.bulkDeleteRefunds, !refunds.enLote {
                    RecordDeleteButtons.buttons(refunds: refunds, delete: confirm)
                } else if viewModel.bulkDeleteRefunds != nil {
                    Button(DevolucionesEEdicionText.soloElegidos, role: .destructive) { confirm(.soloElGasto) }
                        .accessibilityIdentifier("records_delete_only_selected")
                    Button(DevolucionesEEdicionText.todo, role: .destructive) { confirm(.conSusDevoluciones) }
                        .accessibilityIdentifier("records_delete_with_refunds")
                    Button(L10n.Action.cancel, role: .cancel) {}
                } else {
                    Button(L10n.Action.cancel, role: .cancel) {}
                    Button(L10n.Action.delete, role: .destructive) { confirm(.soloElGasto) }
                }
            } else {
                Button(L10n.Common.understood, role: .cancel) {}
            }
        } message: {
            Text(message)
        }
    }

    private func confirm(_ alcance: DevolucionesService.AlcanceDelBorrado) {
        // Al confirmar, no al tocar la papelera de la barra: ahí solo se pregunta (card C4).
        DS.Haptic.warning()
        let preferences = appPreferences
        onDelete(alcance) { RecordDeleteConfirmationText.undoName(for: $0, preferences: preferences) }
    }

    private var message: String {
        let text = viewModel.bulkDeleteDialog.messageText(preferences: appPreferences)
        guard viewModel.bulkDeleteDialog.offersDelete, let refunds = viewModel.bulkDeleteRefunds else { return text }
        return "\(refunds.mensaje) \(text)"
    }

    /// El registro, si se borra uno solo: la pregunta y el aviso lo nombran.
    private var singleRecord: TransactionItem? {
        guard case .deleteCount(1) = viewModel.bulkDeleteDialog.title,
              viewModel.selectedRecordIDs.count == 1,
              let id = viewModel.selectedRecordIDs.first,
              let record = viewModel.groupedRecords.lazy.flatMap(\.records).first(where: { $0.persistentModelID == id }),
              !record.isDeleted, record.modelContext != nil
        else { return nil }
        return record
    }

    private var title: String {
        if let record = singleRecord {
            return RecordDeleteConfirmationText.title(for: record, preferences: appPreferences)
        }
        return viewModel.bulkDeleteDialog.titleText
    }
}

/// Las acciones del menú. En modo selección no hay menú: ahí el toque selecciona.
struct RecordRowContextMenu: ViewModifier {
    let record: TransactionItem
    let viewModel: RecordsViewModel

    func body(content: Content) -> some View {
        content.contextMenu {
            if !viewModel.isSelectionMode {
                items
            }
        }
    }

    @ViewBuilder
    private var items: some View {
        let actions = RecordContextActionLogic.actions(.init(record: record))
        Button(L10n.Action.edit, systemImage: "pencil") {
            viewModel.editOpenRecord(record)
        }
        OpenInNewWindowButton(route: .record(id: record.persistentModelID))
        if actions.canDuplicate {
            Button(L10n.Action.duplicate, systemImage: "doc.on.doc") {
                viewModel.duplicateRecord(record)
            }
        }
        // «Hacer recurrente» (encargo del 15-nov): el editor de recurrentes prellenado, con este registro como primer pago.
        if RecurringFromRecordService.offersMakeRecurring(record) {
            Button(L10n.RecurringFromRecord.makeRecurring, systemImage: "repeat") {
                viewModel.recurringFromRecord = record
            }
        }
        // Una devolución tiene la categoría de su gasto: se cambia en el gasto.
        if actions.canChangeCategory, record.refundBagID == nil || record.amount < 0 {
            Button(L10n.Keyboard.changeCategory, systemImage: "folder") {
                viewModel.categoryChangeRecord = record
            }
        }
        if actions.canDelete {
            Divider()
            Button(L10n.Action.delete, systemImage: "trash", role: .destructive) {
                viewModel.requestDelete(record)
            }
        } else if RecordContextActionLogic.Shape(record: record).isGroupRecord {
            // Lo de un grupo se borra desde el grupo: «Eliminar» sale, apagado y con el porqué, en vez de no salir
            // (UX 2.2 · L15-13).
            Divider()
            Button(role: .destructive) {} label: {
                Label(L10n.Action.delete, systemImage: "trash")
                Text(L10n.UXL08D.deleteFromGroup)
            }
            .disabled(true)
        }
    }
}

/// Lo que el menú (y ⌫) presenta: la confirmación de borrado, el selector de categoría y «Hacer recurrente». Vive en la lista
/// (`RecordsTabView`), que comparten Registros y Estadísticas › Registros; el editor lo presenta cada host con su hoja
/// de siempre (`showEditTransaction`).
struct RecordRowActionsPresenter: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Bindable var viewModel: RecordsViewModel

    func body(content: Content) -> some View {
        content
            // Una alerta centrada que nombra el registro (L8-7). Antes, un diálogo anclado arriba, lejos de la fila,
            // sin Cancelar a la vista y titulado «¿Eliminar 1 registro?».
            .alert(pendingDeleteTitle, isPresented: $viewModel.isConfirmingSingleDelete) {
                RecordDeleteButtons.buttons(refunds: viewModel.pendingDeleteRefunds) { alcance in
                    // Borrado al confirmarlo (card C4; mapa de `DS.Haptic`). «Deshacer» vibra éxito en quien deshace.
                    DS.Haptic.warning()
                    viewModel.confirmPendingDelete(
                        context: modelContext,
                        undoName: pendingDeleteRecord.map {
                            RecordDeleteConfirmationText.undoName(for: $0, preferences: appPreferences)
                        },
                        alcance: alcance)
                }
            } message: {
                Text(pendingDeleteMessage)
            }
            .sheet(item: $viewModel.categoryChangeRecord) { record in
                // «Cambiar subcategoría» (L8-9): aplica al elegir y avisa con Deshacer.
                RecordSubcategoryChangeSheet(record: record, viewModel: viewModel)
            }
            .sheet(item: $viewModel.recurringFromRecord) { record in
                RecurringFromRecordSheet(record: record)
            }
    }

    /// El registro que espera la confirmación, entre los que se ven (el menú y ⌫ solo actúan sobre filas visibles).
    private var pendingDeleteRecord: TransactionItem? {
        guard let id = viewModel.pendingDeleteRecordID else { return nil }
        return viewModel.groupedRecords.lazy.flatMap(\.records).first { $0.persistentModelID == id }
    }

    private var pendingDeleteTitle: String {
        guard let record = pendingDeleteRecord else { return L10n.Records.deleteConfirmTitle(1) }
        return RecordDeleteConfirmationText.title(for: record, preferences: appPreferences)
    }

    private var pendingDeleteMessage: String {
        pendingDeleteRecord.map { RecordDeleteConfirmationText.message(
            for: $0, undoable: true, refunds: viewModel.pendingDeleteRefunds) } ?? L10n.UXL08D.undoSeconds
    }
}
