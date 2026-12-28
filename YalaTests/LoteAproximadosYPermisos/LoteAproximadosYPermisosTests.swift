//
//  LoteAproximadosYPermisosTests.swift
//  YalaTests
//
//  YAL-787: el «≈» por tasa aproximada en Pagos planificados y en la tarjeta de Tendencias del Panel, y «Permisos de
//  Yala» cuando iOS no enseña las notificaciones.
//

import Foundation
import SwiftData
import Testing
import UserNotifications

@testable import Yala

private func codigo(_ ruta: String) throws -> String {
    let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
}

// MARK: - 1 · Pagos planificados

@MainActor
@Suite("Lote aproximados · Pagos planificados", .serialized)
struct PagosConTasaAproximadaTests {

    private typealias L = ScheduledPaymentCalendarLogic
    private let session = SessionState()

    private static func item(_ monto: Double, _ divisa: String, pagado: Bool = false, vencido: Bool = false) -> L.MonthItem {
        L.MonthItem(amount: monto, currencyCode: divisa, isIncome: false, isActive: true, isPaid: pagado,
                    isSkipped: false, isOverdue: vencido)
    }

    /// Yenes, con tasa aproximada; dólares, con la del día.
    private static func convertir(_ monto: Double, _ divisa: String) -> (value: Double, isApproximate: Bool) {
        switch divisa {
        case "JPY": (monto * 0.025, true)
        case "USD": (monto * 4, false)
        default: (monto, false)
        }
    }

    @Test("Cada total lleva «≈» si lo aproximado pesa en él, y con tasas exactas ninguno")
    func porTotal() {
        let totales = L.ratedMonthTotals(
            [Self.item(4_000, "JPY"), Self.item(100, "PEN", vencido: true), Self.item(1_000, "PEN", pagado: true)],
            convert: Self.convertir)
        #expect(totales.toPay.total == 100 && totales.toPay.isApproximate)
        #expect(!totales.overdue.isApproximate && !totales.paid.isApproximate)
        #expect((totales.toPay + totales.overdue).isApproximate)

        let exactos = L.ratedMonthTotals([Self.item(100, "USD"), Self.item(100, "PEN")], convert: Self.convertir)
        #expect(exactos.toPay.total == 500 && !exactos.toPay.isApproximate)
    }

    // Mutante: marcar con cualquier importe aproximado, o deducir el total de las marcas de sus partes.
    @Test("El umbral es el de la app: 40 aproximados sobre 1,040 no marcan el total, y sí la parte")
    func umbral() {
        let totales = L.ratedMonthTotals(
            [Self.item(1_600, "JPY"), Self.item(1_000, "PEN", pagado: true)], convert: Self.convertir)
        #expect(totales.toPay.total == 40 && totales.toPay.isApproximate)
        #expect(!(totales.paid + totales.toPay).isApproximate)
    }

    @Test("Los importes no cambian al medir la tasa")
    func mismosImportes() {
        let items = [Self.item(4_000, "JPY"), Self.item(30, "USD", vencido: true), Self.item(12.5, "PEN", pagado: true)]
        let medidos = L.ratedMonthTotals(items, convert: Self.convertir)
        #expect(L.monthTotals(items) { Self.convertir($0, $1).value }
            == L.MonthTotals(paid: medidos.paid.total, toPay: medidos.toPay.total, overdue: medidos.overdue.total))
    }

    /// El almacén de prueba no tiene tasas: todo lo que no sea la moneda principal sale de la tabla fija.
    private func pago(_ divisa: String, _ monto: Double, en context: ModelContext) {
        context.insert(ScheduledPayment(name: "PRUEBA \(divisa)", amount: monto, currencyCode: divisa, isRecurring: false,
                                        nextDueDate: .now))
    }

    private func tarjeta(_ pagos: [(String, Double)]) async throws -> PanelScheduledPaymentsData {
        let context = try makeTestContext()
        for (divisa, monto) in pagos { pago(divisa, monto, en: context) }
        try context.save()
        session.selectedPeriod = .thisMonth
        let viewModel = PanelViewModel()
        viewModel.isApplicationInForeground = { true }
        viewModel.setContext(context, defaultCurrencyCode: "PEN", sessionState: session)
        let antes = viewModel.debugCalculationRuns
        viewModel.loadData()
        viewModel.exchangeRatesDidUpdate()
        for _ in 0..<150 where viewModel.debugCalculationRuns == antes || viewModel.scheduledPaymentsWidget.activeCount == 0 {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(viewModel.scheduledPaymentsWidget.activeCount == pagos.count, "El Panel no calculó la tarjeta de pagos.")
        return viewModel.scheduledPaymentsWidget
    }

    @Test("La tarjeta pequeña del Panel: «≈» con una tasa aproximada que pesa, y no sin ella")
    func tarjetaDelPanel() async throws {
        let flag = SessionState.shared.needsExchangeRateWidgetRefresh
        defer { SessionState.shared.needsExchangeRateWidgetRefresh = flag }
        let enYenes = try await tarjeta([("JPY", 9_000)])
        #expect(enYenes.pendingIsEstimate)
        #expect(enYenes.totalIsEstimate, "la ayuda del widget dice el total del mes")
        #expect(try await !tarjeta([("PEN", 90)]).totalIsEstimate)
        #expect(try codigo("Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift")
            .contains("money(data.monthlyTotal, isEstimate: data.totalIsEstimate)"))
        #expect(try await !tarjeta([("PEN", 90)]).pendingIsEstimate)
        #expect(try await !tarjeta([("PEN", 100_000), ("JPY", 100)]).pendingIsEstimate, "por debajo del 5 %")
    }

    @Test("«Te falta pagar» y las cápsulas reciben la marca de la tasa")
    func cableado() throws {
        let lista = try codigo("Yala/App/Views/Planning/ScheduledPaymentsListView.swift")
        for marca in ["estimates.pending || byRate.pending", "estimates.paid || byRate.paid", "estimates.total || byRate.total",
                      "estimates.paid || totals.paid.isApproximate", "estimates.toPay || totals.toPay.isApproximate",
                      "estimates.overdue || totals.overdue.isApproximate"] {
            #expect(lista.contains("isEstimate: \(marca)"), "\(marca)")
        }
    }
}

// MARK: - 2 y 3 · Tendencias del Panel

@MainActor
@Suite("Lote aproximados · Tendencias del Panel")
struct TendenciasDelPanelAproximadasTests {

    private let calendar = Calendar.current
    private static let vieja = RateQuality.carriedForward(fromDateKey: "2026-03-01")

    private func dia(_ mes: Int, _ dia: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: 12)) ?? .distantPast
    }

    private var abril: DateInterval {
        let inicio = calendar.date(from: DateComponents(year: 2026, month: 4, day: 1)) ?? .distantPast
        return DateInterval(start: inicio, end: calendar.date(byAdding: DateComponents(month: 1, second: -1), to: inicio) ?? inicio)
    }

    private let cuenta = Account(name: "PRUEBA", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard", type: "bank")

    private func movimiento(_ fecha: Date, _ monto: Double, _ divisa: String) -> TransactionItem {
        let ingreso = monto > 0
        return TransactionItem(
            date: fecha, amount: monto, currencyCode: divisa, note: "",
            category: YalaCategory(name: ingreso ? "Sueldo" : "Comida", colorHex: "#00FF00", isIncome: ingreso),
            account: cuenta, tags: [], amountInPreferredCurrency: monto)
    }

    /// Mil soles de antes y, el 10 de abril, mil dólares: los días previos son exactos.
    private var libro: [TransactionItem] {
        [movimiento(dia(3, 20), 1_000, "PEN"), movimiento(dia(4, 2), 50, "PEN"), movimiento(dia(4, 10), 1_000, "USD"),
         movimiento(dia(4, 20), -20, "PEN")]
    }

    private func curva(_ calidad: RateQuality) -> TrendDataProcessor.TrendProcessingResult {
        TrendDataProcessor.processTrendData(
            transactions: libro, accounts: [cuenta], metric: .balance, period: .lastMonth, grouping: .day,
            interval: abril, currencyCode: "PEN", converter: MockCurrencyConverter(fixedRate: 4, quality: calidad))
    }

    private func marcado(_ r: TrendDataProcessor.TrendProcessingResult, _ fecha: Date) throws -> Bool {
        let punto = try #require(r.rawPoints.first { calendar.isDate($0.date, inSameDayAs: fecha) })
        return ApproximateMarkThreshold.marks(
            approximate: r.balanceApproximateMagnitudes[punto.date] ?? 0, total: punto.value)
    }

    @Test("Cada día de la curva de saldo lleva su propia marca")
    func porPunto() throws {
        let dudosa = curva(Self.vieja)
        #expect(try !marcado(dudosa, dia(4, 5)), "antes de los dólares, el saldo es exacto")
        #expect(try marcado(dudosa, dia(4, 10)))
        #expect(dudosa.finalBalanceIsApproximate)
        let exacta = curva(.exact)
        #expect(exacta.balanceApproximateMagnitudes.isEmpty && !exacta.finalBalanceIsApproximate)
        #expect(exacta.rawPoints == dudosa.rawPoints, "medir la duda no cambia ningún importe")
    }

    @Test("El lado de inicio: marcado si lo que había antes salió de una tasa aproximada")
    func inicio() throws {
        let previos = [movimiento(dia(3, 20), 1_000, "USD"), movimiento(dia(4, 10), 5_000, "PEN")]
        func inicio(_ transacciones: [TransactionItem], _ calidad: RateQuality) throws -> (value: Double, isApproximate: Bool) {
            try #require(PanelTrendSummaryLogic.periodStart(
                accounts: [cuenta], transactions: transacciones, currencyCode: "PEN",
                converter: MockCurrencyConverter(fixedRate: 4, quality: calidad),
                periodStart: abril.start, now: dia(4, 30), calendar: calendar))
        }
        let dudoso = try inicio(previos, Self.vieja)
        #expect(dudoso.value == 4_000 && dudoso.isApproximate)
        #expect(try !inicio(previos, .exact).isApproximate)
        #expect(try !inicio(libro, Self.vieja).isApproximate, "los dólares llegaron después de empezar el mes")
    }

    @Test("Fila de inicio y fin, globo, promedio y cifra al recorrer reciben la marca")
    func cableadoDelSaldo() throws {
        let carrusel = try codigo("Yala/App/Views/Panel/TrendsCarouselWidget.swift")
        #expect(carrusel.components(separatedBy: "value: summary.startValue, isEstimate: startIsApproximate(summary)").count == 4)
        #expect(carrusel.contains("amount(summary.startValue, startIsApproximate(summary))"), "VoiceOver")
        #expect(carrusel.components(separatedBy: "approximateMagnitudes: viewModel.trendBalanceApproximateMagnitudes").count == 3,
                "la tarjeta grande y la pequeña")
        #expect(carrusel.contains("return balancePointIsApproximate(date: focusedPoint.date, value: focusedPoint.value)"))
        let grafica = try codigo("Yala/App/Views/Panel/TrendChartView.swift")
        #expect(grafica.contains("tooltipAmount(rawPoint.value, isEstimate: isApproximate(rawPoint))"))
        #expect(grafica.contains("tooltipAmount(avg, isEstimate: averageIsApproximate)"))
        let panel = try codigo("Yala/App/ViewModels/PanelViewModel.swift")
        #expect(panel.contains("newTrendPeriodStartIsApproximate = inicio?.isApproximate ?? false"))
        #expect(panel.contains("newTrendBalanceApproximateMagnitudes = result.balanceApproximateMagnitudes"))
    }

    // Mutante: VoiceOver vuelve a decir la gráfica sin mirar qué puntos son aproximados.
    @Test("VoiceOver dice «≈» solo en los puntos aproximados")
    func resumenHablado() {
        let puntos = [PanelViewModel.BarPoint(date: dia(4, 1), value: 100), .init(date: dia(4, 2), value: 200)]
        func resumen(_ dudosos: Set<Date>) -> String {
            SpokenTrend.make(.init(
                trendPoints: puntos, rawPoints: puntos, liveAnchor: nil, grouping: .day,
                format: ChartAmountFormat(decimals: 2, identifier: "PEN", hidden: false), approximateDates: dudosos)).summary
        }
        #expect(!resumen([]).contains("≈"))
        #expect(resumen([dia(4, 1)]).components(separatedBy: "≈").count == 2, "solo el inicio")
        #expect(resumen([dia(4, 2)]).components(separatedBy: "≈").count == 3, "el final, que además es el más alto")
    }

    // Mutante: el Panel vuelve a tirar las dos marcas del procesador, o las cruza de lado.
    @Test("Ingresos y Gastos: el Panel publica la marca de cada lado y la tarjeta la pinta")
    func ingresosYGastos() throws {
        let gasto = movimiento(dia(4, 4), -400, "USD")
        gasto.preferredCurrencyCode = "PEN"
        gasto.isExchangeRateProvisional = true
        let ingreso = movimiento(dia(4, 3), 5_000, "PEN")
        ingreso.preferredCurrencyCode = "PEN"
        func totales(_ calidad: RateQuality) -> TrendDataProcessor.TrendProcessingResult {
            TrendDataProcessor.processTrendData(
                transactions: [ingreso, gasto], accounts: [cuenta], metric: .expense, period: .lastMonth, grouping: .day,
                interval: abril, currencyCode: "PEN", converter: MockCurrencyConverter(fixedRate: 4, quality: calidad))
        }
        let dudoso = totales(Self.vieja)
        #expect(dudoso.totalExpenseIsApproximate && !dudoso.totalIncomeIsApproximate)
        gasto.isExchangeRateProvisional = false
        #expect(!totales(.exact).totalExpenseIsApproximate)

        let panel = try codigo("Yala/App/ViewModels/PanelViewModel.swift")
        #expect(panel.contains("newTrendTotalIncomeIsApproximate = result.totalIncomeIsApproximate"))
        #expect(panel.contains("newTrendTotalExpenseIsApproximate = result.totalExpenseIsApproximate"))
        #expect(panel.contains("trendTotalIncomeIsApproximate: newTrendTotalIncomeIsApproximate"))
        #expect(panel.contains("trendTotalExpenseIsApproximate: newTrendTotalExpenseIsApproximate"))
        let carrusel = try codigo("Yala/App/Views/Panel/TrendsCarouselWidget.swift")
        #expect(carrusel.contains("case .income:  return viewModel.trendTotalIncomeIsApproximate"))
        #expect(carrusel.contains("case .expense: return viewModel.trendTotalExpenseIsApproximate"))
    }
}

// MARK: - 4 · Permisos de Yala

@Suite("Lote aproximados · Notificaciones que iOS no enseña")
struct NotificacionesEnSilencioTests {

    private func enSilencio(
        _ permiso: UNAuthorizationStatus = .authorized, bloqueada: UNNotificationSetting, tiras: UNNotificationSetting,
        estilo: UNAlertStyle
    ) -> Bool {
        NotificationQuietDelivery.isQuiet(authorization: permiso, lockScreen: bloqueada, banners: tiras, bannerStyle: estilo)
    }

    @Test("Permitidas, sin pantalla bloqueada ni tiras: en silencio")
    func lasDosApagadas() {
        #expect(enSilencio(bloqueada: .disabled, tiras: .disabled, estilo: .none))
        #expect(enSilencio(bloqueada: .disabled, tiras: .enabled, estilo: .none))
        #expect(enSilencio(.provisional, bloqueada: .disabled, tiras: .disabled, estilo: .none))
    }

    @Test("Con una de las dos encendida se ven: «Permitido»")
    func unaEncendida() {
        #expect(!enSilencio(bloqueada: .enabled, tiras: .disabled, estilo: .none))
        #expect(!enSilencio(bloqueada: .disabled, tiras: .enabled, estilo: .banner))
        #expect(!enSilencio(bloqueada: .enabled, tiras: .enabled, estilo: .banner))
    }

    @Test("Sin permiso, o en un aparato sin pantalla bloqueada, no dice «En silencio»", arguments: [
        UNAuthorizationStatus.denied, .notDetermined,
    ])
    func sinPermiso(_ permiso: UNAuthorizationStatus) {
        #expect(!enSilencio(permiso, bloqueada: .disabled, tiras: .disabled, estilo: .none))
        #expect(!enSilencio(bloqueada: .notSupported, tiras: .disabled, estilo: .none))
    }

    @MainActor
    @Test("La fila pinta el estado y el motivo, y su botón sigue abriendo los ajustes de notificaciones")
    func fila() throws {
        let vista = try codigo("Yala/App/Views/Settings/PermissionsSettingsView.swift")
        #expect(vista.contains("kind == .notifications && notificationsAreQuiet ? L10n.UXL15.permissionQuiet"))
        #expect(vista.contains("notificationsAreQuiet ? L10n.UXL15.permissionNotificationsQuietDetail"))
        #expect(vista.contains("UIApplication.openNotificationSettingsURLString"))
        #expect(PermissionState.allowed.offersSettingsButton)
        #expect(L10n.UXL15.permissionQuiet != "l15.permissions.status.quiet")
    }
}
