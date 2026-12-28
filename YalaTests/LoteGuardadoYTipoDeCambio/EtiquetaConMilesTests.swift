//
//  EtiquetaConMilesTests.swift
//  YalaTests / LoteGuardadoYTipoDeCambio
//
//  Card YAL-785: guardar un movimiento con una etiqueta que ya llevan miles no puede cargar todos esos movimientos, y lo
//  que queda en el disco, en el historial del que leen iCloud y la nube, y en la app es lo mismo que con la asignación
//  normal. Lo mismo con los intereses de una compra en cuotas en una tarjeta con miles.
//
//  `.lastUsedAccountIsolated`: guardar desde el formulario escribe la última cuenta usada en el App Group real.
//

import Foundation
import SQLite3
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized, .lastUsedAccountIsolated)
struct EtiquetaConMilesTests {

    struct Almacen {
        let dir: URL
        let container: ModelContainer
        let context: ModelContext
        let cuenta: Account
        let otraCuenta: Account
        let subcategoria: Subcategory
        let mucha: Yala.Tag
        let otra: Yala.Tag

        func enDisco() -> ModelContext {
            let context = ModelContext(container)
            context.autosaveEnabled = false
            return context
        }
    }

    /// Un almacén en disco con `filas` movimientos en una tarjeta y con la misma etiqueta. Se abre de nuevo tras sembrar:
    /// ningún movimiento está en memoria, como al abrir la app.
    private func almacen(filas: Int) throws -> Almacen {
        let dir = CuelguesFixture.freshDir()
        try autoreleasepool {
            let siembra = ModelContext(try CuelguesFixture.makeContainer(dir))
            siembra.autosaveEnabled = false
            let cuenta = Account(name: "Grande", currencyCode: "PEN", colorHex: "#000000", iconName: "x",
                                 type: AccountType.creditCard.rawValue)
            cuenta.creditCardStatementDay = 20
            cuenta.creditCardPaymentDay = 5
            cuenta.shortcutID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
            let otraCuenta = Account(name: "Pequeña", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
            let categoria = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
            categoria.syncID = UUID(uuidString: "00000000-0000-0000-0000-000000000003")
            let subcategoria = Subcategory(name: "Súper", category: categoria)
            subcategoria.shortcutID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
            let mucha = Yala.Tag(id: try #require(UUID(uuidString: "00000000-0000-0000-0000-00000000000A")), name: "Mucha")
            let otra = Yala.Tag(id: try #require(UUID(uuidString: "00000000-0000-0000-0000-00000000000B")), name: "Otra")
            for modelo in [cuenta, otraCuenta, categoria, subcategoria, mucha, otra] as [any PersistentModel] {
                siembra.insert(modelo)
            }
            try siembra.save()
            var registros: [TransactionItem] = []
            for i in 0..<filas {
                let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000 - Double(i) * 3_600),
                                         amount: -Double(i % 90 + 1), currencyCode: "PEN")
                AltaDeMovimiento.insertar(tx, cuenta: cuenta, categoria: categoria, subcategoria: subcategoria, en: siembra)
                registros.append(tx)
            }
            RelacionesEnLote.ponerEtiquetas(registros.map { (registro: $0, etiquetas: [mucha]) })
            try siembra.save()
        }
        let container = try CuelguesFixture.makeContainer(dir)
        let context = container.mainContext
        context.autosaveEnabled = false
        let cuentas = try context.fetch(FetchDescriptor<Account>())
        let etiquetas = try context.fetch(FetchDescriptor<Yala.Tag>())
        return Almacen(
            dir: dir, container: container, context: context,
            cuenta: try #require(cuentas.first { $0.name == "Grande" }),
            otraCuenta: try #require(cuentas.first { $0.name == "Pequeña" }),
            subcategoria: try #require(try context.fetch(FetchDescriptor<Subcategory>()).first),
            mucha: try #require(etiquetas.first { $0.name == "Mucha" }),
            otra: try #require(etiquetas.first { $0.name == "Otra" }))
    }

    private func nuevo() -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_100_000), amount: -12, currencyCode: "PEN")
        tx.createdAt = Date(timeIntervalSince1970: 1_700_100_000)
        tx.syncID = UUID(uuidString: "00000000-0000-0000-0000-000000000004")
        return tx
    }

    private func alta(_ tx: TransactionItem, con etiquetas: [Yala.Tag], directa: Bool, en a: Almacen) {
        AltaDeMovimiento.insertar(
            tx, cuenta: a.cuenta, categoria: a.subcategoria.category, subcategoria: a.subcategoria,
            etiquetas: directa ? etiquetas : [], en: a.context)
        if !directa { tx.setTags(from: etiquetas) }
    }

    private static func ms(_ d: Duration) -> Double {
        Double(d.components.seconds) * 1_000 + Double(d.components.attoseconds) / 1e15
    }

    // MARK: - El tiempo

    /// Guardar desde el formulario, un gasto y una transferencia. El techo de 50 ms es el del ticket; solo se exige con
    /// `YALA_MEDIR_YAL785=1`, porque el runner del CI es más lento. Siempre se exige la proporción con la asignación normal.
    @Test func guardarConUnaEtiquetaDe20000_noCargaSusMovimientos() throws {
        let a = try almacen(filas: 20_000)
        defer { discardTestStoreDirectory(a.dir) }
        let clock = ContinuousClock()

        let gasto = (0..<5).map { _ in
            let vm = NewTransactionViewModel()
            vm.transactionType = .expense
            vm.amountString = "12"
            vm.selectedAccount = a.cuenta
            vm.selectedSubcategory = a.subcategoria
            vm.selectedTags = [a.mucha]
            var guardados: [TransactionItem]?
            let tiempo = clock.measure { guardados = vm.save(context: a.context) }
            #expect(guardados?.first?.tags?.map(\.name) == ["Mucha"])
            #expect(guardados?.first?.tagIDsSet == [a.mucha.id])
            return Self.ms(tiempo)
        }
        let transferencia = (0..<3).map { _ in
            let vm = NewTransactionViewModel()
            vm.transactionType = .transfer
            vm.amountString = "12"
            vm.sourceAccount = a.cuenta
            vm.destinationAccount = a.otraCuenta
            vm.selectedTags = [a.mucha]
            var guardados: [TransactionItem]?
            let tiempo = clock.measure { guardados = vm.save(context: a.context) }
            #expect(guardados?.count == 2)
            #expect(guardados?.allSatisfy { $0.tags?.count == 1 && $0.tagIDsSet == [a.mucha.id] } == true)
            return Self.ms(tiempo)
        }
        // Editar uno guardado para ponerle la etiqueta.
        let edicion = try (0..<3).map { _ in
            let tx = nuevo()
            tx.syncID = UUID()
            alta(tx, con: [], directa: true, en: a)
            try a.context.save()
            let vm = NewTransactionViewModel()
            vm.editingTransaction = tx
            vm.transactionType = .expense
            vm.amountString = "12"
            vm.selectedAccount = a.cuenta
            vm.selectedSubcategory = a.subcategoria
            vm.selectedTags = [a.mucha]
            var guardados: [TransactionItem]?
            let tiempo = clock.measure { guardados = vm.save(context: a.context) }
            #expect(guardados?.first === tx && tx.tags?.map(\.name) == ["Mucha"])
            return Self.ms(tiempo)
        }
        let normal = try (0..<3).map { _ in
            let tx = nuevo()
            tx.syncID = UUID()
            return Self.ms(try clock.measure {
                alta(tx, con: [a.mucha], directa: false, en: a)
                try a.context.save()
            })
        }
        print("MEDIDA-YAL785 etiqueta normal=\(normal.map { Int($0) }) gasto=\(gasto.map { Int($0) }) "
              + "transferencia=\(transferencia.map { Int($0) }) edicion=\(edicion.map { Int($0) }) ms")
        #expect(try #require(gasto.min()) < (try #require(normal.min())) / 3)
        #expect(try #require(transferencia.min()) < (try #require(normal.min())) / 3)
        #expect(try #require(edicion.min()) < (try #require(normal.min())) / 3)
        if ProcessInfo.processInfo.environment["YALA_MEDIR_YAL785"] == "1" {
            // La mediana: el primer guardado del proceso paga además lo que se estrena (tasas, métricas).
            #expect(gasto.sorted()[2] < 50)
            #expect(transferencia.sorted()[1] < 50)
            #expect(edicion.sorted()[1] < 50)
        }
        // 5 gastos, 3 transferencias de dos patas, 3 ediciones y 3 altas normales.
        #expect(a.mucha.transactions?.count == 20_017)
    }

    /// Los intereses de los cortes ya pasados de una compra, en una tarjeta con 20.000 movimientos.
    @Test func interesesDeCuotas_noCarganLosMovimientosDeLaTarjeta() throws {
        let a = try almacen(filas: 20_000)
        defer { discardTestStoreDirectory(a.dir) }
        let calendar = CorteCuadraConElBancoTests.calendar
        let fecha = CorteCuadraConElBancoTests.date(2026, 3, 10, 15)
        let compra = TransactionItem(date: fecha, amount: -6_000, currencyCode: "PEN")
        compra.note = "Laptop"
        compra.createdAt = fecha
        compra.installmentCount = 12
        compra.installmentAnnualRate = 0.45
        compra.installmentFirstDueDate = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: fecha, statementDay: 20, paymentDay: 5, calendar: calendar)
        AltaDeMovimiento.insertar(
            compra, cuenta: a.cuenta, categoria: a.subcategoria.category, subcategoria: a.subcategoria, en: a.context)
        try a.context.save()

        let clock = ContinuousClock()
        var resultado = InteresCuotasService.Resultado()
        let intereses = Self.ms(clock.measure {
            resultado = InteresCuotasService.reconciliar(
                context: a.context, hoy: CorteCuadraConElBancoTests.date(2026, 10, 25), calendar: calendar, avisa: false)
        })
        #expect(resultado.creados == 8)
        let suelto = nuevo()
        let normal = Self.ms(try clock.measure {
            suelto.account = a.cuenta
            suelto.category = a.subcategoria.category
            a.context.insert(suelto)
            try a.context.save()
        })
        print("MEDIDA-YAL785 intereses 8 cortes=\(Int(intereses)) un alta normal=\(Int(normal)) ms")
        #expect(intereses < normal / 2)

        let enDisco = try a.enDisco().fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.metaRef != nil }))
        #expect(enDisco.count == 8)
        #expect(enDisco.allSatisfy {
            $0.account?.name == "Grande" && $0.category?.name == "Comida" && $0.subcategory?.name == "Súper" && $0.amount < 0
        })
        #expect(a.cuenta.transactions?.count == 20_010)
    }

    // MARK: - Lo mismo que antes

    /// Filas del almacén, en texto. Lee el fichero, no el contexto: es lo que ven iCloud y otro proceso.
    private static func sql(_ dir: URL, _ consulta: String) throws -> [String] {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        try #require(sqlite3_open_v2(dir.appendingPathComponent("p.sqlite").path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
        var fila: OpaquePointer?
        try #require(sqlite3_prepare_v2(db, consulta, -1, &fila, nil) == SQLITE_OK)
        defer { sqlite3_finalize(fila) }
        var filas: [String] = []
        while sqlite3_step(fila) == SQLITE_ROW {
            filas.append((0..<sqlite3_column_count(fila)).map { columna in
                sqlite3_column_text(fila, columna).map { String(cString: $0) } ?? "NULL"
            }.joined(separator: "|"))
        }
        return filas
    }

    /// Qué filas y qué columnas cambiaron desde la transacción `desde`. Las etiquetas y las cuentas van por nombre: su
    /// número de fila sale del orden en que se guardaron, que no es fijo.
    private static func historial(_ dir: URL, desde: String) throws -> [String] {
        try sql(dir, """
            select p.Z_NAME, coalesce(
              (select ZNAME from ZTAG where p.Z_NAME = 'Tag' and Z_PK = c.ZENTITYPK),
              (select ZNAME from ZACCOUNT where p.Z_NAME = 'Account' and Z_PK = c.ZENTITYPK), c.ZENTITYPK),
            c.ZCHANGETYPE, hex(c.ZCOLUMNS) from ACHANGE c
            join Z_PRIMARYKEY p on p.Z_ENT = c.ZENTITY where c.ZTRANSACTIONID > \(desde) order by 1, 2, 3
            """)
    }

    /// El historial que deja un alta con dos etiquetas (de ahí exporta iCloud) y lo que el motor de la nube apunta para
    /// subir: idénticos por los dos caminos.
    @Test func iCloudYLaNube_recibenLoMismo() throws {
        func deja(directa: Bool) throws -> (historial: [String], nube: [String]) {
            let a = try almacen(filas: 5)
            defer { discardTestStoreDirectory(a.dir) }
            let motor = CloudSyncEngine()
            motor.drainOnce(context: a.context)
            let antes = Set(try a.context.fetch(FetchDescriptor<SyncOutbox>()).map(\.persistentModelID))
            let desde = try #require(try Self.sql(a.dir, "select max(Z_PK) from ATRANSACTION").first)
            alta(nuevo(), con: [a.mucha, a.otra], directa: directa, en: a)
            try a.context.save()
            let historial = try Self.historial(a.dir, desde: desde)
            motor.drainOnce(context: a.context)
            let nube = try a.context.fetch(FetchDescriptor<SyncOutbox>())
                .filter { !antes.contains($0.persistentModelID) }
                .map { "\($0.entityType) \($0.opRaw) \($0.syncID) \(try Self.canonico($0.fieldsJSON))" }
                .sorted()
            return (historial, nube)
        }
        let directa = try deja(directa: true), normal = try deja(directa: false)
        #expect(directa.historial.filter { $0.hasPrefix("Tag|") }.count == 2, "premisa: las etiquetas salen en el historial")
        #expect(directa.nube.contains { $0.lowercased().contains("00000000-0000-0000-0000-00000000000a") },
                "premisa: la etiqueta viaja en la fila")
        #expect(directa.historial == normal.historial)
        #expect(directa.nube == normal.nube)
    }

    @Test(arguments: [true, false])
    func enLaAppQuedaIgual(directa: Bool) throws {
        let a = try almacen(filas: 20)
        defer { discardTestStoreDirectory(a.dir) }
        let tx = nuevo()
        // Repetida a propósito: en la relación va una vez.
        alta(tx, con: [a.mucha, a.otra, a.mucha], directa: directa, en: a)
        #expect(Set((tx.tags ?? []).map(\.name)) == ["Mucha", "Otra"])
        try a.context.save()
        #expect(a.mucha.transactions?.count == 21)
        #expect(a.otra.transactions?.map(\.persistentModelID) == [tx.persistentModelID])
        let disco = a.enDisco()
        let id = tx.persistentModelID
        let guardado = try #require(try disco.fetch(FetchDescriptor<TransactionItem>()).first { $0.persistentModelID == id })
        #expect((guardado.tags ?? []).map(\.name).sorted() == ["Mucha", "Otra"])
        #expect(guardado.tagIDsSet == [a.mucha.id, a.otra.id])
        let etiquetas = try disco.fetch(FetchDescriptor<Yala.Tag>())
        #expect(etiquetas.first { $0.name == "Mucha" }?.transactions?.count == 21)
    }

    /// Editar un movimiento guardado: añadir una etiqueta, cambiar una por otra y quitarla. En la app, en el disco, en el
    /// historial y en la nube queda lo mismo que con la asignación normal.
    @Test(arguments: [["Mucha", "Otra"], ["Mucha"], ["Otra"], []])
    func alEditar_quedaIgual(finales: [String]) throws {
        func edita(directa: Bool) throws -> [String] {
            let a = try almacen(filas: 5)
            defer { discardTestStoreDirectory(a.dir) }
            let tx = nuevo()
            alta(tx, con: [a.otra], directa: false, en: a)
            try a.context.save()
            let motor = CloudSyncEngine()
            motor.drainOnce(context: a.context)
            let antes = Set(try a.context.fetch(FetchDescriptor<SyncOutbox>()).map(\.persistentModelID))
            let desde = try #require(try Self.sql(a.dir, "select max(Z_PK) from ATRANSACTION").first)
            let etiquetas = [a.mucha, a.otra].filter { finales.contains($0.name) }
            if directa {
                AltaDeMovimiento.etiquetar(tx, con: etiquetas, en: a.context)
            } else {
                tx.setTags(from: etiquetas)
            }
            try a.context.save()
            #expect(Set((tx.tags ?? []).map(\.name)) == Set(finales))
            #expect(a.mucha.transactions?.count == (finales.contains("Mucha") ? 6 : 5))
            #expect(a.otra.transactions?.count == (finales.contains("Otra") ? 1 : 0))
            let id = tx.persistentModelID
            let guardado = try #require(
                try a.enDisco().fetch(FetchDescriptor<TransactionItem>()).first { $0.persistentModelID == id })
            #expect(Set((guardado.tags ?? []).map(\.name)) == Set(finales))
            #expect((guardado.tagIDsSet ?? []) == Set(etiquetas.map(\.id)))
            let historial = try Self.historial(a.dir, desde: desde)
            motor.drainOnce(context: a.context)
            return historial + (try a.context.fetch(FetchDescriptor<SyncOutbox>())
                .filter { !antes.contains($0.persistentModelID) }
                .map { "\($0.entityType) \($0.opRaw) \($0.syncID) \(try Self.canonico($0.fieldsJSON))" }.sorted())
        }
        let directa = try edita(directa: true), normal = try edita(directa: false)
        #expect(directa == normal)
    }

    private static func canonico(_ json: String) throws -> String {
        let objeto = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let data = try JSONSerialization.data(withJSONObject: objeto, options: [.sortedKeys])
        return try #require(String(data: data, encoding: .utf8))
    }

    /// Después del alta, quitar una etiqueta, cambiarla o borrarla funciona como siempre.
    @Test func despuesDelAlta_quitarCambiarYBorrarLaEtiqueta() throws {
        let a = try almacen(filas: 5)
        defer { discardTestStoreDirectory(a.dir) }
        let sinMucha = nuevo(), cambiado = nuevo(), otro = nuevo()
        for tx in [sinMucha, cambiado, otro] {
            tx.syncID = UUID()
            alta(tx, con: [a.mucha], directa: true, en: a)
        }
        // Antes de guardar también se puede cambiar.
        cambiado.setTags(from: [a.otra])
        try a.context.save()
        #expect(a.mucha.transactions?.count == 7)
        #expect(a.otra.transactions?.count == 1)
        sinMucha.setTags(from: [])
        try a.context.save()
        #expect(a.mucha.transactions?.count == 6)
        a.context.delete(a.mucha)
        try a.context.save()
        let disco = try a.enDisco().fetch(FetchDescriptor<TransactionItem>())
        #expect(disco.count == 8)
        #expect(disco.flatMap { $0.tags ?? [] }.map(\.name) == ["Otra"])
    }

    /// Quien reescribe la lista de la etiqueta justo después de un alta sin guardar no la suelta.
    @Test func laListaYaLeida_noSueltaLaEtiqueta() throws {
        let a = try almacen(filas: 10)
        defer { discardTestStoreDirectory(a.dir) }
        let leida = try #require(a.mucha.transactions)
        alta(nuevo(), con: [a.mucha], directa: true, en: a)
        RelacionesEnLote.ponerEtiquetas([(registro: leida[0], etiquetas: [a.otra])])
        a.mucha.name = "Mucha 2"
        try a.context.save()
        let etiquetas = try a.enDisco().fetch(FetchDescriptor<Yala.Tag>())
        #expect(etiquetas.first { $0.name == "Mucha 2" }?.transactions?.count == 10)
        #expect(etiquetas.first { $0.name == "Otra" }?.transactions?.count == 1)
    }

    /// Una etiqueta sin guardar, o quitar etiquetas de un movimiento guardado, va por la asignación normal.
    @Test func loQueNoEsUnAltaLimpia_vaPorLaAsignacionNormal() throws {
        let a = try almacen(filas: 3)
        defer { discardTestStoreDirectory(a.dir) }
        let sinGuardar = Yala.Tag(name: "Nueva")
        a.context.insert(sinGuardar)
        let guardado = try #require(try a.context.fetch(FetchDescriptor<TransactionItem>()).first)
        let tx = nuevo()
        a.context.insert(tx)
        let antes = AltaDeMovimiento._testEnlacesDirectos
        AltaDeMovimiento.etiquetar(tx, con: [a.mucha, sinGuardar], en: a.context)
        AltaDeMovimiento.etiquetar(guardado, con: [], en: a.context)
        #expect(AltaDeMovimiento._testEnlacesDirectos == antes)
        try a.context.save()
        #expect(a.mucha.transactions?.count == 3)
        #expect(sinGuardar.transactions?.count == 1)
    }

    /// La Bandeja aprueba con la etiqueta por el camino directo, de una en una y en lote.
    @Test func laBandeja_etiquetaPorElCaminoDirecto() throws {
        let a = try almacen(filas: 3)
        defer { discardTestStoreDirectory(a.dir) }
        DraftService.shared.setContext(a.context)
        defer { DraftService.shared.setContext(nil) }
        func borrador(_ nota: String, _ monto: Double) throws -> InboxDraft {
            let draft = InboxDraft(note: nota, amount: monto, date: .now, account: a.cuenta, subcategory: a.subcategoria,
                                   needsUserInput: [])
            a.context.insert(draft)
            draft.setTags(from: [a.mucha])
            try a.context.save()
            return draft
        }
        let uno = try borrador("Cena", -25), dos = try borrador("Taxi", -9)
        let antes = AltaDeMovimiento._testEnlacesDirectos
        let tx = try DraftService.shared.approveDraft(uno, currencyConverter: CurrencyConverter())
        let lote = try DraftService.shared.bulkApprove([dos], currencyConverter: CurrencyConverter())
        #expect(AltaDeMovimiento._testEnlacesDirectos - antes == 8)
        #expect(([tx] + lote).allSatisfy { $0.tags?.map(\.name) == ["Mucha"] && $0.tagIDsSet == [a.mucha.id] })
        #expect(a.mucha.transactions?.count == 5)
    }
}
