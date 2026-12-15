//
//  CashFlowOthersRecordsView.swift
//  Yala
//
//  YAL-444 (14-dic-2026): una fila de «Gastos no considerados» abre aquí los registros del mes que suman su monto, para
//  decidir si meterla al flujo. Reusa la lista del detalle de una línea (`FlujoDetalleLineaRegistrosView`, filas de
//  Registros por día) y la hoja del registro; sin diseño nuevo. El + de la fila sigue en la hoja de antes.
//

import SwiftData
import SwiftUI

struct CashFlowOthersRecordsView: View {
    let item: OtherSubcategoryItem
    let isIncome: Bool
    /// El mes de la tira desde el que se abrió la hoja.
    let month: CashFlowMonth?
    let currencyCode: String
    let transactions: [TransactionItem]
    let viewModel: CashFlowPlanViewModel

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    /// Las cuentas del saldo del Panel: el mismo alcance que la cifra de la fila (`CashFlowCellDetailSheet`).
    @Query private var accounts: [Account]

    @State private var dias: [FlujoDetalleLineaLogica.Dia]?
    @State private var detailTransaction: TransactionItem?
    @State private var editingTransaction: TransactionItem?
    @State private var recordAwaitingEditor: TransactionItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                if let dias {
                    FlujoDetalleLineaRegistrosView(
                        dias: dias,
                        mesNombre: month.map { CashFlowMonthSummaryLogic.monthInSentence($0.date) } ?? "",
                        currencyCode: currencyCode,
                        total: dias.isEmpty ? nil : dias.reduce(0) { $0 + $1.total },
                        onVerEnRegistros: nil,
                        onAbrir: { detailTransaction = $0 }
                    )
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.md)
            .yalaSafeBottomPadding()
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .sheet(item: $detailTransaction, onDismiss: handleRecordDetailDismiss) { transaction in
            TransactionDetailSheet(
                transaction: transaction,
                onEdit: {
                    recordAwaitingEditor = transaction
                    detailTransaction = nil
                }
            )
        }
        .sheet(item: $editingTransaction, onDismiss: load) { transaction in
            NewTransactionView(transactionToEdit: transaction)
                .presentationDetents([.large])
        }
        .accessibilityIdentifier("cashflow_others_records")
    }

    private func handleRecordDetailDismiss() {
        if let record = recordAwaitingEditor {
            recordAwaitingEditor = nil
            editingTransaction = record
        } else {
            load()
        }
    }

    private func load() {
        guard let month, let plan = viewModel.plan else {
            dias = []
            return
        }
        let calendar = Calendar.current
        let scoped = FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: accounts, transactions: transactions, includeGroups: appPreferences.includeGroupsInPanelTotal
        )?.transactions ?? transactions
        let registros = FlujoOtrosRegistros.registros(
            base: item.base, esIngreso: isIncome, mes: month.date,
            lineas: FlujoDetalleLineaLogica.ordenDelPlan(plan.lines ?? []).map { FlujoMotorMesEntrada.linea($0) },
            transactions: scoped, currencyCode: currencyCode,
            adjustment: GroupBridgeStatsAdjustment.build(from: transactions, context: modelContext),
            converter: CurrencyConverter.shared, now: .now, calendar: calendar
        )
        dias = FlujoDetalleLineaLogica.dias(registros, calendar: calendar)
    }
}
