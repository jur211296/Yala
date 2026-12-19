//
//  AdelantoParcialServiceTests.swift
//  YalaTests
//
//  Adelantar cuotas (card YAL-598), la acción: suma a las adelantadas y guarda, todo o nada, y solo con un número en
//  `1…pendientes` contado desde el pago abierto de la tarjeta (el de la principal si la compra va en una línea en otra
//  divisa). Quitar las cuotas o deshacer el adelanto lo vacía. Sobre un almacén en memoria.
//
//  Fechas fijas: el «ahora» es el 23 de diciembre de 2026.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Cuotas · adelantar cuotas (acción)", .serialized)
struct AdelantoParcialServiceTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private var now: Date { date(2026, 12, 23, 12) }

    private struct Escena {
        let context: ModelContext
        let tarjeta: Account
        let compra: TransactionItem
    }

    /// Tarjeta con corte el 20 y pago el 5; la laptop de 6,000 en 12 cuotas a TEA 45 % del 10 de octubre (primera
    /// cuota el 5 de noviembre). El 23 de diciembre el pago abierto es el del 5 de enero: la cuota 3; quedan 9.
    private func escena() throws -> Escena {
        let context = try makeTestContext()
        let tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                              type: AccountType.creditCard.rawValue)
        tarjeta.creditCardStatementDay = 20
        tarjeta.creditCardPaymentDay = 5
        context.insert(tarjeta)
        let compra = TransactionItem(date: date(2026, 10, 10, 15), amount: -6_000, currencyCode: "PEN")
        compra.note = "PRUEBA-Laptop"
        compra.account = tarjeta
        compra.createdAt = date(2026, 10, 10, 15)
        compra.installmentCount = 12
        compra.installmentAnnualRate = 0.45
        compra.installmentFirstDueDate = date(2026, 11, 5)
        context.insert(compra)
        try context.save()
        return Escena(context: context, tarjeta: tarjeta, compra: compra)
    }

    private func pendientes(_ e: Escena) -> Int {
        CompraEnCuotasService.pendientesDeAdelantar(e.compra, context: e.context, now: now, calendar: calendar)
    }

    @Test func referencia_esElPagoAbiertoDeLaTarjeta() throws {
        let e = try escena()
        #expect(CompraEnCuotasService.referenciaDeAdelanto(e.compra, context: e.context, now: now, calendar: calendar)
                == date(2027, 1, 5))
        #expect(pendientes(e) == 9)
    }

    @Test func adelantar_sumaYGuarda_yAcumula() throws {
        let e = try escena()
        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 2, context: e.context, now: now, calendar: calendar))
        #expect(e.compra.installmentPrepaidCount == 2)
        #expect(!e.context.hasChanges, "se guardó")
        #expect(pendientes(e) == 7)
        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 3, context: e.context, now: now, calendar: calendar))
        #expect(e.compra.installmentPrepaidCount == 5)
        #expect(pendientes(e) == 4)
    }

    @Test func adelantar_fueraDeRango_noCambiaNada() throws {
        let e = try escena()
        #expect(!CompraEnCuotasService.adelantar(e.compra, cuotas: 0, context: e.context, now: now, calendar: calendar))
        #expect(!CompraEnCuotasService.adelantar(e.compra, cuotas: 10, context: e.context, now: now,
                                                 calendar: calendar))
        #expect(e.compra.installmentPrepaidCount == nil)
        #expect(!e.context.hasChanges)
        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 9, context: e.context, now: now, calendar: calendar))
        #expect(pendientes(e) == 0)
        #expect(!CompraEnCuotasService.adelantar(e.compra, cuotas: 1, context: e.context, now: now, calendar: calendar))
        #expect(e.compra.installmentPrepaidCount == 9)
    }

    @Test func adelantar_unGastoSinCuotas_noHaceNada() throws {
        let e = try escena()
        let normal = TransactionItem(date: date(2026, 12, 1), amount: -50, currencyCode: "PEN")
        normal.account = e.tarjeta
        e.context.insert(normal)
        try e.context.save()
        #expect(CompraEnCuotasService.pendientesDeAdelantar(normal, context: e.context, now: now,
                                                             calendar: calendar) == 0)
        #expect(!CompraEnCuotasService.adelantar(normal, cuotas: 1, context: e.context, now: now, calendar: calendar))
        #expect(normal.installmentPrepaidCount == nil)
    }

    /// Una línea en otra divisa no tiene días propios: cuenta desde el pago abierto de su principal.
    @Test func lineaEnOtraDivisa_usaLosDiasDeLaPrincipal() throws {
        let e = try escena()
        let linea = Account(name: "Visa USD", currencyCode: "USD", colorHex: "#000000", iconName: "creditcard",
                            type: AccountType.creditCard.rawValue)
        linea.parentAccountID = e.tarjeta.shortcutID
        e.context.insert(linea)
        e.compra.account = linea
        try e.context.save()
        #expect(CompraEnCuotasService.referenciaDeAdelanto(e.compra, context: e.context, now: now, calendar: calendar)
                == date(2027, 1, 5))
    }

    @Test func quitarLasCuotas_yDeshacer_vacianLoAdelantado() throws {
        let e = try escena()
        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 2, context: e.context, now: now, calendar: calendar))
        #expect(CompraEnCuotasService.deshacerAdelanto(e.compra, context: e.context))
        #expect(e.compra.installmentPrepaidCount == nil)
        #expect(!CompraEnCuotasService.deshacerAdelanto(e.compra, context: e.context), "no había nada que deshacer")

        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 2, context: e.context, now: now, calendar: calendar))
        #expect(CompraEnCuotasService.quitar(e.compra, context: e.context))
        #expect(e.compra.installmentPrepaidCount == nil)
        #expect(e.compra.installmentCount == nil)
    }

    /// Los intereses de cada corte (card YAL-400) se reconcilian con el adelanto: las adelantadas no llevan interés.
    @Test func adelantar_losInteresesDeLasAdelantadasNoSeApuntan() throws {
        let e = try escena()
        #expect(CompraEnCuotasService.adelantar(e.compra, cuotas: 2, context: e.context, now: now, calendar: calendar))
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2028, 6, 1), calendar: calendar, avisa: false)
        let intereses = try e.context.fetch(FetchDescriptor<TransactionItem>())
            .filter { InteresCuotasLogic.esInteres($0.metaRef) }
        #expect(intereses.count == 10)
        let numeros = intereses.compactMap { InteresCuotasLogic.leer($0.metaRef)?.cuota }.sorted()
        #expect(numeros == Array(1...10))
    }
}
