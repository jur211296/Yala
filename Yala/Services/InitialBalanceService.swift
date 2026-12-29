//
//  InitialBalanceService.swift
//  Yala
//
//  Manages initial balance and adjustment transactions for accounts.
//  Centralizes the logic for creating, finding, and updating balance-related transactions.
//

import Foundation
import SwiftData

/// Service for managing initial balance and adjustment transactions
@MainActor struct InitialBalanceService {

    // MARK: - Balance Adjustment Types

    nonisolated static let typeInitialBalance = "initial_balance"
    nonisolated static let typeAdjustment = "adjustment"

    // MARK: - Find Operations

    /// Finds the initial balance transaction for an account
    nonisolated static func findInitialBalanceTransaction(
        for account: Account,
        in context: ModelContext
    ) -> TransactionItem? {
        let accountID = account.persistentModelID
        let descriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { transaction in
                transaction.balanceAdjustmentType == "initial_balance"
            }
        )

        do {
            let transactions = try context.fetch(descriptor)
            return transactions.first { $0.account?.persistentModelID == accountID }
        } catch {
            #if DEBUG
            print("Error fetching initial balance transaction: \(error)")
            #endif
            return nil
        }
    }

    /// Calculates the current balance of an account from transactions
    static func currentBalance(
        for account: Account,
        allTransactions: [TransactionItem]
    ) -> Double {
        let accountTransactions = allTransactions.filter {
            $0.account?.persistentModelID == account.persistentModelID
        }
        return accountTransactions.reduce(0.0) { $0 + $1.amount }
    }

    // MARK: - Date Calculation

    /// Calculates the appropriate date for an initial balance transaction
    /// - Returns: 1st of the month of the earliest transaction, or 1st of current month if no transactions
    nonisolated static func calculateInitialBalanceDate(
        for account: Account,
        allTransactions: [TransactionItem]
    ) -> Date {
        let calendar = Calendar.current
        let accountID = account.persistentModelID

        // Get non-adjustment transactions for this account
        let accountTransactions = allTransactions.filter {
            $0.account?.persistentModelID == accountID
                && $0.balanceAdjustmentType == nil
        }

        if let earliestDate = accountTransactions.map({ $0.date }).min() {
            // First day of the month of the earliest transaction — nunca un mes futuro: el saldo de hoy deja fuera lo
            // fechado después de hoy (`LiveBalanceCalculator.TodayCutoff`), y un saldo de partida futuro no contaría.
            let components = calendar.dateComponents([.year, .month], from: min(earliestDate, Date.now))
            return calendar.date(from: components) ?? Date.now
        } else {
            // No transactions - first day of current month
            let components = calendar.dateComponents([.year, .month], from: Date.now)
            return calendar.date(from: components) ?? Date.now
        }
    }

    // MARK: - Transaction Creation/Update

    /// Creates or updates an initial balance transaction for an account
    /// Note: We delete and recreate instead of modifying in-place to ensure
    /// SwiftData's @Query observers detect the change.
    /// Un monto que no es un número (`AmountInputHelper.representable`) no sustituye al saldo inicial que hubiera; sin
    /// ninguno, nace en 0.
    static func setInitialBalance(
        amount: Double,
        for account: Account,
        subcategory: Subcategory,
        allTransactions: [TransactionItem],
        context: ModelContext
    ) -> TransactionItem {
        setInitialBalance(
            amount: amount, for: account, subcategory: subcategory, allTransactions: allTransactions, context: context,
            recalcular: { $0.recalculatePreferredCurrency(context: context) })
    }

    /// Lo mismo, con quién convierte cada movimiento a la moneda preferida. El import lo llama fuera del hilo principal y
    /// solo apunta cuáles hay que convertir (YAL-102); los demás convierten en el acto.
    nonisolated static func setInitialBalance(
        amount: Double,
        for account: Account,
        subcategory: Subcategory,
        allTransactions: [TransactionItem],
        context: ModelContext,
        sinTocarLaCuenta: Bool = false,
        recalcular: (TransactionItem) -> Void
    ) -> TransactionItem {
        let date = calculateInitialBalanceDate(for: account, allTransactions: allTransactions)

        // Delete ALL existing initial balance transactions for this account.
        // Defensivo ante eventuales duplicados ("zombies") creados por bugs
        // anteriores; también garantiza idempotencia en re-ejecuciones.
        let zombies = allTransactions.filter {
            $0.account?.persistentModelID == account.persistentModelID
                && $0.balanceAdjustmentType == typeInitialBalance
        }
        let isValidAmount = AmountInputHelper.representable(amount) != nil
        if !isValidAmount, let existing = zombies.first { return existing }
        let amount = isValidAmount ? amount : 0
        // Editar el importe borra y vuelve a crear el movimiento, pero la tarjeta sigue apuntada desde el mismo día: el
        // estado de cuenta lo mira para saber qué corte ya traía esta deuda (`CreditCardStatementLogic`).
        let recordedAt = zombies.map(\.createdAt).min()
        // En una tarjeta, la fila nueva dice que se editó y qué partes tiene ya descontadas: si otro teléfono pasó una a
        // cuotas sin conexión, ninguno de los dos cambios se pierde (YAL-748). Antes de borrar las de antes.
        let anotacion = SaldoInicialEnCuotasService.anotacionAlEditar(account, anteriores: zombies)
        for zombie in zombies {
            context.delete(zombie)
        }

        // Create new initial balance transaction.
        // amountInPreferredCurrency / preferredCurrencyCode son placeholders —
        // se sobrescriben con valores correctos via recalculatePreferredCurrency
        // post-insert (necesario en multi-divisa: si la moneda preferida del
        // usuario != moneda nativa de la cuenta, el snapshot debe estar en
        // moneda preferida con TC del día).
        let transaction = TransactionItem(
            date: date,
            amount: amount,
            currencyCode: account.currencyCode,
            note: L10n.Account.initialBalanceNote,
            amountInPreferredCurrency: amount,
            preferredCurrencyCode: account.currencyCode
        )
        if sinTocarLaCuenta {
            // La importación: la cuenta no puede quedar como cambiada, o guardar pisaría lo que otro le cambió (YAL-785).
            context.insert(transaction)
            AltaDeMovimiento.enlazarEnLote(
                [(registro: transaction, a: account as Account?)], uno: \.account, muchos: \.transactions, en: context)
            AltaDeMovimiento.enlazarEnLote(
                [(registro: transaction, a: subcategory as Subcategory?)], uno: \.subcategory, muchos: \.transactions,
                en: context)
        } else {
            transaction.account = account
            transaction.subcategory = subcategory
        }
        transaction.balanceAdjustmentType = typeInitialBalance
        if let recordedAt { transaction.createdAt = recordedAt }
        transaction.metaRef = anotacion

        if !sinTocarLaCuenta { context.insert(transaction) }
        recalcular(transaction)
        // Lo pasado a cuotas del saldo inicial (card YAL-399) comparte su fecha.
        SaldoInicialEnCuotasService.alinearFechas(de: account, a: date, en: allTransactions, recalcular: recalcular)
        return transaction
    }

    /// Creates an adjustment transaction to reach a target balance
    static func createAdjustment(
        targetBalance: Double,
        currentBalance: Double,
        for account: Account,
        subcategory: Subcategory,
        date: Date,
        context: ModelContext
    ) -> TransactionItem {
        // Una diferencia que no es un número (`AmountInputHelper.representable`) no mueve el saldo.
        let difference = targetBalance - currentBalance
        let adjustmentAmount = AmountInputHelper.representable(difference) == nil ? 0 : difference

        let dateFormatter = DateFormatter()
        dateFormatter.locale = AppLocale.current
        dateFormatter.setLocalizedDateFormatFromTemplate("dMMMy")
        let dateString = dateFormatter.string(from: date)

        let note = "\(L10n.Account.adjustmentNote) - \(dateString)"

        // amountInPreferredCurrency / preferredCurrencyCode son placeholders —
        // se sobrescriben via recalculatePreferredCurrency post-insert (mismo
        // motivo que setInitialBalance).
        let transaction = TransactionItem(
            date: date,
            amount: adjustmentAmount,
            currencyCode: account.currencyCode,
            note: note,
            amountInPreferredCurrency: adjustmentAmount,
            preferredCurrencyCode: account.currencyCode
        )
        transaction.account = account
        transaction.subcategory = subcategory
        transaction.balanceAdjustmentType = typeAdjustment

        context.insert(transaction)
        transaction.recalculatePreferredCurrency(context: context)
        return transaction
    }

    // MARK: - Helper

    /// La subcategoría de ajustes de saldo, por su PAPEL (`systemRole == .balanceAdjustment`), nunca por el nombre: vale
    /// la sembrada en cualquier idioma (la app cambió de idioma, o llegó de otro aparato) y una del usuario con el mismo
    /// nombre no recibe ajustes. Con varias, la del idioma actual y luego la de nombre e identidad menores, como el
    /// fusionador de duplicados (`CloudSyncReconciler.mergeBalanceAdjustmentSubcategories`).
    nonisolated static func findBalanceAdjustmentSubcategory(context: ModelContext) -> Subcategory? {
        do {
            let candidates = try context.fetch(FetchDescriptor<Subcategory>())
                .filter { $0.systemRole == .balanceAdjustment }
            return TransferCategoryResolver.preferred(candidates, currentName: L10n.Subcategory.balanceAdjustment)
        } catch {
            #if DEBUG
            print("Error fetching balance adjustment subcategory: \(error)")
            #endif
            return nil
        }
    }

    /// Ensures a balance adjustment subcategory exists, creating minimal "Otros" category if needed.
    /// Used when user skips seed categories but needs initial balance support.
    @discardableResult
    nonisolated static func ensureBalanceAdjustmentSubcategoryExists(context: ModelContext) -> Subcategory? {
        if let existing = findBalanceAdjustmentSubcategory(context: context) {
            return existing
        }

        let otherName = L10n.Category.other
        let categoryDescriptor = FetchDescriptor<Category>(
            predicate: #Predicate<Category> { cat in
                cat.name == otherName
            }
        )

        do {
            let existingCategories = try context.fetch(categoryDescriptor)
            let category: Category

            if let existing = existingCategories.first {
                category = existing
            } else {
                category = Category(
                    name: otherName,
                    colorHex: "#64748B",
                    isIncome: false,
                    iconName: "ellipsis.circle.fill"
                )
                context.insert(category)
            }

            let subcategory = Subcategory(
                name: L10n.Subcategory.balanceAdjustment,
                colorHex: "#64748B",
                natureRawValue: "sin_clasificacion",
                iconName: "plusminus",
                systemRole: .balanceAdjustment,
                category: category
            )
            context.insert(subcategory)
            return subcategory
        } catch {
            #if DEBUG
            print("InitialBalanceService: Error creating balance adjustment subcategory: \(error)")
            #endif
            return nil
        }
    }

    /// Updates initial balance date when older transactions are imported
    static func updateInitialBalanceDateIfNeeded(
        for account: Account,
        allTransactions: [TransactionItem],
        context: ModelContext
    ) {
        updateInitialBalanceDateIfNeeded(
            for: account, allTransactions: allTransactions, context: context,
            recalcular: { $0.recalculatePreferredCurrency(context: context) })
    }

    /// El saldo inicial de la cuenta y la fecha a la que tiene que retroceder; `nil` si no hay o ya va antes que todo. No
    /// cambia nada: la importación mueve la fecha por su cuenta (`ImportFueraDelHilo`).
    nonisolated static func initialBalanceToMoveEarlier(
        for account: Account, allTransactions: [TransactionItem], context: ModelContext
    ) -> (transaction: TransactionItem, date: Date)? {
        guard let initial = findInitialBalanceTransaction(for: account, in: context) else { return nil }
        let date = calculateInitialBalanceDate(for: account, allTransactions: allTransactions)
        return date < initial.date ? (initial, date) : nil
    }

    /// Lo mismo, con quién convierte (ver `setInitialBalance(…recalcular:)`).
    nonisolated static func updateInitialBalanceDateIfNeeded(
        for account: Account,
        allTransactions: [TransactionItem],
        context: ModelContext,
        recalcular: (TransactionItem) -> Void
    ) {
        if let (initialBalanceTx, newDate) = initialBalanceToMoveEarlier(
            for: account, allTransactions: allTransactions, context: context) {
            initialBalanceTx.date = newDate
            // La fecha es input de la conversión: el monto en la divisa preferida se convierte con la tasa de ESE día.
            // Sin recalcular, las cuatro columnas de dinero se quedaban con la tasa del día viejo y selladas como
            // definitivas (ticket `initial-balance-date-move-leaves-converted-amount-stale`). Sin `save()`: lo hace el
            // llamador, como con la fecha. Si la tasa del día nuevo aún no está, sale provisional y el reparador la cura.
            recalcular(initialBalanceTx)
            // Lo pasado a cuotas del saldo inicial (card YAL-399) se mueve con él.
            SaldoInicialEnCuotasService.alinearFechas(de: account, a: newDate, en: allTransactions, recalcular: recalcular)
        }
    }
}
