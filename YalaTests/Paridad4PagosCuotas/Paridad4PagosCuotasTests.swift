//
//  Paridad4PagosCuotasTests.swift
//  YalaTests
//
//  Lo que la web tenía y el iPhone no, en pagos y cuotas (YAL-890), con los ejemplos del ticket: cuánto cuestan al mes las
//  suscripciones (PAGO-42), los avisos en el detalle de un pago (PAGO-44) y qué queda por repartir al quitar unas cuotas
//  (PAGO-74).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Paridad 4 · suscripciones al mes", .serialized)
@MainActor
struct Paridad4SuscripcionesAlMesTests {

    private func pago(
        _ nombre: String, _ monto: Double, cada: RecurrenceType = .monthly, intervalo: Int = 1,
        categoria: PaymentCategory = .subscription, tipo: TransactionType = .expense,
        activo: Bool = true, seRepite: Bool = true, variable: Bool = false, divisa: String = "PEN"
    ) -> ScheduledPayment {
        ScheduledPayment(
            name: nombre, amount: monto, currencyCode: divisa, transactionType: tipo.rawValue, isRecurring: seRepite,
            recurrenceType: cada.rawValue, recurrenceInterval: intervalo, nextDueDate: .now,
            paymentCategory: categoria.rawValue, isActive: activo, isVariableAmount: variable)
    }

    private func alMes(_ pagos: [ScheduledPayment]) throws -> ScheduledPaymentsViewModel.SubscriptionsPerMonth? {
        let context = try makeTestContext()
        pagos.forEach(context.insert)
        try context.save()
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        return viewModel.subscriptionsPerMonth(preferredCurrencyCode: "PEN")
    }

    @Test("El ejemplo del ticket: S/ 120 al año son S/ 10 al mes")
    func anual() throws {
        let total = try #require(try alMes([pago("Dominio", 120, cada: .yearly)]))
        #expect(abs(total.amount - 10) < 0.0001)
    }

    @Test("Suma lo mensual y lo repartido; ni pausadas, ni ingresos, ni recurrentes, ni de una sola vez")
    func suma() throws {
        let total = try #require(try alMes([
            pago("Netflix", 45), pago("Dominio", 120, cada: .yearly), pago("Trimestral", 30, intervalo: 3),
            pago("Pausada", 99, activo: false), pago("Ingreso", 500, tipo: .income),
            pago("Alquiler", 2200, categoria: .recurring), pago("Una vez", 80, seRepite: false)
        ]))
        #expect(abs(total.amount - 65) < 0.0001)
        #expect(!total.isEstimate)
    }

    @Test("Una de monto variable marca la cifra como estimada")
    func variable() throws {
        #expect(try alMes([pago("Nube", 20, variable: true)])?.isEstimate == true)
        // La variable de un grupo en la que tu parte es 0 no mueve la cifra.
        #expect(try alMes([pago("Netflix", 45), pago("Nube del grupo", 0, variable: true)])?.isEstimate == false)
    }

    /// Sin tasa guardada, la conversión es aproximada. Pesa sobre lo mostrado: 20 dólares junto a 45 soles, sí; medio dólar
    /// al año junto a 1000 soles, no.
    @Test("Lo convertido sin tasa exacta marca la cifra solo si pesa en ella")
    func tasaAproximada() throws {
        // El conversor es compartido: otra suite pudo dejar en memoria las tasas exactas de hoy.
        CurrencyConverter.shared.invalidateLatestRatesCache()
        #expect(try alMes([pago("Netflix", 45), pago("Nube", 20, divisa: "USD")])?.isEstimate == true)
        let casiNada = try alMes([pago("Gimnasio", 1000), pago("Nube", 0.5, cada: .yearly, divisa: "USD")])
        #expect(casiNada?.isEstimate == false)
        #expect((casiNada?.amount ?? 0) > 1000)
    }

    @Test("Sin suscripciones activas no hay línea")
    func ninguna() throws {
        #expect(try alMes([pago("Pausada", 99, activo: false), pago("Alquiler", 2200, categoria: .recurring)]) == nil)
    }
}

@Suite("Paridad 4 · avisos de un pago")
struct Paridad4AvisosDelPagoTests {

    @Test("Dice cada aviso puesto, y nada si el pago no avisa")
    func texto() {
        let mismoDia = L10n.Account.CreditCard.reminderSameDay
        #expect(ScheduledPaymentReminderText.text(onDueDate: false, daysBefore: 0) == nil)
        #expect(ScheduledPaymentReminderText.text(onDueDate: true, daysBefore: 0) == mismoDia)
        #expect(ScheduledPaymentReminderText.text(onDueDate: false, daysBefore: 1)
                == L10n.Account.CreditCard.reminderOneDayBefore)
        #expect(ScheduledPaymentReminderText.text(onDueDate: true, daysBefore: 3)
                == "\(mismoDia) · \(L10n.Account.CreditCard.reminderDaysBefore(3))")
    }
}

@Suite("Paridad 4 · quitar las cuotas")
struct Paridad4QuitarCuotasTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }

    private func dia(_ anio: Int, _ mes: Int, _ dia: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: anio, month: mes, day: dia)))
    }

    private func quedan(_ terminos: CompraEnCuotasLogic.Terminos, hoy: Date) -> [Double]? {
        CompraEnCuotasLogic.quedanAlQuitar(terminos, hoy: hoy, calendar: calendar).map { [Double($0.cuotas), $0.monto] }
    }

    /// 12 cuotas de S/ 500 desde el 5 de septiembre: en diciembre van tres pagadas y quedan nueve.
    @Test("El ejemplo del ticket: quedan 9 cuotas por S/ 4,500")
    func ejemplo() throws {
        let laptop = CompraEnCuotasLogic.Terminos(monto: 6000, cuotas: 12, tea: 0, primerPago: try dia(2026, 9, 5))
        #expect(quedan(laptop, hoy: try dia(2026, 12, 1)) == [9, 4500])
        // La de este mes sigue contando después de su día, como en el calendario del detalle («Este mes»).
        #expect(quedan(laptop, hoy: try dia(2026, 12, 20)) == [9, 4500])
    }

    @Test("Las adelantadas no quedan por repartir")
    func adelantadas() throws {
        let compra = CompraEnCuotasLogic.Terminos(
            monto: 6000, cuotas: 12, tea: 0, primerPago: try dia(2026, 9, 5), cuotasAdelantadas: 2)
        #expect(quedan(compra, hoy: try dia(2026, 12, 1)) == [7, 3500])
    }

    @Test("Con intereses suma las cuotas enteras, no solo el capital")
    func conIntereses() throws {
        let compra = CompraEnCuotasLogic.Terminos(monto: 1200, cuotas: 6, tea: 0.6, primerPago: try dia(2027, 1, 5))
        let plan = try #require(compra.plan)
        let total = Double(plan.filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.cuota) }) / 100
        #expect(total > 1200)
        #expect(quedan(compra, hoy: try dia(2026, 12, 31)) == [6, total])
    }

    @Test("Con todo pagado no hay nada que avisar")
    func terminada() throws {
        let compra = CompraEnCuotasLogic.Terminos(monto: 600, cuotas: 3, tea: 0, primerPago: try dia(2026, 1, 5))
        #expect(quedan(compra, hoy: try dia(2026, 12, 1)) == nil)
    }
}

@Suite("Paridad 4 · textos de pagos y cuotas")
struct Paridad4PagosCuotasTextosTests {

    @Test("Las tres claves están en los 16 idiomas con sus huecos", arguments: [
        ("Localizable", "scheduled.l10.hero.monthlyEquivalent", ["%@"]),
        ("Cuotas24", "cuotas.detail.removeImpact.one %@", ["1", "%@"]),
        ("Cuotas24", "cuotas.detail.removeImpact.many %1$d %2$@", ["%1$d", "%2$@"])
    ])
    func claves(tabla: String, clave: String, huecos: [String]) throws {
        let recursos = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
        let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR",
                       "pt-PT", "zh-Hans"]
        for idioma in idiomas {
            let url = recursos.appendingPathComponent("\(idioma).lproj/\(tabla).strings")
            let textos = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(idioma)")
            let texto = try #require(textos[clave], "\(idioma) · \(clave)")
            for hueco in huecos { #expect(texto.contains(hueco), "\(idioma): \(texto)") }
        }
    }
}
