//
//  MetasEnFlujoTests.swift
//  YalaTests
//
//  «Para metas» en el Flujo de caja (Metas 2.4, `metas_flujo: A`): cuánto apartan las metas en un mes, lo que queda
//  después y qué metas llegan ese mes. Resta solo en la línea: el neto del mes no se toca.
//

import Foundation
import Testing

@testable import Yala

@Suite("Metas 2.4 · «Para metas» en el Flujo de caja")
struct MetasEnFlujoTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private let ahorros = UUID(uuidString: "00000000-0000-0000-0000-00000000E001")!
    private let dolares = UUID(uuidString: "00000000-0000-0000-0000-00000000E002")!
    private let viajeID = UUID(uuidString: "00000000-0000-0000-0000-00000000F001")!
    private let fondoID = UUID(uuidString: "00000000-0000-0000-0000-00000000F002")!

    private func meta(_ id: UUID, mensual: Int64, cuenta: UUID, nombre: String, divisa: String = "PEN",
                      cumplida: Bool = false, llegas: MetasCalculo.Mes? = nil) -> MetasEnFlujo.Meta {
        MetasEnFlujo.Meta(
            calculo: MetasCalculo.Meta(id: id, objetivo: 1_200_000, montoMensual: mensual, cuentas: [cuenta],
                                       creada: date(2026, 1, 1, 0)),
            nombre: nombre, divisa: divisa, cumplida: cumplida, llegas: llegas
        )
    }

    private func calcular(_ metas: [MetasEnFlujo.Meta], mes: Date, neto: Double = 4_000,
                          convertir: @escaping (Double, String) -> MetasEnFlujo.Conversion = { valor, _ in
                              MetasEnFlujo.Conversion(valor: valor, exacta: true)
                          }) -> MetasEnFlujo.Mes? {
        let estado = MetasCalculo.estado(metas: metas.map(\.calculo), entradas: [], calendar: calendar)
        return MetasEnFlujo.mes(mes, neto: neto, metas: metas, estado: estado, divisa: "PEN", convertir: convertir,
                                hoy: date(2026, 12, 9), calendar: calendar)
    }

    @Test func elMesQueViene_sumaLosAportesFijos_yRestaDelNeto() throws {
        let resultado = try #require(calcular([
            meta(fondoID, mensual: 50_000, cuenta: ahorros, nombre: "Fondo de emergencia"),
            meta(viajeID, mensual: 30_000, cuenta: ahorros, nombre: "Viaje a Cusco"),
        ], mes: date(2027, 1, 15)))
        #expect(resultado.paraMetas == 800)
        #expect(resultado.despues == 3_200)
        #expect(!resultado.aproximado)
    }

    @Test func unaMetaCumplida_dejaDeApartar_ySinOtrasNoHayLinea() {
        let resultado = calcular(
            [meta(fondoID, mensual: 50_000, cuenta: ahorros, nombre: "Fondo", cumplida: true)], mes: date(2027, 1, 15)
        )
        #expect(resultado == nil)
    }

    @Test func sinMetas_noHayLinea() {
        #expect(calcular([], mes: date(2027, 1, 15)) == nil)
    }

    /// USD → PEN a 3,75, con la tasa exacta o con una vieja.
    private func dolaresASoles(exacta: Bool) -> (Double, String) -> MetasEnFlujo.Conversion {
        { valor, desde in MetasEnFlujo.Conversion(valor: desde == "USD" ? valor * 3.75 : valor, exacta: exacta) }
    }

    @Test func unaMetaEnOtraDivisa_conTasaVieja_seConvierte_yQuedaMarcadaComoAproximada() throws {
        let resultado = try #require(calcular(
            [meta(viajeID, mensual: 10_000, cuenta: dolares, nombre: "Viaje", divisa: "USD")],
            mes: date(2027, 1, 15), convertir: dolaresASoles(exacta: false)
        ))
        #expect(resultado.paraMetas == 375)
        #expect(resultado.aproximado)
    }

    /// La marca es del número que se pinta (`currency-fx.md`): convertir no basta, pesa lo dudoso sobre lo mostrado.
    @Test func conLaTasaExacta_loConvertidoNoMarca() throws {
        let resultado = try #require(calcular(
            [meta(viajeID, mensual: 10_000, cuenta: dolares, nombre: "Viaje", divisa: "USD")],
            mes: date(2027, 1, 15), convertir: dolaresASoles(exacta: true)
        ))
        #expect(resultado.paraMetas == 375)
        #expect(!resultado.aproximado)
        #expect(!resultado.despuesAproximado)
    }

    /// S/ 2.000 en soles y $5 con tasa vieja: lo dudoso es el 0,9 % de «Para metas» (no marca), pero con un neto de
    /// 2.030 lo que queda es 11,25 y ahí lo dudoso pesa más que la cifra (marca). Un denominador por número.
    @Test func poquitoDudoso_noMarcaParaMetas_peroSiLoQueQuedaCuandoEsPequeno() throws {
        let metas = [
            meta(fondoID, mensual: 200_000, cuenta: ahorros, nombre: "Fondo"),
            meta(viajeID, mensual: 500, cuenta: dolares, nombre: "Viaje", divisa: "USD"),
        ]
        let justo = try #require(calcular(metas, mes: date(2027, 1, 15), neto: 2_030,
                                          convertir: dolaresASoles(exacta: false)))
        #expect(justo.paraMetas == 2_018.75)
        #expect(!justo.aproximado)
        #expect(justo.despuesAproximado)

        let holgado = try #require(calcular(metas, mes: date(2027, 1, 15), neto: 6_000,
                                            convertir: dolaresASoles(exacta: false)))
        #expect(!holgado.aproximado)
        #expect(!holgado.despuesAproximado)
    }

    @Test func elMesEnQueLlega_laNombra() throws {
        let abril = MetasCalculo.Mes(anio: 2027, mes: 4)
        let resultado = try #require(calcular([
            meta(viajeID, mensual: 30_000, cuenta: ahorros, nombre: "Viaje a Cusco", llegas: abril),
            meta(fondoID, mensual: 50_000, cuenta: ahorros, nombre: "Fondo", llegas: MetasCalculo.Mes(anio: 2027, mes: 9)),
        ], mes: date(2027, 4, 1, 0)))
        #expect(resultado.llegan == ["Viaje a Cusco"])
    }

    /// El ingreso o la fecha del día 1 a medianoche es del mes que empieza, no del anterior (criterio 12).
    @Test func elDia1AMedianoche_esDelMesQueEmpieza() throws {
        let abril = MetasCalculo.Mes(anio: 2027, mes: 4)
        let marzo = calcular(
            [meta(viajeID, mensual: 30_000, cuenta: ahorros, nombre: "Viaje", llegas: abril)],
            mes: date(2027, 3, 31, 23)
        )
        #expect(marzo?.llegan == [])
        let abrilMedianoche = try #require(calcular(
            [meta(viajeID, mensual: 30_000, cuenta: ahorros, nombre: "Viaje", llegas: abril)],
            mes: date(2027, 4, 1, 0)
        ))
        #expect(abrilMedianoche.llegan == ["Viaje"])
    }
}
