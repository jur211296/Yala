//
//  GaleriaDeInicioTests.swift
//  YalaTests
//
//  La galería de widgets tras el recorte (card YAL-693, opción A de Jürgen del 22-dic-2026): ocho en la pantalla de
//  inicio, «Registrar» primero, y los cuatro de la pantalla bloqueada como estaban. Un widget nuevo o retirado se decide
//  con él y cambia estas listas. `YalaTests` no compila `YalaWidgets`: se lee su fuente.
//

import Foundation
import Testing

/// Lee las fuentes y los textos de la extensión de widgets.
enum FuentesDeWidgets {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Sin comentarios: una regla cumplida solo en un comentario no cuenta.
    static func code(_ path: String) throws -> String {
        try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El cuerpo de una declaración, hasta la llave que la cierra con la misma sangría.
    static func body(of declaration: String, in source: String) throws -> String {
        let start = try #require(source.range(of: declaration), "no existe «\(declaration)»")
        let line = source[..<start.lowerBound].split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
        let indent = String(line.prefix { $0 == " " })
        let end = try #require(source.range(of: "\n\(indent)}", range: start.upperBound..<source.endIndex))
        return String(source[start.upperBound..<end.lowerBound])
    }

    /// Todas las fuentes de los widgets, juntas.
    static func allWidgets() throws -> String {
        let folder = root.appending(path: "YalaWidgets/Widgets")
        return try FileManager.default.contentsOfDirectory(atPath: folder.path())
            .filter { $0.hasSuffix(".swift") }.sorted()
            .map { try code("YalaWidgets/Widgets/\($0)") }
            .joined(separator: "\n")
    }

    static func languages() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "YalaWidgets/Resources").path())
            .filter { $0.hasSuffix(".lproj") }.sorted()
    }

    static func texts(_ language: String, target: String = "YalaWidgets") throws -> [String: String] {
        let url = root.appending(path: "\(target)/Resources/\(language)/Localizable.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String], "\(target)/\(language)")
    }
}

struct GaleriaDeInicioTests {

    /// Los ocho, en el orden de la galería, con sus páginas.
    static let inicio: [(name: String, families: String, pages: Int)] = [
        ("QuickManualEntryWidget", "[.systemSmall, .systemMedium, .systemLarge]", 3),
        ("BalanceWidget", "[.systemSmall, .systemMedium]", 2),
        ("BudgetsWidget", "[.systemSmall, .systemMedium, .systemLarge]", 3),
        ("ExpenseWidget", "[.systemSmall, .systemMedium]", 2),
        ("EnQueGastasWidget", "[.systemMedium, .systemLarge]", 2),
        ("ScheduledPaymentsWidget",
         "WidgetFamilies.addingExtraLargePortrait([.systemSmall, .systemMedium, .systemLarge])", 4),
        ("GroupsWidget", "[.systemMedium, .systemLarge]", 2),
        ("MonthSummaryWidget", "WidgetFamilies.addingExtraLargePortrait([.systemExtraLarge])", 1),
    ]

    static let bloqueada: [(name: String, families: String)] = [
        ("AccessoryBalanceWidget", "[.accessoryCircular]"),
        ("AccessoryExpenseWidget", "[.accessoryCircular]"),
        ("AccessoryBudgetWidget", "[.accessoryRectangular, .accessoryCircular]"),
        ("AccessoryNextPaymentWidget", "[.accessoryRectangular]"),
    ]

    static let retirados = [
        "CashFlowWidget", "LatestRecordsWidget", "TopCategoriesWidget", "TopSubcategoriesWidget", "CategoriesPieWidget",
        "SubcategoriesPieWidget", "QuickVoiceEntryWidget", "QuickImageEntryWidget",
    ]

    private static func widget(_ name: String) throws -> String {
        try FuentesDeWidgets.body(of: "struct \(name): Widget {", in: FuentesDeWidgets.allWidgets())
    }

    /// Los widgets del bundle, en orden (sin tarjetas en vivo ni botones del Centro de Control).
    private static func bundle() throws -> [String] {
        try FuentesDeWidgets.code("YalaWidgets/YalaWidgetsBundle.swift")
            .matches(of: /(\w+Widget)\(\)/).map { String($0.1) }
    }

    @Test func laGaleriaDeInicioOfreceOcho_enSuOrden() throws {
        let offered = try Self.bundle().filter {
            let body = try Self.widget($0)
            return !body.contains("disfavoredLocations") && !body.contains(".accessory")
        }
        #expect(offered == Self.inicio.map(\.name))
        #expect(offered.count == 8)
    }

    @Test func cadaUnoTieneSusTamanos_yEnTotalSon19Paginas() throws {
        for item in Self.inicio {
            #expect(try Self.widget(item.name).contains(".supportedFamilies(\(item.families))"), "\(item.name)")
        }
        #expect(Self.inicio.map(\.pages).reduce(0, +) == 19)
    }

    @Test func laPantallaBloqueadaOfreceLosCuatroDeSiempre() throws {
        let locked = try Self.bundle().filter { try Self.widget($0).contains(".accessory") }
        #expect(locked == Self.bloqueada.map(\.name))
        for item in Self.bloqueada {
            let body = try Self.widget(item.name)
            #expect(body.contains(".supportedFamilies(\(item.families))"), "\(item.name)")
            #expect(!body.contains("disfavoredLocations"), "\(item.name)")
        }
    }

    /// Fuera del bundle o sin tamaños, el que ya está puesto se congela con una cifra vieja.
    @Test func losRetiradosSiguenVivos_ocultosSoloEnInicio() throws {
        let hidden = try Self.bundle()
            .filter { name in !Self.inicio.contains { $0.name == name } && !Self.bloqueada.contains { $0.name == name } }
        #expect(hidden.sorted() == Self.retirados.sorted())
        for name in Self.retirados {
            let body = try Self.widget(name)
            #expect(body.contains("let kind: String = \"\(name)\""), "\(name) cambió de kind")
            #expect(body.contains(".disfavoredLocations([.homeScreen], for: "), "\(name)")
            #expect(!body.contains(".supportedFamilies([])"), "\(name)")
        }
    }

    // MARK: - Los nombres

    /// El nombre de la galería, el de la cabecera y el de la edición son uno.
    @Test func ningunWidgetSeLlamaDeDosFormas_enLos16Idiomas() throws {
        let names = [
            ["widget.gallery.quickManual", "widget.quick.title", "widget.intent.quickEntry.title"],
            ["widget.gallery.balance", "widget.ui.balance", "widget.intent.balance.title"],
            ["widget.gallery.budgets", "widget.ui.budgets", "widget.intent.budgets.title"],
            ["widget.gallery.expense", "widget.ui.expenses", "widget.intent.expense.title"],
            ["widget.gallery.scheduledPayments", "widget.ui.upcomingPayments", "widget.intent.scheduledPayments.title"],
            ["widget.gallery.monthSummary", "widget.ui.monthSummary"],
        ]
        let languages = try FuentesDeWidgets.languages()
        #expect(languages.count == 16)
        for language in languages {
            let texts = try FuentesDeWidgets.texts(language)
            for keys in names {
                let values = try keys.map { try #require(texts[$0], "\(language) \($0)") }
                #expect(Set(values).count == 1, "\(language): \(values)")
            }
        }
    }

    /// La ayuda sobre poner un widget no manda a buscar «Últimos registros», que ya no está.
    @Test func laAyudaNoNombraUnWidgetRetirado() throws {
        for language in try FuentesDeWidgets.languages() {
            let answer = try #require(FuentesDeWidgets.texts(language, target: "Yala")["l15.faq.widgets.a"])
            let retired = try #require(FuentesDeWidgets.texts(language)["widget.gallery.latestRecords"])
            #expect(!answer.localizedCaseInsensitiveContains(retired), "\(language)")
        }
        let neutral = try #require(FuentesDeWidgets.texts("es-419.lproj", target: "Yala")["l15.faq.widgets.a"])
        #expect(neutral.contains("registrar") && neutral.contains("presupuestos") && neutral.contains("pagos planificados"))
    }

    // MARK: - Los datos de ejemplo

    private static func placeholder(_ type: String) throws -> String {
        try FuentesDeWidgets.body(of: "static var placeholder: \(type) {", in: FuentesDeWidgets.allWidgets())
    }

    private static func numbers(_ label: String, in source: String) throws -> [Double] {
        let pattern = try Regex("\\b\(label): (-?[0-9_.]+)", as: (Substring, Substring).self)
        return source.matches(of: pattern).compactMap { Double($0.output.1.replacingOccurrences(of: "_", with: "")) }
    }

    @Test func losEjemplosDeLaGaleriaCuadranEntreSi() throws {
        let balance = try Self.placeholder("BalanceEntry")
        let expense = try Self.placeholder("ExpenseEntry")
        let spending = try Self.placeholder("EnQueGastasEntry")
        let summary = try Self.placeholder("MonthSummaryEntry")

        #expect(try Self.numbers("balance", in: summary) == [12_500])
        #expect(try Self.numbers("balance", in: balance) == [12_500])

        #expect(try Self.numbers("totalExpense", in: expense) == [3_250])
        #expect(try Self.numbers("totalExpense", in: summary) == [3_250])
        #expect(try Self.numbers("total", in: spending) == [3_250])
        let categories = try Self.numbers("amount", in: spending)
        #expect(categories.reduce(0, +) == 3_250)
        #expect(try Self.numbers("amount", in: summary) == categories)

        let income = try Self.numbers("income", in: expense)
        let net = try Self.numbers("net", in: expense)
        #expect(try Self.numbers("totalIncome", in: summary) == income)
        #expect(try Self.numbers("netCashFlow", in: summary) == net)
        #expect(try Self.numbers("change", in: balance) == net, "el saldo sube en el mes lo que dice el neto")
        #expect(income == [5_000] && net == [1_750])
    }

    /// Lo gastado de cada presupuesto es lo que «En qué gastas» dice de esa categoría.
    @Test func losPresupuestosDeEjemploGastanLoQueSuCategoria() throws {
        func names(_ source: String) -> [String] { source.matches(of: /name: "([^"]+)"/).map { String($0.1) } }
        let spending = try Self.placeholder("EnQueGastasEntry")
        let byCategory = Dictionary(uniqueKeysWithValues: zip(names(spending), try Self.numbers("amount", in: spending)))
        let budgets = try Self.placeholder("BudgetsEntry")
        let spent = try Self.numbers("spentAmount", in: budgets)
        let limits = try Self.numbers("limitAmount", in: budgets)
        let percents = try Self.numbers("percentUsed", in: budgets)
        try #require(names(budgets).count == 6 && spent.count == 6 && limits.count == 6 && percents.count == 6)
        for (index, name) in names(budgets).enumerated() {
            #expect(byCategory[name] == spent[index], "\(name)")
            #expect((spent[index] / limits[index] * 100).rounded() == percents[index], "\(name)")
        }
        #expect(percents == percents.sorted(by: >), "el pequeño enseña el primero: el que va más justo")
    }

    @Test func loQueFaltaPagarEsLaSumaDeLosPagosDeEjemplo() throws {
        let payments = try Self.placeholder("ScheduledPaymentsEntry")
        let sum = try Self.numbers("amount", in: payments).reduce(0, +)
        let left = try #require(Self.numbers("remainingToPay", in: payments).first)
        #expect(abs(sum - left) < 0.005)
    }
}
