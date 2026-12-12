//
//  InteresCuotasLogicTests.swift
//  YalaTests
//
//  Compras en cuotas con intereses (card YAL-400, punto 5 del ticket `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`).
//  Cada corte, el interés de la cuota se apunta como un gasto de la tarjeta el día del corte. Con eso «Pagas en el corte»
//  cuadra con el banco al céntimo, también día a día con pagos, y pagar la cuota no deja la deuda por debajo.
//
//  El banco es el de `CorteCuadraConElBancoTests` (escrito aparte, sin `CreditCardStatementLogic`).
//
//  Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas · compras en cuotas con intereses")
struct InteresCuotasLogicTests {

    typealias Banco = CorteCuadraConElBancoTests.Banco
    typealias Compra = CorteCuadraConElBancoTests.Compra
    typealias Pago = CorteCuadraConElBancoTests.Pago

    private var calendar: Calendar { CorteCuadraConElBancoTests.calendar }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        CorteCuadraConElBancoTests.date(y, m, d, h, min)
    }

    private func enCuotas(_ fecha: Date, _ monto: Double, _ cuotas: Int, tea: Double = 0, corte: Int = 20,
                          pago: Int = 5) -> Compra {
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(fechaCompra: fecha, statementDay: corte,
                                                               paymentDay: pago, calendar: calendar)
        return Compra(fecha: fecha, monto: monto, cuotas: cuotas, tea: tea, primerPagoBanco: primero)
    }

    private func normal(_ fecha: Date, _ monto: Double) -> Compra {
        Compra(fecha: fecha, monto: monto, cuotas: nil)
    }

    private func terminos(_ c: Compra) -> CompraEnCuotasLogic.Terminos? {
        guard let n = c.cuotas, let primero = c.primerPagoBanco else { return nil }
        return CompraEnCuotasLogic.terminos(amount: -c.monto, installmentCount: n, annualRate: c.tea,
                                            firstDueDate: primero)
    }

    /// Lo que Yala tiene en la tarjeta a `momento`: las compras, los intereses que ya tocó apuntar y los pagos.
    private func entradas(_ compras: [Compra], _ pagos: [Pago], momento: Date, corte: Int?, pago: Int?)
        -> [CreditCardStatementLogic.Entry] {
        var result: [CreditCardStatementLogic.Entry] = []
        for c in compras where c.fecha <= momento {
            let t = terminos(c)
            result.append(CreditCardStatementLogic.Entry(date: c.fecha, amount: -c.monto, isBalanceAdjustment: false,
                                                         installments: t))
            if let t {
                for apunte in InteresCuotasLogic.apuntes(t, statementDay: corte, paymentDay: pago, hoy: momento,
                                                         calendar: calendar) {
                    result.append(CreditCardStatementLogic.Entry(date: apunte.fecha, amount: -apunte.monto,
                                                                 isBalanceAdjustment: false))
                }
            }
        }
        for p in pagos where p.fecha <= momento {
            result.append(CreditCardStatementLogic.Entry(date: p.fecha, amount: p.monto, isBalanceAdjustment: false))
        }
        return result
    }

    private func yala(_ compras: [Compra], _ pagos: [Pago], corte: Int = 20, pago: Int = 5,
                      momento: Date) -> CreditCardStatementLogic.Statement {
        let ciclo = CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: momento,
                                                   calendar: calendar)!
        return CreditCardStatementLogic.statement(
            entries: entradas(compras, pagos, momento: momento, corte: corte, pago: pago), cycle: ciclo, now: momento,
            calendar: calendar)
    }

    /// Cada día (a las 23:59) Yala y el banco dicen lo mismo de «Pagas en el corte».
    private func diasQueNoCuadran(_ compras: [Compra], _ pagos: [Pago], corte: Int = 20, pago: Int = 5,
                                  desde: Date, hasta: Date) -> [String] {
        let banco = Banco(corte: corte, pago: pago, calendar: calendar)
        var fallos: [String] = []
        var dia = desde
        while dia <= hasta {
            let momento = calendar.date(byAdding: .minute, value: 23 * 60 + 59, to: dia)!
            let s = yala(compras, pagos, corte: corte, pago: pago, momento: momento)
            let esperado = banco.porPagarDelCorte(compras: compras, pagos: pagos, momento: momento)
            if abs(s.billed - esperado) > 0.005 {
                fallos.append("\(dia.formatted(.iso8601.year().month().day())): Yala \(s.billed) · banco \(esperado)")
            }
            dia = calendar.date(byAdding: .day, value: 1, to: dia)!
        }
        return fallos
    }

    // MARK: - El caso del ticket, ahora al céntimo

    @Test func cuotasConIntereses_conElInteresApuntado_cuadraConElBancoAlCentimo() {
        // El caso `cuotasConIntereses_elBancoCobraElInteresQueYalaNoTiene` de CorteCuadra: 6,000 en 12 cuotas a TEA 45 %.
        // Con el interés de la primera cuota apuntado el día del corte, Yala pide lo mismo que el banco.
        let compras = [enCuotas(date(2026, 10, 10, 15), 6_000, 12, tea: 0.45)]
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let momento = date(2026, 10, 21, 12)
        let s = yala(compras, [], momento: momento)
        let pide = banco.porPagarDelCorte(compras: compras, pagos: [], momento: momento)
        #expect(abs(pide - s.billed) < 0.005)
        let plan = CuotasCalculo.plan(monto: 6_000, tea: 0.45, cuotas: 12)!
        #expect(abs(s.billed - plan.filas[0].cuota) < 0.005)
    }

    @Test func conIntereses_yPagandoLoQuePideElBanco_cuadraTodosLosDias_yLaDeudaTerminaEnCero() {
        // Dos compras con intereses en meses distintos, una sin intereses y compras normales. El cliente paga cada mes lo
        // que pide el banco. Cuadra cada día de 16 meses, y al pagar la última cuota no queda deuda: pagar capital +
        // interés no deja la deuda de Yala por debajo de cero.
        let compras = [
            enCuotas(date(2026, 9, 3, 11), 6_000, 12, tea: 0.45),
            normal(date(2026, 9, 8, 20), 180.40),
            enCuotas(date(2026, 10, 20, 23, 30), 2_499.90, 6, tea: 0.649),
            enCuotas(date(2026, 11, 2, 9), 1_200, 3),
            normal(date(2026, 12, 15, 13), 75),
        ]
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 9, 1), hasta: date(2027, 12, 31))
        #expect(diasQueNoCuadran(compras, pagos, desde: date(2026, 9, 1), hasta: date(2027, 12, 31)).isEmpty)

        let alFinal = yala(compras, pagos, momento: date(2027, 12, 31, 23))
        #expect(alFinal.debtToday < 0.005)
        #expect(alFinal.billed < 0.005)
    }

    @Test func conPagoElMismoMesDelCorte_tambienCuadra() {
        // Corte el 10, pago el 25 del mismo mes.
        let compras = [
            enCuotas(date(2026, 9, 12, 10), 3_600, 12, tea: 0.36, corte: 10, pago: 25),
            normal(date(2026, 10, 1, 9), 90),
        ]
        let banco = Banco(corte: 10, pago: 25, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 9, 1), hasta: date(2027, 10, 31))
        #expect(diasQueNoCuadran(compras, pagos, corte: 10, pago: 25, desde: date(2026, 9, 1),
                                 hasta: date(2027, 10, 31)).isEmpty)
    }

    @Test func sinElInteres_noCuadra_controlDelCaso() {
        // Control: con las mismas compras, si los intereses no se apuntaran, el corte no cuadraría. Así el caso de arriba
        // prueba el apunte y no otra cosa.
        let compra = enCuotas(date(2026, 10, 10, 15), 6_000, 12, tea: 0.45)
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let momento = date(2026, 10, 21, 12)
        let ciclo = CreditCardStatementLogic.cycle(statementDay: 20, paymentDay: 5, now: momento, calendar: calendar)!
        let soloCompra = [CreditCardStatementLogic.Entry(date: compra.fecha, amount: -compra.monto,
                                                         isBalanceAdjustment: false, installments: terminos(compra))]
        let s = CreditCardStatementLogic.statement(entries: soloCompra, cycle: ciclo, now: momento, calendar: calendar)
        #expect(abs(banco.porPagarDelCorte(compras: [compra], pagos: [], momento: momento) - s.billed) > 1)
    }

    // MARK: - Cuándo y cuánto

    @Test func elInteres_vaElDiaDelCorteQueCobraLaCuota() {
        // Corte el 20, pago el 5: la cuota del 5 de noviembre la cobra el corte del 20 de octubre.
        #expect(InteresCuotasLogic.fechaDelInteres(pagoDeLaCuota: date(2026, 11, 5), statementDay: 20, paymentDay: 5,
                                                   calendar: calendar) == date(2026, 10, 20))
        // Corte el 10, pago el 25: la del 25 de noviembre, el corte del 10 de noviembre.
        #expect(InteresCuotasLogic.fechaDelInteres(pagoDeLaCuota: date(2026, 11, 25), statementDay: 10, paymentDay: 25,
                                                   calendar: calendar) == date(2026, 11, 10))
        // Sin día de corte: el día de pago de la cuota.
        #expect(InteresCuotasLogic.fechaDelInteres(pagoDeLaCuota: date(2026, 11, 5), statementDay: nil, paymentDay: 5,
                                                   calendar: calendar) == date(2026, 11, 5))
    }

    @Test func soloSeApuntaLoDeCortesQueYaLlegaron() {
        let compra = enCuotas(date(2026, 10, 10, 15), 6_000, 12, tea: 0.45)
        let t = terminos(compra)!
        // El 19 de octubre aún no hay corte; el 20 (a las 00:00), el primero.
        #expect(InteresCuotasLogic.apuntes(t, statementDay: 20, paymentDay: 5, hoy: date(2026, 10, 19, 23, 59),
                                           calendar: calendar).isEmpty)
        let dia20 = InteresCuotasLogic.apuntes(t, statementDay: 20, paymentDay: 5, hoy: date(2026, 10, 20),
                                               calendar: calendar)
        #expect(dia20.map(\.cuota) == [1])
        #expect(dia20.first?.fecha == date(2026, 10, 20))
        let plan = CuotasCalculo.plan(monto: 6_000, tea: 0.45, cuotas: 12)!
        #expect(dia20.first?.monto == plan.filas[0].interes)
        // Tres cortes después, tres intereses; nunca los de cortes futuros.
        #expect(InteresCuotasLogic.apuntes(t, statementDay: 20, paymentDay: 5, hoy: date(2027, 1, 5),
                                           calendar: calendar).map(\.cuota) == [1, 2, 3])
        // Sin intereses, ninguno.
        let sinTEA = CompraEnCuotasLogic.Terminos(monto: 6_000, cuotas: 12, tea: 0, primerPago: t.primerPago)
        #expect(InteresCuotasLogic.apuntes(sinTEA, statementDay: 20, paymentDay: 5, hoy: date(2027, 12, 31),
                                           calendar: calendar).isEmpty)
    }

    // MARK: - La marca

    @Test func laMarca_vaYVuelve_yReconoceSuCompraConUnMilisegundo() {
        let creada = Date(timeIntervalSince1970: 1_790_000_000.123_456)
        let ref = InteresCuotasLogic.ref(compraCreada: creada, cuota: 3)
        #expect(ref == "cuotaInteres:1790000000123:3")
        let leida = InteresCuotasLogic.leer(ref)
        #expect(leida == InteresCuotasLogic.Ref(compraMs: 1_790_000_000_123, cuota: 3))
        // CloudKit guarda milisegundos: el otro teléfono puede tener el instante redondeado hacia arriba.
        #expect(InteresCuotasLogic.esDeLaCompra(leida!, creada: Date(timeIntervalSince1970: 1_790_000_000.124)))
        #expect(!InteresCuotasLogic.esDeLaCompra(leida!, creada: Date(timeIntervalSince1970: 1_790_000_000.126)))
        // Lo de metas no es un interés de cuotas.
        #expect(InteresCuotasLogic.leer(MetaRef.interes) == nil)
        #expect(InteresCuotasLogic.leer(MetaRef.uso(UUID())) == nil)
        #expect(!MetaRef.esInteres(ref) && !MetaRef.esUso(ref))
    }

    // MARK: - Reconciliar

    private func existente(_ indice: Int, cuota: Int, _ fecha: Date, _ monto: Double,
                           creado: Date) -> InteresCuotasLogic.Existente {
        InteresCuotasLogic.Existente(indice: indice, cuota: cuota, fecha: fecha, monto: monto, creado: creado)
    }

    @Test func reconciliar_creaLoQueFalta_yNoTocaLoQueYaEsta() {
        let hoy = date(2026, 12, 1)
        let a1 = InteresCuotasLogic.Apunte(cuota: 1, fecha: date(2026, 10, 20), monto: 186.36)
        let a2 = InteresCuotasLogic.Apunte(cuota: 2, fecha: date(2026, 11, 20), monto: 172.10)
        let acciones = InteresCuotasLogic.reconciliar(
            plan: [a1, a2], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20, 9), 186.36, creado: date(2026, 10, 20))],
            calendar: calendar)
        #expect(acciones == [.crear(a2)])
    }

    @Test func reconciliar_corrigeMontoYFecha_yBorraLoQueYaNoToca() {
        let hoy = date(2026, 12, 1)
        // Otra TEA (otro monto), otra gracia (otro corte) y una cuota que ya no toca (se acortaron las cuotas).
        let a1 = InteresCuotasLogic.Apunte(cuota: 1, fecha: date(2026, 11, 20), monto: 150)
        let acciones = InteresCuotasLogic.reconciliar(
            plan: [a1], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 20)),
                         existente(1, cuota: 2, date(2026, 11, 20), 172.10, creado: date(2026, 11, 20))],
            calendar: calendar)
        #expect(acciones == [.actualizar(indice: 0, a1), .borrar(indice: 1)])
        // Sin intereses (TEA 0, cuotas quitadas), se borran todos.
        #expect(InteresCuotasLogic.reconciliar(
            plan: [], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 20))],
            calendar: calendar) == [.borrar(indice: 0)])
    }

    @Test func reconciliar_dosCopias_quedaLaCreadaAntes_yConElMismoInstanteNoBorraNinguna() {
        let hoy = date(2026, 12, 1)
        let a1 = InteresCuotasLogic.Apunte(cuota: 1, fecha: date(2026, 10, 20), monto: 186.36)
        // Dos teléfonos la apuntaron: queda la creada antes, la misma en los dos.
        let dos = InteresCuotasLogic.reconciliar(
            plan: [a1], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 21)),
                         existente(1, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 20, 8))],
            calendar: calendar)
        #expect(dos == [.borrar(indice: 0)])
        // Mismo instante: cada teléfono borraría «la otra» y no quedaría ninguna. No se borra.
        let empate = InteresCuotasLogic.reconciliar(
            plan: [a1], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 21)),
                         existente(1, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 21))],
            calendar: calendar)
        #expect(empate.isEmpty)
    }

    @Test func reconciliar_unInteresDeUnCorteQueAquiAunNoLlega_noSeBorra_yLoQueNoEstaEnElPlanSi() {
        // Otro teléfono, ya en el día del corte (otra zona horaria), apuntó la cuota 2. Aquí aún es el día anterior: no se
        // crea, pero tampoco se borra. La cuota 13 de un plan de 12 sí se borra.
        let hoy = date(2026, 11, 19)
        let a1 = InteresCuotasLogic.Apunte(cuota: 1, fecha: date(2026, 10, 20), monto: 186.36)
        let a2 = InteresCuotasLogic.Apunte(cuota: 2, fecha: date(2026, 11, 20), monto: 172.10)
        let acciones = InteresCuotasLogic.reconciliar(
            plan: [a1, a2], hoy: hoy,
            existentes: [existente(0, cuota: 1, date(2026, 10, 20), 186.36, creado: date(2026, 10, 20)),
                         existente(1, cuota: 2, date(2026, 11, 20), 172.10, creado: date(2026, 11, 20)),
                         existente(2, cuota: 13, date(2027, 10, 20), 5, creado: date(2026, 11, 20))],
            calendar: calendar)
        #expect(acciones == [.borrar(indice: 2)])
    }

    @Test func conCorteYPagoElMismoDia_elInteresVaEnElCorteQueCobraLaCuota() {
        // Corte y pago el 15: el pago del 15 de noviembre es el del corte del 15 de octubre.
        #expect(InteresCuotasLogic.fechaDelInteres(pagoDeLaCuota: date(2026, 11, 15), statementDay: 15, paymentDay: 15,
                                                   calendar: calendar) == date(2026, 10, 15))
        let compras = [enCuotas(date(2026, 9, 20, 12), 3_000, 6, tea: 0.40, corte: 15, pago: 15)]
        let banco = Banco(corte: 15, pago: 15, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 9, 1), hasta: date(2027, 5, 31))
        #expect(diasQueNoCuadran(compras, pagos, corte: 15, pago: 15, desde: date(2026, 9, 1),
                                 hasta: date(2027, 5, 31)).isEmpty)
    }

    // MARK: - La TEA desde la cuota del banco

    @Test func laCuotaDelBanco_daLaTEAQueReproduceEsaCuota() {
        // 10,000 a TEA 18.5 % en 24 cuotas son S/ 494.88 (criterio 1 de Cuotas 2.4).
        guard case .tea(let tea) = InteresCuotasLogic.teaDesdeCuota(monto: 10_000, cuota: 494.88, cuotas: 24) else {
            Issue.record("debía dar una TEA")
            return
        }
        #expect(abs(tea - 0.185) < 0.0005)
        #expect(CuotasCalculo.plan(monto: 10_000, tea: tea, cuotas: 24)?.cuota == 494.88)
    }

    @Test func laCuotaDelBanco_sinIntereses_noAlcanza_yFaltanDatos() {
        #expect(InteresCuotasLogic.teaDesdeCuota(monto: 1_200, cuota: 100, cuotas: 12) == .sinIntereses)
        #expect(InteresCuotasLogic.teaDesdeCuota(monto: 1_200, cuota: 90, cuotas: 12) == .noAlcanza)
        #expect(InteresCuotasLogic.teaDesdeCuota(monto: 0, cuota: 90, cuotas: 12) == .faltanDatos)
        #expect(InteresCuotasLogic.teaDesdeCuota(monto: 1_200, cuota: 0, cuotas: 12) == .faltanDatos)
        #expect(InteresCuotasLogic.teaDesdeCuota(monto: 1_200, cuota: 1_300, cuotas: 12) == .muyAlta)
    }
}
