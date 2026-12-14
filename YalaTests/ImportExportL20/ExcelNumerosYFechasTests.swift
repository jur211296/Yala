//
//  ExcelNumerosYFechasTests.swift
//  YalaTests
//
//  Lote L20, card YAL-89 (H19 de la auditoría del import): el .xlsx que exporta Yala guarda los importes como número y
//  la fecha como fecha de Excel, para que la hoja de cálculo sume y ordene sin convertir. Antes todo era texto
//  compartido (`t="s"`). Las columnas y su orden no cambian.
//

import Foundation
import Testing

@testable import Yala

@Suite("Export L20 · El Excel guarda importes como número y fechas como fecha")
@MainActor
struct ExcelNumerosYFechasTests {

    private let headers = ["date", "amount", "currency", "category", "subcategory", "note", "exchange_rate", "rate_currency"]
    private let rows = [
        ["2026-10-05", "-45.90", "PEN", "Comida", "Restaurante", "12", "3.75", "USD"],
        ["2026-01-31", "1500.00", "PEN", "Sueldo", "Mensual", "", "", ""],
    ]

    @Test("Leído de vuelta, el importe y la tasa son números y la fecha vuelve como el mismo día")
    func readBack_amountsAreNumbers_andDatesRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("excel-\(UUID().uuidString).xlsx")
        try XLSXWriter.write(to: url, headers: headers, rows: rows)
        defer { remove(url) }

        let table = try XLSXReader.readTable(from: url)
        #expect(table.rows.count == 2)
        let first = try #require(table.rows.first)
        #expect(first.amountIsNumber, "El importe tiene que ser un número de Excel, no texto.")
        #expect(first.exchangeRateIsNumber)
        #expect(Decimal(string: first.amount) == Decimal(string: "-45.9"))
        #expect(first.date == "2026-10-05")
        #expect(first.note == "12", "Una nota que parece un número sigue siendo texto.")
        #expect(table.rows.last?.date == "2026-01-31")
        #expect(table.rows.last?.amountIsNumber == true)
    }

    @Test("En la hoja, la fecha es su número de serie con formato de fecha, y el importe va sin texto compartido")
    func worksheet_writesSerialDatesAndNumbers() throws {
        let sheet = XLSXWriter.worksheet(
            headers: headers, rows: rows, kinds: XLSXWriter.cellKinds(forHeaders: headers))
        #expect(sheet.xml.contains("<c r=\"A2\" s=\"2\"><v>46300</v></c>"))
        #expect(sheet.xml.contains("<c r=\"B2\"><v>-45.9</v></c>"))
        #expect(sheet.xml.contains("<c r=\"G2\"><v>3.75</v></c>"))
        // Una tasa vacía no es un cero: sigue como celda de texto vacía.
        #expect(!sheet.xml.contains("<c r=\"G3\"><v>"))
        #expect(sheet.strings.contains("Comida") && !sheet.strings.contains("-45.90"))
        // Las fechas se ordenan como números: enero va antes que octubre.
        let enero = try #require(XLSXWriter.excelSerial(fromISODate: "2026-01-31"))
        let octubre = try #require(XLSXWriter.excelSerial(fromISODate: "2026-10-05"))
        #expect(enero < octubre)
    }

    @Test("Lo que no se lee como su tipo queda como texto; las demás columnas, como siempre")
    func unreadableCells_stayText() {
        #expect(XLSXWriter.cellKinds(forHeaders: ["date", "amount", "split_total", "exchange_rate", "note", "time"])
                == [.date, .number, .number, .number, .text, .text])
        #expect(XLSXWriter.numberValue("abc") == nil)
        #expect(XLSXWriter.numberValue("") == nil)
        #expect(XLSXWriter.numberValue("1,500.00") == nil)
        #expect(XLSXWriter.numberValue("1500.00") == "1500")
        #expect(XLSXWriter.numberValue("-0.5") == "-0.5")
        // El texto entero tiene que ser el número: Decimal(string:) leería solo el principio.
        for notANumber in ["1.234.567", "12.", ".5", "-", "1-2", "--3", "\u{2212}12.50", "1e3"] {
            #expect(XLSXWriter.numberValue(notANumber) == nil, "\(notANumber) no es un número de Excel")
        }
        #expect(XLSXWriter.excelSerial(fromISODate: "2026-02-30") == nil)
        #expect(XLSXWriter.excelSerial(fromISODate: "05/10/2026") == nil)
        let sheet = XLSXWriter.worksheet(
            headers: ["date", "amount"], rows: [["ayer", "mucho"]], kinds: [.date, .number])
        #expect(sheet.strings == ["date", "amount", "ayer", "mucho"])
    }

    private func remove(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Issue.record("ExcelNumerosYFechasTests: Error: \(error)")
        }
    }
}
