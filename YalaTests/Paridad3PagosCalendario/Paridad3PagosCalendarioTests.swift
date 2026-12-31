//
//  Paridad3PagosCalendarioTests.swift
//  YalaTests
//
//  Paridad app y web, pagos planificados, tercera ola (YAL-873). Los pares de la web viven en
//  `webapp/test/paridad3-pagos-calendario/`.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Paridad app y web: pagos y cuotas (YAL-873)", .serialized)
@MainActor
struct Paridad3PagosCalendarioTests {

    private func day(_ day: Int, hour: Int = 0) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour)))
    }

    // MARK: - PAGO-51: el mismo día, por nombre

    @Test("Dos pagos del mismo día salen por nombre, sin mirar la hora ni las mayúsculas, como en la web")
    func mismoDia_porNombre() throws {
        struct Row { let name: String; let date: Date }
        let rows = [
            Row(name: "internet", date: try day(5, hour: 1)), Row(name: "Zapatos", date: try day(4)),
            Row(name: "Óptica", date: try day(5)), Row(name: "Agua", date: try day(5, hour: 9)),
            Row(name: "Ropa", date: try day(5)),
        ]
        let sections = ScheduledPaymentListLogic.sections(rows, date: \.date, name: \.name, state: { _ in .paid })
        #expect(sections.first?.items.map(\.name) == ["Zapatos", "Agua", "internet", "Óptica", "Ropa"])
    }

    // MARK: - PAGO-47: pagado es tener un registro

    @Test("Borrado el registro de un borrador aprobado, la fecha vuelve a deberse, como en la web")
    func borradoElRegistro_vuelveADeberse() throws {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let payment = ScheduledPayment(name: "Luz", amount: 95, currencyCode: "PEN", account: account,
                                       nextDueDate: try day(20), dayOfMonth: 20)
        context.insert(payment)
        let registro = TransactionItem(
            date: try day(20, hour: 12), amount: -97.4, currencyCode: "PEN", note: "Luz", account: account)
        context.insert(registro)
        let borrador = InboxDraft(note: "Luz", amount: -97.4, date: try day(20, hour: 12), account: account,
                                  sourceType: .scheduledPayment, status: .approved)
        borrador.sourceScheduledPaymentID = payment.id.uuidString
        borrador.approvedTransaction = registro
        context.insert(borrador)
        registro.scheduledPaymentID = payment.id.uuidString
        try context.save()

        let enero = try day(1)
        let pagado = ScheduledPaymentPaidStatusHelper.loadPaidAmounts(for: [payment], month: enero, context: context)
        #expect(pagado[payment.id.uuidString]?.map(\.amount) == [97.4], "una sola vez, con lo que costó")

        context.delete(registro)
        try context.save()
        #expect(ScheduledPaymentPaidStatusHelper.loadPaidStatus(for: [payment], month: enero, context: context).isEmpty)
    }

    // MARK: - PAGO-75: los topes de la web en el formulario de cuotas

    @Test("La fecha de la compra va de hace diez años a ahora, y una guardada más antigua no se mueve")
    func fechaDeLaCompra() throws {
        let calendar = Calendar.current
        let ahora = try day(15, hour: 10)
        let hoy = calendar.startOfDay(for: ahora)
        let rango = CompraEnCuotasLogic.fechasDeCompra(hasta: ahora, elegida: ahora, calendar: calendar)
        #expect(rango.upperBound == ahora)
        #expect(calendar.dateComponents([.day], from: rango.lowerBound, to: hoy).day == 3650)

        let vieja = try #require(calendar.date(byAdding: .year, value: -12, to: hoy))
        #expect(CompraEnCuotasLogic.fechasDeCompra(hasta: ahora, elegida: vieja, calendar: calendar).contains(vieja))
    }

    @Test("La TEA y la descripción tienen los topes de la web")
    func teaYDescripcion() {
        #expect(CompraEnCuotasLogic.teaMaxima == PrestamoBancoLogic.teaMaxima)
        #expect(CompraEnCuotasLogic.teaMaxima == 10)
        #expect(CompraEnCuotasLogic.descripcionMaxima == 500)
    }
}
