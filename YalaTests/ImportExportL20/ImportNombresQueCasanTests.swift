//
//  ImportNombresQueCasanTests.swift
//  YalaTests
//
//  Lote L20, card YAL-87 (H16 de la auditoría del import): al importar, las categorías, subcategorías y etiquetas casan
//  sin distinguir mayúsculas, tildes ni espacios de más, y se usa la que ya existe con su nombre. Antes, «comida» no era
//  «Comida»: con «Crear categorías que falten» apagado la fila se rechazaba y encendido se creaba otra igual.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Import L20 · Nombres que casan sin mayúsculas, tildes ni espacios de más", .serialized)
@MainActor
struct ImportNombresQueCasanTests {

    // MARK: - La clave de comparación

    @Test("«comida», «Comida », «COMIDA» y «Comida  rápida» con tildes o sin ellas son el mismo nombre; la ñ no se pliega")
    func key_foldsCaseAccentsAndSpaces() {
        typealias M = ImportNameMatching
        #expect(M.matches("comida", "Comida"))
        #expect(M.matches("  COMIDA  ", "Comida"))
        #expect(M.matches("Café", "cafe"))
        #expect(M.matches("Educación", "EDUCACION"))
        #expect(M.matches("Comida  rápida", "comida rapida"))
        #expect(!M.matches("Año", "Ano"))
        #expect(M.matches("AÑO", "año"))
        #expect(!M.matches("Comida", "Comidas"))
    }

    // MARK: - Categorías y subcategorías

    @Test("Con «Crear categorías que falten» apagado, «comida › restaurante» entra en «Comida › Restaurante»")
    func strictMode_matchesExistingCategoryIgnoringCaseAndSpaces() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        let (comida, restaurante) = category("Comida", isIncome: false, subs: ["Restaurante"], in: context)
        let (educacion, colegio) = category("Educación", isIncome: false, subs: ["Colegio"], in: context)
        try context.save()

        let result = try await importCSV([
            "date,amount,currency,account,category,subcategory",
            "2026-10-01,-12.50,PEN,Banco,comida,restaurante",
            "2026-10-02,-8.00,PEN,Banco,COMIDA , Restaurante ",
            "2026-10-03,-20.00,PEN,Banco,educacion,COLEGIO",
        ], allowCreating: false, in: context)

        #expect(result.failures.isEmpty)
        #expect(result.createdCount == 3)
        let back = try context.fetch(FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)]))
        #expect(back.prefix(2).allSatisfy { $0.category === comida && $0.subcategory === restaurante })
        #expect(back.last?.category === educacion && back.last?.subcategory === colegio)
        #expect(try context.fetch(FetchDescriptor<Yala.Category>()).count == 2, "No se crea ninguna categoría.")
    }

    @Test("Con «Crear» encendido, «comida» usa la «Comida» que existe y no crea otra; una subcategoría nueva se crea una vez")
    func createMode_reusesExistingCategory_andCreatesTheSubcategoryOnce() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        let (comida, _) = category("Comida", isIncome: false, subs: ["Restaurante"], in: context)
        try context.save()

        let result = try await importCSV([
            "date,amount,currency,account,category,subcategory",
            "2026-10-01,-12.50,PEN,Banco,comida,Sushi",
            "2026-10-02,-8.00,PEN,Banco,Comida ,sushi",
            "2026-10-03,-9.00,PEN,Banco,COMIDA,SÚSHI",
        ], allowCreating: true, in: context)

        #expect(result.failures.isEmpty)
        #expect(result.createdCount == 3)
        let categories = try context.fetch(FetchDescriptor<Yala.Category>())
        #expect(categories.count == 1)
        #expect(categories.first?.name == "Comida", "Se conserva el nombre que ya existía en la app.")
        let nuevas = try context.fetch(FetchDescriptor<Subcategory>())
            .filter { $0.category === comida && $0.name != "Restaurante" }
        #expect(nuevas.map(\.name) == ["Sushi"], "La subcategoría nueva se crea una sola vez, con el primer nombre.")
    }

    // MARK: - Etiquetas

    @Test("Una etiqueta casa sin mayúsculas; una archivada con ese nombre se reutiliza y vuelve a estar activa")
    func tags_matchIgnoringCase_andReuseArchived() async throws {
        let context = try makeTestContext()
        account("Banco", "PEN", in: context)
        _ = category("Comida", isIncome: false, subs: ["Restaurante"], in: context)
        let viaje = Yala.Tag(name: "Viaje", colorHex: "#FF9F0A", isActive: false)
        let trabajo = Yala.Tag(name: "Trabajo", colorHex: "#0A84FF")
        context.insert(viaje)
        context.insert(trabajo)
        try context.save()

        let result = try await importCSV([
            "date,amount,currency,account,category,subcategory,tags",
            "2026-10-01,-12.50,PEN,Banco,Comida,Restaurante,viaje; VIAJE",
            "2026-10-02,-8.00,PEN,Banco,Comida,Restaurante, trabajo ",
        ], allowCreating: false, in: context)

        #expect(result.failures.isEmpty)
        #expect(try context.fetch(FetchDescriptor<Yala.Tag>()).count == 2, "Ninguna etiqueta repetida.")
        #expect(viaje.isActive)
        let back = try context.fetch(FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)]))
        #expect(back.first?.tags?.count == 1)
        #expect(back.first?.tags?.first === viaje)
        #expect(back.last?.tags?.first === trabajo)
    }

    // MARK: - Ayudantes

    private func importCSV(
        _ lines: [String], allowCreating: Bool, in context: ModelContext
    ) async throws -> TransactionImportResult {
        let table = try ImportFileReader.parseCSV(lines.joined(separator: "\n"))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("no-se-lee.csv")
        return try await TransactionCSVImportService.importAndSave(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: .accountColumn(allowedNewAccountKeys: nil), in: context,
                allowCreatingNewCategories: allowCreating, skippingInvalidRows: true, preparedTable: table)
        }
    }

    @discardableResult
    private func account(_ name: String, _ currency: String, in context: ModelContext) -> Account {
        let account = Account(name: name, currencyCode: currency, colorHex: "#6366F1", iconName: "creditcard",
                              type: "General")
        context.insert(account)
        return account
    }

    private func category(_ name: String, isIncome: Bool, subs: [String],
                          in context: ModelContext) -> (Yala.Category, Subcategory) {
        let category = Yala.Category(name: name, colorHex: "#22AA88", isIncome: isIncome)
        context.insert(category)
        var first: Subcategory?
        for name in subs {
            let sub = Subcategory(name: name, category: category)
            context.insert(sub)
            if first == nil { first = sub }
        }
        return (category, first ?? Subcategory(name: "—", category: category))
    }
}
