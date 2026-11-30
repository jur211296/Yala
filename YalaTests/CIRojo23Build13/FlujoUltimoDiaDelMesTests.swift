//
//  FlujoUltimoDiaDelMesTests.swift
//  YalaTests
//
//  CI rojo de 2.3 antes de la build 13 (30-nov-2026): cuatro pruebas del flujo de caja usaban el reloj y caían el
//  último día del mes (la regla `ahora-fijo-en-pruebas`). Esta suite fija con fechas fijas lo que hace el
//  calculador un día cualquiera y el último del mes, que es diseño y no un bug: sin días por delante, el mes en curso
//  no proyecta, y lo vencido sin registrar se proyecta mañana (`FlujoMotorMesEntrada`, «una vencida el último día del
//  mes cae en el siguiente»).
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("CI rojo 2.3 · el flujo de caja el último día del mes")
struct FlujoUltimoDiaDelMesTests {

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return cal
    }

    private func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private func proyeccionManual(now: Date) -> CashFlowProjection {
        let ingreso = CashFlowLine(
            name: "Sueldo", isIncome: true, sortOrder: 0, estimationMethod: .manual, manualAmount: 5000,
            category: YalaCategory(name: "Sueldo", colorHex: "#000000", isIncome: true), subcategory: nil,
            scheduledPayment: nil
        )
        let gasto = CashFlowLine(
            name: "Alquiler", isIncome: false, sortOrder: 1, estimationMethod: .manual, manualAmount: 1500,
            category: YalaCategory(name: "Alquiler", colorHex: "#000000", isIncome: false), subcategory: nil, scheduledPayment: nil
        )
        return CashFlowProjectionCalculator.calculate(
            plan: CashFlowPlan(name: "Plan", startingBalance: 0), lines: [ingreso, gasto], transactions: [],
            allExpenseCategories: [], scheduledPayments: [],
            monthsBack: 0, monthsAhead: 1,
            currencyCode: "USD", converter: MockCurrencyConverter(), now: now, calendar: calendar
        )
    }

    private func proyeccionPagoMensual(now: Date) -> CashFlowProjection {
        let inicioMes = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let pago = ScheduledPayment(
            name: "Alquiler", amount: 100, currencyCode: "USD", transactionType: "expense",
            isRecurring: true, recurrenceType: "monthly", recurrenceInterval: 1,
            nextDueDate: calendar.date(byAdding: .day, value: 9, to: inicioMes) ?? now,
            paymentCategory: "recurring", isActive: true
        )
        pago.createdAt = calendar.date(byAdding: .year, value: -1, to: inicioMes) ?? now
        let linea = CashFlowLine(
            name: "Alquiler", isIncome: false, sortOrder: 0, estimationMethod: .scheduled, manualAmount: nil,
            category: nil, subcategory: nil, scheduledPayment: pago
        )
        return CashFlowProjectionCalculator.calculate(
            plan: CashFlowPlan(name: "Plan", startingBalance: 0), lines: [linea], transactions: [],
            allExpenseCategories: [], scheduledPayments: [pago],
            monthsBack: 0, monthsAhead: 1,
            currencyCode: "PEN", converter: MockCurrencyConverter(fixedRate: 3.75), now: now, calendar: calendar
        )
    }

    // Un día cualquiera del mes: el mes en curso proyecta sus líneas y el que viene tiene un solo pago.
    @Test(arguments: [15, 29])
    func unDiaCualquiera_elMesEnCursoProyectaSusLineas(dia: Int) {
        let manual = proyeccionManual(now: fecha(2026, 11, dia))
        #expect(manual.months[0].totalIncome == 5000)
        #expect(abs(manual.months[0].netFlow - 3500) < 0.01)

        let pago = proyeccionPagoMensual(now: fecha(2026, 11, dia))
        #expect(abs(pago.months[0].totalExpense - 375) < 0.001)
        #expect(abs(pago.months[1].totalExpense - 375) < 0.001)
    }

    // El último día del mes no quedan días que proyectar: el mes en curso se queda en lo real (aquí, nada).
    @Test func ultimoDia_elMesEnCursoNoProyecta() {
        let manual = proyeccionManual(now: fecha(2026, 11, 30))
        #expect(manual.months[0].totalIncome == 0)
        #expect(manual.months[0].netFlow == 0)
        #expect(manual.months[1].totalIncome == 5000)
    }

    // Y el pago vencido sin registrar se proyecta mañana, que ya es el mes que viene: ese mes lleva dos pagos.
    @Test func ultimoDia_elPagoVencidoPasaAlMesQueViene() {
        let pago = proyeccionPagoMensual(now: fecha(2026, 11, 30))
        #expect(pago.months[0].totalExpense == 0)
        #expect(abs(pago.months[1].totalExpense - 750) < 0.001)
        #expect(abs((pago.months[1].expenseLines.first?.plannedAmount ?? 0) - 375) < 0.001)
    }

    // El día 1 todo vuelve a la normalidad.
    @Test func primerDia_vuelveALaNormalidad() {
        let manual = proyeccionManual(now: fecha(2026, 12, 1))
        #expect(manual.months[0].totalIncome == 5000)
        let pago = proyeccionPagoMensual(now: fecha(2026, 12, 1))
        #expect(abs(pago.months[1].totalExpense - 375) < 0.001)
    }
}
