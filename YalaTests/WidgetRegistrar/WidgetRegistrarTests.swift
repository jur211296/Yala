//
//  WidgetRegistrarTests.swift
//  YalaTests
//
//  «Registrar» junta los tres widgets de registro y «Últimos registros», y es el primero de la galería (card YAL-690).
//  `YalaTests` no compila `YalaWidgets`: se fija leyendo su fuente y sus textos.
//

import Foundation
import Testing

struct WidgetRegistrarTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// La fuente sin comentarios: una regla cumplida solo en un comentario no cuenta.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static let quick = "YalaWidgets/Widgets/QuickEntryWidgets.swift"
    private static let latest = "YalaWidgets/Widgets/LatestRecordsWidget.swift"

    /// El cuerpo de `struct <name>: Widget`, hasta la llave que lo cierra en la primera columna.
    private static func widget(_ name: String, in path: String) throws -> String {
        let source = try code(path)
        let start = try #require(source.range(of: "struct \(name): Widget {"), "\(name) ya no existe")
        let end = try #require(source.range(of: "\n}", range: start.upperBound..<source.endIndex))
        return String(source[start.upperBound..<end.lowerBound])
    }

    // MARK: - La galería

    @Test func registrarEsElPrimeroDeLaGaleria() throws {
        let bundle = try Self.code("YalaWidgets/YalaWidgetsBundle.swift")
        let first = try #require(bundle.firstMatch(of: /(\w+)\(\)/))
        #expect(first.1 == "QuickManualEntryWidget")
    }

    @Test func registrarConservaSuKind_yTieneLosTresTamanos() throws {
        let body = try Self.widget("QuickManualEntryWidget", in: Self.quick)
        #expect(body.contains(#"let kind: String = "QuickManualEntryWidget""#), "otro kind borra los que ya están puestos")
        #expect(body.contains(".supportedFamilies([.systemSmall, .systemMedium, .systemLarge])"))
        #expect(!body.contains("disfavoredLocations"))
    }

    /// Sin tamaños o fuera del bundle, el que ya está puesto se congela con una cifra vieja.
    @Test(arguments: [
        ("QuickVoiceEntryWidget", quick, "[.systemSmall]"),
        ("QuickImageEntryWidget", quick, "[.systemSmall]"),
        ("LatestRecordsWidget", latest, "[.systemMedium, .systemLarge]"),
    ])
    func losRetirados_seOcultanSoloEnInicio_ySiguenVivos(name: String, path: String, families: String) throws {
        let body = try Self.widget(name, in: path)
        #expect(body.contains("let kind: String = \"\(name)\""))
        #expect(body.contains(".supportedFamilies(\(families))"))
        #expect(body.contains(".disfavoredLocations([.homeScreen], for: \(families))"))
        #expect(try Self.code("YalaWidgets/YalaWidgetsBundle.swift").contains("\(name)()"))
    }

    @Test func losDeLaPantallaBloqueadaNoSeTocan() throws {
        #expect(try !Self.code("YalaWidgets/Widgets/AccessoryWidgets.swift").contains("disfavoredLocations"))
        let bundle = try Self.code("YalaWidgets/YalaWidgetsBundle.swift")
        for name in ["AccessoryBalanceWidget", "AccessoryExpenseWidget", "AccessoryBudgetWidget", "AccessoryNextPaymentWidget"] {
            #expect(bundle.contains("\(name)()"))
        }
    }

    // MARK: - El pequeño elige

    @Test func elPequenoAbreAManoDeFabrica_ySoloElEligeQueAbre() throws {
        let source = try Self.code(Self.quick)
        #expect(source.contains(#"@Parameter(title: "widget.quick.opens", default: .manual)"#))
        #expect(source.contains("When(widgetFamily: .equalTo, .systemSmall)"))
        let options = try Self.code("YalaWidgets/Intents/WidgetConfigOptions.swift")
        for (option, key) in [("manual", "manual"), ("voice", "voice"), ("image", "photo")] {
            #expect(options.contains("case .\(option): return .\(option)"))
            #expect(options.contains(".\(option): DisplayRepresentation(title: \"widget.quick.\(key)\")"))
        }
    }

    /// Voz y foto abren siempre lo mismo: con el intent de Registrar enseñarían una opción que no hace nada.
    @Test(arguments: ["QuickVoiceEntryWidget", "QuickImageEntryWidget"])
    func losRetiradosNoOfrecenLaOpcion(name: String) throws {
        #expect(try Self.widget(name, in: Self.quick).contains("intent: QuickEntryFixedWidgetIntent.self"))
    }

    // MARK: - El grande

    @Test func elGrandeEnsenaLoUltimo_conLaFilaDeUltimosRegistros() throws {
        let source = try Self.code(Self.quick)
        #expect(source.contains("static let recordLimit = 3"))
        // `getRecentTransactions` quita los ingresos en «Solo gastos»; `TransactionRowView` pinta el monto con
        // `WidgetAmountText`, que es quien obedece al ojo de «Ocultar montos».
        #expect(source.contains("WidgetDataService.getRecentTransactions(limit: Self.recordLimit)"))
        #expect(source.contains("TransactionRowView(transaction: transaction"))
        #expect(!source.contains("WidgetAmountSplitter"))
        let row = try Self.code(Self.latest)
        let start = try #require(row.range(of: "struct TransactionRowView: View {"))
        #expect(row[start.upperBound...].contains("WidgetAmountText("))
        #expect(source.contains("if entry.transactions.isEmpty"))
        #expect(source.contains(#"MonthSummaryLinks.url("records")"#))
    }

    // MARK: - Los textos

    @Test func seLlamaIgualEnTodosSusTamanos_enLos16Idiomas() throws {
        let resources = Self.root.appending(path: "YalaWidgets/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(languages.count == 16)
        for language in languages {
            let texts = try #require(NSDictionary(contentsOf: resources.appending(path: "\(language)/Localizable.strings")))
            let name = try #require(texts["widget.quick.title"] as? String)
            #expect(texts["widget.gallery.quickManual"] as? String == name, "\(language): la galería dice otro nombre")
            #expect(texts["widget.intent.quickEntry.title"] as? String == name, "\(language): la edición dice otro nombre")
            for key in ["widget.quick.opens", "widget.quick.latest"] {
                let text = try #require(texts[key] as? String, "\(language) no tiene \(key)")
                #expect(!text.isEmpty)
            }
        }
        for language in languages {
            let app = try #require(NSDictionary(
                contentsOf: Self.root.appending(path: "Yala/Resources/\(language)/Localizable.strings")))
            let widget = try #require(NSDictionary(contentsOf: resources.appending(path: "\(language)/Localizable.strings")))
            let step = try #require(app["pasos23.home.widget.step3"] as? String)
            let name = try #require(widget["widget.gallery.quickManual"] as? String)
            #expect(step.contains(name), "\(language): la guía de Primeros pasos manda a un widget que no existe")
        }
        let neutral = try #require(NSDictionary(contentsOf: resources.appending(path: "es-419.lproj/Localizable.strings")))
        #expect(neutral["widget.quick.title"] as? String == "Registrar")
    }
}
