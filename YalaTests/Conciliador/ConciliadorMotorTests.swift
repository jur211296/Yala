//
//  ConciliadorMotorTests.swift
//  YalaTests
//
//  El motor del conciliador de 2.4 con una tabla de casos: qué coincide, qué falta, qué tiene otro monto, qué está solo
//  en Yala, lo de otra moneda y lo de fuera del mes, y el saldo con lo que la persona marca. Cada caso nombra el mutante
//  que lo pone en rojo (se probó a mano, ver el cuerpo del PR).
//

import Foundation
import Testing

@testable import Yala

struct ConciliadorMotorTests {

    // MARK: - Andamio

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// Noviembre de 2026 en Lima, del 1 a las 00:00:00 al 30 a las 23:59:59.
    private static let noviembre: DateInterval = {
        let inicio = calendario.date(from: DateComponents(year: 2026, month: 11, day: 1)) ?? .distantPast
        return ConciliadorLogica.mes(de: inicio, calendar: calendario)
    }()

    private static func dia(_ d: Int, hora: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hora)) ?? .distantPast
    }

    private static func b(_ id: Int, _ d: Int, _ monto: Double, _ nombre: String, moneda: String? = nil,
                          crudo: String? = nil) -> ConciliadorMotor.FilaBanco {
        .init(id: id, fecha: dia(d), monto: monto, nombre: nombre, crudo: crudo ?? nombre.uppercased(), moneda: moneda)
    }

    private static func y(_ id: String, _ d: Int, _ monto: Double, _ nombre: String,
                          ajuste: Bool = false) -> ConciliadorMotor.RegistroYala {
        .init(id: id, fecha: dia(d), monto: monto, nombre: nombre, esAjuste: ajuste)
    }

    private static func conciliar(_ banco: [ConciliadorMotor.FilaBanco], _ yala: [ConciliadorMotor.RegistroYala],
                                  inicial: Double = 0) -> ConciliadorMotor.Resultado {
        ConciliadorMotor.conciliar(banco: banco, yala: yala, mes: noviembre, monedaCuenta: "PEN",
                                   saldoInicial: inicial, calendar: calendario)
    }

    // MARK: - La tabla

    struct Caso: CustomTestStringConvertible, Sendable {
        let nombre: String
        let banco: [ConciliadorMotor.FilaBanco]
        let yala: [ConciliadorMotor.RegistroYala]
        /// ids del banco que coinciden, con el id de Yala y si es «otro nombre».
        let coinciden: [String]
        let montoDistinto: [String]
        let faltan: [Int]
        let soloEnYala: [String]
        var otraMoneda: [Int] = []
        var fueraDelMes: [Int] = []

        var testDescription: String { nombre }
    }

    static let casos: [Caso] = [
        // Mutante: quitar la pasada 1 → nada coincide.
        Caso(nombre: "mismo monto y día coinciden",
             banco: [b(1, 5, -120.40, "Wong")], yala: [y("a", 5, -120.40, "Wong")],
             coinciden: ["1=a"], montoDistinto: [], faltan: [], soloEnYala: []),
        // Mutante: tolerancia 0 → «falta» y «solo en Yala».
        Caso(nombre: "un céntimo de diferencia todavía coincide",
             banco: [b(1, 5, -10.00, "Tambo")], yala: [y("a", 5, -10.01, "Tambo")],
             coinciden: ["1=a"], montoDistinto: [], faltan: [], soloEnYala: []),
        // Mutante: tolerancia 0,05 → coinciden.
        Caso(nombre: "dos céntimos ya es otro monto",
             banco: [b(1, 5, -10.00, "Tambo")], yala: [y("a", 5, -10.02, "Tambo")],
             coinciden: [], montoDistinto: ["1=a"], faltan: [], soloEnYala: []),
        // Mutante: `diasYalaAntes = 1` → falta.
        Caso(nombre: "Yala dos días antes que el banco coincide",
             banco: [b(1, 7, -30, "Grifo")], yala: [y("a", 5, -30, "Grifo")],
             coinciden: ["1=a"], montoDistinto: [], faltan: [], soloEnYala: []),
        // Desde YAL-712, tres días con un fin de semana en medio coinciden (`ConciliacionIAMotorTests`). De martes a
        // viernes no lo explica nada: se pregunta, así que ni coincide ni falta. Mutante: `diasYalaAntes = 3` → coinciden.
        Caso(nombre: "Yala tres días hábiles antes ya no coincide",
             banco: [b(1, 6, -30, "Grifo")], yala: [y("a", 3, -30, "Grifo")],
             coinciden: [], montoDistinto: [], faltan: [], soloEnYala: []),
        // Mutante: `diasYalaDespues = 0` → falta.
        Caso(nombre: "Yala un día después coincide",
             banco: [b(1, 5, -30, "Grifo")], yala: [y("a", 6, -30, "Grifo")],
             coinciden: ["1=a"], montoDistinto: [], faltan: [], soloEnYala: []),
        // Mutante: `diasYalaDespues = 2` → coinciden.
        Caso(nombre: "Yala dos días después no coincide",
             banco: [b(1, 5, -30, "Grifo")], yala: [y("a", 7, -30, "Grifo")],
             coinciden: [], montoDistinto: [], faltan: [1], soloEnYala: ["a"]),
        // Mutante: `otroNombre: c.nombre` → al revés.
        Caso(nombre: "la razón social del banco es otro nombre",
             banco: [b(1, 9, -44.90, "NFLX DIGITAL")], yala: [y("a", 9, -44.90, "Netflix")],
             coinciden: ["1=a*"], montoDistinto: [], faltan: [], soloEnYala: []),
        // Mutante: ordenar sin mirar los días → gana el de nombre igual a 2 días.
        Caso(nombre: "dos registros iguales: gana el más cercano",
             banco: [b(1, 10, -15, "Taxi")], yala: [y("lejos", 8, -15, "Taxi"), y("cerca", 10, -15, "Uber")],
             coinciden: ["1=cerca*"], montoDistinto: [], faltan: [], soloEnYala: ["lejos"]),
        // Mutante: no desempatar por nombre → gana «b» (id menor tras «a»… orden de entrada).
        Caso(nombre: "a igual distancia gana el que se llama igual",
             banco: [b(1, 10, -15, "Taxi")], yala: [y("a", 10, -15, "Cafe"), y("b", 10, -15, "Taxi")],
             coinciden: ["1=b"], montoDistinto: [], faltan: [], soloEnYala: ["a"]),
        // Mutante: no marcar el registro como usado → los dos del banco con el mismo de Yala.
        Caso(nombre: "cada registro de Yala se usa una vez",
             banco: [b(1, 10, -15, "Taxi"), b(2, 10, -15, "Taxi")], yala: [y("a", 10, -15, "Taxi")],
             coinciden: ["1=a"], montoDistinto: [], faltan: [2], soloEnYala: []),
        // Mutante: pasada 2 sin comprobar el signo → otro monto.
        Caso(nombre: "un ingreso no es otro monto de un gasto",
             banco: [b(1, 12, 150, "Grifo devolución")], yala: [y("a", 12, -150, "Grifo")],
             coinciden: [], montoDistinto: [], faltan: [1], soloEnYala: ["a"]),
        // Mutante: pasada 2 sin `nombresCasan` → otro monto.
        Caso(nombre: "otro monto pide nombre parecido",
             banco: [b(1, 12, -152.30, "Delivery")], yala: [y("a", 12, -150, "Grifo")],
             coinciden: [], montoDistinto: [], faltan: [1], soloEnYala: ["a"]),
        Caso(nombre: "otro monto con nombre parecido",
             banco: [b(1, 12, -152.30, "GRIFO PRIMAX")], yala: [y("a", 12, -150, "Grifo")],
             coinciden: [], montoDistinto: ["1=a"], faltan: [], soloEnYala: []),
        // Mutante: emparejar ajustes → el ajuste «coincide».
        Caso(nombre: "un ajuste de saldo no se empareja",
             banco: [b(1, 30, 50, "Abono")], yala: [y("aj", 30, 50, "Ajuste", ajuste: true)],
             coinciden: [], montoDistinto: [], faltan: [1], soloEnYala: []),
        // Mutante: no apartar otra moneda → falta.
        Caso(nombre: "lo de otra moneda se aparta",
             banco: [b(1, 15, -9.99, "App", moneda: "USD"), b(2, 15, -5, "Pan", moneda: "pen")], yala: [],
             coinciden: [], montoDistinto: [], faltan: [2], soloEnYala: [], otraMoneda: [1]),
        // Mutante: no apartar lo de fuera del mes → falta.
        Caso(nombre: "lo de fuera del mes se aparta",
             banco: [b(1, 0, -32.80, "Farmacia"), b(2, 31, -10, "Cine")], yala: [],
             coinciden: [], montoDistinto: [], faltan: [], soloEnYala: [], fueraDelMes: [1, 2]),
        // Mutante: no filtrar Yala por el mes → «solo en Yala».
        Caso(nombre: "un registro de Yala de otro mes no cuenta",
             banco: [], yala: [y("oct", 0, -20, "Cena")],
             coinciden: [], montoDistinto: [], faltan: [], soloEnYala: []),
    ]

    @Test(arguments: casos)
    func tabla(_ caso: Caso) {
        let r = Self.conciliar(caso.banco, caso.yala)
        let parejas = r.coinciden.map { "\($0.banco.id)=\($0.yala.id)\($0.otroNombre ? "*" : "")" }
        #expect(parejas.sorted() == caso.coinciden.sorted(), "coinciden")
        #expect(r.montoDistinto.map { "\($0.banco.id)=\($0.yala.id)" }.sorted() == caso.montoDistinto.sorted(), "otro monto")
        #expect(r.faltan.map(\.id) == caso.faltan, "faltan")
        #expect(r.soloEnYala.map(\.id).sorted() == caso.soloEnYala.sorted(), "solo en Yala")
        #expect(r.otraMoneda.map(\.id) == caso.otraMoneda, "otra moneda")
        #expect(r.fueraDelMes.map(\.id) == caso.fueraDelMes, "fuera del mes")
    }

    // MARK: - El último segundo del mes

    /// El mes cierra a las 23:59:59: lo del 30 a última hora cuenta, lo del 1 de diciembre a las 00:00 no.
    /// Mutante: `mes(de:)` sin restar el segundo → la fila del 1-dic cae dentro.
    @Test func elMesCierraALas235959() {
        let ultimo = Self.calendario.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 59,
                                                               second: 59)) ?? .distantPast
        let siguiente = Self.calendario.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? .distantPast
        let banco = [ConciliadorMotor.FilaBanco(id: 1, fecha: ultimo, monto: -1, nombre: "A", crudo: "A", moneda: nil),
                     ConciliadorMotor.FilaBanco(id: 2, fecha: siguiente, monto: -2, nombre: "B", crudo: "B", moneda: nil)]
        let r = Self.conciliar(banco, [])
        #expect(r.faltan.map(\.id) == [1])
        #expect(r.fueraDelMes.map(\.id) == [2])
    }

    // MARK: - Saldos

    /// Mutante: sumar lo de otra moneda al saldo del banco → 2.000 − 9,99 − …
    @Test func losSaldosSumanDesdeElInicial() {
        let r = Self.conciliar(
            [Self.b(1, 3, 3_500, "Sueldo"), Self.b(2, 5, -120.40, "Wong"), Self.b(3, 6, -10, "App", moneda: "USD")],
            [Self.y("a", 3, 3_500, "Sueldo"), Self.y("aj", 30, 15, "Ajuste", ajuste: true)],
            inicial: 2_000)
        #expect(abs(r.saldoBanco - (2_000 + 3_500 - 120.40)) < 0.001)
        #expect(abs(r.saldoYala - (2_000 + 3_500 + 15)) < 0.001)
    }

    /// Marcar lo que falta lo suma, corregir un monto suma la diferencia, mover a otra cuenta lo resta.
    /// Mutantes: `+ movidos` en vez de `- movidos`; ignorar `montosCorregidos`.
    @Test func elSaldoFinalSigueLoMarcado() {
        let r = Self.conciliar(
            [Self.b(1, 5, -38.50, "Delivery"), Self.b(2, 12, -152.30, "Grifo Primax"), Self.b(3, 3, 3_500, "Sueldo")],
            [Self.y("s", 3, 3_500, "Sueldo"), Self.y("g", 12, -150, "Grifo"), Self.y("t", 25, -25, "Taxi")],
            inicial: 2_000)
        #expect(r.faltan.map(\.id) == [1])
        #expect(r.montoDistinto.count == 1)
        #expect(r.soloEnYala.map(\.id) == ["t"])
        let sinNada = ConciliadorMotor.saldoFinal(r, faltasMarcadas: [], montosCorregidos: [], soloMovidos: [])
        #expect(abs(sinNada - (2_000 + 3_500 - 150 - 25)) < 0.001)
        let todo = ConciliadorMotor.saldoFinal(r, faltasMarcadas: [1], montosCorregidos: [2], soloMovidos: ["t"])
        #expect(abs(todo - r.saldoBanco) < 0.001)
        #expect(ConciliadorMotor.cuadra(todo, r.saldoBanco))
    }

    /// Mutante: `toleranciaSaldo = 0.01` → 1 céntimo «cuadra».
    @Test func cuadraEsMedioCentimo() {
        #expect(ConciliadorMotor.cuadra(100, 100.004))
        #expect(!ConciliadorMotor.cuadra(100, 100.01))
    }

    @Test func cuadraSinCambiosPideTodoYElSaldo() {
        let igual = Self.conciliar([Self.b(1, 5, -10, "Pan")], [Self.y("a", 5, -10, "Pan")], inicial: 50)
        #expect(igual.cuadraSinCambios)
        let conFalta = Self.conciliar([Self.b(1, 5, -10, "Pan"), Self.b(2, 6, -3, "Agua")],
                                      [Self.y("a", 5, -10, "Pan")], inicial: 50)
        #expect(!conFalta.cuadraSinCambios)
    }

    // MARK: - Nombres

    @Test(arguments: [
        ("Netflix", "NETFLIX.COM", true),
        ("Café Tambo", "TAMBO+ MIRAFLORES", true),
        ("Wong", "WONG", true),
        ("Netflix", "NFLX DIGITAL", false),
        ("Pan", "PANADERIA", false),
        ("", "WONG", false),
    ])
    func nombres(_ a: String, _ b: String, _ casan: Bool) {
        #expect(ConciliadorMotor.nombresCasan(a, b) == casan)
    }
}
