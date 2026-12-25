//
//  TransferPairFactory.swift
//  Yala
//
//  Las dos patas de una transferencia entre cuentas: la salida en la cuenta de origen y la entrada en la de destino, con
//  su subcategoría de transferencia por papel, su conversión a la moneda principal (cada pata con SU calidad) y el mismo
//  `transferPairID`. Hasta el 14-dic-2026 vivía dentro de `NewTransactionViewModel.saveTransfer`; salió aquí para que la
//  Bandeja (convertir un movimiento detectado en transferencia, YAL-362) cree el par con la MISMA lógica y no con un
//  camino paralelo. Nuevo registro sigue editando un par existente por su cuenta: aquí solo se calcula y se crea.
//

import Foundation
import SwiftData

@MainActor
enum TransferPairFactory {

    /// Lo que cada pata lleva, calculado una vez. Lo usa también la edición de un par en Nuevo registro.
    struct Legs {
        let outflowSubcategory: Subcategory
        let inflowSubcategory: Subcategory
        let preferredCode: String
        /// Negativo: sale de la cuenta de origen.
        let outAmount: Double
        let outAmountInPreferred: Double
        let outRate: Double
        let outIsExact: Bool
        /// Positivo: entra en la cuenta de destino, en su moneda.
        let inAmount: Double
        let inAmountInPreferred: Double
        let inRate: Double
        let inIsExact: Bool
    }

    /// Calcula las dos patas. `amount` es lo que sale del origen y `destinationAmount` lo que entra en el destino, los dos
    /// en positivo (lo garantiza quien llama) y cada uno en la moneda de su cuenta (iguales si comparten moneda). Las
    /// cuentas son las de Nuevo registro hasta el 14-dic-2026, sin cambiar una coma: el par sale igual por los dos caminos.
    static func legs(
        source: Account,
        destination: Account,
        amount: Double,
        destinationAmount: Double,
        date: Date,
        converter: CurrencyConverter,
        context: ModelContext
    ) throws -> Legs {
        let outflowSubcategory = try TransferCategoryResolver.outflow(context: context)
        let inflowSubcategory = try TransferCategoryResolver.inflow(context: context)
        let preferredCode = CurrencyDefaults.currentPreferred

        let outAmount = -amount
        let outOutcome = converter.convertChecked(
            Decimal(outAmount), from: source.currencyCode, to: preferredCode, on: date, context: context)
        let outAmountInPreferred = (outOutcome.amount as NSDecimalNumber).doubleValue
        let outRate = abs(outAmount) > 0.0001 ? outAmountInPreferred / outAmount : 1.0

        // Cada pata lleva SU calidad, no la peor de las dos: son dos transacciones distintas, con divisas distintas, y
        // cada una se repara por su cuenta. Colapsarlas marcaría como aproximada una pata cuya tasa sí era exacta.
        let inAmount = destinationAmount
        let inOutcome = converter.convertChecked(
            Decimal(inAmount), from: destination.currencyCode, to: preferredCode, on: date, context: context)
        let inAmountInPreferred = (inOutcome.amount as NSDecimalNumber).doubleValue
        let inRate = abs(inAmount) > 0.0001 ? inAmountInPreferred / inAmount : 1.0

        return Legs(
            outflowSubcategory: outflowSubcategory,
            inflowSubcategory: inflowSubcategory,
            preferredCode: preferredCode,
            outAmount: outAmount,
            outAmountInPreferred: outAmountInPreferred,
            outRate: outRate,
            outIsExact: outOutcome.quality.isExact,
            inAmount: inAmount,
            inAmountInPreferred: inAmountInPreferred,
            inRate: inRate,
            inIsExact: inOutcome.quality.isExact
        )
    }

    /// Crea e inserta el par con un `transferPairID` nuevo. Sin descripción, cada pata dice a dónde va o de dónde viene
    /// («Transferencia a BCP» / «Transferencia desde Interbank»). No guarda: guarda quien llama.
    @discardableResult
    static func insertNewPair(
        _ legs: Legs,
        source: Account,
        destination: Account,
        date: Date,
        note: String,
        tags: [Tag],
        context: ModelContext
    ) -> (out: TransactionItem, in: TransactionItem) {
        let outTransaction = TransactionItem(
            date: date,
            amount: legs.outAmount,
            currencyCode: source.currencyCode,
            note: note.isEmpty ? L10n.Transfer.transferTo(destination.name) : note,
            tags: tags,
            exchangeRate: abs(legs.outRate),
            amountInPreferredCurrency: legs.outAmountInPreferred,
            preferredCurrencyCode: legs.preferredCode,
            isExchangeRateProvisional: !legs.outIsExact
        )
        outTransaction.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer

        let inTransaction = TransactionItem(
            date: date,
            amount: legs.inAmount,
            currencyCode: destination.currencyCode,
            note: note.isEmpty ? L10n.Transfer.transferFrom(source.name) : note,
            tags: tags,
            exchangeRate: abs(legs.inRate),
            amountInPreferredCurrency: legs.inAmountInPreferred,
            preferredCurrencyCode: legs.preferredCode,
            isExchangeRateProvisional: !legs.inIsExact
        )
        inTransaction.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer

        AltaDeMovimiento.insertar(
            outTransaction, cuenta: source, categoria: legs.outflowSubcategory.safeCategory,
            subcategoria: legs.outflowSubcategory, en: context)
        AltaDeMovimiento.insertar(
            inTransaction, cuenta: destination, categoria: legs.inflowSubcategory.safeCategory,
            subcategoria: legs.inflowSubcategory, en: context)

        let pairID = NewTransactionViewModel.resolveTransferPairID(candidates: [])
        outTransaction.transferPairID = pairID
        inTransaction.transferPairID = pairID
        return (outTransaction, inTransaction)
    }
}
