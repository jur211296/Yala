//
//  Paridad4ImportarColumnasTests.swift
//  YalaTests
//
//  Importar eligiendo qué columna es cada dato (REG-58, YAL-885): el extracto de un banco, con sus nombres de columna, entra
//  en el iPhone como en Yala web.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Paridad 4 · Importar eligiendo columnas: la propuesta")
struct Paridad4ColumnasPropuestaTests {

    private func suggest(_ headers: [String], _ sample: [[String]] = []) -> [ImportField: Int] {
        ImportColumnSuggestion.suggest(headers: headers, sample: sample).indexByField
    }

    @Test("Los nombres del banco se reconocen, con tildes, signos o algo detrás")
    func bankNames() {
        #expect(suggest(["Fecha", "Descripción", "Importe"]) == [.date: 0, .note: 1, .amount: 2])
        #expect(suggest(["Fecha operación", "Concepto", "Importe (S/)", "Moneda"])
            == [.date: 0, .note: 1, .amount: 2, .currency: 3])
        #expect(suggest(["Buchungstag", "Betrag", "Währung"]) == [.amount: 1, .currency: 2])
        #expect(suggest(["日付", "金額", "メモ"]) == [.date: 0, .amount: 1, .note: 2])
    }

    @Test("El archivo que exporta Yala se propone entero, igual que lo lee el importador por sus nombres")
    func yalaExport() throws {
        let headers = "date,amount,currency,account,category,subcategory,tags,note,time,exchange_rate,rate_currency,need,kind,transfer_id,refund_id"
            .split(separator: ",").map(String.init)
        #expect(suggest(headers) == (try ImportHeader.map(headers).indexByField))
    }

    @Test("Con nombres que no dicen nada, la fecha y el monto salen de lo que traen las filas")
    func byContent() {
        #expect(suggest(["A", "B", "C"], [["Wong", "30/12/2026", "-45,90"], ["Taxi", "29/12/2026", "-12,00"]])
            == [.date: 1, .amount: 2])
        #expect(suggest(["A", "B"], [["Wong", "hola"]]).isEmpty)
    }

    @Test("Una columna sirve a un solo dato: elegirla la suelta de donde estaba")
    func choosing_releasesTheColumn() {
        var mapping = ImportColumnMapping(indexByField: [.date: 0, .note: 1, .amount: 2])
        mapping.choose(1, for: .category)
        #expect(mapping.indexByField == [.date: 0, .category: 1, .amount: 2])
        mapping.choose(nil, for: .amount)
        #expect(!mapping.isComplete)
        mapping.choose(2, for: .amount)
        #expect(mapping.isComplete)
    }

    @Test("Una columna sin nombre se enseña con su número, y su ejemplo es el primer valor que trae")
    func namesAndExamples() {
        let file = ImportColumnsFile(headers: ["\u{FEFF}Fecha", "", "Importe"], sample: [["2026-12-30", "", "-1"], ["", " a  b ", "-2"]])
        #expect(file.name(ofColumn: 0) == "Fecha")
        #expect(file.name(ofColumn: 1) == "#2")
        #expect(file.example(ofColumn: 1) == "a b")
        #expect(file.example(ofColumn: 9) == nil)
        #expect(file.fields == ImportColumnSuggestion.commonFields, "Sin columnas de Yala no se pregunta por ellas.")
    }

    @Test("Los formatos de fecha de Excel se reconocen por su número o por sus letras")
    func excelDateFormats() {
        #expect(XLSXReader.dateStyle(formatID: 14, code: nil) == .date)
        #expect(XLSXReader.dateStyle(formatID: 20, code: nil) == .time)
        #expect(XLSXReader.dateStyle(formatID: 0, code: nil) == nil)
        #expect(XLSXReader.dateStyle(formatID: 164, code: "dd/mm/yyyy;@") == .date)
        #expect(XLSXReader.dateStyle(formatID: 165, code: "[$-280A]hh:mm") == .time)
        #expect(XLSXReader.dateStyle(formatID: 166, code: "\"USD\" #,##0.00;[Red]-#,##0.00") == nil)
        #expect(XLSXReader.dateStyle(formatID: 167, code: "S/ #,##0.00") == nil)
        #expect(XLSXReader.shortNumber("-45.900000000000006") == "-45.9")
    }
}

/// Los nombres y las palabras son los de `importarArchivo.ts`: si la web aprende uno, el iPhone también.
@Suite("Paridad 4 · Importar eligiendo columnas: los mismos nombres que la web")
struct Paridad4ColumnasWebTests {

    private static let webKeys: [(ImportField, String)] = [
        (.date, "fecha"), (.amount, "importe"), (.note, "nota"), (.currency, "divisa"), (.kind, "tipo"),
        (.account, "cuenta"), (.category, "categoria"), (.subcategory, "subcategoria"), (.tags, "etiquetas"),
        (.time, "hora"), (.exchangeRate, "tasa"), (.rateCurrency, "divisaTasa"), (.need, "necesidad"),
        (.transferID, "pareja")
    ]

    private func webSource() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("webapp/src/client/app/importarArchivo.ts"), encoding: .utf8)
    }

    private func strings(in text: some StringProtocol) -> [String] {
        String(text).matches(of: /"([^"]*)"/).map { String($0.1) }
    }

    @Test("Cada dato, con los mismos nombres y en el mismo orden")
    func sameNames() throws {
        let source = try webSource()
        let start = try #require(source.range(of: "const SINONIMOS"))
        let block = source[start.upperBound...].prefix { $0 != ";" }
        for (field, key) in Self.webKeys {
            let line = try #require(block.firstMatch(of: try Regex("(?s)\\n  \(key): \\[(.*?)\\]")), "Falta \(key) en la web")
            #expect(ImportColumnSuggestion.names[field] == strings(in: line.0), "\(key) no es igual en la web")
        }
        // `refund_id` (YAL-928): la web aún no la lee ni la escribe; cuando la aprenda, pasa a `webKeys`.
        let soloEnElIPhone: Set<ImportField> = [.refundID]
        #expect(ImportColumnSuggestion.names.count == Self.webKeys.count + soloEnElIPhone.count)
        #expect((ImportColumnSuggestion.commonFields + ImportColumnSuggestion.yalaFields).filter { !soloEnElIPhone.contains($0) }
            == Self.webKeys.map(\.0))
    }

    @Test("Las palabras de gasto, ingreso y transferencia son las mismas")
    func sameKindWords() throws {
        let source = try webSource()
        for (words, kind) in [(ImportBankKindLogic.expenseWords, "gasto"), (ImportBankKindLogic.incomeWords, "ingreso"),
                              (ImportBankKindLogic.transferWords, "transferencia")] {
            #expect(source.contains("/^(\(words.joined(separator: "|")))/.test(s)) return \"\(kind)\""), "\(kind) no es igual")
        }
    }
}

@Suite("Paridad 4 · Importar eligiendo columnas: el archivo del banco", .serialized)
@MainActor
struct Paridad4ColumnasImportTests {

    private func write(_ text: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("columnas-\(UUID().uuidString).csv")
        try Data(text.utf8).write(to: url)
        return url
    }

    private func remove(_ url: URL) {
        do { try FileManager.default.removeItem(at: url) } catch { Issue.record("No se borró el archivo: \(error)") }
    }

    private func account(_ name: String, _ currency: String, in context: ModelContext) -> Account {
        let account = Account(
            name: name, currencyCode: currency, colorHex: "#6366F1", iconName: "creditcard", type: "general")
        context.insert(account)
        return account
    }

    private func importing(
        _ url: URL, columns: ImportColumnMapping, to destination: ImportDestination, in context: ModelContext
    ) async throws -> TransactionImportResult {
        let table = try ImportFileReader.readTable(from: url, columns: columns)
        return try await TransactionCSVImportService.importAndSave(in: context) {
            try await TransactionCSVImportService.importFile(
                from: url, destination: destination, in: context, allowCreatingNewCategories: false,
                skippingInvalidRows: true, preparedTable: table)
        }
    }

    private func amounts(_ context: ModelContext) throws -> [String: Double] {
        let all = try context.fetch(FetchDescriptor<TransactionItem>())
        return Dictionary(all.map { ($0.note ?? "", $0.amount) }, uniquingKeysWith: { first, _ in first })
    }

    @Test("«Fecha», «Descripción» e «Importe» entran con la moneda de la cuenta elegida y sin categoría")
    func bankCSV() async throws {
        let context = try makeTestContext()
        let usd = account("Dólares", "USD", in: context)
        try context.save()
        let url = try write("Fecha;Descripción;Importe\n28/12/2026;WONG BENAVIDES;-45,90\n27/12/2026;ABONO SUELDO;3500,00\n")
        defer { remove(url) }

        // Por los nombres de Yala, como hasta ahora, el archivo no vale: es lo que esta ficha arregla.
        #expect(throws: ImportError.self) { try ImportFileReader.readTable(from: url) }

        let file = try ImportFileReader.readColumns(from: url)
        #expect(file.suggested.indexByField == [.date: 0, .note: 1, .amount: 2])
        let scan = try ImportFileReader.scan(url, columns: file.suggested)
        #expect(scan == ImportScan(currencies: [], usesAccountColumn: false, usesAccountCurrency: true))

        let preview = try await ImportPreviewService.previewAndTable(
            of: url, columns: file.suggested, target: .single(usd), allowCreatingNewCategories: true,
            container: context.container).preview
        #expect(preview.count == 2 && preview.failures.isEmpty)

        let result = try await importing(url, columns: file.suggested, to: .account(usd), in: context)
        #expect(result.createdCount == 2 && result.failures.isEmpty)
        #expect(try amounts(context) == ["WONG BENAVIDES": -45.9, "ABONO SUELDO": 3500])
        let all = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(all.allSatisfy { $0.currencyCode == "USD" && $0.subcategory == nil && $0.account === usd })
    }

    @Test("El Excel del banco: la hoja con movimientos, sus fechas como fecha y sus importes como número")
    func bankXLSX() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("banco-\(UUID().uuidString).xlsx")
        try XLSXWriter.write(
            to: url, headers: ["Fecha", "Descripción", "Importe", "Fecha valor"],
            rows: [["2026-12-28", "WONG", "-45.90", "2026-12-29"], ["2026-12-27", "SUELDO", "3500.00", "2026-12-27"]],
            cellKinds: [.date, .text, .number, .date])
        defer { remove(url) }

        let file = try ImportFileReader.readColumns(from: url)
        #expect(file.suggested.sheetPath != nil)
        #expect(file.suggested.indexByField == [.date: 0, .note: 1, .amount: 2])
        #expect(file.example(ofColumn: 0) == "2026-12-28")
        #expect(file.example(ofColumn: 3) == "2026-12-29", "Una fecha se enseña como fecha, no como su número.")

        let table = try ImportFileReader.readTable(from: url, columns: file.suggested)
        #expect(table.rows.map(\.date) == ["2026-12-28", "2026-12-27"])
        #expect(table.rows.allSatisfy { $0.amountIsNumber && $0.usesAccountCurrency })
        #expect(table.ignoredColumns == ["Fecha valor"])

        var other = file.suggested
        other.choose(3, for: .date)
        #expect(try ImportFileReader.readTable(from: url, columns: other).rows.first?.date == "2026-12-29")
    }

    @Test("Cambiar la columna cambia lo que entra: el monto sale de la que se elige")
    func choosingAnotherColumn() async throws {
        let context = try makeTestContext()
        let bcp = account("BCP", "PEN", in: context)
        try context.save()
        let url = try write("Fecha,Importe,Saldo,Detalle\n2026-12-01,-10.00,990.00,Taxi\n")
        defer { remove(url) }
        var columns = try ImportFileReader.readColumns(from: url).suggested
        columns.choose(2, for: .amount)
        columns.choose(nil, for: .note)
        let result = try await importing(url, columns: columns, to: .account(bcp), in: context)
        #expect(result.createdCount == 1 && result.ignoredColumns == ["Importe", "Detalle"])
        #expect(try amounts(context) == ["": 990])
    }

    @Test("El tipo del banco pone el signo si los gastos vienen en positivo, y lo que no se entiende entra igual")
    func bankKind_setsTheSign() async throws {
        let context = try makeTestContext()
        let bcp = account("BCP", "PEN", in: context)
        try context.save()
        let url = try write("""
            Fecha,Tipo,Importe,Detalle
            2026-12-01,Cargo,50.00,Luz
            2026-12-02,Abono,80.00,Pago
            2026-12-03,Comisión,-3.00,Banco
            """)
        defer { remove(url) }
        let columns = try ImportFileReader.readColumns(from: url).suggested
        let result = try await importing(url, columns: columns, to: .account(bcp), in: context)
        #expect(result.failures.isEmpty)
        #expect(try amounts(context) == ["Luz": -50, "Pago": 80, "Banco": -3])
    }

    @Test("Si la mayoría de los gastos ya vienen en negativo, manda el signo: una devolución sigue en positivo")
    func bankKind_keepsTheFileSign() {
        func row(_ kind: String, _ amount: String) -> RawImportRow {
            RawImportRow(rowNumber: 2, date: "", amount: amount, currency: "", category: "", subcategory: "", tags: nil,
                         note: nil, kind: kind)
        }
        let kept = ImportBankKindLogic.translate([row("Cargo", "-5"), row("Cargo", "-6"), row("Cargo", "2")])
        #expect(kept.allSatisfy { $0.amountSign == nil && $0.kind == "expense" })
        let forced = ImportBankKindLogic.translate([row("Débito", "5"), row("Crédito", "6"), row("Transferencia", "-7")])
        #expect(forced.map(\.amountSign) == [.minus, .plus, nil])
        #expect(forced.map(\.kind) == ["expense", "income", "transfer"])
    }

    @Test("Con cuenta por fila y sin moneda, cada una toma la de su cuenta; la de una cuenta nueva, la preferida")
    func accountColumn_withoutCurrency() async throws {
        let context = try makeTestContext()
        _ = account("Viaje", "EUR", in: context)
        try context.save()
        let url = try write("Fecha,Importe,Cuenta,Detalle\n2026-12-01,-10.00,viaje,Museo\n2026-12-02,-20.00,Nueva,Taxi\n")
        defer { remove(url) }
        let columns = try ImportFileReader.readColumns(from: url).suggested
        let result = try await importing(url, columns: columns, to: .accountColumn(allowedNewAccountKeys: nil), in: context)
        #expect(result.createdCount == 2)
        let all = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(all.first { $0.note == "Museo" }?.currencyCode == "EUR")
        #expect(all.first { $0.note == "Taxi" }?.currencyCode == CurrencyDefaults.currentPreferred)
    }

    @Test("El archivo de Yala entra igual que antes de elegir columnas")
    func yalaFile_unchanged() throws {
        let url = try write("""
            date,amount,currency,account,category,subcategory,note,kind
            2026-12-01,20.00,PEN,BCP,Comida,Restaurantes,Devolución,expense
            2026-12-02,-5.00,,BCP,Comida,Restaurantes,Pan,expense
            """)
        defer { remove(url) }
        let strict = try ImportFileReader.readTable(from: url)
        let chosen = try ImportFileReader.readTable(from: url, columns: try ImportFileReader.readColumns(from: url).suggested)
        #expect(chosen.rows.map(\.amount) == strict.rows.map(\.amount))
        #expect(chosen.rows.map(\.kind) == strict.rows.map(\.kind))
        #expect(chosen.rows.allSatisfy { $0.amountSign == nil })
        #expect(chosen.usesAccountColumn && chosen.ignoredColumns.isEmpty)
    }

    @Test("Un archivo con solo los nombres, o vacío, se dice; no se pregunta por sus columnas")
    func emptyFiles() throws {
        for text in ["", "Fecha,Importe\n"] {
            let url = try write(text)
            defer { remove(url) }
            #expect(throws: ImportError.emptyFile) { try ImportFileReader.readColumns(from: url) }
        }
    }
}

@Suite("Paridad 4 · Importar eligiendo columnas: los textos en los 16 idiomas")
struct Paridad4ColumnasTextosTests {

    private static let languages = [
        "de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT", "zh-Hans"
    ]

    private func table(_ language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("\(L10n.ImportarColumnas.tabla).strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try #require(plist as? [String: String])
    }

    @Test("Cada idioma trae todas las claves, y cada dato tiene su nombre", arguments: languages)
    func sameKeys(language: String) throws {
        let texts = try table(language)
        #expect(Set(texts.keys) == Set(try table("es").keys))
        #expect(texts.values.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        // `refund_id` toma su nombre de los textos de devoluciones (`EliminarConDevolucionesTests`).
        for field in ImportField.allCases where field != .refundID {
            #expect(texts["importColumns.field.\(field.rawValue)"] != nil, "\(language): falta \(field.rawValue)")
        }
    }
}
