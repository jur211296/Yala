//
//  BancoEnDisco.swift
//  YalaTests
//
//  El montaje de las pruebas de «Importar» en su propio contexto (card YAL-102): un almacén en DISCO con los tres
//  ficheros de la app, una cuenta y las categorías del CSV de ejemplo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
final class BancoEnDisco {
    let dir: URL
    /// `mainContext` no retiene su contenedor: sin esto, el almacén se suelta al salir del `init`.
    let container: ModelContainer
    let context: ModelContext
    let cuenta: Account
    let moneda: String
    private let registroDeAntes: URL
    private let preferidaDeAntes: String?

    init(moneda: String = "PEN") throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("YAL102-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let carpeta = dir
        func config(_ nombre: String, _ schema: Schema) -> ModelConfiguration {
            ModelConfiguration("YAL102-\(nombre)", schema: schema,
                               url: carpeta.appendingPathComponent("\(nombre).sqlite"), cloudKitDatabase: .none)
        }
        container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: config("personal", SwiftDataConfiguration.personalSchema),
            config("groups", SwiftDataConfiguration.groupsSchema), config("meta", SwiftDataConfiguration.syncMetaSchema))
        // El contexto principal de verdad: es el que lee la app mientras el import guarda por su lado.
        context = container.mainContext
        context.autosaveEnabled = false
        self.moneda = moneda
        cuenta = Account(name: "Banco", currencyCode: moneda, colorHex: "#6366F1", iconName: "creditcard", type: "General")
        context.insert(cuenta)
        for index in 0..<10 {
            let category = Yala.Category(name: "Cat \(index)", colorHex: "#22AA88", isIncome: index == 0)
            context.insert(category)
            for sub in 0..<3 { context.insert(Subcategory(name: "Sub \(index).\(sub)", category: category)) }
        }
        // Una fila de tasas por día, como tras usar la app dos años.
        if moneda != "PEN" {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .gmt
            formatter.dateFormat = "yyyy-MM-dd"
            let start = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1)) ?? .distantPast
            for dia in 0..<702 {
                let date = calendar.date(byAdding: .day, value: dia, to: start) ?? start
                context.insert(try ExchangeRate(
                    dateKey: formatter.string(from: date), base: "USD",
                    ratesDictionary: ["USD": 1, "PEN": 3.5 + Double(dia) / 1_000, "EUR": 0.9]))
            }
        }
        try context.save()
        // Lo global, detrás del último `try`: si el montaje falla, no hay nada que devolver a su sitio.
        // La moneda preferida, fija: en un simulador limpio sale de la región.
        preferidaDeAntes = UserDefaults.standard.string(forKey: CurrencyDefaults.preferredCurrencyKey)
        UserDefaults.standard.set("PEN", forKey: CurrencyDefaults.preferredCurrencyKey)
        registroDeAntes = ImportUndoService.fileURL
        ImportUndoService.fileURL = dir.appendingPathComponent("deshacer").appendingPathComponent("ultimo.json")
    }

    func retirar() {
        ImportUndoService.forget()
        ImportUndoService.fileURL = registroDeAntes
        UserDefaults.standard.set(preferidaDeAntes, forKey: CurrencyDefaults.preferredCurrencyKey)
        discardTestStoreDirectory(dir)
    }

    func escribirCSV(filas: Int) throws -> URL {
        try escribirCSV(ImportarLote1MedicionTests.csv(rows: filas).replacingOccurrences(of: ",PEN,", with: ",\(moneda),"))
    }

    func escribirCSV(_ texto: String) throws -> URL {
        let url = dir.appendingPathComponent("\(UUID().uuidString).csv")
        try texto.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// «Importar» tal como lo lanza la hoja. Un solo sitio, para que el antes y el después midan lo mismo.
    func importarComoLaHoja(
        url: URL, tabla: ImportTable? = nil, saltaRepetidas: Bool = true, seams: ImportFueraDelHilo.Seams = .init()
    ) async throws -> ImportSummary {
        try await ImportFueraDelHilo.importAndSave(
            from: url, destination: .account(cuenta), in: context, skippingDuplicates: saltaRepetidas,
            preparedTable: tabla, remembersForUndo: true, seams: seams)
    }

    /// El mismo import por la vía de antes: en el contexto de la pantalla, sin soltar el hilo principal.
    func importarEnElPrincipal(url: URL, saltaRepetidas: Bool = true) async throws -> TransactionImportResult {
        try await ImportUndoService.importAndRemember(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .account(self.cuenta), in: self.context, allowCreatingNewCategories: true,
                skippingInvalidRows: true, skippingDuplicates: saltaRepetidas)
        }
    }
}
