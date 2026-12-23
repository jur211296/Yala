//
//  WidgetsPequenosTests.swift
//  YalaTests
//
//  Presupuestos y Pagos planificados en pequeño (card YAL-693): uno solo, el elegido o el que toca, y las cifras por las
//  piezas que obedecen al ojo de «Ocultar montos».
//

import Foundation
import Testing
@testable import Yala

struct WidgetsPequenosTests {

    private static let budgets = "YalaWidgets/Widgets/BudgetsWidget.swift"
    private static let payments = "YalaWidgets/Widgets/ScheduledPaymentsWidget.swift"

    // MARK: - Cuál enseña

    @Test(arguments: [(budgets, "budgetLimit"), (payments, "paymentLimit")])
    func elPequenoEnsenaUno(path: String, function: String) throws {
        let body = try FuentesDeWidgets.body(
            of: "static func \(function)(for family: WidgetFamily) -> Int {", in: FuentesDeWidgets.code(path))
        #expect(body.contains("case .systemSmall: return 1"))
    }

    /// Lo elegido manda; sin elegir, o si lo elegido ya no existe, el primero de lo automático.
    @Test(arguments: [("b", "b"), ("", "a"), ("borrado", "a")])
    func elElegidoManda_ySinElegirElPrimero(selected: String, expected: String) {
        let byUse = ["a", "b", "c"]
        #expect(WidgetSelectionFallback.resolve(
            selectedIDs: selected.isEmpty ? [] : [selected], available: byUse, automatic: byUse,
            id: { $0 }, limit: 1) == [expected])
    }

    @Test(arguments: [(budgets, "smallBudget", "selectedBudgets"), (payments, "smallPayment", "selectedPayments")])
    func elPequenoEligeUno_yLosDemasLaLista(path: String, one: String, many: String) throws {
        let source = try FuentesDeWidgets.code(path)
        let summary = try FuentesDeWidgets.body(of: "static var parameterSummary: some ParameterSummary {", in: source)
        let small = try FuentesDeWidgets.body(of: "When(widgetFamily: .equalTo, .systemSmall) {", in: summary)
        #expect(small.contains("$\(one)") && !small.contains("$\(many)"))
        let ids = try FuentesDeWidgets.body(of: "func selectedIDs(for family: WidgetFamily) -> [String] {", in: source)
        #expect(ids.contains("guard selectionMode == .custom else { return [] }"))
        #expect(ids.contains("if family == .systemSmall, let \(one) { return [\(one).id] }"))
        #expect(source.contains("selectedIDs: configuration.selectedIDs(for: family)"))
    }

    /// El que va más justo es el primero por porcentaje usado.
    @Test func sinElegir_presupuestosVaPorElMasUsado() throws {
        #expect(try FuentesDeWidgets.code(Self.budgets).contains("WidgetDataService.getBudgets(sortByCritical: true)"))
        #expect(try FuentesDeWidgets.code("YalaWidgets/Services/WidgetDataService.swift")
            .contains("snapshot.budgets.sorted { $0.percentUsed > $1.percentUsed }"))
    }

    /// Un pago ya marcado como pagado no ocupa el único sitio del pequeño.
    @Test func elPagoYaMarcadoDejaSuSitioAlSiguiente() throws {
        let source = try FuentesDeWidgets.code(Self.payments)
        #expect(source.contains("family == .systemSmall ? Self.nextFirst(allPayments, paidRequests: paidRequests) : allPayments"))
        let next = try FuentesDeWidgets.body(of: "private static func nextFirst(", in: source)
        #expect(next.contains("!ScheduledPaymentWidgetPayLogic.isRequested("))
        #expect(next.contains("pending.isEmpty ? payments : pending"))
    }

    // MARK: - Lo que pinta

    @Test(arguments: [(budgets, "SmallBudgetView"), (payments, "SmallScheduledPaymentView")])
    func lasCifrasObedecenAlOjo(path: String, view: String) throws {
        let body = try FuentesDeWidgets.body(of: "struct \(view): View {", in: FuentesDeWidgets.code(path))
        #expect(body.contains("WidgetAmountText("))
        #expect(!body.contains("WidgetAmountSplitter") && !body.contains(".formatted("))
    }

    /// Mediano y grande siguen con su lista y con «Ya lo pagué».
    @Test func losTamanosConListaConservanYaLoPague() throws {
        let row = try FuentesDeWidgets.body(of: "struct PaymentRowView: View {", in: FuentesDeWidgets.code(Self.payments))
        #expect(row.contains("MarkScheduledPaymentPaidIntent("))
        #expect(row.contains("widget.payments.markPaid"))
    }

    @Test func elRotuloDelProximoPagoEstaEnLos16Idiomas() throws {
        for language in try FuentesDeWidgets.languages() {
            let text = try #require(FuentesDeWidgets.texts(language)["widget.payments.next"], "\(language)")
            #expect(!text.isEmpty)
        }
        #expect(try FuentesDeWidgets.texts("es-419.lproj")["widget.payments.next"] == "Próximo")
    }
}
