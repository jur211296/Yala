//
//  ImportColumnMapping.swift
//  Yala
//
//  Qué columna del archivo es cada dato (REG-58, paridad con Yala web, 2026-12-30). El extracto de un banco llama a sus
//  columnas «Fecha», «Descripción» e «Importe», y hasta ahora el iPhone solo leía los nombres de Yala en inglés. Aquí se
//  propone una columna para cada dato por su nombre o por lo que trae; la persona la cambia en `ImportColumnsSheet`.
//
//  Los nombres y el orden son los de `importarArchivo.ts` de Yala web: si cambia uno, cambia el otro
//  (`Paridad4ColumnasWebTests`).
//

import Foundation

/// La columna elegida para cada dato. Una columna sirve a un solo dato.
nonisolated struct ImportColumnMapping: Equatable, Sendable {
    private(set) var indexByField: [ImportField: Int] = [:]
    /// Excel: la hoja que se leyó para elegir. `nil` en un CSV.
    var sheetPath: String?

    init(indexByField: [ImportField: Int] = [:], sheetPath: String? = nil) {
        self.indexByField = indexByField
        self.sheetPath = sheetPath
    }

    subscript(field: ImportField) -> Int? { indexByField[field] }

    /// Con la fecha y el monto ya se puede importar.
    var isComplete: Bool { indexByField[.date] != nil && indexByField[.amount] != nil }

    /// Elige la columna de un dato y la suelta de donde estaba. `nil`: el archivo no trae ese dato.
    mutating func choose(_ index: Int?, for field: ImportField) {
        guard let index else {
            indexByField[field] = nil
            return
        }
        for (other, used) in indexByField where used == index { indexByField[other] = nil }
        indexByField[field] = index
    }
}

/// Lo que hace falta de un archivo para elegir sus columnas: los nombres de la primera fila y unas filas de muestra.
nonisolated struct ImportColumnsFile: Equatable, Sendable, Identifiable {
    /// Cuántas filas de muestra se leen, como en la web.
    static let sampleRowCount = 5

    let id = UUID()
    let headers: [String]
    let sample: [[String]]
    /// La propuesta, con la hoja del Excel dentro.
    let suggested: ImportColumnMapping

    init(headers: [String], sample: [[String]], sheetPath: String? = nil) {
        self.headers = headers
        self.sample = sample
        suggested = ImportColumnSuggestion.suggest(headers: headers, sample: sample, sheetPath: sheetPath)
    }

    /// El nombre de una columna como está escrito; sin nombre, su número: «#4».
    func name(ofColumn index: Int) -> String {
        guard headers.indices.contains(index) else { return "#\(index + 1)" }
        let name = headers[index].replacing("\u{FEFF}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "#\(index + 1)" : name
    }

    /// El primer valor que trae esa columna, para reconocerla sin abrir el archivo.
    func example(ofColumn index: Int) -> String? {
        for row in sample where row.indices.contains(index) {
            let value = row[index].split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !value.isEmpty { return value }
        }
        return nil
    }

    /// Los datos que se enseñan: los de siempre y, de los que solo escribe Yala, los que el archivo trae.
    var fields: [ImportField] {
        ImportColumnSuggestion.commonFields + ImportColumnSuggestion.yalaFields.filter { suggested[$0] != nil }
    }
}

nonisolated enum ImportColumnSuggestion {

    /// Los datos que puede traer cualquier archivo, en el orden en que se preguntan.
    static let commonFields: [ImportField] = [
        .date, .amount, .note, .currency, .kind, .account, .category, .subcategory
    ]
    /// Los que solo trae un archivo exportado de Yala.
    static let yalaFields: [ImportField] = [.tags, .time, .exchangeRate, .rateCurrency, .need, .transferID, .refundID]

    /// Los nombres con que llega cada columna: los que escribe «Exportar» y los de los idiomas de la app.
    static let names: [ImportField: [String]] = [
        .date: ["date", "fecha", "dia", "day", "data", "datum", "fecha operacion", "fecha valor", "booking date",
                "transaction date", "日付", "日期"],
        .amount: ["amount", "importe", "monto", "valor", "cantidad", "betrag", "montant", "importo", "bedrag", "kwota",
                  "quantia", "value", "金額", "金额"],
        .note: ["note", "nota", "descripcion", "description", "concepto", "detalle", "memo", "beschreibung", "notiz",
                "libelle", "descrizione", "omschrijving", "opis", "descricao", "payee", "comercio", "merchant", "メモ",
                "備考", "备注", "描述"],
        .currency: ["currency", "moneda", "divisa", "moeda", "wahrung", "devise", "valuta", "waluta", "通貨", "货币",
                    "币种"],
        .kind: ["kind", "type", "tipo", "typ", "art", "soort", "rodzaj", "種類", "类型"],
        .account: ["account", "cuenta", "conta", "konto", "compte", "conto", "rekening", "口座", "账户"],
        .category: ["category", "categoria", "kategorie", "categorie", "kategoria", "カテゴリ", "类别", "分类"],
        .subcategory: ["subcategory", "subcategoria", "unterkategorie", "sous categorie", "sottocategoria",
                       "subcategorie", "podkategoria", "サブカテゴリ", "子类别", "子分类"],
        .tags: ["tags", "tag", "etiquetas", "etiqueta", "schlagworter", "etiquettes", "etichette", "tagi", "タグ",
                "标签"],
        .time: ["time", "hora", "uhrzeit", "heure", "ora", "tijd", "godzina", "時刻", "时间"],
        .exchangeRate: ["exchange rate", "tasa de cambio", "tipo de cambio", "wechselkurs", "taux de change",
                        "tasso di cambio", "wisselkoers", "kurs wymiany", "taxa de cambio", "為替レート", "汇率"],
        .rateCurrency: ["rate currency"],
        .need: ["need", "necesidad"],
        .transferID: ["transfer id"],
        .refundID: ["refund id"]
    ]

    /// Sin tildes, en minúsculas y sin signos: «Descripción » y «descripcion» son el mismo nombre.
    static func normalized(_ text: String) -> String {
        var out = ""
        for scalar in text.decomposedStringWithCanonicalMapping.lowercased().unicodeScalars {
            switch scalar.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark:
                continue
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
                 .decimalNumber, .letterNumber, .otherNumber:
                out.unicodeScalars.append(scalar)
            default:
                out.append(" ")
            }
        }
        return out.split(separator: " ").joined(separator: " ")
    }

    /// Propone una columna para cada dato: primero por el nombre exacto, luego por el nombre con algo detrás
    /// («Importe (S/)») y, si aún faltan la fecha o el monto, por lo que traen las filas.
    static func suggest(headers: [String], sample: [[String]], sheetPath: String? = nil) -> ImportColumnMapping {
        var chosen: [ImportField: Int] = [:]
        var used: Set<Int> = []
        let titles = headers.map(normalized)
        let fields = commonFields + yalaFields

        for exact in [true, false] {
            for field in fields where chosen[field] == nil {
                let candidates = (names[field] ?? []).map(normalized)
                let index = titles.indices.first { index in
                    !used.contains(index) && !titles[index].isEmpty && candidates.contains {
                        exact ? titles[index] == $0 : titles[index].hasPrefix($0 + " ")
                    }
                }
                if let index {
                    chosen[field] = index
                    used.insert(index)
                }
            }
        }

        func byContent(_ field: ImportField, _ fits: (String) -> Bool) {
            guard chosen[field] == nil else { return }
            for index in headers.indices where !used.contains(index) {
                let cells = sample.compactMap { row -> String? in
                    guard row.indices.contains(index) else { return nil }
                    let cell = row[index].trimmingCharacters(in: .whitespacesAndNewlines)
                    return cell.isEmpty ? nil : cell
                }
                if !cells.isEmpty, cells.allSatisfy(fits) {
                    chosen[field] = index
                    used.insert(index)
                    return
                }
            }
        }
        byContent(.date, looksLikeDate)
        byContent(.amount) { ImportAmountParser.prepare($0) != nil }
        return ImportColumnMapping(indexByField: chosen, sheetPath: sheetPath)
    }

    /// «2026-12-30» (con hora o no) o «30/12/2026», con barra, punto o guion.
    static func looksLikeDate(_ cell: String) -> Bool {
        cell.prefixMatch(of: /\d{4}-\d{1,2}-\d{1,2}/) != nil
            || cell.wholeMatch(of: /\d{1,2}[\/.\-]\d{1,2}[\/.\-]\d{2,4}/) != nil
    }
}

/// La columna de tipo de un banco («Cargo», «Abono», «Transferencia»), que no usa los códigos de Yala.
nonisolated enum ImportBankKindLogic {

    /// Lo que dice la celda, o `nil` si no se entiende: la fila entra igual y manda su signo.
    static func read(_ cell: String) -> ImportRecordFieldsLogic.RecordKind? {
        let text = ImportColumnSuggestion.normalized(cell)
        guard !text.isEmpty else { return nil }
        if ["initial balance", "saldo inicial"].contains(text) { return .initialBalance }
        if ["adjustment", "ajuste", "ajuste de saldo"].contains(text) { return .adjustment }
        if text == "receivable" { return .receivable }
        func starts(_ words: [String]) -> Bool {
            words.contains { text.hasPrefix(ImportColumnSuggestion.normalized($0)) }
        }
        if starts(expenseWords) { return .expense }
        if starts(incomeWords) { return .income }
        if starts(transferWords) { return .transfer }
        return nil
    }

    static let expenseWords = ["expense", "gasto", "egreso", "cargo", "debito", "debit", "despesa", "ausgabe", "depense",
                               "spesa", "uitgave", "wydatek", "支出", "出金"]
    static let incomeWords = ["income", "ingreso", "abono", "credito", "credit", "receita", "einnahme", "revenu",
                              "entrata", "inkomst", "przychod", "収入", "入金"]
    static let transferWords = ["transfer", "transferencia", "uberweisung", "virement", "trasferimento", "overschrijving",
                                "przelew", "振替", "转账"]

    /// Traduce la columna de tipo a los códigos de Yala y decide el signo. Si la mayoría de los gastos ya vienen en
    /// negativo, manda el signo del archivo; si vienen en positivo («Cargo 50.00»), lo pone el tipo.
    static func translate(_ rows: [RawImportRow]) -> [RawImportRow] {
        let kinds = rows.map { read($0.kind ?? "") }
        var negative = 0
        var positive = 0
        for (row, kind) in zip(rows, kinds) where kind == .expense {
            guard let value = amount(of: row) else { continue }
            if value < 0 { negative += 1 } else if value > 0 { positive += 1 }
        }
        let keepsFileSign = negative > positive
        return zip(rows, kinds).map { row, kind in
            var row = row
            row.kind = kind?.rawValue
            if !keepsFileSign {
                switch kind {
                case .expense: row.amountSign = .minus
                case .income: row.amountSign = .plus
                default: break
                }
            }
            return row
        }
    }

    private static func amount(of row: RawImportRow) -> Decimal? {
        row.amountIsNumber
            ? ImportAmountParser.parseNumericCell(row.amount)
            : ImportAmountParser.parse(row.amount, convention: .unknown, fractionDigits: 2)?.value
    }
}
