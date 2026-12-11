//
//  MetasCalculoTests.swift
//  YalaTests
//
//  El dinero de las metas de ahorro (Metas 2.4, lote P06): el reparto de lo que entra, lo sin asignar, la cuenta que
//  baja, el interés, el «llegas en» y la línea «Para metas» del Flujo de caja. Todo en céntimos y con fechas fijas en Lima.
//  Cada caso nombra el criterio del ticket que fija.
//

import Foundation
import Testing

@testable import Yala

@Suite("Metas 2.4 · cálculo")
struct MetasCalculoTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    private let ahorros = UUID(uuidString: "00000000-0000-0000-0000-00000000A001")!
    private let dolares = UUID(uuidString: "00000000-0000-0000-0000-00000000A002")!
    private let viajeID = UUID(uuidString: "00000000-0000-0000-0000-00000000B001")!
    private let fondoID = UUID(uuidString: "00000000-0000-0000-0000-00000000B002")!

    private func meta(
        _ id: UUID,
        objetivo: Int64,
        mensual: Int64,
        cuentas: [UUID]? = nil,
        creada: Date? = nil,
        inicial: [UUID: Int64] = [:],
        ajustes: [MetasCalculo.Ajuste] = []
    ) -> MetasCalculo.Meta {
        MetasCalculo.Meta(
            id: id, objetivo: objetivo, montoMensual: mensual, cuentas: cuentas ?? [ahorros],
            creada: creada ?? date(2026, 1, 1, 0), inicial: inicial, ajustes: ajustes
        )
    }

    // MARK: - Criterio 7: lo que entra llena la meta sin otro registro

    @Test func unIngresoALaCuenta_subeLaMeta_porSuMontoDelMes() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1))], calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 30_000)
        #expect(MetasCalculo.sinAsignar(saldo: 200_000, cuenta: ahorros, estado: estado) == 170_000)
    }

    @Test func unIngresoAOtraCuenta_noLlenaLaMeta() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: dolares, monto: 200_000, fecha: date(2026, 3, 1))], calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 0)
    }

    @Test func elMontoEsAlMes_elSegundoIngresoCompletaLoQueFalta_yElTerceroYaNoAparta() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje],
            entradas: [
                .init(cuenta: ahorros, monto: 10_000, fecha: date(2026, 3, 1)),
                .init(cuenta: ahorros, monto: 50_000, fecha: date(2026, 3, 15)),
                .init(cuenta: ahorros, monto: 50_000, fecha: date(2026, 3, 30)),
            ],
            calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 30_000)
        #expect(estado.repartido(meta: viajeID, mes: .init(anio: 2026, mes: 3)) == 30_000)
    }

    @Test func cadaMesVuelveAApartarSuMonto() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje],
            entradas: [
                .init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1)),
                .init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 4, 1)),
            ],
            calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 60_000)
    }

    @Test func siEntraMenosQueLaSuma_reparteEnElOrdenDeLaLista() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let fondo = meta(fondoID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje, fondo], entradas: [.init(cuenta: ahorros, monto: 40_000, fecha: date(2026, 3, 1))],
            calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 30_000)
        #expect(estado.total(meta: fondoID) == 10_000)
        #expect(MetasCalculo.sinAsignar(saldo: 40_000, cuenta: ahorros, estado: estado) == 0)
    }

    @Test func unaMetaCumplida_dejaDeApartar_yNoSePasaDelObjetivo() {
        let viaje = meta(viajeID, objetivo: 50_000, mensual: 30_000, inicial: [ahorros: 40_000])
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1))], calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 50_000)
    }

    @Test func unIngresoAnteriorALaMeta_noLaLlena_porqueYaEstaEnSuApartadoInicial() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000, creada: date(2026, 3, 10), inicial: [ahorros: 100_000])
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 5))], calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 100_000)
    }

    @Test func unaMetaConDosCuentas_seLlenaConLasDos_yRespetaElMontoDelMes() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000, cuentas: [ahorros, dolares])
        let estado = MetasCalculo.estado(
            metas: [viaje],
            entradas: [
                .init(cuenta: ahorros, monto: 20_000, fecha: date(2026, 3, 1)),
                .init(cuenta: dolares, monto: 20_000, fecha: date(2026, 3, 2)),
            ],
            calendar: calendar
        )
        #expect(estado.apartado(meta: viajeID, cuenta: ahorros) == 20_000)
        #expect(estado.apartado(meta: viajeID, cuenta: dolares) == 10_000)
    }

    @Test func unaCuentaEnOtraDivisa_aparta_enLaDivisaDeLaCuenta_hastaElObjetivoConvertido() {
        // Meta en soles, cuenta en dólares a 3.75: le faltan S/ 37.50, que son US$ 10.00.
        let base = meta(viajeID, objetivo: 3_750, mensual: 100_000, cuentas: [dolares])
        let viaje = MetasCalculo.Meta(
            id: base.id, objetivo: base.objetivo, montoMensual: base.montoMensual, cuentas: base.cuentas,
            creada: base.creada, factor: [dolares: 3.75]
        )
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: dolares, monto: 50_000, fecha: date(2026, 3, 1))],
            calendar: calendar
        )
        #expect(estado.apartado(meta: viajeID, cuenta: dolares) == 1_000)
        #expect(estado.total(meta: viajeID, factor: [dolares: 3.75]) == 3_750)
    }

    // MARK: - Criterio 12: el día 1 a medianoche cae en un solo mes

    @Test func unIngresoDelDia1AMedianoche_cuentaSoloEnSuMes() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje],
            entradas: [
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 3, 31, 23, 59, 59)),
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 4, 1, 0, 0, 0)),
            ],
            calendar: calendar
        )
        #expect(estado.repartido(meta: viajeID, mes: .init(anio: 2026, mes: 3)) == 30_000)
        #expect(estado.repartido(meta: viajeID, mes: .init(anio: 2026, mes: 4)) == 30_000)
        #expect(estado.total(meta: viajeID) == 60_000)
    }

    // MARK: - Agregar, Retirar y Usar (criterio 9)

    @Test func usar380_bajaLaMeta380() {
        let viaje = meta(
            viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000],
            ajustes: [.init(tipo: .usar, cuenta: ahorros, monto: -38_000, fecha: date(2026, 3, 5))]
        )
        let estado = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        #expect(estado.total(meta: viajeID) == 62_000)
    }

    @Test func retirar_liberaALoSinAsignar_sinMoverElSaldo() {
        let viaje = meta(
            viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000],
            ajustes: [.init(tipo: .retirar, cuenta: ahorros, monto: -40_000, fecha: date(2026, 3, 5))]
        )
        let estado = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        #expect(MetasCalculo.sinAsignar(saldo: 150_000, cuenta: ahorros, estado: estado) == 90_000)
    }

    @Test func trasUsar_elSiguienteIngresoVuelveALlenarHastaElObjetivo() {
        let viaje = meta(
            viajeID, objetivo: 100_000, mensual: 50_000, inicial: [ahorros: 100_000],
            ajustes: [.init(tipo: .usar, cuenta: ahorros, monto: -30_000, fecha: date(2026, 3, 5))]
        )
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 80_000, fecha: date(2026, 3, 6))], calendar: calendar
        )
        #expect(estado.total(meta: viajeID) == 100_000)
    }

    // MARK: - La cuenta que baja (saldo_baja: A)

    @Test func siLoSinAsignarAlcanza_noPregunta() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000])
        let estado = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        #expect(MetasCalculo.baja(saldo: 100_000, cuenta: ahorros, metas: [viaje], estado: estado) == nil)
    }

    @Test func siLaCuentaQuedaPorDebajo_preguntaCuantoYDeQueMetas() throws {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000])
        let fondo = meta(fondoID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 50_000])
        let estado = MetasCalculo.estado(metas: [viaje, fondo], entradas: [], calendar: calendar)
        let baja = try #require(MetasCalculo.baja(saldo: 120_000, cuenta: ahorros, metas: [viaje, fondo], estado: estado))
        #expect(baja.faltan == 30_000)
        #expect(baja.metas == [viajeID, fondoID])
        #expect(MetasCalculo.descuento(de: fondoID, baja: baja, estado: estado) == 30_000)
    }

    @Test func elDescuento_nuncaEsMasDeLoQueLaMetaTieneEnEsaCuenta() throws {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 10_000])
        let estado = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        let baja = try #require(MetasCalculo.baja(saldo: 0, cuenta: ahorros, metas: [viaje], estado: estado))
        #expect(MetasCalculo.descuento(de: viajeID, baja: baja, estado: estado) == 10_000)
    }

    // MARK: - Interés (criterio 10: proyectar no cambia ningún saldo)

    @Test func treaDel4_5_daUnaTEMDe0_367PorCiento() {
        #expect(abs(MetasCalculo.tasaMensual(trea: 0.045) - 0.0036748) < 0.0000005)
        #expect(MetasCalculo.tasaMensual(trea: 0) == 0)
        #expect(MetasCalculo.tasaMensual(trea: .nan) == 0)
    }

    @Test func elInteresDelMes_esSoloUnNumero_ElSaldoYLasMetasNoCambian() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000])
        let antes = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        let interes = MetasCalculo.interesDelMes(saldo: 1_000_000, trea: 0.045)
        let despues = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        #expect(interes == 3_675)
        #expect(antes == despues)
    }

    @Test func unDepositoAPlazo_usaAnioDe360Dias() {
        // 10,000 a TREA 6 % por 180 días: 10,000 × (1.06^0.5 − 1) = 295.63.
        let interes = MetasCalculo.interesHastaVencer(
            saldo: 1_000_000, trea: 0.06, desde: date(2026, 1, 1), vence: date(2026, 6, 30), calendar: calendar
        )
        #expect(interes == 29_563)
    }

    @Test func elInteresRegistrado_seRepartePorProporcion_yCuadraAlCentimo() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 100_000])
        let fondo = meta(fondoID, objetivo: 600_000, mensual: 0, inicial: [ahorros: 200_000])
        let estado = MetasCalculo.estado(metas: [viaje, fondo], entradas: [], calendar: calendar)
        // Saldo 400,000: un 75 % está en metas. 1,001 céntimos × 0,75 = 751; 1/3 y 2/3.
        let reparto = MetasCalculo.repartoDeInteres(
            monto: 1_001, saldo: 400_000, cuenta: ahorros, metas: [viajeID, fondoID], estado: estado
        )
        #expect(reparto[viajeID] == 250)
        #expect(reparto[fondoID] == 501)
        #expect((reparto[viajeID] ?? 0) + (reparto[fondoID] ?? 0) == 751)
    }

    // MARK: - Cuándo llegas

    @Test func llegas_sinInteres_esLoQueFaltaEntreElRitmo() {
        let mes = MetasCalculo.llegas(
            actual: 100_000, objetivo: 400_000, ritmo: 100_000, tasaMensual: 0, hoy: date(2026, 1, 15), calendar: calendar
        )
        #expect(mes == .init(anio: 2026, mes: 4))
    }

    @Test func llegas_conInteres_llegaAntesOIgual() throws {
        let sin = try #require(MetasCalculo.llegas(
            actual: 100_000, objetivo: 1_000_000, ritmo: 50_000, tasaMensual: 0, hoy: date(2026, 1, 15), calendar: calendar
        ))
        let con = try #require(MetasCalculo.llegas(
            actual: 100_000, objetivo: 1_000_000, ritmo: 50_000, tasaMensual: 0.01, hoy: date(2026, 1, 15), calendar: calendar
        ))
        #expect(con < sin)
    }

    @Test func llegas_sinRitmoNiInteres_noLlega() {
        #expect(MetasCalculo.llegas(
            actual: 0, objetivo: 100_000, ritmo: 0, tasaMensual: 0, hoy: date(2026, 1, 15), calendar: calendar
        ) == nil)
    }

    @Test func necesitasAlMes_redondeaHaciaArriba() {
        // Faltan 1,000.00 en 3 meses: 333.34 al mes.
        let alMes = MetasCalculo.necesitasAlMes(
            actual: 0, objetivo: 100_000, fecha: date(2026, 4, 10), hoy: date(2026, 1, 15), calendar: calendar
        )
        #expect(alMes == 33_334)
    }

    @Test func elRitmo_promediaLosTresMesesCompletosAnteriores() {
        let viaje = meta(viajeID, objetivo: 10_000_000, mensual: 30_000, creada: date(2025, 12, 1))
        let estado = MetasCalculo.estado(
            metas: [viaje],
            entradas: [
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 1, 5)),
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 2, 5)),
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 3, 5)),
                .init(cuenta: ahorros, monto: 30_000, fecha: date(2026, 4, 5)),
            ],
            calendar: calendar
        )
        // Hoy 20-abr: cuentan ene, feb y mar (abril no está completo).
        let ritmo = MetasCalculo.ritmo(meta: viaje, estado: estado, hoy: date(2026, 4, 20), calendar: calendar)
        #expect(ritmo == 30_000)
    }

    // MARK: - «Para metas» del Flujo de caja

    @Test func paraMetas_enElMesEnCurso_esLoQueFaltaRepartir() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 10_000, fecha: date(2026, 3, 1))], calendar: calendar
        )
        let marzo = MetasCalculo.paraMetas(
            mes: .init(anio: 2026, mes: 3), metas: [viaje], estado: estado, hoy: date(2026, 3, 10), calendar: calendar
        )
        #expect(marzo == 20_000)
    }

    @Test func paraMetas_enMesesFuturos_paraCuandoLaMetaLlega() {
        // Lleva 540,000 de 600,000: abril aparta 30,000, mayo los 30,000 que faltan y junio ya nada.
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000, inicial: [ahorros: 540_000])
        let estado = MetasCalculo.estado(metas: [viaje], entradas: [], calendar: calendar)
        let hoy = date(2026, 3, 31)
        let marzo = MetasCalculo.paraMetas(mes: .init(anio: 2026, mes: 3), metas: [viaje], estado: estado, hoy: hoy, calendar: calendar)
        let abril = MetasCalculo.paraMetas(mes: .init(anio: 2026, mes: 4), metas: [viaje], estado: estado, hoy: hoy, calendar: calendar)
        let mayo = MetasCalculo.paraMetas(mes: .init(anio: 2026, mes: 5), metas: [viaje], estado: estado, hoy: hoy, calendar: calendar)
        #expect(marzo == 30_000)
        #expect(abril == 30_000)
        #expect(mayo == 0)
    }

    @Test func paraMetas_enUnMesPasado_esLoQueSeRepartio() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 10_000, fecha: date(2026, 2, 1))], calendar: calendar
        )
        let febrero = MetasCalculo.paraMetas(
            mes: .init(anio: 2026, mes: 2), metas: [viaje], estado: estado, hoy: date(2026, 3, 10), calendar: calendar
        )
        #expect(febrero == 10_000)
    }

    @Test func tasaDeAhorro_esLoApartadoEntreLoQueEntro() {
        let viaje = meta(viajeID, objetivo: 600_000, mensual: 30_000)
        let estado = MetasCalculo.estado(
            metas: [viaje], entradas: [.init(cuenta: ahorros, monto: 200_000, fecha: date(2026, 3, 1))], calendar: calendar
        )
        let tasa = MetasCalculo.tasaDeAhorro(mes: .init(anio: 2026, mes: 3), metas: [viaje], estado: estado, ingresos: 300_000)
        #expect(tasa == 0.1)
        #expect(MetasCalculo.tasaDeAhorro(mes: .init(anio: 2026, mes: 3), metas: [viaje], estado: estado, ingresos: 0) == nil)
    }
}
