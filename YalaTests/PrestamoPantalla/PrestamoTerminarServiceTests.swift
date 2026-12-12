//
//  PrestamoTerminarServiceTests.swift
//  YalaTests
//
//  «Terminar el préstamo» con datos (YAL-394): registra hoy un gasto por el capital pendiente en la cuenta del
//  préstamo, lo deja terminado y apagado, retira lo que esperaba en la Bandeja y baja el saldo de la cuenta en
//  exactamente ese capital. En su propio fichero porque pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Préstamo · Terminar con datos", .serialized)
struct PrestamoTerminarServiceTests {

    private struct Escena {
        let context: ModelContext
        let cuenta: Account
        let pago: ScheduledPayment
        let datos: PrestamoBancoLogic.Datos
    }

    /// 10,000 al 18.5 % en 24 cuotas desde BCP Soles, con 8 cuotas pagadas (la novena aún por venir).
    private func montar(pagadas: Int = 8) throws -> Escena {
        let context = try makeTestContext()
        iCloudSyncService.shared._testReset()
        let cuenta = makeTestAccount(context: context, name: "BCP Soles", currencyCode: "PEN")
        let categoria = makeTestCategory(context: context, name: "Deudas")
        let sub = makeTestSubcategory(context: context, name: "Préstamos", category: categoria)
        try context.save()

        let calendar = Calendar.current
        var b = PrestamoBorrador()
        b.montoTexto = "10000"
        b.teaTexto = "18.5"
        b.cuotas = 24
        b.diaDePago = 15
        let enDosMeses = calendar.date(byAdding: .month, value: 2, to: .now) ?? .now
        b.primeraCuota = PrestamoBancoLogic.conDiaDePago(15, enElMesDe: enDosMeses, calendar: calendar)
        let datos = try #require(b.datos(monto: b.monto))
        let pago = try AsistentePrestamoCreador.crear(
            nombre: "Préstamo BCP", datos: datos, borrador: b, cuentaID: cuenta.persistentModelID,
            subcategoriaID: sub.persistentModelID, extras: ScheduledPaymentWizardExtras(), defaultCurrencyCode: "PEN",
            in: context)
        // Las 8 primeras ya van pagadas: la próxima es la novena (sus fechas caen en el futuro, así nada vence hoy).
        pago.nextDueDate = PrestamoBancoLogic.proximoVencimiento(datos, pagadas: pagadas, calendar: calendar)
        try context.save()
        return Escena(context: context, cuenta: cuenta, pago: pago, datos: datos)
    }

    private func gastos(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.amount < 0 }
    }

    private func pendientes(_ context: ModelContext, de pago: ScheduledPayment) throws -> [InboxDraft] {
        let id = pago.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>()).filter {
            $0.sourceScheduledPaymentID == id && $0.statusRaw == "pending"
        }
    }

    private func terminar(_ e: Escena) throws -> TransactionItem {
        DraftService.shared.setContext(e.context)
        defer { DraftService.shared.setContext(nil) }
        return try PrestamoTerminarService.terminar(
            e.pago, note: "Pago final · Préstamo BCP", draftService: DraftService.shared,
            currencyConverter: CurrencyConverter(), context: e.context)
    }

    @Test("registra hoy un gasto por el capital pendiente, al centavo, en la cuenta y la categoría del préstamo")
    func registraElCapital() throws {
        let e = try montar()
        let filas = try #require(e.datos.plan).filas
        let antes = try gastos(e.context).count

        let registro = try terminar(e)

        #expect(CuotasCalculo.cents(registro.amount) == -CuotasCalculo.cents(filas[7].saldo))
        #expect(registro.account?.persistentModelID == e.cuenta.persistentModelID)
        #expect(registro.subcategory?.name == "Préstamos")
        #expect(registro.note == "Pago final · Préstamo BCP")
        #expect(Calendar.current.isDateInToday(registro.date))
        #expect(registro.scheduledPaymentID == e.pago.id.uuidString)
        #expect(try gastos(e.context).count == antes + 1, "un solo gasto nuevo")
    }

    @Test("el préstamo queda terminado y apagado, con la fecha tras la última cuota")
    func quedaTerminado() throws {
        let e = try montar()
        try terminar(e)

        #expect(!e.pago.isActive)
        #expect(e.pago.isScheduleFinished)
        #expect(!e.pago.isPausedByUser, "terminado no es pausado")
        let tras = CuotasCalculo.fecha(cuota: 25, primera: e.datos.primerVencimiento, calendar: .current)
        #expect(Calendar.current.isDate(e.pago.nextDueDate, inSameDayAs: tras))
        let avance = try #require(PrestamoBancoLogic.avance(e.datos, nextDueDate: e.pago.nextDueDate, calendar: .current))
        #expect(avance.terminado)
        #expect(PrestamoTerminarLogic.plan(e.datos, nextDueDate: e.pago.nextDueDate, calendar: .current) == nil)
        let pagado = try #require(e.pago.lastPaidDate)
        #expect(Calendar.current.isDateInToday(pagado))
    }

    @Test("retira las cuotas que esperaban en la Bandeja: ya están cubiertas")
    func sinBorradoresPendientes() throws {
        let e = try montar()
        let fecha = e.pago.nextDueDate
        _ = ScheduledPaymentDraftService.createDraftForOccurrence(from: e.pago, date: fecha, context: e.context)
        try e.context.save()
        #expect(try pendientes(e.context, de: e.pago).count == 1)

        try terminar(e)

        #expect(try pendientes(e.context, de: e.pago).isEmpty)
    }

    @Test("el pendiente de una cuota atrasada se queda: el capital la da por pagada y el pago final no la cubre")
    func pendienteAtrasadoSeQueda() throws {
        let e = try montar()
        let octava = PrestamoBancoLogic.proximoVencimiento(e.datos, pagadas: 7, calendar: .current)
        let atrasado = ScheduledPaymentDraftService.createDraftForOccurrence(from: e.pago, date: octava, context: e.context)
        let vigente = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: e.pago, date: e.pago.nextDueDate, context: e.context)
        try e.context.save()
        #expect(try pendientes(e.context, de: e.pago).count == 2)

        try terminar(e)

        let quedan = try pendientes(e.context, de: e.pago)
        #expect(quedan.count == 1)
        #expect(quedan.first?.persistentModelID == atrasado.persistentModelID)
        #expect(vigente.isDeleted || vigente.modelContext == nil)
    }

    @Test("la fecha de pago no retrocede")
    func fechaDePagoNoRetrocede() throws {
        let e = try montar()
        let futura = try #require(Calendar.current.date(byAdding: .day, value: 20, to: .now))
        e.pago.lastPaidDate = futura
        try e.context.save()

        try terminar(e)

        let pagado = try #require(e.pago.lastPaidDate)
        #expect(pagado >= Calendar.current.startOfDay(for: futura))
    }

    @Test("el saldo de la cuenta baja exactamente el capital pendiente")
    func saldoDeLaCuenta() throws {
        let e = try montar()
        let filas = try #require(e.datos.plan).filas
        let todas = { try e.context.fetch(FetchDescriptor<TransactionItem>()) }
        let antes = AccountBalanceCalculator.currentBalance(for: e.cuenta, allTransactions: try todas(),
                                                            converter: CurrencyConverter())

        try terminar(e)

        let despues = AccountBalanceCalculator.currentBalance(for: e.cuenta, allTransactions: try todas(),
                                                              converter: CurrencyConverter())
        let baja = NSDecimalNumber(decimal: antes - despues).doubleValue
        #expect(CuotasCalculo.cents(baja) == CuotasCalculo.cents(filas[7].saldo))
    }

    @Test("terminado, no se puede volver a terminar ni registra otro gasto")
    func noSeTerminaDosVeces() throws {
        let e = try montar()
        try terminar(e)
        let despues = try gastos(e.context).count
        #expect(throws: PrestamoTerminarService.Fallo.nadaQueTerminar) { try terminar(e) }
        #expect(try gastos(e.context).count == despues)
    }
}
