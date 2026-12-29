//
//  ParidadConciliarTests.swift
//  YalaTests
//
//  Conciliar da lo mismo en el iPhone y en Yala web (YAL-822): los ejemplos de los tickets
//  `paridad-conciliar-sin-duplicar-1` y `-2`. Los mismos casos, en la web:
//  `webapp/test/paridad-importar-conciliar/conciliar.test.ts`. Si uno cambia, cambia el otro.
//

import Foundation
import Testing

@testable import Yala

@Suite("Paridad app y web: conciliar")
struct ParidadConciliarTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ mes: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: mes, day: d, hour: 12)) ?? .distantPast
    }

    private static func b(_ id: Int, _ d: Int, _ monto: Double, _ crudo: String) -> ConciliadorMotor.FilaBanco {
        .init(id: id, fecha: dia(11, d), monto: monto, nombre: crudo, crudo: crudo, moneda: nil)
    }

    private static func y(_ id: String, _ mes: Int, _ d: Int, _ monto: Double, _ nombre: String) -> ConciliadorMotor.RegistroYala {
        .init(id: id, fecha: dia(mes, d), monto: monto, nombre: nombre)
    }

    private static func comparar(_ banco: [ConciliadorMotor.FilaBanco], _ yala: [ConciliadorMotor.RegistroYala],
                                 previos: [ConciliadorMotor.RegistroYala] = [], inicial: Double = 1000) -> ConciliadorMotor.Resultado {
        ConciliadorMotor.conciliar(banco: banco, yala: yala, mes: ConciliadorLogica.mes(de: dia(11, 1), calendar: calendario),
                                   monedaCuenta: "PEN", saldoInicial: inicial, previos: previos, calendar: calendario)
    }

    private static func final(_ r: ConciliadorMotor.Resultado) -> Double {
        ConciliadorMotor.saldoFinal(r, faltasMarcadas: Set(r.faltan.map(\.id)),
                                       montosCorregidos: Set(r.montoDistinto.map(\.banco.id)), soloMovidos: [])
    }

    @Test("CTA-01: Wong del viernes 6 y del lunes 9 coincide solo y el saldo queda en S/ 950")
    func viernesYLunes() {
        let r = Self.comparar([Self.b(0, 9, -50, "WONG SAN ISIDRO")], [Self.y("y", 11, 6, -50, "Wong")])
        #expect(r.coinciden.map(\.yala.id) == ["y"])
        #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty && r.posibles.isEmpty)
        #expect(Self.final(r) == 950 && r.saldoBanco == 950)
    }

    @Test("CTA-01: entre semana o con otro nombre se pregunta; «Sí» cuadra y «No» lo deja aparte")
    func sePregunta() {
        for r in [Self.comparar([Self.b(0, 6, -50, "WONG")], [Self.y("y", 11, 3, -50, "Wong")]),
                  Self.comparar([Self.b(0, 9, -50, "CENCOSUD RETAIL")], [Self.y("y", 11, 6, -50, "Mercado")])] {
            #expect(r.posibles.map(\.motivo.dias) == [3])
            #expect(r.faltan.isEmpty && r.soloEnYala.isEmpty)
        }
        let r = Self.comparar([Self.b(0, 12, -35, "RAPPI*LIMA")], [Self.y("y", 11, 11, -32, "Cena con Ana")])
        let pregunta = ConciliadorMotor.Pregunta(banco: 0, yala: "y")
        let si = ConciliadorMotor.responder([pregunta: .esElMismo], en: r, calendar: Self.calendario)
        #expect(Self.final(si) == 965 && si.saldoBanco == 965)
        let no = ConciliadorMotor.responder([pregunta: .aparte], en: r, calendar: Self.calendario)
        #expect(no.faltan.map(\.id) == [0] && no.soloEnYala.map(\.id) == ["y"])
    }

    @Test("CTA-01: un gasto del 30 de octubre que el banco cobra el 2 de noviembre no se cuenta dos veces")
    func delMesAnterior() {
        let r = Self.comparar([Self.b(0, 2, -50, "WONG")], [], previos: [Self.y("p", 10, 30, -50, "Wong")], inicial: 950)
        #expect(r.posibles.map(\.previo) == [true])
        let si = ConciliadorMotor.responder([.init(banco: 0, yala: "p"): .esElMismo], en: r, calendar: Self.calendario)
        #expect(si.saldoYala == 950 && si.saldoBanco == 950)
    }

    @Test("CTA-02: S/ 50 en Yala y S/ 55 en el banco, aceptando lo propuesto, dan S/ 945 y cuadran")
    func montoDelBanco() {
        let r = Self.comparar([Self.b(0, 6, -55, "WONG")], [Self.y("y", 11, 6, -50, "Wong")])
        #expect(r.montoDistinto.count == 1)
        #expect(Self.final(r) == 945 && r.saldoBanco == 945)
    }

    @Test("CTA-15 y CTA-16: el aviso de signos y lo que falta por día")
    func signosYDias() {
        #expect(ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[1, 2, 3, 4, 5]]))
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: true, paginas: [[1, 2, 3, 4, -5]]))
        #expect(!ConciliadorSignosTarjeta.avisa(esTarjeta: false, paginas: [[1, 2, 3, 4, 5]]))
        let dias = ConciliadorLogica.faltasPorDia(
            [Self.b(2, 14, -22, "B"), Self.b(0, 2, -1, "A"), Self.b(1, 14, -18.5, "C")], calendar: Self.calendario)
        #expect(dias.map(\.total) == [-1, -40.5])
    }
}
