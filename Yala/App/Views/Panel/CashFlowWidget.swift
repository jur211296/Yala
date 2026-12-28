//
//  CashFlowWidget.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import Charts
import SwiftUI

struct CashFlowWidget: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`): etiquetas, ejes y resumen de VoiceOver sin cifras.
    @Environment(\.amountsHidden) private var amountsHidden
    let summary: CashFlowSummary
    let size: WidgetSize
    let period: String
    let grouping: TrendGrouping
    let interval: DateInterval
    let onShowDetail: (() -> Void)?
    let customTitle: String?
    let displayMode: TrendType?

    // Period Comparison (optional)
    let previousAmount: Double?
    /// «≈» del importe anterior, medido con SU período (lote L19, YAL-71): lo trae quien calcula `previousAmount`.
    let previousAmountIsApproximate: Bool
    let comparisonPeriodText: String?
    let variationDisplay: VariationDisplayConfig

    // Filter state for dimming non-selected bars
    let selectedTransactionNatures: Set<TransactionNature>

    /// Ancho medido de las barras income/expense — reemplaza containerRelativeFrame que causaba
    /// ciclo de medición con contentMargins del ScrollView padre, bloqueando el main thread.
    @State private var incomeBarWidth: CGFloat = 0
    @State private var expenseBarWidth: CGFloat = 0

    // Control whether to show InfoHintButton (false when shown in parent header)
    let showInfoHint: Bool

    // When true, hides income bars and KPIs in compact layout
    let isExpensesOnlyMode: Bool

    /// Optional override del botón info en el header. Cuando se pasa, sustituye
    /// al `InfoHintButton` legacy (popover compacto) por el `WidgetInfoButton`
    /// pedagógico del Panel. El callsite no-Panel lo deja nil → conserva
    /// el comportamiento legacy.
    let headerInfoButton: AnyView?

    /// Max data points before hiding bar labels to avoid overlap
    private static let maxBarsForLabels = 10

    init(
        summary: CashFlowSummary,
        size: WidgetSize,
        period: String,
        grouping: TrendGrouping,
        interval: DateInterval,
        onShowDetail: (() -> Void)? = nil,
        customTitle: String? = nil,
        displayMode: TrendType? = nil,
        previousAmount: Double? = nil,
        previousAmountIsApproximate: Bool = false,
        comparisonPeriodText: String? = nil,
        variationDisplay: VariationDisplayConfig = .full,
        selectedTransactionNatures: Set<TransactionNature> = [],
        showInfoHint: Bool = true,
        isExpensesOnlyMode: Bool = false,
        headerInfoButton: AnyView? = nil
    ) {
        self.summary = summary
        self.size = size
        self.period = period
        self.grouping = grouping
        self.interval = interval
        self.onShowDetail = onShowDetail
        self.customTitle = customTitle
        self.displayMode = displayMode
        self.previousAmount = previousAmount
        self.previousAmountIsApproximate = previousAmountIsApproximate
        self.comparisonPeriodText = comparisonPeriodText
        self.variationDisplay = variationDisplay
        self.selectedTransactionNatures = selectedTransactionNatures
        self.showInfoHint = showInfoHint
        self.isExpensesOnlyMode = isExpensesOnlyMode
        self.headerInfoButton = headerInfoButton
    }

    /// Check if we have no data to display
    private var hasNoData: Bool {
        summary.totalIncome == 0 && summary.totalExpense == 0
    }

    // MARK: - KPI Value Logic

    /// KPI value based on display mode
    private var kpiValue: Double {
        switch displayMode {
        case .balance:
            return summary.netFlow
        case .income:
            return summary.totalIncome
        case .expense:
            return summary.totalExpense
        case .none:
            return summary.netFlow
        }
    }

    /// La marca «≈» del KPI del header, que sigue a `kpiValue`.
    ///
    /// No puede ser una señal única del período por la misma razón que en el hero de Tendencias:
    /// `kpiValue` devuelve uno de tres números según `displayMode`, y con
    /// `summary.amountsAreApproximate` a secas un gasto mal convertido le pondría «≈» al total de
    /// INGRESOS, donde no hubo esa conversión.
    private var kpiValueIsApproximate: Bool {
        summary.isApproximate(showing: displayMode)
    }

    /// Header label. `customTitle` preserves call sites that need account/
    /// currency-specific labels (e.g. Statistics CashFlow). In the Panel the
    /// title is always "Flujo de efectivo" regardless of `displayMode`.
    private var kpiLabel: String {
        customTitle ?? L10n.CashFlow.title
    }

    // MARK: - Smart Axis Logic

    /// Filter chart data to only include points with actual data (non-zero income or expense)
    private var nonEmptyChartData: [CashFlowData] {
        summary.chartData.filter { $0.income > 0 || $0.expense > 0 }
    }

    /// Detect if chart only has expenses (no income at all)
    /// Also returns true if displayMode is explicitly set to expense
    private var hasOnlyExpenses: Bool {
        // If displayMode is explicitly set to expense, show only expenses
        if displayMode == .expense {
            return true
        }

        let totalIncome = nonEmptyChartData.reduce(0) { $0 + $1.income }
        let totalExpense = nonEmptyChartData.reduce(0) { $0 + $1.expense }
        return totalIncome == 0 && totalExpense > 0
    }

    /// Detect if chart only has income (no expenses at all)
    /// Also returns true if displayMode is explicitly set to income
    private var hasOnlyIncome: Bool {
        // If displayMode is explicitly set to income, show only income
        if displayMode == .income {
            return true
        }

        let totalIncome = nonEmptyChartData.reduce(0) { $0 + $1.income }
        let totalExpense = nonEmptyChartData.reduce(0) { $0 + $1.expense }
        return totalExpense == 0 && totalIncome > 0
    }

    // MARK: - VoiceOver (decisión 26 de la revisión 2.3)

    private var cashFlowAmountFormat: ChartAmountFormat {
        appPreferences.chartAmountFormat(currencyCode: summary.currencyCode, hidden: amountsHidden)
    }

    /// V1: lo que entró, lo que salió y lo que queda (o quedó, si el período ya cerró). Con un solo lado a la vista no
    /// se resta: sería el mismo número con otro nombre.
    private var cashFlowSpokenSummary: String {
        guard !activeChartData.isEmpty else { return L10n.Accessibility.noData }
        // El `isEstimate` va también aquí: son los mismos dos totales que las barras pintan con «≈», y dejar la marca
        // solo en el glifo la esconde de quien no puede verlo.
        let income = AmountPrivacy.spoken(appPreferences.currency(
            summary.totalIncome, currencyCode: summary.currencyCode, isEstimate: summary.incomeAmountsAreApproximate
        ), hidden: amountsHidden)
        let expense = AmountPrivacy.spoken(appPreferences.currency(
            summary.totalExpense, currencyCode: summary.currencyCode, isEstimate: summary.expenseAmountsAreApproximate
        ), hidden: amountsHidden)
        let showsBothSides = !hasOnlyExpenses && !hasOnlyIncome && !isExpensesOnlyMode
        return ChartSpokenSummary.cashFlow(
            income: income, expense: expense,
            net: showsBothSides ? summary.totalIncome - summary.totalExpense : nil,
            isClosed: interval.end < Calendar.current.startOfDay(for: .now),
            format: cashFlowAmountFormat
        )
    }

    /// V2: entradas y salidas por fecha, para el rotor «Describir gráfica».
    private var cashFlowChartDescriptor: ChartAccessibilityDescriptor {
        ChartAccessibilityDescriptor(
            title: L10n.Accessibility.cashFlowChart,
            summary: cashFlowSpokenSummary,
            xTitle: L10n.Accessibility.Chart.axisDate,
            xAxis: .dates(grouping: grouping),
            yTitle: L10n.Accessibility.Chart.axisAmount,
            series: [
                .init(name: L10n.CashFlow.income, isContinuous: false,
                      points: nonEmptyChartData.map { .at($0.date, $0.income) }),
                .init(name: L10n.CashFlow.expense, isContinuous: false,
                      points: nonEmptyChartData.map { .at($0.date, $0.expense) }),
            ],
            format: cashFlowAmountFormat
        )
    }

    /// Waterfall mode: daily grouping + bidirectional data (not expenses-only or income-only)
    private var isWaterfallMode: Bool {
        grouping == .day && !hasOnlyExpenses && !hasOnlyIncome
    }

    /// Chart data for waterfall mode: exclude days where net is exactly zero
    /// (income == expense produces invisible bars that still occupy axis space)
    private var waterfallChartData: [CashFlowData] {
        nonEmptyChartData.filter { $0.net != 0 }
    }

    /// Active chart data: waterfall-filtered in waterfall mode, otherwise standard nonEmpty
    private var activeChartData: [CashFlowData] {
        isWaterfallMode ? waterfallChartData : nonEmptyChartData
    }

    /// Cumulative waterfall bars: each bar starts where the previous ended
    private var waterfallBars: [(date: Date, net: Double, yStart: Double, yEnd: Double, netIsApproximate: Bool)] {
        var cumulative = 0.0
        return waterfallChartData.map { point in
            let start = cumulative
            cumulative += point.net
            return (
                date: point.date, net: point.net, yStart: start, yEnd: cumulative,
                netIsApproximate: point.netIsApproximate
            )
        }
    }

    // MARK: - Compact Bar Dimming Logic

    /// Whether income bar should be dimmed (expense filter is active)
    private var isIncomeDimmed: Bool {
        selectedTransactionNatures == [.expense]
    }

    /// Whether expense bar should be dimmed (income filter is active)
    private var isExpenseDimmed: Bool {
        selectedTransactionNatures == [.income]
    }

    /// Calculate smart axis dates for chart X-axis
    /// Uses actual data dates to prevent duplicate labels (e.g., "ene", "ene", "feb")
    private var smartAxisDates: [Date] {
        guard !activeChartData.isEmpty else { return [] }

        let calendarUnit: Calendar.Component = {
            switch grouping {
            case .day: return .day
            case .week: return .weekOfYear
            case .month: return .month
            case .year: return .year
            }
        }()

        let rawDates = SmartAxisHelper.calculateSmartAxisDates(
            forDataDates: activeChartData.map(\.date),
            grouping: calendarUnit
        )

        guard let firstDate = activeChartData.first?.date,
              let lastDate = activeChartData.last?.date else { return rawDates }
        let deduplicated = SmartAxisHelper.deduplicatedAxisDates(
            rawDates, firstDate: firstDate, lastDate: lastDate,
            forceGrouping: grouping.forceAxisGrouping)
        // Barras por año: la penúltima marca caía pegada a la última, anclada al borde («2023 2025» se tocaban en el
        // iPhone 14; G2 de la decisión 28). El mismo filtro que la curva de Tendencias.
        guard grouping == .year else { return deduplicated }
        return SmartAxisHelper.droppingCrowdedNeighbors(deduplicated)
    }

    /// Format axis label based on data span and grouping
    private func smartAxisLabel(for date: Date) -> String {
        guard let firstDate = activeChartData.first?.date,
            let lastDate = activeChartData.last?.date
        else { return "" }

        return SmartAxisHelper.formatAxisLabel(
            for: date,
            startDate: firstDate,
            endDate: lastDate,
            forceGrouping: grouping.forceAxisGrouping
        )
    }

    /// X-axis domain based on actual data range (not period range)
    /// Uses SmartAxisHelper to extend domain when few data points to prevent overly wide bars
    private var dataXDomain: ClosedRange<Date> {
        guard let firstDate = activeChartData.first?.date,
            let lastDate = activeChartData.last?.date
        else { return interval.start...interval.end }

        let calendarUnit: Calendar.Component = {
            switch grouping {
            case .day: return .day
            case .week: return .weekOfYear
            case .month: return .month
            case .year: return .year
            }
        }()

        return SmartAxisHelper.extendedXDomain(
            dataPoints: activeChartData.count,
            firstDate: firstDate,
            lastDate: lastDate,
            grouping: calendarUnit
        )
    }

    /// Y-axis domain with independent scales for income and expense
    private var dataYDomain: ClosedRange<Double> {
        // Waterfall: domain based on cumulative yStart/yEnd values
        if isWaterfallMode {
            let bars = waterfallBars
            let allValues = bars.flatMap { [$0.yStart, $0.yEnd] }
            let maxVal = allValues.max() ?? 0
            let minVal = allValues.min() ?? 0
            let top = max(maxVal * 1.1, 0)
            let bottom = min(minVal * 1.1, 0)
            if top == bottom { return -1...1 }
            return bottom...top
        }

        let maxIncome = nonEmptyChartData.map { $0.income }.max() ?? 0
        let maxExpense = nonEmptyChartData.map { $0.expense }.max() ?? 0

        // If only expenses: show expenses as positive bars (0 to max)
        if hasOnlyExpenses {
            let maxValue = maxExpense * 1.1
            if maxValue == 0 { return 0...1 }
            return 0...maxValue
        }

        // If only income: show income bars (0 to max)
        if hasOnlyIncome {
            let maxValue = maxIncome * 1.1
            if maxValue == 0 { return 0...1 }
            return 0...maxValue
        }

        // Default: bidirectional (expenses down, income up)
        let incomeTop = maxIncome * 1.1
        let expenseBottom = -maxExpense * 1.1
        return expenseBottom...incomeTop
    }

    // MARK: - Average Line Logic

    /// Whether the total average line should be shown
    private var shouldShowTotalAverage: Bool {
        appPreferences.averageLineMode == 1
            && activeChartData.count >= 2
            && !isWaterfallMode
            && (hasOnlyExpenses || hasOnlyIncome)
    }

    /// Whether segmented average should be shown
    private var shouldShowSegmentedAverage: Bool {
        appPreferences.averageLineMode == 2
            && !isWaterfallMode
            && (hasOnlyExpenses || hasOnlyIncome)
    }

    /// Average value for total mode
    private var totalAverageValue: Double {
        guard !activeChartData.isEmpty else { return 0 }
        let values = activeChartData.map { hasOnlyExpenses ? $0.expense : $0.income }
        return values.reduce(0, +) / Double(values.count)
    }

    /// Compute average segments for segmented mode
    private var averageSegments: [AverageSegment] {
        let values: [(date: Date, amount: Double)] = activeChartData.map {
            (date: $0.date, amount: hasOnlyExpenses ? $0.expense : $0.income)
        }
        return AverageSegment.compute(
            from: values,
            barGrouping: grouping
        )
    }

    var body: some View {
        if size == .small {
            smallBody
        } else {
            regularBody
        }
    }

    // MARK: - Small layout (PP2-06c)
    //
    // Simplified to mirror `.medium`: header + net KPI + two normalized horizontal bars
    // (income / expense). No temporal chart — the `.small` card is too narrow to display
    // bucketed bars legibly; the full chart lives in `.medium`/`.large`.

    private var smallBody: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            PanelSmallWidgetHeader(
                title: L10n.CashFlow.title,
                accessibilityLabel: L10n.CashFlow.title,
                action: onShowDetail,
                headerInfoButton: headerInfoButton
            )

            if hasNoData {
                YalaEmptyState(
                    icon: "chart.bar.xaxis",
                    title: L10n.Widget.noExpensesPeriod,
                    style: .widget
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    AmountText(
                        value: summary.netFlow,
                        currencyCode: summary.currencyCode,
                        font: DS.Typography.headline,
                        forceSign: true,
                        // Agrega los dos lados, así que su marca es la del neto.
                        isEstimate: summary.amountsAreApproximate
                    )

                    if variationDisplay.showsSmallVariation && previousAmount != nil {
                        VariationChip(
                            currentAmount: summary.netFlow,
                            previousAmount: previousAmount,
                            size: .small,
                            showNAWhenNil: false,
                            isExpenseContext: false
                        )
                    }
                }

                smallSummaryBars
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelCard(small: true)
        .smallCardMinHeight()
    }

    /// Income + Expense horizontal bars normalized against the larger of the two totals.
    /// Copies the visual pattern of the `.medium` layout but without the side labels,
    /// so the compact card stays readable.
    private var smallSummaryBars: some View {
        // Con «Solo gastos» los ingresos no se ven: la escala es solo el gasto y su barra va entera (C4, lote A 2.4).
        let maxVal = CashFlowBarScale.maximum(
            income: summary.totalIncome, expense: summary.totalExpense, isExpensesOnlyMode: isExpensesOnlyMode
        )

        return VStack(spacing: DS.Spacing.sm) {
            if !isExpensesOnlyMode {
                PanelSmallBarRow(
                    label: L10n.CashFlow.income,
                    amount: summary.totalIncome,
                    ratio: maxVal > 0 ? (summary.totalIncome / maxVal) : 0,
                    color: .incomeGraph,
                    currencyCode: summary.currencyCode,
                    isEstimate: summary.incomeAmountsAreApproximate,
                    dimmed: isIncomeDimmed
                )
            }
            PanelSmallBarRow(
                label: L10n.CashFlow.expense,
                amount: summary.totalExpense,
                ratio: maxVal > 0 ? (summary.totalExpense / maxVal) : 0,
                color: .expenseGraph,
                currencyCode: summary.currencyCode,
                isEstimate: summary.expenseAmountsAreApproximate,
                dimmed: isExpenseDimmed
            )
        }
    }

    // MARK: - Regular (medium / large — existing)

    private var regularBody: some View {
        VStack(spacing: DS.Spacing.none) {
            // Header with title, subtitle and value
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                        Text(kpiLabel)
                            .font(DS.Typography.subheadlineEmphasized)
                            .foregroundStyle(.primary)

                        if showInfoHint {
                            WidgetHeaderInfoSlot(
                                injected: headerInfoButton,
                                legacyTitle: L10n.WidgetType.cashFlow,
                                legacyMessage: L10n.Widget.Hint.cashFlow
                            )
                        }
                    }
                    .padding(.bottom, DS.Spacing.xxs)

                    if !hasNoData {
                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                            AmountText(
                                value: kpiValue,
                                currencyCode: summary.currencyCode,
                                font: DS.Typography.headline,
                                forceSign: displayMode == .balance || displayMode == .none,
                                isEstimate: kpiValueIsApproximate
                            )

                            if variationDisplay.showsPreviousAmountLabel, let prevAmount = previousAmount {
                                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xxs) {
                                    Text(L10n.Common.vs)
                                        .font(DS.Typography.caption)
                                        .foregroundStyle(.thSecondaryText)
                                    // La marca es la del período ANTERIOR, que trae el callsite con el número
                                    // (lote L19, YAL-71); la de `summary` describe el actual. El chip de
                                    // variación sigue sin marca: un «≈» en un porcentaje sería otro sitio de la
                                    // marca, y lo dudoso ya se ve en las dos cifras que compara.
                                    AmountText(
                                        value: prevAmount,
                                        currencyCode: summary.currencyCode,
                                        font: DS.Typography.caption,
                                        tint: .secondary,
                                        isEstimate: previousAmountIsApproximate
                                    )
                                }
                            }
                        }
                    }
                }

                Spacer()

                // Variation chip and comparison text (when previousAmount is available and has data)
                if !hasNoData && previousAmount != nil {
                    VStack(alignment: .trailing, spacing: DS.Spacing.xxs) {
                        VariationChip(
                            currentAmount: kpiValue,
                            previousAmount: previousAmount,
                            size: .medium,
                            showNAWhenNil: true,
                            isExpenseContext: displayMode == .expense
                        )

                        if variationDisplay.showsComparisonPeriodLabel,
                           let periodText = comparisonPeriodText,
                           !periodText.isEmpty {
                            Text(periodText)
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.thSecondaryText)
                        }
                    }
                }

            }
            .padding([.horizontal, .top], DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.md)

            if hasNoData {
                emptyStateView
            } else {
                contentView
            }
        }
        .solidCard(radius: DS.Panel.widgetRadius)
    }

    @State private var selectedDate: Date?

    /// La barra bajo el dedo (la misma que enseña el tooltip): cambia solo al pasar de una barra a la siguiente.
    private var selectedBarDate: Date? {
        guard let selectedDate else { return nil }
        // La unidad de la barra: con barras por año, el dedo cae casi nunca en el 1 de enero (G2 de la decisión 28).
        let granularity = calendarUnit(for: grouping)
        return activeChartData.first { Calendar.current.isDate($0.date, equalTo: selectedDate, toGranularity: granularity) }?
            .date
    }

    @ViewBuilder
    private var contentView: some View {
        if size == .large {
            // Large - Chart View
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                // Chart
                Chart {
                    // Zero Baseline (only show for bidirectional charts)
                    if !hasOnlyExpenses && !hasOnlyIncome {
                        RuleMark(y: .value("Zero", 0))
                            .foregroundStyle(.thSecondaryText.opacity(0.2))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    }

                    // Mode-exclusive series rendered via empty-array ForEach guards
                    // (an if/else here emits _ConditionalContent, which only conforms
                    // to ChartContent on iOS 27+).
                    let waterfallShowLabels = waterfallBars.count <= Self.maxBarsForLabels
                    let barShowLabels = activeChartData.count <= Self.maxBarsForLabels
                        && (hasOnlyExpenses || hasOnlyIncome)

                    // WATERFALL: cumulative bars — each starts where previous ended
                    ForEach(isWaterfallMode ? Array(waterfallBars.enumerated()) : [], id: \.offset) { _, bar in
                        BarMark(
                            x: .value("Date", bar.date, unit: calendarUnit(for: grouping)),
                            yStart: .value("Start", bar.yStart),
                            yEnd: .value("End", bar.yEnd)
                        )
                        .foregroundStyle(
                            bar.net >= 0 ? Color.incomeGraph.gradient : Color.expenseGraph.gradient
                        )
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                        // Data label
                        if waterfallShowLabels {
                            PointMark(
                                x: .value("Date", bar.date, unit: calendarUnit(for: grouping)),
                                y: .value("End", bar.yEnd)
                            )
                            .symbolSize(0)
                            .annotation(position: bar.net >= 0 ? .top : .bottom, spacing: DS.Spacing.xs) {
                                Text(formatK(bar.net, isEstimate: bar.netIsApproximate))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }

                    // Only expenses mode: show expenses as positive bars upward
                    ForEach((!isWaterfallMode && hasOnlyExpenses) ? activeChartData : []) { data in
                        BarMark(
                            x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                            y: .value("Expense", data.expense)
                        )
                        .foregroundStyle(Color.expenseGraph.gradient)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                        // Data label
                        if barShowLabels {
                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Expense", data.expense)
                            )
                            .symbolSize(0)
                            .annotation(position: .top, spacing: DS.Spacing.xs) {
                                Text(formatK(data.expense, isEstimate: data.expenseIsApproximate))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }

                    // Only income mode: show income bars upward (teal)
                    ForEach((!isWaterfallMode && hasOnlyIncome) ? activeChartData : []) { data in
                        BarMark(
                            x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                            y: .value("Income", data.income)
                        )
                        .foregroundStyle(Color.incomeGraph.gradient)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                        // Data label
                        if barShowLabels {
                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Income", data.income)
                            )
                            .symbolSize(0)
                            .annotation(position: .top, spacing: DS.Spacing.xs) {
                                Text(formatK(data.income, isEstimate: data.incomeIsApproximate))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }

                    // Default bidirectional mode (monthly)
                    ForEach((!isWaterfallMode && !hasOnlyExpenses && !hasOnlyIncome) ? activeChartData : []) { data in
                        BarMark(
                            x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                            y: .value("Income", data.income)
                        )
                        .foregroundStyle(Color.incomeGraph.gradient)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                        // Income data label
                        if barShowLabels, data.income > 0 {
                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Income", data.income)
                            )
                            .symbolSize(0)
                            .annotation(position: .top, spacing: DS.Spacing.xs) {
                                Text(formatK(data.income, isEstimate: data.incomeIsApproximate))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }

                        // Net flow label above income bar (bidirectional only, not waterfall)
                        if activeChartData.count <= Self.maxBarsForLabels {
                            let net = data.income - data.expense
                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Net", data.income)
                            )
                            .symbolSize(0)
                            .annotation(position: .top, spacing: DS.Spacing.xs) {
                                Text(formatK(net, isEstimate: data.netIsApproximate, plusSign: true))
                                    .font(DS.Typography.labelTiny)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.primary)
                            }
                        }

                        BarMark(
                            x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                            y: .value("Expense", -data.expense)
                        )
                        .foregroundStyle(Color.expenseGraph.gradient)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                        // Expense data label
                        if barShowLabels, data.expense > 0 {
                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Expense", -data.expense)
                            )
                            .symbolSize(0)
                            .annotation(position: .bottom, spacing: DS.Spacing.xs) {
                                Text(formatK(data.expense, isEstimate: data.expenseIsApproximate))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }

                        // Net Flow Line - always indigo regardless of theme. También con barras por año (G2).
                        if grouping == .month || grouping == .year {
                            LineMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Net", data.net)
                            )
                            .foregroundStyle(Color.electricIndigo)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            .interpolationMethod(.monotone)

                            PointMark(
                                x: .value("Date", data.date, unit: calendarUnit(for: grouping)),
                                y: .value("Net", data.net)
                            )
                            .foregroundStyle(Color.electricIndigo)
                            .symbolSize(20)
                        }
                    }

                    averageLineMarks
                }  // Close Chart
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.Accessibility.cashFlowChart)
                .accessibilityValue(cashFlowSpokenSummary)
                .accessibilityChartDescriptor(cashFlowChartDescriptor)
                .accessibilityIdentifier("cash_flow_chart")
                .chartXScale(domain: dataXDomain)
                .chartYScale(domain: dataYDomain)
                .chartXAxis {
                    // Center axis dates within calendar unit to align with BarMark centers
                    let unit = calendarUnit(for: grouping)
                    let centeredDates = SmartAxisHelper.centerDatesInCalendarUnit(smartAxisDates, unit: unit)

                    AxisMarks(values: centeredDates) { value in
                        AxisGridLine()
                            .foregroundStyle(.thSecondaryText.opacity(0.1))

                        if let date = value.as(Date.self) {
                            let anchor = SmartAxisHelper.axisLabelAnchor(
                                for: date,
                                in: centeredDates,
                                dataPointCount: activeChartData.count
                            )

                            // Las etiquetas que se pisarían se quitan con sus marcos de verdad, quedándose antes la
                            // primera y la última: «22 nov» y «29 nov» se pisaban también con texto normal (Swift Charts
                            // mete la última dentro del borde y crece hacia la de al lado). Los datos no cambian.
                            AxisValueLabel(
                                anchor: anchor,
                                collisionResolution: .greedy(
                                    priority: date == centeredDates.first || date == centeredDates.last ? 1 : 0,
                                    minimumSpacing: DS.Spacing.xs)
                            ) {
                                Text(smartAxisLabel(for: date))
                                    .font(DS.Typography.labelTiny)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(.thSecondaryText.opacity(0.1))
                        AxisValueLabel {
                            if let doubleValue = value.as(Double.self) {
                                Text(AmountPrivacy.text(YalaFormatter.axisK(doubleValue, domain: dataYDomain), hidden: amountsHidden))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }
                }
                .chartXSelection(value: $selectedDate)  // Native iOS 17+ selection
                // Una vibración por barra al recorrer la gráfica, no por fotograma del arrastre (card C4).
                .sensoryFeedback(.selection, trigger: selectedBarDate) { old, new in new != nil && old != new }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        let plotFrame = proxy.plotFrame.map { geo[$0] } ?? geo.frame(in: .local)

                        // Tooltip only (no gesture - chartXSelection handles it)
                        // Use activeChartData so waterfall mode only matches rendered bars
                        if let activeDate = selectedDate,
                            let selectedData = activeChartData.first(where: {
                                Calendar.current.isDate(
                                    $0.date, equalTo: activeDate,
                                    toGranularity: calendarUnit(for: grouping))
                            }),
                            let xPos = proxy.position(forX: selectedData.date)
                        {
                            // Los importes de este tooltip llevan la marca de SU bucket (un día, una
                            // semana, un mes), no la del período: `CashFlowData` trae la magnitud dudosa
                            // de cada lado (lote L19, YAL-70). La media (x̄) va sin marca: es otra cifra.
                            VStack(spacing: DS.Spacing.xs) {
                                Text(formatTooltipDate(selectedData.date, grouping: grouping))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.thSecondaryText)

                                if isWaterfallMode {
                                    // Waterfall: show net with color matching bar sign
                                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                                        Circle()
                                            .fill(selectedData.net >= 0 ? Color.incomeGraph : Color.expenseGraph)
                                            .frame(width: 6, height: 6)
                                        AmountText(
                                            value: selectedData.net,
                                            currencyCode: summary.currencyCode,
                                            font: DS.Typography.labelTiny,
                                            forceSign: true,
                                            isEstimate: selectedData.netIsApproximate
                                        )
                                    }
                                } else {
                                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                                            Circle().fill(Color.incomeGraph).frame(width: 6, height: 6)
                                            AmountText(
                                                value: selectedData.income,
                                                currencyCode: summary.currencyCode,
                                                font: DS.Typography.labelTiny,
                                                forceSign: true,
                                                isEstimate: selectedData.incomeIsApproximate
                                            )
                                        }
                                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                                            Circle().fill(Color.expenseGraph).frame(width: 6, height: 6)
                                            AmountText(
                                                value: -selectedData.expense,
                                                currencyCode: summary.currencyCode,
                                                font: DS.Typography.labelTiny,
                                                isEstimate: selectedData.expenseIsApproximate
                                            )
                                        }
                                        Divider()
                                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                                            Circle().fill(Color.electricIndigo).frame(width: 6, height: 6)
                                            AmountText(
                                                value: selectedData.net,
                                                currencyCode: summary.currencyCode,
                                                font: DS.Typography.labelTiny,
                                                forceSign: true,
                                                isEstimate: selectedData.netIsApproximate
                                            )
                                        }
                                    }
                                }

                                // Average line in tooltip
                                if let avg = tooltipAverage(for: selectedData.date) {
                                    Divider()
                                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                                        Text("x̄")
                                            .font(DS.Typography.labelTiny)
                                            .foregroundStyle(.thSecondaryText)
                                            .frame(width: 6)
                                        AmountText(
                                            value: avg,
                                            currencyCode: summary.currencyCode,
                                            font: DS.Typography.labelTiny
                                        )
                                    }
                                }
                            }
                            .padding(DS.Spacing.sm)
                            .background(
                                RoundedRectangle(cornerRadius: DS.Radius.sm)
                                    .fill(.thCard)
                                    .shadow(color: .black.opacity(0.15), radius: 5, x: 0, y: 2)
                            )
                            .fixedSize()
                            .position(
                                // Centrado verticalmente en el plot area — evita choque con
                                // el KPI del header del card (Statistics tab + Panel widget).
                                x: max(80, min(xPos + plotFrame.origin.x, geo.size.width - 80)),
                                y: plotFrame.midY
                            )
                        }
                    }
                }

                // Legend (only for bidirectional mode, hidden in waterfall — colors are self-evident)
                if !isWaterfallMode && !hasOnlyExpenses && !hasOnlyIncome {
                    CashFlowLegendView(showNet: grouping == .month || grouping == .year)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.lg)

        } else {
            // Small & Medium - Summary Layout (With Bars)
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                // Bars Section
                // Calculate max value for normalization. Con «Solo gastos», contra el gasto solo: los ingresos ocultos
                // dejaban la barra de gastos a medias (C4, lote A 2.4).
                let maxVal = CashFlowBarScale.maximum(
                    income: summary.totalIncome, expense: summary.totalExpense, isExpensesOnlyMode: isExpensesOnlyMode
                )

                VStack(spacing: DS.Spacing.md) {
                    // Income Group (hidden in expenses-only mode)
                    if !isExpensesOnlyMode {
                        VStack(spacing: DS.Spacing.xs) {
                            HStack {
                                Text(L10n.CashFlow.income)
                                    .font(DS.Typography.subheadline)
                                    .foregroundStyle(.thSecondaryText)
                                Spacer()
                                AmountText(
                                    value: summary.totalIncome,
                                    currencyCode: summary.currencyCode,
                                    font: DS.Typography.body, secondaryFont: DS.Typography.caption,
                                    isEstimate: summary.incomeAmountsAreApproximate
                                )
                            }
                            // Bar. El relleno va en `overlay` del carril, no a su lado en un `ZStack`: con el ancho
                            // medido fijado en un hermano, el `ZStack` no podía ser más estrecho que la medida
                            // anterior y la barra no encogía nunca (iPhone Duo al plegar o girar: la tarjeta se salía
                            // por la derecha y descentraba a sus vecinas).
                            let incomeRatio = maxVal > 0 ? (summary.totalIncome / maxVal) : 0
                            Capsule()
                                .fill(.thPrimaryText.opacity(0.05))
                                .frame(height: 8)
                                .overlay(alignment: .leading) {
                                    // Fill - teal color for income
                                    Capsule()
                                        .fill(Color.incomeGraph)
                                        .frame(width: max(incomeBarWidth * incomeRatio, 6), height: 8)
                                }
                                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { incomeBarWidth = $0 }
                        }
                        .opacity(isIncomeDimmed ? 0.4 : 1.0)
                    }

                    // Expense Group
                    VStack(spacing: DS.Spacing.xs) {
                        HStack {
                            Text(L10n.CashFlow.expense)
                                .font(DS.Typography.subheadline)
                                .foregroundStyle(.thSecondaryText)
                            Spacer()
                            AmountText(
                                value: summary.totalExpense,
                                currencyCode: summary.currencyCode,
                                font: DS.Typography.body, secondaryFont: DS.Typography.caption,
                                isEstimate: summary.expenseAmountsAreApproximate
                            )
                        }
                        // Bar: el relleno va en `overlay` para que no fije el ancho que se mide (ver la barra de ingresos).
                        let expenseRatio = maxVal > 0 ? (summary.totalExpense / maxVal) : 0
                        Capsule()
                            .fill(.thPrimaryText.opacity(0.05))
                            .frame(height: 8)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Color.expenseGraph)
                                    .frame(width: max(expenseBarWidth * expenseRatio, 6), height: 8)
                            }
                            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { expenseBarWidth = $0 }
                    }
                    .opacity(isExpenseDimmed ? 0.4 : 1.0)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.xl)
        }
    }

    // MARK: - Average Line Chart Content

    @ChartContentBuilder
    private var averageLineMarks: some ChartContent {
        if shouldShowTotalAverage {
            RuleMark(y: .value("Avg", totalAverageValue))
                .foregroundStyle(.thSecondaryText.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .annotation(position: .top, alignment: .leading) {
                    Text(formatK(totalAverageValue))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.thSecondaryText)
                }
        }

        if shouldShowSegmentedAverage && averageSegments.count >= 2 {
            ForEach(Array(averageSegments.enumerated()), id: \.offset) { index, segment in
                RuleMark(
                    xStart: .value("SegStart", segment.startDate),
                    xEnd: .value("SegEnd", segment.endDate),
                    y: .value("Avg", segment.average)
                )
                .foregroundStyle(.thSecondaryText.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 3))
                .annotation(
                    position: index.isMultiple(of: 2) ? .top : .bottom,
                    alignment: .center
                ) {
                    averageSegmentLabel(segment: segment, index: index)
                }
            }
        } else if appPreferences.averageLineMode == 2 && !isWaterfallMode
            && (hasOnlyExpenses || hasOnlyIncome) && activeChartData.count >= 2
        {
            // Fallback to total when < 2 segments
            RuleMark(y: .value("Avg", totalAverageValue))
                .foregroundStyle(.thSecondaryText.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .annotation(position: .top, alignment: .leading) {
                    Text(formatK(totalAverageValue))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.thSecondaryText)
                }
        }
    }

    // MARK: - Average Segment Label

    @ViewBuilder
    private func averageSegmentLabel(segment: AverageSegment, index: Int) -> some View {
        Text(formatK(segment.average))
            .font(DS.Typography.captionSmall)
            .foregroundStyle(.thSecondaryText)
            .padding(.horizontal, DS.Spacing.xs)
            .padding(.vertical, DS.Spacing.xxs)
            .background(.thCard.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))
    }

    /// Whether bars should be dimmed (segmented average active)
    private var isSegmentedAverageActive: Bool {
        shouldShowSegmentedAverage && averageSegments.count >= 2
    }

    /// Returns the applicable average for a given date (total or segment), or nil if off
    private func tooltipAverage(for date: Date) -> Double? {
        if shouldShowTotalAverage {
            return totalAverageValue
        }
        if isSegmentedAverageActive {
            return averageSegments.first(where: { date >= $0.startDate && date < $0.endDate })?.average
        }
        // Fallback: segmented mode but < 2 segments → total
        if appPreferences.averageLineMode == 2 && !isWaterfallMode
            && (hasOnlyExpenses || hasOnlyIncome) && activeChartData.count >= 2
        {
            return totalAverageValue
        }
        return nil
    }

    // Empty state view
    private var emptyStateView: some View {
        YalaEmptyState(icon: "chart.bar.xaxis", title: L10n.Empty.noData, style: .widget)
    }

    // Helpers
    /// Etiqueta corta de una barra. `isEstimate` antepone la misma «≈ » que `CurrencyFormattingHelper` (lote L19,
    /// YAL-70): la marca es la del bucket de esa barra. Con los montos ocultos no hay marca: no hay número.
    private func formatK(_ value: Double, isEstimate: Bool = false, plusSign: Bool = false) -> String {
        if amountsHidden { return AmountPrivacy.mask }
        return Self.barLabel(value, isEstimate: isEstimate, plusSign: plusSign)
    }

    /// El signo sale de la cifra que se pinta, no del valor sin redondear: un neto de 0,3 salía «+0» y uno de -0,3, «-0».
    /// `plusSign` pone el «+» de los positivos.
    nonisolated static func barLabel(_ value: Double, isEstimate: Bool = false, plusSign: Bool = false) -> String {
        let absValue = abs(value)
        let figure = absValue >= 1000
            ? String(format: "%.0fK", absValue / 1000.0)
            : String(format: "%.0f", absValue)
        let sign: String
        if figure == "0" {
            sign = ""
        } else if value < 0 {
            sign = "-"
        } else {
            sign = plusSign ? "+" : ""
        }
        return "\(isEstimate ? "≈ " : "")\(sign)\(figure)"
    }

    private func calendarUnit(for grouping: TrendGrouping) -> Calendar.Component {
        switch grouping {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    private static let tooltipDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = AppLocale.current
        f.setLocalizedDateFormatFromTemplate("dMMMyy")
        return f
    }()

    private static let tooltipMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = AppLocale.current
        f.setLocalizedDateFormatFromTemplate("MMMyy")
        return f
    }()

    private func formatTooltipDate(_ date: Date, grouping: TrendGrouping) -> String {
        let formatter: DateFormatter
        switch grouping {
        case .day, .week: formatter = Self.tooltipDayFormatter
        case .month: formatter = Self.tooltipMonthFormatter
        case .year: return TrendGrouping.yearLabel(for: date)
        }
        return formatter.string(from: date).lowercased().replacing(".", with: "")
    }
}

// MARK: - CashFlow Legend View

struct CashFlowLegendView: View {
    @Environment(\.yalaTheme) private var theme
    let showNet: Bool

    var body: some View {
        HStack(spacing: DS.Spacing.lg) {
            // Income
            HStack(spacing: DS.Spacing.xs) {
                Circle()
                    .fill(Color.incomeGraph)
                    .frame(width: 6, height: 6)
                Text(L10n.CashFlow.income)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.thSecondaryText)
            }

            // Expense
            HStack(spacing: DS.Spacing.xs) {
                Circle()
                    .fill(Color.expenseGraph)
                    .frame(width: 6, height: 6)
                Text(L10n.CashFlow.expense)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.thSecondaryText)
            }

            // Net (only for monthly grouping)
            if showNet {
                HStack(spacing: DS.Spacing.xs) {
                    Circle()
                        .fill(Color.electricIndigo)
                        .frame(width: 6, height: 6)
                    Text(L10n.CashFlow.netFlow)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.thSecondaryText)
                }
            }
        }
    }
}
