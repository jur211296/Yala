//
//  XLSXWriter.swift
//  Yala
//
//  Escritor de archivos Excel (.xlsx) para exportación de transacciones.
//  Genera archivos XLSX manualmente usando ZIPFoundation (dependencia de CoreXLSX).
//  XLSX es simplemente un archivo ZIP con XMLs estructurados.
//

import Foundation
import ZIPFoundation

// MARK: - XLSX Writer

enum XLSXWriter {

    // MARK: - Errors

    enum XLSXWriteError: LocalizedError {
        case cannotCreateArchive
        case cannotWriteFile

        var errorDescription: String? {
            switch self {
            case .cannotCreateArchive:
                return "No se pudo crear el archivo XLSX."
            case .cannotWriteFile:
                return "No se pudo escribir el archivo."
            }
        }
    }

    // MARK: - Public API

    /// Escribe un archivo XLSX con los datos proporcionados.
    ///
    /// - Parameters:
    ///   - url: URL donde guardar el archivo.
    ///   - headers: Array de nombres de columnas.
    ///   - rows: Array de filas, cada fila es un array de valores string.
    ///   - sheetName: Nombre de la pestaña. Por defecto «Registros» en el idioma de la app (lote 12.4: hasta entonces
    ///     era «Transacciones» en todos los idiomas).
    ///   - cellKinds: el tipo de cada columna. Por defecto sale de la cabecera (`cellKinds(forHeaders:)`): los importes
    ///     y las tasas van como número y la fecha como fecha de Excel, para que la hoja de cálculo sume y ordene sin
    ///     convertir (H19, card YAL-89). Una celda que no se lee como su tipo se queda como texto.
    static func write(to url: URL, headers: [String], rows: [[String]],
                      sheetName: String = L10n.UXL20D.fileStem,
                      cellKinds: [CellKind]? = nil) throws {
        let kinds = cellKinds ?? Self.cellKinds(forHeaders: headers)
        // Crear archivo temporal
        let tempDir = FileManager.default.temporaryDirectory
        let workDir = tempDir.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)

        defer {
            try? FileManager.default.removeItem(at: workDir)
        }

        // Crear estructura de directorios XLSX
        let xlDir = workDir.appendingPathComponent("xl")
        let relsDir = workDir.appendingPathComponent("_rels")
        let xlRelsDir = xlDir.appendingPathComponent("_rels")
        let worksheetsDir = xlDir.appendingPathComponent("worksheets")

        try FileManager.default.createDirectory(at: xlDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: relsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: xlRelsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: worksheetsDir, withIntermediateDirectories: true)

        // Escribir archivos XML
        try writeContentTypes(to: workDir.appendingPathComponent("[Content_Types].xml"))
        try writeRootRels(to: relsDir.appendingPathComponent(".rels"))
        try writeWorkbookRels(to: xlRelsDir.appendingPathComponent("workbook.xml.rels"))
        try writeWorkbook(to: xlDir.appendingPathComponent("workbook.xml"), sheetName: sheetName)
        try writeStyles(to: xlDir.appendingPathComponent("styles.xml"))
        let sheet = worksheet(headers: headers, rows: rows, kinds: kinds)
        try sharedStringsXML(sheet.strings).write(
            to: xlDir.appendingPathComponent("sharedStrings.xml"), atomically: true, encoding: .utf8)
        try sheet.xml.write(
            to: worksheetsDir.appendingPathComponent("sheet1.xml"), atomically: true, encoding: .utf8)

        // Crear archivo ZIP
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }

        let archive: Archive
        do {
            archive = try Archive(url: url, accessMode: .create)
        } catch {
            throw XLSXWriteError.cannotCreateArchive
        }

        // Agregar todos los archivos al ZIP
        try addToArchive(archive, directory: workDir, relativeTo: workDir)
    }

    /// Genera una plantilla XLSX vacía con solo los encabezados.
    static func writeTemplate(to url: URL, headers: [String]) throws {
        try write(to: url, headers: headers, rows: [])
    }

    // MARK: - Private XML Generators

    private static func writeContentTypes(to url: URL) throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
            <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
            <Default Extension="xml" ContentType="application/xml"/>
            <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
            <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
            <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
            <Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>
        </Types>
        """
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func writeRootRels(to url: URL) throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
            <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func writeWorkbookRels(to url: URL) throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
            <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
            <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
            <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>
        </Relationships>
        """
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func writeWorkbook(to url: URL, sheetName: String) throws {
        try workbookXML(sheetName: sheetName).write(to: url, atomically: true, encoding: .utf8)
    }

    static func workbookXML(sheetName: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
            <sheets>
                <sheet name="\(escapeXML(validSheetName(sheetName)))" sheetId="1" r:id="rId1"/>
            </sheets>
        </workbook>
        """
    }

    /// Excel rechaza el libro entero si el nombre de la pestaña lleva `[ ] : * ? / \`, pasa de 31 caracteres o
    /// está vacío.
    static func validSheetName(_ name: String) -> String {
        let forbidden = CharacterSet(charactersIn: "[]:*?/\\")
        let cleaned = String(String.UnicodeScalarView(name.unicodeScalars.filter { !forbidden.contains($0) }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = String(cleaned.prefix(31))
        return trimmed.isEmpty ? "Sheet1" : trimmed
    }

    private static func writeStyles(to url: URL) throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
            <numFmts count="1">
                <numFmt numFmtId="164" formatCode="yyyy\\-mm\\-dd"/>
            </numFmts>
            <fonts count="2">
                <font><sz val="11"/><name val="Calibri"/></font>
                <font><b/><sz val="11"/><name val="Calibri"/></font>
            </fonts>
            <fills count="2">
                <fill><patternFill patternType="none"/></fill>
                <fill><patternFill patternType="gray125"/></fill>
            </fills>
            <borders count="1">
                <border><left/><right/><top/><bottom/><diagonal/></border>
            </borders>
            <cellStyleXfs count="1">
                <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
            </cellStyleXfs>
            <cellXfs count="3">
                <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
                <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>
                <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
            </cellXfs>
        </styleSheet>
        """
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    // MARK: - Celdas (H19, card YAL-89)

    /// Cómo se escribe una columna.
    enum CellKind: Equatable {
        case text
        /// Un número (importe, tasa): `<v>` con el valor y sin texto compartido.
        case number
        /// Una fecha «yyyy-MM-dd»: el número de serie de Excel con el formato de fecha (estilo 2).
        case date
    }

    /// El tipo de cada columna por su nombre en el archivo: `amount`, `split_total` y `exchange_rate` son números y
    /// `date` es fecha. El resto, texto, como siempre. Los nombres son los del export y del import (`csvHeaderTitle`).
    static func cellKinds(forHeaders headers: [String]) -> [CellKind] {
        headers.map { header in
            switch header.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "amount", "split_total", "exchange_rate": return .number
            case "date": return .date
            default: return .text
            }
        }
    }

    /// El valor de una celda numérica, en la forma que guarda Excel («-12.5»), o `nil` si no es un número.
    /// El texto entero tiene que ser el número (signo opcional, dígitos y como mucho un punto decimal):
    /// `Decimal(string:)` lee solo el principio, y «1.234.567» saldría 1,234.
    static func numberValue(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.hasPrefix("-") ? trimmed.dropFirst() : Substring(trimmed)
        let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let decimal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        return NSDecimalNumber(decimal: decimal).stringValue
    }

    /// El número de serie de Excel de una fecha «yyyy-MM-dd» (días desde el 30-dic-1899), o `nil`. Se cuenta en
    /// calendario gregoriano y UTC: es un día, no un instante, y no debe moverse con la zona del teléfono.
    static func excelSerial(fromISODate text: String) -> Int? {
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              parts[0].count == 4 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        guard let utc = TimeZone(identifier: "UTC") else { return nil }
        calendar.timeZone = utc
        let epoch = DateComponents(year: 1899, month: 12, day: 30)
        let target = DateComponents(year: year, month: month, day: day)
        guard let from = calendar.date(from: epoch), let to = calendar.date(from: target),
              calendar.dateComponents([.year, .month, .day], from: to) == target,
              let days = calendar.dateComponents([.day], from: from, to: to).day
        else { return nil }
        return days
    }

    /// La hoja y sus textos compartidos. Cabecera en negrita; cada celda con su tipo, o texto si no se lee como tal.
    static func worksheet(headers: [String], rows: [[String]], kinds: [CellKind]) -> (xml: String, strings: [String]) {
        var strings: [String] = []
        var sheetData = ""

        func textCell(_ reference: String, _ value: String, style: String = "") -> String {
            strings.append(value)
            return "<c r=\"\(reference)\" t=\"s\"\(style)><v>\(strings.count - 1)</v></c>"
        }

        sheetData += "<row r=\"1\">"
        for (colIndex, header) in headers.enumerated() {
            sheetData += textCell("\(columnLetter(colIndex))1", header, style: " s=\"1\"")
        }
        sheetData += "</row>"

        for (rowIndex, row) in rows.enumerated() {
            let excelRow = rowIndex + 2 // Excel rows are 1-based, +1 for header
            sheetData += "<row r=\"\(excelRow)\">"
            for (colIndex, value) in row.enumerated() where colIndex < headers.count {
                let reference = "\(columnLetter(colIndex))\(excelRow)"
                let kind = colIndex < kinds.count ? kinds[colIndex] : .text
                switch kind {
                case .number:
                    if let number = numberValue(value) {
                        sheetData += "<c r=\"\(reference)\"><v>\(number)</v></c>"
                        continue
                    }
                case .date:
                    if let serial = excelSerial(fromISODate: value) {
                        sheetData += "<c r=\"\(reference)\" s=\"2\"><v>\(serial)</v></c>"
                        continue
                    }
                case .text:
                    break
                }
                // Vacía o que no se lee como su tipo: texto, como siempre.
                sheetData += textCell(reference, value)
            }
            sheetData += "</row>"
        }

        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
            <sheetData>
            \(sheetData)
            </sheetData>
        </worksheet>
        """
        return (xml, strings)
    }

    private static func sharedStringsXML(_ strings: [String]) -> String {
        let siElements = strings.map { "<si><t>\(escapeXML($0))</t></si>" }.joined()
        return """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="\(strings.count)" uniqueCount="\(strings.count)">
        \(siElements)
        </sst>
        """
    }

    // MARK: - Helpers

    private static func columnLetter(_ index: Int) -> String {
        var result = ""
        var num = index
        while num >= 0 {
            let scalarValue = 65 + (num % 26)
            guard let scalar = UnicodeScalar(scalarValue) else { break }
            result = String(scalar) + result
            num = num / 26 - 1
        }
        return result
    }

    private static func escapeXML(_ string: String) -> String {
        // First, remove invalid XML characters (control chars except tab, newline, carriage return)
        let validChars = string.unicodeScalars.filter { scalar in
            let value = scalar.value
            // Valid XML 1.0 chars: #x9 | #xA | #xD | [#x20-#xD7FF] | [#xE000-#xFFFD] | [#x10000-#x10FFFF]
            return value == 0x9 || value == 0xA || value == 0xD ||
                   (value >= 0x20 && value <= 0xD7FF) ||
                   (value >= 0xE000 && value <= 0xFFFD) ||
                   (value >= 0x10000 && value <= 0x10FFFF)
        }
        var escaped = String(String.UnicodeScalarView(validChars))

        // Then escape XML special characters
        escaped = escaped.replacing("&", with: "&amp;")
        escaped = escaped.replacing("<", with: "&lt;")
        escaped = escaped.replacing(">", with: "&gt;")
        escaped = escaped.replacing("\"", with: "&quot;")
        escaped = escaped.replacing("'", with: "&apos;")
        return escaped
    }

    private static func addToArchive(_ archive: Archive, directory: URL, relativeTo baseURL: URL) throws {
        let fileManager = FileManager.default
        let contents = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)

        for item in contents {
            var isDirectory: ObjCBool = false
            fileManager.fileExists(atPath: item.path, isDirectory: &isDirectory)

            let relativePath = item.path.replacing(baseURL.path + "/", with: "")

            if isDirectory.boolValue {
                try addToArchive(archive, directory: item, relativeTo: baseURL)
            } else {
                try archive.addEntry(with: relativePath, relativeTo: baseURL)
            }
        }
    }
}
