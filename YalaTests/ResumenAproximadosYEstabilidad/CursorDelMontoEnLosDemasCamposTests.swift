//
//  CursorDelMontoEnLosDemasCamposTests.swift
//  YalaTests / ResumenAproximadosYEstabilidad
//
//  Card `tablero-el-cursor-del-monto-retrocede-con-la-com-ajas` (encargo del 29-nov-2026). Nuevo registro ya recolocaba
//  el cursor tras la coma de miles (PR #1226); los demás campos de monto seguían reformateando sin tocar el cursor, que
//  se quedaba un espacio atrás y el dígito siguiente caía antes del último.
//
//  Se fija (1) la pieza común, `AmountInputHelper.reformatKeepingCaret`, imitando el teclado con una `TextSelection`
//  como la que mueve SwiftUI: teclear 1, 0, 4, 9, 5, 0, 0 da «1,049,500», también al borrar y con decimales; y (2) que
//  cada campo citado en el encargo pasa por ella con su selección.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

/// En el hilo principal, como el teclado: `TextSelection` llama a UIKit y fuera de él salta el Main Thread Checker.
@MainActor
@Suite("Cursor del monto en los demás campos")
struct CursorDelMontoEnLosDemasCamposTests {

    /// Un campo de monto tal como lo cablean las vistas: texto, selección y la pieza común en el `onChange`.
    @MainActor
    private struct Campo {
        var text = ""
        var selection: TextSelection?

        var caret: Int { AmountInputHelper.caretOffset(of: selection, in: text) }

        /// El teclado escribe en el cursor, deja el cursor detrás de lo escrito y la vista reformatea.
        private mutating func teclado(_ raw: String, caret: Int) {
            text = raw
            selection = TextSelection(insertionPoint: raw.index(raw.startIndex, offsetBy: caret))
            if let reformatted = AmountInputHelper.reformatKeepingCaret(raw, selection: selection) {
                text = reformatted.text
                selection = reformatted.selection
            }
        }

        mutating func type(_ characters: String) {
            for character in characters {
                let at = caret
                var raw = text
                raw.insert(character, at: raw.index(raw.startIndex, offsetBy: at))
                teclado(raw, caret: at + 1)
            }
        }

        mutating func backspace() {
            let at = caret
            guard at > 0 else { return }
            var raw = text
            raw.remove(at: raw.index(raw.startIndex, offsetBy: at - 1))
            teclado(raw, caret: at - 1)
        }

        mutating func moveCaret(to offset: Int) {
            selection = TextSelection(insertionPoint: text.index(text.startIndex, offsetBy: offset))
        }
    }

    private var decimal: String { Locale.current.decimalSeparator ?? "." }
    private var grouping: String { Locale.current.groupingSeparator ?? "," }

    @Test("Teclear 1, 0, 4, 9, 5, 0, 0 da «1,049,500» con el cursor siempre al final")
    func teclear1049500() {
        var campo = Campo()
        for digit in "1049500" {
            campo.type(String(digit))
            #expect(campo.caret == campo.text.count, "el cursor se quedó atrás tras «\(digit)»: \(campo.text)")
        }
        #expect(campo.text == "1\(grouping)049\(grouping)500", "con el bug: \(campo.text)")
    }

    @Test("Borrar desde el final deja el monto tecleado y el cursor al final")
    func borrarDesdeElFinal() {
        var campo = Campo()
        campo.type("1049500")
        campo.backspace()
        #expect(campo.text == "104\(grouping)950")
        #expect(campo.caret == campo.text.count)
        campo.backspace()
        campo.backspace()
        #expect(campo.text == "1\(grouping)049")
        #expect(campo.caret == campo.text.count)
    }

    @Test("Con decimales, el cursor sigue al final")
    func conDecimales() {
        var campo = Campo()
        campo.type("1049500")
        campo.type(decimal)
        campo.type("75")
        #expect(campo.text == "1\(grouping)049\(grouping)500\(decimal)75")
        #expect(campo.caret == campo.text.count)
    }

    @Test("Escribir en medio deja el cursor detrás del dígito escrito")
    func escribirEnMedio() {
        var campo = Campo()
        campo.type("1049")              // «1,049»
        campo.moveCaret(to: 1)          // tras el «1»
        campo.type("2")                 // «12,049»
        #expect(campo.text == "12\(grouping)049")
        #expect(campo.caret == 2, "el cursor tiene que quedar tras el 2: \(campo.caret)")
    }

    @Test("Sin cambio del filtro, la pieza no toca la selección")
    func sinCambio_noTocaLaSeleccion() {
        #expect(AmountInputHelper.reformatKeepingCaret("123", selection: nil) == nil)
    }

    @Test("Sin selección, el cursor se lee al final; con un índice del texto de antes, más largo, no se cae")
    func cursorSinSeleccion() {
        #expect(AmountInputHelper.caretOffset(of: nil, in: "1,049") == 5)
        let largo = "1,049,500"
        let ajena = TextSelection(insertionPoint: largo.index(largo.startIndex, offsetBy: 9))
        #expect(AmountInputHelper.caretOffset(of: ajena, in: "104,950") == 7, "fuera del texto: al final")
        let dentro = TextSelection(insertionPoint: largo.index(largo.startIndex, offsetBy: 3))
        #expect(AmountInputHelper.caretOffset(of: dentro, in: "104,950") == 3, "dentro del texto: su posición")
        // Borrar con el cursor de antes en el binding (SwiftUI puede actualizar la selección después del texto).
        #expect(AmountInputHelper.reformatKeepingCaret("104950", selection: ajena)?.text == "104,950")
    }

    // MARK: - Cableado: cada campo del encargo pasa por la pieza común con su selección

    private static let campos = [
        "Yala/App/Views/Transactions/Components/TransferAmountInputView.swift",
        "Yala/App/Views/Inbox/InboxDraftEditSheet.swift",
        "Yala/App/Views/Favorites/FavoriteEditorView.swift",
        "Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift",
        "Yala/App/Views/Groups/GroupExpenseFormView.swift",
        "Yala/App/Views/Groups/SettlementFormView.swift",
        "Yala/App/Views/Planning/BudgetEditorView.swift",
        "Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift",
        "Yala/App/Views/Planning/ScheduledPaymentEditorView.swift",
        "Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift",
        "Yala/App/Views/Records/BulkEditSheet.swift",
        "Yala/App/Views/Shared/SplitCalculatorSheet.swift",
        // Los que quedaron fuera del lote (encargo del 30-nov-2026, ticket `cursor-del-monto-campos-fuera-del-lote`).
        "Yala/App/Views/Accounts/AccountFormView.swift",
        "Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift",
        "Yala/App/Views/Accounts/AccountLineBalanceEditor.swift",
        "Yala/App/Views/Transactions/Components/ExchangeRateCapsule.swift",
        "Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift",
        "Yala/App/Views/Groups/GroupSplitEditorCard.swift",
        "Yala/App/Views/Groups/SplitLines/GroupSplitLineSheet.swift",
        "Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift",
        "Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift",
        "Yala/App/Views/Transactions/NewTransactionView.swift",
    ]

    private func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    @Test("Cada campo de monto del encargo reformatea con la pieza común y le pasa su selección al campo",
          arguments: campos)
    func cadaCampoUsaLaPiezaComun(_ fichero: String) throws {
        let code = try source(fichero)
        #expect(code.contains("AmountInputHelper.reformatKeepingCaret"), "\(fichero) no recoloca el cursor")
        // Ningún reformateo del monto sin cursor, se llame como se llame lo escrito (`newValue`, `nuevo`, `$0`…).
        #expect(code.range(of: #"AmountInputHelper\.filterAmountInput\((newValue|new|nuevo|texto|\$0)\)"#,
                           options: .regularExpression) == nil,
                "\(fichero) sigue reformateando sin cursor")
        #expect(code.range(of: #"(?s)TextField\(.{0,120}?text: (?:[^,(]+\([^)]*\)|[^,(]+),\s*selection: "#, options: .regularExpression) != nil,
                "\(fichero): el campo no recibe su selección")
    }

    @Test("Nuevo registro llama a la pieza común, sin su copia que leía el cursor sin guarda")
    func nuevoRegistro_sinCopiaSinGuarda() throws {
        let code = try source("Yala/App/Views/Transactions/NewTransactionView.swift")
        #expect(!code.contains("utf16Offset(in:"), "la copia leía el cursor con utf16Offset sin comparar con el final")
        #expect(!code.contains("func amountCaretOffset"))
    }

    @Test("El escaneo cubre todo campo de `Yala/App` que reformatea un monto")
    func ningunCampoQuedaFuera() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let app = root.appendingPathComponent("Yala/App")
        let enumerator = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)
        var sinCursor: [String] = []
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let code = try String(contentsOf: url, encoding: .utf8)
            // Un `onChange` que reescribe lo escrito con el filtro del monto, sin la pieza común.
            if code.range(of: #"filtered = AmountInputHelper\.filterAmountInput\(|filtrado = AmountInputHelper\.filterAmountInput\("#,
                          options: .regularExpression) != nil {
                sinCursor.append(url.lastPathComponent)
            }
        }
        #expect(sinCursor.isEmpty, "reformatean sin recolocar el cursor: \(sinCursor)")
    }

    @Test("Transferencias: los dos importes, origen y destino, pasan por la pieza común")
    func transferencia_origenYDestino() throws {
        let code = try source("Yala/App/Views/Transactions/Components/TransferAmountInputView.swift")
        #expect(code.components(separatedBy: "AmountInputHelper.reformatKeepingCaret(").count - 1 == 2)
        #expect(code.contains("selection: $amountSelection"))
        #expect(code.contains("selection: $destinationSelection"))
    }
}
