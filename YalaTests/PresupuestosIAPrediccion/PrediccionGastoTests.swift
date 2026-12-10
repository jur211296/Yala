//
//  PrediccionGastoTests.swift
//  YalaTests
//
//  Lote 1 de «Presupuestos y avisos con IA» 2.4: la predicción del cierre del mes (`PrediccionGasto`). La curva y el rango
//  con 0, 1, 3 y 12 meses, los aislados fuera (también los de hace más de 6 meses), lo del mes sí cuenta, más cerca del
//  cierre real que la línea recta con el escenario de las maquetas, los pagos planificados por su monto, los ingresos sin
//  predicción, los bordes del mes (primer y último segundo, día 1, 28 a 31 días, bisiesto), el día de la semana y «unos
//  S/ X por día». El «ahora» es una fecha fija: el 14 de diciembre de 2026, el de las maquetas.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Presupuestos y avisos con IA · lote 1 · predicción del cierre")
struct PrediccionGastoTests {

    nonisolated static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        c.locale = Locale(identifier: "es_PE")
        return c
    }()

    nonisolated static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s)) ?? .now
    }

    nonisolated static let hoy = date(2026, 12, 14)

    static func mes(_ y: Int, _ m: Int) -> Date { date(y, m, 1, 0) }

    static func movimiento(_ fecha: Date, _ importe: Double, esIngreso: Bool = false) -> FlujoMotorMes.Movimiento {
        var mov = FlujoMotorMes.Movimiento(
            mes: calendar.dateInterval(of: .month, for: fecha)?.start ?? fecha, importe: importe, esIngreso: esIngreso,
            categoriaID: nil, subcategoriaID: nil, categoria: nil, pagoID: nil, esFechado: false
        )
        mov.dia = calendar.component(.day, from: fecha)
        return mov
    }

    static func movimientos(_ gastos: [PrediccionGastoEscenario.Gasto]) -> [FlujoMotorMes.Movimiento] {
        gastos.map { movimiento($0.fecha, $0.importe) }
    }

    /// El escenario de las maquetas con `meses` de historia: lo gastado este mes y la predicción.
    static func escenario(meses: Int, hoy: Date = hoy, sinAislado: Bool = false)
        -> (gastado: Double, resultado: PrediccionGasto.Resultado) {
        var gastos = PrediccionGastoEscenario.gastos(hoy: hoy, meses: meses, calendar: calendar)
        if sinAislado { gastos.removeAll { $0.nota == "Cena de aniversario" } }
        let mesEnCurso = calendar.dateInterval(of: .month, for: hoy)?.start ?? hoy
        let gastado = gastos.filter { $0.fecha >= mesEnCurso }.reduce(0) { $0 + $1.importe }
        let primerMes = gastos.map(\.fecha).min().flatMap { calendar.dateInterval(of: .month, for: $0)?.start }
        let resultado = PrediccionGasto.predecir(
            gastado: gastado, historia: movimientos(gastos), primerMes: primerMes, hoy: hoy, calendar: calendar
        )
        return (gastado, resultado)
    }

    static func near(_ a: Double, _ b: Double, _ tol: Double = 0.01) -> Bool { abs(a - b) <= tol }

    // MARK: - Historia: 0, 1, 3 y 12 meses

    @Test func elEscenario_llevaLoDeLasMaquetas() {
        let (gastado, _) = Self.escenario(meses: 12)
        #expect(Self.near(gastado, 612.40))
    }

    @Test func conMenosDeUnMesCompleto_noHayPrediccion_ySeDiceDesdeCuando() {
        let (_, resultado) = Self.escenario(meses: 0)
        #expect(resultado == .sinHistoria(desde: Self.mes(2027, 1)))
        #expect(PrediccionGasto.predecir(gastado: 0, historia: [], primerMes: nil, hoy: Self.hoy, calendar: Self.calendar)
                == .sinHistoria(desde: Self.mes(2027, 1)))
    }

    @Test func conUnMes_salenElRango_yPocaCerteza() throws {
        let p = try #require(Self.escenario(meses: 1).resultado.prediccion)
        #expect(p.meses == 1)
        #expect(p.certeza == .poca)
        #expect(Self.near((p.maximo - p.cierre) / p.falta, 0.45, 0.001))
        #expect(p.minimo < p.cierre && p.cierre < p.maximo)
    }

    @Test func conTresYDoceMeses_elRangoSeEstrecha() throws {
        let uno = try #require(Self.escenario(meses: 1).resultado.prediccion)
        let tres = try #require(Self.escenario(meses: 3).resultado.prediccion)
        let doce = try #require(Self.escenario(meses: 12).resultado.prediccion)
        func ancho(_ p: PrediccionGasto.Prediccion) -> Double { (p.maximo - p.minimo) / p.falta }
        #expect(ancho(uno) > ancho(tres))
        #expect(ancho(tres) > ancho(doce))
        #expect(tres.certeza == .media)
        #expect(doce.certeza == .alta)
        #expect(doce.meses == 12)
    }

    @Test func laHistoriaNoPasaDeDoceMeses() throws {
        let p = try #require(Self.escenario(meses: 12).resultado.prediccion)
        var gastos = PrediccionGastoEscenario.gastos(hoy: Self.hoy, meses: 12, calendar: Self.calendar)
        gastos.append(.init(fecha: Self.date(2025, 6, 10), importe: 9_999, nota: "Hace 18 meses"))
        let conMasViejo = PrediccionGasto.predecir(
            gastado: p.gastado, historia: Self.movimientos(gastos), primerMes: Self.mes(2025, 6), hoy: Self.hoy,
            calendar: Self.calendar
        )
        #expect(conMasViejo.prediccion?.meses == 12)
        #expect(Self.near(conMasViejo.prediccion?.cierre ?? 0, p.cierre))
    }

    // MARK: - Aislados

    @Test func unAisladoDeUnMesAnterior_noCambiaLaPrediccion() throws {
        let con = try #require(Self.escenario(meses: 3).resultado.prediccion)
        let sin = try #require(Self.escenario(meses: 3, sinAislado: true).resultado.prediccion)
        #expect(Self.near(con.cierre, sin.cierre))
        #expect(Self.near(con.maximo, sin.maximo))
        #expect(con.aislados.map(\.importe) == [3_000])
        #expect(sin.aislados.isEmpty)
    }

    /// La ventana del detector es de 6 meses: un aislado de hace 9 meses también queda fuera (segunda pregunta).
    @Test func unAisladoDeHaceNueveMeses_tambienQuedaFuera() throws {
        let base = try #require(Self.escenario(meses: 12, sinAislado: true).resultado.prediccion)
        var gastos = PrediccionGastoEscenario.gastos(hoy: Self.hoy, meses: 12, calendar: Self.calendar)
        gastos.removeAll { $0.nota == "Cena de aniversario" }
        gastos.append(.init(fecha: Self.date(2026, 3, 25), importe: 4_000, nota: "Viaje"))
        let p = try #require(PrediccionGasto.predecir(
            gastado: base.gastado, historia: Self.movimientos(gastos), primerMes: Self.mes(2025, 12), hoy: Self.hoy,
            calendar: Self.calendar
        ).prediccion)
        #expect(p.aislados.map(\.importe) == [4_000])
        #expect(Self.near(p.cierre, base.cierre))
    }

    @Test func unGastoDelMes_siCambiaLaPrediccion() throws {
        let (gastado, resultado) = Self.escenario(meses: 3)
        let p = try #require(resultado.prediccion)
        var gastos = PrediccionGastoEscenario.gastos(hoy: Self.hoy, meses: 3, calendar: Self.calendar)
        gastos.append(.init(fecha: Self.date(2026, 12, 13), importe: 1_500, nota: "Cena grande del mes"))
        let mas = try #require(PrediccionGasto.predecir(
            gastado: gastado + 1_500, historia: Self.movimientos(gastos), primerMes: Self.mes(2026, 9), hoy: Self.hoy,
            calendar: Self.calendar
        ).prediccion)
        #expect(Self.near(mas.cierre, p.cierre + 1_500))
    }

    // MARK: - Contra la línea recta

    /// Con el escenario de las maquetas (S/ 612.40 al 14, una cena de S/ 186.00 el 6, viernes y sábados pesando), la
    /// predicción queda más cerca del cierre real que la cuenta en línea recta.
    @Test(arguments: [1, 3, 12])
    func conElEscenario_quedaMasCercaDelCierreReal_queLaLineaRecta(meses: Int) throws {
        let p = try #require(Self.escenario(meses: meses).resultado.prediccion)
        let real = PrediccionGastoEscenario.mesEnCurso(hoy: Self.hoy, hastaFinDeMes: true, calendar: Self.calendar)
            .reduce(0) { $0 + $1.importe }
        #expect(Self.near(p.lineaRecta, 612.40 / 14 * 31))
        #expect(abs(p.cierre - real) < abs(p.lineaRecta - real))
        #expect(p.minimo <= real && real <= p.maximo)
    }

    // MARK: - Día de la semana

    @Test func losViernesYSabados_pesanMas() throws {
        let p = try #require(Self.escenario(meses: 3).resultado.prediccion)
        let pesados = try #require(p.diasPesados)
        #expect(pesados.dias == [6, 7])
        #expect((55...62).contains(pesados.porcentaje))
        let gastos = Self.movimientos(PrediccionGastoEscenario.gastos(hoy: Self.hoy, meses: 3, calendar: Self.calendar))
            .filter { $0.mes < Self.mes(2026, 12) && $0.importe < 1_000 }
        let pesos = PrediccionGasto.pesosPorDiaDeLaSemana(
            gastos, ventana: [Self.mes(2026, 9), Self.mes(2026, 10), Self.mes(2026, 11)], calendar: Self.calendar
        )
        #expect(pesos[6] > 1.5 && pesos[7] > 1.5)
        #expect(pesos[3] < 1)
    }

    /// Con los viernes y sábados por delante, lo que falta pesa más que con los mismos días de semana corriente.
    @Test func losDiasDeLaSemanaQueQuedan_muevenLoQueFalta() throws {
        // Historia: 3 meses donde solo se gasta los sábados. 26 de diciembre (sábado) contra 25 (viernes): el 25 queda un
        // sábado por delante; el 26, ninguno.
        var gastos: [FlujoMotorMes.Movimiento] = []
        for mes in [9, 10, 11] {
            for dia in 1...30 where Self.calendar.component(.weekday, from: Self.date(2026, mes, dia)) == 7 {
                gastos.append(Self.movimiento(Self.date(2026, mes, dia), 100))
            }
        }
        let viernes = try #require(PrediccionGasto.predecir(
            gastado: 0, historia: gastos, primerMes: Self.mes(2026, 9), hoy: Self.date(2026, 12, 25),
            calendar: Self.calendar).prediccion)
        let sabado = try #require(PrediccionGasto.predecir(
            gastado: 0, historia: gastos, primerMes: Self.mes(2026, 9), hoy: Self.date(2026, 12, 26),
            calendar: Self.calendar).prediccion)
        #expect(viernes.falta > sabado.falta * 2)
    }

    // MARK: - Bordes del mes

    @Test func elPrimerSegundoDelMes_cuentaComoDiaUno() throws {
        let hoy = Self.date(2026, 12, 1, 0, 0, 0)
        let p = try #require(Self.escenario(meses: 3, hoy: hoy).resultado.prediccion)
        #expect(p.diaDesde == 2 && p.diaHasta == 31)
        #expect(Self.near(p.lineaRecta, p.gastado * 31))
        #expect(p.falta > 800)
    }

    @Test func elUltimoSegundoDelMes_noPrediceMas() throws {
        let hoy = Self.date(2026, 12, 31, 23, 59, 59)
        let p = try #require(Self.escenario(meses: 3, hoy: hoy).resultado.prediccion)
        #expect(Self.near(p.cierre, p.gastado))
        #expect(Self.near(p.minimo, p.gastado) && Self.near(p.maximo, p.gastado))
    }

    /// Febrero bisiesto: 29 días; y un mes de 31 que mira uno de 29 lo compara a escala (su tramo final no se pierde).
    @Test func febreroBisiesto_yMesesDeDistintoLargo() throws {
        let gastos = (1...29).map { Self.movimiento(Self.date(2028, 2, $0), 10) }
        let feb = try #require(PrediccionGasto.predecir(
            gastado: 100, historia: (1...31).map { Self.movimiento(Self.date(2028, 1, $0), 10) },
            primerMes: Self.mes(2028, 1), hoy: Self.date(2028, 2, 10), calendar: Self.calendar).prediccion)
        #expect(feb.diaHasta == 29)
        let marzo30 = try #require(PrediccionGasto.predecir(
            gastado: 300, historia: gastos, primerMes: Self.mes(2028, 2), hoy: Self.date(2028, 3, 30),
            calendar: Self.calendar).prediccion)
        // Del 31 de marzo (1 día) corresponde el 29 de febrero (1 día): unos 10.
        #expect(marzo30.falta > 5 && marzo30.falta < 15)
        let abril = try #require(PrediccionGasto.predecir(
            gastado: 0, historia: gastos, primerMes: Self.mes(2028, 2), hoy: Self.date(2028, 4, 15),
            calendar: Self.calendar).prediccion)
        #expect(abril.diaHasta == 30)
        #expect(abril.meses == 2)
    }

    // MARK: - Pagos planificados e ingresos

    static func linea(ingreso: Bool = false, metodo: EstimationMethod, real: Double, pendiente: Double = 0,
                      falta: Double = 0) -> CashFlowLineResult {
        var linea = CashFlowLineResult(
            lineID: UUID(), name: "Línea", isIncome: ingreso, plannedAmount: 379.80, realAmount: real, difference: nil,
            differencePercent: nil, progress: nil, isOverride: false, estimationMethod: metodo, subcategoryBreakdown: nil
        )
        linea.pendingAmount = pendiente
        linea.leftAmount = falta
        return linea
    }

    @Test func unaLineaDePagosPlanificados_diceSuMonto_yNoSePrediceAlRitmo() {
        let flujo = PrediccionGastoEntrada.Flujo(porLinea: [:], primerMes: Self.mes(2026, 1))
        let linea = Self.linea(metodo: .scheduled, real: 120, pendiente: 259.80)
        #expect(PrediccionGastoEntrada.resultado(
            linea: linea, esMesEnCurso: true, flujo: flujo, now: Self.hoy, calendar: Self.calendar
        ) == .pagosPlanificados(cierre: 379.80))
    }

    @Test func unIngreso_noSePredice_niOtroMes() {
        let flujo = PrediccionGastoEntrada.Flujo(porLinea: [:], primerMes: Self.mes(2026, 1))
        #expect(PrediccionGastoEntrada.resultado(
            linea: Self.linea(ingreso: true, metodo: .average3m, real: 0), esMesEnCurso: true, flujo: flujo,
            now: Self.hoy, calendar: Self.calendar) == nil)
        #expect(PrediccionGastoEntrada.resultado(
            linea: Self.linea(metodo: .average3m, real: 10), esMesEnCurso: false, flujo: flujo,
            now: Self.hoy, calendar: Self.calendar) == nil)
        // Los ingresos de la historia tampoco entran en la curva de un gasto.
        let gastos = [Self.movimiento(Self.date(2026, 11, 20), 5_000, esIngreso: true)]
        let p = PrediccionGasto.predecir(gastado: 50, historia: gastos, primerMes: Self.mes(2026, 11), hoy: Self.hoy,
                                         calendar: Self.calendar).prediccion
        #expect(Self.near(p?.cierre ?? -1, 50))
    }

    // MARK: - Presupuestos

    @Test func soloLosPresupuestosMensualesEnCurso() {
        #expect(PrediccionGastoEntrada.prediceElPresupuesto(periodType: "monthly", daysRemaining: 17))
        #expect(!PrediccionGastoEntrada.prediceElPresupuesto(periodType: "monthly", daysRemaining: -1))
        #expect(!PrediccionGastoEntrada.prediceElPresupuesto(periodType: "monthly", daysRemaining: 0))
        #expect(!PrediccionGastoEntrada.prediceElPresupuesto(periodType: "weekly", daysRemaining: 3))
        #expect(!PrediccionGastoEntrada.prediceElPresupuesto(periodType: "yearly", daysRemaining: 100))
    }

    /// La ventana de un presupuesto cierra un segundo antes del día 1 del mes en curso (`-1s` de `CLAUDE.md`).
    @Test func laVentanaDelPresupuesto_cierraEnElUltimoSegundoDelMesPasado() throws {
        let ventana = try #require(PrediccionGastoEntrada.ventanaDePresupuesto(now: Self.hoy, calendar: Self.calendar))
        #expect(ventana.start == Self.mes(2025, 12))
        #expect(ventana.end == Self.date(2026, 11, 30, 23, 59, 59))
        #expect(!ventana.contains(Self.mes(2026, 12)))
    }

    /// El 14 de diciembre, con S/ 612.40 gastados (16.08 de hoy) y 18 días por delante contando hoy: lo que quedaba al
    /// empezar el día (303.68) entre 18. Es la cifra del cupo del día: la tarjeta no dice dos cantidades por día.
    @Test func paraLlegar_unosSolesPorDia_comoElCupoDelDia() throws {
        let porDia = try #require(PrediccionGasto.porDiaParaLlegar(
            limite: 900, gastado: 612.40, gastadoHoy: 16.08, diasQueQuedan: 18))
        #expect(Self.near(porDia, 16.87, 0.005))
        #expect(porDia == DailyAllowanceLogic.guide(limit: 900, spent: 612.40, spentToday: 16.08, daysRemaining: 18)?.perDay)
        #expect(PrediccionGasto.ultimoDia(de: Self.hoy, calendar: Self.calendar) == 31)
        #expect(PrediccionGasto.ultimoDia(de: Self.date(2028, 2, 10), calendar: Self.calendar) == 29)
        #expect(PrediccionGasto.porDiaParaLlegar(limite: 900, gastado: 612.40, gastadoHoy: 0, diasQueQuedan: 0) == nil)
        #expect(PrediccionGasto.porDiaParaLlegar(limite: 900, gastado: 950, gastadoHoy: 0, diasQueQuedan: 18) == nil)
    }

    // MARK: - Lo que se enseña

    @Test func laDiferencia_esAmbarSiPasa_yNuncaRojo() {
        let formato: (Double) -> String = { String(format: "S/ %.2f", $0) }
        #expect(PrediccionGastoTexto.sePasa(cierre: 1_160, planeado: 900))
        #expect(!PrediccionGastoTexto.sePasa(cierre: 900, planeado: 900))
        #expect(PrediccionGastoTexto.diferencia(cierre: 900, planeado: 0, formato: formato) == nil)
        #expect(PrediccionGastoColor.texto(sePasa: true) == PrediccionGastoColor.ambarTexto)
        #expect(PrediccionGastoColor.texto(sePasa: false) == PrediccionGastoColor.verdeTexto)
        #expect(PrediccionGastoColor.relleno(sePasa: true) != DS.Semantic.errorForeground)
    }
}
