//
//  NecesidadManualTodasLasPantallasTests.swift
//  YalaTests
//
//  YAL-567: si marcas a mano un gasto «opcional» como «esencial», la Comparativa y los presupuestos te hacían caso,
//  pero Distribución, la tendencia por necesidad y los filtros por necesidad del Panel, Estadísticas y Registros
//  seguían usando la de la subcategoría. Ahora todas leen `TransactionItem.effectiveNeed`: la puesta a mano manda.
//  El fixture lleva la subcategoría con OTRA necesidad, para que la regla vieja y la nueva den cifras distintas.
//

import Foundation
import Testing

@testable import Yala

@Suite("Necesidad puesta a mano · manda en todas las pantallas (YAL-567)")
@MainActor
struct NecesidadManualTodasLasPantallasTests {

    private let ocio = YalaCategory(name: "Ocio", colorHex: "#FF0000", isIncome: false)

    private var cine: Subcategory {
        Subcategory(name: "Cine", colorHex: "#00FF00", natureRawValue: SubcategoryNeed.optional.rawValue, category: ocio)
    }

    /// El «ahora» del test es fijo: el 15 de julio de 2026 a mediodía (UTC), lejos de cualquier borde de mes en
    /// cualquier zona horaria. El intervalo va dos semanas a cada lado y no sale de julio.
    private static let quinceDeJulio = Date(timeIntervalSince1970: 1_784_116_800)

    private var interval: DateInterval {
        DateInterval(start: Self.quinceDeJulio.addingTimeInterval(-86_400 * 14),
                     end: Self.quinceDeJulio.addingTimeInterval(86_400 * 14))
    }

    private func gasto(_ monto: Double, subcategoria: Subcategory?, aMano: SubcategoryNeed? = nil,
                       categoria: YalaCategory? = nil) -> TransactionItem {
        let tx = TransactionItem(
            date: Self.quinceDeJulio, amount: -monto, currencyCode: "USD", note: "",
            category: categoria ?? ocio, subcategory: subcategoria, tags: [], amountInPreferredCurrency: -monto
        )
        tx.preferredCurrencyCode = "USD"
        tx.needOverride = aMano?.rawValue
        return tx
    }

    // MARK: - Distribución y la tendencia por necesidad

    @Test func laTendenciaPorNecesidad_usaLaPuestaAMano() throws {
        let sub = cine
        let txs = [gasto(120, subcategoria: sub, aMano: .essential), gasto(30, subcategoria: sub)]

        let puntos = NeedTrendHelper.calculateTrend(
            transactions: txs, grouping: .month, interval: interval, preferredCurrency: .usd,
            converter: MockCurrencyConverter()
        )

        let punto = try #require(puntos.first)
        #expect(punto.essential == 120)
        #expect(punto.optional == 30)
    }

    @Test func elRepartoDeObservaciones_usaLaPuestaAMano() {
        let sub = cine
        let txs = [gasto(120, subcategoria: sub, aMano: .priority), gasto(30, subcategoria: sub)]

        let reparto = InsightsCalculator.calculateNeedDistribution(
            txs, currencyCode: "USD", adjustment: .none, converter: MockCurrencyConverter()
        )

        #expect(abs(reparto.priority) == 120)
        #expect(abs(reparto.optional) == 30)
        #expect(abs(reparto.total) == 150)
    }

    @Test func sinPuestaAMano_noCambiaNada_yUnGastoSinCategoriaSigueSinClasificar() throws {
        let sub = cine
        let sinCategoria = TransactionItem(
            date: Self.quinceDeJulio, amount: -40, currencyCode: "USD", note: "", category: nil,
            subcategory: sub, tags: [], amountInPreferredCurrency: -40
        )
        sinCategoria.preferredCurrencyCode = "USD"

        let puntos = NeedTrendHelper.calculateTrend(
            transactions: [gasto(30, subcategoria: sub), sinCategoria], grouping: .month, interval: interval,
            preferredCurrency: .usd, converter: MockCurrencyConverter()
        )

        let punto = try #require(puntos.first)
        #expect(punto.optional == 30)
        #expect(punto.unclassified == 40)
    }

    // MARK: - Los filtros por necesidad (Estadísticas y Registros)

    @Test func elFiltroPorNecesidad_usaLaPuestaAMano() {
        let marcado = gasto(120, subcategoria: cine, aMano: .essential)
        var soloEsenciales = FilterCriteria()
        soloEsenciales.selectedNeeds = [.essential]
        var sinOpcionales = FilterCriteria()
        sinOpcionales.excludedNeeds = [.optional]
        var soloOpcionales = FilterCriteria()
        soloOpcionales.selectedNeeds = [.optional]

        #expect(FilterService.matchesCriteria(marcado, criteria: soloEsenciales))
        #expect(FilterService.matchesCriteria(marcado, criteria: sinOpcionales))
        #expect(!FilterService.matchesCriteria(marcado, criteria: soloOpcionales))
    }

    // MARK: - Ninguna pantalla vuelve a la regla vieja

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Leer la necesidad de la subcategoría para filtrar o sumar se salta la puesta a mano. Los modelos (`effectiveNeed`)
    /// y los formularios, que proponen la de la subcategoría al elegirla, no cuentan.
    @Test func ningunFiltroNiDesgloseLeeLaNecesidadDeLaSubcategoria() throws {
        let ficheros = [
            "Yala/App/ViewModels/PanelViewModel.swift",
            "Yala/Services/FilterService.swift",
            "Yala/App/Logic/Calculators/InsightsCalculator.swift",
            "Yala/App/Logic/Helpers/NeedTrendHelper.swift",
            "Yala/App/Views/Search/GlobalSearchView.swift",
            "Yala/App/Views/Panel/RecentRecordsWidget.swift",
        ]
        for fichero in ficheros {
            let texto = try String(contentsOf: Self.repoRoot.appendingPathComponent(fichero), encoding: .utf8)
            #expect(!texto.contains("subcategory?.need"), "\(fichero) lee la necesidad de la subcategoría")
            #expect(!texto.contains("subcategory.need"), "\(fichero) lee la necesidad de la subcategoría")
            #expect(texto.contains("effectiveNeed"), "\(fichero) no usa la necesidad puesta a mano")
        }
    }
}
