//
//  PagoGuardadoConSuCuentaTests.swift
//  YalaTests
//
//  El pago que crea el asistente se guarda con la cuenta elegida en «¿De qué cuenta sale?» y en SU moneda (encargo del
//  7-dic-2026): quien paga desde una cuenta en dólares no termina con un pago en soles. El fixture lo hace
//  discriminante: la moneda de siempre es PEN y la última cuenta usada también, así que guardar «en soles» (la de
//  siempre o la de la última cuenta) da otro resultado que guardar en la de la cuenta elegida. En su propio fichero
//  porque pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Pago planificado · se guarda con la cuenta y la moneda elegidas", .serialized)
struct PagoGuardadoConSuCuentaTests {

    private struct Escena {
        let context: ModelContext
        let soles: Account
        let dolares: Account
        let subcategoria: Subcategory
    }

    private func montar() throws -> Escena {
        let context = try makeTestContext()
        iCloudSyncService.shared._testReset()
        let soles = makeTestAccount(context: context, name: "BCP Soles", currencyCode: "PEN")
        let dolares = makeTestAccount(context: context, name: "BCP Dólares", currencyCode: "USD")
        let categoria = makeTestCategory(context: context, name: "Entretenimiento")
        let subcategoria = makeTestSubcategory(context: context, name: "Streaming", category: categoria)
        // La última cuenta usada es la de soles: lo que el asistente proponía antes.
        _ = makeTestTransaction(context: context, amount: -20, account: soles, category: categoria,
                                subcategory: subcategoria)
        try context.save()
        return Escena(context: context, soles: soles, dolares: dolares, subcategoria: subcategoria)
    }

    private func borrador(_ e: Escena) -> FirstScheduledPaymentDraft {
        var draft = FirstScheduledPaymentDraft()
        draft.subcategoryID = e.subcategoria.persistentModelID
        draft.name = "PRUEBA-Netflix"
        draft.frequency = .monthly
        // Lejos de hoy: este caso mide la cuenta, no la Bandeja.
        let hoy = Calendar.current.component(.day, from: .now)
        draft.dayOfMonth = hoy <= 14 ? 28 : 1
        draft.reminder = FirstScheduledPaymentFlowLogic.Reminder.none
        return draft
    }

    @Test("cuenta en dólares: el pago se guarda en esa cuenta y en USD, no en soles")
    func cuentaEnDolares() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.dolares.persistentModelID
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 15.99, compartido: nil, miParte: 0, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        #expect(pago.account?.persistentModelID == e.dolares.persistentModelID)
        #expect(pago.currencyCode == "USD")
        #expect(pago.amount == 15.99)
    }

    @Test("cuenta en soles: en soles (el caso de siempre sigue igual)")
    func cuentaEnSoles() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.soles.persistentModelID
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 120, compartido: nil, miParte: 0, extras: extras,
            defaultCurrencyCode: "USD", in: e.context)
        #expect(pago.account?.persistentModelID == e.soles.persistentModelID)
        #expect(pago.currencyCode == "PEN")
    }

    @Test("el monto se enseña en la moneda con la que se guarda")
    func loQueSeVeEsLoQueSeGuarda() throws {
        let e = try montar()
        var extras = ScheduledPaymentWizardExtras()
        extras.accountID = e.dolares.persistentModelID
        let pago = try AsistentePagoPlanificadoCreador.crear(
            borrador(e), monto: 15.99, compartido: nil, miParte: 0, extras: extras,
            defaultCurrencyCode: "PEN", in: e.context)
        let enPantalla = AsistentePagoPlanificadoLogica.monedaDelMonto(
            cuenta: e.dolares.currencyCode, reparto: nil, porDefecto: "PEN")
        #expect(enPantalla == pago.currencyCode)
    }
}
