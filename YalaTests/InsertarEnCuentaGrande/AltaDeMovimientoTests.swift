//
//  AltaDeMovimientoTests.swift
//  YalaTests / InsertarEnCuentaGrande
//
//  Card YAL-120: guardar un movimiento en una cuenta con miles no puede cargar la lista entera de la cuenta, y lo que
//  queda guardado, y lo que sube a la nube, es lo mismo que con la asignación normal.
//
//  `.lastUsedAccountIsolated`: guardar desde el formulario escribe la última cuenta usada en el App Group real.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized, .lastUsedAccountIsolated)
struct AltaDeMovimientoTests {

    struct Almacen {
        let dir: URL
        let container: ModelContainer
        let context: ModelContext
        let cuenta: Account
        let otraCuenta: Account
        let categoria: Yala.Category
        let subcategoria: Subcategory

        func movimientosEnDisco() throws -> [TransactionItem] {
            try ModelContext(container).fetch(FetchDescriptor<TransactionItem>())
        }
    }

    /// Un almacén en disco con `filas` movimientos en la misma cuenta, categoría y subcategoría. Se abre de nuevo tras
    /// sembrar: ningún movimiento está en memoria, como al abrir la app.
    private func almacen(filas: Int) throws -> Almacen {
        let dir = CuelguesFixture.freshDir()
        try autoreleasepool {
            let siembra = ModelContext(try CuelguesFixture.makeContainer(dir))
            siembra.autosaveEnabled = false
            let cuenta = Account(name: "Grande", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
            let otra = Account(name: "Otra", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
            let categoria = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
            let subcategoria = Subcategory(name: "Súper", category: categoria)
            siembra.insert(cuenta)
            siembra.insert(otra)
            siembra.insert(categoria)
            siembra.insert(subcategoria)
            try siembra.save()
            for i in 0..<filas {
                let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000 - Double(i) * 3_600),
                                         amount: -Double(i % 90 + 1), currencyCode: "PEN")
                AltaDeMovimiento.insertar(tx, cuenta: cuenta, categoria: categoria, subcategoria: subcategoria, en: siembra)
            }
            try siembra.save()
        }
        let container = try CuelguesFixture.makeContainer(dir)
        let context = container.mainContext
        context.autosaveEnabled = false
        let cuentas = try context.fetch(FetchDescriptor<Account>())
        return Almacen(
            dir: dir, container: container, context: context,
            cuenta: try #require(cuentas.first { $0.name == "Grande" }),
            otraCuenta: try #require(cuentas.first { $0.name == "Otra" }),
            categoria: try #require(try context.fetch(FetchDescriptor<Yala.Category>()).first),
            subcategoria: try #require(try context.fetch(FetchDescriptor<Subcategory>()).first))
    }

    private func nuevo(_ amount: Double = -12) -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_100_000), amount: amount, currencyCode: "PEN")
        tx.createdAt = Date(timeIntervalSince1970: 1_700_100_000)
        return tx
    }

    private func alta(_ tx: TransactionItem, directa: Bool, en a: Almacen) {
        if directa {
            AltaDeMovimiento.insertar(tx, cuenta: a.cuenta, categoria: a.categoria, subcategoria: a.subcategoria, en: a.context)
        } else {
            tx.category = a.categoria
            tx.subcategory = a.subcategoria
            tx.account = a.cuenta
            a.context.insert(tx)
        }
    }

    private static func ms(_ d: Duration) -> Double {
        Double(d.components.seconds) * 1_000 + Double(d.components.attoseconds) / 1e15
    }

    // MARK: - El tiempo

    /// El guardado del formulario con 20.000 movimientos en la cuenta: sin ninguno en memoria (Yala recién abierta) y con
    /// todos (el Panel ya cargó). El techo de 50 ms es el del ticket; solo se exige con `YALA_MEDIR_YAL120=1`, porque el
    /// runner del CI es más lento. Siempre se exige la proporción con la asignación normal, en la misma máquina.
    @Test func guardarEnUnaCuentaCon20000_noCargaSuLista() throws {
        let a = try almacen(filas: 20_000)
        defer { discardTestStoreDirectory(a.dir) }
        let clock = ContinuousClock()

        func formulario() -> [Double] {
            (0..<5).map { _ in
                let vm = NewTransactionViewModel()
                vm.transactionType = .expense
                vm.amountString = "12"
                vm.selectedAccount = a.cuenta
                vm.selectedSubcategory = a.subcategoria
                var guardados: [TransactionItem]?
                let tiempo = clock.measure { guardados = vm.save(context: a.context) }
                #expect(guardados?.first?.account === a.cuenta)
                return Self.ms(tiempo)
            }
        }
        let sinCargar = formulario()
        let normal = try (0..<3).map { _ in
            let tx = nuevo()
            return Self.ms(try clock.measure {
                alta(tx, directa: false, en: a)
                try a.context.save()
            })
        }
        let enMemoria = try a.context.fetch(FetchDescriptor<TransactionItem>())
        let cargados = formulario()
        #expect(enMemoria.count == 20_008)

        print("MEDIDA-YAL120 normal=\(normal.map { Int($0) }) formularioSinCargar=\(sinCargar.map { Int($0) }) "
              + "formularioCargados=\(cargados.map { Int($0) }) ms")
        #expect(try #require(sinCargar.min()) < (try #require(normal.min())) / 3)
        if ProcessInfo.processInfo.environment["YALA_MEDIR_YAL120"] == "1" {
            // La mediana: el primer guardado del proceso paga además lo que se estrena (tasas, métricas).
            #expect(sinCargar.sorted()[2] < 50)
            #expect(cargados.sorted()[2] < 50)
        }
        #expect(a.cuenta.transactions?.count == 20_013)
    }

    // MARK: - Lo mismo que antes

    /// En el disco, en la lista de la cuenta y en el saldo queda lo mismo.
    @Test(arguments: [true, false])
    func quedaEnlazadoIgual(directa: Bool) throws {
        let a = try almacen(filas: 50)
        defer { discardTestStoreDirectory(a.dir) }
        let tx = nuevo()
        alta(tx, directa: directa, en: a)
        #expect(tx.account === a.cuenta && tx.category === a.categoria && tx.subcategory === a.subcategoria)
        try a.context.save()

        #expect(a.cuenta.transactions?.count == 51)
        #expect(a.categoria.transactions?.count == 51)
        #expect(a.subcategoria.transactions?.count == 51)
        let enDisco = try a.movimientosEnDisco()
        #expect(enDisco.count == 51)
        #expect(enDisco.allSatisfy { $0.account?.name == "Grande" && $0.category != nil && $0.subcategory != nil })
        let saldo = enDisco.filter { $0.account?.name == "Grande" }.reduce(Decimal(0)) { $0 + $1.summableAmount }
        #expect(saldo == -Decimal((1...50).reduce(0, +)) - 12)
    }

    /// Con la lista de la cuenta ya leída, un guardado posterior de la cuenta no suelta el movimiento nuevo.
    @Test func laListaYaLeida_noDesenlazaElAlta() throws {
        let a = try almacen(filas: 50)
        defer { discardTestStoreDirectory(a.dir) }
        let leida = try #require(a.cuenta.transactions)
        let primero = nuevo()
        alta(primero, directa: true, en: a)
        a.cuenta.name = "Grande 2"
        try a.context.save()
        #expect(leida.count == 50)
        #expect(a.cuenta.transactions?.count == 51)

        // Y quien reescribe la lista entera justo después de un alta sin guardar tampoco.
        let segundo = nuevo()
        alta(segundo, directa: true, en: a)
        RelacionesEnLote.reasignar([leida[0]], a: a.otraCuenta, uno: \.account, muchos: \.transactions)
        try a.context.save()
        let enDisco = try a.movimientosEnDisco()
        #expect(enDisco.filter { $0.account?.name == "Grande 2" }.count == 51)
        #expect(enDisco.filter { $0.account?.name == "Otra" }.count == 1)
        #expect(enDisco.allSatisfy { $0.account != nil })
    }

    /// Mover y borrar después el movimiento creado, o borrar su cuenta, funciona como siempre.
    @Test func despuesDelAlta_moverBorrarYBorrarLaCuenta() throws {
        let a = try almacen(filas: 10)
        defer { discardTestStoreDirectory(a.dir) }
        let movido = nuevo(), borrado = nuevo(), suelto = nuevo()
        for tx in [movido, borrado, suelto] { alta(tx, directa: true, en: a) }
        try a.context.save()
        movido.account = a.otraCuenta
        a.context.delete(borrado)
        try a.context.save()
        #expect(a.cuenta.transactions?.count == 11)
        #expect(a.otraCuenta.transactions?.count == 1)
        a.context.delete(a.cuenta)
        try a.context.save()
        let enDisco = try a.movimientosEnDisco()
        #expect(enDisco.count == 12)
        #expect(enDisco.filter { $0.account == nil }.count == 11)
    }

    /// Lo que el motor de la nube apunta para subir por un alta: las mismas entidades con los mismos campos.
    @Test func subeLoMismoALaNube() throws {
        func filas(directa: Bool) throws -> [String] {
            let a = try almacen(filas: 5)
            defer { discardTestStoreDirectory(a.dir) }
            // Las mismas identidades en los dos almacenes, para comparar el contenido entero.
            a.cuenta.shortcutID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
            a.subcategoria.shortcutID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
            a.categoria.syncID = UUID(uuidString: "00000000-0000-0000-0000-000000000003")
            try a.context.save()
            let motor = CloudSyncEngine()
            motor.drainOnce(context: a.context)
            let antes = Set(try a.context.fetch(FetchDescriptor<SyncOutbox>()).map(\.persistentModelID))
            let tx = nuevo()
            tx.syncID = UUID(uuidString: "00000000-0000-0000-0000-000000000004")
            alta(tx, directa: directa, en: a)
            try a.context.save()
            motor.drainOnce(context: a.context)
            return try a.context.fetch(FetchDescriptor<SyncOutbox>())
                .filter { !antes.contains($0.persistentModelID) }
                .map { "\($0.entityType) \($0.opRaw) \($0.syncID) \(try Self.canonico($0.fieldsJSON))" }
                .sorted()
        }
        let directa = try filas(directa: true)
        #expect(directa.contains { $0.contains("00000000-0000-0000-0000-000000000001") }, "premisa: la cuenta viaja")
        #expect(directa == (try filas(directa: false)))
    }

    private static func canonico(_ json: String) throws -> String {
        let objeto = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let data = try JSONSerialization.data(withJSONObject: objeto, options: [.sortedKeys])
        return try #require(String(data: data, encoding: .utf8))
    }

    // MARK: - Cuándo no va por el camino directo

    /// Un dueño sin guardar, o un movimiento que ya está en disco, va por la asignación normal y queda bien enlazado.
    @Test func loQueNoEsUnAltaLimpia_vaPorLaAsignacionNormal() throws {
        let a = try almacen(filas: 5)
        defer { discardTestStoreDirectory(a.dir) }
        let sinGuardar = Account(name: "Nueva", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        a.context.insert(sinGuardar)
        let enDisco = try #require(try a.context.fetch(FetchDescriptor<TransactionItem>()).first)

        let antes = AltaDeMovimiento._testEnlacesDirectos
        AltaDeMovimiento.insertar(nuevo(), cuenta: sinGuardar, categoria: nil, subcategoria: nil, en: a.context)
        AltaDeMovimiento.insertar(enDisco, cuenta: a.otraCuenta, categoria: nil, subcategoria: nil, en: a.context)
        #expect(AltaDeMovimiento._testEnlacesDirectos == antes)
        #expect(sinGuardar.transactions?.count == 1)
        try a.context.save()
        #expect(sinGuardar.transactions?.count == 1)
        #expect(a.otraCuenta.transactions?.count == 1)
        #expect(a.cuenta.transactions?.count == 4)
    }

    // MARK: - Quién lo usa

    private func enlaces(_ cuerpo: () throws -> Void) rethrows -> Int {
        let antes = AltaDeMovimiento._testEnlacesDirectos
        try cuerpo()
        return AltaDeMovimiento._testEnlacesDirectos - antes
    }

    private func borrador(en a: Almacen) throws -> InboxDraft {
        let draft = InboxDraft(note: "Cena", amount: -25, date: .now, account: a.cuenta, subcategory: a.subcategoria,
                               needsUserInput: [])
        a.context.insert(draft)
        try a.context.save()
        return draft
    }

    @Test func laBandeja_apruebaPorElCaminoDirecto() throws {
        let a = try almacen(filas: 5)
        defer { discardTestStoreDirectory(a.dir) }
        DraftService.shared.setContext(a.context)
        defer { DraftService.shared.setContext(nil) }

        let uno = try borrador(en: a)
        let alAprobarUno = try enlaces {
            let tx = try DraftService.shared.approveDraft(uno, currencyConverter: CurrencyConverter())
            #expect(tx.account === a.cuenta && uno.approvedTransaction === tx)
        }
        #expect(alAprobarUno == 3)
        let dos = try borrador(en: a)
        dos.note = "Taxi"
        dos.amount = -9
        try a.context.save()
        let enLote = try enlaces {
            let aprobados = try DraftService.shared.bulkApprove([dos], currencyConverter: CurrencyConverter())
            #expect(aprobados.count == 1)
        }
        #expect(enLote == 3)
        #expect(a.cuenta.transactions?.count == 7)
    }

    @Test func laTransferencia_enlazaSusDosPatasPorElCaminoDirecto() throws {
        let a = try almacen(filas: 5)
        defer { discardTestStoreDirectory(a.dir) }
        let legs = TransferPairFactory.Legs(
            outflowSubcategory: a.subcategoria, inflowSubcategory: a.subcategoria, preferredCode: "PEN",
            outAmount: -10, outAmountInPreferred: -10, outRate: 1, outIsExact: true,
            inAmount: 10, inAmountInPreferred: 10, inRate: 1, inIsExact: true)
        let delPar = try enlaces {
            let par = TransferPairFactory.insertNewPair(
                legs, source: a.cuenta, destination: a.otraCuenta, date: .now, note: "", tags: [], context: a.context)
            try a.context.save()
            #expect(par.out.account === a.cuenta && par.in.account === a.otraCuenta)
        }
        #expect(delPar == 6)
        #expect(a.cuenta.transactions?.count == 6)
        #expect(a.otraCuenta.transactions?.count == 1)
    }
}
