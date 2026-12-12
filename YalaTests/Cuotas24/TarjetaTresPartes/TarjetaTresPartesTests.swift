//
//  TarjetaTresPartesTests.swift
//  YalaTests
//
//  La tarjeta en tres partes y la lista de cuotas por tarjeta (card YAL-397, puntos 2 y 3 del ticket
//  `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`, decisiones A·A y B·B de Jürgen del 11-dic-2026).
//
//  - La hoja de la tarjeta enseña «Pagas en el corte», «Próximo corte» (solo lo gastado desde el corte) y «En cuotas»
//    (lo que las cuotas aún no facturan, con la cuota del corte siguiente). Las tres suman lo que debes, y «Pagas en el
//    corte» no cambia: es el `billed` de siempre, el que cuadra con el banco (`YalaTests/Cuotas24/CorteCuadra/`).
//  - La lista de cuotas de una tarjeta mira el pago ABIERTO de la tarjeta, no el mes del calendario: con corte el 20 y
//    pago el 5, el 22 de diciembre la tarjeta ya cobra la cuota de enero.
//
//  Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas · la tarjeta en tres partes")
struct TarjetaTresPartesTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private let corte = 20
    private let pago = 5

    private func ciclo(_ now: Date) -> CreditCardStatementLogic.Cycle {
        CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: now, calendar: calendar)!
    }

    private func gasto(_ fecha: Date, _ monto: Double) -> CreditCardStatementLogic.Entry {
        CreditCardStatementLogic.Entry(date: fecha, amount: -monto, isBalanceAdjustment: false)
    }

    private func pagoTarjeta(_ fecha: Date, _ monto: Double) -> CreditCardStatementLogic.Entry {
        CreditCardStatementLogic.Entry(date: fecha, amount: monto, isBalanceAdjustment: false)
    }

    /// Una compra en cuotas con la primera cuota que pone Yala por defecto (el pago del corte que cierra después).
    private func enCuotas(_ fecha: Date, _ monto: Double, _ cuotas: Int) -> CreditCardStatementLogic.Entry {
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(fechaCompra: fecha, statementDay: corte,
                                                               paymentDay: pago, calendar: calendar)
        return CreditCardStatementLogic.Entry(
            date: fecha, amount: -monto, isBalanceAdjustment: false,
            installments: CompraEnCuotasLogic.Terminos(monto: monto, cuotas: cuotas, tea: 0, primerPago: primero))
    }

    private func cerca(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.005 }

    // MARK: - Las tres partes del estado de cuenta

    /// La laptop de S/ 6,399 en 12 cuotas del 25 de noviembre (primera cuota el 5 de enero), una compra normal antes del
    /// corte del 20 de diciembre y otra después. El 23 de diciembre: pagas en el corte 300 + la cuota 1 (533.25); en el
    /// próximo corte va solo lo gastado desde el corte (150); en cuotas, la cuota de febrero y las diez de después.
    @Test func lasTresPartes_sumanLoQueDebes_yPagasEnElCorteNoCambia() {
        let now = date(2026, 12, 23, 12)
        let entradas = [
            enCuotas(date(2026, 11, 25), 6_399, 12),
            gasto(date(2026, 12, 10), 300),
            gasto(date(2026, 12, 22), 150),
        ]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)

        #expect(cerca(s.billed, 833.25))
        #expect(cerca(s.unbilled, 683.25), "Por facturar sigue siendo lo gastado + la cuota del corte siguiente.")
        #expect(cerca(s.nextInstallments, 533.25))
        #expect(cerca(s.spentSinceStatement, 150))
        #expect(cerca(s.inInstallments, 5_865.75))
        #expect(cerca(s.upcomingInstallments, 5_332.50))
        #expect(cerca(s.billed + s.spentSinceStatement + s.inInstallments, s.debtToday))
        #expect(s.installmentPurchases == 1)
    }

    /// Una compra en cuotas hecha DESPUÉS del corte: entera en «En cuotas» (su primera cuota es la del corte
    /// siguiente), nada en «Próximo corte».
    @Test func compraEnCuotasDespuesDelCorte_vaEnteraAEnCuotas() {
        let now = date(2026, 12, 23, 12)
        let entradas = [
            gasto(date(2026, 12, 10), 300),
            enCuotas(date(2026, 12, 22), 1_200, 6),
            gasto(date(2026, 12, 22), 80),
        ]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)

        #expect(cerca(s.billed, 300))
        #expect(cerca(s.spentSinceStatement, 80))
        #expect(cerca(s.nextInstallments, 200))
        #expect(cerca(s.inInstallments, 1_200))
        #expect(cerca(s.billed + s.spentSinceStatement + s.inInstallments, s.debtToday))
        #expect(s.installmentPurchases == 1)
    }

    /// Sin compras en cuotas, «En cuotas» es 0 y «Próximo corte» es lo de siempre.
    @Test func sinCuotas_proximoCorteEsPorFacturar() {
        let now = date(2026, 12, 23, 12)
        let entradas = [gasto(date(2026, 12, 10), 300), gasto(date(2026, 12, 22), 150)]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)

        #expect(s.nextInstallments == 0)
        #expect(s.inInstallments == 0)
        #expect(s.installmentPurchases == 0)
        #expect(cerca(s.spentSinceStatement, s.unbilled))
    }

    /// Un pago de más: ninguna parte sale negativa y las tres siguen sumando lo que debes. El exceso baja primero lo
    /// gastado desde el corte y la cuota del corte siguiente; lo que queda de deuda está en cuotas.
    @Test func pagoDeMas_ningunaParteNegativa_yLasTresSuman() {
        let now = date(2026, 12, 23, 12)
        let entradas = [
            enCuotas(date(2026, 11, 25), 1_200, 6),
            gasto(date(2026, 12, 10), 300),
            gasto(date(2026, 12, 22), 150),
            pagoTarjeta(date(2026, 12, 22, 18), 1_000),
        ]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)

        #expect(s.billed == 0)
        #expect(cerca(s.debtToday, 650))
        #expect(s.spentSinceStatement == 0)
        #expect(s.nextInstallments == 0)
        #expect(cerca(s.inInstallments, 650))
        #expect(cerca(s.billed + s.spentSinceStatement + s.inInstallments, s.debtToday))
    }

    /// Una compra cuyas cuotas ya se facturaron todas no cuenta en «N compras».
    @Test func compraTerminada_noCuentaEnLasCompras() {
        let now = date(2026, 12, 23, 12)
        let entradas = [enCuotas(date(2026, 6, 10), 300, 3), enCuotas(date(2026, 11, 25), 600, 6)]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)
        #expect(s.installmentPurchases == 1)
    }

    /// «Compras: N» de la hoja y la lista de la tarjeta cuentan lo mismo (lo cazó la revisión): una compra cuya última
    /// cuota es la del pago abierto sigue en la lista («Cuota 3 de 3») y cuenta, aunque ya no sume en «En cuotas».
    @Test func comprasDeLaHoja_sonLasDeLaLista() {
        let now = date(2026, 12, 23, 12)
        let tarjeta = UUID()
        let ultimaEnElPagoAbierto = enCuotas(date(2026, 10, 1), 300, 3)  // nov, dic y ene (el pago abierto)
        let vivas = enCuotas(date(2026, 11, 25), 600, 6)
        let terminada = enCuotas(date(2026, 6, 10), 300, 3)
        let entradas = [ultimaEnElPagoAbierto, vivas, terminada]
        let s = CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo(now), now: now, calendar: calendar)

        let pagoAbierto = CuotasTarjetaLogic.pagoAbierto(statementDay: corte, paymentDay: pago, now: now,
                                                         calendar: calendar)
        let compras = entradas.compactMap { entrada in
            entrada.installments.map {
                compra("Compra", tarjeta: tarjeta, monto: $0.monto, cuotas: $0.cuotas, primerPago: $0.primerPago,
                       pagoAbierto: pagoAbierto)
            }
        }
        let lista = CuotasTarjetaLogic.resumen(compras, hoy: now, calendar: calendar)
        #expect(s.installmentPurchases == 2)
        #expect(s.installmentPurchases == lista.compras)
    }

    // MARK: - La barra en tres tramos

    @Test func barra_tresTramos_conUnaDivisa() throws {
        let reparto = try #require(HojaCuentaTarjetaLogica.reparto(
            facturado: 833.25, proximoCorte: 150, enCuotas: 5_865.75, lineas: 1))
        #expect(cerca(reparto.fraccionFacturada + reparto.fraccionProximoCorte + reparto.fraccionEnCuotas, 1))
        #expect(reparto.fraccionEnCuotas > reparto.fraccionFacturada)
    }

    @Test func barra_sinBarraConDosDivisas_niConTodoEnCero() {
        #expect(HojaCuentaTarjetaLogica.reparto(facturado: 10, proximoCorte: 5, enCuotas: 5, lineas: 2) == nil)
        #expect(HojaCuentaTarjetaLogica.reparto(facturado: 0, proximoCorte: 0, enCuotas: 0, lineas: 1) == nil)
    }

    @Test func barra_unPagoDeMasCuentaComoCero() throws {
        let reparto = try #require(HojaCuentaTarjetaLogica.reparto(facturado: -20, proximoCorte: 10, enCuotas: 30,
                                                                   lineas: 1))
        #expect(reparto.fraccionFacturada == 0)
        #expect(cerca(reparto.fraccionEnCuotas, 0.75))
    }

    // MARK: - La lista de cuotas mira el pago abierto

    private func compra(_ titulo: String, tarjeta: UUID, principal: UUID? = nil, monto: Double, cuotas: Int,
                        primerPago: Date, pagoAbierto: Date?) -> CuotasTarjetaLogic.Compra {
        CuotasTarjetaLogic.Compra(
            id: UUID(), titulo: titulo, tarjetaID: tarjeta, tarjeta: "Visa", moneda: "PEN", fecha: date(2026, 10, 1),
            terminos: CompraEnCuotasLogic.Terminos(monto: monto, cuotas: cuotas, tea: 0, primerPago: primerPago),
            principalID: principal ?? tarjeta, pagoAbierto: pagoAbierto)
    }

    @Test func pagoAbierto_esElPagoDelUltimoCorte() {
        #expect(CuotasTarjetaLogic.pagoAbierto(statementDay: 20, paymentDay: 5, now: date(2026, 12, 22, 9),
                                               calendar: calendar) == date(2027, 1, 5))
        #expect(CuotasTarjetaLogic.pagoAbierto(statementDay: 20, paymentDay: 5, now: date(2026, 12, 19, 9),
                                               calendar: calendar) == date(2026, 12, 5))
        #expect(CuotasTarjetaLogic.pagoAbierto(statementDay: nil, paymentDay: 5, now: date(2026, 12, 22),
                                               calendar: calendar) == nil)
    }

    /// El bug del ticket: con corte el 20 y pago el 5, el 22 de diciembre el chip decía la cuota de diciembre (ya
    /// pagada). Con el pago abierto (5 de enero) dice la de enero, la que cobra la tarjeta.
    @Test func resumen_conCorte_usaElPagoAbierto_noElMesDelCalendario() throws {
        let visa = UUID()
        let hoy = date(2026, 12, 22, 9)
        let pagoAbierto = CuotasTarjetaLogic.pagoAbierto(statementDay: 20, paymentDay: 5, now: hoy, calendar: calendar)
        let c = compra("Celular", tarjeta: visa, monto: 1_000, cuotas: 10, primerPago: date(2026, 11, 5),
                       pagoAbierto: pagoAbierto)
        let r = CuotasTarjetaLogic.resumen([c], hoy: hoy, calendar: calendar)

        let fila = try #require(r.grupos.first?.filas.first)
        guard case .enCurso(let numero, let fechaPago, _, let quedan) = fila.estado else {
            Issue.record("La compra debería ir en curso: \(fila.estado)")
            return
        }
        #expect(numero == 3, "Enero es la cuota 3 (nov, dic, ene).")
        #expect(fechaPago == date(2027, 1, 5))
        #expect(cerca(quedan, 700))
        #expect(cerca(fila.esteMes, 100))
        #expect(cerca(r.grupos.first?.porVenir ?? -1, 700))
        #expect(r.esteMesPorMoneda["PEN"] == 100)
    }

    /// Sin día de corte se queda como antes: el mes del calendario de hoy.
    @Test func resumen_sinCorte_siguePorElMesDelCalendario() throws {
        let visa = UUID()
        let hoy = date(2026, 12, 22, 9)
        let c = compra("Celular", tarjeta: visa, monto: 1_000, cuotas: 10, primerPago: date(2026, 11, 5),
                       pagoAbierto: nil)
        let r = CuotasTarjetaLogic.resumen([c], hoy: hoy, calendar: calendar)
        let fila = try #require(r.grupos.first?.filas.first)
        guard case .enCurso(let numero, _, _, _) = fila.estado else {
            Issue.record("La compra debería ir en curso: \(fila.estado)")
            return
        }
        #expect(numero == 2)
    }

    /// La cuota del último pago es la n: «termina en» es el mes de esa cuota.
    @Test func fila_terminaEnElMesDeLaUltimaCuota() throws {
        let visa = UUID()
        let c = compra("Laptop", tarjeta: visa, monto: 6_399, cuotas: 12, primerPago: date(2027, 1, 5),
                       pagoAbierto: date(2027, 1, 5))
        let r = CuotasTarjetaLogic.resumen([c], hoy: date(2026, 12, 23), calendar: calendar)
        let fila = try #require(r.grupos.first?.filas.first)
        #expect(fila.termina == date(2027, 12, 5))
    }

    // MARK: - La lista de una tarjeta

    /// «En cuotas ›» de la tarjeta abre la lista con esa tarjeta: sus compras y las de sus líneas en otra divisa, sin las
    /// de otras tarjetas.
    @Test func deLaTarjeta_quedaConSusComprasYLasDeSusLineas() {
        let visa = UUID()
        let visaUSD = UUID()
        let master = UUID()
        let compras = [
            compra("Laptop", tarjeta: visa, monto: 1_200, cuotas: 12, primerPago: date(2027, 1, 5), pagoAbierto: nil),
            compra("Vuelo", tarjeta: visaUSD, principal: visa, monto: 600, cuotas: 6, primerPago: date(2027, 1, 5),
                   pagoAbierto: nil),
            compra("Muebles", tarjeta: master, monto: 900, cuotas: 3, primerPago: date(2027, 1, 5), pagoAbierto: nil),
        ]
        let deVisa = CuotasTarjetaLogic.deLaTarjeta(compras, principal: visa)
        #expect(Set(deVisa.map(\.titulo)) == ["Laptop", "Vuelo"])
        #expect(CuotasTarjetaLogic.deLaTarjeta(compras, principal: nil).count == 3)
    }

    // MARK: - Textos

    /// Cada texto nuevo resuelve en la app (no sale la clave cruda). La paridad entre idiomas la cuida
    /// `LocalizationParityTests`.
    @Test func cadaTextoNuevo_resuelve() {
        typealias T = L10n.CuotasTarjeta
        let textos = [T.pagasEnElCorte, T.proximoCorte, T.enCuotas, T.compras(5), T.ver, T.enCuotasVoz,
                      T.enCuotasDetalleVoz, T.verComprasVoz, T.esteCorteBajan, T.cuotaDe(3, 12, "S/ 533.25"), T.quedaTermina("oct 2027"),
                      T.termina("oct 2027"),
                      T.filaVoz(titulo: "Laptop", k: 3, n: 12, cuota: "S/ 533.25", quedan: "S/ 4,799.25",
                                mes: "octubre de 2027")]
        for texto in textos {
            #expect(!texto.contains("cuotasTarjeta."), "Clave sin texto: \(texto)")
        }
        #expect(T.compras(5).contains("5"))
        #expect(T.cuotaDe(3, 12, "S/ 533.25").contains("533.25"))
    }
}
