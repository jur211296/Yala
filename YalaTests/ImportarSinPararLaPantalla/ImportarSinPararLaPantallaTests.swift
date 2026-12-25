//
//  ImportarSinPararLaPantallaTests.swift
//  YalaTests
//
//  «Importar» fuera del hilo principal y en su propio contexto (card YAL-102): todo o nada aunque otro guarde en medio, el
//  mismo resultado y el mismo deshacer que en el contexto de la pantalla, y la nube lo recoge todo.
//
//  En disco y con los tres almacenes: el historial que lee la nube no existe en memoria.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Importar sin parar la pantalla", .serialized)
@MainActor
struct ImportarSinPararLaPantallaTests {

    private struct FalloForzado: Error {}

    /// Lo que ya estaba: la fila de «Sueldo», que en `archivo` viene repetida.
    private static let previo = """
    date,amount,currency,category,subcategory,tags,note
    2025-03-02,2500,PEN,Cat 0,Sub 0.1,,Sueldo
    """

    /// Categorías nuevas, etiquetas, un ingreso que ya estaba y una fila que no se lee.
    private static let archivo = """
    date,amount,currency,category,subcategory,tags,note
    2025-03-01,-12.50,PEN,Cat 1,Sub 1.0,viaje;trabajo,Pan
    2025-02-28,-8,PEN,Cat 2,Sub 2.1,viaje,Café
    2025-03-02,2500,PEN,Cat 0,Sub 0.1,,Sueldo
    2025-03-03,-40,PEN,Mascotas,Veterinario,perro,Vacuna
    2025-03-04,-100,PEN,Traspasos,A ahorros,,Traspaso
    2025-03-05,no-es-un-monto,PEN,Cat 1,Sub 1.0,,Mala
    """

    /// Lo que hay en el almacén, en texto y ordenado: lo que se compara entre las dos vías.
    private func foto(_ context: ModelContext) throws -> [String] {
        var registros: [String] = []
        for tx in try context.fetch(FetchDescriptor<TransactionItem>()) {
            var partes: [String] = ["\(tx.date.timeIntervalSince1970)", "\(tx.amount)", tx.currencyCode]
            partes.append("\(tx.amountInPreferredCurrency)")
            partes.append("\(tx.exchangeRate)")
            partes.append(tx.preferredCurrencyCode)
            partes.append("\(tx.isExchangeRateProvisional)")
            partes.append(tx.category?.name ?? "—")
            partes.append(tx.subcategory?.name ?? "—")
            partes.append(tx.account?.name ?? "—")
            partes.append((tx.tags ?? []).map(\.name).sorted().joined(separator: "+"))
            partes.append(tx.note ?? "—")
            partes.append(tx.balanceAdjustmentType ?? "—")
            partes.append(tx.transferPairID == nil ? "suelta" : "pareja")
            registros.append(partes.joined(separator: "|"))
        }
        let categorias = try context.fetch(FetchDescriptor<Yala.Category>()).map { "cat|\($0.name)|\($0.isIncome)" }
        let subcategorias = try context.fetch(FetchDescriptor<Subcategory>()).map { "sub|\($0.name)|\($0.category?.name ?? "—")" }
        let etiquetas = try context.fetch(FetchDescriptor<Yala.Tag>()).map { "tag|\($0.name)" }
        let cuentas = try context.fetch(FetchDescriptor<Account>()).map { "cuenta|\($0.name)|\($0.transactions?.count ?? 0)" }
        return (registros + categorias + subcategorias + etiquetas + cuentas).sorted()
    }

    private func nuevo(_ container: ModelContainer) -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    @Test("Deja lo mismo que en el contexto de la pantalla, y deshacer lo quita entero",
          arguments: [true, false], ["PEN", "USD"])
    func mismoResultado_yMismoDeshacer(saltaRepetidas: Bool, moneda: String) async throws {
        // En USD cada día tiene su tasa, y hay más filas que un tramo de conversión: un cruce de orden saldría aquí.
        func enMoneda(_ texto: String) -> String { texto.replacingOccurrences(of: ",PEN,", with: ",\(moneda),") }
        let archivo = enMoneda(Self.archivo + "\n"
            + ImportarLote1MedicionTests.csv(rows: 90).split(separator: "\n").dropFirst().joined(separator: "\n"))
        let antes = try BancoEnDisco(moneda: moneda)
        defer { antes.retirar() }
        _ = try await antes.importarEnElPrincipal(url: antes.escribirCSV(enMoneda(Self.previo)))
        let previo = try foto(antes.context)
        let viejo = try await antes.importarEnElPrincipal(
            url: antes.escribirCSV(archivo), saltaRepetidas: saltaRepetidas)
        let fotoVieja = try foto(nuevo(antes.container))

        let banco = try BancoEnDisco(moneda: moneda)
        defer { banco.retirar() }
        _ = try await banco.importarEnElPrincipal(url: banco.escribirCSV(enMoneda(Self.previo)))
        // La pantalla de detrás ya había leído la cuenta.
        #expect(banco.cuenta.transactions?.count == 1)
        let resumen = try await banco.importarComoLaHoja(
            url: banco.escribirCSV(archivo), saltaRepetidas: saltaRepetidas)
        #expect(banco.cuenta.transactions?.count == resumen.createdCount + 1, "la pantalla lo ve sin consultar nada")

        #expect(try foto(nuevo(banco.container)) == fotoVieja)
        #expect(resumen.createdCount == viejo.createdCount)
        #expect(resumen.createdCount == (saltaRepetidas ? 94 : 95))
        #expect(resumen.skippedDuplicateCount == viejo.skippedDuplicateCount)
        #expect(resumen.failures.count == viejo.failures.count)
        #expect(resumen.failures.count == 1)
        #expect(resumen.dateRange?.start == viejo.drafts.map(\.date).min())
        #expect(resumen.dateRange?.end == viejo.drafts.map(\.date).max())
        #expect(try foto(banco.context) == fotoVieja)

        _ = try await ImportUndoService.undo(in: banco.context)
        #expect(try foto(nuevo(banco.container)) == previo)
    }

    @Test("Un fallo al guardar no deja nada, aunque otro contexto guarde en medio; y lo del otro se queda")
    func falloAMitad_noDejaNada_aunqueOtroGuardeEnMedio() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let url = try banco.escribirCSV(Self.archivo)
        let antes = try foto(banco.context)
        let container = banco.container
        let cuentaID = banco.cuenta.persistentModelID
        let pasadas = Contador()

        await #expect(throws: FalloForzado.self) {
            _ = try await banco.importarComoLaHoja(url: url, seams: .init(
                beforeSave: {
                    // La nube baja un cambio justo aquí, y toca la misma cuenta: la pasada se repite y falla al guardar.
                    pasadas.suma()
                    guard pasadas.valor == 1 else { return }
                    let nube = ModelContext(container)
                    nube.autosaveEnabled = false
                    let cuentas = try nube.fetch(FetchDescriptor<Account>())
                    cuentas.first { $0.persistentModelID == cuentaID }?.name = "Renombrada"
                    nube.insert(Yala.Tag(name: "de-la-nube"))
                    try nube.save()
                },
                save: { _ in throw FalloForzado() }))
        }
        // Y un guardado posterior de la pantalla tampoco lo rescata.
        banco.context.insert(Yala.Tag(name: "de-la-pantalla"))
        try banco.context.save()

        let esperado = (antes.map { $0.replacingOccurrences(of: "cuenta|Banco|", with: "cuenta|Renombrada|") }
            + ["tag|de-la-nube", "tag|de-la-pantalla"]).sorted()
        #expect(try foto(nuevo(container)) == esperado)
        #expect(ImportUndoService.current() == nil, "sin import no hay nada que deshacer")
    }

    /// SwiftData escribe la fila entera de la cuenta que recibe movimientos: sin repetir la pasada, el nombre volvía al de
    /// antes. El `beforeSave` cambia la cuenta solo la primera vez, como un cambio que baja una vez de la nube.
    @Test("Si otro cambia la cuenta en medio, se repite la pasada y quedan las dos cosas")
    func otroGuardaEnMedio_quedanLasDosCosas() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let container = banco.container
        let cuentaID = banco.cuenta.persistentModelID
        let pasadas = Contador()
        let resumen = try await banco.importarComoLaHoja(url: banco.escribirCSV(filas: 200), seams: .init(beforeSave: {
            pasadas.suma()
            guard pasadas.valor == 1 else { return }
            let nube = ModelContext(container)
            nube.autosaveEnabled = false
            let cuenta = try #require(try nube.fetch(FetchDescriptor<Account>()).first { $0.persistentModelID == cuentaID })
            cuenta.name = "Renombrada"
            nube.insert(TransactionItem(date: .distantPast, amount: -7, currencyCode: "PEN", account: cuenta))
            try nube.save()
        }))
        #expect(resumen.createdCount == 200)
        #expect(pasadas.valor == 2)
        let fresco = nuevo(container)
        let cuenta = try #require(try fresco.fetch(FetchDescriptor<Account>()).first)
        #expect(cuenta.name == "Renombrada")
        #expect(cuenta.transactions?.count == 201)
        #expect(try fresco.fetch(FetchDescriptor<TransactionItem>()).allSatisfy { $0.account != nil })
    }

    @Test("Si la nube baja en medio una categoría que el archivo también crea, no quedan dos")
    func categoriaQueLlegaEnMedio_noSeDuplica() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let container = banco.container
        let pasadas = Contador()
        _ = try await banco.importarComoLaHoja(url: banco.escribirCSV(Self.archivo), seams: .init(beforeSave: {
            pasadas.suma()
            guard pasadas.valor == 1 else { return }
            let nube = ModelContext(container)
            nube.autosaveEnabled = false
            nube.insert(Yala.Category(name: "Mascotas", colorHex: "#22AA88", isIncome: false))
            try nube.save()
        }))
        let mascotas = try nuevo(container).fetch(FetchDescriptor<Yala.Category>()).filter { $0.name == "Mascotas" }
        #expect(mascotas.count == 1)
        #expect(mascotas.first?.transactions?.count == 1)
    }

    @Test("Si la cuenta no deja de cambiar, se rinde sin dejar nada")
    func cuentaQueNoDejaDeCambiar_seRindeSinDejarNada() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let container = banco.container
        let pasadas = Contador()
        await #expect(throws: ImportFueraDelHilo.Failure.keepsChanging) {
            _ = try await banco.importarComoLaHoja(url: banco.escribirCSV(filas: 20), seams: .init(beforeSave: {
                pasadas.suma()
                let nube = ModelContext(container)
                nube.autosaveEnabled = false
                try nube.fetch(FetchDescriptor<Account>()).first?.name = "Cambio \(pasadas.valor)"
                try nube.save()
            }))
        }
        #expect(pasadas.valor == ImportFueraDelHilo.maxAttempts)
        #expect(try nuevo(container).fetchCount(FetchDescriptor<TransactionItem>()) == 0)
    }

    @Test("La fecha del saldo inicial que adelanta el import se ve en la pantalla")
    func saldoInicialAdelantado_seVeEnLaPantalla() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        // Con un solo movimiento posterior al archivo, el saldo inicial queda después de lo que se importa.
        let tardio = TransactionItem(
            date: Date(timeIntervalSince1970: 1_780_000_000), amount: -1, currencyCode: "PEN", account: banco.cuenta)
        banco.context.insert(tardio)
        let ajuste = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: banco.context))
        let saldo = InitialBalanceService.setInitialBalance(
            amount: 100, for: banco.cuenta, subcategory: ajuste, allTransactions: [tardio], context: banco.context)
        try banco.context.save()
        let antes = saldo.date
        let resumen = try await banco.importarComoLaHoja(url: banco.escribirCSV(Self.archivo))
        #expect(saldo.date < antes)
        #expect(saldo.date <= (try #require(resumen.dateRange)).start)
    }

    @Test("Si la cuenta se borra mientras importa, no entra nada")
    func cuentaBorradaEnMedio_noEntraNada() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let url = try banco.escribirCSV(Self.archivo)
        let container = banco.container
        await #expect(throws: ImportPreviewService.Failure.accountUnavailable) {
            _ = try await banco.importarComoLaHoja(url: url, seams: .init(beforeSave: {
                let nube = ModelContext(container)
                nube.autosaveEnabled = false
                for cuenta in try nube.fetch(FetchDescriptor<Account>()) { nube.delete(cuenta) }
                try nube.save()
            }))
        }
        #expect(try nuevo(container).fetchCount(FetchDescriptor<TransactionItem>()) == 0)
    }

    @Test("Guarda una sola vez")
    func guardaUnaSolaVez() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let cuenta = Contador()
        _ = try await banco.importarComoLaHoja(url: banco.escribirCSV(filas: 300), seams: .init(save: {
            cuenta.suma()
            #expect(!Thread.isMainThread)
            try $0.save()
        }))
        #expect(cuenta.valor == 1)
        #expect(try nuevo(banco.container).fetchCount(FetchDescriptor<TransactionItem>()) == 300)
    }

    @Test("La nube recoge cada movimiento importado, con su cuenta y su categoría")
    func laNubeRecogeLoImportado() async throws {
        let banco = try BancoEnDisco()
        defer { banco.retirar() }
        let engine = CloudSyncEngine()
        engine.drainOnce(context: banco.context)
        let base = Set(try banco.context.fetch(FetchDescriptor<SyncOutbox>()).map(\.clientMutationID))
        _ = try await banco.importarComoLaHoja(url: banco.escribirCSV(filas: 60))
        #expect(engine.drainOnce(context: banco.context))
        let nuevas = try banco.context.fetch(FetchDescriptor<SyncOutbox>()).filter { !base.contains($0.clientMutationID) }
        let ids = Set(try banco.context.fetch(FetchDescriptor<TransactionItem>()).compactMap(\.syncID))
        #expect(ids.count == 60)
        #expect(ids.isSubset(of: Set(nuevas.map(\.syncID))))
    }

    @Test("Las tres rutas de la hoja y «Importa tu último mes» van por el contexto propio")
    func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func fuente(_ ruta: String) throws -> String {
            try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        }
        let hoja = try fuente("Yala/App/Views/Import/ImportIntroSheet.swift")
        #expect(hoja.components(separatedBy: "ImportFueraDelHilo.importAndSave(").count - 1 == 3)
        #expect(hoja.components(separatedBy: "remembersForUndo: true").count - 1 == 3)
        #expect(hoja.contains(".interactiveDismissDisabled(isImporting)"))
        let importar24 = try fuente("Yala/App/Logic/Importar24/Importar24Guardado.swift")
        #expect(importar24.contains("ImportFueraDelHilo.importAndSave("))
        #expect(!importar24.contains("TransactionCSVImportService.importFile("))
    }
}

private final class Contador: @unchecked Sendable {
    private let lock = NSLock()
    private var cuenta = 0
    var valor: Int { lock.withLock { cuenta } }
    func suma() { lock.withLock { cuenta += 1 } }
}
