//
//  ParidadImportarTests.swift
//  YalaTests
//
//  Importar un archivo da lo mismo en el iPhone y en Yala web (YAL-822): los ejemplos de los tickets
//  `paridad-importar-sin-descuadrar-1` y `-2`. Los mismos casos, en la web:
//  `webapp/test/paridad-importar-conciliar/importar.test.ts`. Si uno cambia, cambia el otro.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Paridad app y web: importar un archivo", .serialized)
@MainActor
struct ParidadImportarTests {

    private struct Datos {
        let context: ModelContext
        let bcp: Account
        let interbank: Account
        let restaurantes: Subcategory
    }

    private func datos() throws -> Datos {
        let context = try makeTestContext()
        func cuenta(_ nombre: String, _ moneda: String) -> Account {
            let c = Account(name: nombre, currencyCode: moneda, colorHex: "#6366F1", iconName: "creditcard", type: "general")
            context.insert(c)
            return c
        }
        let comida = Category(name: "Comida", colorHex: "#22C55E", isIncome: false)
        context.insert(comida)
        let restaurantes = Subcategory(name: "Restaurantes", category: comida)
        context.insert(restaurantes)
        let d = Datos(context: context, bcp: cuenta("BCP", "PEN"), interbank: cuenta("Interbank", "PEN"),
                      restaurantes: restaurantes)
        try context.save()
        return d
    }

    private static let cabecera =
        "date,amount,currency,account,category,subcategory,tags,note,time,exchange_rate,rate_currency,need,kind,transfer_id"

    private func escribir(_ filas: [String]) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("paridad-\(UUID().uuidString).csv")
        try ([Self.cabecera] + filas).joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func borrar(_ url: URL) {
        do { try FileManager.default.removeItem(at: url) } catch { Issue.record("No se borró el CSV: \(error)") }
    }

    private func importar(_ filas: [String], en d: Datos, creando: Bool = false) async throws -> TransactionImportResult {
        let url = try escribir(filas)
        defer { borrar(url) }
        return try await TransactionCSVImportService.importAndSave(in: d.context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .accountColumn(allowedNewAccountKeys: nil), in: d.context,
                allowCreatingNewCategories: creando, skippingInvalidRows: true)
        }
    }

    private func movimientos(_ d: Datos) throws -> [TransactionItem] {
        try d.context.fetch(FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)]))
    }

    @Test("REG-01, REG-02 y REG-03: saldo inicial, devolución y transferencia entran como lo que son")
    func saldoDevolucionYTransferencia() async throws {
        let d = try datos()
        let r = try await importar([
            "2026-11-01,5000.00,PEN,BCP,,,,Saldo inicial,,,,,initial_balance,",
            "2026-11-05,20.00,PEN,BCP,Comida,Restaurantes,,La Mar,,,,,expense,",
            "2026-11-06,-500.00,PEN,BCP,Otros,Transferencia entre cuentas,,Ahorro,,,,,transfer,A1",
            "2026-11-06,500.00,PEN,Interbank,Otros,Transferencia entre cuentas,,Ahorro,,,,,transfer,A1",
        ], en: d)
        #expect(r.failures.isEmpty && r.looseTransferCount == 0)
        let todos = try movimientos(d)
        let inicial = try #require(todos.first { $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance })
        #expect(inicial.amount == 5000)
        let devolucion = try #require(todos.first { $0.note == "La Mar" })
        #expect(devolucion.amount == 20 && devolucion.subcategory === d.restaurantes)
        let patas = todos.filter { $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer }
        #expect(patas.count == 2 && patas[0].transferPairID != nil && patas[0].transferPairID == patas[1].transferPairID)
        // El saldo de cada cuenta: 5,000 + 20 − 500 y 500.
        #expect(todos.filter { $0.account === d.bcp }.map(\.amount).reduce(0, +) == 4520)
        #expect(todos.filter { $0.account === d.interbank }.map(\.amount).reduce(0, +) == 500)
    }

    @Test("REG-54: «Cena» con la etiqueta «viaje» a las 21:30 vuelve con su etiqueta y su hora")
    func etiquetaYHora() async throws {
        let d = try datos()
        _ = try await importar(["2026-11-07,-84.50,PEN,BCP,Comida,Restaurantes,viaje,Cena,21:30:00,,,priority,expense,"], en: d)
        let cena = try #require(try movimientos(d).first)
        let hora = Calendar.current.dateComponents([.hour, .minute], from: cena.date)
        #expect(hora.hour == 21 && hora.minute == 30)
        #expect(cena.needOverride == SubcategoryNeed.priority.rawValue)
        #expect(try d.context.fetch(FetchDescriptor<Yala.Tag>()).map(\.name) == ["viaje"])
    }

    @Test("REG-56: una categoría que no existe entra sin categoría y se avisa; con el interruptor, se crea",
          arguments: [("Mascotas", "Veterinario"), ("Comida", "Veterinario"), ("Mascotas", "")])
    func categoriaDesconocida(categoria: String, subcategoria: String) async throws {
        let fila = "2026-11-08,-60.00,PEN,BCP,\(categoria),\(subcategoria),,Consulta,,,,,expense,"
        let d = try datos()
        let r = try await importar([fila], en: d)
        #expect(r.createdCount == 1 && r.failures.isEmpty)
        #expect(r.drafts.first?.categoryNotFound == true)
        let tx = try #require(try movimientos(d).first)
        #expect(tx.amount == -60 && tx.category == nil && tx.subcategory == nil && tx.balanceAdjustmentType == nil)
        // No se crea nada a escondidas.
        #expect(try d.context.fetchCount(FetchDescriptor<Yala.Category>(predicate: #Predicate { $0.name == "Mascotas" })) == 0)

        guard !subcategoria.isEmpty else { return }
        let e = try datos()
        let creada = try await importar([fila], en: e, creando: true)
        #expect(creada.drafts.first?.categoryNotFound == false)
        #expect(try movimientos(e).first?.subcategory?.name == "Veterinario")
    }

    @Test("REG-56: la vista previa cuenta las que entran sin categoría; sin escribir la categoría no se avisa")
    func vistaPrevia() async throws {
        let d = try datos()
        let url = try escribir([
            "2026-11-08,-60.00,PEN,BCP,Mascotas,Veterinario,,Consulta,,,,,expense,",
            "2026-11-09,-5.00,PEN,BCP,,,,Pan,,,,,expense,",
            "2026-11-10,-9.00,PEN,BCP,Comida,Restaurantes,,Menú,,,,,expense,",
        ])
        defer { borrar(url) }
        let preview = try await ImportPreviewService.preview(
            of: url, target: .accountColumn(allowedNewAccountKeys: nil), allowCreatingNewCategories: false, container: d.context.container)
        #expect(preview.count == 3 && preview.failures.isEmpty)
        #expect(preview.uncategorizedCount == 1)
        #expect(!L10n.ImportarLote1.uncategorized(1).contains("importarLote1."))
        #expect(L10n.ImportarLote1.uncategorized(3).contains("3"))
    }

    @Test("REG-60: USD 50.00 con la cuenta BCP en soles no entra en BCP")
    func otraMoneda() async throws {
        let d = try datos()
        let r = try await importar(["2026-11-08,-50.00,USD,BCP,Comida,Restaurantes,,,,,,,expense,"], en: d)
        #expect(r.failures == [.namedAccountCurrencyMismatch(row: 2, name: "BCP", fileCurrency: "USD", accountCurrency: "PEN")])
        #expect(try movimientos(d).isEmpty)
    }

    @Test("REG-63: «05/01/99» es 5 de enero de 1999")
    func anioDeDosCifras() throws {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = .gmt
        let ahora = try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 29)))
        let anio = { (texto: String) in
            ImportDateLogic.parseDay(texto, order: .dayFirst, timeZone: .gmt, now: ahora).map { calendario.component(.year, from: $0) }
        }
        #expect([anio("05/01/99"), anio("05/01/26"), anio("05/01/27")] == [1999, 2026, 1927])
    }
}
