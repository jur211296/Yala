//
//  SaldoInicialEnCuotasService.swift
//  Yala
//
//  Guarda, cambia y deshace una parte del saldo inicial de una tarjeta pasada a cuotas (card YAL-399). Qué es una parte y
//  cómo se reparte el dinero lo dice `SaldoInicialEnCuotasLogic`; aquí solo se escribe. Cada operación deja la suma del
//  saldo inicial y sus partes igual que antes, al céntimo, y guarda una sola vez: si el guardado falla, se deshace todo.
//

import Foundation
import SwiftData

@MainActor
enum SaldoInicialEnCuotasService {

    static func esParte(_ item: TransactionItem) -> Bool {
        SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: item.balanceAdjustmentType,
                                          installmentCount: item.installmentCount)
    }

    static func ofrecePasar(_ item: TransactionItem) -> Bool {
        SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: item.balanceAdjustmentType,
                                              esTarjeta: CompraEnCuotasService.esTarjeta(item.account),
                                              amount: item.amount)
    }

    /// El saldo inicial de la cuenta (la línea de la tarjeta) a la que pertenece `item`.
    static func saldoInicial(de account: Account?) -> TransactionItem? {
        guard let account else { return nil }
        return (account.transactions ?? []).first {
            !$0.isDeleted && $0.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial
        }
    }

    /// Las partes en cuotas de una cuenta.
    static func partes(de account: Account?) -> [TransactionItem] {
        guard let account else { return [] }
        return (account.transactions ?? []).filter { !$0.isDeleted && esParte($0) }
    }

    // MARK: - Escribir

    /// Pasa `monto` del saldo inicial a una parte en cuotas nueva. Devuelve la parte, o `nil` si no se pudo guardar.
    @discardableResult
    static func pasar(de saldoInicial: TransactionItem, monto: Double, cuotas: Int, proximaCuota: Date,
                      context: ModelContext, calendar: Calendar = .current) -> TransactionItem? {
        let disponible = SaldoInicialEnCuotasLogic.disponible(saldoInicial: saldoInicial.amount)
        guard SaldoInicialEnCuotasLogic.problema(monto: monto, cuotas: cuotas, disponible: disponible) == nil,
              let account = saldoInicial.account
        else { return nil }
        let reparto = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial.amount, monto: monto)
        let parte = TransactionItem(
            date: saldoInicial.date,
            amount: reparto.parte,
            currencyCode: saldoInicial.currencyCode,
            note: SaldoInicialCuotasText.nota,
            amountInPreferredCurrency: reparto.parte,
            preferredCurrencyCode: saldoInicial.currencyCode,
            // Marcador: `recalculatePreferredCurrency`, justo abajo, convierte y decide la calidad de verdad.
            isExchangeRateProvisional: true
        )
        parte.account = account
        parte.subcategory = saldoInicial.subcategory
        parte.category = saldoInicial.category
        parte.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoParte
        escribirCuotas(parte, cuotas: cuotas, proximaCuota: proximaCuota, calendar: calendar)
        context.insert(parte)
        parte.recalculatePreferredCurrency(context: context)
        saldoInicial.amount = reparto.saldoInicial
        saldoInicial.recalculatePreferredCurrency(context: context)
        return guardar(context) ? parte : nil
    }

    /// Cambia el monto, las cuotas o la próxima cuota de una parte. La diferencia vuelve al saldo inicial (o sale de él).
    @discardableResult
    static func cambiar(_ parte: TransactionItem, monto: Double, cuotas: Int, proximaCuota: Date,
                        context: ModelContext, calendar: Calendar = .current) -> Bool {
        let saldoInicial = saldoInicial(de: parte.account)
        let disponible = SaldoInicialEnCuotasLogic.disponible(saldoInicial: saldoInicial?.amount ?? 0,
                                                             parteActual: parte.amount)
        guard SaldoInicialEnCuotasLogic.problema(monto: monto, cuotas: cuotas, disponible: disponible) == nil
        else { return false }
        let reparto = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial?.amount ?? 0,
                                                        parteActual: parte.amount, monto: monto)
        if parte.amount != reparto.parte {
            parte.amount = reparto.parte
            parte.recalculatePreferredCurrency(context: context)
        }
        escribirCuotas(parte, cuotas: cuotas, proximaCuota: proximaCuota, calendar: calendar)
        if let saldoInicial, saldoInicial.amount != reparto.saldoInicial {
            saldoInicial.amount = reparto.saldoInicial
            saldoInicial.recalculatePreferredCurrency(context: context)
        } else if saldoInicial == nil, reparto.saldoInicial != 0, let account = parte.account {
            // El saldo inicial se borró: lo que sale de la parte vuelve a uno nuevo, o lo que debes cambiaría.
            guard let sub = parte.subcategory
                    ?? InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
            else {
                context.rollback()
                return false
            }
            _ = InitialBalanceService.setInitialBalance(amount: reparto.saldoInicial, for: account, subcategory: sub,
                                                        allTransactions: account.transactions ?? [], context: context)
        }
        return guardar(context)
    }

    /// Devuelve la parte entera al saldo inicial y la borra. Si el saldo inicial ya no existe, la parte pasa a serlo.
    @discardableResult
    static func devolver(_ parte: TransactionItem, context: ModelContext) -> Bool {
        if let saldoInicial = saldoInicial(de: parte.account) {
            saldoInicial.amount = SaldoInicialEnCuotasLogic.alDevolver(saldoInicial: saldoInicial.amount,
                                                                       parte: parte.amount)
            saldoInicial.recalculatePreferredCurrency(context: context)
            context.delete(parte)
        } else {
            parte.installmentCount = nil
            parte.installmentAnnualRate = nil
            parte.installmentFirstDueDate = nil
            parte.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoSaldoInicial
            parte.note = L10n.Account.initialBalanceNote
        }
        return guardar(context)
    }

    /// Las partes comparten la fecha del saldo inicial: cuando este se mueve (otro primer movimiento, una importación de
    /// registros más viejos), se mueven con él. Sin guardar: lo hace quien movió el saldo inicial.
    static func alinearFechas(de account: Account, a fecha: Date, en transacciones: [TransactionItem],
                              context: ModelContext) {
        let id = account.persistentModelID
        for parte in transacciones where parte.account?.persistentModelID == id && !parte.isDeleted && esParte(parte)
            && parte.date != fecha {
            parte.date = fecha
            parte.recalculatePreferredCurrency(context: context)
        }
    }

    // MARK: - Privado

    private static func escribirCuotas(_ parte: TransactionItem, cuotas: Int, proximaCuota: Date, calendar: Calendar) {
        parte.installmentCount = cuotas
        parte.installmentAnnualRate = nil
        parte.installmentFirstDueDate = calendar.startOfDay(for: proximaCuota)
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
            print("SaldoInicialEnCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }
}
