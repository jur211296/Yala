//
//  PrestamoAsistenteGuardadoTests.swift
//  YalaTests
//
//  «Nuevo pago planificado» › «Préstamo del banco» guarda un pago planificado mensual con los datos del préstamo, el día
//  de pago elegido y la última cuota como fin (YAL-393); y el desembolso solo se registra si se pidió. En su propio
//  fichero porque pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Préstamo en el asistente · guardado", .serialized)
struct PrestamoAsistenteGuardadoTests {

    private struct Escena {
        let context: ModelContext
        let cuenta: Account
    }

    private func montar() throws -> Escena {
        let context = try makeTestContext()
        iCloudSyncService.shared._testReset()
        let cuenta = makeTestAccount(context: context, name: "BCP Soles", currencyCode: "PEN")
        try context.save()
        return Escena(context: context, cuenta: cuenta)
    }

    private func ingresos(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.amount > 0 }
    }

    /// 10,000 al 18.5 % en 24 cuotas, el día 20, con la primera cuota dentro de dos meses (lejos de la Bandeja).
    private func borrador() -> PrestamoBorrador {
        let calendar = Calendar.current
        var b = PrestamoBorrador()
        b.montoTexto = "10000"
        b.teaTexto = "18.5"
        b.cuotas = 24
        b.diaDePago = 20
        let enDosMeses = calendar.date(byAdding: .month, value: 2, to: .now) ?? .now
        b.primeraCuota = PrestamoBancoLogic.conDiaDePago(20, enElMesDe: enDosMeses, calendar: calendar)
        return b
    }

    @Test("crea un pago mensual con la cuota francesa, el día de pago elegido y la última cuota como fin")
    func creaElPrestamo() throws {
        let e = try montar()
        let b = borrador()
        let datos = try #require(b.datos(monto: b.monto))
        let pago = try AsistentePrestamoCreador.crear(
            nombre: "Préstamo BCP", datos: datos, borrador: b, cuentaID: e.cuenta.persistentModelID,
            subcategoriaID: nil, extras: ScheduledPaymentWizardExtras(), defaultCurrencyCode: "USD", in: e.context)
        #expect(pago.name == "Préstamo BCP")
        #expect(CuotasCalculo.cents(pago.amount) == 49_488)
        #expect(pago.currencyCode == "PEN")
        #expect(pago.isRecurring)
        #expect(pago.recurrenceType == RecurrenceType.monthly.rawValue)
        #expect(pago.dayOfMonth == 20)
        #expect(pago.loanPrincipal == 10_000)
        #expect(pago.loanInstallmentCount == 24)
        let tea = try #require(pago.loanAnnualRate)
        #expect(abs(tea - 0.185) < 0.000_001)
        #expect(Calendar.current.isDate(pago.nextDueDate, inSameDayAs: b.primeraCuota))
        let fin = try #require(pago.endDate)
        #expect(Calendar.current.isDate(fin, inSameDayAs: PrestamoBancoLogic.ultimoVencimiento(datos, calendar: .current)))
        #expect(try ingresos(e.context).isEmpty, "por defecto el desembolso no se registra")
    }

    @Test("ya empezado: la próxima fecha es la de la primera cuota sin pagar, y lo pagado no se registra como gasto")
    func yaEmpezado() throws {
        let e = try montar()
        let calendar = Calendar.current
        var b = borrador()
        let haceSeis = calendar.date(byAdding: .month, value: -6, to: .now) ?? .now
        b.primeraCuota = PrestamoBancoLogic.conDiaDePago(20, enElMesDe: haceSeis, calendar: calendar)
        b.proponerPagadas()
        let pagadas = b.pagadasAGuardar()
        #expect((6...7).contains(pagadas), "seis meses atrás: 6 vencidas, o 7 si la de este mes ya pasó")
        let datos = try #require(b.datos(monto: b.monto))
        let pago = try AsistentePrestamoCreador.crear(
            nombre: "Préstamo BCP", datos: datos, borrador: b, cuentaID: e.cuenta.persistentModelID,
            subcategoriaID: nil, extras: ScheduledPaymentWizardExtras(), defaultCurrencyCode: "PEN", in: e.context)
        #expect(Calendar.current.isDate(
            pago.nextDueDate,
            inSameDayAs: PrestamoBancoLogic.proximoVencimiento(datos, pagadas: pagadas, calendar: calendar)))
        #expect(PrestamoBancoLogic.pagadas(datos, nextDueDate: pago.nextDueDate, calendar: calendar) == pagadas)
        let gastos = try e.context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.amount < 0 }
        #expect(gastos.isEmpty)
    }

    @Test("con «Sí, como ingreso», el desembolso entra en la cuenta con su fecha y el monto financiado")
    func desembolso() throws {
        let e = try montar()
        var b = borrador()
        b.registrarDesembolso = true
        let ayer = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
        b.fechaDesembolso = Calendar.current.startOfDay(for: ayer)
        let datos = try #require(b.datos(monto: b.monto))
        _ = try AsistentePrestamoCreador.crear(
            nombre: "Préstamo BCP", datos: datos, borrador: b, cuentaID: e.cuenta.persistentModelID,
            subcategoriaID: nil, extras: ScheduledPaymentWizardExtras(), defaultCurrencyCode: "PEN", in: e.context)
        let entradas = try ingresos(e.context)
        #expect(entradas.count == 1)
        let ingreso = try #require(entradas.first)
        #expect(ingreso.amount == 10_000)
        #expect(ingreso.account?.persistentModelID == e.cuenta.persistentModelID)
        #expect(Calendar.current.isDate(ingreso.date, inSameDayAs: ayer))
    }

    @Test("una fecha de desembolso futura se registra el día de hoy, nunca después")
    func desembolsoNoFuturo() throws {
        let e = try montar()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        // «Hoy» fijo a media mañana del 15; el desembolso, el 20.
        let hoy = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 10)))
        let veinte = try #require(calendar.date(from: DateComponents(year: 2026, month: 6, day: 20)))
        let ok = AsistentePrestamoCreador.registrarDesembolso(monto: 500, cuenta: e.cuenta, fecha: veinte,
                                                              nombre: "X", context: e.context, hoy: hoy,
                                                              calendar: calendar)
        #expect(ok)
        let ingreso = try #require(try ingresos(e.context).first)
        #expect(calendar.isDate(ingreso.date, inSameDayAs: hoy))
    }
}
