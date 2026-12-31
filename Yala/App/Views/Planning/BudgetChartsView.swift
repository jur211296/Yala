//
//  BudgetChartsView.swift
//  Yala
//
//  Charts view for a budget showing compliance history, daily spending, and category breakdown.
//  Pushed from BudgetDetailView toolbar.
//

import Charts
import SwiftData
import SwiftUI

struct BudgetChartsView: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences

    let budget: Budget
    @Bindable var viewModel: BudgetsViewModel

    @State private var selectedCategory: String?
    @State private var selectedSubcategory: String?

    // Local period state (independent from viewModel's global period)
    @State private var localSelectedWeek: Date = Date.now
    @State private var localSelectedMonth: Date = Date.now
    @State private var localSelectedYear: Int = Calendar.current.component(.year, from: Date.now)
    @State private var showLocalPeriodSelector: Bool = false

    // Scrub interaction
    @State private var draggingDate: Date?

    private var periodType: BudgetPeriodType? {
        BudgetPeriodType(rawValue: budget.periodType)
    }

    // MARK: - Local Period Computed Properties

    /// El mes de calendario o, con «Mi mes» puesto en la lista, su ciclo.
    private func localMonthlyInterval(offset: Int = 0) -> DateInterval {
        BudgetPeriodInterval.monthly(
            containing: localSelectedMonth, offset: offset, payCycle: viewModel.monthlyUsesPayCycle,
            calendar: userConfiguredCalendar())
    }

    private var localDateInterval: DateInterval {
        let calendar = userConfiguredCalendar()

        // Cierra en el último segundo del periodo (`BudgetPeriodInterval`), como Presupuestos.
        guard let pType = periodType else {
            return localMonthlyInterval()
        }

        switch pType {
        case .weekly:
            return BudgetPeriodInterval.week(startingAt: localSelectedWeek, calendar: calendar)

        case .monthly:
            return localMonthlyInterval()

        case .yearly:
            return BudgetPeriodInterval.year(localSelectedYear, calendar: calendar, fallbackStart: Date.now)

        case .unique:
            guard let start = budget.startDate, let end = budget.endDate else {
                return localMonthlyInterval()
            }
            return BudgetPeriodInterval.unique(start: start, end: end, calendar: calendar)
        }
    }

    private var localPeriodLabel: String {
        let calendar = userConfiguredCalendar()

        guard let pType = periodType else { return "" }

        switch pType {
        case .weekly:
            let currentWeek = calendar.startOfWeek(for: Date.now)
            if calendar.isDate(localSelectedWeek, equalTo: currentWeek, toGranularity: .weekOfYear) {
                return L10n.Period.thisWeek
            } else if let prev = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeek),
                      calendar.isDate(localSelectedWeek, equalTo: prev, toGranularity: .weekOfYear) {
                return L10n.Period.lastWeek
            } else if let next = calendar.date(byAdding: .weekOfYear, value: 1, to: currentWeek),
                      calendar.isDate(localSelectedWeek, equalTo: next, toGranularity: .weekOfYear) {
                return L10n.Period.nextWeek
            } else {
                let start = Self.weekDateFormatter.string(from: localSelectedWeek)
                let end = calendar.date(byAdding: .day, value: 6, to: localSelectedWeek) ?? localSelectedWeek
                return "\(start) - \(Self.weekDateFormatter.string(from: end))"
            }

        case .monthly:
            if viewModel.monthlyUsesPayCycle {
                return BudgetPeriodTitleLogic.payCycleTitle(
                    containing: localSelectedMonth, calendar: calendar, locale: AppLocale.current)
            }
            let currentMonth = calendar.startOfMonth(for: Date.now)
            if calendar.isDate(localSelectedMonth, equalTo: currentMonth, toGranularity: .month) {
                return L10n.Period.thisMonth
            } else if let prev = calendar.date(byAdding: .month, value: -1, to: currentMonth),
                      calendar.isDate(localSelectedMonth, equalTo: prev, toGranularity: .month) {
                return L10n.Period.lastMonth
            } else if let next = calendar.date(byAdding: .month, value: 1, to: currentMonth),
                      calendar.isDate(localSelectedMonth, equalTo: next, toGranularity: .month) {
                return L10n.Period.nextMonth
            } else {
                return BudgetPeriodTitleLogic.monthYear(localSelectedMonth, calendar: userConfiguredCalendar(), locale: AppLocale.current)
            }

        case .yearly:
            let currentYear = calendar.component(.year, from: Date.now)
            if localSelectedYear == currentYear {
                return L10n.Period.thisYear
            } else if localSelectedYear == currentYear - 1 {
                return L10n.Period.lastYear
            } else if localSelectedYear == currentYear + 1 {
                return L10n.Period.nextYear
            } else {
                return "\(localSelectedYear)"
            }

        case .unique:
            return ""
        }
    }

    private func localPreviousPeriod() {
        let calendar = userConfiguredCalendar()
        draggingDate = nil
        switch periodType {
        case .weekly:
            if let prev = calendar.date(byAdding: .weekOfYear, value: -1, to: localSelectedWeek) {
                localSelectedWeek = prev
            }
        case .monthly:
            localSelectedMonth = localMonthlyInterval(offset: -1).start
        case .yearly:
            localSelectedYear -= 1
        default:
            break
        }
    }

    private func localNextPeriod() {
        let calendar = userConfiguredCalendar()
        draggingDate = nil
        switch periodType {
        case .weekly:
            if let next = calendar.date(byAdding: .weekOfYear, value: 1, to: localSelectedWeek) {
                localSelectedWeek = next
            }
        case .monthly:
            localSelectedMonth = localMonthlyInterval(offset: 1).start
        case .yearly:
            localSelectedYear += 1
        default:
            break
        }
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.lg) {
                    // Mini-resumen del presupuesto arriba
                    miniSummaryCard

                    // 1. Compliance history (hidden for .unique)
                    if periodType != .unique {
                        // Dice qué se mide en vez de «cumplimiento» (UX 2.2 · L9-7).
                        sectionWithHeader(
                            title: L10n.UXL9.historyTitle(periodType),
                            hint: L10n.Planning.BudgetCharts.historyHint
                        ) {
                            complianceChartContent
                        }
                    }

                    // 2. Gasto del período, con su selector de período como cabecera (UX 2.2 · L9-7): solo mueve esto y lo de
                    // abajo, no el historial, así que va pegado a lo que controla y no encima de todo.
                    sectionWithHeader(
                        title: L10n.Planning.BudgetCharts.spendingTitle,
                        hint: L10n.Planning.BudgetCharts.spendingHint
                    ) {
                        VStack(spacing: DS.Spacing.sm) {
                            if periodType != .unique {
                                localPeriodNavigationHeader
                            }
                            dailySpendingChartContent
                                // Al cambiar de período, las barras crecen o encogen hasta las nuevas (card C2). Solo la
                                // gráfica: el título del período cambia en seco, fundido se solaparía con el anterior.
                                .animation(reduceMotion ? nil : DS.Animation.appear, value: localDateInterval.start)
                        }
                    }

                    // 4. Category breakdown
                    sectionWithHeader(
                        title: L10n.Planning.BudgetCharts.byCategoryTitle,
                        hint: L10n.Planning.BudgetCharts.byCategoryHint
                    ) {
                        categoryBreakdownContent
                            // La categoría elegida se despliega y las demás se atenúan (card C2). Implícita: la pantalla se
                            // empuja dentro de la pestaña de Planificación, donde un `withAnimation` no anima. Al cambiar de
                            // período, en seco: sus filas van por posición y los nombres se fundirían uno sobre otro.
                            .animation(reduceMotion ? nil : DS.Animation.selection, value: selectedCategory)
                            .animation(reduceMotion ? nil : DS.Animation.selection, value: selectedSubcategory)
                    }

                    // 5. Los registros que forman lo gastado, con el filtro de arriba (PRE-20, YAL-889).
                    sectionWithHeader(
                        title: L10n.Planning.BudgetCharts.recordsTitle,
                        hint: L10n.Planning.BudgetCharts.recordsHint
                    ) {
                        BudgetCountingRecordsList(
                            budget: budget, viewModel: viewModel, interval: localDateInterval,
                            categoria: selectedCategory, subcategoria: selectedSubcategory)
                    }
                }
                .padding(.vertical, DS.Spacing.lg)
                .padding(.horizontal, DS.Spacing.lg)
        }
        .scrollViewGlassEdges()
        .accessibilityIdentifier("budget_charts")
        .yalaScreenBackground(.panel)
        .navigationTitle(L10n.BudgetDetail.chartsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Initialize local period from viewModel's current selection
            localSelectedWeek = viewModel.selectedWeek
            localSelectedMonth = viewModel.selectedMonth
            localSelectedYear = viewModel.selectedYear
            // El historial mira seis períodos atrás: sin esto, los de hace más de un año salían a 0.
            if let historyStart = viewModel.historyStart(for: budget) {
                viewModel.ensureTransactionsLoaded(from: historyStart)
            }
        }
        // La navegación propia de esta pantalla puede ir más atrás de lo cargado.
        .onChange(of: localDateInterval.start) { _, start in
            viewModel.ensureTransactionsLoaded(from: start)
        }
        // El historial cuenta desde el período de la lista, que en ventana ancha se cambia con esto abierto.
        .onChange(of: viewModel.historyStart(for: budget)) { _, start in
            if let start { viewModel.ensureTransactionsLoaded(from: start) }
        }
        // Lo pedido para estas gráficas no se queda cargado para siempre: la próxima recarga vuelve a lo justo.
        .onDisappear { viewModel.releaseRequestedTransactions() }
        .sheet(isPresented: $showLocalPeriodSelector) {
            if let pType = periodType {
                BudgetChartsPeriodSelector(
                    periodType: pType,
                    selectedWeek: $localSelectedWeek,
                    selectedMonth: $localSelectedMonth,
                    selectedYear: $localSelectedYear,
                    oldestRecordDate: viewModel.oldestTransactionDate,
                    usesPayCycle: viewModel.monthlyUsesPayCycle
                )
                .yalaSheetDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - Tocar una barra del historial (PRE-34, YAL-889)

    /// El período de una barra: las seis cuentan hacia atrás desde el de la lista.
    private func historyInterval(offset: Int) -> DateInterval? {
        guard let periodType else { return nil }
        return BudgetsViewModel.historyInterval(
            periodType: periodType, offset: offset, selectedWeek: viewModel.selectedWeek,
            selectedMonth: viewModel.selectedMonth, selectedYear: viewModel.selectedYear,
            payCycle: viewModel.monthlyUsesPayCycle, calendar: userConfiguredCalendar())
    }

    /// Lleva las gráficas al período de la barra. El de la lista y las seis barras no se mueven.
    private func showPeriod(ofBar index: Int, total: Int) {
        let offset = BarrasDelHistorial.desplazamiento(indice: index, total: total)
        guard let interval = historyInterval(offset: offset), interval.start != localDateInterval.start else { return }
        DS.Haptic.selection()
        draggingDate = nil
        switch periodType {
        case .weekly: localSelectedWeek = interval.start
        case .monthly: localSelectedMonth = interval.start
        case .yearly: localSelectedYear = viewModel.selectedYear + offset
        default: break
        }
    }

    /// Una columna por barra, a todo el alto: una barra baja no da para el dedo.
    private func historyBarButtons(_ data: [BudgetsViewModel.HistoryBar], selected: Int?) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(data.enumerated()), id: \.offset) { index, item in
                Button {
                    showPeriod(ofBar: index, total: data.count)
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.label): \(appPreferences.currencyHablada(item.spent, currencyCode: budget.currencyCode))")
                .accessibilityAddTraits(index == selected ? .isSelected : [])
                .accessibilityIdentifier("budget_history_bar_\(index)")
            }
        }
    }

    // MARK: - Local Period Navigation Header

    private var localPeriodNavigationHeader: some View {
        HStack {
            Button {
                localPreviousPeriod()
            } label: {
                Image(systemName: "chevron.left")
                    .font(DS.Typography.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: DS.Button.actionSize, height: DS.Button.actionSize)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Accessibility.previousPeriod)

            Spacer()

            Button {
                showLocalPeriodSelector = true
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Text(localPeriodLabel)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(viewModel.monthlyUsesPayCycle ? 1 : nil)
                        .minimumScaleFactor(viewModel.monthlyUsesPayCycle ? 0.4 : 1)

                    Image(systemName: "chevron.down")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                localNextPeriod()
            } label: {
                Image(systemName: "chevron.right")
                    .font(DS.Typography.headline)
                    .foregroundStyle(.secondary)
                    .frame(width: DS.Button.actionSize, height: DS.Button.actionSize)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.Accessibility.nextPeriod)
        }
        .padding(.vertical, DS.Spacing.sm)
    }

    // MARK: - Compliance History Chart Content

    private var complianceChartContent: some View {
        let data = viewModel.getHistoricalSpending(
            budget: budget,
            periods: BudgetsViewModel.historyPeriodCount,
            defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
        )
        // Un monto fijo: una sola línea, como siempre. Con una regla cada período tiene su límite y lo marca su barra.
        let uniformLimit = BudgetsViewModel.historyLimitIsUniform(data)
        let selectedBar = BarrasDelHistorial.elegida(
            total: data.count, inicioElegido: localDateInterval.start, periodo: historyInterval(offset:))

        return Group {
            if data.isEmpty {
                emptyChartPlaceholder
            } else {
                Chart(Array(data.enumerated()), id: \.offset) { index, item in
                    BarMark(
                        x: .value("Period", item.label),
                        y: .value("Spent", item.spent)
                    )
                    // El color del estado de cada período, con los umbrales de la barra (decisión 23 de 2.3): neutro, naranja
                    // en el límite o justo en él, rosa solo al pasarse. Sólidos, sin degradado (UX 2.2 · L9-7).
                    // La del período que se mira va entera y las demás, atenuadas (molde: los seis meses del flujo de caja).
                    .foregroundStyle(Self.historyBarColor(spent: item.spent, limit: item.limit)
                        .opacity(selectedBar == nil || selectedBar == index ? 1 : 0.55))
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.xs))

                    // Data label on top of each bar
                    PointMark(
                        x: .value("Period", item.label),
                        y: .value("Spent", item.spent)
                    )
                    .symbolSize(0)
                    .annotation(position: .top, spacing: DS.Spacing.xs) {
                        // `.annotation` no propaga environment objects — AmountText (lee
                        // @Environment(AppPreferences.self)) dispara SIGTRAP aquí. Text pre-resuelto.
                        // Cifra corta («3K»): con el importe entero se pisaban unas con otras (L9-7).
                        Text(AmountPrivacy.text(Self.shortK(item.spent), hidden: appPreferences.tapaMontos))
                            .font(DS.Typography.labelTiny)
                            .fontWeight(selectedBar == index ? .bold : nil)
                            .foregroundStyle(selectedBar == index ? Color.primary : Color.secondary)
                            .lineLimit(1)
                            .fixedSize()
                            // La lee el botón de su barra.
                            .accessibilityHidden(true)
                    }

                    if uniformLimit, let first = data.first, first.limit > 0 {
                        RuleMark(y: .value("Limit", first.limit))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(L10n.Budgets.chartLimitAccessibility(appPreferences.currencyHablada(
                                first.limit, currencyCode: budget.currencyCode, isEstimate: first.limitIsApproximate)))
                    } else if !uniformLimit, item.limit > 0 {
                        // El límite de ESTE período: una raya a lo ancho de su barra.
                        PointMark(
                            x: .value("Period", item.label),
                            y: .value("Limit", item.limit)
                        )
                        .symbol {
                            Rectangle()
                                .fill(Color.secondary)
                                .frame(width: 22, height: 2)
                        }
                        .accessibilityLabel(L10n.Budgets.chartLimitAccessibility(appPreferences.currencyHablada(
                            item.limit, currencyCode: budget.currencyCode, isEstimate: item.limitIsApproximate)))
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                // La barra neutra casi no cambia al atenuarse: el nombre y la cifra dicen cuál se mira.
                                let esElegida = selectedBar.map { data[$0].label == label } ?? false
                                Text(label)
                                    .font(DS.Typography.labelTiny)
                                    .fontWeight(esElegida ? .bold : nil)
                                    .foregroundStyle(esElegida ? theme.primaryText : theme.secondaryText)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(.thSecondaryText.opacity(0.1))
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(AmountPrivacy.text(YalaFormatter.axisK(amount), hidden: appPreferences.tapaMontos))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        if let plotFrame = proxy.plotFrame {
                            let plot = geo[plotFrame]
                            historyBarButtons(data, selected: selectedBar)
                                .frame(width: plot.width, height: plot.height)
                                .offset(x: plot.minX, y: plot.minY)
                        }
                    }
                }
                .frame(height: 200)
            }
        }
    }

    // MARK: - Daily Cumulative Spending Chart Content

    private var dailySpendingChartContent: some View {
        let data = viewModel.getDailyCumulativeSpending(
            budget: budget,
            in: localDateInterval
        )
        let primaryColor = theme.accent
        // El límite del período que se mira, con la regla del presupuesto (`LimiteDelPresupuesto`), y su «≈».
        let limiteDelPeriodo = LimiteDelPresupuesto.delPeriodo(budget, intervalo: localDateInterval)
        let limit = limiteDelPeriodo.limite
        let limitLabel = (limiteDelPeriodo.esAproximado ? "≈ " : "")
            + AmountPrivacy.text(Self.shortK(limit), hidden: appPreferences.tapaMontos)
        // El pico, no el último día: con una devolución la curva baja.
        let yTop = max(limit, data.map(\.cumulative).max() ?? 0) * 1.1

        return Group {
            if data.isEmpty {
                emptyChartPlaceholder
            } else {
                Chart {
                    ForEach(Array(data.enumerated()), id: \.offset) { _, item in
                        AreaMark(
                            x: .value("Date", item.date),
                            y: .value("Cumulative", item.cumulative)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(primaryColor.opacity(0.08))

                        LineMark(
                            x: .value("Date", item.date),
                            y: .value("Cumulative", item.cumulative)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(primaryColor)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    // Limit line
                    RuleMark(y: .value("Limit", limit))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Color.hotPink.opacity(0.7))
                        // Arriba a la izquierda de la línea: a la derecha se montaba sobre la etiqueta del eje (L9-7).
                        .annotation(position: .top, alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(L10n.UXL9.limitShort(limitLabel))
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(Color.overBudgetText)
                                .accessibilityLabel(L10n.Budgets.chartLimitAccessibility(appPreferences.currencyHablada(
                                    limit, currencyCode: budget.currencyCode,
                                    isEstimate: limiteDelPeriodo.esAproximado)))
                        }

                    // Scrub interaction
                    if let activeDate = draggingDate,
                       let point = closestCumulativePoint(to: activeDate, in: data) {
                        // Vertical dashed line
                        RuleMark(x: .value("Selected", activeDate))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 5]))
                            .foregroundStyle(.thSecondaryText)

                        // Ring border
                        PointMark(
                            x: .value("Selected", point.date),
                            y: .value("Value", point.cumulative)
                        )
                        .symbolSize(140)
                        .foregroundStyle(primaryColor)

                        // White dot
                        PointMark(
                            x: .value("Selected", point.date),
                            y: .value("Value", point.cumulative)
                        )
                        .symbolSize(100)
                        .foregroundStyle(.thCard)

                        // Invisible anchor for tooltip
                        PointMark(
                            x: .value("Selected", point.date),
                            y: .value("Top", yTop)
                        )
                        .symbolSize(0)
                        .annotation(
                            position: .top,
                            alignment: tooltipAlignment(for: point.date)
                        ) {
                            VStack(alignment: .center, spacing: DS.Spacing.xs) {
                                Text(dayMonthLabel(point.date))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.thSecondaryText)
                                Text(appPreferences.currency(point.cumulative, currencyCode: budget.currencyCode))
                                    .font(DS.Typography.labelSmall)
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, DS.Spacing.sm)
                            .padding(.vertical, DS.Spacing.xs)
                            .background(
                                RoundedRectangle(cornerRadius: DS.Radius.sm)
                                    .fill(.thCard.opacity(0.95))
                                    .shadow(radius: 2)
                            )
                        }
                    }
                }
                .chartXSelection(value: $draggingDate)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: max(1, data.count / 5))) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(dayLabel(date))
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
                            if let amount = value.as(Double.self) {
                                Text(AmountPrivacy.text(YalaFormatter.axisK(amount), hidden: appPreferences.tapaMontos))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.thSecondaryText)
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
    }

    // MARK: - Category Breakdown Content (Interactive)

    private var categoryBreakdownContent: some View {
        let breakdown = viewModel.getCombinedBreakdown(budget: budget, in: localDateInterval)
        let parentData = breakdown.parentCategories
        let subData = breakdown.subcategories
        let maxParentAmount = parentData.max(by: { $0.amount < $1.amount })?.amount ?? 1

        // Una categoría elegida que este período no tiene no filtra: si no, saldría todo atenuado y sin subcategorías.
        let selectedCategory = parentData.contains { $0.name == selectedCategory } ? selectedCategory : nil

        let filteredSubs: [(name: String, icon: String, color: String, amount: Double, parentCategoryName: String)]
        if let selected = selectedCategory {
            filteredSubs = subData.filter { $0.parentCategoryName == selected }
        } else {
            filteredSubs = subData
        }
        let maxSubAmount = filteredSubs.max(by: { $0.amount < $1.amount })?.amount ?? 1

        return Group {
            if parentData.isEmpty {
                emptyChartPlaceholder
            } else {
                VStack(spacing: DS.Spacing.lg) {
                    // Parent categories
                    ForEach(Array(parentData.enumerated()), id: \.offset) { _, item in
                        let isSelected = selectedCategory == item.name
                        let isDimmed = selectedCategory != nil && !isSelected

                        Button {
                            self.selectedCategory = isSelected ? nil : item.name
                            selectedSubcategory = nil
                        } label: {
                            breakdownRow(
                                name: item.name,
                                icon: item.icon,
                                color: item.color,
                                amount: item.amount,
                                maxAmount: maxParentAmount
                            )
                            .opacity(isDimmed ? 0.4 : 1.0)
                        }
                        .buttonStyle(.plain)
                        .contentShape(Rectangle())
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }

                    // Subcategories
                    if !filteredSubs.isEmpty {
                        SubsectionDivider()

                        Text(L10n.BudgetDetail.subcategories)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        let selectedSub = selectedCategory != nil
                            && filteredSubs.contains { $0.name == selectedSubcategory } ? selectedSubcategory : nil
                        ForEach(Array(filteredSubs.enumerated()), id: \.offset) { _, item in
                            let isSelected = selectedSub == item.name
                            // Tocarla enseña solo sus registros abajo (PRE-20); otra vez, los de su categoría.
                            Button {
                                self.selectedCategory = item.parentCategoryName
                                selectedSubcategory = isSelected ? nil : item.name
                            } label: {
                                breakdownRow(
                                    name: item.name,
                                    icon: item.icon,
                                    color: item.color,
                                    amount: item.amount,
                                    maxAmount: maxSubAmount
                                )
                                .opacity(selectedSub == nil || isSelected ? 1 : 0.4)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .accessibilityIdentifier("budget_subcategory_\(item.name)")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Breakdown Row

    private func breakdownRow(
        name: String,
        icon: String,
        color: String,
        amount: Double,
        maxAmount: Double
    ) -> some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon Circle
            ZStack {
                Circle()
                    .fill(Color(hex: color))
                    .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)

                Image(systemName: icon)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Name and Amount
                AdaptiveRowStack {
                    Text(name)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                } trailing: {
                    AmountText(
                        value: amount,
                        currencyCode: budget.currencyCode,
                        font: DS.Typography.headline
                    )
                }

                // Bar
                BreakdownBarView(amount: amount, maxAmount: maxAmount, color: color)
            }
        }
        // Dentro de la etiqueta del botón: el hueco entre el nombre y el importe también responde.
        .contentShape(Rectangle())
    }

    /// El color de una barra del historial: el del estado de ese período (`BudgetStatusCounter`).
    static func historyBarColor(spent: Double, limit: Double) -> Color {
        switch BudgetStatusCounter.classify(spent: spent, limit: limit) {
        case .overLimit: Color.hotPink
        case .atLimit, .reachedLimit: DS.Semantic.warningForeground
        case .onTrack: Color.budgetBarNeutral
        }
    }

    /// «1.5K», «12K», «850»: con un decimal por debajo de 10K. `axisK` redondea a miles y 1.450 y 1.600 salían «1K» y
    /// «2K», lo mismo que un límite de 1.500 (UX 2.2 · L9-7).
    static func shortK(_ value: Double) -> String {
        let absValue = abs(value)
        let sign = value < 0 ? "-" : ""
        guard absValue >= 1000 else { return sign + String(format: "%.0f", absValue) }
        let thousands = absValue / 1000
        if thousands >= 10 { return sign + String(format: "%.0fK", thousands) }
        let text = String(format: "%.1f", thousands)
        return sign + (text.hasSuffix(".0") ? String(text.dropLast(2)) : text) + "K"
    }

    // MARK: - Section with Header

    /// Title FUERA + InfoHintButton al lado + content en `.panelCard()`.
    @ViewBuilder
    private func sectionWithHeader<Content: View>(
        title: String,
        hint: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.xs) {
                Text(title)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                InfoHintButton(title: title, message: hint)
                Spacer()
            }
            .padding(.horizontal, DS.Spacing.xs)

            content()
                .padding(DS.Spacing.lg)
                .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
        }
    }

    // MARK: - Mini Summary Card

    private var miniSummaryCard: some View {
        let summary = viewModel.buildSummary(
            for: budget,
            defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
        )
        // Lo gastado lleva «≈» con la misma regla que la fila de Planificación: la tarjeta y la fila no discrepan.
        let spentIsEstimate = BudgetsViewModel.rowApproximateMarks(
            limit: summary.limit, spent: summary.spent,
            approximateMagnitude: viewModel.spentApproximateMagnitudes[budget.persistentModelID] ?? 0,
            limitApproximateMagnitude: summary.limitResult?.magnitudAproximada ?? 0).spent
        let spentText = appPreferences.currency(summary.spent, currencyCode: budget.currencyCode,
                                                isEstimate: spentIsEstimate)
        let limitText = appPreferences.currency(summary.limit, currencyCode: budget.currencyCode,
                                                isEstimate: summary.limitIsApproximate)

        return HStack(spacing: DS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(Color(hex: summary.color))
                    .frame(width: 40, height: 40)
                Image(systemName: summary.icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(budget.name)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                Text(L10n.Planning.BudgetCharts.spentOf(spentText, limitText))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            BudgetProgressBar(
                percentage: summary.percentage,
                color: summary.color,
                isExceeded: summary.status == .exceeded
            )
            .frame(width: 80, height: 6)
        }
        .padding(DS.Spacing.lg)
        .panelCard(small: true)
    }

    private var emptyChartPlaceholder: some View {
        Text(L10n.BudgetDetail.chartsNoData)
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 100)
    }

    // MARK: - Scrub Helpers

    private func closestCumulativePoint(to date: Date, in data: [(date: Date, cumulative: Double)]) -> (date: Date, cumulative: Double)? {
        data.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    private func tooltipAlignment(for date: Date) -> Alignment {
        let interval = localDateInterval
        let intervalDuration = interval.end.timeIntervalSince(interval.start)
        guard intervalDuration > 0 else { return .center }

        let datePosition = date.timeIntervalSince(interval.start)
        let percentage = datePosition / intervalDuration

        if percentage < 0.25 {
            return .leading
        } else if percentage > 0.75 {
            return .trailing
        } else {
            return .center
        }
    }

    // MARK: - Formatters

    private static let dayLabelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    private static let dayMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("dMMM")
        return f
    }()

    private static let weekDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("dMMM")
        return f
    }()


    private func dayLabel(_ date: Date) -> String {
        Self.dayLabelFormatter.string(from: date)
    }

    private func dayMonthLabel(_ date: Date) -> String {
        Self.dayMonthFormatter.string(from: date)
    }

    // MARK: - Breakdown Bar (extracted for onGeometryChange — safe in vertical ScrollView with contentMargins)

    private struct BreakdownBarView: View {
        let amount: Double
        let maxAmount: Double
        let color: String

        @State private var barWidth: CGFloat = 0

        var body: some View {
            // El relleno, en `overlay` del carril: en un `ZStack` el de la mayor (al 100 %) fijaba el ancho medido y la
            // barra no encogía al estrechar la ventana.
            Capsule()
                .fill(DS.Semantic.neutralBackground)
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color(hex: color))
                        .frame(width: maxAmount > 0 ? max(0, amount / maxAmount) * barWidth : 0, height: 6)
                }
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { barWidth = $0 }
        }
    }
}

#Preview {
    NavigationStack {
        Text("Preview requires Budget instance")
    }
}
