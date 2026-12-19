//
//  InteresCuotasServiceTests.swift
//  YalaTests
//
//  El interés de cada cuota se apunta solo en la tarjeta (card YAL-400): un gasto el día del corte, con la categoría y el
//  nombre de la compra, sin duplicarse al recalcular, sin cortes futuros, y que se corrige o se quita cuando cambian las
//  cuotas. Sobre un almacén en memoria.
//
//  Fechas fijas: nada lee el reloj.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Cuotas · el interés se apunta solo", .serialized)
struct InteresCuotasServiceTests {

    private var calendar: Calendar { CorteCuadraConElBancoTests.calendar }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        CorteCuadraConElBancoTests.date(y, m, d, h)
    }

    private struct Escena {
        let context: ModelContext
        let tarjeta: Account
        let compra: TransactionItem
    }

    /// Una tarjeta con corte el 20 y pago el 5, y la laptop de 6,000 en 12 cuotas a TEA 45 % del 10 de octubre.
    private func escena(tea: Double = 0.45) throws -> Escena {
        let context = try makeTestContext()
        let tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                              type: AccountType.creditCard.rawValue)
        tarjeta.creditCardStatementDay = 20
        tarjeta.creditCardPaymentDay = 5
        context.insert(tarjeta)
        let categoria = Category(name: "Tecnología", colorHex: "#123456", isIncome: false, isDefaultSeed: false)
        context.insert(categoria)
        let compra = TransactionItem(date: date(2026, 10, 10, 15), amount: -6_000, currencyCode: "PEN")
        compra.note = "Laptop"
        compra.account = tarjeta
        compra.category = categoria
        compra.createdAt = date(2026, 10, 10, 15)
        compra.installmentCount = 12
        compra.installmentAnnualRate = tea > 0 ? tea : nil
        compra.installmentFirstDueDate = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: compra.date, statementDay: 20, paymentDay: 5, calendar: calendar)
        context.insert(compra)
        try context.save()
        return Escena(context: context, tarjeta: tarjeta, compra: compra)
    }

    private func intereses(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { InteresCuotasLogic.esInteres($0.metaRef) }
            .sorted { $0.date < $1.date }
    }

    @Test func apuntaUnGastoPorCorte_conLaCategoriaYElNombreDeLaCompra() throws {
        let e = try escena()
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2027, 1, 6), calendar: calendar,
                                                 avisa: false)
        #expect(r.creados == 3)
        let lista = try intereses(e.context)
        #expect(lista.map(\.date) == [date(2026, 10, 20), date(2026, 11, 20), date(2026, 12, 20)])
        let plan = CuotasCalculo.plan(monto: 6_000, tea: 0.45, cuotas: 12)!
        #expect(lista.map { -$0.amount } == Array(plan.filas.prefix(3).map(\.interes)))
        #expect(lista.allSatisfy { $0.account === e.tarjeta && $0.category === e.compra.category })
        #expect(lista.first?.note?.contains("Laptop") == true)
        #expect(lista.first?.note?.contains("12") == true)
        #expect(lista.map { InteresCuotasLogic.leer($0.metaRef)?.cuota } == [1, 2, 3])
    }

    @Test func recalcular_noDuplica_niApuntaCortesFuturos() throws {
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar, avisa: false)
        let otraVez = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar,
                                                       avisa: false)
        #expect(!otraVez.cambio)
        #expect(try intereses(e.context).count == 1)
        // El corte siguiente suma uno, sin repetir el primero.
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 20), calendar: calendar, avisa: false)
        #expect(try intereses(e.context).map { InteresCuotasLogic.leer($0.metaRef)?.cuota } == [1, 2])
    }

    @Test func otraTEA_corrigeElMonto_ySinInteresesLosQuita() throws {
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        e.compra.installmentAnnualRate = 0.30
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar,
                                                 avisa: false)
        #expect(r.actualizados == 2 && r.creados == 0 && r.borrados == 0)
        let plan = CuotasCalculo.plan(monto: 6_000, tea: 0.30, cuotas: 12)!
        #expect(try intereses(e.context).map { -$0.amount } == Array(plan.filas.prefix(2).map(\.interes)))
        // Quitar las cuotas (o la TEA) quita sus intereses.
        e.compra.installmentCount = nil
        e.compra.installmentAnnualRate = nil
        e.compra.installmentFirstDueDate = nil
        let quitadas = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1),
                                                        calendar: calendar, avisa: false)
        #expect(quitadas.borrados == 2)
        #expect(try intereses(e.context).isEmpty)
    }

    @Test func dosCopiasDeLaMismaCuota_quedaUna() throws {
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar, avisa: false)
        // Otro teléfono apuntó la misma cuota a la vez (llegó por iCloud), creada después.
        let copia = TransactionItem(date: date(2026, 10, 20), amount: try intereses(e.context)[0].amount,
                                    currencyCode: "PEN")
        copia.account = e.tarjeta
        copia.metaRef = InteresCuotasLogic.ref(compraCreada: e.compra.createdAt, cuota: 1)
        copia.createdAt = date(2030, 1, 1)
        e.context.insert(copia)
        try e.context.save()
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar,
                                                 avisa: false)
        #expect(r.borrados == 1)
        let quedan = try intereses(e.context)
        #expect(quedan.count == 1)
        #expect(quedan.first?.createdAt != date(2030, 1, 1))
    }

    @Test func unInteresSinSuCompraEnElTelefono_noSeToca() throws {
        // La compra se borró (o aún no llegó por iCloud): el interés apuntado se queda, es lo que el banco ya cobró.
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar, avisa: false)
        e.context.delete(e.compra)
        try e.context.save()
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2027, 6, 1), calendar: calendar,
                                                 avisa: false)
        #expect(!r.cambio)
        #expect(try intereses(e.context).count == 1)
    }

    @Test func sinIntereses_noApuntaNada() throws {
        let e = try escena(tea: 0)
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2027, 6, 1), calendar: calendar,
                                                 avisa: false)
        #expect(!r.cambio)
        #expect(try intereses(e.context).isEmpty)
    }

    @Test func unaCompraSinSuTarjetaTodavia_noBorraSusIntereses() throws {
        // En un teléfono que aún está bajando de iCloud, la compra llegó pero su tarjeta no: «no sé» no es «ninguno».
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        e.compra.account = nil
        try e.context.save()
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar,
                                                 avisa: false)
        #expect(!r.cambio)
        #expect(try intereses(e.context).count == 2)
    }

    @Test func laCompraCambiaDeTarjeta_susInteresesSeVanConElla() throws {
        let e = try escena()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        let otra = Account(name: "Mastercard", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        otra.creditCardStatementDay = 20
        otra.creditCardPaymentDay = 5
        e.context.insert(otra)
        e.compra.account = otra
        try e.context.save()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        #expect(try intereses(e.context).allSatisfy { $0.account === otra })
    }

    @Test func otroGastoDelMismoInstanteSinCuotas_noFrenaLaReconciliacion() throws {
        // Un gasto viejo con el mismo `createdAt` (una importación, o la migración que rellenó la fecha) no es otra compra
        // en cuotas: la compra sigue apuntando sus intereses en cada corte.
        let e = try escena()
        let vecino = TransactionItem(date: date(2026, 10, 1), amount: -20, currencyCode: "PEN")
        vecino.account = e.tarjeta
        vecino.createdAt = e.compra.createdAt
        e.context.insert(vecino)
        try e.context.save()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 11, 1), calendar: calendar, avisa: false)
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        #expect(try intereses(e.context).count == 2)
    }

    @Test func quitarLasCuotasDeUnaCompraQueCompartaInstante_quitaSusIntereses() throws {
        // Una compra antigua comparte `createdAt` con otro gasto. Al quitarle las cuotas, la compra que se guardó es la
        // dueña de sus intereses: se quitan aunque haya otra candidata del mismo instante.
        let e = try escena()
        let vecino = TransactionItem(date: date(2026, 10, 1), amount: -20, currencyCode: "PEN")
        vecino.account = e.tarjeta
        vecino.createdAt = e.compra.createdAt
        e.context.insert(vecino)
        try e.context.save()
        InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar, avisa: false)
        #expect(try intereses(e.context).count == 2)
        e.compra.installmentCount = nil
        e.compra.installmentAnnualRate = nil
        e.compra.installmentFirstDueDate = nil
        // Sin saber cuál es la compra, no se toca nada.
        #expect(!InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar,
                                                  avisa: false).cambio)
        let r = InteresCuotasService.reconciliar(context: e.context, hoy: date(2026, 12, 1), calendar: calendar,
                                                 avisa: false, recienGuardada: e.compra)
        #expect(r.borrados == 2)
        #expect(try intereses(e.context).isEmpty)
    }

    // MARK: - Cableado

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test func seReconciliaAlGuardarCuotas_yAlArrancarYVolver() throws {
        // Guardar unas cuotas (editor, chip, quitar) pasa por `CompraEnCuotasService.guardar`; el arranque y la vuelta a
        // primer plano, por `processDueScheduledPayments`.
        let servicio = try fuente("Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift")
        #expect(servicio.contains("InteresCuotasService.reconciliar(context: context, avisa: false, recienGuardada: compra)"))
        // Las seis escrituras de cuotas pasan su compra a `guardar` (adelantar y deshacer el adelanto, card YAL-598).
        #expect(servicio.components(separatedBy: "guardar(context, compra: item)").count - 1 == 6)
        let arranque = try fuente("Yala/App/AppBootstrapper.swift")
        guard let inicio = arranque.range(of: "private func processDueScheduledPayments(context: ModelContext) {")
        else {
            Issue.record("no está processDueScheduledPayments")
            return
        }
        let cuerpo = arranque[inicio.upperBound...].prefix(400)
        #expect(cuerpo.contains("InteresCuotasService.reconciliar(context: context)"))
    }
}
