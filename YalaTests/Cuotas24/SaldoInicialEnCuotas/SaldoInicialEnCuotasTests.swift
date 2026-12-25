//
//  SaldoInicialEnCuotasTests.swift
//  YalaTests
//
//  Pasar a cuotas una parte del saldo inicial de una tarjeta (card YAL-399). Tres cosas: (1) el reparto deja lo que
//  debes igual al céntimo, (2) con la parte en cuotas el corte de Yala cuadra con un banco escrito aquí, aparte del de
//  `CorteCuadra` (el caso de `saldoInicialQueTraiaCuotas_yalaLoFacturaEntero` y uno mezclado con compras y pagos), y
//  (3) el servicio escribe lo mismo que dice la lógica: pasar, cambiar, devolver y mover la fecha con el saldo inicial.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Lógica pura

@Suite("Saldo inicial en cuotas · lógica")
struct SaldoInicialEnCuotasLogicTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    @Test func losTiposSonLosDelServicio() {
        #expect(SaldoInicialEnCuotasLogic.tipoSaldoInicial == InitialBalanceService.typeInitialBalance)
        #expect(SaldoInicialEnCuotasLogic.tipoParte == InitialBalanceService.typeAdjustment)
    }

    @Test func esParte_soloUnAjusteConCuotas() {
        #expect(SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: "adjustment", installmentCount: 6))
        #expect(!SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: "adjustment", installmentCount: nil))
        #expect(!SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: nil, installmentCount: 6))
        #expect(!SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: "initial_balance", installmentCount: 6))
        #expect(!SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: "transfer", installmentCount: 6))
    }

    @Test func ofrecePasar_soloElSaldoInicialDeUnaTarjetaQueDebe() {
        #expect(SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: "initial_balance", esTarjeta: true,
                                                     amount: -4_000))
        #expect(!SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: "initial_balance", esTarjeta: true,
                                                      amount: 300), "A favor: no hay deuda que pasar.")
        #expect(!SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: "initial_balance", esTarjeta: true,
                                                      amount: -0.001))
        #expect(!SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: "initial_balance", esTarjeta: false,
                                                      amount: -4_000))
        #expect(!SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: "adjustment", esTarjeta: true,
                                                      amount: -4_000))
        #expect(!SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: nil, esTarjeta: true, amount: -4_000))
    }

    @Test func reparto_loQueDebesNoCambia_alCentimo() {
        // Montos con céntimos que en coma flotante no suman exacto.
        let casos: [(saldo: Double, parte: Double, monto: Double)] = [
            (-4_000, 0, 3_600), (-1_234.57, 0, 0.1), (-1_234.57, 0, 1_234.57), (-999.99, -0.01, 0.3),
            (-10_000.1, -2_500.2, 3_333.33), (-0.3, -0.7, 0.6),
        ]
        for caso in casos {
            let r = SaldoInicialEnCuotasLogic.reparto(saldoInicial: caso.saldo, parteActual: caso.parte, monto: caso.monto)
            #expect(CuotasCalculo.cents(r.saldoInicial + r.parte) == CuotasCalculo.cents(caso.saldo + caso.parte),
                    "\(caso)")
            #expect(CuotasCalculo.cents(r.parte) == -CuotasCalculo.cents(caso.monto), "\(caso)")
        }
        let devuelto = SaldoInicialEnCuotasLogic.alDevolver(saldoInicial: -400, parte: -3_600)
        #expect(devuelto == -4_000)
    }

    @Test func disponible_yProblema() {
        #expect(SaldoInicialEnCuotasLogic.disponible(saldoInicial: -4_000) == 4_000)
        #expect(SaldoInicialEnCuotasLogic.disponible(saldoInicial: -400, parteActual: -3_600) == 4_000)
        #expect(SaldoInicialEnCuotasLogic.disponible(saldoInicial: 250) == 0)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 0, cuotas: 6, disponible: 100) == .sinMonto)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: .nan, cuotas: 6, disponible: 100) == .sinMonto)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 100.01, cuotas: 6, disponible: 100)
                == .pasaDelSaldo(disponible: 100))
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 100, cuotas: 6, disponible: 100) == nil)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 100, cuotas: 0, disponible: 100) == .cuotasFueraDeRango)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 100, cuotas: 61, disponible: 100) == .cuotasFueraDeRango)
        #expect(SaldoInicialEnCuotasLogic.problema(monto: 100, cuotas: 1, disponible: 100) == nil)
    }

    @Test func cuotaYMonto_seCalculanUnoDelOtro() {
        #expect(SaldoInicialEnCuotasLogic.cuota(monto: 3_600, cuotas: 9) == 400)
        #expect(SaldoInicialEnCuotasLogic.cuota(monto: 100, cuotas: 3) == 33.33)
        #expect(SaldoInicialEnCuotasLogic.monto(cuota: 533.25, cuotas: 12) == 6_399)
        #expect(SaldoInicialEnCuotasLogic.monto(cuota: 0, cuotas: 12) == 0)
        #expect(SaldoInicialEnCuotasLogic.monto(cuota: 10, cuotas: 0) == 0)
    }

    @Test func proximaCuota_esElPagoAbierto() {
        // Corte 20, pago 5. El 21 de octubre el corte del 20 ya cerró y su pago (5 nov) aún no llega: esa cuota ya está
        // facturada en el banco, es la próxima.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 20, paymentDay: 5, hoy: date(2026, 10, 21, 12),
                                                       calendar: calendar) == date(2026, 11, 5))
        // El 5 de noviembre, el mismo día del pago: aún es ese.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 20, paymentDay: 5, hoy: date(2026, 11, 5, 18),
                                                       calendar: calendar) == date(2026, 11, 5))
        // El 6: el del corte siguiente.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 20, paymentDay: 5, hoy: date(2026, 11, 6, 9),
                                                       calendar: calendar) == date(2026, 12, 5))
        // Corte 10, pago 25 (mismo mes): el 12 de diciembre, el 25 de diciembre.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 10, paymentDay: 25, hoy: date(2026, 12, 12),
                                                       calendar: calendar) == date(2026, 12, 25))
        // Pago el mismo día del corte: el día del corte nuevo se paga el anterior.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 15, paymentDay: 15, hoy: date(2026, 12, 15, 8),
                                                       calendar: calendar) == date(2026, 12, 15))
        // Solo día de pago.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: nil, paymentDay: 5, hoy: date(2026, 12, 12),
                                                       calendar: calendar) == date(2027, 1, 5))
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: nil, paymentDay: 12, hoy: date(2026, 12, 12, 23),
                                                       calendar: calendar) == date(2026, 12, 12))
        // Solo día de pago, el 1, un día 1 (`bySetting` sobre un día que ya coincide).
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: nil, paymentDay: 1, hoy: date(2026, 12, 1, 7),
                                                       calendar: calendar) == date(2026, 12, 1))
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: nil, paymentDay: 1, hoy: date(2026, 12, 2),
                                                       calendar: calendar) == date(2027, 1, 1))
        // Sin día de pago válido: se elige a mano.
        #expect(SaldoInicialEnCuotasLogic.proximaCuota(statementDay: 20, paymentDay: 31, hoy: date(2026, 12, 12),
                                                       calendar: calendar) == nil)
        #expect(SaldoInicialEnCuotasLogic.proximasCuotas(statementDay: nil, paymentDay: nil, hoy: date(2026, 12, 12),
                                                         calendar: calendar).isEmpty)
    }

    @Test func proximasCuotas_doceMesesSeguidos() {
        let fechas = SaldoInicialEnCuotasLogic.proximasCuotas(statementDay: 20, paymentDay: 5,
                                                              hoy: date(2026, 10, 21), calendar: calendar)
        #expect(fechas.count == 12)
        #expect(fechas.first == date(2026, 11, 5))
        #expect(fechas.last == date(2027, 10, 5))
        #expect(SaldoInicialEnCuotasLogic.ultimaCuota(proxima: date(2026, 11, 5), cuotas: 9, calendar: calendar)
                == date(2027, 7, 5))
    }
}

// MARK: - El corte cuadra con el banco

/// Un banco escrito aquí, sin `CreditCardStatementLogic` ni `CompraEnCuotasLogic`: su ciclo (corte y pago). Lo que
/// cobra en cada corte (`pide`, abajo) es lo comprado al contado antes del corte (deuda vieja incluida) más las cuotas
/// cuyo pago cae hasta el pago de ese corte, menos lo que ya se pagó.
private struct BancoDeSaldoInicial {
    let corte: Int
    let pago: Int
    let calendar: Calendar

    struct Cuotas {
        let cuota: Double
        let n: Int
        let primerPago: Date
    }

    /// El corte vigente a `momento` y su pago.
    func ciclo(_ momento: Date) -> (cierre: Date, pago: Date) {
        let p = calendar.dateComponents([.year, .month, .day], from: momento)
        var y = p.year ?? 0
        var m = p.month ?? 1
        if (p.day ?? 1) < corte {
            m -= 1
            if m == 0 { m = 12; y -= 1 }
        }
        let corteDia = calendar.date(from: DateComponents(year: y, month: m, day: corte)) ?? momento
        let cierre = calendar.date(byAdding: .day, value: 1, to: corteDia) ?? corteDia
        let mesPago = pago > corte ? corteDia : (calendar.date(byAdding: .month, value: 1, to: corteDia) ?? corteDia)
        let pp = calendar.dateComponents([.year, .month], from: mesPago)
        let fechaPago = calendar.date(from: DateComponents(year: pp.year, month: pp.month, day: pago)) ?? mesPago
        return (cierre, fechaPago)
    }
}

@Suite("Saldo inicial en cuotas · el corte cuadra con el banco")
struct SaldoInicialEnCuotasCorteTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private func banco() -> BancoDeSaldoInicial { BancoDeSaldoInicial(corte: 20, pago: 5, calendar: calendar) }

    /// Lo que cobra el banco, en céntimos.
    private func pide(contado: [(fecha: Date, monto: Double)], cuotas: [BancoDeSaldoInicial.Cuotas],
                      pagos: [(fecha: Date, monto: Double)], momento: Date) -> Double {
        let b = banco()
        let (cierre, fechaPago) = b.ciclo(momento)
        var cobrado: Int64 = 0
        for c in contado where c.fecha < cierre { cobrado += CuotasCalculo.cents(c.monto) }
        for c in cuotas {
            for k in 0..<c.n {
                let fecha = calendar.date(byAdding: .month, value: k, to: c.primerPago) ?? c.primerPago
                if fecha <= fechaPago { cobrado += CuotasCalculo.cents(c.cuota) }
            }
        }
        for p in pagos where p.fecha <= momento { cobrado -= CuotasCalculo.cents(p.monto) }
        return Double(max(0, cobrado)) / 100
    }

    private func yala(_ entries: [CreditCardStatementLogic.Entry], momento: Date) -> CreditCardStatementLogic.Statement {
        let cycle = CreditCardStatementLogic.cycle(statementDay: 20, paymentDay: 5, now: momento, calendar: calendar)
        return CreditCardStatementLogic.statement(entries: entries, cycle: cycle ?? CreditCardStatementLogic.Cycle(
            statementDate: momento, statementClosesAt: momento, paymentDate: momento, nextStatementDate: momento),
            now: momento, calendar: calendar)
    }

    /// El saldo inicial y su parte, como los deja el reparto.
    private func entradas(saldoInicial: Double, fecha: Date, parte: (monto: Double, cuotas: Int, proxima: Date)?,
                          creada: Date? = nil) -> [CreditCardStatementLogic.Entry] {
        guard let parte else {
            return [.init(date: fecha, amount: saldoInicial, isBalanceAdjustment: true, openingRecordedAt: creada)]
        }
        let r = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial, monto: parte.monto)
        let terms = CompraEnCuotasLogic.terminos(amount: r.parte, installmentCount: parte.cuotas, annualRate: nil,
                                                 firstDueDate: parte.proxima)
        #expect(terms != nil)
        return [
            .init(date: fecha, amount: r.saldoInicial, isBalanceAdjustment: true, openingRecordedAt: creada),
            .init(date: fecha, amount: r.parte, isBalanceAdjustment: true, installments: terms,
                  openingRecordedAt: creada),
        ]
    }

    @Test func elSaldoInicialQueTraiaCuotas_pasadoEnCuotas_cuadraConElBanco() {
        // El caso de `saldoInicialQueTraiaCuotas_yalaLoFacturaEntero`: 4,000 de deuda al crear la tarjeta el 1 de
        // septiembre, todo en 10 cuotas de 400 con la primera el 5 de octubre. Se pasa entero a cuotas al crearla.
        let inicio = date(2026, 9, 1, 8)
        let cuotas = [BancoDeSaldoInicial.Cuotas(cuota: 400, n: 10, primerPago: date(2026, 10, 5))]
        let pagos = [(fecha: date(2026, 10, 5, 10), monto: 400.0)]
        var entries = entradas(saldoInicial: -4_000, fecha: inicio,
                               parte: (monto: 4_000, cuotas: 10, proxima: date(2026, 10, 5)))
        entries.append(.init(date: pagos[0].fecha, amount: 400, isBalanceAdjustment: false))

        for momento in [date(2026, 9, 21, 12), date(2026, 10, 21, 12), date(2026, 11, 21, 12)] {
            let s = yala(entries.filter { $0.date <= momento }, momento: momento)
            let p = pide(contado: [], cuotas: cuotas, pagos: pagos, momento: momento)
            #expect(abs(s.billed - p) < 0.005, "\(momento): Yala \(s.billed) · banco \(p)")
            // Lo que debes no cambia: el saldo inicial entero menos lo pagado.
            let debe = momento >= pagos[0].fecha ? 3_600.0 : 4_000.0
            #expect(abs(s.debtToday - debe) < 0.005)
            #expect(abs(s.billed + s.unbilled + s.upcomingInstallments - s.debtToday) < 0.005)
        }
        // Sin pasarlo a cuotas, el 21 de octubre Yala pedía 3,600 y el banco 400 (lo que medía la prueba de CorteCuadra).
        var entero = entradas(saldoInicial: -4_000, fecha: inicio, parte: nil)
        entero.append(.init(date: pagos[0].fecha, amount: 400, isBalanceAdjustment: false))
        #expect(abs(yala(entero, momento: date(2026, 10, 21, 12)).billed - 3_600) < 0.005)
    }

    @Test func unaParte_enMedioDeLaHistoria_conComprasYPagos_cuadraCadaCorte() {
        // Saldo inicial 5,000 al crear la tarjeta el 1 de octubre: 1,400 al contado y 3,600 de una laptop en 9 cuotas de
        // 400 que quedan, la próxima el 5 de noviembre (el corte del 20 de octubre ya la cobra). Después: una compra de
        // 250 el 2 de noviembre, un pago de 1,800 el 5 de noviembre y otro de 650 el 5 de diciembre.
        let inicio = date(2026, 10, 1, 9)
        let contado: [(fecha: Date, monto: Double)] = [(inicio, 1_400), (date(2026, 11, 2, 15), 250)]
        let cuotas = [BancoDeSaldoInicial.Cuotas(cuota: 400, n: 9, primerPago: date(2026, 11, 5))]
        let pagos: [(fecha: Date, monto: Double)] = [(date(2026, 11, 5, 9), 1_800), (date(2026, 12, 5, 9), 650)]

        var entries = entradas(saldoInicial: -5_000, fecha: inicio,
                               parte: (monto: 3_600, cuotas: 9, proxima: date(2026, 11, 5)))
        entries.append(.init(date: contado[1].fecha, amount: -250, isBalanceAdjustment: false))
        for pago in pagos { entries.append(.init(date: pago.fecha, amount: pago.monto, isBalanceAdjustment: false)) }

        let momentos = [date(2026, 10, 21, 12), date(2026, 11, 1, 12), date(2026, 11, 6, 12), date(2026, 11, 21, 12),
                        date(2026, 12, 6, 12), date(2026, 12, 21, 12), date(2027, 1, 21, 12)]
        for momento in momentos {
            let visibles = entries.filter { $0.date <= momento }
            let s = yala(visibles, momento: momento)
            let p = pide(contado: contado, cuotas: cuotas, pagos: pagos, momento: momento)
            #expect(abs(s.billed - p) < 0.005, "\(momento): Yala \(s.billed) · banco \(p)")
            // La deuda total es la de siempre: el saldo inicial entero, más compras, menos pagos.
            let deuda = 5_000 + contado.dropFirst().filter { $0.fecha <= momento }.reduce(0.0) { $0 + $1.monto }
                - pagos.filter { $0.fecha <= momento }.reduce(0.0) { $0 + $1.monto }
            #expect(abs(s.debtToday - deuda) < 0.005, "\(momento)")
            #expect(abs(s.billed + s.unbilled + s.upcomingInstallments - s.debtToday) < 0.005)
        }
    }

    @Test func unSaldoInicialPosteriorAlCorte_conElPagoAbierto_yaEstaFacturado_yCuadraConElBanco() {
        // Tarjeta creada el 3 de diciembre, después de su corte del 20 de noviembre: el saldo inicial queda el 1 de
        // diciembre, pero el pago del 5 sigue abierto y el banco ya lo facturó. Sin cuotas se paga entero; con 3,600 en
        // cuotas, los 400 al contado y la cuota del 5 de diciembre. Los demás casos: `TarjetaCreadaAMitadDeCicloTests`.
        let inicio = date(2026, 12, 1)
        let momento = date(2026, 12, 3, 12)
        let sin = yala(entradas(saldoInicial: -4_000, fecha: inicio, parte: nil, creada: momento), momento: momento)
        let con = yala(entradas(saldoInicial: -4_000, fecha: inicio,
                                parte: (monto: 3_600, cuotas: 6, proxima: date(2026, 12, 5)), creada: momento),
                       momento: momento)
        #expect(sin.billed == 4_000 && con.billed == 1_000)
        #expect(sin.debtToday == 4_000 && con.debtToday == 4_000)
        #expect(abs(con.billed + con.unbilled + con.upcomingInstallments - 4_000) < 0.005)
        // De lo que va en cuotas, solo lo que se paga hasta el pago del corte siguiente (5 dic y 5 ene) sale de «por venir».
        #expect(con.upcomingInstallments == 2_400)
    }

    @Test func elUsoDeLinea_noCambiaAlPasarACuotas() {
        // Lo apartado en cuotas sigue ocupando la línea: antes y después del reparto, lo usado es la deuda entera.
        let inicio = date(2026, 10, 1, 9)
        let momento = date(2026, 10, 21, 12)
        let entero = yala(entradas(saldoInicial: -5_000, fecha: inicio, parte: nil), momento: momento)
        let repartido = yala(entradas(saldoInicial: -5_000, fecha: inicio,
                                      parte: (monto: 3_600, cuotas: 9, proxima: date(2026, 11, 5))), momento: momento)
        func usado(_ s: CreditCardStatementLogic.Statement) -> Double? {
            HojaCuentaTarjetaLogica.usoDeLinea(
                lineas: [.init(facturado: s.billed, porFacturar: s.unbilled, enCuotas: s.upcomingInstallments,
                               divisa: "PEN")],
                limite: 20_000, divisaLimite: "PEN") { _, _ in nil }?.uso.usado
        }
        #expect(usado(entero) == 5_000)
        #expect(usado(repartido) == 5_000)
        // 1,400 al contado + la cuota del 5 nov; la del 5 dic va en el corte siguiente; las 7 restantes, aparte.
        #expect(repartido.billed == 1_800)
        #expect(repartido.upcomingInstallments == 2_800)
    }
}

// MARK: - El servicio

@Suite("Saldo inicial en cuotas · servicio", .serialized)
@MainActor
struct SaldoInicialEnCuotasServiceTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private struct Escenario {
        let context: ModelContext
        let tarjeta: Account
        let saldoInicial: TransactionItem
    }

    private func escenario(deuda: Double = 4_000) throws -> Escenario {
        let context = try makeTestContext()
        let tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#3D36B3", iconName: "creditcard.fill",
                              type: AccountType.creditCard.rawValue)
        tarjeta.creditCardStatementDay = 20
        tarjeta.creditCardPaymentDay = 5
        context.insert(tarjeta)
        let compra = TransactionItem(date: date(2026, 10, 3, 12), amount: -250, currencyCode: "PEN", note: "Cena")
        compra.account = tarjeta
        context.insert(compra)
        let sub = try #require(InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context))
        let saldo = InitialBalanceService.setInitialBalance(amount: -deuda, for: tarjeta, subcategory: sub,
                                                            allTransactions: [compra], context: context)
        try context.save()
        return Escenario(context: context, tarjeta: tarjeta, saldoInicial: saldo)
    }

    private func total(_ e: Escenario) -> Int64 {
        let filas = (e.tarjeta.transactions ?? []).filter { !$0.isDeleted && $0.balanceAdjustmentType != nil }
        return filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.amount) }
    }

    @Test func pasar_creaLaParte_yElSaldoInicialBaja() throws {
        let e = try escenario()
        let antes = total(e)
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 3_600, cuotas: 9, proximaCuota: date(2026, 11, 5, 15), context: e.context,
            calendar: calendar))
        #expect(e.saldoInicial.amount == -400)
        #expect(parte.amount == -3_600)
        #expect(parte.balanceAdjustmentType == InitialBalanceService.typeAdjustment)
        #expect(parte.installmentCount == 9)
        #expect(parte.installmentAnnualRate == nil)
        #expect(parte.installmentFirstDueDate == date(2026, 11, 5))
        #expect(parte.date == e.saldoInicial.date)
        #expect(parte.account === e.tarjeta)
        #expect(parte.currencyCode == "PEN")
        #expect(parte.note == SaldoInicialCuotasText.nota)
        #expect(SaldoInicialEnCuotasService.esParte(parte))
        #expect(total(e) == antes)
        // La tarjeta la ve como compra en cuotas, y ningún total de gastos la cuenta (es un ajuste de saldo).
        #expect(CreditCardReminderScheduler.installmentTerms(of: parte)?.cuotas == 9)
        #expect(CompraEnCuotasService.compra(of: parte) != nil)
        #expect(parte.balanceAdjustmentType != nil)
    }

    @Test func pasarVariasPartes_yNoMasDeLoQueDebe() throws {
        let e = try escenario()
        let antes = total(e)
        #expect(SaldoInicialEnCuotasService.pasar(de: e.saldoInicial, monto: 1_000, cuotas: 4,
                                                  proximaCuota: date(2026, 11, 5), context: e.context) != nil)
        #expect(SaldoInicialEnCuotasService.pasar(de: e.saldoInicial, monto: 2_500.5, cuotas: 10,
                                                  proximaCuota: date(2026, 12, 5), context: e.context) != nil)
        #expect(SaldoInicialEnCuotasService.partes(de: e.tarjeta).count == 2)
        #expect(e.saldoInicial.amount == -499.5)
        #expect(total(e) == antes)
        // Más de lo que queda: no se guarda nada.
        #expect(SaldoInicialEnCuotasService.pasar(de: e.saldoInicial, monto: 499.51, cuotas: 2,
                                                  proximaCuota: date(2026, 11, 5), context: e.context) == nil)
        #expect(SaldoInicialEnCuotasService.partes(de: e.tarjeta).count == 2)
        #expect(e.saldoInicial.amount == -499.5)
        // Justo lo que queda: el saldo inicial se queda en 0.
        #expect(SaldoInicialEnCuotasService.pasar(de: e.saldoInicial, monto: 499.5, cuotas: 2,
                                                  proximaCuota: date(2026, 11, 5), context: e.context) != nil)
        #expect(e.saldoInicial.amount == 0)
        #expect(total(e) == antes)
    }

    @Test func cambiar_laDiferenciaVuelveOSaleDelSaldoInicial() throws {
        let e = try escenario()
        let antes = total(e)
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 3_600, cuotas: 9, proximaCuota: date(2026, 11, 5), context: e.context))
        #expect(SaldoInicialEnCuotasService.cambiar(parte, monto: 3_000, cuotas: 6, proximaCuota: date(2026, 12, 5),
                                                    context: e.context, calendar: calendar))
        #expect(parte.amount == -3_000)
        #expect(e.saldoInicial.amount == -1_000)
        #expect(parte.installmentCount == 6)
        #expect(parte.installmentFirstDueDate == date(2026, 12, 5))
        #expect(total(e) == antes)
        // Subir hasta lo que había más lo que queda: 4,000 entero.
        #expect(SaldoInicialEnCuotasService.cambiar(parte, monto: 4_000, cuotas: 6, proximaCuota: date(2026, 12, 5),
                                                    context: e.context))
        #expect(e.saldoInicial.amount == 0)
        // Más: no.
        #expect(!SaldoInicialEnCuotasService.cambiar(parte, monto: 4_000.01, cuotas: 6,
                                                     proximaCuota: date(2026, 12, 5), context: e.context))
        #expect(parte.amount == -4_000)
        #expect(total(e) == antes)
    }

    @Test func devolver_borraLaParte_yElSaldoInicialVuelve() throws {
        let e = try escenario()
        let antes = total(e)
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 3_600, cuotas: 9, proximaCuota: date(2026, 11, 5), context: e.context))
        let creado = e.saldoInicial.createdAt, fecha = e.saldoInicial.date
        #expect(SaldoInicialEnCuotasService.devolver(parte, context: e.context))
        // Otra fila en lugar de la de antes (YAL-748), con la misma fecha y apuntada el mismo día.
        let saldo = try #require(SaldoInicialEnCuotasService.saldoInicial(de: e.tarjeta))
        #expect(saldo.amount == -4_000 && saldo.createdAt == creado && saldo.date == fecha)
        #expect(saldo.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial)
        #expect(SaldoInicialEnCuotasService.partes(de: e.tarjeta).isEmpty)
        #expect(total(e) == antes)
    }

    @Test func devolver_sinSaldoInicial_laParteLoReemplaza() throws {
        let e = try escenario()
        let antes = total(e)
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 4_000, cuotas: 9, proximaCuota: date(2026, 11, 5), context: e.context))
        e.context.delete(e.saldoInicial)
        try e.context.save()
        #expect(SaldoInicialEnCuotasService.devolver(parte, context: e.context))
        #expect(parte.balanceAdjustmentType == InitialBalanceService.typeInitialBalance)
        #expect(parte.installmentCount == nil && parte.installmentFirstDueDate == nil)
        #expect(parte.amount == -4_000)
        #expect(total(e) == antes)
    }

    @Test func cambiar_sinSaldoInicial_loQueSaleVuelveAUnoNuevo() throws {
        let e = try escenario()
        let antes = total(e)
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 3_600, cuotas: 9, proximaCuota: date(2026, 11, 5), context: e.context))
        // Se borra el saldo inicial (−400) en Registros: lo que debes baja esos 400, a propósito.
        e.context.delete(e.saldoInicial)
        try e.context.save()
        let sinSaldo = total(e)
        #expect(sinSaldo == antes + 40_000)
        // Bajar la parte a 1,000 devuelve 2,600 a un saldo inicial nuevo: lo que debes no cambia.
        #expect(SaldoInicialEnCuotasService.cambiar(parte, monto: 1_000, cuotas: 9, proximaCuota: date(2026, 11, 5),
                                                    context: e.context))
        let nuevo = try #require(SaldoInicialEnCuotasService.saldoInicial(de: e.tarjeta))
        #expect(nuevo.amount == -2_600)
        #expect(parte.amount == -1_000)
        #expect(total(e) == sinSaldo)
    }

    @Test func lasPartesSeMuevenConLaFechaDelSaldoInicial() throws {
        let e = try escenario()
        let parte = try #require(SaldoInicialEnCuotasService.pasar(
            de: e.saldoInicial, monto: 1_000, cuotas: 4, proximaCuota: date(2026, 11, 5), context: e.context))
        let fechaVieja = e.saldoInicial.date
        // Se importa un movimiento más viejo: el saldo inicial retrocede, y la parte con él.
        let vieja = TransactionItem(date: date(2026, 6, 14, 12), amount: -80, currencyCode: "PEN", note: "Taxi")
        vieja.account = e.tarjeta
        e.context.insert(vieja)
        let todas = e.tarjeta.transactions ?? []
        InitialBalanceService.updateInitialBalanceDateIfNeeded(for: e.tarjeta, allTransactions: todas,
                                                              context: e.context)
        #expect(e.saldoInicial.date < fechaVieja)
        #expect(parte.date == e.saldoInicial.date)
        // Rehacer el saldo inicial (editar la cuenta) también la arrastra, y no la borra.
        let sub = try #require(InitialBalanceService.findBalanceAdjustmentSubcategory(context: e.context))
        let nuevo = InitialBalanceService.setInitialBalance(amount: -500, for: e.tarjeta, subcategory: sub,
                                                            allTransactions: e.tarjeta.transactions ?? [],
                                                            context: e.context)
        try e.context.save()
        #expect(parte.date == nuevo.date)
        #expect(!parte.isDeleted)
        #expect(SaldoInicialEnCuotasService.partes(de: e.tarjeta).count == 1)
    }

    @Test func soloSeOfreceEnElSaldoInicialDeUnaTarjeta() throws {
        let e = try escenario()
        #expect(SaldoInicialEnCuotasService.ofrecePasar(e.saldoInicial))
        let cuenta = Account(name: "Ahorros", currencyCode: "PEN", colorHex: "#4CB963", iconName: "banknote.fill",
                             type: AccountType.savings.rawValue)
        e.context.insert(cuenta)
        let otro = TransactionItem(date: date(2026, 10, 1), amount: -300, currencyCode: "PEN")
        otro.account = cuenta
        otro.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
        e.context.insert(otro)
        #expect(!SaldoInicialEnCuotasService.ofrecePasar(otro))
    }
}

// MARK: - Textos y cableado

@Suite("Saldo inicial en cuotas · textos y cableado")
struct SaldoInicialEnCuotasTextosTests {

    private var raiz: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    /// Todas las claves en los 16 idiomas, sin marcas pendientes y con los mismos huecos que es-419.
    @Test func textos_enLosDieciseisIdiomas() throws {
        let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"]
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = raiz.appendingPathComponent("Yala/Resources/\(idioma).lproj/SaldoInicialCuotas.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String], "No se lee \(idioma)")
        }
        func huecos(_ s: String) throws -> [String] {
            let re = try NSRegularExpression(pattern: "%(\\d\\$)?[@d]")
            return re.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap {
                Range($0.range, in: s).map { String(s[$0]) }
            }.sorted()
        }
        let base = try tabla("es-419")
        #expect(Set(base.keys) == Set(SaldoInicialCuotasText.claves))
        for idioma in idiomas {
            let t = try tabla(idioma)
            #expect(Set(t.keys) == Set(base.keys), "\(idioma) no tiene las mismas claves")
            for clave in SaldoInicialCuotasText.claves {
                let valor = try #require(t[clave], "Falta «\(clave)» en \(idioma)")
                #expect(!valor.contains("NEEDS_TRANSLATION"), "\(idioma) · \(clave)")
                #expect(try huecos(valor) == huecos(base[clave] ?? ""), "\(idioma) · \(clave): «\(valor)»")
            }
        }
    }

    /// El detalle del registro ofrece la fila en el saldo inicial y en la parte, y el detalle de Cuotas edita y devuelve
    /// la parte con lo suyo (no con el editor de compras).
    @Test func cableado_detalles() throws {
        let detalle = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Views/Records/TransactionDetailSheet.swift"), encoding: .utf8)
        #expect(detalle.contains("SaldoInicialEnCuotasService.ofrecePasar(transaction)"))
        #expect(detalle.contains("SaldoInicialEnCuotasService.esParte(transaction)"))
        #expect(detalle.contains("if offersInstallments || offersSaldoInicialEnCuotas {"))
        #expect(detalle.contains("permiteDevolver: false"))
        let cuotas = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/App/Views/Planning/Cuotas24/CompraEnCuotasDetailView.swift"), encoding: .utf8)
        #expect(cuotas.contains("SaldoInicialEnCuotasView(modo: .editar(item))"))
        #expect(cuotas.contains("SaldoInicialEnCuotasService.devolver(item, context: modelContext)"))
        let servicio = try String(contentsOf: raiz.appendingPathComponent(
            "Yala/Services/InitialBalanceService.swift"), encoding: .utf8)
        #expect(servicio.components(separatedBy: "SaldoInicialEnCuotasService.alinearFechas(").count == 3)
    }
}
