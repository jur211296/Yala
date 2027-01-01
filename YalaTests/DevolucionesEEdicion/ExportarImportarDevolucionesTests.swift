//
//  ExportarImportarDevolucionesTests.swift
//  YalaTests / DevolucionesEEdicion
//
//  La unión de un gasto con sus devoluciones sobrevive al archivo (`refund_id`, YAL-928) y no duplica dinero. Un archivo anterior,
//  sin la columna, se importa como siempre.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Devoluciones · exportar e importar", .serialized)
struct ExportarImportarDevolucionesTests {

    private typealias Escenario = MiParteDelGastoTests.Escenario
    private static let union = "5E3E6B0A-1C0B-4B0E-9E0C-2F2B5F0D7A11"
    private func dia(_ dia: Int) -> Date { MiParteDelGastoTests.dia(2026, 3, dia) }

    private func cena() throws -> Escenario {
        let e = try Escenario()
        e.tx(-100, e.restaurantes, dia(1), bolsa: Self.union).note = "Cena"
        e.tx(30, e.restaurantes, dia(2), bolsa: Self.union).note = "Ana"
        e.tx(25, e.restaurantes, dia(3), bolsa: Self.union).note = "Marta"
        e.tx(-20, e.otra, dia(4)).note = "Cine"
        try e.context.save()
        return e
    }

    private func archivo(_ filas: [TransactionItem]) throws -> String {
        let data = TransactionsExportService.makeCSVData(transactions: filas, columns: .default)
        return try #require(String(data: data.dropFirst(3), encoding: .utf8))
    }

    private func importar(_ texto: String, en context: ModelContext, sinDuplicados: Bool = false) async throws
        -> TransactionImportResult {
        let url = FileManager.default.temporaryDirectory.appending(path: "devoluciones-\(UUID().uuidString).csv")
        try Data(texto.utf8).write(to: url)
        defer {
            do { try FileManager.default.removeItem(at: url) } catch { Issue.record("no se borró \(url.lastPathComponent): \(error)") }
        }
        return try await TransactionCSVImportService.importAndSave(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .accountColumn(allowedNewAccountKeys: nil), in: context,
                allowCreatingNewCategories: true, skippingInvalidRows: true, skippingDuplicates: sinDuplicados)
        }
    }

    private func filas(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
    }

    @Test("La columna va al final y solo la llenan las filas unidas")
    func columna() throws {
        let e = try cena()
        let pata = e.tx(-5, e.otra, dia(5), bolsa: Self.union)
        pata.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer
        let lineas = try archivo(e.filas).split(separator: "\n")
        #expect(lineas.first?.hasSuffix(",transfer_id,refund_id") == true)
        #expect(lineas.filter { $0.hasSuffix(",\(Self.union)") }.count == 3)
        let (titulos, celdas) = TransactionsExportService.makeExportData(transactions: e.filas, columns: .default)
        #expect(titulos.last == "refund_id")
        #expect(celdas.filter { $0.last == Self.union }.count == 3)
    }

    @Test("Ida y vuelta: la unión, los importes y «mi parte» vuelven iguales")
    func idaYVuelta() async throws {
        let e = try cena()
        let nuevo = try makeTestContext()
        let resultado = try await importar(try archivo(e.filas), en: nuevo)
        #expect(resultado.failures.isEmpty && resultado.createdCount == 4)
        #expect(!resultado.ignoredColumns.contains("refund_id"))
        let vuelta = try filas(nuevo)
        #expect(vuelta.reduce(0) { $0 + $1.amount } == -65)
        let unidas = vuelta.filter { $0.refundBagID == Self.union }
        #expect(unidas.count == 3)
        let union = try #require(UnionDelGasto(filas: unidas))
        #expect(union.cifras(converter: MiParteDelGastoTests.Cambio()).resumen.miParte == 45)
        #expect(vuelta.first { $0.note == "Cine" }?.refundBagID == nil)
    }

    @Test("Importar el mismo archivo sin duplicados no crea nada ni toca la unión")
    func otraVez_sinDuplicados() async throws {
        let e = try cena()
        let resultado = try await importar(try archivo(e.filas), en: e.context, sinDuplicados: true)
        #expect(resultado.createdCount == 0)
        #expect(try filas(e.context).filter { $0.refundBagID == Self.union }.count == 3)
    }

    @Test("Importar una copia crea otra unión: un gasto no descuenta dos veces lo mismo")
    func otraVez_conCopia() async throws {
        let e = try cena()
        _ = try await importar(try archivo(e.filas), en: e.context)
        let grupos = Dictionary(grouping: try filas(e.context).filter { $0.refundBagID != nil }) { $0.refundBagID ?? "" }
        #expect(grupos.count == 2)
        for (_, suyas) in grupos {
            #expect(suyas.map(\.amount).sorted() == [-100, 25, 30])
        }
    }

    @Test("Una devolución nueva de un gasto que ya está aquí se une a él")
    func devolucionQueFaltaba() async throws {
        let e = try cena()
        let marta = try #require(e.filas.first { $0.note == "Marta" })
        let texto = try archivo(e.filas)
        e.context.delete(marta)
        try e.context.save()
        let resultado = try await importar(texto, en: e.context, sinDuplicados: true)
        #expect(resultado.createdCount == 1)
        #expect(try filas(e.context).filter { $0.refundBagID == Self.union }.map(\.amount).sorted() == [-100, 25, 30])
    }

    @Test("Un archivo anterior, sin la columna, entra como siempre y nada queda unido")
    func archivoAnterior() async throws {
        let e = try cena()
        let viejo = try archivo(e.filas).split(separator: "\n", omittingEmptySubsequences: true).map { linea in
            linea.split(separator: ",", omittingEmptySubsequences: false).dropLast().joined(separator: ",")
        }.joined(separator: "\n")
        #expect(!viejo.contains("refund_id"))
        let nuevo = try makeTestContext()
        let resultado = try await importar(viejo, en: nuevo)
        #expect(resultado.failures.isEmpty && resultado.createdCount == 4)
        #expect(try filas(nuevo).allSatisfy { $0.refundBagID == nil })
        #expect(try filas(nuevo).reduce(0) { $0 + $1.amount } == -65)
    }

    @Test("Qué identificador estrena cada unión del archivo")
    func identificador() {
        typealias L = ImportUnionesLogic
        #expect(L.nuevoID(Self.union, yaTieneGasto: false, traeGasto: true, filas: 3) == Self.union)
        // El gasto ya estaba y el archivo solo trae la devolución que faltaba.
        #expect(L.nuevoID(Self.union, yaTieneGasto: true, traeGasto: false, filas: 1) == Self.union)
        // Aún sin su gasto: se conserva, por si llega después.
        #expect(L.nuevoID(Self.union, yaTieneGasto: false, traeGasto: false, filas: 1) == Self.union)
        let copia = L.nuevoID(Self.union, yaTieneGasto: true, traeGasto: true, filas: 3)
        #expect(copia != nil && copia != Self.union)
        let aMano = L.nuevoID("cena", yaTieneGasto: false, traeGasto: true, filas: 2)
        #expect(aMano.flatMap(UUID.init(uuidString:)) != nil)
        #expect(L.nuevoID("cena", yaTieneGasto: false, traeGasto: false, filas: 2) == nil)
        #expect(L.nuevoID("cena", yaTieneGasto: false, traeGasto: true, filas: 1) == nil)
    }

    @Test("Deshacer una importación borra lo que trajo y suelta la devolución que ya estaba")
    func deshacerImportacion() async throws {
        let e = try Escenario()
        let gasto = e.tx(-100, e.restaurantes, dia(1), bolsa: Self.union)
        let ana = e.tx(30, e.restaurantes, dia(2), bolsa: Self.union)
        let mia = e.tx(25, e.restaurantes, dia(3), bolsa: Self.union)
        try e.context.save()
        _ = try await ImportUndoService.undoInBatches(in: e.context, matching: [gasto, ana])
        #expect(try filas(e.context).map(\.persistentModelID) == [mia.persistentModelID])
        #expect(mia.refundBagID == nil && mia.subcategory === e.reembolsos && mia.amount == 25)
    }
}
