//
//  CalendarioOpcionALogicaTests.swift
//  YalaTests
//
//  Calendario de Pagos planificados, opción A (Jürgen, 29-nov-2026): el mosaico de logos de cada celda, la marca de
//  estado del día, las tres cápsulas del mes y el total del día elegido.
//

import Foundation
import Testing
@testable import Yala

@Suite("Calendario de pagos · opción A: mosaico, marca del día y totales")
struct CalendarioOpcionALogicaTests {

    private typealias L = ScheduledPaymentCalendarLogic

    // MARK: Mosaico

    @Test("Sin pagos no hay mosaico")
    func sinPagos() {
        #expect(L.mosaic(count: 0) == nil)
    }

    @Test("Un pago: un logo de 26 pt, sin rejilla")
    func unPago() {
        #expect(L.mosaic(count: 1) == L.Mosaic(logos: 1, overflow: 0, diameter: 26, isGrid: false))
    }

    @Test("De 2 a 4 pagos: rejilla con todos los logos a 20 pt", arguments: [2, 3, 4])
    func deDosACuatro(count: Int) {
        #expect(L.mosaic(count: count) == L.Mosaic(logos: count, overflow: 0, diameter: 20, isGrid: true))
    }

    @Test("Con 5 o más: tres logos y «+N» con el resto", arguments: [(5, 2), (6, 3), (12, 9)])
    func cincoOMas(count: Int, overflow: Int) {
        #expect(L.mosaic(count: count) == L.Mosaic(logos: 3, overflow: overflow, diameter: 20, isGrid: true))
    }

    // MARK: Marca del día

    @Test("Vencido manda: basta uno, aunque el resto esté pagado")
    func vencidoPrimero() {
        #expect(L.dayMark([.paid, .overdue, .paid]) == .overdue)
        #expect(L.dayMark([.pending, .overdue]) == .overdue)
    }

    @Test("Todo pagado lleva ✓; con algo pendiente y nada vencido, sin marca")
    func todoPagado() {
        #expect(L.dayMark([.paid, .paid]) == .allPaid)
        #expect(L.dayMark([.paid, .pending]) == nil)
        #expect(L.dayMark([.pending]) == nil)
        #expect(L.dayMark([]) == nil)
    }

    // MARK: Cápsulas del mes

    private static func item(
        _ amount: Double, _ currency: String = "PEN", income: Bool = false, active: Bool = true,
        paid: Bool = false, skipped: Bool = false, overdue: Bool = false
    ) -> L.MonthItem {
        L.MonthItem(
            amount: amount, currencyCode: currency, isIncome: income, isActive: active,
            isPaid: paid, isSkipped: skipped, isOverdue: overdue
        )
    }

    @Test("Pagado, por pagar y vencido suman cada uno lo suyo")
    func tresCapsulas() {
        let totals = L.monthTotals([
            Self.item(100, paid: true),
            Self.item(50, paid: true),
            Self.item(30),
            Self.item(20, overdue: true),
            Self.item(5, overdue: true),
        ]) { amount, _ in amount }
        #expect(totals == L.MonthTotals(paid: 150, toPay: 30, overdue: 25))
    }

    @Test("Fuera de las cápsulas: ingresos, fechas saltadas y lo pendiente de un pago pausado")
    func loQueNoCuenta() {
        let totals = L.monthTotals([
            Self.item(2_000, income: true),
            Self.item(40, skipped: true),
            Self.item(60, active: false),
            Self.item(70, active: false, overdue: true),
            Self.item(10, active: false, paid: true), // lo pagado cuenta aunque el pago ya no esté activo
        ]) { amount, _ in amount }
        #expect(totals == L.MonthTotals(paid: 10, toPay: 0, overdue: 0))
    }

    @Test("Cada importe se convierte a la divisa de las cápsulas")
    func conviertePorDivisa() {
        let totals = L.monthTotals([
            Self.item(10, "USD"),
            Self.item(5, "PEN"),
        ]) { amount, currency in currency == "USD" ? amount * 3.75 : amount }
        #expect(totals.toPay == 42.5)
    }

    @Test("Las tres cápsulas suman lo mismo que la cabecera (pagado + pendiente)")
    func cuadraConLaCabecera() {
        let items = [Self.item(100, paid: true), Self.item(30), Self.item(20, overdue: true), Self.item(9, skipped: true)]
        let totals = L.monthTotals(items) { amount, _ in amount }
        #expect(totals.paid + totals.toPay + totals.overdue == 150)
    }

    // MARK: Total del día

    @Test("El total del día va por divisa, en el orden en que aparecen")
    func totalDelDia() {
        let totals = L.dayTotals([(25.9, "PEN"), (17.99, "USD"), (69.9, "PEN"), (-480, "PEN")])
        #expect(totals.map(\.currencyCode) == ["PEN", "USD"])
        #expect(abs(totals[0].value - 575.8) < 0.0001)
        #expect(totals[1].value == 17.99)
    }

    @Test("Sin pagos, sin total")
    func totalDelDiaVacio() {
        #expect(L.dayTotals([]).isEmpty)
    }
}
