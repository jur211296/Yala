//
//  LoteL30MedicionTests.swift
//  YalaTests
//
//  Lote L30 (miles de registros sin congelar). Mide editar, deshacer, borrar e importar con 3.000 y 10.000 registros:
//  cuánto tarda cada acción y cuánto tiempo seguido queda bloqueado el hilo principal. No afirma tiempos: imprime
//  `MEDIDA-L30 …` para la tabla del cierre. Va gateado con `YALA_MEDIR_L30=1` (`TEST_RUNNER_YALA_MEDIR_L30=1` con
//  xcodebuild) porque con 10.000 filas tarda.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote L30 · medición con miles de registros", .serialized)
@MainActor
struct LoteL30MedicionTests {

    nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment["YALA_MEDIR_L30"] == "1"
    }

    @Test(.enabled(if: LoteL30MedicionTests.isEnabled), arguments: [3_000, 10_000])
    func medir(rows: Int) async throws {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: rows, in: context)
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))

        let editar = await HiloPrincipal.medir {
            await LoteL30Acciones.editar(vm, a: fixture.otra, context: context)
        }
        let deshacerEdicion = await HiloPrincipal.medir {
            await LoteL30Acciones.deshacerEdicion(vm, context: context)
        }
        #expect(fixture.transactions.allSatisfy { $0.subcategory === fixture.subcategoria })
        let nueva = Yala.Tag(name: "nueva-l30")
        context.insert(nueva)
        try context.save()
        let etiquetar = await HiloPrincipal.medir {
            vm.applyBulkEdit(BulkEditChanges(tagsToAdd: [nueva]), context: context)
        }
        #expect(nueva.transactions?.count == rows)
        let deshacerEtiquetas = await HiloPrincipal.medir {
            await LoteL30Acciones.deshacerEdicion(vm, context: context)
        }
        #expect(nueva.transactions?.isEmpty ?? true)
        let ids = Set(fixture.transactions.map(\.persistentModelID))
        let borrar = await HiloPrincipal.medir {
            await LoteL30Acciones.borrar(vm, ids: ids, context: context)
        }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("l30-\(UUID().uuidString).csv")
        try ImportarLote1MedicionTests.csv(rows: rows).write(to: url, atomically: true, encoding: .utf8)
        defer {
            do { try FileManager.default.removeItem(at: url) } catch { Issue.record("medir: \(error)") }
        }
        let previousURL = ImportUndoService.fileURL
        ImportUndoService.fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("l30-undo-\(UUID().uuidString)").appendingPathComponent("ultimo.json")
        defer {
            ImportUndoService.forget()
            ImportUndoService.fileURL = previousURL
        }
        let made = try await ImportPreviewService.previewAndTable(
            of: url, target: .single(fixture.account), allowCreatingNewCategories: true, container: context.container)
        var created = 0
        let importar = await HiloPrincipal.medir {
            do {
                let result = try await ImportUndoService.importAndRemember(in: context) {
                    try await TransactionCSVImportService.importFile(
                        from: url, destination: .account(fixture.account), in: context,
                        allowCreatingNewCategories: true, skippingInvalidRows: true, skippingDuplicates: true,
                        preparedTable: made.table)
                }
                created = result.createdCount
            } catch {
                Issue.record("importar: \(error)")
            }
        }
        #expect(created == rows)
        let deshacerImport = await HiloPrincipal.medir {
            do {
                _ = try await ImportUndoService.undo(in: context)
            } catch {
                Issue.record("deshacer import: \(error)")
            }
        }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)

        print("MEDIDA-L30 filas=\(rows) "
              + "editar=\(editar) deshacerEdicion=\(deshacerEdicion) etiquetar=\(etiquetar) "
              + "deshacerEtiquetas=\(deshacerEtiquetas) borrar=\(borrar) "
              + "importar=\(importar) deshacerImport=\(deshacerImport)")
    }

    /// Dónde se va el tiempo. Fila a fila frente a `RelacionesEnLote`: mover de subcategoría, borrar e insertar con dueño.
    @Test(.enabled(if: LoteL30MedicionTests.isEnabled), arguments: [3_000, 10_000])
    func sonda(rows: Int) async throws {
        let clock = ContinuousClock()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: rows, in: context)
        let txs = fixture.transactions

        let moverEnLote = clock.measure {
            RelacionesEnLote.reasignar(txs, a: fixture.otra, uno: \.subcategory, muchos: \.transactions)
        }
        let guardarMover = try clock.measure { try context.save() }
        #expect(txs.allSatisfy { $0.subcategory === fixture.otra })
        #expect(fixture.subcategoria.transactions?.isEmpty ?? true)
        #expect(fixture.otra.transactions?.count == rows)

        let borrarEnLote = clock.measure {
            RelacionesEnLote.soltarAntesDeBorrar(txs)
            for tx in txs { context.delete(tx) }
        }
        let guardarBorrado = try clock.measure { try context.save() }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)

        let base = Date(timeIntervalSince1970: 1_765_000_000)
        let insertarFilaAFila = clock.measure {
            for index in 0..<rows {
                context.insert(TransactionItem(
                    date: base, amount: -Double(index % 300 + 1), currencyCode: "PEN",
                    category: fixture.categoria, subcategory: fixture.subcategoria, account: fixture.account))
            }
        }
        let guardarInsertarFilaAFila = try clock.measure { try context.save() }
        let viejos = try context.fetch(FetchDescriptor<TransactionItem>())
        RelacionesEnLote.soltarAntesDeBorrar(viejos)
        for tx in viejos { context.delete(tx) }
        try context.save()
        var nuevos: [TransactionItem] = []
        let insertarEnLote = clock.measure {
            for index in 0..<rows {
                let tx = TransactionItem(date: base, amount: -Double(index % 300 + 1), currencyCode: "PEN")
                context.insert(tx)
                nuevos.append(tx)
            }
            RelacionesEnLote.reasignar(nuevos, a: fixture.account, uno: \.account, muchos: \.transactions)
            RelacionesEnLote.reasignar(nuevos, a: fixture.categoria, uno: \.category, muchos: \.transactions)
            RelacionesEnLote.reasignar(nuevos, a: fixture.subcategoria, uno: \.subcategory, muchos: \.transactions)
        }
        let guardarInsertarEnLote = try clock.measure { try context.save() }
        #expect(nuevos.allSatisfy { $0.account === fixture.account && $0.subcategory === fixture.subcategoria })
        print("SONDA-L30 filas=\(rows) moverEnLote=\(moverEnLote) guardar=\(guardarMover) "
              + "borrarEnLote=\(borrarEnLote) guardar=\(guardarBorrado) "
              + "insertarFilaAFila=\(insertarFilaAFila) guardar=\(guardarInsertarFilaAFila) "
              + "insertarEnLote=\(insertarEnLote) guardar=\(guardarInsertarEnLote)")
    }
}

/// Las acciones tal como las dispara la app. Un solo sitio, para que la medición del antes y del después llame lo mismo.
@MainActor
enum LoteL30Acciones {
    static func editar(_ vm: RecordsViewModel, a subcategoria: Subcategory, context: ModelContext) async {
        vm.applyBulkEdit(BulkEditChanges(subcategory: subcategoria), context: context)
    }

    static func deshacerEdicion(_ vm: RecordsViewModel, context: ModelContext) async {
        vm.undoLastBulkEdit(context: context)
    }

    static func borrar(_ vm: RecordsViewModel, ids: Set<PersistentIdentifier>, context: ModelContext) async {
        vm.deleteRecords(ids: ids, context: context)
    }
}

/// Mide una acción: su duración y el hueco más largo en que el hilo principal no atendió nada. Un latido en el main
/// actor cada 5 ms; si la acción no cede el hilo, el latido no corre y el hueco crece.
@MainActor
enum HiloPrincipal {
    struct Medida: CustomStringConvertible {
        let total: Duration
        let bloqueoMaximo: Duration
        var description: String {
            "\(Self.ms(total))ms/bloqueo\(Self.ms(bloqueoMaximo))ms"
        }
        static func ms(_ d: Duration) -> Int {
            Int(d.components.seconds * 1_000 + d.components.attoseconds / 1_000_000_000_000_000)
        }
    }

    static func medir(_ accion: () async -> Void) async -> Medida {
        let clock = ContinuousClock()
        var maximo = Duration.zero
        let latido = Task { @MainActor in
            var anterior = clock.now
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .milliseconds(5))
                } catch {
                    return
                }
                let ahora = clock.now
                maximo = max(maximo, ahora - anterior - .milliseconds(5))
                anterior = ahora
            }
        }
        // Una vuelta para que el latido arranque antes que la acción.
        await Task.yield()
        let inicio = clock.now
        await accion()
        let total = clock.now - inicio
        // El último hueco termina cuando el latido vuelve a correr.
        do {
            try await Task.sleep(for: .milliseconds(10))
        } catch {
            latido.cancel()
        }
        latido.cancel()
        return Medida(total: total, bloqueoMaximo: maximo)
    }
}

/// La semilla de las mediciones y de las pruebas: una cuenta, una categoría con dos subcategorías, `rows` gastos en la
/// primera y una etiqueta en uno de cada diez.
@MainActor
enum LoteL30Semilla {
    struct Fixture {
        let account: Account
        let categoria: Yala.Category
        let subcategoria: Subcategory
        let otra: Subcategory
        let etiqueta: Yala.Tag
        let transactions: [TransactionItem]
    }

    static func sembrar(rows: Int, in context: ModelContext) throws -> Fixture {
        let account = makeTestAccount(context: context, name: "Banco L30")
        let categoria = Yala.Category(name: "Comida L30", colorHex: "#22AA88", isIncome: false)
        context.insert(categoria)
        let subcategoria = Subcategory(name: "Mercado L30", category: categoria)
        let otra = Subcategory(name: "Restaurante L30", category: categoria)
        context.insert(subcategoria)
        context.insert(otra)
        let etiqueta = Yala.Tag(name: "viaje-l30")
        context.insert(etiqueta)
        let base = Date(timeIntervalSince1970: 1_765_000_000)
        var transactions: [TransactionItem] = []
        transactions.reserveCapacity(rows)
        for index in 0..<rows {
            let tx = TransactionItem(
                date: base.addingTimeInterval(TimeInterval(-index * 3_600)), amount: -Double(5 + index % 300),
                currencyCode: account.currencyCode, note: "Nota \(index)")
            context.insert(tx)
            if index % 10 == 0 { tx.setTags(from: [etiqueta]) }
            transactions.append(tx)
        }
        // Los dueños de una vez: fila a fila, sembrar 10.000 costaba lo mismo que el bug que se mide.
        RelacionesEnLote.reasignar(transactions, a: account, uno: \.account, muchos: \.transactions)
        RelacionesEnLote.reasignar(transactions, a: categoria, uno: \.category, muchos: \.transactions)
        RelacionesEnLote.reasignar(transactions, a: subcategoria, uno: \.subcategory, muchos: \.transactions)
        try context.save()
        return Fixture(account: account, categoria: categoria, subcategoria: subcategoria, otra: otra,
                       etiqueta: etiqueta, transactions: transactions)
    }
}
