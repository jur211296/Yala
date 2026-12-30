//
//  ScheduledPaymentPaidStatusHelper.swift
//  Yala
//
//  Batch load paid status and real amounts for scheduled payments in a given month.
//

import Foundation
import SwiftData

/// Real amount data for a single paid occurrence of a scheduled payment.
struct PaidOccurrenceInfo {
    let amount: Double
    let currencyCode: String
    let date: Date
}

@MainActor
enum ScheduledPaymentPaidStatusHelper {

    /// Returns dictionary [paymentIDString: paidCount] for the given month.
    /// Convenience wrapper — delegates to `loadPaidAmounts` and returns counts only.
    static func loadPaidStatus(for payments: [ScheduledPayment], month: Date, context: ModelContext) -> [String: Int] {
        loadPaidAmounts(for: payments, month: month, context: context).mapValues(\.count)
    }

    /// Returns per-occurrence paid info `[paymentIDString: [PaidOccurrenceInfo]]` for the given month.
    /// Wrapper que mantiene la firma original — delega al overload basado en `interval:`.
    static func loadPaidAmounts(
        for payments: [ScheduledPayment], month: Date, context: ModelContext
    ) -> [String: [PaidOccurrenceInfo]] {
        let calendar = Calendar.current
        guard let monthInterval = calendar.dateInterval(of: .month, for: month) else { return [:] }
        return loadPaidAmounts(for: payments, interval: monthInterval, context: context)
    }

    /// Returns per-occurrence paid info for the given interval. Each entry contains the
    /// real transaction amount, currency, and date — sorted ascending by date.
    ///
    /// Pagado es tener un registro enlazado (`scheduledPaymentID`), la misma regla que la web (PAGO-47). El borrador
    /// aprobado no cuenta por su lado: aprobarlo enlaza su registro, y borrado el registro la fecha vuelve a deberse.
    static func loadPaidAmounts(
        for payments: [ScheduledPayment], interval: DateInterval, context: ModelContext
    ) -> [String: [PaidOccurrenceInfo]] {
        let calendar = Calendar.current
        var result: [String: [PaidOccurrenceInfo]] = [:]
        let paymentIDs = Set(payments.map { $0.id.uuidString })
        let intervalStart = interval.start
        // El filtro es semiabierto (`< intervalEnd`). Un intervalo que cierra en 23:59:59 (los períodos de Estadísticas y
        // del Panel, en curso o cerrados) perdería su último segundo: se lleva al instante siguiente, la medianoche.
        let nextSecond = interval.end.addingTimeInterval(1)
        let intervalEnd = calendar.startOfDay(for: nextSecond) == nextSecond ? nextSecond : interval.end

        do {
            var txDescriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { tx in
                    tx.scheduledPaymentID != nil
                        && tx.date >= intervalStart && tx.date < intervalEnd
                }
            )
            txDescriptor.propertiesToFetch = [\.scheduledPaymentID, \.date, \.amount, \.currencyCode]
            let linkedTransactions = try context.fetch(txDescriptor)

            for tx in linkedTransactions {
                guard let spID = tx.scheduledPaymentID, paymentIDs.contains(spID) else { continue }
                result[spID, default: []].append(PaidOccurrenceInfo(
                    amount: abs(tx.amount),
                    currencyCode: tx.currencyCode,
                    date: tx.date
                ))
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentPaidStatusHelper: Error loading tx paid status: \(error)")
            #endif
        }

        // Sort each payment's occurrences by date ascending for queue-based consumption
        for key in result.keys {
            result[key]?.sort { $0.date < $1.date }
        }

        return result
    }
}
