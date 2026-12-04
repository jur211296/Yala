//
//  FechaDeInicioTests.swift
//  YalaTests
//
//  Un pago planificado con fecha de inicio futura no enseña fechas anteriores a ese inicio, ni en el calendario, ni en
//  la lista, ni en los totales (Jürgen, 29-nov-2026; ticket `scheduled-payment-start-date-is-ignored-by-the-calendar`).
//  Todos leen las fechas de `ScheduledPaymentDateCalculator.paymentDatesInMonth` con `dateCalculatorParams`.
//

import Foundation
import Testing
@testable import Yala

@Suite("Pagos planificados · ninguna fecha antes del inicio")
struct FechaDeInicioTests {

    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return cal
    }()

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
    }

    /// Hoy fijo: 29 de noviembre de 2026.
    private static let today = day(2026, 11, 29)

    private static func dates(_ payment: ScheduledPayment, _ y: Int, _ m: Int) -> [Date] {
        var params = payment.dateCalculatorParams
        params.today = today
        return ScheduledPaymentDateCalculator.paymentDatesInMonth(params: params, month: day(y, m, 1), calendar: calendar)
    }

    /// Mensual, día 15, creado hoy con inicio dentro de dos meses (15 de enero).
    private static func mensualConInicioFuturo() -> ScheduledPayment {
        let payment = ScheduledPayment(
            name: "Gimnasio", amount: 150, currencyCode: "PEN",
            recurrenceType: "monthly", nextDueDate: day(2027, 1, 15), dayOfMonth: 15
        )
        payment.createdAt = today
        return payment
    }

    @Test("Mensual con inicio dentro de dos meses: nada antes del inicio, y sí desde el inicio")
    func mensualSinFechasAntesDelInicio() {
        let payment = Self.mensualConInicioFuturo()
        #expect(Self.dates(payment, 2026, 12).isEmpty, "diciembre es anterior al inicio")
        #expect(Self.dates(payment, 2027, 1) == [Self.day(2027, 1, 15)])
        #expect(Self.dates(payment, 2027, 2) == [Self.day(2027, 2, 15)])
    }

    @Test("Control: sin el límite del inicio, diciembre sí salía (es lo que se arregla)")
    func controlSinLimite() {
        let payment = Self.mensualConInicioFuturo()
        var params = payment.dateCalculatorParams
        params.today = Self.today
        params.startDate = nil
        let december = ScheduledPaymentDateCalculator.paymentDatesInMonth(
            params: params, month: Self.day(2026, 12, 1), calendar: Self.calendar
        )
        #expect(december == [Self.day(2026, 12, 15)])
    }

    @Test("Semanal con inicio futuro: el mes del inicio solo enseña desde ese día")
    func semanalCortaDentroDelMes() {
        // Lunes (2) desde el 18 de enero de 2027.
        let payment = ScheduledPayment(
            name: "Clases", amount: 40, currencyCode: "PEN",
            recurrenceType: "weekly", nextDueDate: Self.day(2027, 1, 18), selectedWeekdays: "2"
        )
        payment.createdAt = Self.today
        #expect(Self.dates(payment, 2027, 1) == [Self.day(2027, 1, 18), Self.day(2027, 1, 25)])
        #expect(Self.dates(payment, 2026, 12).isEmpty)
    }

    @Test("Pago de una vez con fecha futura: solo su fecha, ningún mes antes")
    func unaVezConFechaFutura() {
        let payment = ScheduledPayment(
            name: "Matrícula", amount: 950, currencyCode: "PEN",
            isRecurring: false, nextDueDate: Self.day(2027, 2, 10)
        )
        payment.createdAt = Self.today
        #expect(Self.dates(payment, 2026, 12).isEmpty)
        #expect(Self.dates(payment, 2027, 1).isEmpty)
        #expect(Self.dates(payment, 2027, 2) == [Self.day(2027, 2, 10)])
    }

    @Test("Una fecha vencida sin pagar sigue saliendo: el borrador de la Bandeja no mueve la próxima fecha")
    func vencidaSinPagarSigue() {
        // Creado el 1 de noviembre, vence el 5 y no se ha pagado: `nextDueDate` sigue en el 5.
        let payment = ScheduledPayment(
            name: "Alquiler", amount: 2_200, currencyCode: "PEN",
            recurrenceType: "monthly", nextDueDate: Self.day(2026, 11, 5), dayOfMonth: 5
        )
        payment.createdAt = Self.day(2026, 11, 1)
        #expect(Self.dates(payment, 2026, 11) == [Self.day(2026, 11, 5)])
    }

    @Test("Con pagos hechos la próxima fecha ya no es el inicio: las fechas pagadas siguen en su mes")
    func conPagosNoLimita() {
        // Creado el 1 de septiembre; pagó septiembre, octubre y noviembre, así que la próxima fecha es diciembre.
        let payment = ScheduledPayment(
            name: "Netflix", amount: 45, currencyCode: "PEN",
            recurrenceType: "monthly", nextDueDate: Self.day(2026, 12, 20), dayOfMonth: 20
        )
        payment.createdAt = Self.day(2026, 9, 1)
        payment.lastPaidDate = Self.day(2026, 11, 20)
        #expect(payment.knownStartDate == nil)
        #expect(Self.dates(payment, 2026, 10) == [Self.day(2026, 10, 20)])
    }

    @Test("Una fecha que ya pasó y quedó antes de la próxima sigue: pudo pagarse con un movimiento enlazado")
    func pasadaProcesadaSinLastPaidSigue() {
        // `processDuePayments` avanza la próxima fecha sin escribir `lastPaidDate` cuando ya hay un movimiento enlazado
        // a esa fecha (`hasLinkedTransaction`). Así queda el «Internet» de la semilla de desarrollo: pagado el 25 de
        // noviembre, próxima fecha el 25 de diciembre. El 25 de noviembre tiene que seguir saliendo, como pagado.
        let payment = ScheduledPayment(
            name: "Internet", amount: 90, currencyCode: "PEN",
            recurrenceType: "monthly", nextDueDate: Self.day(2026, 12, 25), dayOfMonth: 25
        )
        payment.createdAt = Self.day(2026, 11, 1)
        #expect(payment.knownStartDate == Self.day(2026, 12, 25))
        #expect(Self.dates(payment, 2026, 11) == [Self.day(2026, 11, 25)])
    }

    @Test("Con una fecha saltada tampoco limita: lo saltado sigue en su mes")
    func conSaltoNoLimita() {
        let payment = ScheduledPayment(
            name: "Spotify", amount: 18, currencyCode: "PEN",
            recurrenceType: "monthly", nextDueDate: Self.day(2026, 12, 18), dayOfMonth: 18
        )
        payment.createdAt = Self.day(2026, 10, 1)
        payment.skipDate(Self.day(2026, 11, 18))
        #expect(payment.knownStartDate == nil)
        #expect(Self.dates(payment, 2026, 11) == [Self.day(2026, 11, 18)])
    }
}
