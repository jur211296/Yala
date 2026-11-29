//
//  TextosGrandesCableadoTests.swift
//  YalaTests
//
//  Texto al máximo en Tendencias y Flujo de caja (encargo del 29-nov-2026, lo que dejó fuera «Arreglos 2.3 (2 de 3)»).
//  Lo visible lo prueban el XCUITest y las capturas en el iPhone SE; aquí se fija el cableado, para que un cambio de la
//  vista no devuelva el fallo sin que nadie lo vea:
//  - Tendencias: la cifra del saldo va sola a todo lo ancho con texto de accesibilidad (se cortaba en «S/ 7…70»); las
//    tarjetas de «Entradas y salidas» y la gráfica del día de la semana no pasan del mayor tamaño que no es de
//    accesibilidad o, la de entradas y salidas, del tamaño por defecto (las etiquetas se pisaban); y con texto de
//    accesibilidad solo lleva cifra la barra del día más caro.
//  - Flujo de caja: el icono de la línea sube encima del nombre (se partía con guion, «Manteni-miento») y el mes del
//    detalle de línea va solo, con las flechas debajo («noviem-bre»).
//  En los cinco sitios, el tamaño normal sigue por la rama de siempre.
//

import Foundation
import Testing

@Suite("Texto al máximo en Tendencias y Flujo de caja: cableado")
struct TextosGrandesCableadoTests {

    private static func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    /// El tramo de `text` entre `start` y `end` (excluido). Vacío si no están.
    private static func slice(_ text: String, from start: String, to end: String) -> String {
        guard let a = text.range(of: start), let b = text.range(of: end, range: a.upperBound..<text.endIndex) else {
            return ""
        }
        return String(text[a.lowerBound..<b.lowerBound])
    }

    /// Lo que sigue a la primera aparición de `marker` en `text`. Vacío si no está.
    private static func after(_ marker: String, in text: String) -> String {
        guard let range = text.range(of: marker) else { return "" }
        return String(text[range.upperBound...])
    }

    private static let trends = "Yala/App/Views/Statistics/TrendsTabView.swift"

    @Test func tendencias_elSaldo_conTextoDeAccesibilidad_vaSoloYLaVariacionDebajo() throws {
        let body = Self.slice(try Self.source(Self.trends), from: "private var chartCardBody", to: "if hasTrendData, canShowPreviousPeriod")
        #expect(!body.isEmpty)
        let accessibility = Self.slice(body, from: "if dynamicTypeSize.isAccessibilitySize {", to: "} else {")
        #expect(accessibility.contains("VStack(alignment: .leading"))
        #expect(accessibility.contains("chartCardKPIBlock(stacked: true)"))
        #expect(accessibility.contains("chartCardVariationBlock(alignment: .leading)"))
        // Tamaño normal: la fila de siempre, cifra a la izquierda y variación a la derecha.
        let normal = Self.after("} else {", in: body)
        #expect(normal.contains("HStack(alignment: .top)"))
        #expect(normal.contains("chartCardKPIBlock(stacked: false)"))
        #expect(normal.contains("Spacer()"))
        #expect(normal.contains("chartCardVariationBlock(alignment: .trailing)"))
    }

    @Test func tendencias_laCifraApilada_vaEnColumna_yLaDeSiempreEnFila() throws {
        let block = Self.slice(try Self.source(Self.trends), from: "private func chartCardKPIBlock", to: "private func chartCardVariationBlock")
        #expect(block.contains("AnyLayout(VStackLayout(alignment: .leading"))
        #expect(block.contains("AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DS.Spacing.xs))"))
        #expect(block.contains("let layout = stacked"))
    }

    @Test func tendencias_entradasYSalidas_seQuedaEnElTamanoPorDefecto() throws {
        let widget = Self.slice(try Self.source(Self.trends), from: "private var cashFlowWidget", to: "private var cashFlowAccountGroupingPicker")
        #expect(!widget.isEmpty)
        #expect(widget.contains(".dynamicTypeSize(...DynamicTypeSize.large)"))
        // El tope va sobre las tarjetas (el `Group` del `switch`), no sobre el título de la sección, que sigue creciendo.
        let title = Self.slice(widget, from: "Text(L10n.UXL11D.inAndOut)", to: "cashFlowViewSelector")
        #expect(!title.contains("dynamicTypeSize"))
        let cap = try #require(widget.range(of: ".dynamicTypeSize(...DynamicTypeSize.large)"))
        let lastCase = try #require(widget.range(of: "cashFlowByCurrencyCarousel"))
        #expect(lastCase.upperBound < cap.lowerBound)
    }

    @Test func tendencias_diaDeLaSemana_conTextoDeAccesibilidad_soloElDiaMasCaroLlevaCifra() throws {
        let card = Self.slice(try Self.source(Self.trends), from: "private var weekdayCardBody", to: "private func priciestText")
        #expect(card.contains("annotationTopCount: dynamicTypeSize.isAccessibilitySize ? 1 : nil"))
        #expect(card.contains(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)"))
    }

    @Test func flujo_laLinea_conTextoDeAccesibilidad_llevaElIconoEncimaDelNombre() throws {
        let row = try Self.source("Yala/App/Views/Reports/CashFlow/CashFlowDetailLineRow.swift")
        let leading = Self.slice(row, from: "AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.sm) {", to: "} trailing: {")
        let accessibility = Self.slice(leading, from: "if dynamicTypeSize.isAccessibilitySize {", to: "} else {")
        #expect(accessibility.contains("VStack(alignment: .leading"))
        #expect(accessibility.contains("categoryIcon"))
        #expect(accessibility.contains("lineTexts"))
        let normal = Self.slice(leading + "} trailing: {", from: "} else {", to: "} trailing: {")
        #expect(normal.contains("categoryIcon"))
        #expect(normal.contains("lineTexts"))
        #expect(!normal.contains("VStack"))
        // El nombre ya no se queda en dos líneas: sin el icono al lado, una palabra larga cabe entera.
        #expect(row.contains(".lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)"))
        // Y el nombre no pasa de `accessibility2`: al máximo, «Mantenimiento» no cabía ni con todo el ancho del SE.
        let name = Self.slice(row, from: "Text(lineResult.name)", to: "subtitle")
        #expect(name.contains(".dynamicTypeSize(...DynamicTypeSize.accessibility2)"))
    }

    @Test func flujo_elMesDelDetalleDeLinea_conTextoDeAccesibilidad_vaSoloConLasFlechasDebajo() throws {
        let sheet = try Self.source("Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift")
        let switcher = Self.slice(sheet, from: "private func monthSwitcher", to: "private func monthArrow")
        let accessibility = Self.slice(switcher, from: "if dynamicTypeSize.isAccessibilitySize {", to: "} else {")
        let title = try #require(accessibility.range(of: "title"))
        let arrows = try #require(accessibility.range(of: "HStack(spacing: DS.Spacing.sm)"))
        #expect(title.lowerBound < arrows.lowerBound, "el mes va encima de las flechas")
        #expect(accessibility.contains("cashflow_detail_previous_month"))
        #expect(accessibility.contains("cashflow_detail_next_month"))
        // Tamaño normal: flecha, mes, flecha en una fila.
        let normal = Self.after("} else {", in: switcher)
        let previous = try #require(normal.range(of: "cashflow_detail_previous_month"))
        let month = try #require(normal.range(of: "title"))
        let next = try #require(normal.range(of: "cashflow_detail_next_month"))
        #expect(previous.lowerBound < month.lowerBound && month.lowerBound < next.lowerBound)
    }
}
