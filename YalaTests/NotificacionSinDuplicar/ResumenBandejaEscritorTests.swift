//
//  ResumenBandejaEscritorTests.swift
//  YalaTests
//
//  El resumen de la Bandeja que la app deja a la extensión de notificaciones (`AvisosDeBandeja.resumen`): un consumo por
//  pendiente que entra en el emparejador, con su clave, y los últimos 4 de la cuenta solo si la escalera los lleva a ella.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Notificación sin duplicar · el resumen que escribe la app", .serialized)
@MainActor
struct ResumenBandejaEscritorTests {

    @Test func pendienteDeApplePay_conLosUltimos4DeSuCuenta() throws {
        let context = try makeTestContext()
        let cuenta = Account(name: "Visa BCP", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                             type: "credit_card", accountNumber: "4557 8800 1234 9523")
        context.insert(cuenta)
        let draft = InboxDraft(note: "Benino", amount: -69, date: .now, account: cuenta, sourceType: .applePay,
                               rawText: "S/ 69.00")
        context.insert(draft)
        let voz = InboxDraft(note: "café", amount: -8, date: .now, account: cuenta, sourceType: .voice)
        context.insert(voz)
        try context.save()

        let resumen = AvisosDeBandeja.resumen(de: [draft, voz], cuentas: [cuenta], ahora: .now)
        // La voz no avisa de un cargo: no entra en el emparejador ni en el resumen.
        #expect(resumen.consumos.count == 1)
        let consumo = try #require(resumen.consumos.first)
        #expect(consumo.clave == ClaveBorrador.de(draft.createdAt))
        let miembro = try #require(consumo.miembros.first)
        #expect(miembro.fuente == "applePay")
        #expect(miembro.importe == -69)
        #expect(miembro.moneda == "PEN")
        #expect(miembro.cuenta == cuenta.shortcutID)
        #expect(miembro.ultimos4 == "9523")
        #expect(miembro.comercio == "Benino")
    }

    @Test func dosCuentasConLosMismosUltimos4_ningunaLosLleva() throws {
        let context = try makeTestContext()
        let a = Account(name: "Visa A", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                        type: "credit_card", accountNumber: "****9523")
        let b = Account(name: "Visa B", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                        type: "credit_card", accountNumber: "****9523")
        context.insert(a)
        context.insert(b)
        try context.save()
        // La escalera no sabría a cuál llevar «****9523»: la extensión no compara por ellos.
        #expect(AvisosDeBandeja.ultimos4DeCuentas([a, b]).isEmpty)
    }
}
