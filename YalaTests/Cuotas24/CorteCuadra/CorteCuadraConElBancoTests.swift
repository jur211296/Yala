//
//  CorteCuadraConElBancoTests.swift
//  YalaTests
//
//  ¿El «Facturado» de la tarjeta (lo que pagas en el corte) cuadra con el estado de cuenta del banco? (card YAL-391,
//  11-dic-2026). Jürgen tiene varias compras en cuotas sin intereses y lo que Yala dice que paga no cuadraba.
//
//  Cómo se mide: un BANCO escrito aquí aparte, sin `CreditCardStatementLogic` (cargos de cada ciclo, la cuota de cada
//  compra en su pago, el arrastre de lo que no pagaste y el saldo a favor), contra `CreditCardStatementLogic.statement`,
//  DÍA A DÍA durante meses. El cliente paga lo que el banco le pide (o una parte), en la fecha de pago. Si los dos dicen
//  lo mismo cada día, la cuenta de Yala está bien y el descuadre está en los datos.
//
//  La segunda mitad fija las causas que NO son de la cuenta (`tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`):
//  compras registradas enteras, «Pasar a cuotas» de una compra que ya iba en cuotas, cuotas con intereses y un saldo
//  inicial que ya traía cuotas. Cada una dice cuánto se aparta, para que el arreglo tenga contra qué medirse.
//
//  Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Corte de la tarjeta · cuadra con el banco")
struct CorteCuadraConElBancoTests {

    // MARK: - Datos del caso

    struct Compra {
        let fecha: Date
        let monto: Double
        /// `nil` = compra normal (el banco la cobra entera en su corte).
        let cuotas: Int?
        var tea: Double = 0
        /// La fecha de pago de la primera cuota que usa el BANCO.
        var primerPagoBanco: Date?
        /// La que tiene Yala guardada (por defecto, la del banco). `nil` con `cuotas` = registrada entera en Yala.
        var primerPagoYala: Date??
        /// En Yala es un ajuste de saldo (saldo inicial), no una compra.
        var esSaldoInicialEnYala = false
    }

    struct Pago {
        let fecha: Date
        let monto: Double
    }

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private var calendar: Calendar { Self.calendar }

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        Self.date(y, m, d, h, min)
    }

    private func normal(_ fecha: Date, _ monto: Double) -> Compra {
        Compra(fecha: fecha, monto: monto, cuotas: nil)
    }

    /// Una compra en cuotas con la primera cuota que pone Yala por defecto (el pago del corte que cierra después).
    private func enCuotas(_ fecha: Date, _ monto: Double, _ cuotas: Int, tea: Double = 0, corte: Int, pago: Int) -> Compra {
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(fechaCompra: fecha, statementDay: corte,
                                                               paymentDay: pago, calendar: calendar)
        return Compra(fecha: fecha, monto: monto, cuotas: cuotas, tea: tea, primerPagoBanco: primero)
    }

    // MARK: - El banco, escrito aparte

    struct Banco {
        let corte: Int
        let pago: Int
        let calendar: Calendar

        struct Ciclo {
            /// Primer instante que ya no entra en el corte.
            let cierra: Date
            let corte: Date
            let pago: Date
        }

        /// Los ciclos de los meses entre `desde` y `hasta`, en orden.
        func ciclos(desde: Date, hasta: Date) -> [Ciclo] {
            var result: [Ciclo] = []
            var mes = calendar.date(from: calendar.dateComponents([.year, .month], from: desde))!
            mes = calendar.date(byAdding: .month, value: -1, to: mes)!
            while mes <= hasta {
                let partes = calendar.dateComponents([.year, .month], from: mes)
                let diaCorte = calendar.date(from: DateComponents(year: partes.year, month: partes.month, day: corte))!
                let mesPago = pago > corte ? mes : calendar.date(byAdding: .month, value: 1, to: mes)!
                let partesPago = calendar.dateComponents([.year, .month], from: mesPago)
                let diaPago = calendar.date(from: DateComponents(year: partesPago.year, month: partesPago.month, day: pago))!
                result.append(Ciclo(cierra: calendar.date(byAdding: .day, value: 1, to: diaCorte)!, corte: diaCorte,
                                    pago: diaPago))
                mes = calendar.date(byAdding: .month, value: 1, to: mes)!
            }
            return result
        }

        private func mesesEntre(_ a: Date, _ b: Date) -> Int {
            let ma = calendar.date(from: calendar.dateComponents([.year, .month], from: a))!
            let mb = calendar.date(from: calendar.dateComponents([.year, .month], from: b))!
            return calendar.dateComponents([.month], from: ma, to: mb).month!
        }

        /// Lo que el banco carga en un ciclo: las compras normales del ciclo y la cuota (capital + interés) de cada compra
        /// en cuotas cuyo pago es el de este ciclo. Solo lo que ya existe a `hasta`.
        func cargos(_ ciclo: Ciclo, anterior: Ciclo?, compras: [Compra], hasta: Date) -> Double {
            var total = 0.0
            for compra in compras where compra.fecha <= hasta {
                if let n = compra.cuotas, let primero = compra.primerPagoBanco {
                    let k = mesesEntre(primero, ciclo.pago) + 1
                    guard (1...n).contains(k),
                          let plan = CuotasCalculo.plan(monto: compra.monto, tea: compra.tea, cuotas: n) else { continue }
                    total += plan.filas[k - 1].cuota
                } else if compra.fecha < ciclo.cierra, anterior.map({ compra.fecha >= $0.cierra }) ?? true {
                    total += compra.monto
                }
            }
            return total
        }

        /// Lo que queda por pagar del último corte a `momento` (el «pago del mes» menos lo pagado desde el corte).
        func porPagarDelCorte(compras: [Compra], pagos: [Pago], momento: Date) -> Double {
            let lista = ciclos(desde: compras.map(\.fecha).min() ?? momento, hasta: momento)
            var saldo = 0.0
            var anterior: Ciclo?
            var ultimo: Ciclo?
            for ciclo in lista where ciclo.corte <= calendar.startOfDay(for: momento) {
                let pagado = pagos.filter { p in
                    p.fecha < ciclo.cierra && p.fecha <= momento && anterior.map { p.fecha >= $0.cierra } ?? true
                }.reduce(0) { $0 + $1.monto }
                saldo += cargos(ciclo, anterior: anterior, compras: compras, hasta: momento) - pagado
                anterior = ciclo
                ultimo = ciclo
            }
            guard let ultimo else { return 0 }
            let desdeElCorte = pagos.filter { $0.fecha >= ultimo.cierra && $0.fecha <= momento }.reduce(0) { $0 + $1.monto }
            return max(0, saldo - desdeElCorte)
        }

        /// El cliente paga en cada fecha de pago `fraccion(pago)` de lo que el banco le pide.
        func pagos(compras: [Compra], desde: Date, hasta: Date, fraccion: (Date) -> Double = { _ in 1 }) -> [Pago] {
            var pagos: [Pago] = []
            for ciclo in ciclos(desde: desde, hasta: hasta) where ciclo.pago <= hasta && ciclo.pago >= desde {
                let momento = calendar.date(byAdding: .hour, value: 10, to: ciclo.pago)!
                let pide = porPagarDelCorte(compras: compras, pagos: pagos, momento: momento)
                let monto = (pide * fraccion(ciclo.pago) * 100).rounded() / 100
                if monto > 0 { pagos.append(Pago(fecha: momento, monto: monto)) }
            }
            return pagos
        }
    }

    // MARK: - Yala

    private func entradas(_ compras: [Compra], _ pagos: [Pago]) -> [CreditCardStatementLogic.Entry] {
        compras.map { c in
            var terms: CompraEnCuotasLogic.Terminos?
            if let n = c.cuotas {
                let primero: Date? = c.primerPagoYala ?? c.primerPagoBanco
                if let primero {
                    terms = CompraEnCuotasLogic.terminos(amount: -c.monto, installmentCount: n,
                                                         annualRate: c.tea, firstDueDate: primero)
                }
            }
            return CreditCardStatementLogic.Entry(date: c.fecha, amount: -c.monto,
                                                  isBalanceAdjustment: c.esSaldoInicialEnYala, installments: terms)
        } + pagos.map { CreditCardStatementLogic.Entry(date: $0.fecha, amount: $0.monto, isBalanceAdjustment: false) }
    }

    private func yala(_ compras: [Compra], _ pagos: [Pago], corte: Int, pago: Int,
                      momento: Date) -> CreditCardStatementLogic.Statement {
        let ciclo = CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: momento, calendar: calendar)!
        return CreditCardStatementLogic.statement(entries: entradas(compras, pagos), cycle: ciclo, now: momento,
                                                  calendar: calendar)
    }

    /// Recorre cada día (a las 23:59, el día entero ya pasó) y devuelve los días en que Yala y el banco no dicen lo mismo.
    private func diasQueNoCuadran(_ compras: [Compra], _ pagos: [Pago], corte: Int, pago: Int,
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
            if s.debtToday > 0, abs(s.billed + s.unbilled + s.upcomingInstallments - s.debtToday) > 0.005 {
                fallos.append("\(dia.formatted(.iso8601.year().month().day())): las tres cifras no suman la deuda")
            }
            dia = calendar.date(byAdding: .day, value: 1, to: dia)!
        }
        return fallos
    }

    // MARK: - Caso armado: varias compras en cuotas sin intereses, compras normales y pagos

    /// Corte el 20, pago el 5 del mes siguiente. Cinco compras en cuotas sin intereses en meses distintos (una de ellas
    /// después del corte), compras normales todos los meses (una el mismo día del corte a las 23:30 y otra a medianoche
    /// del día siguiente) y el cliente paga lo que pide el banco.
    private func casoJurgen(corte: Int = 20, pago: Int = 5) -> [Compra] {
        var compras = [
            enCuotas(date(2026, 8, 10, 13), 3_600, 12, corte: corte, pago: pago),     // televisor
            enCuotas(date(2026, 9, 25, 19), 6_399, 12, corte: corte, pago: pago),     // laptop, después del corte
            enCuotas(date(2026, 10, 18, 11), 2_639, 6, corte: corte, pago: pago),     // celular
            enCuotas(date(2026, 11, 18, 16), 1_335, 3, corte: corte, pago: pago),     // regalo
            enCuotas(date(2026, 11, 21, 9), 2_400, 10, corte: corte, pago: pago),     // muebles, al día siguiente del corte
        ]
        for mes in 8...12 {
            compras.append(normal(date(2026, mes, 3, 12), 118.60))
            compras.append(normal(date(2026, mes, 12, 20), 536.40))
            compras.append(normal(date(2026, mes, corte, 23, 30), 65.90))                 // el día del corte, entra
            compras.append(normal(date(2026, mes, corte + 1), 129.90))                    // medianoche del día siguiente
        }
        return compras
    }

    @Test func variasCuotasSinIntereses_yComprasNormales_cuadranTodosLosDias() {
        let compras = casoJurgen()
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        #expect(pagos.count >= 6)
        let fallos = diasQueNoCuadran(compras, pagos, corte: 20, pago: 5, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        #expect(fallos.isEmpty, "\(fallos.prefix(5))")
    }

    @Test func pagoElMismoMesDelCorte_tambienCuadra() {
        // Corte el 5, pago el 25 del mismo mes.
        let compras = casoJurgen(corte: 5, pago: 25)
        let banco = Banco(corte: 5, pago: 25, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        let fallos = diasQueNoCuadran(compras, pagos, corte: 5, pago: 25, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        #expect(fallos.isEmpty, "\(fallos.prefix(5))")
    }

    @Test func pagoParcial_loQueNoPagasteSeArrastraAlCorteSiguiente() {
        // En noviembre paga el 60 %; el resto entra en el corte de noviembre junto a lo nuevo.
        let compras = casoJurgen()
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2027, 2, 28)) { pago in
            Self.calendar.component(.month, from: pago) == 11 ? 0.6 : 1
        }
        let fallos = diasQueNoCuadran(compras, pagos, corte: 20, pago: 5, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        #expect(fallos.isEmpty, "\(fallos.prefix(5))")
        // Y el arrastre se ve: el día después del corte de noviembre Yala pide más que las cargas del mes.
        let s = yala(compras, pagos, corte: 20, pago: 5, momento: date(2026, 11, 21, 12))
        let banco21 = banco.porPagarDelCorte(compras: compras, pagos: pagos, momento: date(2026, 11, 21, 12))
        #expect(abs(s.billed - banco21) < 0.005)
    }

    @Test func pagarDeMas_dejaSaldoAFavor_yElCorteSiguienteLoDescuenta() {
        // En septiembre paga 3,000 de más: el banco lo descuenta de los cortes siguientes hasta gastarlo.
        let compras = casoJurgen()
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        var pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2026, 9, 30))
        pagos.append(Pago(fecha: date(2026, 9, 8, 9), monto: 3_000))
        // Los pagos de después se calculan con el saldo a favor ya puesto.
        var siguientes: [Pago] = []
        for ciclo in banco.ciclos(desde: date(2026, 10, 1), hasta: date(2027, 2, 28))
        where ciclo.pago >= date(2026, 10, 1) && ciclo.pago <= date(2027, 2, 28) {
            let momento = calendar.date(byAdding: .hour, value: 10, to: ciclo.pago)!
            let pide = banco.porPagarDelCorte(compras: compras, pagos: pagos + siguientes, momento: momento)
            if pide > 0 { siguientes.append(Pago(fecha: momento, monto: (pide * 100).rounded() / 100)) }
        }
        pagos += siguientes
        let fallos = diasQueNoCuadran(compras, pagos, corte: 20, pago: 5, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        #expect(fallos.isEmpty, "\(fallos.prefix(5))")
    }

    @Test func pasarACuotasDespuesDelCorte_conElCorteSinPagar_saleDelPagoDelMes() {
        // Compra del 15 de noviembre (entra en el corte del 20); el 25 la pasa a 6 cuotas en el banco, antes de pagar. El
        // banco la saca del pago del mes y factura la primera cuota en el corte siguiente: es lo que hace Yala con
        // `primerPagoAlPasarACuotas`.
        let primero = CompraEnCuotasLogic.primerPagoAlPasarACuotas(
            fechaCompra: date(2026, 11, 15, 18), hoy: date(2026, 11, 25), statementDay: 20, paymentDay: 5, calendar: calendar)
        #expect(primero == date(2027, 1, 5))
        var compras = casoJurgen()
        compras.append(Compra(fecha: date(2026, 11, 15, 18), monto: 1_800, cuotas: 6, primerPagoBanco: primero))
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        let fallos = diasQueNoCuadran(compras, pagos, corte: 20, pago: 5, desde: date(2026, 11, 26), hasta: date(2027, 2, 28))
        #expect(fallos.isEmpty, "\(fallos.prefix(5))")
    }

    @Test func dosMonedas_cadaLineaCuadraSola() {
        // La línea en dólares se factura aparte: las cuotas en soles no se mezclan con ella.
        let soles = casoJurgen()
        let dolares = [enCuotas(date(2026, 10, 2, 10), 1_164.36, 6, corte: 20, pago: 5),
                       normal(date(2026, 11, 9, 10), 42.50)]
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagosSoles = banco.pagos(compras: soles, desde: date(2026, 8, 1), hasta: date(2027, 2, 28))
        let pagosDolares = banco.pagos(compras: dolares, desde: date(2026, 10, 1), hasta: date(2027, 2, 28))
        #expect(diasQueNoCuadran(soles, pagosSoles, corte: 20, pago: 5,
                                 desde: date(2026, 10, 1), hasta: date(2027, 2, 28)).isEmpty)
        #expect(diasQueNoCuadran(dolares, pagosDolares, corte: 20, pago: 5,
                                 desde: date(2026, 10, 1), hasta: date(2027, 2, 28)).isEmpty)
    }

    // MARK: - Lo apartado en cuotas

    @Test func loApartadoEnCuotas_esElCapitalQueAunNoFactura() {
        // El 21 de noviembre (día después del corte), sin pagos aún de ese corte: lo que las cuotas aún no facturan ni en
        // este corte ni en el siguiente es «En cuotas, por venir»; la cuota del corte siguiente va en «Por facturar».
        let compras = casoJurgen()
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2026, 11, 30))
        let momento = date(2026, 11, 21, 23, 59)
        let s = yala(compras, pagos, corte: 20, pago: 5, momento: momento)
        let despuesDeEnero = compras.compactMap { c -> Double? in
            guard let n = c.cuotas, let primero = c.primerPagoBanco, c.fecha <= momento else { return nil }
            let t = CompraEnCuotasLogic.Terminos(monto: c.monto, cuotas: n, tea: 0, primerPago: primero)
            return CompraEnCuotasLogic.capitalPorFacturar(t, despuesDelPagoDe: date(2027, 1, 5), calendar: calendar)
        }.reduce(0, +)
        #expect(abs(s.upcomingInstallments - despuesDeEnero) < 0.01)
    }

    // MARK: - Lo que NO es de la cuenta: causas de que no cuadre

    @Test func compraRegistradaEntera_yalaLaFacturaCompleta() {
        // La causa que dijo Jürgen: compras en cuotas en el banco que en Yala se registraron enteras (antes de que
        // existieran cuotas). El banco pide una cuota; Yala, la compra entera.
        var compras = casoJurgen()
        compras[1].primerPagoYala = .some(nil) // la laptop, sin cuotas en Yala
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2026, 9, 30))
        let momento = date(2026, 10, 21, 12)
        let s = yala(compras, pagos, corte: 20, pago: 5, momento: momento)
        let pide = banco.porPagarDelCorte(compras: compras, pagos: pagos, momento: momento)
        // De la laptop el banco solo pide la primera cuota (533.25); Yala pide los 6,399.
        #expect(abs((s.billed - pide) - (6_399 - 533.25)) < 0.01)
    }

    @Test func pasarACuotasHoy_unaCompraQueYaIbaEnCuotas_dejaDeFacturarLasCuotasQueYaCorren() {
        // La laptop del 25 de septiembre va en cuotas en el banco desde su compra (primera cuota el 5 de noviembre). Se
        // registró entera y el 11 de diciembre Jürgen la pasa a cuotas en Yala. Hoy la primera cuota sale al corte
        // siguiente a HOY (5 de enero), no al de la compra: Yala deja fuera la cuota de diciembre.
        let hoy = date(2026, 12, 11)
        let porDefecto = CompraEnCuotasLogic.primerPagoAlPasarACuotas(
            fechaCompra: date(2026, 9, 25, 19), hoy: hoy, statementDay: 20, paymentDay: 5, calendar: calendar)
        let delBanco = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 9, 25, 19), statementDay: 20, paymentDay: 5, calendar: calendar)
        #expect(porDefecto == date(2027, 1, 5))
        #expect(delBanco == date(2026, 11, 5))

        // El 21 de noviembre (corte del 20, se paga el 5 de diciembre), con los pagos de antes hechos.
        let compras = casoJurgen()
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: compras, desde: date(2026, 8, 1), hasta: date(2026, 11, 30))
        let momento = date(2026, 11, 21, 12)
        let pide = banco.porPagarDelCorte(compras: compras, pagos: pagos, momento: momento)

        var conElDeHoy = compras
        conElDeHoy[1].primerPagoYala = .some(porDefecto)
        var conElDeLaCompra = compras
        conElDeLaCompra[1].primerPagoYala = .some(delBanco)
        let malo = yala(conElDeHoy, pagos, corte: 20, pago: 5, momento: momento)
        let bueno = yala(conElDeLaCompra, pagos, corte: 20, pago: 5, momento: momento)

        #expect(abs(bueno.billed - pide) < 0.005)
        // Con la primera cuota de hoy faltan las dos cuotas que el banco ya cobró (noviembre, pagada; diciembre, por
        // pagar): 2 × 533.25. La de noviembre ya se pagó, así que el corte sale 1,066.50 por debajo.
        #expect(abs((pide - malo.billed) - 2 * 533.25) < 0.01)
    }

    @Test func cuotasConIntereses_elBancoCobraElInteresQueYalaNoTiene() {
        // 6,000 en 12 cuotas a TEA 45 %. El banco pide capital + interés; la deuda de Yala solo tiene el capital (la
        // compra). En el primer corte, lo que falta es justo el interés de la primera cuota.
        let compras = [enCuotas(date(2026, 10, 10, 15), 6_000, 12, tea: 0.45, corte: 20, pago: 5)]
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let momento = date(2026, 10, 21, 12)
        let s = yala(compras, [], corte: 20, pago: 5, momento: momento)
        let pide = banco.porPagarDelCorte(compras: compras, pagos: [], momento: momento)
        let plan = CuotasCalculo.plan(monto: 6_000, tea: 0.45, cuotas: 12)!
        #expect(abs((pide - s.billed) - plan.filas[0].interes) < 0.005)
        #expect(plan.filas[0].interes > 0)
    }

    @Test func saldoInicialQueTraiaCuotas_yalaLoFacturaEntero() {
        // Al crear la tarjeta en Yala se puso como saldo inicial toda la deuda del banco, que incluía 4,000 de cuotas
        // por venir. El banco solo pide la cuota; Yala pide el saldo inicial entero (no se puede pasar a cuotas).
        let inicial = Compra(fecha: date(2026, 9, 1, 8), monto: 4_000, cuotas: 10,
                             primerPagoBanco: date(2026, 10, 5), primerPagoYala: .some(nil), esSaldoInicialEnYala: true)
        let banco = Banco(corte: 20, pago: 5, calendar: calendar)
        let pagos = banco.pagos(compras: [inicial], desde: date(2026, 9, 1), hasta: date(2026, 10, 31))
        let momento = date(2026, 10, 21, 12)
        let s = yala([inicial], pagos, corte: 20, pago: 5, momento: momento)
        let pide = banco.porPagarDelCorte(compras: [inicial], pagos: pagos, momento: momento)
        #expect(pide == 400)
        // Yala: la deuda que queda (4,000 − la cuota pagada el 5 de octubre) entera en el corte.
        #expect(abs(s.billed - 3_600) < 0.005)
    }

    // MARK: - Uso de línea

    @Test func usoDeLinea_cuentaLoApartadoEnCuotas() {
        // Lo que está en cuotas por venir ocupa la línea aunque no se pague en este corte.
        let uso = HojaCuentaTarjetaLogica.usoDeLinea(
            lineas: [HojaCuentaTarjetaLogica.LineaEnDivisa(facturado: 1_000, porFacturar: 500, enCuotas: 8_500,
                                                           divisa: "PEN")],
            limite: 20_000, divisaLimite: "PEN") { _, _ in nil }
        #expect(uso?.uso.usado == 10_000)
        #expect(uso?.uso.disponible == 10_000)
    }

    @Test func usoDeLinea_dosMonedas_convierteTambienLasCuotas() {
        let uso = HojaCuentaTarjetaLogica.usoDeLinea(
            lineas: [
                HojaCuentaTarjetaLogica.LineaEnDivisa(facturado: 1_000, porFacturar: 0, enCuotas: 4_000, divisa: "PEN"),
                HojaCuentaTarjetaLogica.LineaEnDivisa(facturado: 100, porFacturar: 0, enCuotas: 900, divisa: "USD"),
            ],
            limite: 20_000, divisaLimite: "PEN") { monto, desde in desde == "USD" ? monto * 3.5 : nil }
        #expect(uso?.uso.usado == 8_500)
        #expect(uso?.divisasConvertidas == ["USD"])
    }

    @Test func laHoja_leLaPasaAlUsoDeLineaLoApartadoEnCuotas() throws {
        // Cableado: la hoja de la tarjeta construye el uso de línea con «En cuotas, por venir».
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/HojaCuentaTarjetaEstado.swift")
        let texto = try String(contentsOf: url, encoding: .utf8)
        #expect(texto.contains("enCuotas: $0.statement.upcomingInstallments"))
    }
}
