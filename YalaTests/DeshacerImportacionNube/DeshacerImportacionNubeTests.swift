//
//  DeshacerImportacionNubeTests.swift
//  YalaTests
//
//  Card YAL-834: con los datos en la nube, «Deshacer importación» no borraba los movimientos que ya se habían subido. El
//  servidor guarda milisegundos, el cambio propio vuelve a bajar y recortaba `createdAt`, que es por lo que el deshacer
//  los reconoce. Aquí se importa, se sube con el motor de verdad, baja el eco y se deshace.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Deshacer importación · después de pasar por la nube", .serialized)
@MainActor
struct DeshacerImportacionNubeTests {

    // MARK: Montaje

    @MainActor
    private final class Banco {
        let dir: URL
        let context: ModelContext
        let cuenta: Account
        let engine = CloudSyncEngine()
        private let registroDeAntes = ImportUndoService.fileURL
        private var vuelta = 0

        init() throws {
            dir = FileManager.default.temporaryDirectory
                .appendingPathComponent("DeshacerNube-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let carpeta = dir
            func almacen(_ nombre: String, _ schema: Schema) -> ModelConfiguration {
                ModelConfiguration("DINube-\(nombre)", schema: schema,
                                   url: carpeta.appendingPathComponent("\(nombre).sqlite"), cloudKitDatabase: .none)
            }
            context = ModelContext(try ModelContainer(
                for: SwiftDataConfiguration.schema,
                configurations: almacen("Personal", SwiftDataConfiguration.personalSchema),
                almacen("Groups", SwiftDataConfiguration.groupsSchema),
                almacen("SyncMeta", SwiftDataConfiguration.syncMetaSchema)))
            context.autosaveEnabled = false
            cuenta = makeTestAccount(context: context, name: "Banco", currencyCode: "PEN")
            let comida = makeTestCategory(context: context, name: "Comida")
            _ = makeTestSubcategory(context: context, name: "Café", category: comida)
            try context.save()
            ImportUndoService.fileURL = dir.appendingPathComponent("deshacer").appendingPathComponent("ultimo.json")
        }

        func retirar() {
            ImportUndoService.fileURL = registroDeAntes
            discardTestStoreDirectory(dir)
        }

        /// Importa `filas` gastos de importe distinto y devuelve lo creado.
        func importar(filas: Int) async throws -> [TransactionItem] {
            let lineas = ["date,amount,currency,category,subcategory,tags,note"]
                + (1...filas).map { "2026-10-03,-\($0),PEN,Comida,Café,,Importado \($0)" }
            let tabla = try ImportFileReader.parseCSV(lineas.joined(separator: "\n"))
            let url = dir.appendingPathComponent("no-se-lee.csv")
            let result = try await ImportUndoService.importAndRemember(in: context) {
                try await TransactionCSVImportService.importFile(
                    from: url, destination: .account(self.cuenta), in: self.context, allowCreatingNewCategories: true,
                    skippingInvalidRows: true, skippingDuplicates: true, preparedTable: tabla)
            }
            #expect(result.createdCount == filas)
            return try movimientos().filter { ($0.note ?? "").hasPrefix("Importado") }
        }

        func movimientos() throws -> [TransactionItem] { try context.fetch(FetchDescriptor<TransactionItem>()) }

        func notas() throws -> [String] { try movimientos().map { $0.note ?? "" }.sorted() }

        /// Un gasto que no es del import, nacido en ese instante.
        @discardableResult
        func ajeno(_ nota: String, nacido: Date, importe: Double = -777, fecha: Date = .now) throws -> TransactionItem {
            let tx = TransactionItem(date: fecha, amount: importe, currencyCode: "PEN", note: nota)
            tx.account = cuenta
            tx.createdAt = nacido
            context.insert(tx)
            try context.save()
            return tx
        }

        /// Un ciclo de la nube: lo pendiente se sube, el servidor lo confirma y el mismo cambio vuelve a bajar, con las
        /// fechas como las guarda el servidor.
        func pasarPorLaNube(_ transactions: [TransactionItem]) throws {
            vuelta += 1
            engine.drainOnce(context: context)
            let filas = try context.fetch(FetchDescriptor<SyncOutbox>())
            var deltas: [String] = []
            for tx in transactions {
                let id = try #require(tx.syncID)
                let hlc = try #require(filas.last { $0.syncID == id }).hlc
                let creado = try CanonicalTime.canonicalIsoMillis(CanonicalTime.physicalMillis(from: tx.createdAt))
                let fecha = try CanonicalTime.canonicalIsoMillis(CanonicalTime.physicalMillis(from: tx.date))
                deltas.append(#"""
                {"entity_type":"tx_items","sync_id":"\#(id.uuidString.lowercased())","op":"upsert",
                "fields":{"created_at":"\#(creado)","date":"\#(fecha)"},
                "field_hlcs":{"created_at":"\#(hlc)","date":"\#(hlc)"},
                "hlc":"\#(hlc)","server_seq":\#(vuelta * 1_000 + deltas.count),"schema_version":1}
                """#)
            }
            // Confirmadas, sus filas salen de la cola: ya no protegen lo local de lo que baja.
            filas.forEach { context.delete($0) }
            try context.save()
            let pagina = try SyncPullClient.decodePage(
                Data(#"{"deltas":[\#(deltas.joined(separator: ","))],"max_server_seq":\#(vuelta * 1_000 + 999)}"#.utf8))
            #expect(engine.applyPage(pagina, context: context, now: .now))
        }
    }

    private func conBanco(_ body: (Banco) async throws -> Void) async throws {
        let banco = try Banco()
        defer { banco.retirar() }
        try await body(banco)
    }

    /// La fecha como la guarda el servidor.
    private static func recortada(_ fecha: Date) -> Date {
        Date(timeIntervalSince1970: Double(CanonicalTime.physicalMillis(from: fecha)) / 1_000)
    }

    /// Lo que dejaba la nube antes del arreglo, y lo que deja en un teléfono que bajó la fila.
    private func recortar(_ transactions: [TransactionItem], en banco: Banco) throws {
        for tx in transactions { tx.createdAt = Self.recortada(tx.createdAt) }
        try banco.context.save()
    }

    // MARK: El fallo

    @Test("Importar, subir, bajar el eco y deshacer: se van los importados y se quedan los demás")
    func importarSubirBajarYDeshacer() async throws {
        try await conBanco { banco in
            let manual = try banco.ajeno("A mano", nacido: .now)
            let importados = try await banco.importar(filas: 40)
            let nacidos = importados.map(\.createdAt)
            try banco.pasarPorLaNube(importados + [manual])
            #expect(importados.map(\.createdAt) == nacidos, "El eco no recorta la fecha.")

            let outcome = try await ImportUndoService.undo(in: banco.context)
            #expect(outcome.deletedTransactions == 40)
            #expect(try banco.notas() == ["A mano"])

            // Y el borrado viaja: uno por importado.
            banco.engine.drainOnce(context: banco.context)
            let borrados = try banco.context.fetch(FetchDescriptor<SyncOutbox>()).filter { $0.opRaw == SyncOutboxOp.tombstone.rawValue }
            #expect(borrados.count == 40)
        }
    }

    @Test("Las transferencias importadas, que sí se recortan al bajar, también se deshacen")
    func transferenciasImportadas() async throws {
        try await conBanco { banco in
            let importados = try await banco.importar(filas: 4)
            for tx in importados.prefix(2) { tx.balanceAdjustmentType = "transfer" }
            try banco.context.save()
            try banco.pasarPorLaNube(importados)
            #expect(try await ImportUndoService.undo(in: banco.context).deletedTransactions == 4)
            #expect(try banco.notas().isEmpty)
        }
    }

    // MARK: Los que ya perdieron la fecha exacta

    @Test("Con la fecha ya recortada, también se deshace")
    func yaRecortados() async throws {
        try await conBanco { banco in
            try recortar(try await banco.importar(filas: 40), en: banco)
            let outcome = try await ImportUndoService.undo(in: banco.context)
            #expect(outcome.deletedTransactions == 40)
            #expect(try banco.notas().isEmpty)
        }
    }

    @Test("Recortado y con la fecha o el importe cambiados después, también")
    func recortadosYEditados() async throws {
        try await conBanco { banco in
            let importados = try await banco.importar(filas: 3)
            try recortar(importados, en: banco)
            importados[0].amount = -99.5
            importados[1].date = importados[1].date.addingTimeInterval(-86_400)
            try banco.context.save()
            #expect(try await ImportUndoService.undo(in: banco.context).deletedTransactions == 3)
        }
    }

    @Test("Varios del mismo milisegundo y del mismo día, dos de ellos editados: se reconocen todos en cualquier orden")
    func mismoMilisegundoYEditados() throws {
        typealias Key = ImportUndoRecord.TransactionKey
        let context = try makeTestContext()
        let nacido = Date(timeIntervalSinceReferenceDate: 820_252_800.25)
        let dia = Date(timeIntervalSinceReferenceDate: 812_000_000)
        let keys = (0..<3).map {
            Key(createdAt: nacido.addingTimeInterval(0.000_2 * Double($0 + 1)), date: dia, amount: -Double($0 + 1))
        }
        // El primero cambió de importe; el segundo, de fecha.
        let filas = [(dia, -99.5), (dia.addingTimeInterval(-86_400), -2), (dia, -3)].map { fecha, importe in
            let tx = TransactionItem(date: fecha, amount: importe, currencyCode: "PEN")
            tx.createdAt = nacido
            context.insert(tx)
            return tx
        }
        for apuntes in [keys, keys.reversed()] {
            for candidatos in [filas, filas.reversed()] {
                #expect(ImportUndoService.imported(apuntes, among: candidatos).count == 3)
            }
        }
    }

    // MARK: Lo ajeno se queda

    @Test("Un movimiento ajeno del mismo milisegundo se queda", arguments: [true, false])
    func ajenoDelMismoMilisegundo(importadosRecortados: Bool) async throws {
        try await conBanco { banco in
            let importados = try await banco.importar(filas: 20)
            for (indice, tx) in importados.enumerated() {
                try banco.ajeno("Ajeno \(indice)", nacido: Self.recortada(tx.createdAt))
            }
            if importadosRecortados { try recortar(importados, en: banco) }
            #expect(try await ImportUndoService.undo(in: banco.context).deletedTransactions == 20)
            let notas = try banco.notas()
            #expect(notas.count == 20)
            #expect(notas.allSatisfy { $0.hasPrefix("Ajeno") })
        }
    }

    @Test("Si el importado ya se borró a mano, el ajeno de su milisegundo no paga por él")
    func importadoBorradoYAjenoCerca() async throws {
        try await conBanco { banco in
            let importados = try await banco.importar(filas: 2)
            let nacido = importados[0].createdAt
            try banco.ajeno("Recortado", nacido: Self.recortada(nacido))
            // Nacido en este teléfono en el mismo milisegundo: conserva sus decimales, así que no es del import, aunque
            // coincidan el importe y la fecha.
            let ms = Self.recortada(nacido)
            try banco.ajeno("Con decimales", nacido: ms.addingTimeInterval(0.000_9), importe: importados[0].amount,
                            fecha: importados[0].date)
            banco.context.delete(importados[0])
            try banco.context.save()

            #expect(try await ImportUndoService.undo(in: banco.context).deletedTransactions == 1)
            #expect(try banco.notas() == ["Con decimales", "Recortado"])
        }
    }

    // MARK: La fecha de creación al bajar

    @Test("Lo que la app apunta sola sí toma la fecha de la nube: todos los teléfonos eligen la misma copia")
    func lasCopiasSeOrdenanIgualEnTodos() async throws {
        try await conBanco { banco in
            let nacido = Date(timeIntervalSinceReferenceDate: 820_252_803.141_592_653)
            let pata = try banco.ajeno("Pata", nacido: nacido)
            pata.splitExpenseID = "gasto"
            let pago = try banco.ajeno("Pago", nacido: nacido)
            pago.splitSettlementID = "pago"
            let saldo = try banco.ajeno("Saldo", nacido: nacido)
            saldo.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
            let interes = try banco.ajeno("Interés", nacido: nacido)
            interes.metaRef = "cuotaInteres:prueba"
            try banco.context.save()
            let todos = [pata, pago, saldo, interes]
            try banco.pasarPorLaNube(todos)
            #expect(todos.allSatisfy { $0.createdAt == Self.recortada(nacido) })
        }
    }

    @Test("Una fecha de creación distinta de verdad sí se aplica")
    func otraFechaSeAplica() async throws {
        try await conBanco { banco in
            let tx = try banco.ajeno("A mano", nacido: Date(timeIntervalSinceReferenceDate: 820_252_803.141_592_653))
            let nueva = Self.recortada(tx.createdAt.addingTimeInterval(0.001))
            let texto = try CanonicalTime.canonicalIsoMillis(CanonicalTime.physicalMillis(from: nueva))
            try #require(EntityApplyMap.transactionItem.appliers["created_at"]).apply(tx, .string(texto), banco.context)
            #expect(tx.createdAt == nueva)
            banco.context.rollback()
        }
    }
}
