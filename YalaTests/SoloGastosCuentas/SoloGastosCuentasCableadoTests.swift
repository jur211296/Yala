//
//  SoloGastosCuentasCableadoTests.swift
//  YalaTests
//
//  El cableado de las vistas del lote A de la auditoría «Solo gastos» 2.4, leído del código: la lógica se prueba en
//  `SoloGastosCuentasTests`, pero borrar la línea que la conecta a la pantalla apagaría el cambio sin un rojo. Cada
//  comprobación fija también la rama sin el modo, que tiene que seguir igual.
//

import Foundation
import Testing

@Suite("Solo gastos · cuentas sin saldos · cableado")
struct SoloGastosCuentasCableadoTests {

    @Test func laHojaDeLaCuenta_conElModo_titulaGastoPorLaAgrupacion() throws {
        let code = try Self.code("Yala/App/Views/Accounts/AnalisisCuenta/AccountAnalysisCharts.swift")
        #expect(code.contains(
            "customTitle: isExpensesOnlyMode ? L10n.AsistenteCuenta.SoloGastos.gastoPor(analysis.cashFlowGrouping) : nil,"
        ), "La hoja de la cuenta perdió «Gasto por…» con el modo (o lo pone también sin él).")
    }

    @Test func tendencias_conElModo_titulaGastoPor_ySinElSigueEntradasYSalidas() throws {
        let code = try Self.code("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(code.contains(
            "Text(sessionState.isExpensesOnlyMode ? L10n.AsistenteCuenta.SoloGastos.gastoPor(cashFlowGrouping) : L10n.UXL11D.inAndOut)"
        ), "El encabezado de Tendencias no sigue al modo.")
    }

    @Test func laBarra_seEscalaConElModo_enLosDosTamanios() throws {
        let code = try Self.code("Yala/App/Views/Panel/CashFlowWidget.swift")
        let escala = "let maxVal = CashFlowBarScale.maximum( income: summary.totalIncome, expense: summary.totalExpense, isExpensesOnlyMode: isExpensesOnlyMode )"
        #expect(code.components(separatedBy: escala).count - 1 == 2,
                "Las dos filas de barras (pequeña y mediana) tienen que escalar con `CashFlowBarScale`.")
        #expect(!code.contains("let maxVal = max(summary.totalIncome, summary.totalExpense)"),
                "Queda una escala contra los ingresos ocultos.")
    }

    @Test func elFormulario_ocultaLosSaldosConElModo() throws {
        let code = try Self.code("Yala/App/Views/Accounts/AccountFormView.swift")
        #expect(code.contains("viewModel.hidesBalances = sessionState.isExpensesOnlyMode"),
                "El formulario no le pasa el modo al ViewModel.")
        #expect(code.contains("if viewModel.hidesBalances { if viewModel.balanceArea == .spentToDate { spentToDateSection } } else { balanceFields }"),
                "El formulario no elige entre «Gastado hasta hoy» y los saldos de siempre.")
        #expect(code.contains("NewTransactionView(prefillAccountID: accountID, draft: draft) .newRecordSheetIdentity()"),
                "«Agregar un gasto que faltó» no abre Nuevo registro con la cuenta puesta y lo escrito fuera de la hoja.")
        #expect(code.contains("content.sheet(isPresented: $isPresented, onDismiss: { draft.discard() onDismissed() })"),
                "El borrador del gasto que faltó no se descarta al cerrar la hoja.")
    }

    @Test func elAsistente_leeElModoAlAbrirse() throws {
        let code = try Self.code("Yala/App/Views/Accounts/AsistenteCuenta/NuevaCuentaHoja.swift")
        #expect(code.contains("estado.soloGastos = sessionState.isExpensesOnlyMode"),
                "«Nueva cuenta» no le pasa el modo al asistente.")
    }

    // MARK: - Ayudas

    /// El código del fichero sin comentarios y con los espacios colapsados: una expresión partida en varias líneas casa
    /// igual, y documentarla no la cuenta (`testing.md`, source-scan).
    private static func code(_ path: String, file: StaticString = #filePath) throws -> String {
        let repoRoot = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let text = try String(contentsOf: repoRoot.appending(path: path), encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            return trimmed.hasPrefix("//") ? "" : trimmed
        }
        return lines.filter { !$0.isEmpty }.joined(separator: " ")
    }
}
