//
//  SaldoInicialTarjetaCuotasOfflineTests.swift
//  YalaTests
//
//  Dos teléfonos sin conexión pasan a cuotas partes del mismo saldo inicial de una tarjeta (card YAL-741). Cada teléfono es
//  un almacén aparte; «sincronizar» hace lo que hacen iCloud y la nube: del saldo inicial queda UN guardado, el de quien
//  gana, y las partes viven todas. Gane quien gane, lo que queda y lo que se debe tienen que ser los mismos.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

private typealias Logica = SaldoInicialEnCuotasLogic
private typealias Servicio = SaldoInicialEnCuotasService

// MARK: - Dos teléfonos

@MainActor
private struct Telefono {
    let context: ModelContext
    let tarjeta: Account

    private static let cuenta = UUID()

    init(_ nombre: String) throws {
        context = try makeTestContext(fileID: "SaldoInicialTarjetaCuotasOffline/\(nombre)")
        tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard.fill",
                          type: AccountType.creditCard.rawValue)
        tarjeta.shortcutID = Self.cuenta
        context.insert(tarjeta)
        try context.save()
    }

    var filas: [TransactionItem] { (tarjeta.transactions ?? []).filter { !$0.isDeleted } }

    func saldo() throws -> TransactionItem { try #require(Servicio.saldoInicial(de: tarjeta)) }

    func queda() throws -> Double { try saldo().amount }

    /// Lo que se debe: el saldo inicial y todas sus partes, al céntimo.
    var deuda: Double { Double(filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.amount) }) / 100 }

    @discardableResult
    func pasar(_ monto: Double) throws -> TransactionItem {
        try #require(Servicio.pasar(de: try saldo(), monto: monto, cuotas: 5, proximaCuota: .now, context: context))
    }

    func cambiar(_ parte: TransactionItem, a monto: Double) -> Bool {
        Servicio.cambiar(parte, monto: monto, cuotas: 5, proximaCuota: .now, context: context)
    }

    @discardableResult
    func completar() -> Bool { Servicio.completarPendientes(context: context, importQuiescent: true) }

    // Las filas, como viajan.

    /// Una parte se reconoce en los dos teléfonos por el instante en que se creó.
    func parte(creada: Date) -> TransactionItem? { Servicio.partes(de: tarjeta).first { $0.createdAt == creada } }

    func escribir(_ fila: Fila) throws {
        let item: TransactionItem
        if let mia = filas.first(where: { $0.createdAt == fila.creada }) {
            item = mia
        } else {
            item = TransactionItem(date: fila.creada, amount: fila.importe, currencyCode: "PEN")
            item.createdAt = fila.creada
            item.account = tarjeta
            context.insert(item)
        }
        item.amount = fila.importe
        item.metaRef = fila.metaRef
        item.balanceAdjustmentType = fila.tipo
        item.installmentCount = fila.cuotas
        item.installmentFirstDueDate = fila.cuotas == nil ? nil : fila.creada
        try context.save()
    }

    func borrar(creada: Date) throws {
        guard let mia = filas.first(where: { $0.createdAt == creada }) else { return }
        context.delete(mia)
        try context.save()
    }
}

private struct Fila {
    let creada: Date
    let importe: Double
    let metaRef: String?
    let tipo: String?
    let cuotas: Int?

    init(creada: Date, importe: Double, metaRef: String? = nil, tipo: String?, cuotas: Int? = nil) {
        self.creada = creada
        self.importe = importe
        self.metaRef = metaRef
        self.tipo = tipo
        self.cuotas = cuotas
    }

    init(_ item: TransactionItem) {
        self.init(creada: item.createdAt, importe: item.amount, metaRef: item.metaRef,
                  tipo: item.balanceAdjustmentType, cuotas: item.installmentCount)
    }
}

/// `gana` escribió el último el saldo inicial. De cada parte queda la versión de quien la tocó (`tocadas`); las demás, la que
/// haya. Lo que borró cualquiera de los dos se borra en ambos.
@MainActor
private func sincronizar(gana: Telefono, pierde: Telefono, tocadas: [Date: Telefono] = [:],
                         borradas: [Date] = []) throws {
    let saldo = Fila(try gana.saldo())
    var partes: [Date: Fila] = [:]
    for telefono in [pierde, gana] {
        for parte in Servicio.partes(de: telefono.tarjeta) { partes[parte.createdAt] = Fila(parte) }
    }
    for (creada, telefono) in tocadas { partes[creada] = telefono.parte(creada: creada).map(Fila.init) }
    for telefono in [gana, pierde] {
        try telefono.escribir(saldo)
        for fila in partes.values where !borradas.contains(fila.creada) { try telefono.escribir(fila) }
        for creada in borradas { try telefono.borrar(creada: creada) }
    }
}

@Suite("Saldo inicial de tarjeta en cuotas · dos teléfonos sin conexión", .serialized)
@MainActor
struct SaldoInicialTarjetaCuotasOfflineTests {

    private let creado = Date(timeIntervalSince1970: 1_790_000_000)

    /// Los dos teléfonos al día, con lo mismo: un saldo inicial y, si las hay, partes de antes (sin anotar).
    private func dosTelefonos(queda: Double = -4_000, deAntes: [Double] = []) throws -> (uno: Telefono, otro: Telefono) {
        let uno = try Telefono("uno")
        let otro = try Telefono("otro")
        for telefono in [uno, otro] {
            try telefono.escribir(Fila(creada: creado, importe: queda, tipo: Logica.tipoSaldoInicial))
            for (i, importe) in deAntes.enumerated() {
                try telefono.escribir(Fila(creada: creado.addingTimeInterval(Double(i + 1) * 60), importe: importe,
                                           tipo: Logica.tipoParte, cuotas: 6))
            }
        }
        return (uno, otro)
    }

    @Test("El caso del ticket: 1.000 y 500 de 4.000 dejan 2.500 al contado y 4.000 de deuda, gane quien gane",
          arguments: [true, false])
    func dosPartes(ganaElPrimero: Bool) throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(1_000)
        try otro.pasar(500)
        #expect(uno.deuda == -4_000 && otro.deuda == -4_000)
        try sincronizar(gana: ganaElPrimero ? uno : otro, pierde: ganaElPrimero ? otro : uno)
        // Lo que se veía antes del arreglo: 4.500 o 5.000.
        #expect(uno.deuda == (ganaElPrimero ? -4_500 : -5_000))
        for telefono in [uno, otro] {
            #expect(telefono.completar())
            #expect(try telefono.queda() == -2_500)
            #expect(telefono.deuda == -4_000)
            #expect(!telefono.completar(), "la segunda vez no hay nada que hacer")
        }
        #expect(try uno.saldo().metaRef == otro.saldo().metaRef, "los dos guardan lo mismo: no se pisan")
    }

    @Test("Uno lo completa y el otro sube después su guardado viejo: vuelve a quedar igual")
    func elGuardadoViejoLlegaDespues() throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(1_000)
        try otro.pasar(500)
        let viejo = Fila(try otro.saldo())
        try sincronizar(gana: uno, pierde: otro)
        uno.completar()
        for telefono in [uno, otro] {
            try telefono.escribir(viejo)
            telefono.completar()
            #expect(try telefono.queda() == -2_500)
            #expect(telefono.deuda == -4_000)
        }
    }

    @Test("El saldo inicial llega antes que la parte del otro: se espera, y no se descuenta dos veces")
    func llegaAMedias() throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(1_000)
        let del500 = try otro.pasar(500)
        otro.context.processPendingChanges()
        // Al primero le llega el saldo del otro (sin sus 1.000) y todavía no la parte de 500.
        try uno.escribir(Fila(try otro.saldo()))
        #expect(uno.completar())
        #expect(try uno.queda() == -2_500, "los 500 ya venían descontados; faltaban sus 1.000")
        try uno.escribir(Fila(del500))
        #expect(!uno.completar())
        #expect(uno.deuda == -4_000)
    }

    @Test("Con una descarga de iCloud en curso no se toca nada")
    func esperaALaDescarga() throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(1_000)
        try otro.pasar(500)
        try sincronizar(gana: uno, pierde: otro)
        #expect(!Servicio.completarPendientes(context: uno.context, importQuiescent: false))
        #expect(try uno.queda() == -3_000)
    }

    @Test("Entre los dos pasan más de lo que se debía: la deuda sigue siendo la misma")
    func pasanMasDeLoQueSeDebia() throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(3_000)
        try otro.pasar(2_000)
        try sincronizar(gana: uno, pierde: otro)
        uno.completar()
        #expect(uno.deuda == -4_000)
        #expect(!Servicio.ofrecePasar(try uno.saldo()), "ya no queda nada que pasar")
        // Bajar una de las dos lo ordena.
        let grande = try #require(Servicio.partes(de: uno.tarjeta).first { $0.amount == -3_000 })
        #expect(uno.cambiar(grande, a: 1_500))
        #expect(try uno.queda() == -500)
        #expect(uno.deuda == -4_000)
    }

    @Test("Uno cambia una parte mientras el otro pasa otra", arguments: [true, false])
    func cambiarYPasar(ganaElQueCambia: Bool) throws {
        let (uno, otro) = try dosTelefonos()
        let parte = try uno.pasar(1_000)
        try sincronizar(gana: uno, pierde: otro)
        #expect(uno.cambiar(parte, a: 800))
        try otro.pasar(500)
        try sincronizar(gana: ganaElQueCambia ? uno : otro, pierde: ganaElQueCambia ? otro : uno,
                        tocadas: [parte.createdAt: uno])
        for telefono in [uno, otro] {
            telefono.completar()
            #expect(try telefono.queda() == -2_700)
            #expect(telefono.deuda == -4_000)
        }
    }

    @Test("Los dos cambian la misma parte: vale la que quedó, y la deuda no se mueve", arguments: [true, false])
    func cambianLaMisma(quedaLaDelPrimero: Bool) throws {
        let (uno, otro) = try dosTelefonos()
        let parte = try uno.pasar(1_000)
        try sincronizar(gana: uno, pierde: otro)
        #expect(uno.cambiar(parte, a: 800))
        #expect(otro.cambiar(try #require(otro.parte(creada: parte.createdAt)), a: 1_300))
        // El saldo es siempre el del primero; la parte, la de uno u otro.
        try sincronizar(gana: uno, pierde: otro, tocadas: [parte.createdAt: quedaLaDelPrimero ? uno : otro])
        for telefono in [uno, otro] {
            telefono.completar()
            #expect(try telefono.queda() == (quedaLaDelPrimero ? -3_200 : -2_700))
            #expect(telefono.deuda == -4_000)
        }
    }

    // MARK: - Un solo teléfono

    @Test("Un solo teléfono: pasar, cambiar y devolver dejan la deuda igual y nada pendiente")
    func unSoloTelefono() throws {
        let uno = try dosTelefonos().uno
        let mil = try uno.pasar(1_000)
        let quinientos = try uno.pasar(500)
        #expect(try uno.queda() == -2_500)
        #expect(uno.cambiar(mil, a: 1_200.55))
        #expect(try uno.queda() == -2_299.45)
        #expect(!uno.completar())
        #expect(Servicio.devolver(quinientos, context: uno.context))
        #expect(try uno.queda() == -2_799.45)
        #expect(Servicio.devolver(mil, context: uno.context))
        #expect(try uno.queda() == -4_000)
        #expect(uno.deuda == -4_000)
        #expect(!uno.completar())
    }

    @Test("Devolver una parte mientras el otro pasa otra, si el último en guardar fue quien devolvió")
    func devolverYPasar() throws {
        let (uno, otro) = try dosTelefonos()
        let parte = try uno.pasar(1_000)
        let creada = parte.createdAt
        try sincronizar(gana: uno, pierde: otro)
        #expect(Servicio.devolver(parte, context: uno.context))
        try otro.pasar(500)
        try sincronizar(gana: uno, pierde: otro, borradas: [creada])
        uno.completar()
        #expect(try uno.queda() == -3_500)
        #expect(uno.deuda == -4_000)
    }

    @Test("Lo que se hace desde Registros sigue como antes: borrar o editar una parte cambia la deuda, y nada la repone")
    func desdeRegistros() throws {
        let uno = try dosTelefonos().uno
        let mil = try uno.pasar(1_000)
        let quinientos = try uno.pasar(500)
        mil.amount = -900
        uno.context.delete(quinientos)
        try uno.context.save()
        #expect(uno.deuda == -3_400)
        #expect(!uno.completar())
        #expect(uno.deuda == -3_400)
        // Y cambiar después sus cuotas parte de lo que hay: 2.500 + 900.
        #expect(uno.cambiar(mil, a: 700))
        #expect(try uno.queda() == -2_700)
        #expect(uno.deuda == -3_400)
        #expect(!uno.completar())
    }

    @Test("Una parte movida a otra tarjeta no se descuenta del saldo inicial de esa tarjeta")
    func movidaAOtraTarjeta() throws {
        let uno = try dosTelefonos().uno
        let mil = try uno.pasar(1_000)
        let otra = Account(name: "Master", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard.fill",
                           type: AccountType.creditCard.rawValue)
        uno.context.insert(otra)
        let saldo = TransactionItem(date: creado, amount: -2_000, currencyCode: "PEN")
        saldo.balanceAdjustmentType = Logica.tipoSaldoInicial
        saldo.account = otra
        uno.context.insert(saldo)
        #expect(Servicio.pasar(de: saldo, monto: 300, cuotas: 3, proximaCuota: .now, context: uno.context) != nil)
        mil.account = otra
        try uno.context.save()
        #expect(!uno.completar())
        #expect(saldo.amount == -1_700)
        #expect(try uno.queda() == -3_000)
        // Cambiarla ya en la otra tarjeta mueve el saldo de esa.
        #expect(uno.cambiar(mil, a: 1_200))
        #expect(saldo.amount == -1_500)
        #expect(!uno.completar())
    }

    @Test("Con dos saldos iniciales, o con la divisa a medio cambiar, no se adivina")
    func noSeAdivina() throws {
        let (uno, otro) = try dosTelefonos()
        try uno.pasar(1_000)
        let del500 = try otro.pasar(500)
        try sincronizar(gana: uno, pierde: otro)
        let repetido = Fila(creada: creado.addingTimeInterval(-60), importe: -4_000, tipo: Logica.tipoSaldoInicial)
        try uno.escribir(repetido)
        #expect(!uno.completar())
        try uno.borrar(creada: repetido.creada)
        let parte = try #require(uno.parte(creada: del500.createdAt))
        parte.currencyCode = "USD"
        try uno.context.save()
        #expect(!uno.completar())
        parte.currencyCode = "PEN"
        try uno.context.save()
        #expect(uno.completar())
        #expect(uno.deuda == -4_000)
    }

    // MARK: - Los saldos guardados antes

    @Test("Un saldo de antes ya cuadra: no se toca hasta que se cambian sus cuotas")
    func deAntes_noSeToca() throws {
        let uno = try dosTelefonos(queda: -2_500, deAntes: [-1_000, -500]).uno
        #expect(!uno.completar())
        #expect(try uno.queda() == -2_500)
        #expect(try uno.saldo().metaRef == nil)
        try uno.pasar(300)
        #expect(try uno.queda() == -2_200)
        #expect(uno.deuda == -4_000)
        let lista = try #require(Logica.Descontado(try uno.saldo().metaRef))
        #expect(lista.partes.values.sorted() == [30_000, 50_000, 100_000], "anota también las de antes")
        #expect(!uno.completar())
    }

    @Test("Un saldo de antes, y los dos teléfonos pasan otra parte", arguments: [true, false])
    func deAntes_dosTelefonos(ganaElPrimero: Bool) throws {
        let (uno, otro) = try dosTelefonos(queda: -2_500, deAntes: [-1_000, -500])
        try uno.pasar(300)
        try otro.pasar(200)
        try sincronizar(gana: ganaElPrimero ? uno : otro, pierde: ganaElPrimero ? otro : uno)
        for telefono in [uno, otro] {
            telefono.completar()
            #expect(try telefono.queda() == -2_000)
            #expect(telefono.deuda == -4_000)
        }
    }

    @Test("Un teléfono cambia una parte de antes y el otro pasa una nueva", arguments: [true, false])
    func deAntes_cambiarYPasar(ganaElQueCambia: Bool) throws {
        let (uno, otro) = try dosTelefonos(queda: -3_000, deAntes: [-1_000])
        let deAntes = try #require(Servicio.partes(de: uno.tarjeta).first)
        #expect(uno.cambiar(deAntes, a: 800))
        try otro.pasar(500)
        try sincronizar(gana: ganaElQueCambia ? uno : otro, pierde: ganaElQueCambia ? otro : uno,
                        tocadas: [deAntes.createdAt: uno])
        for telefono in [uno, otro] {
            telefono.completar()
            #expect(try telefono.queda() == -2_700)
            #expect(telefono.deuda == -4_000)
        }
    }

    @Test("Una parte de antes que tarda en llegar no se descuenta otra vez")
    func deAntes_llegaTarde() throws {
        let uno = try dosTelefonos(queda: -3_000).uno
        try uno.pasar(100)
        try uno.escribir(Fila(creada: creado.addingTimeInterval(60), importe: -1_000, tipo: Logica.tipoParte, cuotas: 6))
        #expect(!uno.completar())
        #expect(try uno.queda() == -2_900)
        #expect(uno.deuda == -4_000)
    }

    @Test("Rehacer el saldo inicial desde la cuenta empieza la lista de nuevo, sin mover la deuda escrita")
    func rehacerElSaldo() throws {
        let uno = try dosTelefonos().uno
        try uno.pasar(1_000)
        let sub = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: uno.context))
        _ = InitialBalanceService.setInitialBalance(amount: -5_000, for: uno.tarjeta, subcategory: sub,
                                                    allTransactions: uno.filas, context: uno.context)
        try uno.context.save()
        #expect(!uno.completar())
        #expect(uno.deuda == -6_000)
        try uno.pasar(500)
        #expect(try uno.queda() == -4_500)
        #expect(uno.deuda == -6_000)
        #expect(!uno.completar())
    }

    // MARK: - Lo que viaja

    @Test func laMarcaYLaLista_idaYVuelta() {
        let marca = Logica.Marca(cuenta: UUID(), clave: Logica.claveNueva(), centavos: 100_055)
        #expect(Logica.Marca(marca.texto) == marca)
        let lista = Logica.Descontado(partes: ["b": 2, "a1790000060": 100_000])
        #expect(lista.texto == "saldoInicial:a1790000060=100000,b=2")
        #expect(Logica.Descontado(lista.texto) == lista)
        #expect(Logica.Descontado(Logica.Descontado().texto) == Logica.Descontado())
        for otra in [nil, "", "interes", "uso:\(UUID().uuidString)", "cuotaInteres:1790000000000:3",
                     "saldoInicial:a", "saldoInicial:a=x", "saldoEnCuotas:a:b:1", marca.texto] {
            #expect(Logica.Descontado(otra) == nil, "\(otra ?? "nil")")
        }
        for otra in [nil, "interes", "saldoEnCuotas:a:b:1", "saldoEnCuotas:\(UUID().uuidString):b", lista.texto] {
            #expect(Logica.Marca(otra) == nil, "\(otra ?? "nil")")
        }
        // Y quien lee `metaRef` para otra cosa no las confunde.
        for texto in [marca.texto, lista.texto] {
            #expect(!MetaRef.esUso(texto) && !MetaRef.esInteres(texto) && !InteresCuotasLogic.esInteres(texto))
        }
    }

    @Test func laClaveDeAntes_noDependeDeLosMilisegundos() {
        #expect(Logica.claveAntigua(creada: Date(timeIntervalSince1970: 1_790_000_060.123456))
                == Logica.claveAntigua(creada: Date(timeIntervalSince1970: 1_790_000_060.123)))
    }

    /// Se completa al llegar cambios de otro dispositivo, al arrancar o volver a la app, y al abrir el formulario.
    @Test func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let arranque = try String(contentsOf: raiz.appendingPathComponent("Yala/App/AppBootstrapper.swift"),
                                  encoding: .utf8)
        let llamada = "SaldoInicialEnCuotasService.completarPendientes(context: context)"
        for funcion in ["private func processDueScheduledPayments(context: ModelContext) {",
                        "func reprogramarAvisosTrasCambioRemoto() {"] {
            let desde = try #require(arranque.range(of: funcion))
            #expect(arranque[desde.upperBound...].prefix(900).contains(llamada), "\(funcion)")
        }
        let vista = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Views/Planning/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasView.swift"), encoding: .utf8)
        #expect(vista.contains("completarPendientes(de: tarjeta, context: modelContext)"))
    }
}
