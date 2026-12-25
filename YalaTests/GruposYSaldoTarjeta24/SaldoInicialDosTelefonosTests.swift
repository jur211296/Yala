//
//  SaldoInicialDosTelefonosTests.swift
//  YalaTests / GruposYSaldoTarjeta24
//
//  Dos teléfonos, uno sin conexión, tocan el saldo inicial de una tarjeta: uno devuelve una parte de las cuotas o edita el
//  saldo, y el otro pasa una parte (YAL-748). Gane quien gane al sincronizar, y tanto si un borrado le gana a un cambio como si
//  no, los dos terminan con la misma deuda y ningún cambio se pierde.
//
//  Cada teléfono es un almacén aparte. «Sincronizar» hace lo que hacen iCloud y la nube: de cada fila queda un guardado, el de
//  quien gana si los dos la tocaron.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

private typealias Logica = SaldoInicialEnCuotasLogic
private typealias Servicio = SaldoInicialEnCuotasService

private struct Fila: Equatable {
    var importe: Double
    var metaRef: String?
    var tipo: String?
    var cuotas: Int?
    var creada: Date
}

@MainActor
private struct Telefono {
    let context: ModelContext
    let tarjeta: Account
    private static let cuenta = UUID()

    init(_ nombre: String) throws {
        context = try makeTestContext(fileID: "SaldoInicialDosTelefonos/\(nombre)")
        tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard.fill",
                          type: AccountType.creditCard.rawValue)
        tarjeta.shortcutID = Self.cuenta
        context.insert(tarjeta)
        try context.save()
    }

    var filas: [TransactionItem] { (tarjeta.transactions ?? []).filter { !$0.isDeleted } }
    var saldos: [TransactionItem] { filas.filter { $0.balanceAdjustmentType == Logica.tipoSaldoInicial } }
    var deuda: Double { Double(filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.amount) }) / 100 }
    func queda() throws -> Double {
        #expect(saldos.count == 1)
        return try #require(saldos.first).amount
    }

    // Lo que hace la persona.

    @discardableResult
    func pasar(_ monto: Double) throws -> TransactionItem {
        let saldo = try #require(saldos.first)
        return try #require(Servicio.pasar(de: saldo, monto: monto, cuotas: 5, proximaCuota: .now, context: context))
    }

    func devolver(_ monto: Double) throws {
        let parte = try #require(Servicio.partes(de: tarjeta).first { $0.amount == -monto })
        #expect(Servicio.devolver(parte, context: context))
    }

    /// Editar el saldo desde la cuenta: lo escrito es lo que se debe hoy, como en el formulario.
    func editarDeuda(a deudaNueva: Double) throws {
        let saldo = try #require(saldos.first)
        let sub = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context))
        _ = InitialBalanceService.setInitialBalance(amount: saldo.amount + (deudaNueva - deuda), for: tarjeta, subcategory: sub,
                                                    allTransactions: filas, context: context)
        try context.save()
        #expect(deuda == deudaNueva)
    }

    func completar() { Servicio.completarPendientes(context: context, importQuiescent: true) }

    // Las filas, como viajan.

    func foto() throws -> [UUID: Fila] {
        var foto: [UUID: Fila] = [:]
        for item in filas {
            let id = item.syncID ?? UUID()
            item.syncID = id
            foto[id] = Fila(importe: item.amount, metaRef: item.metaRef, tipo: item.balanceAdjustmentType,
                            cuotas: item.installmentCount, creada: item.createdAt)
        }
        try context.save()
        return foto
    }

    func dejar(_ foto: [UUID: Fila]) throws {
        for item in filas where item.syncID.map({ foto[$0] == nil }) ?? true { context.delete(item) }
        for (id, fila) in foto {
            let item: TransactionItem
            if let mia = filas.first(where: { $0.syncID == id }) {
                item = mia
            } else {
                item = TransactionItem(date: fila.creada, amount: fila.importe, currencyCode: "PEN")
                item.syncID = id
                item.createdAt = fila.creada
                item.account = tarjeta
                context.insert(item)
            }
            item.amount = fila.importe
            item.metaRef = fila.metaRef
            item.balanceAdjustmentType = fila.tipo
            item.installmentCount = fila.cuotas
            item.installmentFirstDueDate = fila.cuotas == nil ? nil : fila.creada
        }
        try context.save()
    }
}

/// Quién guardó el último y si un cambio revive una fila que el otro borró.
private struct Choque: CustomTestStringConvertible {
    let ganaElPrimero: Bool
    let revive: Bool
    var testDescription: String { "\(ganaElPrimero ? "gana el primero" : "gana el segundo"), \(revive ? "el cambio revive" : "el borrado manda")" }
    static let todos = [true, false].flatMap { g in [true, false].map { Choque(ganaElPrimero: g, revive: $0) } }
}

@Suite("Grupos y saldo · saldo inicial de tarjeta con dos teléfonos", .serialized)
@MainActor
struct SaldoInicialDosTelefonosTests {

    init() { Servicio.hayAlgoPresentado = { false } }

    private let creado = Date(timeIntervalSince1970: 1_790_000_000)

    private func sincronizar(base: [UUID: Fila], _ uno: Telefono, _ otro: Telefono, _ choque: Choque) throws -> [UUID: Fila] {
        let gana = try (choque.ganaElPrimero ? uno : otro).foto(), pierde = try (choque.ganaElPrimero ? otro : uno).foto()
        var queda: [UUID: Fila] = [:]
        for id in Set(base.keys).union(gana.keys).union(pierde.keys) {
            let antes = base[id], g = gana[id], p = pierde[id]
            if g != antes, p != antes {
                queda[id] = g == nil || p == nil ? (choque.revive ? g ?? p : nil) : g
            } else {
                queda[id] = g != antes ? g : p
            }
        }
        for telefono in [uno, otro] { try telefono.dejar(queda) }
        return queda
    }

    /// Los dos parten de lo mismo: 4.000 de saldo inicial con `partes` ya en cuotas.
    private func dosTelefonos(partes: [Double] = [], deAntes: [Double] = []) throws -> (Telefono, Telefono, [UUID: Fila]) {
        let uno = try Telefono("uno"), otro = try Telefono("otro")
        var foto = [UUID(): Fila(importe: -4_000 - deAntes.reduce(0, +), metaRef: nil, tipo: Logica.tipoSaldoInicial,
                                 cuotas: nil, creada: creado)]
        for (i, importe) in deAntes.enumerated() {
            foto[UUID()] = Fila(importe: importe, metaRef: nil, tipo: Logica.tipoParte, cuotas: 6,
                                creada: creado.addingTimeInterval(Double(i + 1) * 60))
        }
        try uno.dejar(foto)
        for parte in partes { try uno.pasar(parte) }
        foto = try uno.foto()
        try otro.dejar(foto)
        #expect(uno.deuda == -4_000 && otro.deuda == -4_000)
        return (uno, otro, foto)
    }

    /// Sincronizan, cada uno completa por su lado, y vuelven a sincronizar: los dos quedan iguales y estables.
    private func comprobar(_ uno: Telefono, _ otro: Telefono, base: [UUID: Fila], _ choque: Choque,
                           deuda: Double, queda: Double) throws {
        var base = try sincronizar(base: base, uno, otro, choque)
        for _ in 0..<2 {
            for telefono in [uno, otro] {
                telefono.completar()
                #expect(telefono.deuda == deuda)
                #expect(try telefono.queda() == queda)
            }
            base = try sincronizar(base: base, uno, otro, choque)
        }
        #expect(try uno.foto() == otro.foto())
        for telefono in [uno, otro] {
            #expect(telefono.deuda == deuda)
            #expect(!Servicio.completarPendientes(context: telefono.context, importQuiescent: true), "ya no hay nada que hacer")
        }
    }

    // MARK: - Devolver

    @Test("El caso del ticket: uno devuelve 1.000 y el otro pasa 500; se siguen debiendo 4.000", arguments: Choque.todos)
    fileprivate func devolverYPasar(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.devolver(1_000)
        try otro.pasar(500)
        #expect(uno.deuda == -4_000 && otro.deuda == -4_000)
        try comprobar(uno, otro, base: base, choque, deuda: -4_000, queda: -3_500)
    }

    @Test("Lo mismo con una parte guardada antes de llevar marca", arguments: Choque.todos)
    fileprivate func devolverUnaDeAntes(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(deAntes: [-1_000])
        try uno.devolver(1_000)
        try otro.pasar(500)
        try comprobar(uno, otro, base: base, choque, deuda: -4_000, queda: -3_500)
    }

    @Test("Cada uno devuelve una parte distinta", arguments: Choque.todos)
    fileprivate func devuelvenLosDos(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000, 700])
        try uno.devolver(1_000)
        try otro.devolver(700)
        try comprobar(uno, otro, base: base, choque, deuda: -4_000, queda: -4_000)
    }

    @Test("Uno devuelve una parte que el otro cambia de monto", arguments: Choque.todos)
    fileprivate func devolverYCambiarLaMisma(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.devolver(1_000)
        let suya = try #require(Servicio.partes(de: otro.tarjeta).first)
        #expect(Servicio.cambiar(suya, monto: 1_300, cuotas: 5, proximaCuota: .now, context: otro.context))
        // Si el cambio revive la parte, sigue en cuotas; si no, volvió al saldo. Lo que se debe no cambia.
        try comprobar(uno, otro, base: base, choque, deuda: -4_000, queda: choque.revive ? -2_700 : -4_000)
    }

    @Test("La fila nueva llega antes que el borrado de la parte: al llegar el borrado, vuelve a cuadrar")
    func elBorradoLlegaTarde() throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        let parte = try #require(base.first { $0.value.cuotas != nil })
        try uno.devolver(1_000)
        var aMedias = try uno.foto()
        aMedias[parte.key] = parte.value
        try otro.dejar(aMedias)
        otro.completar()
        #expect(otro.deuda == -4_000)
        var completo = try otro.foto()
        completo[parte.key] = nil
        try otro.dejar(completo)
        otro.completar()
        #expect(otro.deuda == -4_000)
        #expect(try otro.queda() == -4_000)
    }

    @Test("Borrar una parte en Registros sí baja la deuda, aunque otra se haya devuelto", arguments: Choque.todos)
    fileprivate func borrarEnRegistros(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000, 700])
        try uno.devolver(1_000)
        let suya = try #require(Servicio.partes(de: otro.tarjeta).first { $0.amount == -700 })
        otro.context.delete(suya)
        try otro.context.save()
        #expect(otro.deuda == -3_300)
        try comprobar(uno, otro, base: base, choque, deuda: -3_300, queda: -3_300)
    }

    // MARK: - Editar

    @Test("Uno edita el saldo y el otro pasa una parte: quedan los dos cambios", arguments: Choque.todos)
    fileprivate func editarYPasar(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos()
        try uno.editarDeuda(a: -4_600)
        try otro.pasar(500)
        // Lo que se veía antes: 5.100, o 4.000 con la edición perdida.
        try comprobar(uno, otro, base: base, choque, deuda: -4_600, queda: -4_100)
    }

    @Test("Lo mismo con partes ya en cuotas, con marca y sin ella", arguments: Choque.todos)
    fileprivate func editarYPasarConPartes(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [300], deAntes: [-1_000])
        try uno.editarDeuda(a: -4_600)
        try otro.pasar(500)
        try comprobar(uno, otro, base: base, choque, deuda: -4_600, queda: -2_800)
    }

    @Test("Uno edita el saldo y el otro devuelve una parte", arguments: Choque.todos)
    fileprivate func editarYDevolver(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.editarDeuda(a: -4_600)
        try otro.devolver(1_000)
        try comprobar(uno, otro, base: base, choque, deuda: -4_600, queda: -4_600)
    }

    @Test("Los dos editan el saldo: vale el último que se escribió, y no se suman", arguments: Choque.todos)
    fileprivate func editanLosDos(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.editarDeuda(a: -4_600)
        Thread.sleep(forTimeInterval: 0.01)
        try otro.editarDeuda(a: -4_200)
        try comprobar(uno, otro, base: base, choque, deuda: -4_200, queda: -3_200)
    }

    @Test("Editar el importe desde la ficha del registro cuenta igual", arguments: Choque.todos)
    fileprivate func editarDesdeLaFicha(choque: Choque) throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        let saldo = try #require(uno.saldos.first)
        let creada = saldo.createdAt
        saldo.amount = -3_600
        let nuevo = Servicio.reemplazarAlEditar(saldo, context: uno.context)
        try uno.context.save()
        #expect(nuevo !== saldo && nuevo.amount == -3_600 && nuevo.createdAt == creada)
        #expect(uno.deuda == -4_600)
        try otro.pasar(500)
        try comprobar(uno, otro, base: base, choque, deuda: -4_600, queda: -3_100)
    }

    @Test("Al fundir una edición con una devolución, lo devuelto queda en una fila nueva: el otro no la pisa")
    func loDevueltoSobreviveAOtroGuardado() throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.devolver(1_000)
        try otro.editarDeuda(a: -4_600)
        let choque = Choque(ganaElPrimero: false, revive: false)
        var foto = try sincronizar(base: base, uno, otro, choque)
        #expect(uno.saldos.count == 2)
        // Uno funde; el otro, con la hoja de cuotas abierta, pasa 500 sobre la fila editada y guarda el último.
        uno.completar()
        #expect(uno.deuda == -4_600)
        let editada = try #require(otro.saldos.first { Logica.Descontado($0.metaRef)?.edicion != 0 })
        #expect(Servicio.pasar(de: editada, monto: 500, cuotas: 5, proximaCuota: .now, context: otro.context) != nil)
        foto = try sincronizar(base: foto, uno, otro, choque)
        for telefono in [uno, otro] {
            telefono.completar()
            #expect(telefono.deuda == -4_600)
            #expect(try telefono.queda() == -4_100)
        }
    }

    @Test("Dos saldos de cuentas fundidas no son el mismo: no se borra ninguno")
    func cuentasFundidas() throws {
        let (uno, _, _) = try dosTelefonos()
        try uno.editarDeuda(a: -4_600)
        let ajeno = TransactionItem(date: creado, amount: -1_500, currencyCode: "PEN")
        ajeno.balanceAdjustmentType = Logica.tipoSaldoInicial
        ajeno.createdAt = creado.addingTimeInterval(86_400)
        ajeno.account = uno.tarjeta
        uno.context.insert(ajeno)
        try uno.context.save()
        uno.completar()
        #expect(uno.saldos.count == 2 && uno.deuda == -6_100)
    }

    // MARK: - Un solo teléfono, y lo que no se toca

    @Test("Con una hoja abierta no se funde: espera a la vez siguiente")
    func esperaALaHoja() throws {
        let (uno, otro, base) = try dosTelefonos(partes: [1_000])
        try uno.devolver(1_000)
        try otro.pasar(500)
        _ = try sincronizar(base: base, uno, otro, Choque(ganaElPrimero: false, revive: true))
        #expect(uno.saldos.count == 2)
        Servicio.hayAlgoPresentado = { true }
        defer { Servicio.hayAlgoPresentado = { false } }
        uno.completar()
        #expect(uno.saldos.count == 2)
        Servicio.hayAlgoPresentado = { false }
        uno.completar()
        #expect(uno.saldos.count == 1 && uno.deuda == -4_000)
    }

    @Test("En una cuenta que no es tarjeta, editar el saldo no anota nada")
    func cuentaNormal() throws {
        let context = try makeTestContext(fileID: "SaldoInicialDosTelefonos/normal")
        let cuenta = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let sub = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context))
        for monto in [100.0, 200.0] {
            let saldo = InitialBalanceService.setInitialBalance(amount: monto, for: cuenta, subcategory: sub,
                                                                allTransactions: cuenta.transactions ?? [], context: context)
            #expect(saldo.metaRef == nil)
        }
    }

    @Test func laLista_idaYVuelta_yLaLeeUnaVersionAnterior() throws {
        var lista = Logica.Descontado(partes: ["AB12CD34": 100_000])
        lista.devueltas = ["FF00FF00", "a1790000060"]
        lista.edicion = 1_790_000_000_123
        lista.version = 1_790_000_000_456
        lista.desempate = 77
        #expect(Logica.Descontado(lista.texto) == lista)
        // La versión anterior lee «clave=número» y solo mira las claves de las partes que ve.
        for par in lista.texto.dropFirst(Logica.Descontado.prefijo.count).split(separator: ",") {
            let campos = par.split(separator: "=")
            #expect(campos.count == 2 && Int64(campos[1]) != nil)
        }
        #expect(!MetaRef.esUso(lista.texto) && !MetaRef.esInteres(lista.texto))
    }

    /// El editor de registros reemplaza el saldo inicial al cambiarle el importe.
    @Test func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let editor = try String(contentsOf: raiz.appendingPathComponent("Yala/App/ViewModels/NewTransactionViewModel.swift"),
                                encoding: .utf8)
        #expect(editor.contains("SaldoInicialEnCuotasService.reemplazarAlEditar(transaction, context: context)"))
        let ficha = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Records/TransactionDetailSheet.swift"),
                               encoding: .utf8)
        #expect(ficha.contains("if transaction.isDeleted || transaction.modelContext == nil {"))
    }
}
