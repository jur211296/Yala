//
//  VentaCuotasLogicTests.swift
//  YalaTests
//
//  Ventas en cuotas 2.4: los criterios del ticket que se deciden en la lógica pura (`VentaCuotasLogic`,
//  `VentasEnFicha`, `VentasEnFlujo`, `GroupSettlementReminderService.planVentas`). Datos del ticket: «iPhone 13 de
//  128 GB» a Diego, S/ 1,800.00 en 6 cuotas, el 15 de cada mes desde el 15 oct 2026; hoy, 10 dic 2026. Calendario de
//  Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@Suite("Ventas en cuotas 2.4 · lógica")
@MainActor
struct VentaCuotasLogicTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)) ?? .distantPast
    }

    private var hoy: Date { date(2026, 12, 10, 12) }

    private let diego = "zona-diego"
    private let carla = "zona-carla"

    private func venta(_ titulo: String = "iPhone 13 de 128 GB", total: Double = 1_800, cuotas: Int = 6,
                       primera: Date? = nil, cobrado: Double = 0, modo: VentaCuotasLogic.Modo = .ingreso,
                       persona: String? = nil, id: UUID = UUID()) -> VentaCuotasLogic.Venta {
        VentaCuotasLogic.Venta(id: id, titulo: titulo, moneda: "PEN", total: total, cuotas: cuotas,
                               primera: primera ?? date(2026, 10, 15), cobrado: cobrado, modo: modo,
                               personaZoneID: persona)
    }

    /// Las tres ventas del ejemplo de los criterios 8 y 10.
    private var iphone: VentaCuotasLogic.Venta { venta(cobrado: 600, persona: diego) }
    /// Bicicleta de S/ 1,200.00 en 4 cuotas el día 5, con la 1 cobrada: la 2 vence el 5 dic.
    private var bicicleta: VentaCuotasLogic.Venta {
        venta("Bicicleta", total: 1_200, cuotas: 4, primera: date(2026, 11, 5), cobrado: 300)
    }
    /// Celular de Carla: S/ 900.00 en 5 cuotas de 180, el 20; la 3 (20 nov) con 100 cobrados, la 4 el 20 dic.
    private var celular: VentaCuotasLogic.Venta {
        venta("Celular", total: 900, cuotas: 5, primera: date(2026, 9, 20), cobrado: 460, persona: carla)
    }

    // MARK: - Criterio 1

    @Test("1 · La cuota es 300.00 y hay seis cobros planificados del 15 oct al 15 mar")
    func criterio1_seisCuotasDe300() {
        #expect(VentaCuotasLogic.montos(total: 1_800, cuotas: 6) == Array(repeating: 300, count: 6))
        let cuotas = VentaCuotasLogic.calendario(venta(), hoy: hoy, calendar: calendar)
        #expect(cuotas.map(\.fecha) == [date(2026, 10, 15), date(2026, 11, 15), date(2026, 12, 15),
                                        date(2027, 1, 15), date(2027, 2, 15), date(2027, 3, 15)])
        #expect(cuotas.allSatisfy { $0.monto == 300 })
    }

    // MARK: - Criterio 2

    @Test("2 · Con la 1 y la 2 cobradas: «3 de 6 · 15 dic · faltan 1,200.00» y la barra al 33 %")
    func criterio2_avanceConDosCobradas() {
        let v = venta(cobrado: 600)
        #expect(VentaCuotasLogic.avance(v, hoy: hoy, calendar: calendar)
                == .enCurso(numero: 3, fecha: date(2026, 12, 15), faltan: 1_200, atrasada: false))
        #expect(abs(VentaCuotasLogic.fraccionCobrada(v) - 1.0 / 3.0) < 0.0001)
    }

    // MARK: - Criterio 4

    @Test("4 · «Una parte» de 150 en la cuota 3: «150.00 de 300.00», sigue el 15 dic con 150 y faltan 1,050.00")
    func criterio4_unaParte() {
        let v = venta(cobrado: 750)
        let tercera = VentaCuotasLogic.calendario(v, hoy: hoy, calendar: calendar)[2]
        #expect(tercera.estado == .porCobrar(cobrado: 150))
        #expect(tercera.falta == 150)
        #expect(VentaCuotasLogic.faltan(v) == 1_050)
        #expect(VentaCuotasLogic.pendiente(v, calendar: calendar)
                == .init(proxima: date(2026, 12, 15), monto: 150, activa: true,
                         ultimaCobrada: date(2026, 11, 15)))
    }

    // MARK: - Criterio 5

    @Test("5 · 1,000.00 en 3 cuotas da 333.33, 333.33 y 333.34")
    func criterio5_residuoEnLaUltima() {
        #expect(VentaCuotasLogic.montos(total: 1_000, cuotas: 3) == [333.33, 333.33, 333.34])
        let v = venta(total: 1_000, cuotas: 3, cobrado: 666.66)
        #expect(VentaCuotasLogic.faltan(v) == 333.34)
    }

    // MARK: - Criterio 7

    @Test("7 · La cuota 2 de la bicicleta dice «Atrasada · 5 días», sigue en el mes de hoy y no se marca sola")
    func criterio7_atrasada() {
        let cuotas = VentaCuotasLogic.calendario(bicicleta, hoy: hoy, calendar: calendar)
        #expect(cuotas[0].estado == .cobrada)
        #expect(cuotas[1].estado == .atrasada(dias: 5, cobrado: 0))
        let diciembre = VentaCuotasLogic.lineasDelMes([bicicleta], mes: hoy, hoy: hoy, calendar: calendar)
        #expect(diciembre.map(\.numero) == [2], "la atrasada se queda en el mes de hoy; la 3 vence en enero")
        #expect(diciembre.first?.atrasada == true)
        let noviembre = VentaCuotasLogic.lineasDelMes([bicicleta], mes: date(2026, 11, 20), hoy: hoy,
                                                       calendar: calendar)
        #expect(noviembre.isEmpty, "un mes pasado no recibe nada pendiente")
        #expect(VentaCuotasLogic.pendiente(bicicleta, calendar: calendar).proxima == date(2026, 12, 5),
                "Yala no la da por cobrada: el pago planificado sigue en la cuota 2")
    }

    @Test("7 · En el Flujo de caja la cuota atrasada se espera hoy, no en su fecha pasada")
    func criterio7_flujoLaEsperaHoy() {
        let inicio = date(2026, 12, 1)
        let fin = date(2026, 12, 31, 23, 59)
        let ocurrencias = VentasEnFlujo.ocurrencias([bicicleta], divisa: "PEN", converter: Identidad(), hoy: hoy,
                                                    desde: inicio, hasta: fin, calendar: calendar)
        #expect(ocurrencias.count == 1)
        #expect(ocurrencias.first?.day == calendar.startOfDay(for: hoy))
        #expect(ocurrencias.first?.flow.income == 300)
        #expect(ocurrencias.first?.flow.expense == 0)
    }

    // MARK: - Criterio 8

    @Test("8 · «Te pagan en dic» es 860.00, con 380.00 atrasados")
    func criterio8_tePaganEnElMes() {
        let mes = VentaCuotasLogic.porCobrarDelMes([iphone, bicicleta, celular], hoy: hoy, calendar: calendar)
        #expect(mes["PEN"] == .init(total: 860, atrasado: 380))
    }

    @Test("7 · Lo que falta de una cuota de un mes anterior se queda en el mes de hoy, con su atraso")
    func criterio7_atrasadaDeUnMesAnterior() {
        let diciembre = VentaCuotasLogic.lineasDelMes([celular], mes: hoy, hoy: hoy, calendar: calendar)
        #expect(diciembre.map(\.numero) == [3, 4], "la 3 venció el 20 nov y le faltan 80")
        #expect(diciembre.first?.falta == 80)
        #expect(diciembre.first?.atrasada == true)
        #expect(diciembre.last?.atrasada == false)
    }

    // MARK: - Criterio 9

    @Test("9 · Ficha de Diego: préstamo 350 + gasto 42.50 + venta 1,200 = «Te debe 1,592.50»")
    func criterio9_fichaSumaLaVenta() {
        let netoSinVenta = ["PEN": 39_250]
        let ventas = VentaCuotasLogic.faltaDePersona([iphone, celular], zoneID: diego)
        #expect(ventas == ["PEN": 1_200])
        let neto = VentasEnFicha.netoConVentas(netoSinVenta, ventas: ventas)
        #expect(neto == ["PEN": 159_250])
        let hero = VentasEnFicha.hero(neto: neto)
        #expect(hero.owedToMe.map(\.amount) == [1_592.50])
        #expect(hero.iOwe.isEmpty)
    }

    @Test("9 · Si la ficha debía, la venta lo compensa al céntimo")
    func criterio9_compensa() {
        let neto = VentasEnFicha.netoConVentas(["PEN": -120_000], ventas: ["PEN": 1_200])
        #expect(neto.isEmpty, "saldada: no queda ni un céntimo")
        #expect(VentasEnFicha.hero(neto: neto).isSettled)
    }

    // MARK: - Criterio 10

    @Test("10 · «Te deben por ventas» es 2,540.00 con las tres ventas del ejemplo")
    func criterio10_teDebenPorVentas() {
        #expect(VentaCuotasLogic.teDebenPorVentas([iphone, bicicleta, celular]) == ["PEN": 2_540])
    }

    // MARK: - Criterio 11

    @Test("11 · Una venta sin persona no sale en ninguna ficha y cuenta igual en lo demás")
    func criterio11_sinPersona() {
        #expect(VentaCuotasLogic.faltaDePersona([bicicleta], zoneID: diego).isEmpty)
        #expect(VentaCuotasLogic.faltaDePersona([bicicleta], zoneID: carla).isEmpty)
        #expect(VentaCuotasLogic.teDebenPorVentas([bicicleta]) == ["PEN": 900])
        #expect(VentaCuotasLogic.porCobrarDelMes([bicicleta], hoy: hoy, calendar: calendar)["PEN"]?.total == 300)
    }

    // MARK: - Criterio 12

    @Test("12 · El aviso sale el día de la cuota a las 9:00, no antes, y no si ya está cobrada")
    func criterio12_avisoALas9() {
        let tercera = VentaCuotasLogic.calendario(venta(cobrado: 600), hoy: hoy, calendar: calendar)[2]
        #expect(VentaCuotasLogic.momentoDelAviso(tercera, ahora: hoy, calendar: calendar) == date(2026, 12, 15, 9))
        #expect(VentaCuotasLogic.momentoDelAviso(tercera, ahora: date(2026, 12, 15, 9, 1), calendar: calendar) == nil,
                "la hora ya pasó")
        let cobrada = VentaCuotasLogic.calendario(venta(cobrado: 900), hoy: hoy, calendar: calendar)[2]
        #expect(VentaCuotasLogic.momentoDelAviso(cobrada, ahora: hoy, calendar: calendar) == nil)
    }

    @Test("12 · El plan de avisos programa la próxima cuota de quien lo pidió y retira la de quien no")
    func criterio12_planDeAvisos() {
        let conAviso = venta(cobrado: 600)
        let sinAviso = venta("Bicicleta", total: 1_200, cuotas: 4, primera: date(2026, 12, 20))
        let plan = GroupSettlementReminderService.planVentas(
            [conAviso, sinAviso], avisa: { $0 == conAviso.id }, ahora: hoy, calendar: calendar) { _, _ in
            (titulo: "t", cuerpo: "c")
        }
        #expect(plan.programar.count == 1)
        #expect(plan.programar.first?.fecha == date(2026, 12, 15, 9))
        #expect(!plan.retirar.isEmpty, "lo de la venta sin aviso se retira")
    }

    // MARK: - Criterio 13

    @Test("13 · La última cuota cobrada termina la venta y la saca de Planificados y del Flujo")
    func criterio13_terminada() {
        let v = venta(cobrado: 1_800)
        #expect(VentaCuotasLogic.avance(v, hoy: hoy, calendar: calendar) == .terminada)
        #expect(VentaCuotasLogic.pendiente(v, calendar: calendar).activa == false)
        #expect(VentaCuotasLogic.lineasDelMes([v], mes: date(2027, 3, 1), hoy: hoy, calendar: calendar).isEmpty)
        #expect(VentasEnFlujo.ocurrencias([v], divisa: "PEN", converter: Identidad(), hoy: hoy,
                                          desde: date(2026, 12, 1), hasta: date(2027, 6, 30),
                                          calendar: calendar).isEmpty)
        #expect(VentaCuotasLogic.teDebenPorVentas([v]).isEmpty)
    }

    // MARK: - Criterio 15

    @Test("15 · Una cuota del día 1 a medianoche no cuenta en dos meses")
    func criterio15_dia1AMedianoche() {
        let v = venta("Consola", total: 600, cuotas: 2, primera: date(2027, 1, 1))
        #expect(VentaCuotasLogic.porCobrarDelMes([v], hoy: hoy, calendar: calendar).isEmpty,
                "la del 1 ene a las 00:00 no es de diciembre")
        #expect(VentaCuotasLogic.lineasDelMes([v], mes: hoy, hoy: hoy, calendar: calendar).isEmpty)
        let enero = VentaCuotasLogic.lineasDelMes([v], mes: date(2027, 1, 15), hoy: hoy, calendar: calendar)
        #expect(enero.map(\.numero) == [1])
        let diciembre = VentasEnFlujo.ocurrencias(
            [v], divisa: "PEN", converter: Identidad(), hoy: hoy, desde: date(2026, 12, 1),
            hasta: PrestamosLogic.finDelMes(hoy, calendar: calendar), calendar: calendar)
        #expect(diciembre.isEmpty)
    }

    // MARK: - Modo

    @Test("Un valor desconocido de «cuenta como» se lee como ingreso")
    func modo_desconocidoEsIngreso() {
        #expect(VentaCuotasLogic.Modo(raw: nil) == .ingreso)
        #expect(VentaCuotasLogic.Modo(raw: "loquesea") == .ingreso)
        #expect(VentaCuotasLogic.Modo(raw: "repayment") == .devolucion)
    }

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }
}
