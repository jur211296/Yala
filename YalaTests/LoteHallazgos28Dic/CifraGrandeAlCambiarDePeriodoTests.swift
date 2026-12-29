//
//  CifraGrandeAlCambiarDePeriodoTests.swift
//  YalaTests / LoteHallazgos28Dic
//
//  Card YAL-816: la cifra grande de Estadísticas y de Resumen rueda al cambiar de período aunque el cálculo tarde. Aquí,
//  lo que decide (con la regla de cuándo están pendientes las cifras) y que la vista no rehaga la cifra; que ruede se
//  comprobó en vídeo (parte del PR).
//

import Foundation
import Testing

@testable import Yala

@Suite("Estadísticas · la cifra grande al cambiar de período")
struct CifraGrandeAlCambiarDePeriodoTests {

    private let esteMes = StatsHeroPeriodKey(period: .thisMonth, customRange: nil)
    private let mesPasado = StatsHeroPeriodKey(period: .lastMonth, customRange: nil)

    private func cifras(
        calculado: StatsHeroPeriodKey?, elegido: StatsHeroPeriodKey, pasada: Duration?, movimiento: Bool = true
    ) -> RelevoDePeriodo.Cifras {
        RelevoDePeriodo.cifras(
            pendientes: StatsHeroPendingLogic.isPending(
                hasCalculatedOnce: calculado != nil, calculated: calculado, current: elegido),
            movimiento: movimiento, ultimaPasada: pasada)
    }

    @Test("Cálculo rápido: la de antes se queda un instante y rueda")
    func calculoRapido() {
        #expect(cifras(calculado: esteMes, elegido: mesPasado, pasada: .milliseconds(120)) == .conserva)
    }

    @Test("Cálculo lento: la de antes espera atenuada, no pasa por la del período nuevo")
    func calculoLento() {
        #expect(cifras(calculado: esteMes, elegido: mesPasado, pasada: .milliseconds(900)) == .enEspera)
        // Al terminar su pasada, es la del período.
        #expect(cifras(calculado: mesPasado, elegido: mesPasado, pasada: .milliseconds(900)) == .alDia)
    }

    /// Sin ninguna pasada no hay cifra que esperar: tapa la página `StatisticsLoadingSkeleton`.
    @Test("Primera carga: nada espera")
    func primeraCarga() {
        #expect(cifras(calculado: nil, elegido: esteMes, pasada: nil) == .alDia)
    }

    @Test("Con Reducir movimiento la de antes se atenúa siempre: no hay rueda que la explique")
    func reducirMovimiento() {
        #expect(cifras(calculado: esteMes, elegido: mesPasado, pasada: .milliseconds(120), movimiento: false) == .enEspera)
        #expect(!Movimiento.activo(reduceMotion: true, enPruebasDeInterfaz: false, argumentos: []))
    }

    /// `yalaSkeleton` tiene dos ramas: ponerlo y quitarlo hace otra cifra, y la nueva no rueda. El hero, el mismo en Resumen
    /// y en las demás páginas, solo lo usa donde no hay cifra.
    @Test func elHero_noRehaceLaCifra() throws {
        let hero = try Self.codigo("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.components(separatedBy: ".yalaSkeleton(").count - 1 == 1)
        let cifra = try #require(hero.range(of: ".accessibilityIdentifier(figureIdentifier)"))
        #expect(hero[cifra.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(".cifraEnEspera(enEspera)"))
        #expect(!hero.contains("statsHeroFiguresPending)"))
        #expect(try Self.codigo("Yala/App/Views/Statistics/InsightsTabView.swift").contains("StatsHeroView("))
        // El modificador es fijo: sin ramas que cambien la identidad.
        let movimiento = try Self.codigo("Yala/App/DesignSystem/Movimiento/Movimiento.swift")
        let modificador = try #require(movimiento.range(of: "struct CifraEnEsperaModifier"))
        #expect(!movimiento[modificador.upperBound...].contains("if "))
    }

    /// La cifra que esperaba se calcula al acabar la pasada, no en medio: si no, la rueda se para a medio giro.
    @Test func laCifraQueEspera_seCalculaAlTerminar() throws {
        let hero = try Self.codigo("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("if cifrasDelPeriodo == .enEspera { return }"))
        #expect(hero.contains("if !sigue { recalculateMoney(moneyInputs) }"))
    }

    private static func codigo(_ relativo: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let texto = try String(contentsOf: raiz.appendingPathComponent(relativo), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}
