//
//  Importar24GuardadoTests.swift
//  YalaTests
//
//  «Guardar los N» y «Mejor a la Bandeja» de «Esto leí» (Tutoriales y guías 2.4, parte 2): la cuenta nace con el nombre
//  y la moneda propuestos, «Crea tu primera cuenta» queda hecho, los registros se guardan en ella (o esperan en la Bandeja
//  ya con la cuenta), el saldo de la cuenta cuadra con el que escribió la persona y lo importado no da por hecho
//  «Aprende a registrar». Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct Importar24GuardadoTests {

    private func limpiarPrimerosPasos() {
        UserDefaults.standard.removeObject(forKey: SetupStepID.firstAccount.storageKey)
        UserDefaults.standard.removeObject(forKey: SetupStepID.firstExpense.storageKey)
        UserDefaults.standard.removeObject(forKey: "setup.importedRecords")
    }

    private func leidos(_ context: ModelContext) -> [InboxDraft] {
        let categoria = makeTestCategory(context: context, name: "PRUEBA Comida")
        let sub = makeTestSubcategory(context: context, name: "PRUEBA Súper", category: categoria)
        let borradores = [
            InboxDraft(note: "PRUEBA Supermercado", amount: -84.90, date: .now, subcategory: sub, sourceType: .screenshotList,
                       needsUserInput: ["account"]),
            InboxDraft(note: "PRUEBA Farmacia", amount: -32.80, date: .now, subcategory: sub, sourceType: .screenshotList,
                       needsUserInput: ["account"]),
            InboxDraft(note: "PRUEBA Yape", amount: 45, date: .now, subcategory: sub, sourceType: .screenshotList,
                       needsUserInput: ["account"]),
        ]
        for borrador in borradores { context.insert(borrador) }
        return borradores
    }

    private var propuesta: Importar24Guardado.CuentaPropuesta {
        Importar24Guardado.CuentaPropuesta(nombre: "PRUEBA BCP Ahorros", tipo: .savings, moneda: "PEN",
                                           saldoFinal: 3_482.60)
    }

    @Test func guardar_creaLaCuenta_guardaLosRegistros_yElSaldoCuadra() throws {
        let context = try makeTestContext()
        limpiarPrimerosPasos()
        defer { limpiarPrimerosPasos() }
        DraftService.shared.setContext(context)
        defer { DraftService.shared.setContext(nil) }
        let borradores = leidos(context)
        try context.save()
        var propuestaPrimera = propuesta
        propuestaPrimera.nombre = ""
        let preparada = try Importar24Guardado.prepararCuenta(propuestaPrimera, borradores: borradores, context: context)

        // La persona cambia el nombre en «Creamos tu cuenta» antes de guardar.
        let resultado = try Importar24Guardado.guardar(
            borradores: borradores, preparada: preparada, cuenta: propuesta, destino: .guardar, context: context,
            currencyConverter: CurrencyConverter())

        #expect(resultado == Importar24Guardado.Resultado(cuenta: "PRUEBA BCP Ahorros", registros: 3, destino: .guardar))
        let cuentas = try context.fetch(FetchDescriptor<Account>())
        let cuenta = try #require(cuentas.first { $0.name == "PRUEBA BCP Ahorros" })
        #expect(cuenta.currencyCode == "PEN")
        let registros = try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.account?.persistentModelID == cuenta.persistentModelID }
        // Los tres leídos más el saldo inicial: 3.482,60 − (−84,90 − 32,80 + 45) = 3.555,30.
        let saldoInicial = try #require(registros.first { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance })
        #expect(abs(saldoInicial.amount - 3_555.30) < 0.001)
        #expect(abs(registros.map(\.amount).reduce(0, +) - 3_482.60) < 0.001)
        // Primeros pasos: el paso 1 hecho y lo importado no cuenta para el 2.
        #expect(SetupChecklistManager.shared.stepCompleted[.firstAccount] == true)
        #expect(SetupChecklistManager.shared.importedRecords == 3)
        #expect(!SetupImportedRecordsLogic.countsAsFirstRecord(
            transactionCount: 3, importedRecords: SetupChecklistManager.shared.importedRecords))
    }

    @Test func aLaBandeja_creaLaCuenta_yLosDejaPendientesConEsaCuenta() throws {
        let context = try makeTestContext()
        limpiarPrimerosPasos()
        defer { limpiarPrimerosPasos() }
        let borradores = leidos(context)
        try context.save()
        let preparada = try Importar24Guardado.prepararCuenta(propuesta, borradores: borradores, context: context)

        let resultado = try Importar24Guardado.guardar(
            borradores: borradores, preparada: preparada, cuenta: propuesta, destino: .bandeja, context: context,
            currencyConverter: CurrencyConverter())

        #expect(resultado.destino == .bandeja)
        #expect(resultado.registros == 3)
        let pendientes = try context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.status == .pending }
        #expect(pendientes.count == 3)
        #expect(pendientes.allSatisfy { $0.account?.name == "PRUEBA BCP Ahorros" })
        #expect(pendientes.allSatisfy { !$0.needsUserInput.contains("account") })
        #expect(SetupChecklistManager.shared.importedRecords == 0)
    }

    @Test func sinSaldoEscrito_noHaySaldoInicial() throws {
        let context = try makeTestContext()
        limpiarPrimerosPasos()
        defer { limpiarPrimerosPasos() }
        let borradores = leidos(context)
        try context.save()
        var sinSaldo = propuesta
        sinSaldo.saldoFinal = nil
        let preparada = try Importar24Guardado.prepararCuenta(sinSaldo, borradores: borradores, context: context)

        _ = try Importar24Guardado.guardar(borradores: borradores, preparada: preparada, cuenta: sinSaldo,
                                           destino: .bandeja, context: context, currencyConverter: CurrencyConverter())

        let saldos = try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance }
        #expect(saldos.isEmpty)
    }

    @Test func nombreVacio_usaElDelTipo() {
        var sinNombre = propuesta
        sinNombre.nombre = "  "
        #expect(sinNombre.nombreFinal == Importar24Guardado.CuentaPropuesta.nombreSugerido(.savings))
    }

    /// Volver atrás o salir sin guardar: se van lo leído y la cuenta, y «Crea tu primera cuenta» vuelve a pendiente.
    @Test func retirar_seLlevaLoLeidoYLaCuenta_yDeshaceElPasoUno() throws {
        let context = try makeTestContext()
        limpiarPrimerosPasos()
        SetupChecklistManager.shared.undoCompleted(.firstAccount)
        defer { limpiarPrimerosPasos() }
        let borradores = leidos(context)
        try context.save()
        let preparada = try Importar24Guardado.prepararCuenta(propuesta, borradores: borradores, context: context)
        #expect(SetupChecklistManager.shared.stepCompleted[.firstAccount] == true)

        Importar24Guardado.retirar(preparada, borradores: borradores, context: context)

        #expect(try context.fetch(FetchDescriptor<Account>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<InboxDraft>()).isEmpty)
        #expect(SetupChecklistManager.shared.stepCompleted[.firstAccount] != true)
    }

    @Test func sinNadaQueGuardar_esUnFallo() throws {
        let context = try makeTestContext()
        limpiarPrimerosPasos()
        defer { limpiarPrimerosPasos() }
        let preparada = try Importar24Guardado.prepararCuenta(propuesta, borradores: [], context: context)
        #expect(throws: Importar24Guardado.Fallo.self) {
            try Importar24Guardado.guardar(borradores: [], preparada: preparada, cuenta: propuesta, destino: .guardar,
                                           context: context, currencyConverter: CurrencyConverter())
        }
    }
}
