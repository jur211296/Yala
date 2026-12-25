//
//  LoteL30DeshacerTests.swift
//  YalaTests
//
//  Lote L30 (miles de registros sin congelar). Editar, deshacer, borrar e importar 3.000 registros terminan en tiempo y
//  deshacer deja todo como estaba. Con el código de antes (relaciones fila a fila), editar 3.000 tardaba 6 s, deshacer
//  5,7 s y borrar 8,8 s en el simulador. El tiempo no se mide contra segundos fijos, que pasaban en la Mac y caían en el
//  CI (YAL-514), sino contra la misma operación con `TopeRelativo.filasReferencia` registros en la misma prueba: lo que
//  se exige es que 10 veces más filas no cueste mucho más de 10 veces más (`TopeRelativo`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote L30 · miles de registros: tiempo y deshacer", .serialized)
@MainActor
struct LoteL30DeshacerTests {

    static let filas = 3_000

    /// La foto de los dueños de cada registro, para comparar antes y después.
    private func dueños(_ transactions: [TransactionItem]) -> [String] {
        transactions.map {
            "\($0.account?.name ?? "-")|\($0.category?.name ?? "-")|\($0.subcategory?.name ?? "-")"
        }
    }

    @Test func editarSubcategoria_yDeshacer_dejaTodoComoEstaba() throws {
        let referenciaAntes = try referenciaEditarSubcategoria()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: Self.filas, in: context)
        let antes = dueños(fixture.transactions)
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))
        let clock = ContinuousClock()

        var aplicado = false
        let editar = clock.measure {
            aplicado = vm.applyBulkEdit(BulkEditChanges(subcategory: fixture.otra), context: context)
        }
        #expect(aplicado)
        #expect(fixture.transactions.allSatisfy { $0.subcategory === fixture.otra })
        #expect(fixture.otra.transactions?.count == Self.filas)
        #expect(fixture.subcategoria.transactions?.isEmpty ?? true)
        #expect(!context.hasChanges, "la edición quedó sin guardar")

        var devueltos = 0
        let deshacer = clock.measure { devueltos = vm.undoLastBulkEdit(context: context) }
        #expect(devueltos == Self.filas)
        #expect(dueños(fixture.transactions) == antes)
        #expect(fixture.subcategoria.transactions?.count == Self.filas)
        #expect(fixture.otra.transactions?.isEmpty ?? true)
        #expect(!context.hasChanges, "el deshacer quedó sin guardar")

        try vaciar(fixture.transactions, en: context)
        let referencia = TopeRelativo.mayor(referenciaAntes, try referenciaEditarSubcategoria())
        TopeRelativo.comprobar("editar", medido: editar, referencia: referencia["editar"], filas: Self.filas)
        TopeRelativo.comprobar("deshacer", medido: deshacer, referencia: referencia["deshacer"], filas: Self.filas)
    }

    @Test func editarCuenta_yDeshacer_dejaTodoComoEstaba() throws {
        let referenciaAntes = try referenciaEditarCuenta()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: Self.filas, in: context)
        let otraCuenta = makeTestAccount(context: context, name: "Ahorro L30", currencyCode: fixture.account.currencyCode)
        try context.save()
        let antes = dueños(fixture.transactions)
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))
        let clock = ContinuousClock()

        let editar = clock.measure {
            #expect(vm.applyBulkEdit(BulkEditChanges(account: otraCuenta), context: context))
        }
        #expect(fixture.transactions.allSatisfy { $0.account === otraCuenta })
        #expect(otraCuenta.transactions?.count == Self.filas)
        #expect(fixture.account.transactions?.isEmpty ?? true)

        let deshacer = clock.measure { #expect(vm.undoLastBulkEdit(context: context) == Self.filas) }
        #expect(dueños(fixture.transactions) == antes)
        #expect(fixture.account.transactions?.count == Self.filas)
        #expect(otraCuenta.transactions?.isEmpty ?? true)

        try vaciar(fixture.transactions, en: context)
        let referencia = TopeRelativo.mayor(referenciaAntes, try referenciaEditarCuenta())
        TopeRelativo.comprobar(
            "cambiar la cuenta de", medido: editar, referencia: referencia["editar"], filas: Self.filas)
        TopeRelativo.comprobar(
            "deshacer la cuenta de", medido: deshacer, referencia: referencia["deshacer"], filas: Self.filas)
    }

    @Test func etiquetarYQuitar_yDeshacer_dejaTodoComoEstaba() throws {
        let referenciaAntes = try referenciaEtiquetar()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: Self.filas, in: context)
        let nueva = Yala.Tag(name: "nueva-l30")
        context.insert(nueva)
        try context.save()
        let espejoAntes = fixture.transactions.map(\.tagIDs)
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))
        let clock = ContinuousClock()

        let etiquetar = clock.measure {
            #expect(vm.applyBulkEdit(BulkEditChanges(tagsToAdd: [nueva]), context: context))
        }
        #expect(nueva.transactions?.count == Self.filas)
        #expect(fixture.transactions.allSatisfy { tx in
            tx.tagIDsSet?.contains(nueva.id) == true && (tx.tags ?? []).contains { $0 === nueva }
        })
        // La que ya tenían 1 de cada 10 sigue en su sitio.
        #expect(fixture.etiqueta.transactions?.count == Self.filas / 10)

        let deshacer = clock.measure { #expect(vm.undoLastBulkEdit(context: context) == Self.filas) }
        #expect(fixture.transactions.map(\.tagIDs) == espejoAntes)
        #expect(nueva.transactions?.isEmpty ?? true)
        #expect(fixture.etiqueta.transactions?.count == Self.filas / 10)

        let quitar = clock.measure {
            #expect(vm.applyBulkEdit(BulkEditChanges(tagsToRemove: [fixture.etiqueta]), context: context))
        }
        #expect(fixture.etiqueta.transactions?.isEmpty ?? true)
        #expect(fixture.transactions.allSatisfy { $0.tagIDs == nil && ($0.tags ?? []).isEmpty })

        try vaciar(fixture.transactions, en: context)
        let referencia = TopeRelativo.mayor(referenciaAntes, try referenciaEtiquetar())
        TopeRelativo.comprobar(
            "añadir una etiqueta a", medido: etiquetar, referencia: referencia["etiquetar"], filas: Self.filas)
        TopeRelativo.comprobar(
            "deshacer las etiquetas de", medido: deshacer, referencia: referencia["deshacer"], filas: Self.filas)
        TopeRelativo.comprobar(
            "quitar una etiqueta de", medido: quitar, referencia: referencia["quitar"], filas: Self.filas)
    }

    @Test func borrarEnLote_terminaATiempo_ySueltaLasListas() throws {
        let referenciaAntes = try referenciaBorrar()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: Self.filas, in: context)
        let ids = Set(fixture.transactions.map(\.persistentModelID))
        let vm = RecordsViewModel()
        let clock = ContinuousClock()

        let borrar = clock.measure { vm.deleteRecords(ids: ids, context: context) }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)
        #expect(fixture.account.transactions?.isEmpty ?? true)
        #expect(fixture.subcategoria.transactions?.isEmpty ?? true)
        #expect(fixture.etiqueta.transactions?.isEmpty ?? true)
        // Los dueños siguen: borrar registros no se lleva su cuenta ni su categoría.
        #expect(try context.fetchCount(FetchDescriptor<Account>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Subcategory>()) == 2)

        let referencia = TopeRelativo.mayor(referenciaAntes, try referenciaBorrar())
        TopeRelativo.comprobar("borrar", medido: borrar, referencia: referencia["borrar"], filas: Self.filas)
    }

    @Test func importar_yDeshacer_dejaTodoComoEstaba() async throws {
        let referenciaAntes = try await referenciaImportar()
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "Banco L30")
        try context.save()
        let categoriasAntes = try context.fetchCount(FetchDescriptor<Yala.Category>())
        let subcategoriasAntes = try context.fetchCount(FetchDescriptor<Subcategory>())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("l30-\(UUID().uuidString).csv")
        try ImportarLote1MedicionTests.csv(rows: Self.filas).write(to: url, atomically: true, encoding: .utf8)
        defer {
            do { try FileManager.default.removeItem(at: url) } catch { Issue.record("importar: \(error)") }
        }
        let previousURL = ImportUndoService.fileURL
        ImportUndoService.fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("l30-undo-\(UUID().uuidString)").appendingPathComponent("ultimo.json")
        defer {
            ImportUndoService.forget()
            ImportUndoService.fileURL = previousURL
        }
        let made = try await ImportPreviewService.previewAndTable(
            of: url, target: .single(account), allowCreatingNewCategories: true, container: context.container)
        let clock = ContinuousClock()

        let inicio = clock.now
        let result = try await ImportUndoService.importAndRemember(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .account(account), in: context,
                allowCreatingNewCategories: true, skippingInvalidRows: true, skippingDuplicates: true,
                preparedTable: made.table)
        }
        let importar = clock.now - inicio
        #expect(result.createdCount == Self.filas)
        let importados = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(importados.count == Self.filas)
        #expect(importados.allSatisfy { $0.account === account && $0.category != nil && $0.subcategory != nil })
        #expect(account.transactions?.count == Self.filas)

        var avance: [(Int, Int)] = []
        let inicioDeshacer = clock.now
        let outcome = try await ImportUndoService.undo(in: context) { avance.append(($0, $1)) }
        let deshacer = clock.now - inicioDeshacer
        #expect(outcome.deletedTransactions == Self.filas)
        #expect(avance.last.map { $0 == (Self.filas, Self.filas) } ?? false, "el avance no llegó al final")
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Yala.Category>()) == categoriasAntes)
        #expect(try context.fetchCount(FetchDescriptor<Subcategory>()) == subcategoriasAntes)
        #expect(account.transactions?.isEmpty ?? true)

        let referencia = TopeRelativo.mayor(referenciaAntes, try await referenciaImportar())
        TopeRelativo.comprobar("importar", medido: importar, referencia: referencia["importar"], filas: Self.filas)
        TopeRelativo.comprobar(
            "deshacer la importación de", medido: deshacer, referencia: referencia["deshacer"], filas: Self.filas)
    }

    /// Mezcla de dueños: unos ya están en el destino, otros vienen de otra lista y otros de ninguna. Cada uno acaba una
    /// sola vez en la lista nueva y la vieja se vacía.
    @Test func reasignar_conDueñosMezclados_dejaCadaRegistroUnaVez() throws {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: 4, in: context)
        let txs = fixture.transactions
        RelacionesEnLote.reasignar([txs[0]], a: fixture.otra, uno: \.subcategory, muchos: \.transactions)
        RelacionesEnLote.reasignar([txs[1]], a: nil as Subcategory?, uno: \.subcategory, muchos: \.transactions)
        #expect(txs[1].subcategory == nil)

        RelacionesEnLote.reasignar(txs + [txs[2]], a: fixture.otra, uno: \.subcategory, muchos: \.transactions)
        try context.save()
        #expect(txs.allSatisfy { $0.subcategory === fixture.otra })
        #expect(fixture.otra.transactions?.count == 4)
        #expect(fixture.subcategoria.transactions?.isEmpty ?? true)

        RelacionesEnLote.reasignar(
            [(registro: txs[0], a: fixture.subcategoria), (registro: txs[1], a: nil)],
            uno: \.subcategory, muchos: \.transactions)
        try context.save()
        #expect(txs[0].subcategory === fixture.subcategoria)
        #expect(txs[1].subcategory == nil)
        #expect(fixture.otra.transactions?.count == 2)
        #expect(fixture.subcategoria.transactions?.count == 1)
    }

    /// Abrir «Etiquetas» con miles seleccionados: antes buscaba cada registro en la lista entera y pedía sus etiquetas
    /// una a una, y la hoja lo recalculaba en cada pintado (≈30 s quieta con 2.332 en el simulador).
    @Test func hojaDeEtiquetas_conMilesSeleccionados_abreATiempo_yClasificaIgual() throws {
        let referenciaAntes = try referenciaLeerEtiquetas()
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: Self.filas, in: context)
        let comun = Yala.Tag(name: "comun-l30")
        context.insert(comun)
        RelacionesEnLote.ponerEtiquetas(fixture.transactions.map {
            (registro: $0, etiquetas: ($0.tags ?? []) + [comun])
        })
        try context.save()
        let vm = RecordsViewModel()
        vm.groupedRecords = [(date: Date(timeIntervalSince1970: 1_765_000_000), records: fixture.transactions)]
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))

        var porRegistro: [[Yala.Tag]] = []
        let leer = ContinuousClock().measure { porRegistro = vm.getSelectedTransactionTags(context: context) }
        #expect(porRegistro.count == Self.filas)
        let conEtiqueta = fixture.transactions.filter { $0.tags?.contains { $0 === fixture.etiqueta } ?? false }.count
        #expect(porRegistro.filter { $0.contains { $0 === fixture.etiqueta } }.count == conEtiqueta)
        #expect(porRegistro.allSatisfy { $0.contains { $0 === comun } })

        let hoja = BulkTagEditorSheet(
            selectedTagIDs: porRegistro.map { Set($0.map(\.persistentModelID)) },
            allTags: [fixture.etiqueta, comun],
            onApply: { _, _ in }
        )
        #expect(hoja.commonIDs == [comun.persistentModelID])
        #expect(hoja.partialIDs == [fixture.etiqueta.persistentModelID])

        try vaciar(fixture.transactions, en: context)
        let referencia = TopeRelativo.mayor(referenciaAntes, try referenciaLeerEtiquetas())
        TopeRelativo.comprobar(
            "leer las etiquetas de", medido: leer, referencia: referencia["leer"], filas: Self.filas)
    }
}

// MARK: - Referencias (YAL-514)

/// La misma operación de cada prueba sobre `TopeRelativo.filasReferencia` registros, sin las comprobaciones de datos (las
/// hace la prueba con 3.000). Cada una pide su propio contexto: `makeTestContext()` vacía el store, así que se llaman
/// antes de sembrar la prueba y después de su última comprobación, nunca en medio.
extension LoteL30DeshacerTests {

    private var filasReferencia: Int { TopeRelativo.filasReferencia }

    /// Borra los registros de la prueba tras su última comprobación, soltándolos antes de sus listas. Si no, los borra uno
    /// a uno el vaciado de `makeTestContext()`, que con 3.000 tardaba 3-5 s por prueba: el 85 % de la suite (YAL-763).
    private func vaciar(_ transactions: [TransactionItem], en context: ModelContext) throws {
        RelacionesEnLote.soltarAntesDeBorrar(transactions)
        for transaction in transactions { context.delete(transaction) }
        try context.save()
    }

    private func seleccionarTodo(_ fixture: LoteL30Semilla.Fixture) -> RecordsViewModel {
        let vm = RecordsViewModel()
        vm.isSelectionMode = true
        vm.selectedRecordIDs = Set(fixture.transactions.map(\.persistentModelID))
        return vm
    }

    private func referenciaEditarSubcategoria() throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: filasReferencia, in: context)
        let vm = seleccionarTodo(fixture)
        let clock = ContinuousClock()
        var aplicado = false
        let editar = clock.measure {
            aplicado = vm.applyBulkEdit(BulkEditChanges(subcategory: fixture.otra), context: context)
        }
        var devueltos = 0
        let deshacer = clock.measure { devueltos = vm.undoLastBulkEdit(context: context) }
        #expect(aplicado && devueltos == filasReferencia, "la referencia no hizo el trabajo")
        return ["editar": editar, "deshacer": deshacer]
    }

    private func referenciaEditarCuenta() throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: filasReferencia, in: context)
        let otraCuenta = makeTestAccount(context: context, name: "Ahorro L30", currencyCode: fixture.account.currencyCode)
        try context.save()
        let vm = seleccionarTodo(fixture)
        let clock = ContinuousClock()
        var aplicado = false
        let editar = clock.measure {
            aplicado = vm.applyBulkEdit(BulkEditChanges(account: otraCuenta), context: context)
        }
        var devueltos = 0
        let deshacer = clock.measure { devueltos = vm.undoLastBulkEdit(context: context) }
        #expect(aplicado && devueltos == filasReferencia, "la referencia no hizo el trabajo")
        return ["editar": editar, "deshacer": deshacer]
    }

    private func referenciaEtiquetar() throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: filasReferencia, in: context)
        let nueva = Yala.Tag(name: "nueva-l30")
        context.insert(nueva)
        try context.save()
        let vm = seleccionarTodo(fixture)
        let clock = ContinuousClock()
        var hecho = [false, false]
        let etiquetar = clock.measure {
            hecho[0] = vm.applyBulkEdit(BulkEditChanges(tagsToAdd: [nueva]), context: context)
        }
        var devueltos = 0
        let deshacer = clock.measure { devueltos = vm.undoLastBulkEdit(context: context) }
        let quitar = clock.measure {
            hecho[1] = vm.applyBulkEdit(BulkEditChanges(tagsToRemove: [fixture.etiqueta]), context: context)
        }
        #expect(hecho == [true, true] && devueltos == filasReferencia, "la referencia no hizo el trabajo")
        return ["etiquetar": etiquetar, "deshacer": deshacer, "quitar": quitar]
    }

    private func referenciaBorrar() throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: filasReferencia, in: context)
        let ids = Set(fixture.transactions.map(\.persistentModelID))
        let vm = RecordsViewModel()
        let borrar = ContinuousClock().measure { vm.deleteRecords(ids: ids, context: context) }
        #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 0, "la referencia no hizo el trabajo")
        return ["borrar": borrar]
    }

    private func referenciaImportar() async throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "Banco L30")
        try context.save()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("l30-ref-\(UUID().uuidString).csv")
        try ImportarLote1MedicionTests.csv(rows: filasReferencia).write(to: url, atomically: true, encoding: .utf8)
        defer {
            do { try FileManager.default.removeItem(at: url) } catch { Issue.record("referencia: \(error)") }
        }
        let previousURL = ImportUndoService.fileURL
        ImportUndoService.fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("l30-ref-undo-\(UUID().uuidString)").appendingPathComponent("ultimo.json")
        defer {
            ImportUndoService.forget()
            ImportUndoService.fileURL = previousURL
        }
        let made = try await ImportPreviewService.previewAndTable(
            of: url, target: .single(account), allowCreatingNewCategories: true, container: context.container)
        let clock = ContinuousClock()

        let inicio = clock.now
        let result = try await ImportUndoService.importAndRemember(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .account(account), in: context,
                allowCreatingNewCategories: true, skippingInvalidRows: true, skippingDuplicates: true,
                preparedTable: made.table)
        }
        let importar = clock.now - inicio
        let inicioDeshacer = clock.now
        let outcome = try await ImportUndoService.undo(in: context) { _, _ in }
        let deshacer = clock.now - inicioDeshacer
        #expect(result.createdCount == filasReferencia && outcome.deletedTransactions == filasReferencia,
                "la referencia no hizo el trabajo")
        return ["importar": importar, "deshacer": deshacer]
    }

    private func referenciaLeerEtiquetas() throws -> TopeRelativo.Tiempos {
        let context = try makeTestContext()
        let fixture = try LoteL30Semilla.sembrar(rows: filasReferencia, in: context)
        let comun = Yala.Tag(name: "comun-l30")
        context.insert(comun)
        RelacionesEnLote.ponerEtiquetas(fixture.transactions.map {
            (registro: $0, etiquetas: ($0.tags ?? []) + [comun])
        })
        try context.save()
        let vm = seleccionarTodo(fixture)
        vm.groupedRecords = [(date: Date(timeIntervalSince1970: 1_765_000_000), records: fixture.transactions)]
        var porRegistro: [[Yala.Tag]] = []
        let leer = ContinuousClock().measure { porRegistro = vm.getSelectedTransactionTags(context: context) }
        #expect(porRegistro.count == filasReferencia, "la referencia no hizo el trabajo")
        return ["leer": leer]
    }
}
