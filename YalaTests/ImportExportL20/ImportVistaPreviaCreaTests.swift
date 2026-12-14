//
//  ImportVistaPreviaCreaTests.swift
//  YalaTests
//
//  Lote L20, card YAL-88 (H17 de la auditoría del import): la vista previa dice qué categorías, subcategorías y etiquetas
//  va a crear, antes de importar. Antes las categorías y etiquetas aparecían después sin aviso.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Import L20 · La vista previa dice qué va a crear", .serialized)
@MainActor
struct ImportVistaPreviaCreaTests {

    @Test("Un archivo con una categoría, una subcategoría y una etiqueta nuevas las lista; lo que ya existe, no")
    func preview_listsNewCategoriesSubcategoriesAndTags() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        category("Comida", subs: ["Restaurante"], in: context)
        context.insert(Yala.Tag(name: "Viaje", colorHex: "#FF9F0A"))
        try context.save()

        let url = try write([
            "date,amount,currency,account,category,subcategory,tags",
            "2026-10-01,-12.50,PEN,Banco,comida,restaurante,viaje",
            "2026-10-02,-80.00,PEN,Banco,Mascotas,Veterinario,trabajo; Viaje",
            "2026-10-03,-30.00,PEN,Banco,Comida,Sushi,",
            "2026-10-04,-15.00,PEN,Banco,mascotas,veterinario,TRABAJO",
        ])
        defer { remove(url) }

        let preview = try await ImportPreviewService.preview(
            of: url, target: .accountColumn(allowedNewAccountKeys: nil), allowCreatingNewCategories: true,
            container: context.container)

        #expect(preview.count == 4)
        #expect(preview.creations.categories == ["Mascotas"])
        #expect(preview.creations.subcategories == ["Mascotas › Veterinario", "Comida › Sushi"])
        #expect(preview.creations.tags == ["trabajo"])
        #expect(try context.fetch(FetchDescriptor<Yala.Category>()).count == 1, "La vista previa no crea nada.")
        #expect(try context.fetch(FetchDescriptor<Yala.Tag>()).count == 1)
    }

    @Test("Sin nada nuevo, la vista previa no anuncia creaciones")
    func preview_withNothingNew_isEmpty() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        category("Comida", subs: ["Restaurante"], in: context)
        try context.save()

        let url = try write([
            "date,amount,currency,account,category,subcategory",
            "2026-10-01,-12.50,PEN,Banco,Comida,Restaurante",
        ])
        defer { remove(url) }
        let preview = try await ImportPreviewService.preview(
            of: url, target: .accountColumn(allowedNewAccountKeys: nil), allowCreatingNewCategories: true,
            container: context.container)
        #expect(preview.count == 1)
        #expect(preview.creations.isEmpty)
    }

    @Test("Lo creado sigue a las filas que entran: sin elegir la cuenta nueva, su categoría y su etiqueta no se anuncian")
    func creations_followTheChosenAccounts() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        category("Comida", subs: ["Restaurante"], in: context)
        try context.save()

        let url = try write([
            "date,amount,currency,account,category,subcategory,tags",
            "2026-10-01,-12.50,PEN,Banco,Comida,Pizza,",
            "2026-10-02,-80.00,PEN,Caja nueva,Mascotas,Veterinario,trabajo",
        ])
        defer { remove(url) }
        let preview = try await ImportPreviewService.preview(
            of: url, target: .accountColumn(allowedNewAccountKeys: nil), allowCreatingNewCategories: true,
            container: context.container)
        #expect(preview.creations.categories == ["Mascotas"])
        #expect(preview.creations.tags == ["trabajo"])

        let sinCaja = ImportPreviewLogic.applying(chosen: [], to: preview)
        #expect(sinCaja.creations.categories.isEmpty)
        #expect(sinCaja.creations.subcategories == ["Comida › Pizza"])
        #expect(sinCaja.creations.tags.isEmpty)
    }

    @Test("Los textos de la vista previa existen en los 16 idiomas y llevan la lista")
    func texts_existInEveryLanguage() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let resources = root.appendingPathComponent("Yala/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path)
            .filter { $0.hasSuffix(".lproj") }
        #expect(languages.count == 16)
        for language in languages {
            let file = resources.appendingPathComponent("\(language)/ExportarImportarIdaVuelta.strings")
            let text = try String(contentsOf: file, encoding: .utf8)
            for key in ["preview.newCategories", "preview.newSubcategories", "preview.newTags"] {
                let line = text.split(separator: "\n").first { $0.hasPrefix("\"exportarImportarIdaVuelta.\(key)\"") }
                #expect(line?.contains("%@") == true, "\(language): falta \(key) o no lleva %@")
            }
        }
    }

    // MARK: - Ayudantes

    @discardableResult
    private func account(_ name: String, _ currency: String, in context: ModelContext) -> Account {
        let account = Account(name: name, currencyCode: currency, colorHex: "#6366F1", iconName: "creditcard",
                              type: "General")
        context.insert(account)
        return account
    }

    private func category(_ name: String, subs: [String], in context: ModelContext) {
        let category = Yala.Category(name: name, colorHex: "#22AA88", isIncome: false)
        context.insert(category)
        for name in subs { context.insert(Subcategory(name: name, category: category)) }
    }

    private func write(_ lines: [String]) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("vista-previa-\(UUID().uuidString).csv")
        try Data(lines.joined(separator: "\n").utf8).write(to: url)
        return url
    }

    private func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Issue.record("ImportVistaPreviaCreaTests: Error: \(error)")
        }
    }
}
