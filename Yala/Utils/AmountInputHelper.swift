//
//  AmountInputHelper.swift
//  Yala
//
//  Shared amount input filtering logic.
//

import Foundation
import SwiftUI
import UIKit

enum AmountInputHelper {

    /// Filters amount input: digits + one decimal (max 2 places) + thousand grouping separators.
    /// Formats the integer part with locale grouping separators in real time (e.g. "12345" → "12,345").
    nonisolated static func filterAmountInput(_ input: String) -> String {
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
    /// `filter` es el que dio `formatted`; los signos de una cuenta («12+8») cuentan como los dígitos.
    static func caretOffset(
        afterReformatting original: String, caretOffset: Int, into formatted: String,
        filter: (String) -> String = filterAmountInput
    ) -> Int {
        let decimalSeparator = Character(Locale.current.decimalSeparator ?? ".")
        func isSignificant(_ character: Character) -> Bool {
            character.isNumber || character == decimalSeparator || MontoConSignosLogic.esSigno(character)
        }
        let caret = min(max(0, caretOffset), original.count)
        // Lo que sobrevive delante del cursor es lo que el filtro deja de lo escrito hasta él.
        let ahead = filter(String(original.prefix(caret))).filter(isSignificant).count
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
    /// no lo haga retroceder. `nil` si el filtro no cambia nada: así no se toca la selección del sistema. El campo con foco ya
    /// queda con el texto y el cursor puestos (`AmountLiveField.show`); quien llama guarda el texto.
    ///
    /// **Antes de reescribir se vacían las teclas en cola y se parte del texto VIVO del campo, no de `newValue`** (card
    /// YAL-483, 16-dic-2026). Con la app trabada un momento, las teclas esperan en la cola del teclado; cuando SwiftUI
    /// escribía el texto con la coma, UIKit las procesaba DENTRO de ese cambio y después ponía el texto viejo encima:
    /// «1249.5» quedaba en «12,495» y de dos ⌫ seguidos se perdía uno. Ver `AmountLiveField`.
    static func reformatKeepingCaret(
        _ newValue: String,
        selection: TextSelection?,
        filter: (String) -> String = filterAmountInput,
        live: ((String) -> AmountLiveField?)? = nil
    ) -> (text: String, selection: TextSelection)? {
        // Solo si se va a reescribir: sin reescritura no hay nada que pise las teclas en cola.
        guard filter(newValue) != newValue else { return nil }
        // `live` solo lo cambian las pruebas.
        let field = if let live { live(newValue) } else { AmountLiveField.settled(showing: newValue) }
        let typed = AmountLiveText(text: newValue, caret: caretOffset(of: selection, in: newValue))
        let settled = field?.content ?? typed
        let filtered = filter(settled.text)
        let caret = caretOffset(afterReformatting: settled.text, caretOffset: settled.caret, into: filtered, filter: filter)
        field?.show(AmountLiveText(text: filtered, caret: caret))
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
    nonisolated static func parseDecimal(_ text: String, locale: Locale = .current) -> Double {
        let grouping = locale.groupingSeparator ?? ","
        let decimal = locale.decimalSeparator ?? "."
        let cleaned = text.replacing(grouping, with: "").replacing(decimal, with: ".")
        // Un número imposible (200 cifras seguidas) se lee como lo ilegible: 0. Ver `representable`.
        guard let value = Double(cleaned), representable(value) != nil else { return 0 }
        return value
    }

    /// `value` en `Decimal`, o `nil` si no es un monto con el que se pueda operar.
    ///
    /// `Decimal(_:)` **cierra la app** con un infinito, y con un `Double` finito que no le cabe (desde ~1e145) devuelve
    /// NaN sin avisar. Los dos se escribían en un campo de monto: 309 cifras cerraban la app al guardar (YALA-IOS-1J) y
    /// 200 se guardaban y cerraban el Panel en cada arranque (YALA-IOS-1H).
    nonisolated static func representable(_ value: Double) -> Decimal? {
        guard value.isFinite else { return nil }
        let decimal = Decimal(value)
        return decimal.isNaN ? nil : decimal
    }

    /// Formats a Double with thousand grouping separators and 2 decimal places, respecting locale.
    nonisolated static func formatWithGrouping(_ value: Double, locale: Locale = .current) -> String {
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

/// Lo escrito en un campo de monto y su cursor, en caracteres.
struct AmountLiveText: Equatable {
    var text: String
    var caret: Int
}

/// El campo de texto que se está editando, leído de UIKit con sus teclas pendientes ya aplicadas.
///
/// Medido con la pila el 16-dic-2026 (iOS 27.2): `-[UITextField setAttributedText:]` —por donde SwiftUI reescribe el
/// campo— avisa a su `inputDelegate` de que la selección va a cambiar, y el teclado responde ejecutando todas las teclas
/// en cola (`prepareForSelectionChange` → `waitUntilAllTasksAreFinished`) antes de que el setter ponga SU texto. Aquí se
/// da ese mismo aviso primero, con API pública, y se lee el resultado: cuando SwiftUI escribe, la cola ya está vacía.
struct AmountLiveField {
    private let field: UITextField
    /// Lo escrito de verdad, con las teclas que estaban en cola.
    let content: AmountLiveText

    /// El campo con foco tras vaciar sus teclas en cola. `nil` si lo que tiene el foco no es el campo que enseña `newValue`
    /// (un monto puesto por código mientras se escribe en otro sitio): ahí se reformatea `newValue`, como antes.
    static func settled(showing newValue: String) -> AmountLiveField? {
        FirstResponderProbe.found = nil
        UIApplication.shared.sendAction(#selector(UIResponder.yalaReportFirstResponder), to: nil, from: nil, for: nil)
        defer { FirstResponderProbe.found = nil }
        guard let field = FirstResponderProbe.found as? UITextField else { return nil }
        return AmountLiveField(settling: field, showing: newValue)
    }

    init?(settling field: UITextField, showing newValue: String) {
        // Con un texto a medio componer (marcado), avisar lo confirmaría: se deja el camino de antes.
        guard field.text == newValue, field.markedTextRange == nil else { return nil }
        field.inputDelegate?.selectionWillChange(field)
        field.inputDelegate?.selectionDidChange(field)
        let text = field.text ?? ""
        let caret = field.selectedTextRange.map { field.offset(from: field.beginningOfDocument, to: $0.end) }
        self.field = field
        content = AmountLiveText(
            text: text,
            caret: caret.map { AmountInputHelper.characterOffset(utf16Offset: $0, in: text) } ?? text.count)
    }

    /// Pone el resultado en el campo, texto y cursor, sin esperar a SwiftUI: con la cola recién vaciada nada se cuela, y
    /// SwiftUI encuentra el texto ya puesto. Además, SwiftUI no repinta un campo cuyo texto cambió mientras atendía el
    /// `onChange` (medido: el valor quedaba en «10,495» y el campo seguía en «1,049,5»).
    func show(_ result: AmountLiveText) {
        guard field.text != result.text else { return }
        // Con el estilo que ya tenía: `text` a secas lo devolvería a los atributos de serie del campo.
        let style = field.attributedText.flatMap { $0.length > 0 ? $0.attributes(at: 0, effectiveRange: nil) : nil }
        field.attributedText = NSAttributedString(string: result.text, attributes: style ?? field.defaultTextAttributes)
        let utf16Caret = String(result.text.prefix(result.caret)).utf16.count
        guard let position = field.position(from: field.beginningOfDocument, offset: utf16Caret) else { return }
        field.selectedTextRange = field.textRange(from: position, to: position)
    }

    /// Escribe `text` detrás de todo como lo haría el teclado, soltando lo seleccionado.
    ///
    /// Con el monto de un favorito seleccionado, SwiftUI vuelve a poner esa selección al repintar (medido con trazas el
    /// 1-ene-2027: cursor en 6, y un turno después 0..<5), y la tecla siguiente borraba el monto. Se suelta otra vez cuando
    /// ya repintó; una sola vez basta.
    func typeAtEnd(_ text: String) {
        moveCaretToEnd()
        field.insertText(text)
        let written = field.text
        DispatchQueue.main.async {
            guard field.text == written, field.selectedTextRange?.isEmpty == false else { return }
            moveCaretToEnd()
        }
    }

    private func moveCaretToEnd() {
        let end = field.endOfDocument
        field.selectedTextRange = field.textRange(from: end, to: end)
    }
}

extension Binding where Value == TextSelection? {
    /// La selección de un campo de monto que SwiftUI solo escribe cuando la app la pide (seleccionar todo el importe de un
    /// favorito), y no en cada repintado.
    ///
    /// Con `selection: $seleccion` a secas, SwiftUI guarda ahí el cursor en cada tecla y lo vuelve a escribir en el campo
    /// cada vez que repinta. Escribir la selección también ejecuta las teclas en cola, pero en mitad del repintado, y SwiftUI
    /// descarta el cambio: con la app trabada, «1249.5» en otra moneda quedaba en «12,495» o «124.5» (medido con la pila, 6
    /// de 6; card YAL-483). Aquí, en cuanto la persona mueve el cursor o escribe, lo guardado vuelve a `nil`: no hay nada
    /// que reescribir. El cursor se lee del campo (`AmountLiveField`).
    var onlyWhenRequested: Binding<TextSelection?> {
        Binding(
            get: { wrappedValue },
            set: { _ in
                guard wrappedValue != nil else { return }
                wrappedValue = nil
            })
    }
}

/// Quién tiene el foco: una acción sin destino llega al primer respondedor, y él se apunta.
private enum FirstResponderProbe {
    static weak var found: UIResponder?
}

private extension UIResponder {
    @objc func yalaReportFirstResponder() { FirstResponderProbe.found = self }
}
