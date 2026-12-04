//
//  AmountCaretAfterGroupingTests.swift
//  YalaTests
//
//  Cursor del monto que retrocedía al llegar a miles (Jürgen, 28-nov-2026, iPhone con TestFlight): al escribir el 4.º
//  dígito aparecía la coma de miles y el cursor quedaba antes del último dígito, así que el siguiente caía en el lugar
//  equivocado. `AmountInputHelper.caretOffset(afterReformatting:…)` lo deja con lo mismo detrás que antes de reformatear.
//  Estas pruebas imitan el teclado: insertan o borran en el cursor, filtran como la vista y recolocan.
//

import Foundation
import Testing
@testable import Yala

@Suite("Cursor del monto tras poner los separadores de miles")
struct AmountCaretAfterGroupingTests {

    /// El campo tal como lo ve la persona: el texto y el cursor (en caracteres).
    private struct Field {
        var text = ""
        var caret = 0

        /// Lo que hace la vista: el teclado escribe en el cursor y, si el filtro reescribe el texto, se recoloca.
        mutating func apply(_ raw: String, caretAfterEdit: Int) {
            let filtered = AmountInputHelper.filterAmountInput(raw)
            if filtered == raw {
                text = raw
                caret = caretAfterEdit
            } else {
                caret = AmountInputHelper.caretOffset(afterReformatting: raw, caretOffset: caretAfterEdit, into: filtered)
                text = filtered
            }
        }

        mutating func type(_ characters: String) {
            for character in characters {
                var raw = text
                raw.insert(character, at: raw.index(raw.startIndex, offsetBy: caret))
                apply(raw, caretAfterEdit: caret + 1)
            }
        }

        mutating func backspace() {
            guard caret > 0 else { return }
            var raw = text
            raw.remove(at: raw.index(raw.startIndex, offsetBy: caret - 1))
            apply(raw, caretAfterEdit: caret - 1)
        }
    }

    private var decimal: String { Locale.current.decimalSeparator ?? "." }

    @Test("Teclear 1049500 seguido da el monto tecleado con el cursor al final")
    func typingDigitsInARow_keepsTheCaretAtTheEnd() {
        var field = Field()
        for digit in "1049500" {
            field.type(String(digit))
            #expect(field.caret == field.text.count, "El cursor se quedó atrás tras «\(digit)»: \(field.text)")
        }
        #expect(field.text == AmountInputHelper.filterAmountInput("1049500"))
        #expect(field.text.filter(\.isNumber) == "1049500")
    }

    @Test("Con decimales, el cursor sigue al final y el monto sale como se tecleó")
    func typingWithDecimals_keepsTheCaretAtTheEnd() {
        var field = Field()
        field.type("12345")
        field.type(decimal)
        field.type("67")
        #expect(field.caret == field.text.count)
        #expect(field.text == AmountInputHelper.filterAmountInput("12345\(decimal)67"))
    }

    @Test("Borrar desde el final recoloca sin saltos")
    func deletingFromTheEnd_keepsTheCaretAtTheEnd() {
        var field = Field()
        field.type("1049500")
        for _ in 0..<4 {
            field.backspace()
            #expect(field.caret == field.text.count, "Tras borrar: \(field.text)")
        }
        #expect(field.text == AmountInputHelper.filterAmountInput("104"))
    }

    @Test("Escribir en medio deja el cursor detrás de lo escrito")
    func typingInTheMiddle_leavesTheCaretAfterTheNewDigit() {
        var field = Field()
        field.type("1500")
        // Cursor justo detrás del «1» (antes del separador de miles).
        field.caret = 1
        field.type("2")
        #expect(field.text == AmountInputHelper.filterAmountInput("12500"))
        // Detrás del cursor quedan «500»: los tres dígitos de antes.
        let behind = field.text.dropFirst(field.caret).filter(\.isNumber)
        #expect(behind == "500")
    }

    @Test("Borrar en medio quita el dígito de la izquierda del cursor y lo deja en su sitio")
    func deletingInTheMiddle_keepsTheDigitsBehind() {
        var field = Field()
        field.type("1049500")
        // Cursor detrás del «4» de «1,049,500».
        let text = field.text
        let afterFour = text.firstIndex(of: "4").map { text.distance(from: text.startIndex, to: $0) + 1 } ?? 0
        field.caret = afterFour
        field.backspace()
        #expect(field.text.filter(\.isNumber) == "109500")
        #expect(field.text.dropFirst(field.caret).filter(\.isNumber) == "9500")
    }

    @Test("Un tercer decimal que el filtro descarta no deja el cursor antes de lo recién escrito")
    func droppedThirdDecimal_keepsTheCaretAfterTheNewDigit() {
        var field = Field()
        field.type("12\(decimal)34")
        // Cursor justo detrás del separador decimal.
        field.caret = 3
        field.type("5")
        #expect(field.text == AmountInputHelper.filterAmountInput("12\(decimal)53"))
        // Detrás del cursor queda solo el «3»: el «5» recién escrito va delante.
        #expect(field.text.dropFirst(field.caret).filter(\.isNumber) == "3")
    }

    @Test("Cursor delante del último dígito al poner la coma de miles: sigue delante de ese dígito")
    func caretBeforeTheLastDigit_staysBeforeIt() {
        let filtered = AmountInputHelper.filterAmountInput("1049")
        let offset = AmountInputHelper.caretOffset(afterReformatting: "1049", caretOffset: 3, into: filtered)
        #expect(filtered.dropFirst(offset).filter(\.isNumber) == "9")
    }

    @Test("Sin el arreglo, el cursor caía antes del último dígito (control del escenario)")
    func withoutRepositioning_theCaretFallsBehindTheLastDigit() {
        // Lo que hacía UIKit: el cursor conserva su posición numérica en el texto nuevo.
        let raw = "1049"
        let filtered = AmountInputHelper.filterAmountInput(raw)
        #expect(filtered.count == 5, "El escenario necesita el separador de miles: \(filtered)")
        #expect(raw.count < filtered.count, "Sin recolocar, el cursor queda en 4 de 5: antes del último dígito.")
        #expect(AmountInputHelper.caretOffset(afterReformatting: raw, caretOffset: raw.count, into: filtered) == 5)
    }

    @Test("Una posición UTF-16 se pasa a caracteres y se acota al texto")
    func utf16OffsetToCharacters_isClamped() {
        #expect(AmountInputHelper.characterOffset(utf16Offset: 3, in: "1,049") == 3)
        #expect(AmountInputHelper.characterOffset(utf16Offset: 99, in: "1,049") == 5)
        #expect(AmountInputHelper.characterOffset(utf16Offset: 0, in: "") == 0)
        // Un separador de miles de dos bytes en UTF-16 no existe, pero uno no ASCII (espacio fino) cuenta como uno.
        #expect(AmountInputHelper.characterOffset(utf16Offset: 2, in: "1\u{202F}049") == 2)
    }
}
