//
//  AmountInputHelper.swift
//  Yala
//
//  Shared amount input filtering logic.
//

import Foundation
import SwiftUI

enum AmountInputHelper {

    /// Filters amount input: digits + one decimal (max 2 places) + thousand grouping separators.
    /// Formats the integer part with locale grouping separators in real time (e.g. "12345" → "12,345").
    static func filterAmountInput(_ input: String) -> String {
        let decimalSeparator = Locale.current.decimalSeparator ?? "."
        let groupingSeparator = Locale.current.groupingSeparator ?? ","

        // Step 1: Extract only digits and one decimal separator
        var digits = ""
        var hasDecimal = false
        var decimalCount = 0

        for char in input {
            if char.isNumber {
                if hasDecimal {
                    if decimalCount < 2 {
                        digits.append(char)
                        decimalCount += 1
                    }
                } else {
                    digits.append(char)
                }
            } else if String(char) == groupingSeparator && !hasDecimal {
                continue // Strip existing grouping separators
            } else if String(char) == decimalSeparator || char == "." || char == "," {
                if !hasDecimal {
                    digits.append(decimalSeparator.first ?? ".")
                    hasDecimal = true
                }
            }
        }

        // Step 2: Remove leading zeros except "0.x" pattern
        while digits.hasPrefix("0") && digits.count > 1 {
            let secondChar = digits[digits.index(after: digits.startIndex)]
            if String(secondChar) == decimalSeparator { break }
            digits = String(digits.dropFirst())
        }

        // Step 3: Add grouping separators to integer part
        guard !digits.isEmpty else { return "" }

        let parts = digits.split(separator: Character(decimalSeparator), maxSplits: 1, omittingEmptySubsequences: false)
        let integerPart = String(parts[0])
        let decimalPart = parts.count > 1 ? String(parts[1]) : nil

        // Insert grouping separators every 3 digits from the right
        var grouped = ""
        for (index, char) in integerPart.reversed().enumerated() {
            if index > 0 && index % 3 == 0 {
                grouped.append(groupingSeparator.first ?? ",")
            }
            grouped.append(char)
        }
        grouped = String(grouped.reversed())

        if let dec = decimalPart {
            return grouped + decimalSeparator + dec
        } else if hasDecimal {
            return grouped + decimalSeparator
        }
        return grouped
    }

    /// Dónde va el cursor después de que `filterAmountInput` reescriba el monto (Jürgen, 28-nov-2026, en su iPhone): al
    /// escribir el 4.º dígito aparecía la coma de miles y el cursor quedaba un espacio atrás, así que el dígito siguiente
    /// caía antes del último. Cuenta los dígitos (y el decimal) que quedan DETRÁS del cursor una vez filtrado el texto, y
    /// lo deja con esos mismos detrás: los separadores de miles que se pusieron o se quitaron no lo mueven, y lo que el
    /// filtro descarta (un tercer decimal) tampoco cuenta. `caretOffset` y el resultado son posiciones en caracteres
    /// (`Character`), no en UTF-16.
    static func caretOffset(afterReformatting original: String, caretOffset: Int, into formatted: String) -> Int {
        let decimalSeparator = Character(Locale.current.decimalSeparator ?? ".")
        func isSignificant(_ character: Character) -> Bool { character.isNumber || character == decimalSeparator }
        let caret = min(max(0, caretOffset), original.count)
        // Lo que sobrevive delante del cursor es lo que el filtro deja de lo escrito hasta él.
        let ahead = filterAmountInput(String(original.prefix(caret))).filter(isSignificant).count
        var behind = max(0, formatted.filter(isSignificant).count - ahead)
        guard behind > 0 else { return formatted.count }
        var offset = formatted.count
        for character in formatted.reversed() {
            guard behind > 0 else { break }
            offset -= 1
            if isSignificant(character) { behind -= 1 }
        }
        return offset
    }

    /// La pieza común de los campos de monto (encargo del 29-nov-2026): filtra lo escrito con `filterAmountInput` y
    /// devuelve el texto nuevo y el cursor recolocado con `caretOffset(afterReformatting:…)`, para que la coma de miles
    /// no lo haga retroceder. `nil` si el filtro no cambia nada: así no se toca la selección del sistema. El campo asigna
    /// el texto y, si sigue con el foco, la selección.
    static func reformatKeepingCaret(
        _ newValue: String, selection: TextSelection?
    ) -> (text: String, selection: TextSelection)? {
        let filtered = filterAmountInput(newValue)
        guard filtered != newValue else { return nil }
        let caret = caretOffset(
            afterReformatting: newValue, caretOffset: caretOffset(of: selection, in: newValue), into: filtered)
        return (filtered, TextSelection(insertionPoint: filtered.index(filtered.startIndex, offsetBy: caret)))
    }

    /// El cursor de `selection` en `text`, en caracteres; sin selección, al final. El índice puede venir del texto de antes
    /// (más largo, tras borrar): `utf16Offset(in:)` con un índice fuera del texto CIERRA la app («String index is out of
    /// bounds», medido en esta prueba el 29-nov-2026), así que antes se compara con el final —comparar índices no valida
    /// nada— y uno que no cae en una frontera de este texto se lee como el final.
    static func caretOffset(of selection: TextSelection?, in text: String) -> Int {
        guard let selection else { return text.count }
        let caret: String.Index
        switch selection.indices {
        case .selection(let range):
            caret = range.upperBound
        case .multiSelection(let ranges):
            guard let last = ranges.ranges.last else { return text.count }
            caret = last.upperBound
        @unknown default:
            return text.count
        }
        guard caret <= text.endIndex, let aligned = String.Index(caret, within: text) else { return text.count }
        return text.distance(from: text.startIndex, to: aligned)
    }

    /// Una posición en UTF-16 pasada a caracteres, acotada al texto. La selección de un `TextField` llega como índice
    /// de `String`, que puede venir del texto de antes: se lee su posición y se acota, sin tocar el texto con él.
    static func characterOffset(utf16Offset: Int, in text: String) -> Int {
        var consumed = 0
        var characters = 0
        for character in text {
            let width = character.utf16.count
            guard consumed + width <= utf16Offset else { break }
            consumed += width
            characters += 1
        }
        return characters
    }

    /// Parses a text field value to Double, handling locale grouping and decimal separators.
    static func parseDecimal(_ text: String, locale: Locale = .current) -> Double {
        let grouping = locale.groupingSeparator ?? ","
        let decimal = locale.decimalSeparator ?? "."
        let cleaned = text.replacing(grouping, with: "").replacing(decimal, with: ".")
        return Double(cleaned) ?? 0
    }

    /// Formats a Double with thousand grouping separators and 2 decimal places, respecting locale.
    static func formatWithGrouping(_ value: Double, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    /// Filters input to only allow whole numbers (no decimal).
    /// Used for fields like "people count" or "shares".
    static func filterIntegerInput(_ input: String) -> String {
        var result = ""
        for char in input {
            if char.isNumber {
                result.append(char)
            }
        }

        // Remove leading zeros
        while result.hasPrefix("0") && result.count > 1 {
            result = String(result.dropFirst())
        }

        return result
    }
}
