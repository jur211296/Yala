//
//  TransactionsExportService.swift
//  Yala
//
//  Servicio central de exportación de transacciones a CSV y XLSX.
//  - Aplica filtros definidos en `ExportFilters`.
//  - Respeta las columnas activas definidas en `ExportColumns`.
//  - Genera un archivo CSV o XLSX en el directorio temporal y devuelve su URL.
//
//  IMPORTANTE:
//  - Este servicio NO presenta UI ni share sheet. Solo genera el archivo.
//  - Consumido por el wizard de exportación.
//

import Foundation
import SwiftData

// MARK: - Export Format

/// Formato de archivo para exportación.
enum ExportFormat: String, CaseIterable, Identifiable {
    case csv
    case xlsx

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .csv: return "CSV"
        case .xlsx: return "Excel (XLSX)"
        }
    }

    var fileExtension: String {
        rawValue
    }
}

// MARK: - Errores específicos de exportación

/// Errores que puede devolver el servicio de exportación.
enum TransactionsExportError: Error, LocalizedError {
    /// No se pudo construir un rango de fechas válido con los filtros personalizados.
    case invalidCustomDateRange
    /// No hay ninguna transacción que cumpla los filtros.
    case noTransactionsToExport
    /// Error al escribir el archivo en disco.
    case fileWriteFailed(underlying: Error)

    /// Lo que enseña el aviso del asistente (`ExportSummaryStepView`), en el idioma de la app. Hasta el lote 20 eran tres
    /// literales en español en los 16 idiomas (ticket `export-errors-are-hardcoded-in-spanish`).
    var errorDescription: String? {
        switch self {
        case .invalidCustomDateRange:
            return L10n.Export.errorInvalidDateRange
        case .noTransactionsToExport:
            return L10n.Export.errorNoTransactions
        case .fileWriteFailed:
            return L10n.Export.errorFileWriteFailed
        }
    }
}

// MARK: - Resultado de exportación

/// Resultado de una exportación a CSV.
/// Contiene la URL del archivo generado y el número de transacciones exportadas.
struct TransactionsExportResult {
    /// URL del archivo CSV generado en el directorio temporal.
    let fileURL: URL
    /// Número de transacciones efectivamente exportadas.
    let exportedCount: Int
}

// MARK: - Servicio central TransactionsExportService

struct TransactionsExportService {

    // MARK: API principal

    /// Genera un archivo CSV en base a los filtros y columnas indicados.
    ///
    /// - Parameters:
    ///   - filters: Modelo de filtros de exportación.
    ///   - columns: Conjunto de columnas activas y su orden.
    ///   - modelContext: Contexto de SwiftData desde el que se leerán las transacciones.
    /// - Returns: `TransactionsExportResult` con la URL del archivo y el conteo de filas.
    /// - Throws:
    ///   - `TransactionsExportError.invalidCustomDateRange` si el rango personalizado es inválido.
    ///   - `TransactionsExportError.noTransactionsToExport` si no hay datos que exportar.
    ///   - `TransactionsExportError.fileWriteFailed` si ocurre un error al escribir el archivo.
    @MainActor
    static func exportToCSV(
        using filters: ExportFilters,
        columns: ExportColumns,
        in modelContext: ModelContext
    ) throws -> TransactionsExportResult {

        // Validación mínima: debe haber al menos una columna activa.
        guard columns.hasAtLeastOneActiveColumn else {
            // La UI debería impedir esto; aquí actuamos de forma defensiva.
            throw TransactionsExportError.noTransactionsToExport
        }

        // Obtenemos el intervalo de fechas efectivo.
        let effectiveInterval = filters.effectiveDateInterval()

        // Construimos el descriptor base de búsqueda en SwiftData.
        let fetchDescriptor = makeFetchDescriptor(
            effectiveInterval: effectiveInterval
        )

        // 1) Traemos las transacciones desde SwiftData (filtradas por fecha si aplica).
        let fetchedTransactions = try modelContext.fetch(fetchDescriptor)

        // Tag catalog para resolver UUIDs del CSV mirror → nombres en filtros y rows.
        // Un fetch fallido degrada a export sin nombres de tags (no aborta el export).
        let allTags: [Tag]
        do {
            allTags = try modelContext.fetch(FetchDescriptor<Tag>())
        } catch {
            #if DEBUG
            print("TransactionsExportService: fetch de tags falló: \(error)")
            #endif
            allTags = []
        }
        let tagCatalog = Tag.byIDLookup(allTags)

        // 2) Aplicamos el resto de filtros en memoria (cuentas, categorías, montos, etc.).
        let filteredTransactions = applyInMemoryFilters(
            fetchedTransactions,
            filters: filters,
            tagCatalog: tagCatalog
        )

        // Si después de todos los filtros no queda nada, devolvemos error.
        guard !filteredTransactions.isEmpty else {
            throw TransactionsExportError.noTransactionsToExport
        }

        // 3) Construimos el contenido CSV como Data.
        let csvData = makeCSVData(
            transactions: filteredTransactions,
            columns: columns,
            tagCatalog: tagCatalog
        )

        // 4) Escribimos el archivo en el directorio temporal.
        let fileURL: URL
        do {
            fileURL = try writeCSVToTemporaryFile(data: csvData)
        } catch {
            throw TransactionsExportError.fileWriteFailed(underlying: error)
        }

        // 5) Devolvemos el resultado.
        return TransactionsExportResult(
            fileURL: fileURL,
            exportedCount: filteredTransactions.count
        )
    }

    /// Genera un archivo en el formato especificado (CSV o XLSX).
    ///
    /// - Parameters:
    ///   - format: Formato de exportación (.csv o .xlsx).
    ///   - filters: Modelo de filtros de exportación.
    ///   - columns: Conjunto de columnas activas y su orden.
    ///   - modelContext: Contexto de SwiftData desde el que se leerán las transacciones.
    ///   - scheduleTagBackfill: ¿Rellena el espejo CSV de etiquetas de los movimientos que no lo tienen? Ese relleno es un
    ///     guardado, y en la nube se convierte en cambios por subir. **El asistente pasa `true`**, que es lo de siempre. **La
    ///     exportación previa a perder los cambios pasa `false`** (review adversarial, 2026-09-15): el borrado se lleva ese
    ///     espejo, y sus filas nuevas harían volver el aviso con una cifra que la persona no escribió.
    /// - Returns: `TransactionsExportResult` con la URL del archivo y el conteo de filas.
    @MainActor
    static func export(
        format: ExportFormat,
        using filters: ExportFilters,
        columns: ExportColumns,
        in modelContext: ModelContext,
        scheduleTagBackfill: Bool
    ) throws -> TransactionsExportResult {

        // Validación mínima: debe haber al menos una columna activa.
        guard columns.hasAtLeastOneActiveColumn else {
            throw TransactionsExportError.noTransactionsToExport
        }

        // Obtenemos el intervalo de fechas efectivo.
        let effectiveInterval = filters.effectiveDateInterval()

        // Construimos el descriptor base de búsqueda en SwiftData.
        let fetchDescriptor = makeFetchDescriptor(
            effectiveInterval: effectiveInterval
        )

        // 1) Traemos las transacciones desde SwiftData.
        let fetchedTransactions = try modelContext.fetch(fetchDescriptor)

        // Tag catalog para resolver UUIDs del CSV mirror → nombres en filtros y rows.
        // Un fetch fallido degrada a export sin nombres de tags (no aborta el export).
        let allTags: [Tag]
        do {
            allTags = try modelContext.fetch(FetchDescriptor<Tag>())
        } catch {
            #if DEBUG
            print("TransactionsExportService: fetch de tags falló: \(error)")
            #endif
            allTags = []
        }
        let tagCatalog = Tag.byIDLookup(allTags)

        // La tarjeta de cada cuenta, solo si se pidió su columna. Un fetch fallido la deja vacía (no aborta el export).
        let cardNames = columns.activeColumns.contains(.card) ? cardNamesByAccount(in: modelContext) : [:]

        // 2) Aplicamos el resto de filtros en memoria.
        let filteredTransactions = applyInMemoryFilters(
            fetchedTransactions,
            filters: filters,
            tagCatalog: tagCatalog
        )

        // Si después de todos los filtros no queda nada, devolvemos error.
        guard !filteredTransactions.isEmpty else {
            throw TransactionsExportError.noTransactionsToExport
        }

        // 3) Generamos el archivo según el formato.
        let fileURL: URL
        do {
            switch format {
            case .csv:
                let csvData = makeCSVData(transactions: filteredTransactions, columns: columns, tagCatalog: tagCatalog,
                                          scheduleTagBackfill: scheduleTagBackfill, cardNames: cardNames)
                fileURL = try writeToTemporaryFile(data: csvData, extension: "csv")

            case .xlsx:
                let (headers, rows) = makeExportData(transactions: filteredTransactions, columns: columns, tagCatalog: tagCatalog,
                                                     scheduleTagBackfill: scheduleTagBackfill, cardNames: cardNames)
                fileURL = try writeXLSXToTemporaryFile(headers: headers, rows: rows)
            }
        } catch {
            throw TransactionsExportError.fileWriteFailed(underlying: error)
        }

        let result = TransactionsExportResult(
            fileURL: fileURL,
            exportedCount: filteredTransactions.count
        )

        return result
    }

    // MARK: - Tarjetas con varias divisas

    /// El nombre de la tarjeta de cada cuenta que es parte de una (la principal y sus líneas), por `shortcutID`: el valor
    /// de la columna `card`. Una cuenta sin líneas no está y su celda sale vacía.
    @MainActor
    static func cardNamesByAccount(in modelContext: ModelContext) -> [UUID: String] {
        do {
            let accounts = try modelContext.fetch(FetchDescriptor<Account>())
            return AccountCardIndex(accounts: accounts).cardNamesByMember
        } catch {
            #if DEBUG
            print("TransactionsExportService: Error: fetch de cuentas para la columna de tarjeta: \(error)")
            #endif
            return [:]
        }
    }

    // MARK: - Construcción de FetchDescriptor (filtro por fecha)

    /// Construye un `FetchDescriptor<TransactionItem>` con orden por fecha ascendente.
    /// Aplica el intervalo de fechas como filtro.
    private static func makeFetchDescriptor(
        effectiveInterval: DateInterval
    ) -> FetchDescriptor<TransactionItem> {
        // Ordenamos por fecha de forma ascendente para un CSV cronológico.
        var descriptor = FetchDescriptor<TransactionItem>(
            sortBy: [SortDescriptor(\.date, order: .forward)]
        )

        let start = effectiveInterval.start
        let end = effectiveInterval.end
        descriptor.predicate = #Predicate<TransactionItem> { transaction in
            transaction.date >= start && transaction.date <= end
        }

        return descriptor
    }

    // MARK: - Filtros en memoria

    /// Aplica los filtros restantes que no se han aplicado en el descriptor:
    /// - Cuentas
    /// - Categorías / subcategorías
    /// - Monedas
    /// - Monto
    /// - Nota
    /// - Etiquetas
    @MainActor
    static func applyInMemoryFilters(
        _ transactions: [TransactionItem],
        filters: ExportFilters,
        tagCatalog: [UUID: Tag] = [:]
    ) -> [TransactionItem] {

        // Preprocesamos algunas colecciones en sets para acelerar búsquedas.
        let selectedAccountSet = Set(filters.selectedAccounts.map { $0.id })
        let selectedCategorySet = Set(filters.selectedCategories.map { $0.id })
        let selectedSubcategorySet = Set(filters.selectedSubcategories.map { $0.id })
        let selectedCurrencySet = Set(filters.selectedCurrencies.map { $0.rawValue })

        let noteFilter = filters.noteContains?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        let tagFilterSet: Set<String> = Set(
            filters.selectedTagNames.map { $0.lowercased() }
        )

        let isExclude = filters.isExcludeMode
        let needFilterSet = Set(filters.selectedNeeds)

        return transactions.filter { transaction in
            // 1) Filtro por cuenta (si se seleccionaron cuentas).
            if !selectedAccountSet.isEmpty {
                if isExclude {
                    if let account = transaction.account, selectedAccountSet.contains(account.id) {
                        return false
                    }
                } else {
                    guard let account = transaction.account else { return false }
                    if !selectedAccountSet.contains(account.id) {
                        return false
                    }
                }
            }

            // 2) Filtro por categoría (si se seleccionaron).
            if !selectedCategorySet.isEmpty {
                if isExclude {
                    if let category = transaction.category, selectedCategorySet.contains(category.id) {
                        return false
                    }
                } else {
                    if let category = transaction.category {
                        if !selectedCategorySet.contains(category.id) {
                            return false
                        }
                    } else {
                        return false
                    }
                }
            }

            // 3) Filtro por subcategoría (si se seleccionaron).
            if !selectedSubcategorySet.isEmpty {
                if isExclude {
                    if let subcategory = transaction.subcategory, selectedSubcategorySet.contains(subcategory.id) {
                        return false
                    }
                } else {
                    if let subcategory = transaction.subcategory {
                        if !selectedSubcategorySet.contains(subcategory.id) {
                            return false
                        }
                    } else {
                        return false
                    }
                }
            }

            // 4) Filtro por moneda (si se seleccionaron monedas).
            if !selectedCurrencySet.isEmpty {
                let normalized = normalizeCurrencyCode(transaction.currencyCode)
                if isExclude {
                    if selectedCurrencySet.contains(normalized) { return false }
                } else {
                    if !selectedCurrencySet.contains(normalized) { return false }
                }
            }

            // 5) Filtro por monto: sin signo, la regla de `FilterService`. Con signo, «Mayor a 100» dejaba fuera los gastos.
            if !filters.amountCondition.matches(signedAmount: transaction.amount) {
                return false
            }

            // 6) Filtro por nota (texto que debe contener).
            if let noteFilter, !noteFilter.isEmpty {
                let noteText = (transaction.note ?? "").lowercased()
                if !noteText.contains(noteFilter) {
                    return false
                }
            }

            // 6b) Filtro por necesidad del gasto (la del registro, con su ajuste si lo tiene).
            if !needFilterSet.isEmpty {
                let matches = needFilterSet.contains(transaction.effectiveNeed)
                if isExclude ? matches : !matches { return false }
            }

            // 7) Filtro por etiquetas (nombres). CSV-mirror SSOT via resolver + catalog.
            if !tagFilterSet.isEmpty {
                let txTagIDs = transaction.resolvedTagIDs(scheduleBackfill: true) ?? []
                let transactionTagNames = txTagIDs.compactMap { tagCatalog[$0]?.name.lowercased() }
                let transactionTagSet = Set(transactionTagNames)

                if isExclude {
                    // Exclude: if transaction has ANY excluded tag → hide it
                    if !transactionTagSet.isDisjoint(with: tagFilterSet) { return false }
                } else {
                    // Include: transaction must contain at least one selected tag
                    if transactionTagSet.isDisjoint(with: tagFilterSet) { return false }
                }
            }

            // Si pasa todos los filtros, la transacción se mantiene.
            return true
        }
    }

    // MARK: - Generación del CSV

    /// Construye el contenido CSV (Data) a partir de las transacciones y columnas activas.
    static func makeCSVData(
        transactions: [TransactionItem],
        columns: ExportColumns,
        tagCatalog: [UUID: Tag] = [:],
        scheduleTagBackfill: Bool = true,
        cardNames: [UUID: String] = [:]
    ) -> Data {

        // 1) Encabezado.
        var lines: [String] = []
        let headerTitles = columns.csvHeaderTitles
        lines.append(headerTitles.joined(separator: ","))

        // 2) Filas de datos.
        let orderedColumns = columns.orderedActiveColumns

        // Formatter para fechas (yyyy-MM-dd).
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        // La hora, en la misma zona que la fecha (la del teléfono): el import la vuelve a leer en la suya (H18).
        let timeFormatter = DateFormatter()
        timeFormatter.calendar = Calendar(identifier: .gregorian)
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.dateFormat = "HH:mm:ss"

        // Formatter para montos con punto decimal y 2 decimales.
        let amountFormatter = NumberFormatter()
        amountFormatter.locale = Locale(identifier: "en_US_POSIX")
        amountFormatter.numberStyle = .decimal
        amountFormatter.minimumFractionDigits = 2
        amountFormatter.maximumFractionDigits = 2
        amountFormatter.groupingSeparator = ""  // sin separadores de miles

        for transaction in transactions {
            var rowValues: [String] = []

            for column in orderedColumns {
                let value: String

                switch column {
                case .date:
                    value = dateFormatter.string(from: transaction.date)

                case .amount:
                    // amount es Double en tu modelo.
                    let number = NSNumber(value: transaction.amount)
                    value = amountFormatter.string(from: number) ?? "0.00"

                case .currency:
                    // Código de moneda normalizado para ser consistente con CurrencyUtils.
                    let normalized = normalizeCurrencyCode(transaction.currencyCode)
                    value = normalized

                case .account:
                    value = transaction.account?.name ?? ""

                case .card:
                    value = transaction.account.flatMap { cardNames[$0.shortcutID] } ?? ""

                case .category:
                    value = Self.categoryName(for: transaction)

                case .subcategory:
                    value = transaction.subcategory?.name ?? ""

                case .tags:
                    // Etiquetas separadas por ';' — CSV-mirror SSOT via resolver + catalog.
                    let txTagIDs = transaction.resolvedTagIDs(scheduleBackfill: scheduleTagBackfill) ?? []
                    let names = txTagIDs.compactMap { tagCatalog[$0]?.name }
                    value = names.joined(separator: ";")

                case .note:
                    value = transaction.note ?? ""

                case .splitTotal:
                    if let total = transaction.splitTotalAmount {
                        let number = NSNumber(value: total)
                        value = amountFormatter.string(from: number) ?? ""
                    } else {
                        value = ""
                    }

                case .splitPortion:
                    value = Self.splitPortionDescription(for: transaction)

                case .time:
                    value = timeFormatter.string(from: transaction.date)

                case .exchangeRate:
                    let cells = Self.exchangeRateCells(for: transaction)
                    rowValues.append(csvEscaped(cells.rate))
                    value = cells.currency

                case .need:
                    value = ImportRecordFieldsLogic.exportNeedCode(override: transaction.needOverride)

                case .kind:
                    value = Self.kindCode(for: transaction)

                case .transferID:
                    value = Self.transferIDCode(for: transaction)

                case .refundID:
                    value = ImportUnionesLogic.exportID(of: transaction)
                }

                rowValues.append(csvEscaped(value))
            }

            let line = rowValues.joined(separator: ",")
            lines.append(line)
        }

        // 3) Unimos todas las líneas con salto de línea Unix.
        let csvString = lines.joined(separator: "\n")

        // 4) Prepend UTF-8 BOM for Excel compatibility with special characters
        var csvData = Data([0xEF, 0xBB, 0xBF])  // UTF-8 BOM
        csvData.append(Data(csvString.utf8))
        return csvData
    }

    /// Escapa un valor para uso en CSV:
    /// - Si contiene coma, comillas o saltos de línea, se encierra entre comillas dobles
    ///   y se duplican las comillas internas.
    static func csvEscaped(_ value: String) -> String {
        guard !value.isEmpty else { return "" }

        var needsQuotes = false

        if value.contains(",") || value.contains("\"") || value.contains("\n")
            || value.contains("\r")
        {
            needsQuotes = true
        }

        var escaped = value.replacing("\"", with: "\"\"")

        if needsQuotes {
            escaped = "\"\(escaped)\""
        }

        return escaped
    }

    // MARK: - Escritura de archivo

    /// `Yala_Registros_17-oct-2026.xlsx` (L20-4): la palabra y la fecha en el idioma de la app, para que la persona lo
    /// encuentre en Archivos con sus palabras. Hasta el 2026-10-19, `Yala_Transacciones_20261017_093512`.
    private static func exportFileName(fileExtension: String) -> String {
        ExportRecordsLogic.fileName(stem: L10n.UXL20D.fileStem, date: .now, locale: AppLocale.current,
                                    fileExtension: fileExtension)
    }

    /// Cuántos registros saldrían con estos filtros (L20-2: «Saldrán N registros» antes de tocar «Exportar»). Mismo
    /// fetch y mismos filtros que `export`, sin escribir nada.
    @MainActor
    static func matchingCount(using filters: ExportFilters, in modelContext: ModelContext) throws -> Int {
        let fetched = try modelContext.fetch(makeFetchDescriptor(effectiveInterval: filters.effectiveDateInterval()))
        let tagCatalog: [UUID: Tag]
        if filters.selectedTagNames.isEmpty {
            tagCatalog = [:]
        } else {
            do {
                tagCatalog = Tag.byIDLookup(try modelContext.fetch(FetchDescriptor<Tag>()))
            } catch {
                #if DEBUG
                print("TransactionsExportService: fetch de tags para contar falló: \(error)")
                #endif
                tagCatalog = [:]
            }
        }
        return applyInMemoryFilters(fetched, filters: filters, tagCatalog: tagCatalog).count
    }

    /// Escribe los datos CSV en un archivo temporal y devuelve su URL.
    private static func writeCSVToTemporaryFile(data: Data) throws -> URL {
        return try writeToTemporaryFile(data: data, extension: "csv")
    }

    /// Escribe datos en un archivo temporal con la extensión especificada.
    /// Uses completeFileProtection to secure financial data when device is locked.
    private static func writeToTemporaryFile(data: Data, extension ext: String) throws -> URL {
        let tempDirectory = FileManager.default.temporaryDirectory

        let fileName = exportFileName(fileExtension: ext)
        let fileURL = tempDirectory.appendingPathComponent(fileName)

        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])

        return fileURL
    }

    /// Genera headers y filas de datos para exportación (usado por XLSX).
    @MainActor
    static func makeExportData(
        transactions: [TransactionItem],
        columns: ExportColumns,
        tagCatalog: [UUID: Tag] = [:],
        scheduleTagBackfill: Bool = true,
        cardNames: [UUID: String] = [:]
    ) -> (headers: [String], rows: [[String]]) {

        let orderedColumns = columns.orderedActiveColumns
        let headers = columns.csvHeaderTitles

        // Formatters
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        // La hora, en la misma zona que la fecha (la del teléfono): el import la vuelve a leer en la suya (H18).
        let timeFormatter = DateFormatter()
        timeFormatter.calendar = Calendar(identifier: .gregorian)
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.dateFormat = "HH:mm:ss"

        let amountFormatter = NumberFormatter()
        amountFormatter.locale = Locale(identifier: "en_US_POSIX")
        amountFormatter.numberStyle = .decimal
        amountFormatter.minimumFractionDigits = 2
        amountFormatter.maximumFractionDigits = 2
        amountFormatter.groupingSeparator = ""

        var rows: [[String]] = []

        for transaction in transactions {
            var rowValues: [String] = []

            for column in orderedColumns {
                let value: String

                switch column {
                case .date:
                    value = dateFormatter.string(from: transaction.date)
                case .amount:
                    let number = NSNumber(value: transaction.amount)
                    value = amountFormatter.string(from: number) ?? "0.00"
                case .currency:
                    value = normalizeCurrencyCode(transaction.currencyCode)
                case .account:
                    value = transaction.account?.name ?? ""
                case .card:
                    value = transaction.account.flatMap { cardNames[$0.shortcutID] } ?? ""
                case .category:
                    value = categoryName(for: transaction)
                case .subcategory:
                    value = transaction.subcategory?.name ?? ""
                case .tags:
                    // CSV-mirror SSOT via resolver + catalog.
                    let txTagIDs = transaction.resolvedTagIDs(scheduleBackfill: scheduleTagBackfill) ?? []
                    let names = txTagIDs.compactMap { tagCatalog[$0]?.name }
                    value = names.joined(separator: ";")
                case .note:
                    value = transaction.note ?? ""

                case .splitTotal:
                    if let total = transaction.splitTotalAmount {
                        let number = NSNumber(value: total)
                        value = amountFormatter.string(from: number) ?? ""
                    } else {
                        value = ""
                    }

                case .splitPortion:
                    value = splitPortionDescription(for: transaction)

                case .time:
                    value = timeFormatter.string(from: transaction.date)

                case .exchangeRate:
                    let cells = exchangeRateCells(for: transaction)
                    rowValues.append(cells.rate)
                    value = cells.currency

                case .need:
                    value = ImportRecordFieldsLogic.exportNeedCode(override: transaction.needOverride)
                case .kind:
                    value = kindCode(for: transaction)
                case .transferID:
                    value = transferIDCode(for: transaction)
                case .refundID:
                    value = ImportUnionesLogic.exportID(of: transaction)
                }

                rowValues.append(value)
            }

            rows.append(rowValues)
        }

        return (headers, rows)
    }

    /// La categoría de la fila. El saldo inicial y los ajustes nacen solo con subcategoría
    /// (`InitialBalanceService`): se escribe la de su subcategoría, o la fila salía con la categoría vacía y no volvía a
    /// entrar (H8, 2026-11-23).
    static func categoryName(for transaction: TransactionItem) -> String {
        transaction.category?.name ?? transaction.subcategory?.category?.name ?? ""
    }

    /// Qué es la fila, para la columna `kind` (H8).
    static func kindCode(for transaction: TransactionItem) -> String {
        ImportRecordFieldsLogic.exportKind(
            balanceAdjustmentType: transaction.balanceAdjustmentType,
            isIncome: TransactionClassificationLogic.isIncome(transaction)
        ).rawValue
    }

    /// La pareja de una transferencia, para la columna `transfer_id` (H8).
    static func transferIDCode(for transaction: TransactionItem) -> String {
        ImportRecordFieldsLogic.exportTransferID(
            balanceAdjustmentType: transaction.balanceAdjustmentType, transferPairID: transaction.transferPairID)
    }

    /// Escribe un archivo XLSX temporal usando XLSXWriter.
    /// Applies completeFileProtection to secure financial data when device is locked.
    private static func writeXLSXToTemporaryFile(headers: [String], rows: [[String]]) throws -> URL {
        let tempDirectory = FileManager.default.temporaryDirectory

        let fileName = exportFileName(fileExtension: "xlsx")
        let fileURL = tempDirectory.appendingPathComponent(fileName)

        try XLSXWriter.write(to: fileURL, headers: headers, rows: rows)

        // Apply file protection to the created XLSX file
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: fileURL.path
        )

        return fileURL
    }

    // MARK: - Tasa de cambio (H18)

    /// La tasa del registro y la moneda a la que es, o dos celdas vacías. Solo si el registro está en otra moneda que la
    /// preferida con la que se convirtió y la tasa NO es provisional: una tasa aproximada que se reimporta como fija se
    /// quedaría aproximada para siempre. Sin separador de miles y con hasta 15 cifras significativas, sin notación
    /// científica («0.000063»), para que la ida y vuelta devuelva el mismo importe convertido.
    static func exchangeRateCells(for transaction: TransactionItem) -> (rate: String, currency: String) {
        let currency = normalizeCurrencyCode(transaction.currencyCode)
        let target = normalizeCurrencyCode(transaction.preferredCurrencyCode)
        let rate = abs(transaction.exchangeRate)
        guard currency != target, !transaction.isExchangeRateProvisional, rate.isFinite, rate > 0 else { return ("", "") }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.usesSignificantDigits = true
        formatter.maximumSignificantDigits = 15
        guard let text = formatter.string(from: NSNumber(value: rate)) else { return ("", "") }
        return (text, target)
    }

    // MARK: - Split Portion Description

    /// Human-readable description of split portion for export.
    static func splitPortionDescription(for transaction: TransactionItem) -> String {
        guard let typeRaw = transaction.splitType,
              let type = SplitType(rawValue: typeRaw),
              let myValue = transaction.splitMyValue else { return "" }

        switch type {
        case .percentage:
            let pct = myValue == myValue.rounded() ? String(Int(myValue)) : String(format: "%.1f", myValue)
            return "\(pct)%"
        case .equal:
            return "1/\(Int(myValue))"
        case .shares:
            if let total = transaction.splitDivisor {
                return "\(Int(myValue))/\(Int(total))"
            }
            return ""
        case .exact:
            return String(format: "%.2f", myValue)
        }
    }
}
