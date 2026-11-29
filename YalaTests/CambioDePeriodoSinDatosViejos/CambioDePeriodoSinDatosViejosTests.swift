//
//  CambioDePeriodoSinDatosViejosTests.swift
//  YalaTests / CambioDePeriodoSinDatosViejos
//
//  Lote del 28-nov-2026 (hallazgos que las sesiones dejaron fuera):
//  - Al cambiar de período, la franja de salud de Estadísticas › Resumen enseñaba un momento la nota del período de
//    antes bajo el rótulo nuevo. El hero ya salía en esqueleto (barrido de la build 8); la franja lee ahora la misma
//    señal y sale en esqueleto, sin toque y sin leerse, hasta que llega la nota del período elegido.
//  - La cabecera de Pagos planificados: la cifra y «Pagaste X de Y» siguen la MISMA regla de decimales (la preferencia
//    de Personalización), así que con las mismas preferencias salen siempre igual. Lo que cambió entre dos corridas de
//    capturas fue la preferencia que heredó el simulador, no la cabecera.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cambio de período · la franja de salud no enseña la nota de antes")
struct FranjaSaludSinNotaViejaTests {

    /// La franja lee la señal del contenedor, y con ella tapa, apaga el toque y calla la nota vieja.
    @Test func theStrip_followsTheHeroSignal() throws {
        let code = try Self.stripSource()
        #expect(code.contains("@Environment(\\.statsHeroFiguresPending) private var figuresPending"))
        #expect(code.contains(".yalaSkeleton(figuresPending)"))
        #expect(code.contains(".allowsHitTesting(!figuresPending)"))
        #expect(code.contains(".accessibilityHidden(figuresPending)"))
        // VoiceOver oye «cargando» en vez de la nota de antes, con un id para la prueba de interfaz.
        #expect(code.contains("\"insights_health_strip_pending\""))
    }

    /// El esqueleto tapa los textos, no las formas: el anillo y las barras se vacían, o su largo dice la nota vieja.
    @Test func theRingAndTheBars_emptyWhilePending() throws {
        let code = try Self.stripSource()
        #expect(code.contains("progress: figuresPending ? 0 :"))
        #expect(code.contains("guard !figuresPending, let total = score.total"))
        #expect(code.contains("ScoreBarTrack(value: figuresPending ? nil : part.value)"))
    }

    /// La hoja del desglose cuelga FUERA del esqueleto: `yalaSkeleton` tiene dos ramas y, dentro, entrar y salir del
    /// esqueleto rehace lo que envuelve.
    @Test func theSheet_hangsOutsideTheSkeleton() throws {
        let code = try Self.stripSource()
        let skeleton = try #require(code.range(of: ".yalaSkeleton(figuresPending)"))
        let sheet = try #require(code.range(of: ".sheet(item: $presentedSheet)"))
        #expect(skeleton.lowerBound < sheet.lowerBound)
    }

    /// La señal llega a la página de Resumen: el contenedor la pone a todas las páginas, no solo al hero.
    @Test func theContainer_givesTheSignalToEveryPage() throws {
        let container = try Self.source("Yala/App/Views/Statistics/DetailContainerView.swift")
        let pages = try #require(container.range(of: "StagedTabPages(selection: $pages)"))
        let signal = try #require(container.range(of: ".environment(\\.statsHeroFiguresPending"))
        #expect(pages.lowerBound < signal.lowerBound)
        // Y la nota sale de la misma pasada que marca el período de las cifras.
        let pass = try Self.source("Yala/App/ViewModels/StatisticsRecalculation.swift")
        #expect(pass.contains("insights.calculateFinancialScore("))
    }

    /// El período pendiente es el del hero: con el elegido distinto del calculado, la franja espera.
    @Test func pendingIsTheHeroRule() {
        let now = StatsHeroPeriodKey(period: .thisMonth, customRange: nil)
        let before = StatsHeroPeriodKey(period: .lastMonth, customRange: nil)
        #expect(StatsHeroPendingLogic.isPending(hasCalculatedOnce: true, calculated: before, current: now))
        #expect(!StatsHeroPendingLogic.isPending(hasCalculatedOnce: true, calculated: now, current: now))
    }

    private static func stripSource() throws -> String {
        let file = try source("Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift")
        let start = try #require(file.range(of: "struct ResumenSaludFranja: View"))
        let rest = file[start.upperBound...]
        let end = rest.range(of: "\nstruct ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    static func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let raw = try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
        // Solo código: un comentario que nombre la pieza no cuenta como usarla.
        return raw.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard let range = line.range(of: "// ") else { return line }
                return line[..<range.lowerBound]
            }
            .joined(separator: "\n")
    }
}

@Suite("Pagos planificados · la cabecera sale siempre con los mismos decimales")
@MainActor
struct CabeceraPagosDecimalesTests {

    /// La cifra y «Pagaste X de Y» van por la preferencia, sin forzar precisión ninguna de las dos: con las mismas
    /// preferencias, el mismo formato. Si una forzara dos decimales y la otra no, con «Sin decimales» saldría
    /// «S/ 310» junto a «Pagaste S/ 0.00 de S/ 310.00».
    @Test func theFigureAndThePaidLine_shareTheDecimalsRule() throws {
        let file = try FranjaSaludSinNotaViejaTests.source("Yala/App/Views/Planning/ScheduledPaymentsListView.swift")
        let start = try #require(file.range(of: "private var heroSection: some View"))
        let rest = file[start.upperBound...]
        let end = try #require(rest.range(of: "private func progressBar"))
        let hero = String(rest[..<end.lowerBound])
        #expect(hero.contains("AmountText("))
        #expect(hero.components(separatedBy: "appPreferences.currency(hero.").count - 1 == 2)
        #expect(!hero.contains("forceFullPrecision"), "una de las cifras de la cabecera fuerza los decimales y la otra no")
    }

    /// La regla: la preferencia manda en los dos sentidos, y repetir la pintura no cambia nada.
    @Test(arguments: [0, 2])
    func withTheSamePreference_theSameText_everyTime(decimals: Int) throws {
        let defaults = try #require(testDefaults(suiteName: "CabeceraPagosDecimalesTests.\(UUID().uuidString)"))
        let prefs = AppPreferences(defaults: defaults)
        prefs.decimalPlaces = decimals
        let first = prefs.currency(2_793, currencyCode: "PEN")
        for _ in 0..<5 {
            #expect(prefs.currency(2_793, currencyCode: "PEN") == first)
        }
        #expect(first.contains(".00") == (decimals == 2))
    }
}
