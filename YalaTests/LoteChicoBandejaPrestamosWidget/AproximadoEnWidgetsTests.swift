//
//  AproximadoEnWidgetsTests.swift
//  YalaTests
//
//  Card YAL-703: el «≈» del total de cada círculo se mide contra el neto que enseña, «Otros» lleva el suyo y los
//  presupuestos de los widgets siguen la regla de la fila del Panel.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote chico · «≈» en los widgets", .serialized)
@MainActor
struct AproximadoEnWidgetsTests {

    private let comida = Yala.Category(name: "PRUEBA-Comida", colorHex: "#111111", isIncome: false)
    private let viajes = Yala.Category(name: "PRUEBA-Viajes", colorHex: "#222222", isIncome: false)
    private static let dia = Date(timeIntervalSince1970: 1_770_000_000)

    private func tx(_ importe: Double, _ categoria: Yala.Category?, _ sub: Subcategory? = nil,
                    aproximado: Bool = false) -> TransactionItem {
        let item = TransactionItem(date: Self.dia, amount: importe, currencyCode: "USD", category: categoria,
                                   subcategory: sub, amountInPreferredCurrency: importe, preferredCurrencyCode: "USD")
        item.isExchangeRateProvisional = aproximado
        return item
    }

    private func foto(_ txs: [TransactionItem]) -> WidgetPeriodSummary {
        WidgetDataCache.buildPeriodSummary(
            transactions: txs, periodStart: Self.dia.addingTimeInterval(-60), periodEnd: Self.dia.addingTimeInterval(60),
            currencyCode: "USD", converter: MockCurrencyConverter())
    }

    // MARK: - El total contra el neto

    @Test("Con una devolución grande, el círculo marca su total aunque el gasto del período no llegue al 5 %")
    func devolucionGrande() {
        // Se movieron 1.960 y dudosos hay 40 (2 %); el centro dice 40.
        let resumen = foto([tx(-960, comida), tx(-40, viajes, aproximado: true), tx(960, comida)])
        #expect(resumen.expenseBreakdownTotal == 40)
        #expect(resumen.expenseIsApproximate == false, "control: contra los movimientos no pesa")
        #expect(resumen.expenseBreakdownIsApproximate == true)
        #expect(resumen.expenseSubcategoryBreakdownIsApproximate == true)
        #expect(resumen.expenseApproximateMagnitude == 40)
    }

    @Test("Todo exacto, o una parte por debajo del 5 % del neto: sin marca")
    func sinPeso() {
        let exacto = foto([tx(-960, comida), tx(960, comida), tx(-40, viajes)])
        #expect(exacto.expenseBreakdownIsApproximate == false)
        #expect(exacto.expenseSubcategoryBreakdownIsApproximate == false)
        let poco = foto([tx(-960, comida), tx(-40, viajes, aproximado: true)])
        #expect(poco.expenseBreakdownIsApproximate == false)
    }

    @Test("La marca del círculo es la de Distribución con los mismos movimientos")
    func comoDistribucion() {
        let casos = [
            [tx(-960, comida), tx(-40, viajes, aproximado: true), tx(960, comida)],
            [tx(-960, comida, aproximado: true), tx(500, comida), tx(-40, viajes)],
            [tx(-960, comida), tx(-40, viajes, aproximado: true)],
            [tx(300, comida, aproximado: true), tx(-40, viajes)],
        ]
        for movimientos in casos {
            for (slices, marca) in [(PieTotalApproximateMark.Slices.categories, foto(movimientos).expenseBreakdownIsApproximate),
                                    (.subcategories, foto(movimientos).expenseSubcategoryBreakdownIsApproximate)] {
                #expect(marca == PieTotalApproximateMark.marks(
                    transactions: movimientos, interval: DateInterval(start: Self.dia, duration: 1), currencyCode: "USD",
                    natures: nil, slices: slices, adjustment: .none, converter: MockCurrencyConverter()))
            }
        }
    }

    // MARK: - «Otros»

    private func otros(_ resumen: WidgetPeriodSummary, filas: Int) throws -> (importe: Double, aproximado: Double?) {
        let legend = WidgetInsightsLogic.pieLegend(
            resumen.topCategories, maxRows: filas, total: resumen.expenseBreakdownTotal ?? 0, amount: \.amount,
            percentage: \.percentage)
        let otros = try #require(legend.others)
        return (otros.amount, WidgetInsightsLogic.othersApproximateMagnitude(
            total: resumen.expenseApproximateMagnitude, shown: legend.shown.map(\.approximateMagnitude)))
    }

    @Test("«Otros» lleva lo dudoso de las filas que junta, no lo de las que se ven")
    func otrosSumaLoQueNoSeVe() throws {
        let c = (1...4).map { Yala.Category(name: "PRUEBA-\($0)", colorHex: "#111111", isIncome: false) }
        let dentro = try otros(foto([tx(-900, c[0]), tx(-500, c[1]), tx(-60, c[2], aproximado: true), tx(-40, c[3])]), filas: 3)
        #expect(dentro.importe == 100)
        #expect(dentro.aproximado == 60)
        let fuera = try otros(foto([tx(-900, c[0], aproximado: true), tx(-500, c[1]), tx(-60, c[2]), tx(-40, c[3])]), filas: 3)
        #expect(fuera.importe == 100)
        #expect(fuera.aproximado == 0)
    }

    @Test("En subcategorías, el gasto sin subcategoría va a «Otros» con su parte dudosa")
    func otrosCuentaLoSinSubcategoria() throws {
        let sub = Subcategory(name: "PRUEBA-Mercado", category: comida)
        let resumen = foto([tx(-100, comida, sub), tx(-50, comida, aproximado: true)])
        #expect(resumen.topSubcategories.map(\.approximateMagnitude) == [0])
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(
            total: resumen.expenseApproximateMagnitude, shown: resumen.topSubcategories.map(\.approximateMagnitude)) == 50)
    }

    @Test("Una foto de antes no trae las magnitudes: no se sabe, y no se marca")
    func fotoVieja() throws {
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: nil, shown: [0, 0]) == nil)
        #expect(WidgetInsightsLogic.othersApproximateMagnitude(total: 40, shown: [0, nil]) == nil)
        let presupuesto = try JSONDecoder().decode(WidgetBudget.self, from: Data("""
            {"id":"1","name":"PRUEBA","limitAmount":100,"spentAmount":20,"currencyCode":"PEN","periodType":"monthly",
             "percentUsed":20,"iconName":"cart","colorHex":"#111111"}
            """.utf8))
        #expect(presupuesto.spentIsApproximate == nil)
        #expect(presupuesto.remainingIsApproximate == nil)
        #expect(presupuesto.limitIsApproximate == nil)
        let resumen = try JSONDecoder().decode(WidgetPeriodSummary.self, from: Data("""
            {"totalIncome":0,"totalExpense":45.5,"netCashFlow":-45.5,"topCategories":[{"id":"1","name":"PRUEBA",
             "iconName":"cart","colorHex":"#111111","amount":45.5,"percentage":100}],"topSubcategories":[{"id":"1",
             "name":"PRUEBA","categoryName":"PRUEBA","colorHex":"#111111","amount":45.5,"percentage":100}],
             "cashFlowPoints":[]}
            """.utf8))
        #expect(resumen.expenseBreakdownIsApproximate == nil)
        #expect(resumen.expenseApproximateMagnitude == nil)
        #expect(resumen.topCategories.first?.approximateMagnitude == nil)
    }

    // MARK: - Presupuestos

    @Test("Lo gastado de un presupuesto llega a la foto con su parte dudosa, y las marcas son las del Panel")
    func presupuestoConSuParteDudosa() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "PRUEBA-Visa", currencyCode: "USD")
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Comida")
        let sub = makeTestSubcategory(context: context, name: "PRUEBA-Mercado", category: categoria)
        let ahora = Date.now
        let presupuesto = Budget(currencyCode: "USD", limitAmount: 100, name: "PRUEBA-Mercado",
                                 periodType: BudgetPeriodType.unique.rawValue,
                                 startDate: ahora.addingTimeInterval(-86_400), endDate: ahora.addingTimeInterval(86_400))
        context.insert(presupuesto)
        presupuesto.setFilters(accounts: [], subcategories: [sub], tags: [])
        // «XXX» no tiene tasa: entra 1 a 1 y es toda dudosa.
        for (importe, divisa) in [(-94.0, "USD"), (-2.0, "XXX")] {
            _ = makeTestTransaction(context: context, amount: importe, date: ahora, account: cuenta,
                                    category: categoria, subcategory: sub, currencyCode: divisa)
        }
        try context.save()
        let movimientos = try context.fetch(FetchDescriptor<TransactionItem>())
        let gastado = WidgetDataCache.calculateBudgetSpent(budget: presupuesto, transactions: movimientos)
        #expect(gastado.spent == 96)
        // 2 de 96 no marca lo gastado; de lo que queda, 4, es la mitad.
        let marcas = BudgetsViewModel.rowApproximateMarks(
            limit: 100, spent: gastado.spent, approximateMagnitude: gastado.approximateMagnitude)
        #expect(gastado.approximateMagnitude == 2)
        #expect(!marcas.spent)
        #expect(marcas.remaining)
    }
}

// MARK: - Lo que vive en la extensión (YalaTests no la compila)

@Suite("Lote chico · «≈» en los widgets, cableado de la extensión")
struct AproximadoEnWidgetsCableadoTests {

    private static func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") && !$0.isEmpty }.joined(separator: " ")
    }

    @Test("La foto lleva las marcas de cada presupuesto con la regla del Panel")
    func laFotoLlevaLasMarcas() throws {
        let app = try Self.fuente("Yala/Services/WidgetDataCache.swift")
        #expect(app.contains("limitApproximateMagnitude: limiteResultado.magnitudAproximada)"))
        #expect(app.contains("""
            spentIsApproximate: marcas.spent, remainingIsApproximate: marcas.remaining, \
            limitIsApproximate: limiteResultado.esAproximado
            """))
    }

    @Test("Los campos nuevos son opcionales también en la copia que lee el widget")
    func opcionalesEnElLector() throws {
        let widget = try Self.fuente("YalaWidgets/Services/WidgetDataService.swift")
        for campo in ["spentIsApproximate: Bool? = nil", "remainingIsApproximate: Bool? = nil",
                      "limitIsApproximate: Bool? = nil", "expenseBreakdownIsApproximate: Bool? = nil",
                      "expenseSubcategoryBreakdownIsApproximate: Bool? = nil", "expenseApproximateMagnitude: Double? = nil"] {
            #expect(widget.components(separatedBy: "var \(campo)").count == 2, "\(campo)")
        }
        #expect(widget.components(separatedBy: "var approximateMagnitude: Double? = nil").count == 3, "categoría y subcategoría")
    }

    @Test("«Otros» se mide con lo que no se ve, contra su importe, con el umbral de la app")
    func otrosEnLaExtension() throws {
        let widget = try Self.fuente("YalaWidgets/Services/WidgetDataService.swift")
        #expect(widget.contains("""
            static func othersIsApproximate(total: Double?, shown: [Double?], amount: Double) -> Bool { \
            guard let approximate = WidgetInsightsLogic.othersApproximateMagnitude(total: total, shown: shown) else { return false } \
            return marksApproximate(approximate: approximate, total: abs(amount)) }
            """))
        let vista = try Self.fuente("YalaWidgets/Views/WidgetCategoryBreakdown.swift")
        #expect(vista.components(separatedBy: "othersItem($0, shown: legend.shown, approximateMagnitude: approximateMagnitude)").count == 3)
        #expect(vista.contains("""
            isApproximate: WidgetDataService.othersIsApproximate( total: approximateMagnitude, \
            shown: shown.map(\\.approximateMagnitude), amount: others.amount)
            """))
    }

    @Test("Cada círculo lee la marca de SU desglose")
    func cadaCirculoLaSuya() throws {
        #expect(try Self.fuente("YalaWidgets/Widgets/CategoriesPieWidget.swift")
            .contains("expenseIsApproximate: summary?.breakdownIsApproximate ?? false"))
        #expect(try Self.fuente("YalaWidgets/Widgets/SubcategoriesPieWidget.swift")
            .contains("expenseIsApproximate: summary?.subcategoryBreakdownIsApproximate ?? false"))
        let enQueGastas = try Self.fuente("YalaWidgets/Widgets/EnQueGastasWidget.swift")
        #expect(enQueGastas.contains(
            "total = summary?.breakdownTotal ?? 0 totalIsApproximate = summary?.breakdownIsApproximate ?? false"))
        #expect(enQueGastas.contains("""
            total = summary?.subcategoryBreakdownTotal ?? 0 \
            totalIsApproximate = summary?.subcategoryBreakdownIsApproximate ?? false
            """))
    }

    @Test("Presupuestos: lo que queda, lo gastado y el límite, cada uno con su marca, en el pequeño y en las filas")
    func presupuestos() throws {
        let vista = try Self.fuente("YalaWidgets/Widgets/BudgetsWidget.swift")
        #expect(vista.components(separatedBy: "isEstimate: budget.remainingIsApproximate ?? false").count == 3)
        #expect(vista.components(separatedBy: """
            amountString(budget.spentAmount, isEstimate: budget.spentIsApproximate), \
            amountString(budget.limitAmount, isEstimate: budget.limitIsApproximate)
            """).count == 3)
        let bloqueo = try Self.fuente("YalaWidgets/Widgets/AccessoryWidgets.swift")
        #expect(bloqueo.contains("remainingIsApproximate: top.remainingIsApproximate ?? false"))
        #expect(bloqueo.contains("isEstimate: entry.remainingIsApproximate"))
    }
}
