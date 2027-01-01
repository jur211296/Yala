//
//  CashFlowAddLineSheet.swift
//  Yala
//
//  Sheet for adding a new line to the cash flow plan.
//  3 flows: from expenses (subcategories), from scheduled payments, custom line.
//
//  S5 del replanteo (18-nov-2026): «Desde mis gastos» elige la subcategoría (la categoría sale de ella; una categoría
//  sin subcategorías se elige entera) y la línea nace con un límite FIJO sembrado con el método elegido, calculado como
//  el motor (`FlujoCrearPlanLogica.semilla`: meses completos anteriores, con signo). Antes guardaba el método y el
//  límite se movía solo cada mes, y la vista previa ignoraba el método elegido.
//

import SwiftUI
import SwiftData

struct CashFlowAddLineSheet: View {
    @Bindable var viewModel: CashFlowPlanViewModel
    let currencyCode: String
    var transactions: [TransactionItem] = []
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    @State private var isIncome: Bool = false
    /// El selector en pastilla de «Nuevo registro» (lienzo «Una sola Yala»), con solo gasto e ingreso.
    @State private var lineType: TransactionType = .expense

    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(filter: #Predicate<ScheduledPayment> { $0.isActive }) private var storedScheduledPayments: [ScheduledPayment]
    /// Sin el pago que espera su borrado con «Deshacer» (`ScheduledPaymentPendingDeletion`).
    private var scheduledPayments: [ScheduledPayment] { ScheduledPaymentPendingDeletion.shared.visible(storedScheduledPayments) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    // Type toggle: el de «Nuevo registro»
                    TransactionTypeSelectorView(
                        selectedType: $lineType,
                        availableTypes: [.expense, .income]
                    ) { type in
                        isIncome = type == .income
                    }
                    .padding(.horizontal, -DS.Spacing.lg)

                    // 3 flow options
                    VStack(spacing: DS.Spacing.none) {
                        // Flow 1: From expenses
                        NavigationLink {
                            CashFlowAddFromExpensesView(
                                viewModel: viewModel,
                                currencyCode: currencyCode,
                                transactions: transactions,
                                isIncome: isIncome,
                                categories: sortedCategories
                            )
                        } label: {
                            flowRow(
                                icon: "chart.bar.fill",
                                title: isIncome ? L10n.CashFlowPlan.addFromIncome : L10n.CashFlowPlan.addFromExpenses,
                                subtitle: isIncome
                                    ? L10n.UXL18.fromHistoryIncomeExample
                                    : L10n.UXL18.fromHistoryExpenseExample,
                                trailing: nil
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cashflow_add_from_expenses")

                        Divider().padding(.leading, DS.Spacing.xxl)

                        // Flow 2: From scheduled payment
                        let available = availableScheduledPayments
                        NavigationLink {
                            CashFlowAddFromScheduledView(
                                viewModel: viewModel,
                                currencyCode: currencyCode,
                                payments: available
                            )
                        } label: {
                            flowRow(
                                icon: "calendar.badge.clock",
                                title: L10n.CashFlowPlan.addFromScheduled,
                                subtitle: isIncome
                                    ? L10n.UXL18.fromScheduledIncomeExample
                                    : L10n.UXL18.fromScheduledExpenseExample,
                                trailing: available.isEmpty ? nil : "\(available.count)"
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, DS.Spacing.xxl)

                        // Flow 3: Custom line
                        NavigationLink {
                            CashFlowAddCustomLineView(
                                viewModel: viewModel,
                                currencyCode: currencyCode,
                                isIncome: isIncome
                            )
                        } label: {
                            flowRow(
                                icon: "pencil.line",
                                title: L10n.CashFlowPlan.addCustomLine,
                                subtitle: L10n.UXL18.customExample,
                                trailing: nil
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .solidCard()
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xxl)
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.CashFlowPlan.addLine)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
        .onAppear {
            isIncome = viewModel.addLineIsIncome
            lineType = viewModel.addLineIsIncome ? .income : .expense
        }
    }

    // MARK: - Flow Row

    private func flowRow(icon: String, title: String, subtitle: String, trailing: String?) -> some View {
        HStack(spacing: DS.Spacing.md) {
            // El icono de 40 de la app (lienzo «Una sola Yala»).
            Image(systemName: icon)
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .frame(width: 40, height: 40)
                .background(Circle().fill(theme.accent.opacity(0.14)))
                .accessibilityHidden(true)

            // L18-13: cada camino con un ejemplo en una línea, para saber cuál conviene.
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(title)
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            if let trailing {
                Text(trailing)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xxs)
                    .background(Capsule().fill(Color.secondary.opacity(0.1)))
            }

            Image(systemName: "chevron.right")
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
        .contentShape(Rectangle())
    }

    // MARK: - Computed

    private var sortedCategories: [Category] {
        let filtered = categories.filter { $0.isIncome == isIncome && $0.isVisible }
        if transactions.isEmpty { return filtered }
        let spending = categorySpending(for: filtered)
        return filtered.sorted { (spending[$0.persistentModelID] ?? 0) > (spending[$1.persistentModelID] ?? 0) }
    }

    private var availableScheduledPayments: [ScheduledPayment] {
        // Todos los pagos de cada línea, no solo el de la relación (una línea puede tener varios, encargo del 2026-11-20).
        let linkedIDs = Set((viewModel.plan?.lines ?? []).filter { !$0.isDeleted }.flatMap(\.scheduledPaymentIDs))
        return scheduledPayments.filter {
            !linkedIDs.contains($0.id)
                && CashFlowLineSideLogic.scheduledPaymentMatchesSide(transactionType: $0.transactionType, isIncome: isIncome)
        }
    }

    private func categorySpending(for cats: [Category]) -> [PersistentIdentifier: Double] {
        let calendar = Calendar.current
        let sixMonthsAgo = calendar.date(byAdding: .month, value: -6, to: .now) ?? .now
        var totals: [PersistentIdentifier: Double] = [:]
        for tx in transactions where tx.date >= sixMonthsAgo {
            guard let cat = tx.category, cat.isIncome == isIncome else { continue }
            totals[cat.persistentModelID, default: 0] += abs(tx.amount)
        }
        for key in totals.keys { totals[key] = (totals[key] ?? 0) / 6 }
        return totals
    }
}

// MARK: - Flow 1: From Expenses

struct CashFlowAddFromExpensesView: View {
    @Bindable var viewModel: CashFlowPlanViewModel
    let currencyCode: String
    let transactions: [TransactionItem]
    let isIncome: Bool
    let categories: [Category]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    /// El índice de movimientos del plan, armado una vez al aparecer: recorre todos los movimientos.
    @State private var index: TransactionIndex?
    /// «Mi parte» de los gastos con devoluciones, para «en 6 meses».
    @State private var refunds: GroupBridgeStatsAdjustment = .none
    @State private var selectedCategory: Category?
    @State private var selectedSubcategory: Subcategory?
    @State private var name: String = ""
    @State private var selectedMethod: EstimationMethod = .average6m

    private var isSaveDisabled: Bool {
        if name.isEmpty { return true }
        if let cat = selectedCategory, yaEnElPlan(cat, selectedSubcategory) { return true }
        return awaitsSubcategory
    }

    /// ¿Ya tiene línea en este lado del plan? Con el criterio del motor (`FlujoLineasSinDuplicar`): una línea por cosa.
    private func yaEnElPlan(_ categoria: Category, _ subcategoria: Subcategory?) -> Bool {
        FlujoLineasSinDuplicar.yaEnElPlan(
            categoria: categoria, subcategoria: subcategoria, esIngreso: isIncome, lineas: viewModel.plan?.lines ?? []
        )
    }

    /// Lo que va a la derecha de una fila que ya tiene línea: «En tu plan», en lugar del círculo para elegirla.
    private var enTuPlanTag: some View {
        Text(L10n.FlujoLineasSinDuplicar.enTuPlan)
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    /// Una categoría con subcategorías no lleva línea propia: falta elegir la subcategoría.
    private var awaitsSubcategory: Bool {
        guard let cat = selectedCategory else { return false }
        return !FlujoCrearPlanLogica.categoriaSinSubcategorias(cat) && selectedSubcategory == nil
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    if categories.isEmpty {
                        YalaEmptyState(
                            icon: "chart.bar",
                            title: L10n.CashFlowPlan.noCategories
                        )
                    } else {
                        categoryList
                        if awaitsSubcategory {
                            Text(L10n.FlujoCrearPlan.eligeSubcategoria)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("cashflow_add_pick_subcategory")
                        } else if selectedCategory != nil {
                            nameField
                            methodSelector
                            previewCard
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xl)
                .yalaSafeBottomPadding()
                .dismissKeyboardOnTap()
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(isIncome ? L10n.CashFlowPlan.addFromIncome : L10n.CashFlowPlan.addFromExpenses)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                YalaSaveButton(action: {
                    createLine()
                    dismiss()
                }, isDisabled: isSaveDisabled)
            }
        }
        .onAppear { buildIndex() }
    }

    private func buildIndex() {
        guard index == nil else { return }
        let adjustment = GroupBridgeStatsAdjustment.build(from: transactions, context: modelContext)
        refunds = adjustment.refundsOnly
        index = TransactionIndex(
            transactions: FlujoCrearPlanLogica.movimientosDelPlan(transactions),
            currencyCode: currencyCode.isEmpty ? "USD" : currencyCode,
            adjustment: adjustment,
            converter: CurrencyConverter.shared,
            calendar: .current
        )
    }

    private var categoryList: some View {
        VStack(spacing: DS.Spacing.none) {
            ForEach(categories, id: \.persistentModelID) { cat in
                let hasVisibleSubs = !(cat.subcategories ?? []).filter(\.isVisible).isEmpty
                let categoryInPlan = !hasVisibleSubs && yaEnElPlan(cat, nil)
                VStack(spacing: DS.Spacing.none) {
                    // Category row
                    Button {
                        if selectedCategory?.persistentModelID == cat.persistentModelID {
                            selectedCategory = nil
                            selectedSubcategory = nil
                        } else {
                            selectedCategory = cat
                            selectedSubcategory = nil
                            if !hasVisibleSubs, name.isEmpty { name = cat.name }
                        }
                    } label: {
                        HStack(spacing: DS.Spacing.md) {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: cat.colorHex))
                                    .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                                if let iconName = cat.iconName {
                                    Image(systemName: iconName)
                                        .font(.system(size: DS.Icon.sizeSmall, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                            }

                            Text(cat.name)
                                .font(DS.Typography.body)
                                .foregroundStyle(.primary)

                            Spacer()

                            // L18-13: el número dice qué es: lo de los 6 últimos meses, en la divisa del plan.
                            let total = sixMonthTotal(for: cat)
                            if total > 0 {
                                Text(L10n.UXL18.inSixMonths(appPreferences.currency(total, currencyCode: currencyCode)))
                                    .font(DS.Typography.caption)
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }

                            let isSelected = selectedCategory?.persistentModelID == cat.persistentModelID
                            if hasVisibleSubs {
                                Image(systemName: isSelected ? "chevron.down" : "chevron.right")
                                    .foregroundStyle(.secondary)
                                    .font(DS.Typography.caption)
                            } else if categoryInPlan {
                                enTuPlanTag
                            } else {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? theme.accentText : .secondary)
                            }
                        }
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.md)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(categoryInPlan)
                    .accessibilityValue(categoryInPlan ? L10n.FlujoLineasSinDuplicar.enTuPlan : "")
                    .accessibilityIdentifier("cashflow_add_category")

                    // Subcategories (expanded when parent selected)
                    if selectedCategory?.persistentModelID == cat.persistentModelID,
                       let subs = cat.subcategories?.filter({ $0.isVisible }).sorted(by: { $0.sortOrder < $1.sortOrder }),
                       !subs.isEmpty {
                        ForEach(subs, id: \.persistentModelID) { sub in
                            let subInPlan = yaEnElPlan(cat, sub)
                            Button {
                                if selectedSubcategory?.persistentModelID == sub.persistentModelID {
                                    selectedSubcategory = nil
                                    name = cat.name
                                } else {
                                    selectedSubcategory = sub
                                    name = sub.name
                                }
                            } label: {
                                HStack(spacing: DS.Spacing.md) {
                                    ZStack {
                                        Circle()
                                            .fill(Color(hex: sub.colorHex ?? cat.colorHex))
                                            .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                                        if let iconName = sub.iconName {
                                            Image(systemName: iconName)
                                                .font(.system(size: DS.Icon.sizeSmall, weight: .semibold))
                                                .foregroundStyle(.white)
                                        }
                                    }

                                    Text(sub.name)
                                        .font(DS.Typography.subheadline)
                                        .foregroundStyle(.primary)

                                    Spacer()

                                    if subInPlan {
                                        enTuPlanTag
                                    } else {
                                        Image(systemName: selectedSubcategory?.persistentModelID == sub.persistentModelID ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(selectedSubcategory?.persistentModelID == sub.persistentModelID ? theme.accentText : .secondary)
                                            .font(DS.Typography.caption)
                                    }
                                }
                                .padding(.leading, DS.Spacing.xxl)
                                .padding(.trailing, DS.Spacing.lg)
                                .padding(.vertical, DS.Spacing.sm)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(subInPlan)
                            .accessibilityValue(subInPlan ? L10n.FlujoLineasSinDuplicar.enTuPlan : "")
                            .accessibilityIdentifier("cashflow_add_subcategory")
                        }
                    }

                    if cat.persistentModelID != categories.last?.persistentModelID {
                        Divider().padding(.leading, DS.Spacing.xxl)
                    }
                }
            }
        }
        .solidCard()
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Text(L10n.CashFlowPlan.lineNameLabel)
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(L10n.CashFlowPlan.lineNameHint)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.tertiary)
            }
            TextField(L10n.CashFlowPlan.addLine, text: $name)
                .font(DS.Typography.body)
                .padding(DS.Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                        .fill(.thCard)
                )
        }
    }

    private var methodSelector: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.FlujoCrearPlan.calcularCon)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)

            HStack(spacing: DS.Spacing.sm) {
                ForEach([EstimationMethod.average6m, .average3m, .lastMonth], id: \.self) { method in
                    Button {
                        selectedMethod = method
                    } label: {
                        Text(method.displayName)
                            .font(DS.Typography.caption)
                            .padding(.horizontal, DS.Spacing.md)
                            .padding(.vertical, DS.Spacing.sm)
                            .background(
                                selectedMethod == method
                                    ? AnyShapeStyle(theme.accent.opacity(0.15))
                                    : AnyShapeStyle(Color.clear)
                            )
                            .foregroundStyle(selectedMethod == method ? theme.accentText : .secondary)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(selectedMethod == method ? theme.accent.opacity(0.3) : theme.secondaryText.opacity(DS.Opacity.subtle), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var previewCard: some View {
        let amount = computePreview()
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                Text(L10n.FlujoCrearPlan.limiteAlMes(esIngreso: isIncome))
                    .font(DS.Typography.body)
                    .foregroundStyle(.secondary)
            } trailing: {
                AmountText(
                    value: amount,
                    currencyCode: currencyCode,
                    font: DS.Typography.headline.weight(.semibold).monospacedDigit(),
                    tint: .color(Color.amountTint(isIncome: isIncome))
                )
                .accessibilityIdentifier("cashflow_add_limit_amount")
            }
            .padding(DS.Spacing.lg)
            .solidCard()
            // Límites móviles (19-nov-2026): el límite se recalcula cada mes con el método elegido.
            Text(L10n.FlujoDetalleLinea.limitesMoviles)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Helpers

    /// Lo que movió una categoría en los 6 últimos meses, en la divisa del plan (`CashFlowCalculator.resolvedAmount`):
    /// antes sumaba el importe de cada movimiento en su divisa y lo pintaba con el símbolo del plan.
    private func sixMonthTotal(for category: Category) -> Double {
        sixMonthTotal { $0.category?.persistentModelID == category.persistentModelID }
    }

    private func sixMonthTotal(matching matches: (TransactionItem) -> Bool) -> Double {
        let calendar = Calendar.current
        let sixMonthsAgo = calendar.date(byAdding: .month, value: -6, to: .now) ?? .now
        var total: Double = 0
        for tx in transactions where tx.date >= sixMonthsAgo && matches(tx) && !refunds.isSuppressed(tx) {
            total += refunds.magnitude(CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: refunds, converter: CurrencyConverter.shared
            ).value, of: tx)
        }
        return total
    }

    /// La cifra con que nace la línea: la del método elegido, como la calcula el motor.
    private func computePreview() -> Double {
        guard let index, !awaitsSubcategory else { return 0 }
        return FlujoCrearPlanLogica.semilla(
            metodo: selectedMethod,
            categoria: selectedSubcategory?.category ?? selectedCategory,
            subcategoria: selectedSubcategory,
            esIngreso: isIncome,
            indice: index
        )
    }

    /// La línea nace con el método elegido (límites móviles, 19-nov-2026; antes del cambio, el P4 la sembraba como
    /// monto fijo): se recalcula cada mes. Después se cambia con «Cambiar».
    private func createLine() {
        let maxOrder = (viewModel.plan?.lines ?? []).map(\.sortOrder).max() ?? 0
        let line = CashFlowLine(
            name: name,
            isIncome: isIncome,
            sortOrder: maxOrder + 1,
            estimationMethod: selectedMethod,
            manualAmount: selectedMethod == .manual ? computePreview() : nil,
            category: selectedSubcategory?.category ?? selectedCategory,
            subcategory: selectedSubcategory
        )
        viewModel.addLine(line)
    }
}

// MARK: - Flow 2: From Scheduled Payment

struct CashFlowAddFromScheduledView: View {
    @Bindable var viewModel: CashFlowPlanViewModel
    let currencyCode: String
    let payments: [ScheduledPayment]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    @State private var selectedPayment: ScheduledPayment?
    @State private var name: String = ""

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    if payments.isEmpty {
                        YalaEmptyState(
                            icon: "calendar.badge.clock",
                            title: L10n.CashFlowPlan.noScheduledPayments
                        )
                    } else {
                        paymentList
                        if selectedPayment != nil {
                            nameField
                            previewCard
                        }
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.xl)
                .yalaSafeBottomPadding()
                .dismissKeyboardOnTap()
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.CashFlowPlan.addFromScheduled)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                YalaSaveButton(action: {
                    createLine()
                    dismiss()
                }, isDisabled: name.isEmpty || selectedPayment == nil)
            }
        }
    }

    private var paymentList: some View {
        VStack(spacing: DS.Spacing.none) {
            ForEach(payments, id: \.persistentModelID) { payment in
                Button {
                    if selectedPayment?.persistentModelID == payment.persistentModelID {
                        selectedPayment = nil
                    } else {
                        selectedPayment = payment
                        if name.isEmpty { name = payment.name }
                    }
                } label: {
                    HStack(spacing: DS.Spacing.md) {
                        let iconName = payment.subcategory?.iconName ?? payment.subcategory?.category?.iconName ?? "calendar"
                        let colorHex = payment.subcategory?.colorHex ?? payment.subcategory?.category?.colorHex ?? AppConstants.defaultColorHex
                        ZStack {
                            Circle()
                                .fill(Color(hex: colorHex))
                                .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                            Image(systemName: iconName)
                                .font(.system(size: DS.Icon.sizeSmall, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                            Text(payment.name)
                                .font(DS.Typography.body)
                                .foregroundStyle(.primary)
                            // La misma regla que la lista de pagos: decía «Monthly» (el valor guardado, en inglés)
                            // en cualquier idioma, también a un pago de una sola vez.
                            Text(ScheduledPaymentDetailLogic.frequencyText(
                                isRecurring: payment.isRecurring,
                                recurrenceType: payment.recurrenceType,
                                interval: payment.recurrenceInterval
                            ))
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.tertiary)
                        }

                        Spacer()

                        let converted = ScheduledPaymentAmountConversion.magnitude(
                            of: payment, in: currencyCode, converter: CurrencyConverter.shared
                        )
                        AmountText(
                            value: converted.amount,
                            currencyCode: currencyCode,
                            font: DS.Typography.amountSmall.monospacedDigit(),
                            tint: .secondary,
                            isEstimate: payment.isVariableAmount || converted.isApproximate
                        )

                        Image(systemName: selectedPayment?.persistentModelID == payment.persistentModelID ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selectedPayment?.persistentModelID == payment.persistentModelID ? theme.accentText : .secondary)
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.md)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if payment.persistentModelID != payments.last?.persistentModelID {
                    Divider().padding(.leading, DS.Spacing.xxl)
                }
            }
        }
        .solidCard()
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.CashFlowPlan.lineNameLabel)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            TextField(L10n.CashFlowPlan.addLine, text: $name)
                .font(DS.Typography.body)
                .padding(DS.Spacing.md)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                        .fill(.thCard)
                )
        }
    }

    private var previewCard: some View {
        // El mismo importe que la fila del pago: convertido a la divisa del plan. Antes pintaba
        // `abs(payment.amount)` con el símbolo del plan, así que 100 USD salían como «S/ 100».
        let converted = selectedPayment.map {
            ScheduledPaymentAmountConversion.magnitude(of: $0, in: currencyCode, converter: CurrencyConverter.shared)
        }
        return AdaptiveRowStack {
            Text(L10n.CashFlowPlan.plan)
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
        } trailing: {
            AmountText(
                value: converted?.amount ?? 0,
                currencyCode: currencyCode,
                font: DS.Typography.headline.weight(.semibold).monospacedDigit(),
                isEstimate: (selectedPayment?.isVariableAmount ?? false) || (converted?.isApproximate ?? false)
            )
        }
        .padding(DS.Spacing.lg)
        .solidCard()
    }

    private func createLine() {
        guard let payment = selectedPayment else { return }
        let maxOrder = (viewModel.plan?.lines ?? []).map(\.sortOrder).max() ?? 0
        let line = CashFlowLine(
            name: name,
            isIncome: payment.transactionType == "income",
            sortOrder: maxOrder + 1,
            estimationMethod: .scheduled,
            category: payment.subcategory?.category,
            subcategory: payment.subcategory,
            scheduledPayment: payment
        )
        viewModel.addLine(line)
    }
}

// MARK: - Flow 3: Custom Line

struct CashFlowAddCustomLineView: View {
    @Bindable var viewModel: CashFlowPlanViewModel
    let currencyCode: String
    let isIncome: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var amountText: String = ""

    var body: some View {
        ZStack {
            VStack(spacing: DS.Spacing.xl) {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(L10n.CashFlowPlan.lineNameLabel)
                        .font(DS.Typography.label)
                        .foregroundStyle(.secondary)
                    TextField(L10n.CashFlowPlan.addLine, text: $name)
                        .font(DS.Typography.body)
                        .padding(DS.Spacing.md)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                                .fill(.thCard)
                        )
                }

                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(L10n.CashFlowPlan.overrideAmount)
                        .font(DS.Typography.label)
                        .foregroundStyle(.secondary)
                    TextField("0", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(DS.Typography.title)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .padding(DS.Spacing.lg)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                                .fill(.thCard)
                        )
                }

                Spacer()
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.xl)
            .dismissKeyboardOnTap()
        }
        .yalaScreenBackground(.subtle)
        .navigationTitle(L10n.CashFlowPlan.addCustomLine)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                YalaSaveButton(action: {
                    createLine()
                    dismiss()
                }, isDisabled: name.isEmpty || amountText.isEmpty)
            }
        }
    }

    private func createLine() {
        let maxOrder = (viewModel.plan?.lines ?? []).map(\.sortOrder).max() ?? 0
        let amount = AmountInputHelper.parseDecimal(amountText)
        let line = CashFlowLine(
            name: name,
            isIncome: isIncome,
            sortOrder: maxOrder + 1,
            estimationMethod: .manual,
            manualAmount: amount
        )
        viewModel.addLine(line)
    }
}
