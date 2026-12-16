//
//  LoteL27iPadTests.swift
//  YalaTests
//
//  Lote L27 · iPad: la lógica de las hojas que agranda la ventana, el vacío del detalle con la lista encima y la marca
//  de lo abierto, y el cableado que las lleva a cada pantalla (source-scan).
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import Yala

@Suite("Lote L27 · selección de una hoja que agranda la ventana")
struct LoteL27SheetSelectionTests {
    @Test("La ventana deja solo .large: la selección .medium pasa a .large")
    func mediumBecomesLargeWhenOnlyLargeIsOffered() {
        #expect(YalaSheetDetentSelection.reconciled(current: .medium, offered: [.large]) == .large)
    }

    @Test("Con .medium aún ofrecido, no se toca lo que eligió la persona")
    func keepsAChoiceThatIsStillOffered() {
        #expect(YalaSheetDetentSelection.reconciled(current: .medium, offered: [.medium, .large]) == nil)
        #expect(YalaSheetDetentSelection.reconciled(current: .large, offered: [.medium, .large]) == nil)
        #expect(YalaSheetDetentSelection.reconciled(current: .large, offered: [.large]) == nil)
    }

    @Test("La cadena entera: con ventana ancha la selección acaba en uno de los ofrecidos")
    func wideWindowChain() {
        let offered = DS.Adaptive.sheetDetents([.medium, .large], usesLargeSheets: true)
        let reconciled = YalaSheetDetentSelection.reconciled(current: .medium, offered: offered)
        #expect(reconciled == .large)
        // En compacta (iPhone) no cambia nada.
        let compact = DS.Adaptive.sheetDetents([.medium, .large], usesLargeSheets: false)
        #expect(YalaSheetDetentSelection.reconciled(current: .medium, offered: compact) == nil)
    }
}

@Suite("Lote L27 · lo que la lista tapa del detalle vacío")
struct LoteL27EmptyDetailInsetTests {
    @Test("Lista flotando encima (el detalle mide el split entero): tapa su ancho")
    func overlayCoversTheListWidth() {
        let covered = ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 657, detailWidth: 657, listWidth: 400, listIsShown: true)
        #expect(covered == 400)
    }

    @Test("Lado a lado (el detalle mide el split menos la lista): nada, el sistema ya le da su área segura")
    func sideBySideCoversNothing() {
        let covered = ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 1032, detailWidth: 632, listWidth: 400, listIsShown: true)
        #expect(covered == 0)
    }

    @Test("Con la lista retirada, o sin medir, nada")
    func hiddenOrUnmeasuredCoversNothing() {
        #expect(ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 657, detailWidth: 657, listWidth: 400, listIsShown: false) == 0)
        #expect(ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 657, detailWidth: 657, listWidth: 0, listIsShown: true) == 0)
        #expect(ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 0, detailWidth: 0, listWidth: 400, listIsShown: true) == 0)
    }

    @Test("Nunca más que el propio detalle")
    func neverMoreThanTheDetail() {
        let covered = ListDetailEmptyInsetLogic.coveredLeadingWidth(
            splitWidth: 300, detailWidth: 300, listWidth: 400, listIsShown: true)
        #expect(covered == 300)
    }
}

@MainActor
@Suite("Lote L27 · lo abierto en el detalle")
struct LoteL27ShownDetailTests {
    @Test("Abrir lo anuncia; cerrarlo lo retira")
    func showThenHide() {
        let state = ListDetailSplitState()
        state.showDetail(id: AnyHashable("a"))
        #expect(state.shownDetailID == AnyHashable("a"))
        state.hideDetail(id: AnyHashable("a"))
        #expect(state.shownDetailID == nil)
    }

    @Test("Al cambiar de A a B, la desaparición tardía de A no borra B")
    func lateDisappearOfThePreviousKeepsTheNewOne() {
        let state = ListDetailSplitState()
        state.showDetail(id: AnyHashable("a"))
        state.showDetail(id: AnyHashable("b"))
        state.hideDetail(id: AnyHashable("a"))
        #expect(state.shownDetailID == AnyHashable("b"))
    }

    @Test("Sin id (los detalles que no marcan fila) no cambia nada")
    func withoutIdNothingChanges() {
        let state = ListDetailSplitState()
        state.showDetail(id: AnyHashable("a"))
        state.showDetail(id: nil)
        state.hideDetail(id: nil)
        #expect(state.shownDetailID == AnyHashable("a"))
    }

    @Test("Fuera de una ventana ancha la lista no marca nada")
    func compactDoesNotMark() {
        #expect(ListDetailSplitState().marksOpenRow == false)
    }
}

@Suite("Lote L27 · cableado (source-scan)")
struct LoteL27WiringTests {
    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// Las diez hojas del ticket que quedaban a media altura en una ventana ancha.
    private static let migratedSheets = [
        "Yala/App/Views/Panel/PanelSectionPreferencesSheet.swift",
        "Yala/App/Views/Panel/PanelSectionsConfigView.swift",
        "Yala/App/Views/Panel/Sheets/FinancialScoreDetailSheet.swift",
        "Yala/App/Views/Panel/Sheets/FXPnLDetailSheet.swift",
        "Yala/App/Views/Panel/Sheets/BalanceLiveAnchorEducationSheet.swift",
        "Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift",
        "Yala/App/Views/Groups/BridgeActivationSheet.swift",
        "Yala/App/Views/Groups/BridgeDeactivationSheet.swift",
    ]

    @Test("Las hojas del ticket deciden su tamaño por la ventana, no con detents crudos")
    func sheetsUseTheSharedModifier() throws {
        for path in Self.migratedSheets {
            let src = try Self.source(path)
            #expect(!src.contains(".presentationDetents("), "\(path) sigue con .presentationDetents a secas.")
            #expect(src.contains(".yalaSheetDetents("), "\(path) no pasa por .yalaSheetDetents.")
        }
    }

    @Test("La hoja de un widget fuera del Panel pinta plano cuando la ventana la agranda")
    func widgetInfoBackgroundFollowsTheWindow() throws {
        let src = try Self.source("Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift")
        #expect(src.contains(".yalaScreenBackground(isInPanel ? .subtle : .partialSheet)"))
    }

    @Test("El modificador compartido reconcilia la selección con lo que ofrece la ventana")
    func sharedModifierReconcilesTheSelection() throws {
        let src = try Self.source("Yala/App/Theme/ViewModifiers.swift")
        #expect(src.contains(".onChange(of: usesLargeSheets, initial: true) { _, _ in reconcile(selection, with: resolved) }"))
    }

    @Test("El vacío del detalle se aparta de lo que tapa la lista")
    func emptyDetailUsesTheCoveredWidth() throws {
        let src = try Self.source("Yala/App/Views/Shared/ListDetailSplit.swift")
        #expect(src.contains(".safeAreaPadding(.leading, split?.coveredLeadingWidth ?? 0)"))
    }

    @Test("Registros y Presupuestos anuncian lo abierto con la identidad que marca su fila")
    func openRowIsMarkedInRecordsAndBudgets() throws {
        let standalone = try Self.source("Yala/App/Views/Records/RecordsStandaloneView.swift")
        #expect(standalone.contains(".announcesShownInDetailColumn(id: record.persistentModelID)"))
        let row = try Self.source("Yala/App/Views/Records/Components/RecordRowView.swift")
        #expect(row.contains(".marksOpenInDetailColumn(id: record.persistentModelID, cornerRadius: DS.Radius.card)"))

        let budgets = try Self.source("Yala/App/Views/Planning/BudgetsListView.swift")
        #expect(budgets.components(separatedBy: ".announcesShownInDetailColumn(id: navID.id)").count - 1 == 2,
                "Las dos entradas al detalle de un presupuesto (fila y alerta) anuncian su id.")
        let budgetRow = try Self.source("Yala/App/Views/Planning/BudgetRowView.swift")
        #expect(budgetRow.contains(
            ".marksOpenInDetailColumn(id: summary.budget.persistentModelID, cornerRadius: DS.Radius.md)"))
    }

    @Test("Buscar pone sus resultados a ancho legible, con el scroll a todo lo ancho")
    func searchUsesTheReadableColumn() throws {
        let src = try Self.source("Yala/App/Views/Search/GlobalSearchView.swift")
        #expect(src.contains(".readableColumn()"))
    }
}
