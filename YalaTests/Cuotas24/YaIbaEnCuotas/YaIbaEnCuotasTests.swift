//
//  YaIbaEnCuotasTests.swift
//  YalaTests
//
//  Pregunta C, opción B de Jürgen (11-dic-2026, card YAL-396): al pasar a cuotas una compra de un corte que ya cerró,
//  el editor pregunta «Ya iba en cuotas en el banco» (la primera cuota cuenta desde la compra) o «La paso ahora» (desde
//  hoy). Lo registrado antes de Cuotas 2.4 suele ser lo primero, y contarlo desde hoy dejaba fuera del corte las cuotas
//  que el banco ya cobraba (`tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`, punto 1).
//
//  Tarjeta con corte el 20 y pago el 5, como la de Jürgen. Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · pasar a cuotas una compra que ya iba en cuotas")
struct YaIbaEnCuotasTests {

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
    private var hoy: Date { date(2026, 12, 11, 10) }

    private func primera(_ compra: Date, _ base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota,
                         gracia: Int = 0, hoy: Date? = nil) -> CompraEnCuotasLogic.PrimeraCuota {
        CompraEnCuotasLogic.primeraCuota(fechaCompra: compra, hoy: hoy ?? self.hoy, base: base, statementDay: corte,
                                         paymentDay: pago, mesesDeGracia: gracia, calendar: calendar)
    }

    // MARK: - La laptop de Jürgen

    /// S/ 6,399 en 12 cuotas del 25 de septiembre, pasada a cuotas el 11 de diciembre con «Ya iba en cuotas»: la primera
    /// cuota es la del 5 de noviembre, como en el banco, y va por la 2 de 12.
    @Test func laptop_yaIbaEnCuotas_primeraCuotaDelBanco() {
        let compra = date(2026, 9, 25, 19)
        #expect(CompraEnCuotasLogic.corteDeLaCompraYaCerro(fechaCompra: compra, hoy: hoy, statementDay: corte,
                                                           paymentDay: pago, calendar: calendar))
        let ya = primera(compra, .yaIbaEnCuotas)
        #expect(ya.pago == date(2026, 11, 5))
        #expect(ya.frase == .yaCorre(corte: date(2026, 10, 20), pago: date(2026, 11, 5)))
        #expect(CompraEnCuotasLogic.cuotasQueYaCorrieron(primerPago: ya.pago, cuotas: 12, hoy: hoy,
                                                         calendar: calendar) == 2)

        let ahora = primera(compra, .laPasoAhora)
        #expect(ahora.pago == date(2027, 1, 5))
        #expect(ahora.pago == CompraEnCuotasLogic.primerPagoAlPasarACuotas(
            fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago, calendar: calendar))
    }

    /// El corte de noviembre del banco, al céntimo: la cuota 2 de la laptop (la 1 se pagó el 5 de noviembre) más lo
    /// comprado entero en ese ciclo. Con «La paso ahora» faltaban las dos cuotas que ya corrían.
    @Test func laptop_yaIbaEnCuotas_elCorteDeNoviembreCuadraConElBanco() throws {
        let compra = date(2026, 9, 25, 19)
        let cuotaBanco = 533.25                                    // 6,399 / 12, sin intereses
        let normal = 536.40                                        // 12 nov, entra en el corte del 20 nov
        let pagoNoviembre = CreditCardStatementLogic.Entry(date: date(2026, 11, 5, 10), amount: cuotaBanco,
                                                           isBalanceAdjustment: false)
        let compraNormal = CreditCardStatementLogic.Entry(date: date(2026, 11, 12, 20), amount: -normal,
                                                          isBalanceAdjustment: false)
        let momento = date(2026, 11, 21, 12)                       // al día siguiente del corte
        let ciclo = try #require(CreditCardStatementLogic.cycle(statementDay: corte, paymentDay: pago, now: momento,
                                                                calendar: calendar))
        func corteDeNoviembre(_ base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota) throws -> Double {
            let terms = try #require(CompraEnCuotasLogic.terminos(
                amount: -6_399, installmentCount: 12, annualRate: nil, firstDueDate: primera(compra, base).pago))
            let laptop = CreditCardStatementLogic.Entry(date: compra, amount: -6_399, isBalanceAdjustment: false,
                                                        installments: terms)
            return CreditCardStatementLogic.statement(entries: [laptop, pagoNoviembre, compraNormal], cycle: ciclo,
                                                      now: momento, calendar: calendar).billed
        }
        #expect(abs(try corteDeNoviembre(.yaIbaEnCuotas) - (cuotaBanco + normal)) < 0.005)
        // Con la primera cuota en enero, Yala no ve ninguna cuota en el corte y el pago de noviembre baja lo comprado.
        #expect(abs(try corteDeNoviembre(.laPasoAhora) - (cuotaBanco + normal)) > 500)
    }

    // MARK: - De 1 a 12 meses atrás

    /// Compras del día 15 de cada mes, de 1 a 12 meses antes del 11 de diciembre: el corte ya cerró, «Ya iba» pone la
    /// primera cuota en el pago de ese corte, cuenta `m` cuotas corridas y la tarjeta las da por facturadas.
    @Test(arguments: 1...12)
    func comprasDeMesesAtras_cuentanLasCuotasQueYaCorrieron(meses m: Int) throws {
        let compra = try #require(calendar.date(byAdding: .month, value: -m, to: date(2026, 12, 15, 12)))
        #expect(CompraEnCuotasLogic.corteDeLaCompraYaCerro(fechaCompra: compra, hoy: hoy, statementDay: corte,
                                                           paymentDay: pago, calendar: calendar))
        let ya = primera(compra, .yaIbaEnCuotas)
        let esperado = try #require(calendar.date(byAdding: .month, value: 1, to: date(
            calendar.component(.year, from: compra), calendar.component(.month, from: compra), 5)))
        #expect(ya.pago == esperado)
        #expect(CompraEnCuotasLogic.cuotasQueYaCorrieron(primerPago: ya.pago, cuotas: 12, hoy: hoy,
                                                         calendar: calendar) == m)

        let terms = CompraEnCuotasLogic.Terminos(monto: 6_399, cuotas: 12, tea: 0, primerPago: ya.pago)
        #expect(CompraEnCuotasLogic.cuotasFacturadas(terms, hastaPagoDe: date(2026, 12, 5),
                                                     calendar: calendar) == m)
        let ahora = CompraEnCuotasLogic.Terminos(monto: 6_399, cuotas: 12, tea: 0,
                                                 primerPago: primera(compra, .laPasoAhora).pago)
        #expect(CompraEnCuotasLogic.cuotasFacturadas(ahora, hastaPagoDe: date(2026, 12, 5), calendar: calendar) == 0)
    }

    /// «Editar cuotas» carga lo guardado y guardar sin tocar nada no mueve la primera cuota, con cualquier base y
    /// gracia, de 1 a 12 meses atrás.
    @Test(arguments: 1...12)
    func editar_cargaLaBaseGuardada_yNoMueveLaPrimeraCuota(meses m: Int) throws {
        let compra = try #require(calendar.date(byAdding: .month, value: -m, to: date(2026, 12, 15, 12)))
        for base in [CompraEnCuotasLogic.BaseDeLaPrimeraCuota.yaIbaEnCuotas, .laPasoAhora] {
            for gracia in 0...3 {
                let guardado = primera(compra, base, gracia: gracia).pago
                let leido = CompraEnCuotasLogic.baseGuardada(
                    primerPago: guardado, fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago,
                    calendar: calendar)
                #expect(primera(compra, leido.base, gracia: leido.mesesDeGracia).pago == guardado,
                        "\(m) meses, \(base), gracia \(gracia): al editar se mueve de \(guardado)")
            }
        }
    }

    @Test func editar_laLaptopGuardadaComoYaIba_cargaYaIbaSinGracia() {
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: date(2026, 11, 5), fechaCompra: date(2026, 9, 25, 19), hoy: hoy, statementDay: corte,
            paymentDay: pago, calendar: calendar)
        #expect(leido.base == .yaIbaEnCuotas)
        #expect(leido.mesesDeGracia == 0)
    }

    /// Antes la gracia solo miraba hacia adelante: una primera cuota anterior a la de hoy salía con 0 y al guardar se
    /// movía al corte siguiente a hoy. Con más de 3 meses de gracia, el selector los ofrece.
    @Test func editar_unaCompraDeHaceUnAno_conservaMasDeTresMesesDeGracia() {
        let compra = date(2025, 12, 15, 12)                       // primera cuota del banco: 5 ene 2026
        let guardado = date(2026, 6, 5)                            // el banco dio 5 meses
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: guardado, fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago,
            calendar: calendar)
        #expect(leido.base == .yaIbaEnCuotas)
        #expect(leido.mesesDeGracia == 5)
        #expect(primera(compra, leido.base, gracia: leido.mesesDeGracia).pago == guardado)
    }

    @Test func editar_pasadaAhoraConGracia_cargaLaPasoAhora() {
        let compra = date(2026, 9, 25, 19)
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: date(2027, 3, 5), fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago,
            calendar: calendar)
        #expect(leido.base == .laPasoAhora)
        #expect(leido.mesesDeGracia == 2)
    }

    // MARK: - Cuándo no hay nada que preguntar

    @Test func compraDelCorteAbierto_noPregunta() {
        let compra = date(2026, 12, 1, 12)                         // entra en el corte del 20 dic, aún abierto
        #expect(!CompraEnCuotasLogic.corteDeLaCompraYaCerro(fechaCompra: compra, hoy: hoy, statementDay: corte,
                                                            paymentDay: pago, calendar: calendar))
        #expect(primera(compra, .yaIbaEnCuotas).pago == primera(compra, .laPasoAhora).pago)
    }

    /// Corte cerrado pero la primera cuota aún no se paga: la frase sigue en presente y no corrió ninguna cuota.
    @Test func corteCerradoSinPagoTodavia_fraseEnPresente() {
        let compra = date(2026, 11, 18, 12)                        // corte del 20 nov, se paga el 5 dic
        let enDiciembre = date(2026, 12, 2, 10)
        let ya = primera(compra, .yaIbaEnCuotas, hoy: enDiciembre)
        #expect(ya.pago == date(2026, 12, 5))
        #expect(ya.frase == .corte(corte: date(2026, 11, 20), pago: date(2026, 12, 5), mesesDeGracia: 0))
        #expect(CompraEnCuotasLogic.cuotasQueYaCorrieron(primerPago: ya.pago, cuotas: 6, hoy: enDiciembre,
                                                         calendar: calendar) == 0)
    }

    /// Sin día de corte (solo día de pago), la pregunta sale si el día de pago de la compra ya pasó.
    @Test func soloDiaDePago_preguntaSiElPagoYaPaso() {
        let compra = date(2026, 10, 10, 12)
        #expect(CompraEnCuotasLogic.corteDeLaCompraYaCerro(fechaCompra: compra, hoy: hoy, statementDay: nil,
                                                           paymentDay: pago, calendar: calendar))
        let ya = CompraEnCuotasLogic.primeraCuota(fechaCompra: compra, hoy: hoy, base: .yaIbaEnCuotas,
                                                  statementDay: nil, paymentDay: pago, mesesDeGracia: 0,
                                                  calendar: calendar)
        #expect(ya.pago == date(2026, 11, 5))
        #expect(ya.frase == .yaCorre(corte: nil, pago: date(2026, 11, 5)))
    }

    /// Sin fechas en la tarjeta no hay banco que copiar («un mes desde la compra» es una cuenta de Yala): no se
    /// pregunta, ni con un gasto de ayer ni con uno de hace meses.
    @Test func sinFechas_noPregunta() {
        for compra in [date(2026, 12, 10, 12), date(2026, 11, 30, 12), date(2026, 6, 15, 12)] {
            #expect(!CompraEnCuotasLogic.corteDeLaCompraYaCerro(fechaCompra: compra, hoy: hoy, statementDay: nil,
                                                                paymentDay: nil, calendar: calendar))
        }
    }

    /// Una gracia guardada de más de tres años (pasada «ahora» hace mucho) también vuelve tal cual.
    @Test func editar_conservaUnaGraciaMuyLarga() {
        let compra = date(2023, 1, 15, 12)
        let guardado = date(2026, 6, 5)                            // 40 meses después del pago de la compra (5 feb 2023)
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: guardado, fechaCompra: compra, hoy: hoy, statementDay: corte, paymentDay: pago,
            calendar: calendar)
        #expect(leido.mesesDeGracia == 40)
        #expect(primera(compra, leido.base, gracia: leido.mesesDeGracia).pago == guardado)
    }

    // MARK: - Textos

    /// Las ocho claves nuevas están en los 16 idiomas, sin marcas pendientes y con los mismos huecos que es-419.
    @Test func textos_enLosDieciseisIdiomas() throws {
        let claves = ["cuotas.yaIba.headerCorte", "cuotas.yaIba.headerPago", "cuotas.yaIba.banco", "cuotas.yaIba.ahora",
                      "cuotas.yaIba.first %@", "cuotas.yaIba.firstRunning %1$@ %2$d %3$d",
                      "cuotas.primera.yaCorre %1$@ %2$@", "cuotas.primera.yaCorreSinCorte %@"]
        let recursos = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yala/Resources")
        let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"]
        func tabla(_ idioma: String) throws -> [String: String] {
            let url = recursos.appendingPathComponent("\(idioma).lproj/Cuotas24.strings")
            return try #require(NSDictionary(contentsOf: url) as? [String: String], "No se lee \(idioma)")
        }
        func huecos(_ s: String) -> [String] {
            let re = try! NSRegularExpression(pattern: "%(\\d\\$)?[@d]")
            return re.matches(in: s, range: NSRange(s.startIndex..., in: s))
                .map { String(s[Range($0.range, in: s)!]) }.sorted()
        }
        let base = try tabla("es-419")
        for idioma in idiomas {
            let t = try tabla(idioma)
            for clave in claves {
                let valor = try #require(t[clave], "Falta «\(clave)» en \(idioma)")
                #expect(!valor.contains("NEEDS_TRANSLATION"), "\(idioma) · \(clave)")
                #expect(huecos(valor) == huecos(base[clave] ?? ""), "\(idioma) · \(clave): «\(valor)»")
            }
        }
    }
}
