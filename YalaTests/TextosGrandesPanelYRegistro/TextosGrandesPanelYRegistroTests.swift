//
//  TextosGrandesPanelYRegistroTests.swift
//  YalaTests
//
//  Texto grande en el Panel y Nuevo registro (29-nov-2026). Las dos reglas nuevas: cuándo la cápsula de moneda sube
//  encima del monto y cuánto baja su letra, y cuántas columnas caben en el filtro de categorías sin partir una palabra
//  con guion. Más el cableado de lo que no tiene lógica propia (el par del Panel, el eje de «Entradas y salidas», el
//  selector de Tendencias y el grupo del Flujo).
//

import CoreGraphics
import Foundation
import Testing
@testable import Yala

@Suite("La cápsula de moneda y el monto con texto de accesibilidad")
struct AmountCapsuleRowFitTests {

    @Test("En fila si caben los dos con su espacio")
    func inlineWhenItFits() {
        #expect(AmountCapsuleRowFit.isInline(widths: [70, 250], spacing: 8, available: 330))
        #expect(!AmountCapsuleRowFit.isInline(widths: [70, 260], spacing: 8, available: 330))
    }

    @Test("Si cabe en fila, la letra de siempre")
    func fitsInline() {
        // 402 de fila, cápsula de 90, 8 de espacio y 16 de margen: 288 para el monto; a 1 pt mide 3, caben 96.
        #expect(AmountCapsuleRowFit.fontSize(preferred: 89, widthPerPoint: 3, rowWidth: 402, capsuleWidth: 90,
                                             spacing: 8, margin: 16) == 89)
    }

    @Test("«S/ ▾ 0.00» en el SE a AX5: baja un poco la letra y sigue en fila")
    func shrinksALittleToStayInline() {
        // 343 de fila, cápsula de 80: 239 para el monto; a 1 pt mide 3,2, caben 74 (el 83 % de 89).
        #expect(AmountCapsuleRowFit.fontSize(preferred: 89, widthPerPoint: 3.2, rowWidth: 343, capsuleWidth: 80,
                                             spacing: 8, margin: 16) == 74)
    }

    @Test("«Fr. ▾ 1,249.50» a AccessibilityXL: haría falta bajar demasiado, así que se apila y cabe solo en la fila")
    func stacksWhenItWouldShrinkTooMuch() {
        // 370 de fila, cápsula de 100: 246 para el monto; a 1 pt mide 5, caben 49 (el 55 % de 89). Apilado: 354 / 5 = 70.
        #expect(AmountCapsuleRowFit.fontSize(preferred: 89, widthPerPoint: 5, rowWidth: 370, capsuleWidth: 100,
                                             spacing: 8, margin: 16) == 70)
    }

    @Test("Sin ancho medido, la de siempre")
    func noWidthKeepsPreferred() {
        #expect(AmountCapsuleRowFit.fontSize(preferred: 89, widthPerPoint: 5, rowWidth: 0, capsuleWidth: 0,
                                             spacing: 8, margin: 16) == 89)
    }
}

@Suite("Columnas del filtro de categorías sin partir palabras")
struct QuickCategoryGridFitTests {

    @Test("Si la palabra más larga cabe en la tarjeta, las columnas de siempre")
    func keepsBaseWhenItFits() {
        // 343 de ancho y 3 columnas: tarjetas de 109, 93 para el texto.
        #expect(QuickCategoryGridFit.columns(base: 3, longestWordWidth: 90, gridWidth: 343, spacing: 8,
                                             tilePadding: 8) == 3)
    }

    @Test("«Entretenimiento» en el iPhone SE: una columna menos")
    func dropsAColumnWhenTheWordDoesNotFit() {
        #expect(QuickCategoryGridFit.columns(base: 3, longestWordWidth: 98, gridWidth: 343, spacing: 8,
                                             tilePadding: 8) == 2)
    }

    @Test("Nunca menos de una, y sin ancho medido las de siempre")
    func bounds() {
        #expect(QuickCategoryGridFit.columns(base: 3, longestWordWidth: 900, gridWidth: 343, spacing: 8,
                                             tilePadding: 8) == 1)
        #expect(QuickCategoryGridFit.columns(base: 3, longestWordWidth: 900, gridWidth: 0, spacing: 8,
                                             tilePadding: 8) == 3)
    }

    @Test("La palabra más larga se mide por palabras, no por el nombre entero")
    func longestWordIsPerWord() {
        let width = QuickCategoryGridFit.longestWordWidth(in: ["Mascotas y animales", "Entretenimiento"]) {
            CGFloat($0.count)
        }
        #expect(width == 15)
    }
}

@Suite("Cableado del texto grande en el Panel, Tendencias y el Flujo")
struct TextosGrandesPanelYRegistroWiringTests {

    private func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    @Test("El par del Panel mide el alto del más alto y los dos lo llenan")
    func panelPairEqualHeights() throws {
        let section = try source("Yala/App/Views/Panel/Sections/PanelThematicSection.swift")
        #expect(section.contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)"))
        #expect(section.contains(".fixedSize(horizontal: false, vertical: true)"))
        let scheduled = try source("Yala/App/Views/Panel/ScheduledPaymentsWidget.swift")
        #expect(scheduled.contains(".frame(minHeight: size == .small ? WidgetSize.smallHeight : nil)"))
        #expect(!scheduled.contains(".frame(height: size == .small ? WidgetSize.smallHeight : nil)"))
        let budgets = try source("Yala/App/Views/Panel/BudgetsWidget.swift")
        #expect(budgets.contains("max(minHeight, ideal.height, offered)"))
        #expect(budgets.contains(".dynamicTypeSize(...DynamicTypeSize.accessibility1)"))
    }

    @Test("El eje de «Entradas y salidas» quita las fechas que se pisan, quedándose la primera y la última")
    func cashFlowAxisDropsCollidingLabels() throws {
        let widget = try source("Yala/App/Views/Panel/CashFlowWidget.swift")
        #expect(widget.contains("collisionResolution: .greedy("))
        #expect(widget.contains("priority: date == centeredDates.first || date == centeredDates.last ? 1 : 0"))
    }

    @Test("El selector de «Entradas y salidas» se apila con texto de accesibilidad")
    func trendsSelectorStacks() throws {
        let trends = try source("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(trends.contains("AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.sm))"))
    }

    @Test("El grupo del Flujo pone el icono encima del nombre y topa el nombre en accessibility2")
    func cashFlowGroupHeader() throws {
        let group = try source("Yala/App/Views/Reports/CashFlow/DetalleMes/FlujoDetalleMesGrupoView.swift")
        #expect(group.contains(".dynamicTypeSize(...DynamicTypeSize.accessibility2)"))
    }

    @Test("La fila del monto usa el layout que apila y la letra ajustada")
    func amountRowWiring() throws {
        let form = try source("Yala/App/Views/Transactions/NewTransactionView.swift")
        #expect(form.contains("AmountCapsuleRowLayout("))
        #expect(form.contains(".font(.system(size: fittedAmountFontSize, weight: .bold, design: .rounded))"))
    }
}
