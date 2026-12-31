//
//  TotalYBarrasPresupuestosTests.swift
//  YalaTests
//
//  PRE-21 y PRE-34 (YAL-889): el total entre todos los presupuestos, con las condiciones de Yala web, y a qué período lleva
//  cada barra de «Límite vs. gasto».
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · Total y barras de Presupuestos")
struct TotalYBarrasPresupuestosTests {

    private nonisolated static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        calendar.firstWeekday = 2
        return calendar
    }

    private nonisolated static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
    }

    private static let diciembre = BudgetPeriodInterval.month(startingAt: dia(2026, 12, 1), calendar: calendar)
    private static let noviembre = BudgetPeriodInterval.month(startingAt: dia(2026, 11, 1), calendar: calendar)

    private func parte(
        _ limite: Double, _ gastado: Double, activo: Bool = true, divisa: String = "PEN",
        periodo: DateInterval = diciembre, eligeSubcategorias: Bool = true, dias: Int = 4, aprox: Double = 0,
        limiteAprox: Double = 0
    ) -> TotalDePresupuestos.Parte {
        .init(activo: activo, gastado: gastado, limite: limite, divisa: divisa, periodo: periodo,
              eligeSubcategorias: eligeSubcategorias, diasRestantes: dias, gastadoAproximado: aprox, limiteAproximado: limiteAprox)
    }

    // MARK: - PRE-21

    @Test func elEjemploDelTicket_milYQuinientos_conCuatrocientosYCien_dejaMil() throws {
        let total = try #require(TotalDePresupuestos.de([parte(1_000, 400), parte(500, 100)]))
        #expect(BudgetRemainingLogic.remaining(limit: total.limite, spent: total.gastado) == 1_000)
        #expect(total.limite == 1_500)
        #expect(total.gastado == 500)
        #expect(total.divisa == "PEN")
        #expect(total.diasRestantes == 4)
    }

    @Test func pasarseEnUnoSeDescuentaDelResto_yElTotalPuedePasarse() throws {
        let compensa = try #require(TotalDePresupuestos.de([parte(1_000, 1_200), parte(500, 100)]))
        #expect(BudgetRemainingLogic.remaining(limit: compensa.limite, spent: compensa.gastado) == 200)
        let pasado = try #require(TotalDePresupuestos.de([parte(100, 300), parte(50, 0)]))
        #expect(BudgetRemainingLogic.isOver(limit: pasado.limite, spent: pasado.gastado))
    }

    @Test func noHayTotal_siNoSePuedenSumar() {
        #expect(TotalDePresupuestos.de([]) == nil)
        #expect(TotalDePresupuestos.de([parte(1_000, 400)]) == nil, "Uno solo ya lo dice su fila")
        #expect(TotalDePresupuestos.de([parte(1_000, 400), parte(500, 100, divisa: "USD")]) == nil)
        #expect(TotalDePresupuestos.de([parte(1_000, 400), parte(500, 100, periodo: Self.noviembre)]) == nil)
        #expect(TotalDePresupuestos.de([parte(1_000, 400), parte(500, 100, eligeSubcategorias: false)]) == nil,
                "Uno que cuenta todo sumaría dos veces lo de los demás")
    }

    @Test func losInactivosYLosDeLimiteCeroNiSumanNiEstorban() throws {
        let total = try #require(TotalDePresupuestos.de([
            parte(1_000, 400), parte(500, 100),
            parte(900, 900, activo: false, divisa: "USD"), parte(0, 80, eligeSubcategorias: false),
        ]))
        #expect(total.limite == 1_500)
        #expect(total.gastado == 500)
        #expect(TotalDePresupuestos.de([parte(1_000, 400), parte(500, 100, activo: false)]) == nil)
    }

    @Test func sumaEnCentimos_yJuntaLoAproximado() throws {
        let total = try #require(TotalDePresupuestos.de([parte(0.1, 0.1, aprox: 3), parte(0.2, 0.2, aprox: 4)]))
        #expect(total.limite == 0.3)
        #expect(total.gastado == 0.3)
        #expect(total.gastadoAproximado == 7)
        #expect(total.porcentaje == 100)
    }

    /// La marca «≈» es de cada cifra: 30 dudosos no mueven 960 gastados, pero sí los 40 que quedan.
    @Test func laMarcaVaPorCifra_yLoDudosoDelLimiteTambienCuenta() throws {
        func marcas(_ total: TotalDePresupuestos) -> (spent: Bool, remaining: Bool) {
            BudgetsViewModel.rowApproximateMarks(
                limit: total.limite, spent: total.gastado, approximateMagnitude: total.gastadoAproximado,
                limitApproximateMagnitude: total.limiteAproximado)
        }
        let gasto = try #require(TotalDePresupuestos.de([parte(600, 580, aprox: 15), parte(400, 380, aprox: 15)]))
        #expect(marcas(gasto) == (false, true))
        let limite = try #require(TotalDePresupuestos.de([parte(600, 580, limiteAprox: 30), parte(400, 380)]))
        #expect(limite.limiteAproximado == 30)
        #expect(marcas(limite) == (false, true))
        let exacto = try #require(TotalDePresupuestos.de([parte(600, 580), parte(400, 380)]))
        #expect(marcas(exacto) == (false, false))
    }

    // MARK: - PRE-34

    private func periodo(
        _ tipo: BudgetPeriodType, semana: Date = dia(2026, 12, 28), mes: Date = dia(2026, 12, 1), cobro: Bool = false
    ) -> (Int) -> DateInterval? {
        { offset in
            BudgetsViewModel.historyInterval(
                periodType: tipo, offset: offset, selectedWeek: semana, selectedMonth: mes, selectedYear: 2026,
                payCycle: cobro, calendar: Self.calendar)
        }
    }

    @Test func laUltimaBarraEsElPeriodoDeLaLista_yLaPrimeraCincoAtras() {
        #expect(BarrasDelHistorial.desplazamiento(indice: 5, total: 6) == 0)
        #expect(BarrasDelHistorial.desplazamiento(indice: 0, total: 6) == -5)
    }

    @Test(arguments: [BudgetPeriodType.weekly, .monthly, .yearly])
    func cadaBarraLlevaASuPeriodo_yLaMarca(tipo: BudgetPeriodType) throws {
        let periodo = periodo(tipo)
        for indice in 0..<6 {
            let intervalo = try #require(periodo(BarrasDelHistorial.desplazamiento(indice: indice, total: 6)))
            #expect(BarrasDelHistorial.elegida(total: 6, inicioElegido: intervalo.start, periodo: periodo) == indice)
        }
    }

    @Test func barraDeSeptiembre_enUnMensualDeDiciembre() throws {
        let intervalo = try #require(periodo(.monthly)(BarrasDelHistorial.desplazamiento(indice: 2, total: 6)))
        #expect(intervalo.start == Self.dia(2026, 9, 1))
        #expect(intervalo.end == Self.dia(2026, 10, 1).addingTimeInterval(-1))
    }

    @Test func fueraDeLasSeisBarras_ningunaSeMarca() {
        #expect(BarrasDelHistorial.elegida(total: 6, inicioElegido: Self.dia(2026, 1, 1), periodo: periodo(.monthly)) == nil)
        #expect(BarrasDelHistorial.elegida(total: 0, inicioElegido: Self.dia(2026, 12, 1), periodo: periodo(.monthly)) == nil)
    }

    /// Con el ojo puesto, las cifras de encima de las barras y «Límite 600» también se tapan (decisión 9, YAL-882).
    @Test func lasCifrasCortasDeLaGraficaPasanPorElOjo() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Planning/BudgetChartsView.swift"), encoding: .utf8)
        let usos = fuente.components(separatedBy: "\n").filter { $0.contains("Self.shortK(") }
        #expect(usos.count == 2)
        #expect(usos.allSatisfy { $0.contains("AmountPrivacy.text(Self.shortK(") })
    }
}
