//
//  BudgetDetailView.swift
//  Yala
//
//  Detail view for a budget showing summary, info, and status.
//  Accessed from BudgetsListView in Planning tab.
//

import SwiftData
import SwiftUI

struct BudgetDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var scaledAmountSize: CGFloat = 36 // A11Y-DT: @ScaledMetric

    let budget: Budget
    @Bindable var viewModel: BudgetsViewModel

    // Cached collections para resolver UUIDs del CSV mirror → name display.
    // @Query reactivo: re-render automático tras cambios en SwiftData/CloudKit.
    @Query(sort: \Subcategory.sortOrder) private var allSubcategories: [Subcategory]
    @Query(sort: \Account.name) private var allAccounts: [Account]
    @Query(sort: \Tag.name) private var allTags: [Tag]

    @State private var showEditor = false
    /// «Ajustar a S/ X» del aviso (`EditorDesdeElAviso`): el editor con el monto y la regla escritos.
    @State private var editorDelAviso: EditorDelAvisoID?
    @State private var summary: BudgetSummary?

    private var isBudgetValid: Bool {
        !budget.isDeleted && budget.modelContext != nil
    }

    /// El botón «Ajustar a S/ X» del aviso abre este detalle y pide el editor encima. Sin ajuste vigente (el aviso no
    /// trae datos, o el límite ya lo cubre) no abre nada: el detalle se queda como al tocar el aviso.
    private func abrirEditorDelAvisoSiToca() {
        guard isBudgetValid, EditorDesdeElAviso.shared.consumir(para: budget.id) else { return }
        // «El límite ya lo cubre» se mide contra el límite que se ve (el de la regla, si la hay), no contra el monto fijo.
        let limiteVisible = (summary ?? viewModel.buildSummary(
            for: budget, defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue)).limit
        let pendiente = AjustesAPuntoPendientes().vigente(para: budget.id, limite: limiteVisible)
        guard let prefill = EditorDesdeElAviso.prefill(
            ajuste: pendiente?.ajuste, nombre: budget.name,
            periodo: BudgetPeriodType(rawValue: budget.periodType) ?? .monthly) else { return }
        editorDelAviso = EditorDelAvisoID(prefill: prefill)
    }

    private func refreshSummary() {
        guard isBudgetValid else { return }
        summary = viewModel.buildSummary(for: budget, defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue)
    }

    var body: some View {
        if !isBudgetValid {
            Color.clear
                .onAppear { dismiss() }
        } else {
            mainContent
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        Group {
            if let summary {
                ScrollView {
                    VStack(spacing: DS.Spacing.xxl) {
                        summaryCard(summary)
                        // Presupuestos y avisos con IA 2.4, lote 3: «Ajustar a S/ X» tras un aviso y la sugerencia de la IA.
                        SugerenciaPresupuestoTarjeta(budget: budget, onCambio: { viewModel.loadData(); refreshSummary() })
                        infoSection
                        statusSection

                        if summary.status == .exceeded {
                            encouragementNote
                        }
                    }
                    .padding(.vertical, DS.Spacing.xxl)
                    // Ancho legible en la columna de detalle de una ventana ancha; en iPhone no toca nada.
                    .frame(maxWidth: DS.Adaptive.readableWidth)
                    .frame(maxWidth: .infinity)
                }
                .scrollViewGlassEdges()
                .accessibilityIdentifier("budget_detail")
            } else {
                Color.clear
            }
        }
        .yalaScreenBackground(.panel)
        .navigationTitle(budget.name)
        .navigationBarTitleDisplayMode(.inline)
        .swipeBack()
        .onAppear {
            refreshSummary()
            abrirEditorDelAvisoSiToca()
        }
        // En ventana ancha la lista sigue a la vista y su ‹ › cambia el período: las cifras lo siguen, como el título
        // (UX 2.2 · L9-6). Antes solo se recalculaban al abrir.
        .onChange(of: listPeriodKey) { _, _ in refreshSummary() }
        // El cupo del día («Hoy puedes gastar») tiene que bajar con un gasto apuntado con el detalle abierto (iPad, Yala
        // IA al lado) y cambiar al pasar la medianoche: sigue a la fila de la lista, que se recalcula con cada cambio
        // de datos, y al cambio de día.
        .modifier(BudgetDetailLiveRefresh(listSummary: listSummary, onRefresh: refreshSummary))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                    dismiss()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                // Por valor (`BudgetChartsNavigationID`), sobre la pila de la columna de detalle: el
                // `navigationDestination(isPresented:)` de antes no tenía pila donde empujar y no hacía nada.
                NavigationLink(value: BudgetChartsNavigationID(id: budget.persistentModelID)) {
                    Image(systemName: "chart.bar.fill")
                        .fontWeight(.medium)
                        .foregroundStyle(Color.primary)
                }
                .accessibilityLabel(L10n.BudgetDetail.chartsTitle)
                .accessibilityIdentifier("budget_detail_charts_button")
                .buttonBorderShape(.circle)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarButton(systemName: "pencil", label: L10n.Action.edit) {
                    showEditor = true
                }
            }
        }
        // Registrado aquí, en el detalle, que vive en la pila de la columna de detalle (`PlanningView`). Resuelve el
        // presupuesto por el id del valor, no por el `budget` de esta vista.
        .navigationDestination(for: BudgetChartsNavigationID.self) { navID in
            BudgetChartsDestination(budgetID: navID.id, viewModel: viewModel)
        }
        .sheet(isPresented: $showEditor) {
            BudgetEditorView(budget: budget)
                .onDisappear {
                    guard isBudgetValid else { return }
                    viewModel.loadData()
                    refreshSummary()
                }
        }
        .sheet(item: $editorDelAviso, onDismiss: {
            guard isBudgetValid else { return }
            viewModel.loadData()
            refreshSummary()
        }) { pedido in
            BudgetEditorView(budget: budget, prefill: pedido.prefill)
        }
    }

    // MARK: - Summary Card

    private func summaryCard(_ summary: BudgetSummary) -> some View {
        let spentText = appPreferences.currency(summary.spent, currencyCode: budget.currencyCode)
        let limitText = appPreferences.currency(summary.limit, currencyCode: budget.currencyCode,
                                                isEstimate: summary.limitIsApproximate)

        return VStack(spacing: DS.Spacing.lg) {
            // Icon
            ZStack {
                Circle()
                    .fill(Color(hex: summary.color))
                    .frame(width: 56, height: 56)

                Image(systemName: summary.icon)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            // El período que enseñan las cifras, en vez de «PEN» (UX 2.2 · L9-6): el detalle sigue el período elegido en
            // la lista, y abierto desde octubre de 2025 se leía como si fuera de hoy.
            VStack(spacing: DS.Spacing.xs) {
                Text(periodTitle)
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("budget_detail_period")

                // Lo que queda en grande, como la fila (L9-1); lo gastado en una línea gris.
                BudgetRemainingFigure(
                    limit: summary.limit,
                    spent: summary.spent,
                    currencyCode: budget.currencyCode,
                    daysRemaining: summary.daysRemaining,
                    alignment: .center,
                    labelFont: DS.Typography.subheadline,
                    amountFont: DS.Typography.largeTitle,
                    // «≈» con la misma regla que la fila (`rowApproximateMarks`): lo gastado y el límite por regla
                    // que salieron de una tasa aproximada, contra lo que queda.
                    isEstimate: BudgetsViewModel.rowApproximateMarks(
                        limit: summary.limit, spent: summary.spent,
                        approximateMagnitude: viewModel.spentApproximateMagnitudes[budget.persistentModelID] ?? 0,
                        limitApproximateMagnitude: summary.limitResult?.magnitudAproximada ?? 0
                    ).remaining
                )

                Text(L10n.UXL9.spentOfLimit(spentText, limitText))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // Lo lee `AdaptiveNavigationUITests` para comprobar que, al abrir otro presupuesto en la columna
                    // de detalle, el gastado es el del presupuesto nuevo.
                    .accessibilityIdentifier("budget_detail_spent")

                // Cómo se fija el límite y, si un ingreso fijo no llegó, cuánto bajó (lote 2 de 2.4).
                LimiteReglaNota(summary: summary, identificador: "budget_detail_rule_label",
                                font: DS.Typography.caption, alineacion: .center)
                    .multilineTextAlignment(.center)
            }

            // Progress bar
            // Barra y palabra del mismo estado (decisión 23 de 2.3), con el umbral de `BudgetStatusCounter`.
            let status = BudgetStatusCounter.classify(spent: summary.spent, limit: summary.limit)
            BudgetProgressBar(
                percentage: summary.percentage,
                color: summary.color,
                isExceeded: status == .overLimit
            )
            .padding(.horizontal, DS.Spacing.xl)

            BudgetStatusLabel(status: status, font: DS.Typography.label)

            // Porcentaje y los días que quedan (o «Cerrado» / «Aún no empieza»).
            HStack {
                Text(String(format: NSLocalizedString("budgets.spent.percent", comment: ""), String(format: "%.0f%%", summary.percentage)))
                    .font(DS.Typography.label)
                    .foregroundStyle(summary.status == .exceeded ? Color.overBudgetText : .secondary)

                Spacer()

                Text(dayLine(summary))
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("budget_detail_day_line")
            }
            .padding(.horizontal, DS.Spacing.sm)

            // El cupo del día (2.3), en tono neutro (decisión 23): una guía para llegar a fin de período, no un aviso.
            DailyAllowanceLine(summary: summary, font: DS.Typography.subheadline)
            // Su curva es la del mes de calendario: con «Mi mes» puesto no se enseña.
            if !viewModel.monthlyUsesPayCycle {
                PrediccionPresupuestoFila(
                    summary: summary, currencyCode: budget.currencyCode, detalle: true,
                    gastadoAproximado: viewModel.spentApproximateMagnitudes[budget.persistentModelID] ?? 0)
            }

            if budget.countsAllExpenses {
                BudgetCountsAllExpensesNote(font: DS.Typography.caption)
            }
        }
        .padding(DS.Spacing.xl)
        .solidCard(padding: 0, radius: DS.Panel.widgetRadius)
    }

    /// La fila de este presupuesto en la lista, que el ViewModel recalcula tras cada cambio de datos.
    private var listSummary: BudgetSummary? {
        viewModel.groupedBudgets.lazy.flatMap(\.budgets).first { $0.budget.persistentModelID == budget.persistentModelID }
    }

    private var listPeriodKey: String {
        "\(viewModel.selectedWeek.timeIntervalSince1970)|\(viewModel.selectedMonth.timeIntervalSince1970)|\(viewModel.selectedYear)|\(viewModel.monthlyUsesPayCycle)"
    }

    /// «octubre de 2026», «13 – 19 oct», «2026» o las fechas del único: el período de la lista.
    private var periodTitle: String {
        guard let type = BudgetPeriodType(rawValue: budget.periodType) else { return "" }
        return BudgetPeriodTitleLogic.title(
            periodType: type,
            week: viewModel.selectedWeek,
            month: viewModel.selectedMonth,
            year: viewModel.selectedYear,
            uniqueStart: budget.startDate,
            uniqueEnd: budget.endDate,
            payCycle: viewModel.monthlyUsesPayCycle,
            calendar: userConfiguredCalendar(),
            locale: AppLocale.current
        )
    }

    /// Los días que quedan, o «Cerrado» / «Aún no empieza». Lo que se puede gastar va en el cupo del día, debajo.
    private func dayLine(_ summary: BudgetSummary) -> String {
        L10n.UXL9.shortDays(summary.daysRemaining)
    }

    // MARK: - Info Section

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.sm) {
                InfoConMascota {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.thAccentText)
                        .accessibilityHidden(true)
                }
                Text(L10n.BudgetDetail.infoTitle)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
            }
            .padding(.leading, DS.Spacing.xs)

            VStack(spacing: DS.Spacing.none) {
                // Period
                detailRow(
                    icon: "calendar",
                    label: L10n.BudgetDetail.period,
                    value: periodDescription
                )

                SubsectionDivider()

                // Accounts
                detailRow(
                    icon: "creditcard",
                    label: L10n.BudgetDetail.accounts,
                    value: accountsDescription
                )

                SubsectionDivider()

                // Categories
                detailRow(
                    icon: "tag",
                    label: L10n.BudgetDetail.categories,
                    value: categoriesDescription
                )

                SubsectionDivider()

                // Subcategories
                detailRow(
                    icon: "tag.fill",
                    label: L10n.BudgetDetail.subcategories,
                    value: subcategoriesDescription
                )

                if let tagIDs = budget.resolvedTagIDs(), !tagIDs.isEmpty {
                    let resolved = allTags.filter { tagIDs.contains($0.id) }
                    if !resolved.isEmpty {
                        SubsectionDivider()

                        detailRow(
                            icon: "number",
                            label: L10n.BudgetDetail.tags,
                            value: resolved.map(\.name).joined(separator: ", ")
                        )
                    }
                }

                if let naturesString = budget.natures, !naturesString.isEmpty {
                    SubsectionDivider()

                    detailRow(
                        icon: "leaf",
                        label: L10n.BudgetDetail.needs,
                        value: needsDescription
                    )
                }
            }
            .panelCard()
        }
    }

    // MARK: - Status Section

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "gauge.medium")
                    .foregroundStyle(.thAccentText)
                    .accessibilityHidden(true)
                Text(L10n.BudgetDetail.statusTitle)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
            }
            .padding(.leading, DS.Spacing.xs)

            VStack(spacing: DS.Spacing.none) {
                // Active/Inactive
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: budget.isActive ? "checkmark.circle.fill" : "pause.circle.fill")
                        .font(DS.Typography.body)
                        .foregroundStyle(budget.isActive ? theme.accentText : DS.Semantic.warningForeground)
                        .frame(width: 24)
                        .accessibilityHidden(true)

                    Text(L10n.Budgets.state(isActive: budget.isActive))
                        .font(DS.Typography.label)
                        .foregroundStyle(.primary)

                    Spacer()
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.md)

                if budget.alertEnabled {
                    SubsectionDivider()

                    // Alert thresholds
                    AdaptiveRowStack(spacing: DS.Spacing.md) {
                        Image(systemName: "bell.fill")
                            .font(DS.Typography.body)
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                            .accessibilityHidden(true)

                        Text(L10n.BudgetDetail.alerts)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                    } trailing: {
                        // Con el interruptor general apagado no llega ningún aviso (UX 2.2 · L9-4): decirlo, en vez de
                        // enseñar los umbrales como si fueran a llegar.
                        if appPreferences.budgetAlertsEnabled {
                            Text(alertThresholdsDescription)
                                .font(DS.Typography.label)
                                .foregroundStyle(.primary)
                        } else {
                            Text(L10n.UXL9.alertsOffInNotifications)
                                .font(DS.Typography.label)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                                .accessibilityIdentifier("budget_detail_alerts_off")
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.md)
                }
            }
            .panelCard()
        }
    }

    // MARK: - Encouragement Note

    private var encouragementNote: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "heart.fill")
                .font(DS.Typography.body)
                .foregroundStyle(Color.hotPink)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                // Presupuesto pasado: cuánto y una salida (Jürgen, 14-nov), en vez de un consuelo sin dato.
                Text(String(
                    format: NSLocalizedString("budgets.exceeded.overByAdjust %@", comment: ""),
                    appPreferences.currency(
                        max((summary?.spent ?? 0) - (summary?.limit ?? budget.limitAmount), 0),
                        currencyCode: budget.currencyCode
                    )
                ))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("budget_detail_over_by")

                Button(NSLocalizedString("budgets.exceeded.adjustLimit", comment: "")) {
                    showEditor = true
                }
                .font(DS.Typography.caption.weight(.semibold))
                .accessibilityIdentifier("budget_detail_adjust_limit")
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                .fill(Color.hotPink.opacity(0.1))
        )
    }

    // MARK: - Detail Row

    private func detailRow(icon: String, label: String, value: String) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Image(systemName: icon)
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(label)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
        } trailing: {
            Text(value)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
    }

    // MARK: - Computed Descriptions

    private static let mediumDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        return f
    }()

    private var periodDescription: String {
        guard let periodType = BudgetPeriodType(rawValue: budget.periodType) else { return "" }
        if periodType == .unique, let start = budget.startDate, let end = budget.endDate {
            return "\(Self.mediumDateFormatter.string(from: start)) – \(Self.mediumDateFormatter.string(from: end))"
        }
        return periodType.localizedName
    }

    private var accountsDescription: String {
        // Display reader (scheduleBackfill: false) — hot path will auto-heal.
        guard let ids = budget.resolvedAccountIDs(), !ids.isEmpty else {
            return L10n.BudgetDetail.allAccounts
        }
        let resolved = allAccounts.filter { ids.contains($0.shortcutID) }
        return resolved.map(\.name).joined(separator: ", ")
    }

    private var categoriesDescription: String {
        guard let ids = budget.resolvedSubcategoryIDs(), !ids.isEmpty else {
            return L10n.BudgetDetail.allCategories
        }
        let resolved = allSubcategories.filter { ids.contains($0.shortcutID) }
        let uniqueNames = Array(Set(resolved.map { $0.safeCategory.name })).sorted()
        return uniqueNames.joined(separator: ", ")
    }

    private var subcategoriesDescription: String {
        guard let ids = budget.resolvedSubcategoryIDs(), !ids.isEmpty else {
            return L10n.BudgetDetail.allSubcategories
        }
        let resolved = allSubcategories.filter { ids.contains($0.shortcutID) }
        return resolved.map(\.name).joined(separator: ", ")
    }

    private var needsDescription: String {
        guard let naturesString = budget.natures else { return "" }
        return naturesString.split(separator: ",")
            .compactMap { SubcategoryNeed(rawValue: String($0).trimmingCharacters(in: .whitespaces)) }
            .map(\.displayName)
            .joined(separator: ", ")
    }

    private var alertThresholdsDescription: String {
        guard let thresholds = budget.alertThresholds, !thresholds.isEmpty else { return "" }
        return thresholds.split(separator: ",").map { "\($0)%" }.joined(separator: ", ")
    }

}

/// Resuelve el presupuesto de las gráficas por su id (`BudgetChartsNavigationID`).
private struct BudgetChartsDestination: View {
    let budgetID: PersistentIdentifier
    @Bindable var viewModel: BudgetsViewModel

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let budget = modelContext.model(for: budgetID) as? Budget {
            BudgetChartsView(budget: budget, viewModel: viewModel)
        } else {
            ContentUnavailableView(L10n.BudgetDetail.notFound, systemImage: "exclamationmark.triangle")
        }
    }
}

#Preview {
    NavigationStack {
        Text("Preview requires Budget instance")
    }
}

/// Recalcula el detalle cuando cambia la fila de la lista (un gasto nuevo, editado o borrado) o el día.
private struct BudgetDetailLiveRefresh: ViewModifier {
    let listSummary: BudgetSummary?
    let onRefresh: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: listSummary) { _, _ in onRefresh() }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in onRefresh() }
    }
}

/// La hoja del editor abierta desde «Ajustar a S/ X» (`.sheet(item:)`: el contenido sale del mismo valor).
private struct EditorDelAvisoID: Identifiable {
    let id = UUID()
    let prefill: BudgetEditorPrefill
}
