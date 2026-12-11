//
//  CompraEnCuotasService.swift
//  Yala
//
//  Guarda una compra en cuotas (Cuotas 2.4, lote P04): pasa a cuotas un gasto de tarjeta, las quita, o crea la compra
//  desde el chip Cuotas con el gasto en la fecha de la compra (decisión `registro_cuotas: C`). Las cuotas no crean pagos
//  planificados ni movimientos: solo cambian cómo la tarjeta factura la compra (`CreditCardStatementLogic`) y lo que dice
//  su aviso.
//

import Foundation
import SwiftData

@MainActor
enum CompraEnCuotasService {

    /// Una tarjeta de crédito se reconoce por su tipo.
    static func esTarjeta(_ account: Account?) -> Bool {
        account?.type == AccountType.creditCard.rawValue
    }

    /// Las tarjetas de crédito que se pueden elegir (sin archivadas ni cuentas de sistema).
    static func tarjetas(context: ModelContext) -> [Account] {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            return try context.fetch(descriptor).filter {
                esTarjeta($0) && !$0.isArchived && !$0.isSystemAccount
            }
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    /// Las compras en cuotas guardadas, listas para el chip, con el registro de cada una.
    static func compras(context: ModelContext) -> [(compra: CuotasTarjetaLogic.Compra, record: PersistentIdentifier)] {
        let descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.installmentCount != nil })
        do {
            return try context.fetch(descriptor)
                .filter { !RecordPendingDeletion.shared.hides($0.persistentModelID, transferPairID: $0.transferPairID) }
                .compactMap { item in compra(of: item).map { ($0, item.persistentModelID) } }
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    static func compra(of item: TransactionItem) -> CuotasTarjetaLogic.Compra? {
        guard let account = item.account, esTarjeta(account),
              let terms = CreditCardReminderScheduler.installmentTerms(of: item)
        else { return nil }
        return CuotasTarjetaLogic.Compra(
            id: item.syncID ?? UUID(), titulo: CuotasTitulo.titulo(of: item), tarjetaID: account.shortcutID,
            tarjeta: account.name, moneda: account.currencyCode, fecha: item.date, terminos: terms)
    }

    /// Pone las cuotas a un gasto ya guardado (o las cambia).
    @discardableResult
    static func aplicar(_ item: TransactionItem, cuotas: Int, tea: Double, primerPago: Date,
                        context: ModelContext, calendar: Calendar = .current) -> Bool {
        escribir(item, cuotas: cuotas, tea: tea, primerPago: primerPago, calendar: calendar)
        return guardar(context)
    }

    /// Devuelve la compra a un gasto normal de la tarjeta.
    @discardableResult
    static func quitar(_ item: TransactionItem, context: ModelContext) -> Bool {
        item.installmentCount = nil
        item.installmentAnnualRate = nil
        item.installmentFirstDueDate = nil
        return guardar(context)
    }

    /// Crea la compra desde el chip: un gasto de la tarjeta en la fecha de la compra, entero, con sus cuotas.
    @discardableResult
    static func crear(nota: String, monto: Double, tarjeta: Account, subcategoria: Subcategory, fecha: Date,
                      cuotas: Int, tea: Double, primerPago: Date, context: ModelContext,
                      calendar: Calendar = .current) -> TransactionItem? {
        let amount = -abs(monto)
        let preferred = CurrencyDefaults.currentPreferred
        let outcome = CurrencyConverter.shared.convertChecked(
            Decimal(amount), from: tarjeta.currencyCode, to: preferred, on: fecha, context: context)
        let inPreferred = (outcome.amount as NSDecimalNumber).doubleValue
        let item = TransactionItem(date: fecha, amount: amount, currencyCode: tarjeta.currencyCode)
        let trimmed = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        item.note = trimmed.isEmpty ? nil : trimmed
        item.account = tarjeta
        item.subcategory = subcategoria
        item.category = subcategoria.safeCategory
        item.exchangeRate = abs(amount) > 0.0001 ? abs(inPreferred / amount) : 1.0
        item.amountInPreferredCurrency = inPreferred
        item.preferredCurrencyCode = preferred
        item.isExchangeRateProvisional = !outcome.quality.isExact
        escribir(item, cuotas: cuotas, tea: tea, primerPago: primerPago, calendar: calendar)
        context.insert(item)
        return guardar(context) ? item : nil
    }

    private static func escribir(_ item: TransactionItem, cuotas: Int, tea: Double, primerPago: Date,
                                 calendar: Calendar) {
        item.installmentCount = cuotas
        item.installmentAnnualRate = tea > 0 && tea.isFinite ? tea : nil
        item.installmentFirstDueDate = calendar.startOfDay(for: primerPago)
    }

    private static func guardar(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            CreditCardReminderScheduler.shared.requestReplan()
            return true
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }
}
