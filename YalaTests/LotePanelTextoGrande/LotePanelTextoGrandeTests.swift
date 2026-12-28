//
//  LotePanelTextoGrandeTests.swift
//  YalaTests
//
//  Lote del Panel (YAL-791): las tarjetas pequeñas crecen con su contenido y con texto normal miden lo de siempre
//  (YAL-686), las fechas de la gráfica del saldo caben con texto de accesibilidad, «Entradas y salidas» no pinta «+0» ni
//  «-0» (YAL-466), el chip de la ayuda pasa a otra línea y el saldo inicial de Grupos vuelve a mirar al confirmar.
//

import SwiftUI
import Testing
import UIKit
@testable import Yala

@Suite("Lote del Panel · Tarjetas pequeñas")
@MainActor
struct TarjetasPequenasTests {

    private static let ancho: CGFloat = 173

    private func alto(_ widget: some View, letra: DynamicTypeSize = .large) -> CGFloat {
        let vista = widget
            .environment(AppPreferences(defaults: makeIsolatedDefaults()))
            .dynamicTypeSize(letra)
            .frame(width: Self.ancho)
            .fixedSize(horizontal: false, vertical: true)
        return UIHostingController(rootView: vista)
            .sizeThatFits(in: CGSize(width: Self.ancho, height: UIView.layoutFittingExpandedSize.height)).height
    }

    private var categorias: [CategorySpendingSummary] {
        ["Alimentación", "Personal", "Transporte"].map {
            CategorySpendingSummary(category: Category(name: $0, colorHex: "#22C55E", isIncome: false), amount: 475, percentage: 33)
        }
    }

    private func topCategorias(_ filas: [CategorySpendingSummary]) -> some View {
        TopCategoriesWidget(categories: filas, currencyCode: "PEN", selectedCategoryID: nil, onSelectCategory: nil,
                            onShowMore: nil, size: .small, period: .thisMonth, previousTotalAmount: nil,
                            showVariationHeader: false)
    }

    private func torta(_ filas: [CategorySpendingSummary]) -> some View {
        CategoriesPieWidget(categories: filas, currencyCode: "PEN", selectedCategoryIDs: [], onSelectCategory: nil,
                            onShowDetail: nil, size: .small, period: .thisMonth, previousTotalAmount: nil,
                            showVariationHeader: false)
    }

    private var flujo: some View {
        CashFlowWidget(summary: .previewSample, size: .small, period: DetailPeriod.thisMonth.rawValue, grouping: .day,
                       interval: DetailPeriod.thisMonth.dateInterval(), onShowDetail: nil, displayMode: .balance,
                       previousAmount: nil, selectedTransactionNatures: [], showInfoHint: false,
                       isExpensesOnlyMode: false)
    }

    private var semana: some View {
        WeekdayBarPanelWidget(data: .previewSample, currencyCode: "PEN", size: .small, onShowMore: nil)
    }

    private func necesidades(_ puntos: [NeedTrendPoint]) -> some View {
        NeedTrendWidget(trendPoints: puntos, selectedNeeds: [], currencyCode: "PEN", size: .small, grouping: .day,
                        interval: DetailPeriod.thisMonth.dateInterval(), onSelectNeed: { _ in })
    }

    @Test("Con texto normal miden 192 pt, llenas y vacías")
    func textoNormal_lasDeSiempre() {
        #expect(alto(topCategorias(categorias)) == WidgetSize.smallHeight)
        #expect(alto(topCategorias([])) == WidgetSize.smallHeight)
        #expect(alto(torta(categorias)) == WidgetSize.smallHeight)
        #expect(alto(torta([])) == WidgetSize.smallHeight)
        #expect(alto(flujo) == WidgetSize.smallHeight)
        #expect(alto(semana) == WidgetSize.smallHeight)
        #expect(alto(necesidades([])) == WidgetSize.smallHeight)
    }

    @Test("Con texto de accesibilidad crecen en vez de salirse")
    func textoGrande_crecen() {
        #expect(alto(topCategorias(categorias), letra: .accessibility5) > WidgetSize.smallHeight)
        #expect(alto(flujo, letra: .accessibility5) > WidgetSize.smallHeight)
        #expect(alto(necesidades(.previewSample), letra: .accessibility5) > WidgetSize.smallHeight)
    }

    @Test("El par comparte alto: a la que se le propone más, lo llena")
    func par_mismoAlto() {
        let par = HStack(alignment: .top, spacing: 0) {
            Color.clear.frame(height: 300)
            Color.clear.smallCardMinHeight()
        }
        .frame(width: 346)
        .fixedSize(horizontal: false, vertical: true)
        #expect(UIHostingController(rootView: par).sizeThatFits(in: CGSize(width: 346, height: 2_000)).height == 300)
    }

    @Test("Ninguna tarjeta pequeña del Panel vuelve al alto fijo, y la rejilla iguala las parejas")
    func sinAltoFijo() throws {
        for nombre in ["TagsPieWidget", "SubcategoriesPieWidget", "CategoriesPieWidget", "TopCategoriesWidget",
                       "TopSubcategoriesWidget", "WeekdayBarPanelWidget", "CashFlowWidget", "TrendsCarouselWidget",
                       "NeedTrendWidget"] {
            let codigo = try leerFuente("Yala/App/Views/Panel/\(nombre).swift")
            #expect(codigo.contains(".smallCardMinHeight("), "\(nombre) no crece con su contenido.")
            #expect(!codigo.contains("smallHeight"), "\(nombre) vuelve a fijar su alto.")
        }
        let rejilla = try leerFuente("Yala/App/Views/Panel/Components/PanelWidgetsGrid.swift")
        #expect(rejilla.contains(".fixedSize(horizontal: false, vertical: true)"))
        #expect(rejilla.components(separatedBy: "maxHeight: .infinity, alignment: .top)").count == 3)
    }
}

@Suite("Lote del Panel · Fechas de la gráfica del saldo")
struct FechasDelEjeTests {

    @Test("Si la primera y la última caben, la letra elegida")
    func caben() {
        #expect(TrendAxisFit.fontSize(natural: 40, edgeWidths: 180, available: 220) == 40)
        #expect(TrendAxisFit.fontSize(natural: 40, edgeWidths: 196, available: 220) == 40)
    }

    @Test("Si no caben, bajan lo justo y nunca por debajo de la letra normal")
    func noCaben() {
        #expect(TrendAxisFit.fontSize(natural: 40, edgeWidths: 392, available: 220) == 20)
        #expect(TrendAxisFit.fontSize(natural: 40, edgeWidths: 4_000, available: 220) == 11)
        #expect(TrendAxisFit.fontSize(natural: 40, edgeWidths: 0, available: 0) == 40)
    }

    @Test("Con etiquetas de media gráfica no queda ninguna en medio; con pequeñas, siguen todas")
    @MainActor
    func lasDeEnMedio() {
        let dia: TimeInterval = 86_400
        let fechas = (0..<5).map { Date(timeIntervalSince1970: 1_790_000_000 + Double($0) * 90 * dia) }
        let ancha = TrendAxisFit.labelFraction(labelWidth: 150, available: 200)
        #expect(ancha == 0.5)
        #expect(SmartAxisHelper.droppingCrowdedNeighbors(fechas, labelWidthFraction: ancha) == [fechas[0], fechas[4]])
        let estrecha = TrendAxisFit.labelFraction(labelWidth: 20, available: 200)
        #expect(SmartAxisHelper.droppingCrowdedNeighbors(fechas, labelWidthFraction: estrecha) == fechas)
        #expect(TrendAxisFit.labelFraction(labelWidth: 20, available: 0) == 0.5)
    }
}

@Suite("Lote del Panel · El signo de Entradas y salidas")
struct SignoDelFlujoTests {

    @Test("Lo que se pinta como cero no lleva signo", arguments: [0, 0.3, 0.49, -0.3, -0.49, -0.0] as [Double])
    func cero(valor: Double) {
        #expect(CashFlowWidget.barLabel(valor, plusSign: true) == "0")
        #expect(CashFlowWidget.barLabel(valor) == "0")
        #expect(CashFlowWidget.barLabel(valor, isEstimate: true, plusSign: true) == "≈ 0")
    }

    @Test("El resto, con el suyo", arguments: [
        (0.51, "+1"), (-0.51, "-1"), (12.4, "+12"), (-999, "-999"), (1_000, "+1K"), (-40_200, "-40K"),
    ] as [(Double, String)])
    func conSigno(valor: Double, texto: String) {
        #expect(CashFlowWidget.barLabel(valor, plusSign: true) == texto)
        #expect(CashFlowWidget.barLabel(valor) == texto.replacing("+", with: ""))
    }

    @Test("En el medio exacto, el signo acompaña a la cifra pintada", arguments: [0.5, -0.5] as [Double])
    func medio(valor: Double) {
        let texto = CashFlowWidget.barLabel(valor, plusSign: true)
        #expect(texto != "+0" && texto != "-0")
    }
}

@Suite("Lote del Panel · El chip de la ayuda")
@MainActor
struct ChipDeLaAyudaTests {

    private func medida(_ rotulo: String, letra: DynamicTypeSize) -> CGSize {
        let chip = FlowLayout(spacing: 8) {
            WidgetInfoChipView(chip: InfoChip(label: rotulo, tintKey: .neutral, systemImage: "calendar"))
        }
        .dynamicTypeSize(letra)
        return UIHostingController(rootView: chip).sizeThatFits(in: CGSize(width: 327, height: 5_000))
    }


    @Test("«Sigue el período elegido» al máximo pasa a otra línea; con texto normal, una sola")
    func envuelve() {
        let corto = medida("Sigue", letra: .accessibility5).height
        #expect(medida("Sigue el período elegido", letra: .accessibility5).height > corto * 1.5)
        #expect(medida("Sigue el período elegido", letra: .large).height == medida("Sigue", letra: .large).height)
    }
}

private func leerFuente(_ ruta: String) throws -> String {
    let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
}
