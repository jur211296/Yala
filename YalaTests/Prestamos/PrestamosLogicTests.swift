//
//  PrestamosLogicTests.swift
//  YalaTests
//
//  Préstamos con personas (2.4, A1). La lógica pura: reparto de abonos, desglose del saldo, aviso a las 9:00 y líneas
//  del flujo de caja. Los criterios del ticket `2026-12-07-maquetas-prestamos-personas-2-4` van citados por número.
//

import Foundation
import Testing

@testable import Yala

@Suite("Préstamos con personas · lógica")
struct PrestamosLogicTests {

    private let lima: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return c
    }()

    private func dia(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        lima.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)) ?? .distantPast
    }

    private func pago(_ deMi: Bool, _ soles: Double, _ fecha: Date, prestamo: Bool = false, acordada: Date? = nil,
                      recordarme: Bool = false, id: UUID = UUID()) -> PrestamosLogic.Pago {
        PrestamosLogic.Pago(
            id: id, deMi: deMi, montoCentimos: PrestamosLogic.centimos(soles), divisa: "PEN", fecha: fecha,
            esPrestamo: prestamo, fechaAcordada: acordada, recordarme: recordarme, nota: nil)
    }

    // MARK: Criterio 2: un abono parcial

    @Test("Le presté 500 y abonó 150: le quedan 350 y la barra va al 30 %")
    func abonoParcial() {
        let pagos = [pago(true, 500, dia(2026, 11, 14), prestamo: true), pago(false, 150, dia(2026, 11, 30))]
        let prestamos = PrestamosLogic.prestamos(pagos)
        #expect(prestamos.count == 1)
        let p = prestamos[0]
        #expect(p.sentido == .lePreste)
        #expect(p.abonadoCentimos == 15_000)
        #expect(p.pendienteCentimos == 35_000)
        #expect(abs(p.fraccionAbonada - 0.3) < 0.0001)
        #expect(p.pendienteConSigno == 35_000)
    }

    // MARK: Criterio 3: el desglose cuadra al céntimo

    @Test("Con 42.50 de un gasto sin grupo, te debe 392.50 y las líneas suman eso")
    func desgloseCuadra() {
        let pagos = [pago(true, 500, dia(2026, 11, 14), prestamo: true), pago(false, 150, dia(2026, 11, 30))]
        let prestamos = PrestamosLogic.prestamos(pagos)
        let neto = 35_000 + 4_250
        let lineas = PrestamosLogic.desglose(netoCentimos: neto, divisa: "PEN", prestamos: prestamos)
        #expect(lineas.count == 2)
        #expect(lineas.reduce(0) { $0 + $1.centimos } == neto)
        #expect(lineas.first?.centimos == 35_000)
        #expect(lineas.last?.tipo == .resto)
        #expect(lineas.last?.centimos == 4_250)
    }

    @Test("Sin préstamos abiertos no hay desglose")
    func sinPrestamoSinDesglose() {
        #expect(PrestamosLogic.desglose(netoCentimos: 4_250, divisa: "PEN", prestamos: []).isEmpty)
    }

    // MARK: Criterio 4: «Todo» deja a mano

    @Test("Un abono por todo lo pendiente liquida el préstamo y ya no sale en el desglose")
    func abonoTotal() {
        let pagos = [
            pago(true, 500, dia(2026, 11, 14), prestamo: true),
            pago(false, 150, dia(2026, 11, 30)),
            pago(false, 350, dia(2026, 12, 2)),
        ]
        let prestamos = PrestamosLogic.prestamos(pagos)
        #expect(prestamos.first?.estaLiquidado == true)
        #expect(!PrestamosLogic.tienePrestamoAbierto(prestamos))
        #expect(PrestamosLogic.desglose(netoCentimos: 0, divisa: "PEN", prestamos: prestamos).isEmpty)
    }

    // MARK: Criterio 5: «Me prestó» invierte los signos

    @Test("Me prestó 300 y le devolví 100: le debo 200, con signo negativo")
    func mePresto() {
        let pagos = [pago(false, 300, dia(2026, 11, 1), prestamo: true), pago(true, 100, dia(2026, 11, 20))]
        let p = PrestamosLogic.prestamos(pagos)[0]
        #expect(p.sentido == .mePresto)
        #expect(p.pendienteCentimos == 20_000)
        #expect(p.pendienteConSigno == -20_000)
    }

    // MARK: Reparto: del más viejo al más nuevo, y lo anterior no cuenta

    @Test("Un abono paga primero el préstamo más viejo y el sobrante pasa al siguiente")
    func fifo() {
        let viejo = UUID(), nuevo = UUID()
        let pagos = [
            pago(true, 100, dia(2026, 10, 1), prestamo: true, id: viejo),
            pago(true, 200, dia(2026, 10, 5), prestamo: true, id: nuevo),
            pago(false, 150, dia(2026, 10, 10)),
        ]
        let prestamos = PrestamosLogic.prestamos(pagos)
        #expect(prestamos.first { $0.id == viejo }?.pendienteCentimos == 0)
        #expect(prestamos.first { $0.id == nuevo }?.pendienteCentimos == 15_000)
    }

    @Test("Un pago de la persona ANTERIOR al préstamo no lo abona: pagaba otra cosa")
    func pagoAnteriorNoAbona() {
        let pagos = [pago(false, 150, dia(2026, 11, 1)), pago(true, 500, dia(2026, 11, 14), prestamo: true)]
        #expect(PrestamosLogic.prestamos(pagos).first?.abonadoCentimos == 0)
    }

    @Test("Un pago tuyo a la persona no abona un préstamo que le hiciste")
    func mismoSentidoNoAbona() {
        let pagos = [pago(true, 500, dia(2026, 11, 14), prestamo: true), pago(true, 100, dia(2026, 11, 20))]
        #expect(PrestamosLogic.prestamos(pagos).first?.pendienteCentimos == 50_000)
    }

    @Test("Un abono en otra divisa no toca el préstamo")
    func otraDivisa() {
        var usd = pago(false, 100, dia(2026, 11, 20))
        usd = PrestamosLogic.Pago(id: usd.id, deMi: false, montoCentimos: usd.montoCentimos, divisa: "USD",
                                  fecha: usd.fecha, esPrestamo: false, fechaAcordada: nil, recordarme: false, nota: nil)
        let pagos = [pago(true, 500, dia(2026, 11, 14), prestamo: true), usd]
        #expect(PrestamosLogic.prestamos(pagos).first?.pendienteCentimos == 50_000)
    }

    // MARK: Criterio 6: el aviso a las 9:00 del día acordado, y solo así

    @Test("El aviso es a las 9:00 del día acordado: a las 8:59 no, a las 9:00 sí")
    func avisoNueve() {
        let acordada = dia(2026, 12, 15, 0, 0)
        let pagos = [pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada, recordarme: true)]
        let p = PrestamosLogic.prestamos(pagos)[0]
        #expect(PrestamosLogic.momentoDelAviso(p, calendar: lima) == dia(2026, 12, 15, 9, 0))
        #expect(!PrestamosLogic.avisoVencido(p, ahora: dia(2026, 12, 15, 8, 59), calendar: lima))
        #expect(PrestamosLogic.avisoVencido(p, ahora: dia(2026, 12, 15, 9, 0), calendar: lima))
    }

    @Test("Sin fecha, sin «Recordármelo», liquidado o «Me prestó»: no hay aviso")
    func sinAviso() {
        let acordada = dia(2026, 12, 15)
        let sinFecha = PrestamosLogic.prestamos([pago(true, 500, dia(2026, 11, 14), prestamo: true, recordarme: true)])
        let apagado = PrestamosLogic.prestamos([pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada)])
        let liquidado = PrestamosLogic.prestamos([
            pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada, recordarme: true),
            pago(false, 500, dia(2026, 11, 20)),
        ])
        let alReves = PrestamosLogic.prestamos([
            pago(false, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada, recordarme: true)])
        for p in sinFecha + apagado + liquidado + alReves {
            #expect(PrestamosLogic.momentoDelAviso(p, calendar: lima) == nil)
        }
    }

    // MARK: Criterio 7 y 10: el flujo de caja

    @Test("El flujo lo pone en su fecha acordada y lo quita al saldar")
    func flujo() {
        let acordada = dia(2026, 12, 15)
        let abierto = PrestamosLogic.prestamos([pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada)])
        let lineas = PrestamosLogic.lineasFlujo(persona: "Diego", prestamos: abierto, ahora: dia(2026, 12, 1),
                                                calendar: lima)
        #expect(lineas.count == 1)
        #expect(lineas[0].fecha == acordada)
        #expect(lineas[0].centimos == 50_000)
        #expect(PrestamosLogic.sumaQueCuenta(lineas, divisa: "PEN") == 50_000)

        let saldado = PrestamosLogic.prestamos([
            pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada), pago(false, 500, dia(2026, 12, 2))])
        #expect(PrestamosLogic.lineasFlujo(persona: "Diego", prestamos: saldado, ahora: dia(2026, 12, 3),
                                           calendar: lima).isEmpty)
    }

    @Test("Sin fecha va al final del mes en gris y no suma al «te queda»")
    func flujoSinFecha() {
        let abierto = PrestamosLogic.prestamos([pago(false, 200, dia(2026, 11, 14), prestamo: true)])
        let lineas = PrestamosLogic.lineasFlujo(persona: "mamá", prestamos: abierto, ahora: dia(2026, 12, 3),
                                                calendar: lima)
        #expect(lineas.first?.sinFecha == true)
        #expect(lineas.first?.fecha == dia(2026, 12, 31, 23, 59).addingTimeInterval(59))
        #expect(PrestamosLogic.sumaQueCuenta(lineas, divisa: "PEN") == 0)
    }

    @Test("El día 1 a medianoche cuenta solo en su mes, no también en el anterior")
    func diaUnoAMedianoche() {
        let acordada = dia(2027, 1, 1, 0, 0)
        let abierto = PrestamosLogic.prestamos([pago(true, 500, dia(2026, 11, 14), prestamo: true, acordada: acordada)])
        let lineas = PrestamosLogic.lineasFlujo(persona: "Diego", prestamos: abierto, ahora: dia(2026, 12, 3),
                                                calendar: lima)
        #expect(PrestamosLogic.lineasDelMes(lineas, mes: dia(2026, 12, 15), calendar: lima).isEmpty)
        #expect(PrestamosLogic.lineasDelMes(lineas, mes: dia(2027, 1, 15), calendar: lima).count == 1)
    }

    // MARK: Montos

    @Test("Leer un monto: punto o coma decimal, miles, y nada que no sea positivo")
    func leerMonto() {
        #expect(PrestamoMonto.leer("500") == 500)
        #expect(PrestamoMonto.leer("1.234,50") == 1_234.5)
        #expect(PrestamoMonto.leer("1,234.50") == 1_234.5)
        #expect(PrestamoMonto.leer("42,5") == 42.5)
        #expect(PrestamoMonto.leer("0") == nil)
        #expect(PrestamoMonto.leer("abc") == nil)
        #expect(PrestamoMonto.leer("-3") == nil)
    }
}
