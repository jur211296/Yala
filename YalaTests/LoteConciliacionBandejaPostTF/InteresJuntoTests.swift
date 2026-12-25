//
//  InteresJuntoTests.swift
//  YalaTests
//
//  Una sola fila «INTERESES» del banco para varias compras, con alguna ya en cuotas en Yala: su interés se cuenta una vez y los
//  dos saldos cuadran (card YAL-742). Datos inventados.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct InteresJuntoTests {

    private typealias Motor = ConciliadorMotor

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func dia(_ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: h)) ?? .distantPast
    }

    /// La compra que ya está en cuotas: S/ 1,500 en 12, por la 3.
    private static let terminos = CompraEnCuotasLogic.Terminos(monto: 1_500, cuotas: 12, tea: 0.3, primerPago: dia(10, 10))
    private static let tercera = terminos.plan?.filas[2] ?? CuotasCalculo.Fila(numero: 3, interes: 0, capital: 0, cuota: 0, saldo: 0)
    private static let cocina = Motor.RegistroYala(id: "cocina", fecha: dia(9, 14, 12), monto: -1_500, nombre: "Cocinas Andes",
                                                   cuotas: terminos)
    /// Lo que Yala apuntó de esa cuota el día del corte.
    private static func interesEnYala(_ nombre: String = "Tecnología") -> Motor.RegistroYala {
        .init(id: "i3", fecha: dia(11, 20), monto: -tercera.interes, nombre: nombre, interesDe: .init(compra: "cocina", numero: 3))
    }

    /// La que falta: S/ 2,400 en 12, por la 2.
    private static let interesQueFalta = 51.74
    private static let laptop: Motor.FilaBanco = {
        let leida = VisionInstallment(merchant: "ELECTRO SOL", originalAmount: 2_400, current: 2, total: 12, principal: 175,
                                      interest: interesQueFalta, monthlyAmount: 175 + interesQueFalta)
        return .init(id: 0, fecha: dia(11, 20), monto: -175, nombre: "ELECTRO SOL", crudo: "ELECTRO SOL", moneda: "PEN",
                     cuota: ConciliadorTarjeta.cuotaDelBanco(leida, fechaCompra: dia(10, 2, 12)))
    }()
    /// La cuota de la cocina por su capital, como la lista el banco entre los movimientos.
    private static let cuotaDeLaCocina = Motor.FilaBanco(id: 1, fecha: dia(11, 20), monto: -tercera.capital,
                                                         nombre: "COCINAS ANDES CUOTA 03/12", crudo: "COCINAS ANDES CUOTA 03/12",
                                                         moneda: "PEN")
    private static func intereses(_ monto: Double, _ crudo: String = "INTERESES") -> Motor.FilaBanco {
        .init(id: 2, fecha: dia(11, 20), monto: -monto, nombre: crudo, crudo: crudo, moneda: "PEN")
    }

    private static func conciliar(_ banco: [Motor.FilaBanco], _ yala: [Motor.RegistroYala]) -> Motor.Resultado {
        Motor.conciliar(banco: banco, yala: yala,
                        mes: ConciliadorTarjeta.periodo(que: dia(11, 1), statementDay: 20, paymentDay: 10, calendar: calendario),
                        monedaCuenta: "PEN", saldoInicial: -1_500, cuotasAnteriores: [cocina], pagoDelPeriodo: dia(12, 10),
                        contexto: .init(propone: true), calendar: calendario)
    }

    /// Cuadra registrando todo lo que falta, con esas compras completas.
    private static func cuadra(_ r: Motor.Resultado, completas: Set<Int>) -> Bool {
        let final = Motor.saldoFinal(r, faltasMarcadas: Set(r.faltan.map(\.id)), montosCorregidos: Set(r.montoDistinto.map(\.banco.id)),
                                     soloMovidos: [], comprasCompletas: completas)
        return Motor.cuadra(final, Motor.saldoBanco(r, comprasCompletas: completas))
    }

    // Mutante: no contar las registradas → la fila entera se registra además de los 51.74 de la compra nueva.
    // El segundo nombre hace que el motor confunda la fila junta con el interés que apuntó Yala («monto distinto»).
    @Test("Con la compra que falta completa, la fila junta desaparece y el interés que Yala ya apuntó no queda suelto",
          arguments: ["Tecnología", "Intereses de la cocina"])
    func unaRegistradaYUnaCompleta(nombre: String) {
        let r = Self.conciliar([Self.laptop, Self.cuotaDeLaCocina, Self.intereses(Self.interesQueFalta + Self.tercera.interes)],
                               [Self.interesEnYala(nombre)])
        #expect(r.cuotasRegistradas.map(\.banco.id) == [1])
        let limpio = Motor.sinInteresesIncluidos(r, comprasCompletas: [0])
        #expect(limpio.faltan.map(\.id) == [0])
        #expect(limpio.soloEnYala.isEmpty && limpio.montoDistinto.isEmpty)
        #expect(Self.cuadra(limpio, completas: [0]))
    }

    @Test("Con «Solo esta cuota», de la fila junta queda solo el interés de esa cuota")
    func unaRegistradaYSoloLaCuota() {
        let r = Self.conciliar([Self.laptop, Self.cuotaDeLaCocina, Self.intereses(Self.interesQueFalta + Self.tercera.interes)],
                               [Self.interesEnYala()])
        let limpio = Motor.sinInteresesIncluidos(r, comprasCompletas: [])
        #expect(limpio.faltan.map(\.id) == [0, 2])
        #expect(abs((limpio.faltan.last?.monto ?? 0) + Self.interesQueFalta) < 0.005)
        #expect(limpio.soloEnYala.isEmpty)
        #expect(Self.cuadra(limpio, completas: []))
    }

    // Mutante: restar siempre el interés de la registrada → el cobro que Yala no tiene se pierde.
    @Test("Si Yala no apuntó el interés de la registrada, ese cobro sigue faltando")
    func laRegistradaSinInteresApuntado() {
        let r = Self.conciliar([Self.laptop, Self.cuotaDeLaCocina, Self.intereses(Self.interesQueFalta + Self.tercera.interes)], [])
        let limpio = Motor.sinInteresesIncluidos(r, comprasCompletas: [0])
        #expect(abs((limpio.faltan.first { $0.id == 2 }?.monto ?? 0) + Self.tercera.interes) < 0.005)
        #expect(Self.cuadra(limpio, completas: [0]))
    }

    @Test("Si el interés de la registrada va en su propia fila, la de la compra que falta se quita igual")
    func cadaUnoEnSuFila() {
        var suyo = Self.intereses(Self.tercera.interes)
        suyo = .init(id: 3, fecha: suyo.fecha, monto: suyo.monto, nombre: suyo.nombre, crudo: suyo.crudo, moneda: "PEN")
        let r = Self.conciliar([Self.laptop, Self.cuotaDeLaCocina, Self.intereses(Self.interesQueFalta), suyo], [Self.interesEnYala()])
        let limpio = Motor.sinInteresesIncluidos(r, comprasCompletas: [0])
        #expect(limpio.faltan.map(\.id) == [0] && limpio.soloEnYala.isEmpty)
        #expect(Self.cuadra(limpio, completas: [0]))
    }

    @Test("Una fila de otro monto no se toca, tampoco si se llama como el interés que apuntó Yala")
    func otroMonto() {
        let r = Self.conciliar([Self.laptop, Self.cuotaDeLaCocina, Self.intereses(90, "INTERESES MORA")],
                               [Self.interesEnYala("Intereses de la cocina")])
        #expect(Motor.sinInteresesIncluidos(r, comprasCompletas: [0]) == r)
    }
}
