//
//  MetasAhorroTransferenciaTests.swift
//  YalaTests
//
//  YAL-557: pasar dinero a la cuenta de ahorros desde una cuenta sin metas llena la meta. `MetasServicio.leer` solo
//  cargaba los registros de las cuentas de metas, así que la pata que SALE de la transferencia nunca llegaba y
//  `MetasEntradas` no sabía de dónde venía la que entra: los 1,000 se quedaban sin asignar. Estas pruebas guardan las
//  dos patas de verdad y leen como la app (`leer`), no con las filas armadas a mano.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Metas 2.4 · ahorro por transferencia (YAL-557)", .serialized)
@MainActor
struct MetasAhorroTransferenciaTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let lima = TimeZone(identifier: "America/Lima") {
            calendar.timeZone = lima
        } else {
            Issue.record("No existe la zona America/Lima")
        }
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        guard let fecha = calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) else {
            Issue.record("Fecha inválida \(y)-\(m)-\(d)")
            return .distantPast
        }
        return fecha
    }

    private func cuenta(_ context: ModelContext, _ nombre: String, archivada: Bool = false) -> Account {
        let account = Account(name: nombre, currencyCode: "PEN", colorHex: "#6366F1", iconName: "banknote", type: "savings")
        account.isArchived = archivada
        context.insert(account)
        return account
    }

    private func registro(_ context: ModelContext, _ account: Account, _ monto: Double, _ fecha: Date,
                          tipo: String? = nil, par: String? = nil) {
        let tx = TransactionItem(date: fecha, amount: monto, currencyCode: "PEN")
        tx.amountInPreferredCurrency = monto
        tx.preferredCurrencyCode = "PEN"
        tx.exchangeRate = 1
        tx.account = account
        tx.balanceAdjustmentType = tipo
        tx.transferPairID = par
        tx.createdAt = fecha
        context.insert(tx)
    }

    /// Las dos patas de una transferencia, como las guarda el formulario: sale de `desde`, entra en `hacia`.
    private func transferencia(_ context: ModelContext, desde: Account, hacia: Account, _ monto: Double, _ fecha: Date) {
        let par = UUID().uuidString
        registro(context, desde, -monto, fecha, tipo: TransactionItem.adjustmentTypeTransfer, par: par)
        registro(context, hacia, monto, fecha, tipo: TransactionItem.adjustmentTypeTransfer, par: par)
    }

    @discardableResult
    private func meta(_ context: ModelContext, _ cuentas: [Account], mensual: Double = 1_000) -> SavingsGoal {
        let goal = SavingsGoal(name: "Fondo de emergencia", targetAmount: 12_000, monthlyAmount: mensual,
                               currencyCode: "PEN", accountIDs: cuentas.map(\.shortcutID), createdAt: date(2026, 11, 1, 0))
        context.insert(goal)
        return goal
    }

    @Test func transferirDesdeUnaCuentaSinMetas_llenaLaMeta_yNoQuedaSinAsignar() throws {
        let context = try makeTestContext()
        let sueldo = cuenta(context, "Sueldo BCP")
        let ahorros = cuenta(context, "Ahorros Interbank")
        registro(context, sueldo, 5_000, date(2026, 11, 2))
        meta(context, [ahorros])
        transferencia(context, desde: sueldo, hacia: ahorros, 1_000, date(2026, 12, 5))
        try context.save()

        let lectura = MetasServicio.leer(context: context, hoy: date(2026, 12, 10))

        #expect(lectura.foto.filas.first?.actual == 1_000)
        #expect(lectura.foto.sinAsignar[ahorros.shortcutID] == 0)
    }

    @Test func conTodasLasCuentas_elFormularioCuentaIgual() throws {
        let context = try makeTestContext()
        let sueldo = cuenta(context, "Sueldo BCP")
        let ahorros = cuenta(context, "Ahorros Interbank")
        meta(context, [ahorros])
        transferencia(context, desde: sueldo, hacia: ahorros, 1_000, date(2026, 12, 5))
        try context.save()

        let lectura = MetasServicio.leer(context: context, hoy: date(2026, 12, 10), todasLasCuentas: true)

        #expect(lectura.foto.filas.first?.actual == 1_000)
        #expect(lectura.foto.sinAsignar[ahorros.shortcutID] == 0)
        // La pata que sale solo dice de dónde viene: el saldo de la cuenta de origen no cambia por leerla dos veces.
        #expect(lectura.foto.saldos[sueldo.shortcutID] == MetasCalculo.cents(-1_000))
    }

    @Test func desdeUnaCuentaArchivada_tambienLlenaLaMeta() throws {
        let context = try makeTestContext()
        let vieja = cuenta(context, "Cuenta vieja", archivada: true)
        let ahorros = cuenta(context, "Ahorros Interbank")
        meta(context, [ahorros])
        transferencia(context, desde: vieja, hacia: ahorros, 1_000, date(2026, 12, 5))
        try context.save()

        let lectura = MetasServicio.leer(context: context, hoy: date(2026, 12, 10))

        #expect(lectura.foto.filas.first?.actual == 1_000)
    }

    @Test func entreDosCuentasDeMetas_noSeReparte() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context, "Ahorros Interbank")
        let plazo = cuenta(context, "Depósito a plazo")
        registro(context, ahorros, 3_000, date(2026, 10, 1), tipo: InitialBalanceService.typeInitialBalance)
        meta(context, [ahorros])
        meta(context, [plazo])
        transferencia(context, desde: ahorros, hacia: plazo, 1_000, date(2026, 12, 5))
        try context.save()

        let lectura = MetasServicio.leer(context: context, hoy: date(2026, 12, 10))

        #expect(lectura.foto.filas.map(\.actual) == [0, 0])
        #expect(lectura.foto.sinAsignar[plazo.shortcutID] == MetasCalculo.cents(1_000))
    }

    @Test func laMetaNoSePasaDeSuMonto_yElRestoQuedaSinAsignar() throws {
        let context = try makeTestContext()
        let sueldo = cuenta(context, "Sueldo BCP")
        let ahorros = cuenta(context, "Ahorros Interbank")
        meta(context, [ahorros], mensual: 300)
        transferencia(context, desde: sueldo, hacia: ahorros, 1_000, date(2026, 12, 5))
        try context.save()

        let lectura = MetasServicio.leer(context: context, hoy: date(2026, 12, 10))

        #expect(lectura.foto.filas.first?.actual == 300)
        #expect(lectura.foto.sinAsignar[ahorros.shortcutID] == MetasCalculo.cents(700))
    }
}
