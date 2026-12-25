//
//  WidgetEnQueGastasTests.swift
//  YalaTests
//
//  «En qué gastas» junta los cuatro widgets de categorías y subcategorías (card YAL-691). La cuenta se prueba llamando a
//  `pieLegend`, que es la que agrupa; lo que vive en la extensión, que `YalaTests` no compila, se fija leyendo su fuente.
//

import Foundation
import Testing

@testable import Yala

struct WidgetEnQueGastasTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// La fuente sin comentarios: una regla cumplida solo en un comentario no cuenta.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El cuerpo de `struct <name>`, hasta la llave que lo cierra en la primera columna.
    private static func body(of declaration: String, in path: String) throws -> String {
        let source = try code(path)
        let start = try #require(source.range(of: "struct \(declaration) {"), "\(declaration) ya no existe")
        let end = try #require(source.range(of: "\n}", range: start.upperBound..<source.endIndex))
        return String(source[start.upperBound..<end.lowerBound])
    }

    private static let widget = "YalaWidgets/Widgets/EnQueGastasWidget.swift"
    private static let pieces = "YalaWidgets/Views/WidgetCategoryBreakdown.swift"
    private static let bundle = "YalaWidgets/YalaWidgetsBundle.swift"

    // MARK: - Las filas más «Otros» suman el total

    private struct Case: CustomTestStringConvertible {
        let testDescription: String
        let amounts: [Double]
        let total: Double
    }

    /// `maxRows` recorre los tres repartos de la lista (4, 3 y 2 filas) y el del círculo (5).
    @Test(arguments: [
        Case(testDescription: "muchas categorías", amounts: [2_967, 2_720, 1_029, 900, 800, 700, 444], total: 9_560),
        Case(testDescription: "justo cuatro", amounts: [400, 300, 200, 100], total: 1_000),
        Case(testDescription: "una sola", amounts: [120], total: 120),
        Case(testDescription: "dos, y gasto sin subcategoría", amounts: [300, 200], total: 800),
        Case(testDescription: "cuatro, y gasto sin subcategoría", amounts: [400, 300, 200, 100], total: 1_500),
        Case(testDescription: "todo sin subcategoría", amounts: [], total: 640),
        Case(testDescription: "céntimos", amounts: [33.33, 33.33, 33.33, 0.01, 0.01], total: 100.01),
    ], [2, 3, 4, 5])
    private func lasFilasMasOtrosSumanElTotal(_ sample: Case, maxRows: Int) {
        let legend = WidgetInsightsLogic.pieLegend(
            sample.amounts, maxRows: maxRows, total: sample.total,
            amount: { $0 }, percentage: { WidgetInsightsLogic.breakdownPercentage($0, of: sample.total) }
        )
        let rows = legend.shown + (legend.others.map { [$0.amount] } ?? [])
        #expect(abs(rows.reduce(0, +) - sample.total) < 0.001)
        #expect(rows.count <= maxRows)

        let percentages = legend.shown.map { WidgetInsightsLogic.breakdownPercentage($0, of: sample.total) }
            + (legend.others.map { [$0.percentage] } ?? [])
        #expect(abs(percentages.reduce(0, +) - 100) < 0.001)
    }

    @Test func laLista_ensenaTresYOtros() throws {
        let legend = WidgetInsightsLogic.pieLegend(
            [500.0, 200, 150, 100, 50], maxRows: 4, total: 1_000, amount: { $0 }, percentage: { $0 / 10 }
        )
        #expect(legend.shown == [500, 200, 150])
        #expect(legend.others == .init(amount: 150, percentage: 15, count: 2))
        #expect(try Self.body(of: "WidgetSpendingList: View", in: Self.pieces).contains("static let maxRows = 4"))
    }

    @Test func laLista_agrupaContraElTotalYPintaOtros() throws {
        let list = try Self.body(of: "WidgetSpendingList: View", in: Self.pieces)
        #expect(list.contains("items, maxRows: maxRows, total: total, amount: \\.amount, percentage: \\.percentage"))
        #expect(list.contains("""
            legend.shown + (legend.others.map { \
            [WidgetPieBreakdown.othersItem($0, shown: legend.shown, approximateMagnitude: approximateMagnitude)] } ?? [])
            """))
        #expect(try Self.body(of: "EnQueGastasWidgetView: View", in: Self.widget)
            .contains("WidgetSpendingList(items: entry.items, total: entry.total,"))
    }

    @Test func cadaDesgloseSeMideContraSuTotal() throws {
        let provider = try Self.body(of: "EnQueGastasWidgetProvider: AppIntentTimelineProvider", in: Self.widget)
        let subcategories = try #require(provider.range(of: "case .subcategories:"))
        let first = provider[..<subcategories.lowerBound]
        let second = provider[subcategories.upperBound...]
        #expect(first.contains("summary?.topCategories") && first.contains("total = summary?.breakdownTotal ?? 0"))
        #expect(second.contains("summary?.topSubcategories") && second.contains("total = summary?.subcategoryBreakdownTotal ?? 0"))
        #expect(!provider.contains("totalExpense"), "el gasto con signo no cuadra con las filas si hay devoluciones")
    }

    /// Todo el gasto sin subcategoría no es «Sin gastos».
    @Test func sinFilasPeroConTotal_noEstaVacio() throws {
        #expect(try Self.code(Self.widget).contains(
            "var isEmpty: Bool { items.isEmpty && abs(total) < WidgetInsightsLogic.breakdownNoiseFloor }"))
    }

    // MARK: - La galería

    @Test func ofreceMedianoYGrande_yTomaElSitioDeLosCuatro() throws {
        let widget = try Self.body(of: "EnQueGastasWidget: Widget", in: Self.widget)
        #expect(widget.contains(#"let kind: String = "EnQueGastasWidget""#), "otro kind borra los que ya están puestos")
        #expect(widget.contains(".supportedFamilies([.systemMedium, .systemLarge])"))
        #expect(!widget.contains("disfavoredLocations"))

        let bundle = try Self.code(Self.bundle)
        let position = try #require(bundle.range(of: "        EnQueGastasWidget()"))
        for retired in ["TopCategoriesWidget", "TopSubcategoriesWidget", "CategoriesPieWidget", "SubcategoriesPieWidget"] {
            let old = try #require(bundle.range(of: "        \(retired)()"), "\(retired) salió del bundle: se congela")
            #expect(position.lowerBound < old.lowerBound)
        }
    }

    /// Sin tamaños o fuera del bundle, el que ya está puesto se congela con una cifra vieja.
    @Test(arguments: [
        ("TopCategoriesWidget", "[.systemMedium]"),
        ("TopSubcategoriesWidget", "[.systemMedium]"),
        ("CategoriesPieWidget", "[.systemLarge]"),
        ("SubcategoriesPieWidget", "[.systemLarge]"),
    ])
    func losCuatroSeOcultanSoloEnInicio_ySiguenVivos(name: String, families: String) throws {
        let body = try Self.body(of: "\(name): Widget", in: "YalaWidgets/Widgets/\(name).swift")
        #expect(body.contains("let kind: String = \"\(name)\""))
        #expect(body.contains(".supportedFamilies(\(families))"))
        #expect(body.contains(".disfavoredLocations([.homeScreen], for: \(families))"))
        #expect(body.contains("provider: \(name)Provider()"))
    }

    // MARK: - Las opciones y a dónde lleva

    @Test func arrancaEnCategorias_yConservaElPeriodo() throws {
        let intent = try Self.body(of: "EnQueGastasWidgetIntent: WidgetConfigurationIntent", in: Self.widget)
        #expect(intent.contains(#"@Parameter(title: "widget.spending.by", default: .categories)"#))
        #expect(intent.contains(#"@Parameter(title: "widget.period.type", default: .sameAsApp)"#))
    }

    @Test func cadaOpcionAbreLoSuyo() throws {
        let options = try Self.code("YalaWidgets/Intents/WidgetConfigOptions.swift")
        #expect(options.contains(#"case .categories: return "statistics/categories""#))
        #expect(options.contains("case .subcategories: return WidgetDeepLink.subcategories"))
        #expect(try Self.code(Self.widget).contains(".widgetURL(WidgetURLHelper.url(for: entry.breakdown.path))"))
    }

    /// El ojo de «Ocultar montos» va en `WidgetAmountText` (card YAL-688 y su PR): un monto escrito de otra forma quedaría a la vista.
    @Test func losMontosPasanPorWidgetAmountText() throws {
        #expect(try Self.body(of: "WidgetSpendingRow: View", in: Self.pieces).contains("WidgetAmountText("))
        for path in [Self.widget, Self.pieces] {
            let source = try Self.code(path)
            #expect(!source.contains("WidgetAmountSplitter") && !source.contains(".currency("))
        }
    }

    /// La marca «≈» que trae la foto llega al centro del círculo y a cada fila de categoría.
    @Test func laMarcaDeAproximadoLlegaAlTotalYALasFilas() throws {
        let source = try Self.code(Self.widget)
        let seguido = source.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(seguido.contains("total = summary?.breakdownTotal ?? 0 totalIsApproximate = summary?.breakdownIsApproximate ?? false"))
        #expect(seguido.contains("""
            total = summary?.subcategoryBreakdownTotal ?? 0 \
            totalIsApproximate = summary?.subcategoryBreakdownIsApproximate ?? false
            """))
        #expect(source.contains("totalIsApproximate: totalIsApproximate,"))
        #expect(source.contains("isEstimate: entry.totalIsApproximate"))
        #expect(source.contains("isApproximate: $0.isApproximate ?? false"))
        #expect(try Self.body(of: "WidgetSpendingRow: View", in: Self.pieces).contains("isEstimate: item.isApproximate"))
    }

    // MARK: - Los textos

    @Test func tieneNombreEnLos16Idiomas() throws {
        let resources = Self.root.appending(path: "YalaWidgets/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(languages.count == 16)
        for language in languages {
            let texts = try #require(NSDictionary(contentsOf: resources.appending(path: "\(language)/Localizable.strings")))
            for key in ["widget.spending.title", "widget.spending.desc", "widget.spending.by"] {
                let text = try #require(texts[key] as? String, "\(language) no tiene \(key)")
                #expect(!text.isEmpty)
            }
        }
        let neutral = try #require(NSDictionary(contentsOf: resources.appending(path: "es-419.lproj/Localizable.strings")))
        #expect(neutral["widget.spending.title"] as? String == "En qué gastas")
    }
}
