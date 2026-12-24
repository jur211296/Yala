//
//  TarjetaCreadaAMitadDeCicloTests.swift
//  YalaTests
//
//  Una tarjeta apuntada en Yala después de su último corte: su saldo inicial ya venía en el estado de cuenta del banco,
//  así que cuenta como facturado mientras el pago de ese corte siga abierto. Con el pago ya pasado sigue como gastado
//  desde el corte: una tarjeta recién creada nunca dice «Venció».
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Dinero 2/2 · tarjeta creada a mitad de ciclo", .serialized)
@MainActor
struct TarjetaCreadaAMitadDeCicloTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private func dia(_ mes: Int, _ dia: Int, _ hora: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: hora)) ?? .distantPast
    }

    private struct Lectura {
        let estado: CreditCardStatementLogic.Statement
        let linea: CreditCardStatementLogic.BilledStatus
        let ciclo: CreditCardStatementLogic.Cycle
    }

    /// Debo 4,000 (o parte de ellos en cuotas) y apunto la tarjeta el `creada`; el saldo inicial queda el 1 de diciembre.
    private func leer(creada: Date, corte: Int, pago: Int, enCuotas: Bool, hoy: Date? = nil,
                      fecha: Date? = nil) throws -> Lectura {
        let fecha = fecha ?? dia(12, 1)
        var entradas: [CreditCardStatementLogic.Entry] = []
        if enCuotas {
            // 3,600 en 6 cuotas de 600, la próxima el 5 de diciembre.
            let terminos = try #require(CompraEnCuotasLogic.terminos(
                amount: -3_600, installmentCount: 6, annualRate: nil, firstDueDate: dia(12, 5)))
            entradas = [
                .init(date: fecha, amount: -400, isBalanceAdjustment: true, openingRecordedAt: creada),
                .init(date: fecha, amount: -3_600, isBalanceAdjustment: true, installments: terminos,
                      openingRecordedAt: creada),
            ]
        } else {
            entradas = [.init(date: fecha, amount: -4_000, isBalanceAdjustment: true, openingRecordedAt: creada)]
        }
        return try leer(entradas, corte: corte, pago: pago, hoy: hoy ?? creada)
    }

    private func leer(_ entradas: [CreditCardStatementLogic.Entry], corte: Int, pago: Int, hoy: Date) throws -> Lectura {
        let ciclo = try #require(CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: hoy,
                                                                calendar: calendar))
        let estado = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo, now: hoy, calendar: calendar)
        return Lectura(estado: estado, linea: CreditCardStatementLogic.billedStatus(
            billed: estado.billed, cycle: ciclo, now: hoy, calendar: calendar), ciclo: ciclo)
    }

    @Test("Corte 20, pago 5, creada el 3: el saldo inicial ya está facturado", arguments: [false, true])
    func pagoAbierto(enCuotas: Bool) throws {
        let l = try leer(creada: dia(12, 3, 12), corte: 20, pago: 5, enCuotas: enCuotas)
        // Con cuotas, el corte cobra los 400 al contado y la cuota de 600.
        #expect(l.estado.billed == (enCuotas ? 1_000 : 4_000))
        #expect(l.estado.spentSinceStatement == 0)
        #expect(l.linea == .payBy(dia(12, 5)))
        #expect(l.estado.debtToday == 4_000)
        #expect(l.estado.billed + l.estado.unbilled + l.estado.upcomingInstallments == 4_000)
    }

    @Test("Creada el mismo día del pago: sigue abierto", arguments: [false, true])
    func mismoDiaDelPago(enCuotas: Bool) throws {
        let l = try leer(creada: dia(12, 5, 23), corte: 20, pago: 5, enCuotas: enCuotas)
        #expect(l.estado.billed == (enCuotas ? 1_000 : 4_000))
        #expect(l.linea == .payBy(dia(12, 5)))
    }

    @Test("Con el pago ya pasado va al próximo corte y nunca dice «Venció»", arguments: [false, true])
    func pagoPasado(enCuotas: Bool) throws {
        // Corte 10, pago 28, creada el 3 de diciembre: el pago del 28 de noviembre ya pasó.
        let l = try leer(creada: dia(12, 3, 12), corte: 10, pago: 28, enCuotas: enCuotas)
        #expect(l.estado.billed == 0)
        #expect(l.linea == .settled)
        #expect(l.estado.debtToday == 4_000)
        // Y corte 20, pago 5, creada el 8: el saldo lleva fecha del día 1, antes del pago, pero la tarjeta es del 8.
        let tarde = try leer(creada: dia(12, 8, 12), corte: 20, pago: 5, enCuotas: enCuotas)
        #expect(tarde.estado.billed == 0)
        #expect(tarde.linea == .settled)
    }

    @Test("Un saldo inicial anterior al corte no cambia", arguments: [false, true])
    func anteriorAlCorte(enCuotas: Bool) throws {
        let l = try leer(creada: dia(12, 8, 12), corte: 20, pago: 5, enCuotas: enCuotas, fecha: dia(11, 1))
        #expect(l.estado.billed == (enCuotas ? 1_000 : 4_000))
        #expect(l.linea == .overdue(dia(12, 5)))
    }

    @Test("Lo que se paga después de crearla baja lo facturado")
    func pagarloLoBaja() throws {
        let l = try leer([
            .init(date: dia(12, 1), amount: -4_000, isBalanceAdjustment: true, openingRecordedAt: dia(12, 3, 12)),
            .init(date: dia(12, 4, 9), amount: 4_000, isBalanceAdjustment: false),
        ], corte: 20, pago: 5, hoy: dia(12, 8, 12))
        #expect(l.estado.billed == 0)
        #expect(l.linea == .settled)
    }

    // MARK: - Con la tarjeta de verdad

    private func tarjeta(creada: Date) throws -> (ModelContext, Account, Subcategory, TransactionItem) {
        let context = try makeTestContext()
        let tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard.fill",
                              type: AccountType.creditCard.rawValue)
        tarjeta.creditCardStatementDay = 20
        tarjeta.creditCardPaymentDay = 5
        context.insert(tarjeta)
        let sub = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context))
        let saldo = InitialBalanceService.setInitialBalance(amount: -4_000, for: tarjeta, subcategory: sub,
                                                            allTransactions: [], context: context)
        saldo.date = dia(12, 1)
        saldo.createdAt = creada
        try context.save()
        return (context, tarjeta, sub, saldo)
    }

    @Test("Editar el importe después no cambia dónde cuenta", arguments: [3, 8])
    func editarElImporte(diaDeAlta: Int) throws {
        let creada = dia(12, diaDeAlta, 12)
        let (context, tarjeta, sub, saldo) = try tarjeta(creada: creada)
        let nuevo = InitialBalanceService.setInitialBalance(amount: -5_000, for: tarjeta, subcategory: sub,
                                                            allTransactions: [saldo], context: context)
        nuevo.date = dia(12, 1)
        try context.save()
        #expect(nuevo.createdAt == creada)
        let l = try leer(CreditCardReminderScheduler.entries(of: tarjeta), corte: 20, pago: 5, hoy: dia(12, 9, 12))
        #expect(l.estado.debtToday == 5_000)
        #expect(l.estado.billed == (diaDeAlta == 3 ? 5_000 : 0))
    }

    @Test("Pasar una parte a cuotas días después: la parte cuenta como el saldo inicial")
    func pasarACuotasDespues() throws {
        let (context, tarjeta, _, saldo) = try tarjeta(creada: dia(12, 3, 12))
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: saldo, monto: 3_600, cuotas: 6, proximaCuota: dia(12, 5), context: context, calendar: calendar))
        parte.createdAt = dia(12, 8, 12)
        try context.save()
        let l = try leer(CreditCardReminderScheduler.entries(of: tarjeta), corte: 20, pago: 5, hoy: dia(12, 4, 12))
        #expect(l.estado.billed == 1_000)
        #expect(l.estado.debtToday == 4_000)
    }

    @Test("Una compra o un ajuste normal posteriores al corte siguen por facturar")
    func loDemasNoCambia() throws {
        let (context, tarjeta, _, _) = try tarjeta(creada: dia(12, 3, 12))
        let compra = TransactionItem(date: dia(12, 3, 9), amount: -250, currencyCode: "PEN", account: tarjeta)
        context.insert(compra)
        let ajuste = TransactionItem(date: dia(12, 3, 9), amount: -50, currencyCode: "PEN", account: tarjeta)
        ajuste.balanceAdjustmentType = InitialBalanceService.typeAdjustment
        context.insert(ajuste)
        try context.save()
        let l = try leer(CreditCardReminderScheduler.entries(of: tarjeta), corte: 20, pago: 5, hoy: dia(12, 4, 12))
        #expect(l.estado.billed == 4_000)
        #expect(l.estado.spentSinceStatement == 300)
    }
}
