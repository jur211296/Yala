//
//  SpotlightFueraDelHiloTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 3)
//
//  Spotlight lee los movimientos fuera del hilo principal. Lo que no puede cambiar: un gasto recién guardado sale, y cada
//  movimiento se lee igual que antes (ingreso o gasto, cuentas que no cuentan, lo que espera su borrado).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Arreglos del resto · Spotlight fuera del hilo principal", .serialized)
@MainActor
struct SpotlightFueraDelHiloTests {

    private let appEntera = SpotlightIndexLogic.Context(
        isGroupsFocusedShell: false, isExpensesOnlyMode: false, includeGroupTransactions: true)

    private func registros(_ context: ModelContext) async throws -> [SpotlightEntry] {
        try await SpotlightIndexService.desiredEntries(context: context, spotlightContext: appEntera)
            .filter { $0.kind == .transaction }
    }

    @Test("Un gasto recién guardado entra en el índice, con su texto, su categoría y su cuenta")
    func gastoNuevo_entra() async throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "BCP")
        let categoria = makeTestCategory(context: context, name: "Ocio")
        let subcategoria = makeTestSubcategory(context: context, name: "Cine", category: categoria)
        try context.save()
        #expect(try await registros(context).isEmpty)

        let gasto = makeTestTransaction(
            context: context, amount: -25, account: cuenta, category: categoria, subcategory: subcategoria)
        gasto.note = "Entradas para el estreno"
        try context.save()

        let entrada = try #require(try await registros(context).first)
        #expect(entrada.title == "Entradas para el estreno")
        #expect(entrada.detail.contains("Cine"))
        #expect(entrada.detail.contains("BCP"))
        #expect(entrada.keywords.contains("Ocio"))
    }

    @Test("Un gasto borrado sale del índice, y uno editado cambia su texto")
    func borrarYEditar_seReflejan() async throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "BCP")
        let uno = TransactionItem(date: .now, amount: -10, currencyCode: "PEN", note: "Uno", account: cuenta)
        let dos = TransactionItem(date: .now, amount: -20, currencyCode: "PEN", note: "Dos", account: cuenta)
        context.insert(uno)
        context.insert(dos)
        try context.save()
        #expect(Set(try await registros(context).map(\.title)) == ["Uno", "Dos"])

        dos.note = "Dos corregido"
        context.delete(uno)
        try context.save()
        #expect(try await registros(context).map(\.title) == ["Dos corregido"])
    }

    @Test("Ingreso o gasto se decide como en toda la app, también sin categoría y sin convertido")
    func ingresoOGasto_comoTransactionClassificationLogic() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let gasto = makeTestCategory(context: context, name: "Gasto", isIncome: false)
        let ingreso = makeTestCategory(context: context, name: "Ingreso", isIncome: true)
        let nada = SpotlightIndexService.PendingDeletion(.shared)
        for categoria in [nil, gasto, ingreso] {
            for importe in [-10.0, 0, 10] {
                for convertido in [-35.0, 0, 35] {
                    let tx = TransactionItem(date: .now, amount: importe, currencyCode: "USD", category: categoria,
                                             account: cuenta, amountInPreferredCurrency: convertido)
                    context.insert(tx)
                    #expect(SpotlightIndexService.input(of: tx, pending: nada).isIncome
                            == TransactionClassificationLogic.isIncome(tx),
                            "\(categoria?.name ?? "sin categoría") \(importe) \(convertido)")
                }
            }
        }
    }

    @Test("La cuenta que oculta su historial, igual que `Account.keepsHistory`")
    func cuentaOculta_comoKeepsHistory() throws {
        let context = try makeTestContext()
        let nada = SpotlightIndexService.PendingDeletion(.shared)
        for excluida in [false, true] {
            for archivada in [false, true] {
                let cuenta = makeTestAccount(context: context, name: "\(excluida)\(archivada)")
                cuenta.excludeFromStatistics = excluida
                cuenta.isArchived = archivada
                let tx = TransactionItem(date: .now, amount: -1, currencyCode: "PEN", account: cuenta)
                context.insert(tx)
                #expect(SpotlightIndexService.input(of: tx, pending: nada).accountExcludedFromStatistics
                        == !cuenta.keepsHistory)
            }
        }
    }

    @Test("La lectura de un tramo va fuera del hilo principal")
    func tramo_fueraDelHilo() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(
            contentsOf: raiz.appendingPathComponent("Yala/Services/Spotlight/SpotlightIndexService.swift"), encoding: .utf8)
        #expect(fuente.contains("@concurrent\n    nonisolated private static func readSlice("))
    }
}
