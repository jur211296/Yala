//
//  AdelantoParcialLogicTests.swift
//  YalaTests
//
//  Adelantar cuotas (card YAL-598): pagar ahora el capital de las ÚLTIMAS N cuotas de una compra en cuotas. El plazo se
//  acorta, esas cuotas no llevan interés y su capital pasa a lo facturado de la tarjeta. Al céntimo.
//
//  Tarjeta con corte el 20 y pago el 5, como la de Jürgen. Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas · adelantar cuotas (lógica)")
struct AdelantoParcialLogicTests {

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

    private func cents(_ v: Double) -> Int64 { CuotasCalculo.cents(v) }

    /// La laptop de 6,000 en 12 cuotas a TEA 45 % comprada el 10 de octubre: primera cuota el 5 de noviembre.
    private func laptop(tea: Double = 0.45, adelantadas: Int = 0) -> CompraEnCuotasLogic.Terminos {
        CompraEnCuotasLogic.Terminos(monto: 6_000, cuotas: 12, tea: tea, primerPago: date(2026, 11, 5),
                                     cuotasAdelantadas: adelantadas)
    }

    /// El 23 de diciembre el pago abierto es el del 5 de enero (corte del 20 de diciembre): ahí se cobra la cuota 3.
    private var referencia: Date { date(2027, 1, 5) }

    // MARK: - Cuántas se pueden adelantar

    @Test func pendientes_sonLasQueVienenDespuesDelPagoAbierto() {
        #expect(CompraEnCuotasLogic.pendientes(laptop(), referencia: referencia, calendar: calendar) == 9)
        #expect(CompraEnCuotasLogic.pendientes(laptop(adelantadas: 2), referencia: referencia, calendar: calendar) == 7)
        #expect(CompraEnCuotasLogic.pendientes(laptop(adelantadas: 9), referencia: referencia, calendar: calendar) == 0)
    }

    // MARK: - Adelantar una y varias

    @Test func adelantarUna_pagaElCapitalDeLaUltima_yAhorraSuInteres() throws {
        let plan = try #require(laptop().plan)
        let a = try #require(CompraEnCuotasLogic.adelanto(laptop(), cuotas: 1, referencia: referencia,
                                                          calendar: calendar))
        #expect(cents(a.pagasAhora) == cents(plan.filas[11].capital))
        #expect(cents(a.interesAhorrado) == cents(plan.filas[11].interes))
        #expect(a.interesAhorrado > 0)
        #expect(a.quedan == 8)
        #expect(a.nuevaUltima == date(2027, 9, 5), "la última pasa a ser la 11, la de septiembre")
        #expect(a.terminosDespues.cuotasAdelantadas == 1)
    }

    @Test func adelantarVarias_sumaLasUltimas_yAcumulaSobreLoYaAdelantado() throws {
        let plan = try #require(laptop().plan)
        let previa = laptop(adelantadas: 2)
        let a = try #require(CompraEnCuotasLogic.adelanto(previa, cuotas: 3, referencia: referencia,
                                                          calendar: calendar))
        // Con 2 ya adelantadas (11 y 12), las tres siguientes desde el final son la 8, la 9 y la 10.
        let filas = plan.filas[7...9]
        #expect(cents(a.pagasAhora) == filas.reduce(Int64(0)) { $0 + cents($1.capital) })
        #expect(cents(a.interesAhorrado) == filas.reduce(Int64(0)) { $0 + cents($1.interes) })
        #expect(a.quedan == 4)
        #expect(a.terminosDespues.cuotasAdelantadas == 5)
        #expect(a.terminosDespues.ultimaCuota == 7)
        #expect(a.nuevaUltima == date(2027, 5, 5))
    }

    // MARK: - Liquidar

    /// Adelantar todas las que quedan tras el pago abierto deja la compra terminando en ese pago.
    @Test func adelantarTodasLasPendientes_laCompraTerminaEnElPagoAbierto() throws {
        let a = try #require(CompraEnCuotasLogic.adelanto(laptop(), cuotas: 9, referencia: referencia,
                                                          calendar: calendar))
        #expect(a.quedan == 0)
        #expect(a.nuevaUltima == referencia)
        #expect(CompraEnCuotasLogic.estado(a.terminosDespues, hoy: date(2027, 2, 10), calendar: calendar)
                == .terminada, "pasado el mes de su última cuota")
    }

    /// Una compra que aún no empieza a cobrarse se puede adelantar entera: sin cuotas por pagar y el monto exacto.
    @Test func adelantarLaCompraEntera_antesDeLaPrimeraCuota_pagaElMontoExacto() throws {
        let t = CompraEnCuotasLogic.Terminos(monto: 6_399, cuotas: 12, tea: 0, primerPago: date(2027, 2, 5))
        let pendientes = CompraEnCuotasLogic.pendientes(t, referencia: referencia, calendar: calendar)
        #expect(pendientes == 12)
        let a = try #require(CompraEnCuotasLogic.adelanto(t, cuotas: 12, referencia: referencia, calendar: calendar))
        #expect(a.quedan == 0)
        #expect(a.nuevaUltima == nil)
        #expect(cents(a.pagasAhora) == cents(6_399))
        #expect(CompraEnCuotasLogic.montoAdelantado(a.terminosDespues) == 6_399)
        #expect(CompraEnCuotasLogic.capitalPorFacturar(a.terminosDespues, despuesDelPagoDe: referencia,
                                                       calendar: calendar) == 0)
        #expect(CompraEnCuotasLogic.estado(a.terminosDespues, hoy: date(2026, 12, 23), calendar: calendar)
                == .terminada)
    }

    // MARK: - Al céntimo

    /// 100 en 3 cuotas sin intereses: la última absorbe el residuo. Lo adelantado más lo cobrado en su mes es el monto.
    @Test func alCentimo_loAdelantadoMasLoNormalEsElMonto() throws {
        let t = CompraEnCuotasLogic.Terminos(monto: 100, cuotas: 3, tea: 0, primerPago: date(2027, 1, 5))
        let plan = try #require(t.plan)
        let a1 = try #require(CompraEnCuotasLogic.adelanto(t, cuotas: 1, referencia: referencia, calendar: calendar))
        #expect(cents(a1.pagasAhora) == cents(plan.filas[2].capital))
        let a2 = try #require(CompraEnCuotasLogic.adelanto(a1.terminosDespues, cuotas: 1, referencia: referencia,
                                                           calendar: calendar))
        let adelantado = cents(CompraEnCuotasLogic.montoAdelantado(a2.terminosDespues))
        #expect(adelantado == cents(a1.pagasAhora) + cents(a2.pagasAhora))
        #expect(adelantado + cents(plan.filas[0].capital) == cents(100))
        #expect(CompraEnCuotasLogic.capitalFacturado(a2.terminosDespues, hastaPagoDe: referencia, calendar: calendar)
                == 100)
    }

    // MARK: - Límites

    @Test func limites_ceroOMasDeLasPendientes_noSeAdelanta() {
        #expect(CompraEnCuotasLogic.adelanto(laptop(), cuotas: 0, referencia: referencia, calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.adelanto(laptop(), cuotas: -1, referencia: referencia, calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.adelanto(laptop(), cuotas: 10, referencia: referencia, calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.adelanto(laptop(adelantadas: 9), cuotas: 1, referencia: referencia,
                                             calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.adelanto(laptop(), cuotas: 9, referencia: referencia, calendar: calendar) != nil)
    }

    /// Lo guardado puede quedar fuera de rango (editar el plazo a menos cuotas, un valor ajeno): se acota al leerlo.
    @Test func limites_loGuardadoSeAcota() throws {
        #expect(laptop(adelantadas: 20).cuotasAdelantadas == 12)
        #expect(laptop(adelantadas: -3).cuotasAdelantadas == 0)
        let t = try #require(CompraEnCuotasLogic.terminos(amount: -6_000, installmentCount: 6, annualRate: nil,
                                                          firstDueDate: date(2026, 11, 5), prepaidCount: 9))
        #expect(t.cuotasAdelantadas == 6)
        let sin = try #require(CompraEnCuotasLogic.terminos(amount: -6_000, installmentCount: 6, annualRate: nil,
                                                            firstDueDate: date(2026, 11, 5), prepaidCount: nil))
        #expect(sin.cuotasAdelantadas == 0)
    }

    // MARK: - El calendario de la compra

    @Test func calendario_lasAdelantadasSeMarcan_yNoSeCobranEnSuMes() {
        let t = laptop(adelantadas: 2)
        #expect(!t.esAdelantada(10))
        #expect(t.esAdelantada(11))
        #expect(t.esAdelantada(12))
        #expect(!t.esAdelantada(13))
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 8, 5), calendar: calendar) == 10)
        #expect(CompraEnCuotasLogic.numeroDeCuota(t, enPagoDe: date(2027, 9, 5), calendar: calendar) == nil)
        #expect(CompraEnCuotasLogic.cuotaEnPago(t, deFecha: date(2027, 10, 5), calendar: calendar) == 0)
        #expect(CompraEnCuotasLogic.estado(t, hoy: date(2027, 9, 10), calendar: calendar) == .terminada,
                "el mes de la cuota 11 ya no tiene cuota: la compra terminó en agosto")
    }

    @Test func calendario_loQueFaltaNoCuentaLasAdelantadas() throws {
        let plan = try #require(laptop().plan)
        let falta = CompraEnCuotasLogic.faltaDespues(laptop(adelantadas: 2), delPagoDe: referencia, calendar: calendar)
        let esperado = plan.filas[3...9].reduce(Int64(0)) { $0 + cents($1.cuota) }
        #expect(cents(falta) == esperado)
    }

    /// El interés de cada corte (card YAL-400) se salta las cuotas adelantadas: es el interés que se ahorra.
    @Test func intereses_lasAdelantadasNoLlevanInteres() {
        let todos = InteresCuotasLogic.todosLosApuntes(laptop(), statementDay: corte, paymentDay: pago,
                                                       calendar: calendar)
        let conAdelanto = InteresCuotasLogic.todosLosApuntes(laptop(adelantadas: 2), statementDay: corte,
                                                             paymentDay: pago, calendar: calendar)
        #expect(todos.count == 12)
        #expect(conAdelanto.map(\.cuota) == Array(1...10))
    }

    // MARK: - El estado de cuenta de la tarjeta

    /// La laptop de S/ 6,399 en 12 cuotas del 25 de noviembre (primera el 5 de enero) y dos compras normales. El 23 de
    /// diciembre, adelantar 2 cuotas sube «Pagas en el corte» en su capital (1,066.50), baja lo que viene en cuotas lo
    /// mismo y no cambia lo que debes.
    @Test func estadoDeCuenta_loAdelantadoPasaALoFacturado_yLaDeudaNoCambia() throws {
        let now = date(2026, 12, 23, 12)
        let ciclo = try #require(CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: now,
                                                                calendar: calendar))
        func estado(adelantadas: Int) -> CreditCardStatementLogic.Statement {
            let terms = CompraEnCuotasLogic.Terminos(monto: 6_399, cuotas: 12, tea: 0, primerPago: date(2027, 1, 5),
                                                     cuotasAdelantadas: adelantadas)
            let entradas = [
                CreditCardStatementLogic.Entry(date: date(2026, 11, 25), amount: -6_399, isBalanceAdjustment: false,
                                               installments: terms),
                CreditCardStatementLogic.Entry(date: date(2026, 12, 10), amount: -300, isBalanceAdjustment: false),
                CreditCardStatementLogic.Entry(date: date(2026, 12, 22), amount: -150, isBalanceAdjustment: false),
            ]
            return CreditCardStatementLogic.statement(entries: entradas, cycle: ciclo, now: now, calendar: calendar)
        }
        let antes = estado(adelantadas: 0)
        let despues = estado(adelantadas: 2)
        #expect(cents(antes.billed) == cents(833.25))
        #expect(cents(despues.billed) == cents(1_899.75))
        #expect(cents(despues.debtToday) == cents(antes.debtToday))
        #expect(cents(despues.upcomingInstallments) == cents(antes.upcomingInstallments) - cents(1_066.50))
        #expect(cents(despues.nextInstallments) == cents(533.25), "la cuota de febrero no cambia")
        #expect(cents(despues.unbilled) == cents(antes.unbilled))
        #expect(cents(despues.billed + despues.unbilled + despues.upcomingInstallments) == cents(despues.debtToday))
    }
    // MARK: - Textos

    /// Las trece claves nuevas están en los 16 idiomas, con texto propio y sin marcas pendientes.
    @Test func textos_enLosDieciseisIdiomas() throws {
        let claves = ["cuotas.detail.prepay", "cuotas.prepay.intro", "cuotas.prepay.count", "cuotas.prepay.payNow",
                      "cuotas.prepay.interestSaved", "cuotas.prepay.left", "cuotas.prepay.newLast",
                      "cuotas.prepay.settles", "cuotas.prepay.billed", "cuotas.prepay.confirm", "cuotas.prepay.error",
                      "cuotas.detail.prepaid", "cuotas.detail.prepaidAmount"]
        let recursos = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yala/Resources")
        let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"]
        for idioma in idiomas {
            let url = recursos.appendingPathComponent("\(idioma).lproj/Cuotas24.strings")
            let tabla = try #require(NSDictionary(contentsOf: url) as? [String: String], "No se lee \(idioma)")
            for clave in claves {
                let valor = try #require(tabla[clave], "Falta «\(clave)» en \(idioma)")
                #expect(!valor.isEmpty && valor != clave, "\(idioma) · \(clave)")
                #expect(!valor.contains("NEEDS_TRANSLATION"), "\(idioma) · \(clave)")
                #expect(!valor.contains("%"), "\(idioma) · \(clave): sin huecos")
            }
        }
        // Y el código las usa: cada clave sale de `Cuotas24Text`.
        #expect(Cuotas24Text.detailPrepay != "cuotas.detail.prepay")
    }
}
