//
//  CompraEnCuotasLogicTests.swift
//  YalaTests
//
//  Compras en cuotas con tarjeta (Cuotas 2.4, lote P04): en qué pago cae la primera cuota según el corte, qué cuota toca
//  cada mes, cómo factura la tarjeta (`CreditCardStatementLogic`, «En cuotas, por venir»), lo que enseña el chip Cuotas y
//  lo que dice el aviso. Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · compra en cuotas con tarjeta")
struct CompraEnCuotasLogicTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    /// Celular de S/ 1,199.90 en 6 cuotas sin intereses; la primera se paga el 5 de noviembre.
    private var celular: CompraEnCuotasLogic.Terminos {
        CompraEnCuotasLogic.terminos(amount: -1_199.90, installmentCount: 6, annualRate: nil,
                                     firstDueDate: date(2026, 11, 5))!
    }

    // MARK: - Términos

    @Test func soloUnGasto_tieneCuotas() {
        #expect(CompraEnCuotasLogic.terminos(amount: 500, installmentCount: 3, annualRate: nil,
                                             firstDueDate: date(2026, 11, 5)) == nil)
        #expect(CompraEnCuotasLogic.terminos(amount: -500, installmentCount: nil, annualRate: nil,
                                             firstDueDate: date(2026, 11, 5)) == nil)
        #expect(CompraEnCuotasLogic.terminos(amount: -500, installmentCount: 3, annualRate: nil,
                                             firstDueDate: nil) == nil)
        #expect(CompraEnCuotasLogic.terminos(amount: -500, installmentCount: 3, annualRate: -0.2,
                                             firstDueDate: date(2026, 11, 5))?.tea == 0)
    }

    // MARK: - Primera cuota según el corte

    @Test func compraAntesDelCorte_primeraCuotaEnElPagoDeEseCorte() {
        // Corte 15, pago 5: lo comprado el 10 de octubre entra en el corte del 15 y se paga el 5 de noviembre.
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 10, 10, 14), statementDay: 15, paymentDay: 5, calendar: calendar)
        #expect(primero == date(2026, 11, 5))
    }

    @Test func compraElDiaDelCorte_entraEnEseCorte() {
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 10, 15, 23), statementDay: 15, paymentDay: 5, calendar: calendar)
        #expect(primero == date(2026, 11, 5))
    }

    @Test func compraDespuesDelCorte_pasaAlCorteSiguiente() {
        let primero = CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 10, 16), statementDay: 15, paymentDay: 5, calendar: calendar)
        #expect(primero == date(2026, 12, 5))
    }

    @Test func sinDiaDeCorte_elPrimerDiaDePagoDespuesDeLaCompra() {
        #expect(CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 10, 3), statementDay: nil, paymentDay: 20, calendar: calendar) == date(2026, 10, 20))
        #expect(CompraEnCuotasLogic.primerPagoPorDefecto(
            fechaCompra: date(2026, 10, 20), statementDay: nil, paymentDay: 20, calendar: calendar) == date(2026, 11, 20))
    }

    @Test func pasarACuotasConElCorteYaCerrado_empiezaEnElCorteSiguiente() {
        // La compra del 10-oct ya se facturó en el corte del 15-oct; hoy (20-oct) el banco solo puede cuotear desde el
        // corte del 15-nov, que se paga el 5-dic.
        let primero = CompraEnCuotasLogic.primerPagoAlPasarACuotas(
            fechaCompra: date(2026, 10, 10), hoy: date(2026, 10, 20), statementDay: 15, paymentDay: 5,
            calendar: calendar)
        #expect(primero == date(2026, 12, 5))
    }

    // MARK: - Qué cuota toca

    @Test func cuotaXdeN_porMesDePago() {
        #expect(CompraEnCuotasLogic.numeroDeCuota(celular, enPagoDe: date(2026, 10, 5), calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.numeroDeCuota(celular, enPagoDe: date(2026, 11, 5), calendar: calendar) == 1)
        #expect(CompraEnCuotasLogic.numeroDeCuota(celular, enPagoDe: date(2027, 2, 5), calendar: calendar) == 4)
        #expect(CompraEnCuotasLogic.numeroDeCuota(celular, enPagoDe: date(2027, 4, 5), calendar: calendar) == 6)
        #expect(CompraEnCuotasLogic.numeroDeCuota(celular, enPagoDe: date(2027, 5, 5), calendar: calendar) == nil)
    }

    /// Criterio 12 (`CLAUDE.md`, «Cálculos con fechas»): una cuota que vence el día 1 a medianoche es del mes que empieza,
    /// no del anterior. El último segundo de noviembre no lleva cuota; la medianoche del 1 de diciembre, la primera.
    @Test func cuotaDelDia1AMedianoche_noCuentaEnDosMeses() throws {
        let t = try #require(CompraEnCuotasLogic.terminos(amount: -600, installmentCount: 3, annualRate: nil,
                                                          firstDueDate: date(2026, 12, 1)))
        let ultimoSegundoDeNoviembre = date(2026, 12, 1).addingTimeInterval(-1)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: ultimoSegundoDeNoviembre, calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2026, 12, 1), calendar: calendar) == 1)
        #expect(CompraEnCuotasLogic.cuotasFacturadas(t, hastaPagoDe: ultimoSegundoDeNoviembre, calendar: calendar) == 0)
        // Diciembre, enero y febrero: el último segundo de enero es la 2; la medianoche del 1 de febrero, la 3.
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 2, 1).addingTimeInterval(-1),
                                                  calendar: calendar) == 2)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 2, 1), calendar: calendar) == 3)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 3, 1).addingTimeInterval(-1),
                                                  calendar: calendar) == 3)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 3, 1), calendar: calendar) == nil)
    }

    @Test func estado_enCurso_dicePorCualVaYCuantoQueda() {
        let estado = CompraEnCuotasLogic.estado(celular, hoy: date(2027, 2, 1), calendar: calendar)
        guard case .enCurso(let k, let fecha, let cuota, let quedan) = estado else {
            Issue.record("esperaba en curso, salió \(estado)")
            return
        }
        #expect(k == 4)
        #expect(fecha == date(2027, 2, 5))
        #expect(CuotasCalculo.cents(cuota) == 19_998)
        #expect(CuotasCalculo.cents(quedan) == 19_998 + 20_000)
    }

    @Test func estado_porEmpezar_yTerminada() {
        #expect(CompraEnCuotasLogic.estado(celular, hoy: date(2026, 10, 20), calendar: calendar)
                == .porEmpezar(primerPago: date(2026, 11, 5)))
        #expect(CompraEnCuotasLogic.estado(celular, hoy: date(2027, 4, 6), calendar: calendar) != .terminada)
        #expect(CompraEnCuotasLogic.estado(celular, hoy: date(2027, 5, 1), calendar: calendar) == .terminada)
    }

    // MARK: - Lo que factura la tarjeta

    private var ciclo: CreditCardStatementLogic.Cycle {
        CreditCardStatementLogic.cycle(statementDay: 15, paymentDay: 5, now: date(2026, 10, 20), calendar: calendar)!
    }

    @Test func compraEnCuotas_antesDelCorte_soloFacturaLaPrimeraCuota() {
        let terms = CompraEnCuotasLogic.terminos(amount: -1_199.90, installmentCount: 6, annualRate: nil,
                                                 firstDueDate: date(2026, 11, 5))
        let entries = [
            CreditCardStatementLogic.Entry(date: date(2026, 10, 10), amount: -1_199.90, isBalanceAdjustment: false,
                                           installments: terms),
            CreditCardStatementLogic.Entry(date: date(2026, 10, 12), amount: -100, isBalanceAdjustment: false),
        ]
        let s = CreditCardStatementLogic.statement(entries: entries, cycle: ciclo, now: date(2026, 10, 20),
                                                   calendar: calendar)
        #expect(s.debtToday == 1_299.90)
        // Facturado: la primera cuota (199.98) más el gasto normal (100).
        #expect(s.billed == 299.98)
        // Por facturar: la segunda cuota, que cae en el corte siguiente.
        #expect(s.unbilled == 199.98)
        // En cuotas, por venir: las cuatro siguientes.
        #expect(abs(s.upcomingInstallments - 799.94) < 0.005)
        #expect(abs(s.billed + s.unbilled + s.upcomingInstallments - s.debtToday) < 0.001)
    }

    @Test func sinCuotas_laCompraSeFacturaEntera_comoAntes() {
        let entries = [CreditCardStatementLogic.Entry(date: date(2026, 10, 10), amount: -1_199.90,
                                                      isBalanceAdjustment: false)]
        let s = CreditCardStatementLogic.statement(entries: entries, cycle: ciclo, now: date(2026, 10, 20),
                                                   calendar: calendar)
        #expect(s.billed == 1_199.90)
        #expect(s.unbilled == 0)
        #expect(s.upcomingInstallments == 0)
    }

    @Test func compraEnCuotas_despuesDelCorte_soloSuPrimeraCuotaEsPorFacturar() {
        let terms = CompraEnCuotasLogic.terminos(amount: -600, installmentCount: 3, annualRate: nil,
                                                 firstDueDate: date(2026, 12, 5))
        let entries = [CreditCardStatementLogic.Entry(date: date(2026, 10, 18), amount: -600,
                                                      isBalanceAdjustment: false, installments: terms)]
        let s = CreditCardStatementLogic.statement(entries: entries, cycle: ciclo, now: date(2026, 10, 20),
                                                   calendar: calendar)
        #expect(s.billed == 0)
        #expect(s.unbilled == 200)
        #expect(s.upcomingInstallments == 400)
    }

    @Test func unPagoDeLaTarjeta_bajaPrimeroLoFacturado() {
        let terms = CompraEnCuotasLogic.terminos(amount: -1_199.90, installmentCount: 6, annualRate: nil,
                                                 firstDueDate: date(2026, 11, 5))
        let entries = [
            CreditCardStatementLogic.Entry(date: date(2026, 10, 10), amount: -1_199.90, isBalanceAdjustment: false,
                                           installments: terms),
            CreditCardStatementLogic.Entry(date: date(2026, 10, 18), amount: 199.98, isBalanceAdjustment: false),
        ]
        let s = CreditCardStatementLogic.statement(entries: entries, cycle: ciclo, now: date(2026, 10, 20),
                                                   calendar: calendar)
        #expect(s.billed == 0)
        #expect(abs(s.upcomingInstallments - 799.94) < 0.005)
    }

    // MARK: - Chip Cuotas y aviso

    private func compra(_ titulo: String, tarjeta: UUID, monto: Double, cuotas: Int, primerPago: Date,
                        fecha: Date) -> CuotasTarjetaLogic.Compra {
        CuotasTarjetaLogic.Compra(
            id: UUID(), titulo: titulo, tarjetaID: tarjeta, tarjeta: "Visa", moneda: "PEN", fecha: fecha,
            terminos: CompraEnCuotasLogic.terminos(amount: -monto, installmentCount: cuotas, annualRate: nil,
                                                   firstDueDate: primerPago)!)
    }

    @Test func resumen_sumaLasCuotasDelMes_porTarjeta_ySeparaLasTerminadas() {
        let visa = UUID()
        let compras = [
            compra("Celular", tarjeta: visa, monto: 1_000, cuotas: 10, primerPago: date(2026, 11, 5),
                   fecha: date(2026, 10, 10)),
            compra("Laptop", tarjeta: visa, monto: 600, cuotas: 6, primerPago: date(2027, 1, 5),
                   fecha: date(2026, 12, 10)),
            compra("Zapatillas", tarjeta: visa, monto: 300, cuotas: 3, primerPago: date(2026, 6, 5),
                   fecha: date(2026, 5, 10)),
        ]
        let r = CuotasTarjetaLogic.resumen(compras, hoy: date(2027, 2, 1), calendar: calendar)
        #expect(r.grupos.count == 1)
        #expect(r.terminadas.map(\.compra.titulo) == ["Zapatillas"])
        // Febrero: cuota 4 del celular (100) + cuota 2 de la laptop (100).
        #expect(r.esteMesPorMoneda["PEN"] == 200)
        // Lo que falta después de febrero: 6 del celular (600) + 4 de la laptop (400).
        #expect(r.grupos.first?.porVenir == 1_000)
    }

    @Test func aviso_diceQueCuotasIncluyeElPago() {
        let visa = UUID()
        let compras = [
            compra("Celular", tarjeta: visa, monto: 1_000, cuotas: 10, primerPago: date(2026, 11, 5),
                   fecha: date(2026, 10, 10)),
            compra("Laptop", tarjeta: visa, monto: 600, cuotas: 6, primerPago: date(2027, 3, 5),
                   fecha: date(2027, 2, 10)),
        ]
        let incluidas = CuotasTarjetaLogic.incluidas(compras, enPagoDe: date(2027, 2, 5), calendar: calendar)
        #expect(incluidas.map { "\($0.0.titulo) \($0.1)" } == ["Celular 4"])
    }
}
