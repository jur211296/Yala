//
//  BudgetEditorView.swift
//  Yala
//
//  Budget editor sheet for creating and editing budgets
//

import SwiftData
import SwiftUI

struct BudgetEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var scaledAmountSize: CGFloat = 28 // A11Y-DT: @ScaledMetric
    @Environment(SessionState.self) private var sessionState
    @Environment(EntityDeletionService.self) private var deletionService

    @State private var viewModel = BudgetEditorViewModel()

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.openURL) private var openURL

    let budget: Budget?
    /// El tipo con el que se abre un presupuesto NUEVO: el de la pestaña que se estaba mirando (UX 2.2 · L9-3). Antes el +
    /// abría siempre en Mensual, también desde Anual o Único.
    var initialPeriodType: BudgetPeriodType? = nil
    /// Lo respondido en el asistente antes de tocar «Usar formulario» (encargo del 17-nov). Con él, el formulario
    /// arranca relleno y la X o el gesto de bajar preguntan antes de tirarlo.
    var prefill: BudgetEditorPrefill? = nil
    @State private var showDiscardPrefill = false
    /// El límite con el que se abre un presupuesto QUE YA EXISTE: el que propone «Ajusta el límite a lo real» en la hoja
    /// de Salud financiera (Jürgen, 21-nov). Solo se escribe en el campo: nada se guarda hasta tocar Guardar.
    var proposedLimit: Double? = nil

    // Error state
    @State private var showSaveError = false

    // Basic Info
    @State private var name: String = ""
    @State private var limitAmount: String = ""
    @State private var currencyCode: String = ""
    /// La moneda ya no sigue a las cuentas: se eligió a mano, o es la guardada de un presupuesto que ya existe.
    @State private var currencyIsChosen = false
    @State private var limitInCurrency = LimiteEnMoneda()
    @State private var showCurrencySelector = false

    // Period
    @State private var selectedPeriodType: BudgetPeriodType = .monthly
    @State private var startDate: Date = Date.now
    @State private var endDate: Date = Date.now

    // Active status
    @State private var isActive: Bool = true
    /// El muro del plan al encender «Activo» con el límite gratis lleno (lote 04 de mejoras necesarias 2.3).
    @State private var showPlanLimitSheet = false

    // Alert notifications
    @State private var alertEnabled: Bool = false
    @State private var selectedThresholds: Set<Int> = []

    // Filters - Using PersistentIdentifier for consistency with RecordsFiltersView
    @State private var selectedAccounts: Set<PersistentIdentifier> = []
    @State private var selectedSubcategories: Set<PersistentIdentifier> = []
    @State private var selectedTags: Set<PersistentIdentifier> = []
    @State private var selectedNeeds: Set<SubcategoryNeed> = []
    @State private var includeSharedExpenses: Bool = true

    // Cómo se fija el límite (Presupuestos y avisos con IA 2.4, lote 2). Solo en mensuales.
    @State private var limitRule: LimiteDelPresupuesto.Regla = .fijo
    @State private var limitRulePercentText: String = "20"
    /// Lo que daría la regla con lo que hay en el formulario (`BudgetEditorViewModel.vistaPreviaDelLimite`).
    @State private var limitPreview: LimiteDelPresupuesto.Resultado?
    /// «Contar mi parte de los gastos de grupo» solo sale con algún grupo (UX 2.2 · L9-13).
    @State private var hasGroups = false

    // Widget (UX 2.2 · L9-12)
    @State private var showInWidget = false

    // Sheet states
    @State private var showCategoriesSheet = false
    /// Ancho útil de «¿Qué gastos cuenta?», para que ningún chip se salga de la tarjeta.
    @State private var whatCountsWidth: CGFloat?
    @State private var showDeleteConfirmation = false
    /// El nombre del presupuesto, copiado al tocar «Eliminar». El título de la alerta se vuelve a evaluar al cerrarse,
    /// con el presupuesto ya borrado y el editor aún presentado: leerlo ahí aborta en iOS 27.x (card 1w89).
    @State private var deleteDialogBudgetName = ""
    @State private var showCustomThreshold = false
    @State private var customThresholdText: String = ""

    // Focus state
    @FocusState private var isNameFieldFocused: Bool
    @FocusState private var isAmountFieldFocused: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?

    // Guards the account→currency derivation so it only runs on real user
    // interaction, never while loadBudgetData() populates selectedAccounts.
    @State private var didLoadInitialData = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                    // Sin banner «¿Qué es un presupuesto?» (UX 2.2 · L5-6, opción A): Planificación ya lo explica y el
                    // editor trae sus propias ayudas por sección; con los dos, la misma idea salía dos veces y el
                    // formulario bajaba.

                    // Basic Information Section
                    basicInfoSection

                    // ¿Cómo se fija el límite? (lote 2 de 2.4): un monto fijo, según lo que ganas o según lo que gastas.
                    if selectedPeriodType == .monthly {
                        limitRuleSection
                    }

                    // Qué gastos cuenta, bajo el límite (UX 2.2 · L9-2): es lo que más cambia el número, y estaba al final.
                    whatCountsSection

                    // Period Section
                    periodSection

                    // Date Range (only for unique budgets)
                    if selectedPeriodType == .unique {
                        dateRangeSection
                    }

                    // Active Toggle
                    activeToggle

                    // Mostrar en el widget (UX 2.2 · L9-12). Solo activos: el Panel no enseña los inactivos.
                    if isActive {
                        showInWidgetToggle
                    }

                    // Alert Notifications Section
                    alertsSection

                    // Filters Section with always-visible info banner
                    budgetFilterBanner
                    filtersSection

                    // Shared expenses toggle (solo con grupos: UX 2.2 · L9-13). Apagado se enseña igual: sigue
                    // excluyendo movimientos de grupo y tiene que poder verse.
                    if hasGroups || !includeSharedExpenses {
                        sharedExpensesToggle
                    }

                    // Delete Button (only for existing budgets)
                    if budget != nil {
                        deleteSection
                    }
                }
                .padding(.vertical, DS.Spacing.xxl)
                .dismissKeyboardOnTap()
            }
            .scrollViewGlassEdges()
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            // Nombra el presupuesto y dice que los gastos se quedan (UX 2.2 · L9-14).
            .alert(
                L10n.UXL9.deleteTitle(deleteDialogBudgetName),
                isPresented: $showDeleteConfirmation
            ) {
                Button(NSLocalizedString("action.cancel", comment: ""), role: .cancel) {}
                Button(NSLocalizedString("action.delete", comment: ""), role: .destructive) {
                    deleteBudget()
                }
            } message: {
                Text(NSLocalizedString("budgets.delete.confirm.message", comment: ""))
            }
            .navigationTitle(
                budget == nil
                    ? NSLocalizedString("budgets.new", comment: "")
                    : NSLocalizedString("budgets.edit", comment: "")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        if prefill != nil { showDiscardPrefill = true } else { dismiss() }
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    YalaSaveButton(action: saveBudget, isDisabled: !canSave)
                }
            }
            .sheet(isPresented: $showCategoriesSheet) {
                categoriesSheetView
            }
            .hojaDeMonedaDelPresupuesto($showCurrencySelector, moneda: currencyCode) { code in
                currencyIsChosen = true
                changeCurrency(to: code)
            }
            .proUpgradeSheet(isPresented: $showPlanLimitSheet, feature: .budgets, context: .limitReached)
            .onChange(of: showCategoriesSheet) { _, isPresenting in
                if isPresenting { dismissKeyboard() }
            }
            .onAppear {
                viewModel.setContext(modelContext, deletionService: deletionService)
                loadBudgetData()
                hasGroups = countVisibleGroups() > 0
                // Enable the account→currency derivation only after the load-induced
                // selectedAccounts change has been delivered, so it never runs during load.
                Task { @MainActor in
                    didLoadInitialData = true
                }
                // Auto-focus name field for new budgets (con lo respondido en el asistente, el nombre ya viene)
                if budget == nil, prefill == nil {
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        isNameFieldFocused = true
                    }
                }
            }
            .onChange(of: selectedAccounts) { _, newAccounts in
                // Skip the initial population from loadBudgetData() so an
                // existing budget's persisted currency is never overwritten.
                guard didLoadInitialData else { return }
                updateCurrencyFromAccounts(newAccounts)
            }
            .modifier(BudgetAlertNotificationPrimer(alertEnabled: alertEnabled, isLoaded: didLoadInitialData))
            .modifier(BudgetPrefillDiscardPresentation(isActive: prefill != nil, isPresented: $showDiscardPrefill) {
                dismiss()
            })
            .onChange(of: viewModel.showSaveError) { _, new in if new { showSaveError = true } }
            .alert(
                L10n.Common.error,
                isPresented: $showSaveError,
                actions: {
                    Button(L10n.Common.understood, role: .cancel) { viewModel.dismissSaveError() }
                },
                message: {
                    Text(L10n.Common.saveError)
                }
            )
        }
    }

    // MARK: - Basic Information Section

    private var basicInfoSection: some View {
        SectionBox(title: NSLocalizedString("budgets.editor.basic.info", comment: "")) {
            VStack(spacing: DS.Spacing.none) {
                // Name Field
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "textformat")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField(
                        NSLocalizedString("budgets.editor.name.placeholder", comment: ""),
                        text: $name
                    )
                    .textContentType(.name)
                    .focused($isNameFieldFocused)
                    .accessibilityIdentifier("budget_name_field")
                }
                .padding()

                SubsectionDivider()

                // Amount Field (Large and prominent like AccountFormView)
                HStack {
                    MonedaDelPresupuestoCapsula(moneda: currencyCode, identifierPrefix: "budget_editor") {
                        dismissKeyboard()
                        showCurrencySelector = true
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: DS.Spacing.xs) {
                        // El importe lleva rótulo (UX 2.2 · L9-2): sin él no se sabía que era el límite.
                        Text("\(followsLimitRule ? L10n.PresupuestosIALimite.montoRespaldo : L10n.UXL9.limitLabel) · \(currencyCode)")
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $limitAmount, selection: $amountSelection.onlyWhenRequested)
                            .accessibilityIdentifier("budget_amount_field")
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: scaledAmountSize, weight: .bold))
                            .focused($isAmountFieldFocused)
                            .onChange(of: isAmountFieldFocused) { _, isFocused in
                                if isFocused && (limitAmount == "0" || limitAmount == "0.00" || limitAmount == "0,00") {
                                    limitAmount = ""
                                }
                                if !isFocused { amountSelection = nil }
                                if !isFocused && !limitAmount.isEmpty {
                                    let amount = AmountInputHelper.parseDecimal(limitAmount)
                                    limitAmount = AmountInputHelper.formatWithGrouping(amount)
                                }
                            }
                            .onChange(of: limitAmount) { _, newValue in
                                // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                                guard let reformatted = AmountInputHelper.reformatKeepingCaret(
                                    newValue, selection: amountSelection) else { return }
                                limitAmount = reformatted.text
                            }
                    }
                }
                .padding()
            }
        }
    }

    // MARK: - ¿Cómo se fija el límite? (lote 2 de 2.4)

    /// La regla cuenta solo en un mensual; en los demás el editor no la ofrece y se guarda «fijo».
    private var followsLimitRule: Bool { selectedPeriodType == .monthly && limitRule != .fijo }

    /// El porcentaje escrito, de 1 a 100. `nil` si no se entiende o se sale.
    private var parsedLimitRulePercent: Double? {
        let text = limitRulePercentText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(text), value >= 1, value <= 100 else { return nil }
        return value
    }

    static func percentText(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// Lo que cambia la vista previa: la regla y todo lo que decide qué gastos cuenta.
    private struct LimitPreviewKey: Hashable {
        let rule: LimiteDelPresupuesto.Regla
        let percent: Double
        let amount: Double
        let currency: String
        let accounts: Set<PersistentIdentifier>
        let subcategories: Set<PersistentIdentifier>
        let tags: Set<PersistentIdentifier>
        let needs: Set<SubcategoryNeed>
        let shared: Bool
    }

    private var limitPreviewKey: LimitPreviewKey {
        LimitPreviewKey(rule: limitRule, percent: parsedLimitRulePercent ?? 0,
                        amount: AmountInputHelper.parseDecimal(limitAmount), currency: currencyCode,
                        accounts: selectedAccounts, subcategories: selectedSubcategories, tags: selectedTags,
                        needs: selectedNeeds, shared: includeSharedExpenses)
    }

    private var limitRuleSection: some View {
        SectionBox(title: L10n.PresupuestosIALimite.seccion) {
            limitRuleRow(.fijo, title: L10n.PresupuestosIALimite.fijo,
                         detail: L10n.PresupuestosIALimite.fijoDetalle(formattedRuleAmount(
                             AmountInputHelper.parseDecimal(limitAmount))), key: "fixed")
            SubsectionDivider()
            limitRuleRow(.segunIngresos, title: L10n.PresupuestosIALimite.segunIngresos, detail: incomeRuleDetail,
                         key: "income")
            if limitRule == .segunIngresos {
                SubsectionDivider()
                limitRulePercentRow
                if let preview = limitPreview, preview.siguioLaRegla, let ingresos = preview.ingresosDelMes {
                    SubsectionDivider()
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.PresupuestosIALimite.ingresosDe(L10n.PresupuestosIALimite.nombreDelMes(.now)))
                            .font(DS.Typography.body)
                        Spacer(minLength: DS.Spacing.sm)
                        Text(appPreferences.currency(ingresos, currencyCode: currencyCode, isEstimate:
                            ApproximateMarkThreshold.marks(approximate: preview.ingresosAproximados, total: ingresos)))
                            .font(DS.Typography.body)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("budget_limit_rule_income_detail")
                    }
                    .padding()
                }
            }
            SubsectionDivider()
            limitRuleRow(.segunGasto, title: L10n.PresupuestosIALimite.segunGasto, detail: spendingRuleDetail,
                         key: "spending")
            if let footer = limitRuleFooter {
                Text(footer)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal)
                    .padding(.bottom)
                    .accessibilityIdentifier("budget_limit_rule_footer")
            }
        }
        .task(id: limitPreviewKey) { refreshLimitPreview() }
    }

    private func limitRuleRow(_ rule: LimiteDelPresupuesto.Regla, title: String, detail: String, key: String) -> some View {
        let isSelected = limitRule == rule
        return Button {
            limitRule = rule
            DS.Haptic.selection()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.md) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? AnyShapeStyle(ThemeColor.thAccentText) : AnyShapeStyle(Color.secondary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(title)
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: DS.Spacing.none)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? "1" : "0")
        .accessibilityIdentifier("budget_limit_rule_\(key)")
    }

    private var limitRulePercentRow: some View {
        HStack {
            Text(L10n.PresupuestosIALimite.porcentaje)
                .font(DS.Typography.body)
            Spacer(minLength: DS.Spacing.sm)
            TextField(L10n.PresupuestosIALimite.porcentaje, text: $limitRulePercentText, prompt: Text(verbatim: "20"))
                .labelsHidden()
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .font(DS.Typography.body)
                .frame(maxWidth: 80)
                .accessibilityIdentifier("budget_limit_rule_percent_field")
            Text(verbatim: "%")
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .padding()
    }

    private func formattedRuleAmount(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: currencyCode)
    }

    /// «20 % de tus ingresos → S/ 1,050.00 en diciembre», o la regla sin cifra si aún no hay datos.
    private var incomeRuleDetail: String {
        if let preview = limitPreview, preview.reglaElegida == .segunIngresos, preview.siguioLaRegla {
            return L10n.PresupuestosIALimite.segunIngresosDetalle(
                porcentaje: L10n.PresupuestosIALimite.porcentajeTexto(parsedLimitRulePercent ?? 0),
                monto: appPreferences.currency(preview.limite, currencyCode: currencyCode, isEstimate:
                    ApproximateMarkThreshold.marks(approximate: preview.magnitudAproximada, total: preview.limite)),
                mes: L10n.PresupuestosIALimite.nombreDelMes(.now)
            )
        }
        return L10n.PresupuestosIALimite.segunIngresosDetalleVacio
    }

    private var spendingRuleDetail: String {
        if let preview = limitPreview, preview.reglaElegida == .segunGasto, preview.siguioLaRegla {
            return L10n.PresupuestosIALimite.segunGastoDetalle(appPreferences.currency(
                preview.limite, currencyCode: currencyCode,
                isEstimate: ApproximateMarkThreshold.marks(approximate: preview.magnitudAproximada, total: preview.limite)))
        }
        return L10n.PresupuestosIALimite.segunGastoDetalleVacio
    }

    /// Cómo se recalcula, o por qué aún usa el monto escrito. Con monto fijo, nada.
    private var limitRuleFooter: String? {
        let amount = formattedRuleAmount(AmountInputHelper.parseDecimal(limitAmount))
        switch limitRule {
        case .fijo:
            return nil
        case .segunIngresos:
            if let preview = limitPreview, preview.notas.contains(.sinIngresos) {
                return L10n.PresupuestosIALimite.ingresosSinDatos(amount)
            }
            return L10n.PresupuestosIALimite.ingresosPie
        case .segunGasto:
            guard let preview = limitPreview else { return L10n.PresupuestosIALimite.gastoPie }
            if preview.notas.contains(.sinHistoria) { return L10n.PresupuestosIALimite.gastoSinDatos(amount) }
            if preview.notas.contains(where: { if case .provisional = $0 { return true } else { return false } }) {
                return L10n.PresupuestosIALimite.gastoProvisional
            }
            return L10n.PresupuestosIALimite.gastoPie
        }
    }

    /// La vista previa con lo que hay en el formulario. Con «fijo» no hay nada que calcular. Para «según lo que ganas»
    /// se calcula con el porcentaje escrito; las otras dos reglas, aparte, para que cada fila diga su cifra.
    private func refreshLimitPreview() {
        guard limitRule != .fijo else {
            limitPreview = nil
            return
        }
        limitPreview = viewModel.vistaPreviaDelLimite(
            regla: limitRule,
            porcentaje: parsedLimitRulePercent ?? 0,
            limiteFijo: AmountInputHelper.parseDecimal(limitAmount),
            currencyCode: currencyCode,
            selectedAccounts: selectedAccounts,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            includeSharedExpenses: includeSharedExpenses
        )
    }

    // MARK: - Period Section

    private var periodSection: some View {
        SectionBox(title: NSLocalizedString("budgets.editor.period.type", comment: "")) {
            Picker(NSLocalizedString("budgets.editor.period.type", comment: ""), selection: $selectedPeriodType) {
                Text(NSLocalizedString("budgets.period.weekly", comment: "")).tag(BudgetPeriodType.weekly)
                Text(NSLocalizedString("budgets.period.monthly", comment: "")).tag(BudgetPeriodType.monthly)
                Text(NSLocalizedString("budgets.period.yearly", comment: "")).tag(BudgetPeriodType.yearly)
                Text(NSLocalizedString("budgets.period.unique", comment: "")).tag(BudgetPeriodType.unique)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("budget_editor_period_picker")
            .padding(.horizontal)
            .padding(.top)

            // Qué hace cada tipo, sin tocarlo (UX 2.2 · L9-3): «Único» solo se descubría al elegirlo.
            Text(L10n.UXL9.typeHint(selectedPeriodType))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.top, DS.Spacing.sm)
                .padding(.bottom)
                .accessibilityIdentifier("budget_period_type_hint")
        }
    }

    // MARK: - Date Range Section

    private var dateRangeSection: some View {
        SectionBox(title: NSLocalizedString("budgets.editor.date.range", comment: "")) {
            VStack(spacing: DS.Spacing.none) {
                // Start Date
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "calendar")
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .frame(width: 24)
                        .accessibilityHidden(true)

                    Text(NSLocalizedString("budgets.editor.start.date", comment: ""))
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)

                    Spacer()

                    DateFieldButton(
                        date: $startDate,
                        title: NSLocalizedString("budgets.editor.start.date", comment: "")
                    )
                }
                .padding()

                SubsectionDivider()

                // End Date
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "calendar")
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .frame(width: 24)
                        .accessibilityHidden(true)

                    Text(NSLocalizedString("budgets.editor.end.date", comment: ""))
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)

                    Spacer()

                    DateFieldButton(
                        date: $endDate,
                        minDate: startDate,
                        title: NSLocalizedString("budgets.editor.end.date", comment: "")
                    )
                }
                .padding()
            }
        }
    }

    // MARK: - Active Toggle

    private var activeToggle: some View {
        Toggle(isOn: $isActive) {
            Text(L10n.Budgets.state(isActive: true))
                .font(DS.Typography.body)
        }
        .accessibilityIdentifier("budget_active_toggle")
        // Reactivar suma un activo: con el límite gratis lleno, el interruptor vuelve y sale el muro del plan, donde la
        // persona elige pasar a Pro (o cierra y desactiva otro).
        .onChange(of: isActive) { _, nowActive in guardActivationAgainstPlanLimit(nowActive) }
    }

    private func guardActivationAgainstPlanLimit(_ nowActive: Bool) {
        guard nowActive, viewModel.activationExceedsPlanLimit(existing: budget, isActive: true) else { return }
        isActive = false
        showPlanLimitSheet = true
    }

    // MARK: - Show in Widget (UX 2.2 · L9-12)

    private var showInWidgetToggle: some View {
        Toggle(isOn: $showInWidget) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.UXL9.showInWidget)
                    .font(DS.Typography.body)
                Text(L10n.UXL9.showInWidgetHint)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("budget_show_in_widget_toggle")
    }

    // MARK: - What Counts (UX 2.2 · L9-2)

    /// «Todos mis gastos» relleno por defecto, «Elegir categorías» al lado. Elegir abre el selector de siempre, que baja a
    /// subcategorías. El resto de filtros (cuentas, etiquetas, naturaleza) sigue abajo.
    private var whatCountsSection: some View {
        SectionBox(title: L10n.UXL9.whatCountsTitle) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                FlowLayout(spacing: DS.Spacing.sm) {
                    whatCountsChip(
                        L10n.UXL9.allExpensesChip,
                        icon: "tray.full",
                        isSelected: selectedSubcategories.isEmpty,
                        identifier: "budget_what_counts_all"
                    ) {
                        selectedSubcategories = []
                    }
                    whatCountsChip(
                        selectedSubcategories.isEmpty ? L10n.UXL9.chooseCategories : whatCountsChipParts.nombre,
                        count: selectedSubcategories.isEmpty ? nil : whatCountsChipParts.mas,
                        icon: "tag",
                        isSelected: !selectedSubcategories.isEmpty,
                        identifier: "budget_what_counts_choose"
                    ) {
                        showCategoriesSheet = true
                    }
                }
                Text(selectedSubcategories.isEmpty ? L10n.UXL9.whatCountsAllHint : L10n.UXL9.whatCountsSomeHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { whatCountsWidth = $0 }
            .padding()
        }
    }

    /// Lo elegido va relleno de color, no solo con contorno (criterios UX/UI permanentes de Jürgen).
    private func whatCountsChip(
        _ title: String,
        count: String? = nil,
        icon: String,
        isSelected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: icon)
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Text(title)
                    .font(DS.Typography.subheadline)
                    .lineLimit(1)
                if let count {
                    Text(count)
                        .font(DS.Typography.subheadline)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundStyle(isSelected ? theme.onAccent : .primary)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(Capsule().fill(isSelected ? theme.accent : Color.clear))
            .glassEffect(isSelected ? .clear : .regular.interactive(), in: .capsule)
            // La fila de chips coloca cada uno a su ancho ideal: sin este tope, con el texto grande el chip se sale
            // de la tarjeta y se pierde el «+N». Con el tope, se acorta el nombre.
            .frame(maxWidth: whatCountsWidth)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: - Shared Expenses Toggle

    private var sharedExpensesToggle: some View {
        Toggle(isOn: $includeSharedExpenses) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.Budgets.includeSharedExpenses)
                    .font(DS.Typography.body)
                Text(L10n.Budgets.includeSharedExpensesHint)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Alerts Section

    private var alertsSection: some View {
        SectionBox(title: L10n.Budgets.alertsTitle) {
            VStack(spacing: DS.Spacing.none) {
                // Toggle
                Toggle(isOn: $alertEnabled) {
                    HStack {
                        Image(systemName: "bell.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(L10n.Budgets.alertsEnable)
                    }
                }
                .accessibilityIdentifier("budget_alert_toggle")
                .padding()

                // Con el general apagado no llega nada (UX 2.2 · L9-4): se dice y se arregla aquí mismo, sin ir a Perfil.
                if !appPreferences.budgetAlertsEnabled {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        HStack(alignment: .top, spacing: DS.Spacing.xs) {
                            Image(systemName: "bell.slash")
                                .font(DS.Typography.caption)
                                .accessibilityHidden(true)
                            Text(L10n.UXL9.alertsOffHint)
                                .font(DS.Typography.caption)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(.secondary)

                        Button {
                            activateGlobalBudgetAlerts()
                        } label: {
                            Text(L10n.UXL9.activateAlerts)
                                .font(DS.Typography.labelSmall)
                                .foregroundStyle(.thOnAccent)
                                .padding(.horizontal, DS.Spacing.md)
                                .padding(.vertical, DS.Spacing.sm)
                                .background(Capsule().fill(theme.accent))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("budget_alerts_activate_global")
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.md)
                }

                if alertEnabled {
                    SubsectionDivider()

                    // Threshold chips
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text(L10n.Budgets.alertsThresholds)
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.top, DS.Spacing.sm)

                        FlowLayout(spacing: DS.Spacing.sm) {
                            ForEach(allThresholds, id: \.self) { threshold in
                                thresholdChip(threshold)
                            }

                            // Custom threshold toggle
                            Button {
                                showCustomThreshold.toggle()
                                if !showCustomThreshold {
                                    customThresholdText = ""
                                }
                            } label: {
                                HStack(spacing: DS.Spacing.xs) {
                                    Image(systemName: "plus")
                                        .font(DS.Typography.captionSmall)
                                    Text(NSLocalizedString("budgets.alerts.custom", comment: ""))
                                        .font(DS.Typography.subheadline)
                                }
                                .foregroundStyle(showCustomThreshold ? theme.onAccent : .primary)
                                .padding(.horizontal, DS.Spacing.md)
                                .padding(.vertical, DS.Spacing.sm)
                                .background(
                                    Capsule()
                                        .fill(showCustomThreshold ? theme.accent : Color.clear)
                                )
                                .glassEffect(showCustomThreshold ? .clear : .regular.interactive(), in: .capsule)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, DS.Spacing.lg)

                        // Custom threshold input
                        if showCustomThreshold {
                            HStack(spacing: DS.Spacing.sm) {
                                TextField(L10n.Budgets.thresholdPlaceholder, text: $customThresholdText)
                                    .keyboardType(.numberPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)

                                Text("%")
                                    .font(DS.Typography.subheadline)
                                    .foregroundStyle(.secondary)

                                Button {
                                    if let value = Int(customThresholdText),
                                       value >= 1, value <= 100 {
                                        selectedThresholds.insert(value)
                                        customThresholdText = ""
                                        showCustomThreshold = false
                                    }
                                } label: {
                                    Text(NSLocalizedString("budgets.alerts.addThreshold", comment: ""))
                                        .font(DS.Typography.subheadline)
                                        .foregroundStyle(.thOnAccent)
                                        .padding(.horizontal, DS.Spacing.md)
                                        .padding(.vertical, DS.Spacing.sm)
                                        .background(
                                            Capsule()
                                                .fill(theme.accent)
                                        )
                                }
                                .buttonStyle(.plain)
                                .disabled(!isValidCustomThreshold)
                                .accessibilityHint(!isValidCustomThreshold ? L10n.Accessibility.invalidThreshold : "")
                            }
                            .padding(.horizontal, DS.Spacing.lg)
                        }
                    }
                    .padding(.bottom, DS.Spacing.md)
                }
            }
        }
    }

    private var allThresholds: [Int] {
        Set([50, 75, 90, 100]).union(selectedThresholds).sorted()
    }

    private func thresholdChip(_ threshold: Int) -> some View {
        let isSelected = selectedThresholds.contains(threshold)

        return Button {
            if isSelected {
                selectedThresholds.remove(threshold)
            } else {
                selectedThresholds.insert(threshold)
            }
        } label: {
            Text("\(threshold)%")
                .font(DS.Typography.subheadline)
                .foregroundStyle(isSelected ? theme.onAccent : .primary)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.sm)
                .background(
                    Capsule()
                        .fill(isSelected ? theme.accent : Color.clear)
                )
                .glassEffect(isSelected ? .clear : .regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("budget_alert_threshold_\(threshold)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: - Filters Section

    private var budgetFilterBanner: some View {
        let summary = viewModel.filterSummaryText(
            selectedAccounts: selectedAccounts,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds
        )
        return ContextualGuideBanner.budgetFilterInfo(
            message: summary ?? L10n.ContextualGuide.BudgetFilter.allExpenses
        )
    }

    private var filtersSection: some View {
        SectionBox(title: NSLocalizedString("budgets.editor.filters", comment: "")) {
            VStack(spacing: DS.Spacing.none) {
                accountsContent
                Divider().padding(.leading, DS.Spacing.lg)
                categoriesContent
                Divider().padding(.leading, DS.Spacing.lg)
                tagsContent
                Divider().padding(.leading, DS.Spacing.lg)
                needsContent
            }
        }
    }

    // MARK: - Accounts Content

    private var accountsContent: some View {
        FilterChipsSection(
            icon: "creditcard",
            title: NSLocalizedString("settings.accounts", comment: ""),
            status: selectedAccountsText,
            items: viewModel.budgetAccounts(selected: selectedAccounts),
            showEmptyPlaceholder: false
        ) { account in
            accountChip(account)
        }
    }

    private func accountChip(_ account: Account) -> some View {
        let isSelected = selectedAccounts.contains(account.persistentModelID)

        return Button {
            if isSelected {
                selectedAccounts.remove(account.persistentModelID)
            } else {
                selectedAccounts.insert(account.persistentModelID)
            }
        } label: {
            Text(account.name)
                .font(DS.Typography.subheadline)
                .foregroundStyle(isSelected ? .white : .primary)
                .lineLimit(1)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.sm)
                .background(
                    Capsule()
                        .fill(
                            isSelected ? Color(hex: account.colorHex) : Color(.tertiarySystemFill))
                )
        }
        .buttonStyle(.plain)
    }

    private var selectedAccountsText: String {
        if selectedAccounts.isEmpty {
            return NSLocalizedString("filters.all", comment: "")
        }
        let offered = viewModel.budgetAccounts(selected: selectedAccounts)
        if selectedAccounts.count == offered.count {
            return NSLocalizedString("filters.all", comment: "")
        }
        return "\(selectedAccounts.count)/\(offered.count)"
    }

    // MARK: - Categories Content

    private var categoriesContent: some View {
        Button {
            showCategoriesSheet = true
        } label: {
            HStack(spacing: DS.Spacing.none) {
                FilterSectionHeader(
                    icon: "tag",
                    title: NSLocalizedString("subcategories.title", comment: ""),
                    status: selectedCategoriesText
                )

                Spacer()

                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var selectedCategoriesText: String {
        viewModel.selectedCategoriesText(selectedSubcategories: selectedSubcategories)
    }

    /// El chip de «¿Qué gastos cuenta?» nombra CATEGORÍAS: elegir es por categoría, aunque el selector baje a
    /// subcategorías. La cabecera de filtros de abajo sigue contando subcategorías.
    private var whatCountsChipParts: (nombre: String, mas: String?) {
        let elegidas = viewModel.allSubcategories.filter { selectedSubcategories.contains($0.persistentModelID) }
        return BudgetWhatCountsChipText.parts(for: elegidas) ?? (selectedCategoriesText, nil)
    }

    // MARK: - Tags Content

    private var tagsContent: some View {
        FilterChipsSection(
            icon: "number",
            title: NSLocalizedString("settings.tags", comment: ""),
            status: selectedTagsText,
            items: viewModel.activeTags,
            showEmptyPlaceholder: true
        ) { tag in
            tagChip(tag)
        }
    }

    private func tagChip(_ tag: Tag) -> some View {
        let isSelected = selectedTags.contains(tag.persistentModelID)

        return Button {
            if isSelected {
                selectedTags.remove(tag.persistentModelID)
            } else {
                selectedTags.insert(tag.persistentModelID)
            }
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Circle()
                    .fill(isSelected ? Color.white : Color(hex: tag.colorHex))
                    .frame(width: 8, height: 8)

                Text(tag.name)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(isSelected ? theme.onAccent : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(
                Capsule()
                    .fill(isSelected ? theme.accent : Color(.tertiarySystemFill))
            )
        }
        .buttonStyle(.plain)
    }

    private var selectedTagsText: String {
        if selectedTags.isEmpty {
            return NSLocalizedString("filters.all", comment: "")
        }
        if selectedTags.count == viewModel.activeTags.count {
            return NSLocalizedString("filters.all", comment: "")
        }
        return "\(selectedTags.count)/\(viewModel.activeTags.count)"
    }

    // MARK: - Natures Content

    private var needsContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Header
            FilterSectionHeader(
                icon: "chart.bar.fill",
                title: NSLocalizedString("need.title", comment: ""),
                status: selectedNeedsText
            )
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.md)

            // Chips
            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(SubcategoryNeed.allCases, id: \.self) { need in
                    needChip(need)
                }
            }
            .padding(.leading, DS.Spacing.formIndent)
            .padding(.trailing, DS.Spacing.lg)
            .padding(.bottom, DS.Spacing.md)
        }
    }

    private func needChip(_ need: SubcategoryNeed) -> some View {
        let isSelected = selectedNeeds.contains(need)

        return Button {
            if isSelected {
                selectedNeeds.remove(need)
            } else {
                selectedNeeds.insert(need)
            }
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Text(need.displayName)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(isSelected ? theme.onAccent : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(
                Capsule()
                    .fill(isSelected ? theme.accent : Color(.tertiarySystemFill))
            )
        }
        .buttonStyle(.plain)
    }

    private var selectedNeedsText: String {
        if selectedNeeds.isEmpty {
            return NSLocalizedString("filters.all", comment: "")
        }
        return "\(selectedNeeds.count)"
    }

    // MARK: - Delete Section

    private var deleteSection: some View {
        Button(role: .destructive) {
            deleteDialogBudgetName = budget?.name ?? name
            showDeleteConfirmation = true
        } label: {
            HStack {
                Spacer()
                Text(NSLocalizedString("budgets.delete", comment: ""))
                    .font(DS.Typography.bodyBold)
                Spacer()
            }
            .padding(.vertical, DS.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .fill(DS.Semantic.errorBackgroundSubtle)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .stroke(DS.Semantic.errorBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(DS.Semantic.errorForeground)
        .padding(.top, DS.Spacing.lg)
        .accessibilityIdentifier("budget_delete_button")
    }

    // MARK: - Categories Sheet

    private var categoriesSheetView: some View {
        // Solo categorías de gasto: un presupuesto no suma ingresos (`budgetCategoryChoices`).
        let choices = viewModel.budgetCategoryChoices(selected: selectedSubcategories)
        return CategorySelectorSheet(
            categories: choices.categories,
            subcategories: choices.subcategories,
            selectedSubcategories: $selectedSubcategories
        )
    }

    // MARK: - Validation

    private var canSave: Bool {
        let parsedAmount = AmountInputHelper.parseDecimal(limitAmount)
        guard !name.isEmpty, !limitAmount.isEmpty, parsedAmount > 0 else {
            return false
        }
        if followsLimitRule, limitRule == .segunIngresos, parsedLimitRulePercent == nil { return false }
        // Un «Único» va de un día a otro, los dos incluidos: el mismo día vale (lote 04 de mejoras necesarias 2.3).
        if selectedPeriodType == .unique
            && !Self.uniqueRangeIsValid(start: startDate, end: endDate, calendar: .current) {
            return false
        }
        return true
    }

    /// Los selectores son de día y guardan la hora del momento en que se tocaron, y el período cuenta días enteros
    /// (`BudgetPeriodInterval.unique`): se comparan días, no instantes. Con `inicio < fin` un presupuesto de un solo día
    /// no se podía guardar y el ✓ se apagaba sin decir por qué.
    static func uniqueRangeIsValid(start: Date, end: Date, calendar: Calendar) -> Bool {
        calendar.startOfDay(for: start) <= calendar.startOfDay(for: end)
    }

    private var isValidCustomThreshold: Bool {
        guard let value = Int(customThresholdText) else { return false }
        return value >= 1 && value <= 100
    }

    // MARK: - Data Management

    /// Con una sola cuenta, la moneda es la suya; con varias o ninguna, la principal. La elegida a mano no se toca
    /// (`MonedaDelPresupuesto`).
    private func updateCurrencyFromAccounts(_ accountIds: Set<PersistentIdentifier>) {
        let cuentas = viewModel.activeAccounts.filter { accountIds.contains($0.persistentModelID) }
        changeCurrency(to: MonedaDelPresupuesto.alCambiarCuentas(
            actual: currencyCode, elegidaAMano: currencyIsChosen,
            principal: appPreferences.defaultCurrencyCode.rawValue, deLasCuentas: cuentas.map(\.currencyCode)))
    }

    /// El límite escrito pasa a la moneda nueva al cambio de hoy, como lo gastado.
    private func changeCurrency(to code: String) {
        guard code != currencyCode else { return }
        amountSelection = nil
        limitAmount = limitInCurrency.cambiar(limitAmount, de: currencyCode, a: code)
        currencyCode = code
    }

    private func loadBudgetData() {
        // Initialize currency code
        currencyCode = appPreferences.defaultCurrencyCode.rawValue

        guard let budget = budget else {
            selectedPeriodType = initialPeriodType ?? .monthly
            if let prefill { applyPrefill(prefill) }
            return
        }

        showInWidget = budget.isFavorite

        name = budget.name
        currencyCode = budget.currencyCode
        currencyIsChosen = true
        limitAmount = AmountInputHelper.formatWithGrouping(
            BudgetEditorInitialLimit.value(saved: budget.limitAmount, proposed: proposedLimit)
        )
        selectedPeriodType = BudgetPeriodType(rawValue: budget.periodType) ?? .monthly
        isActive = budget.isActive
        limitRule = LimiteDelPresupuesto.Regla(guardada: budget.limitRule)
        if budget.limitRulePercent > 0 { limitRulePercentText = Self.percentText(budget.limitRulePercent) }
        // Con un presupuesto que ya existe, el prefill solo trae el límite y su regla («Ajustar a S/ X» de un aviso).
        if let prefill { applyLimitPrefill(prefill) }

        if let start = budget.startDate {
            startDate = start
        }
        if let end = budget.endDate {
            endDate = end
        }

        // Read filters from CSV mirror (SSOT) and map UUIDs → PersistentIdentifier
        // using the already-loaded `viewModel.allXXX` collections.
        if let accountUUIDs = budget.resolvedAccountIDs(scheduleBackfill: true), !accountUUIDs.isEmpty {
            selectedAccounts = Set(
                viewModel.allAccounts
                    .filter { accountUUIDs.contains($0.shortcutID) }
                    .map(\.persistentModelID)
            )
            #if DEBUG
            if selectedAccounts.isEmpty {
                print("BudgetEditor: account CSV has \(accountUUIDs.count) UUIDs but 0 resolved — orphans?")
            }
            #endif
        } else {
            selectedAccounts = []
        }

        if let subUUIDs = budget.resolvedSubcategoryIDs(scheduleBackfill: true), !subUUIDs.isEmpty {
            selectedSubcategories = Set(
                viewModel.allSubcategories
                    .filter { subUUIDs.contains($0.shortcutID) }
                    .map(\.persistentModelID)
            )
            #if DEBUG
            if selectedSubcategories.isEmpty {
                print("BudgetEditor: subcategory CSV has \(subUUIDs.count) UUIDs but 0 resolved — orphans?")
            }
            #endif
        } else {
            selectedSubcategories = []
        }

        if let tagUUIDs = budget.resolvedTagIDs(scheduleBackfill: true), !tagUUIDs.isEmpty {
            selectedTags = Set(
                viewModel.allTags
                    .filter { tagUUIDs.contains($0.id) }
                    .map(\.persistentModelID)
            )
            #if DEBUG
            if selectedTags.isEmpty {
                print("BudgetEditor: tag CSV has \(tagUUIDs.count) UUIDs but 0 resolved — orphans?")
            }
            #endif
        } else {
            selectedTags = []
        }

        // Parse natures string
        if let naturesString = budget.natures {
            let needStrings = naturesString.components(separatedBy: ",")
            selectedNeeds = Set(needStrings.compactMap { SubcategoryNeed(rawValue: $0) })
        }

        // Load shared expenses setting
        includeSharedExpenses = budget.includeSharedExpenses

        // Load alert settings
        alertEnabled = budget.alertEnabled
        if let thresholdsString = budget.alertThresholds {
            selectedThresholds = Set(
                thresholdsString.split(separator: ",").compactMap { Int($0) }
            )
        }
    }

    private func saveBudget() {
        let amount = AmountInputHelper.parseDecimal(limitAmount)
        guard amount > 0 else { return }
        guard !viewModel.activationExceedsPlanLimit(existing: budget, isActive: isActive) else {
            showPlanLimitSheet = true
            return
        }

        let saved = viewModel.saveBudget(
            existing: budget,
            name: name,
            limitAmount: amount,
            currencyCode: currencyCode,
            periodType: selectedPeriodType,
            startDate: startDate,
            endDate: endDate,
            isActive: isActive,
            selectedAccounts: selectedAccounts,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            alertEnabled: alertEnabled,
            alertThresholds: selectedThresholds,
            includeSharedExpenses: includeSharedExpenses,
            limitRule: limitRule,
            limitRulePercent: parsedLimitRulePercent ?? 0
        )

        if let savedID = saved {
            DS.Haptic.success()
            applyShowInWidget(savedID: savedID)
            sessionState.needsBudgetsWidgetRefresh = true
            if budget == nil {
                Self.noteCreated(name: name, savedID: savedID, in: modelContext)
            } else {
                SetupChecklistManager.shared.markCompleted(.firstBudget)
            }
            dismiss()
        }
    }

    /// Lo que se apunta al crear un presupuesto, desde el formulario o desde el asistente: el paso «primer presupuesto»
    /// y, si es el ÚNICO, la pregunta «¿Era de prueba?» (ver `markFirstCreation`). Mismo criterio que `autoDetect`
    /// desde el Panel: los presupuestos activos.
    static func noteCreated(name: String, savedID: PersistentIdentifier, in modelContext: ModelContext) {
        guard SetupChecklistManager.shared.stepCompleted[.firstBudget] != true else {
            SetupChecklistManager.shared.markCompleted(.firstBudget)
            return
        }
        do {
            let total = try modelContext.fetchCount(
                FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.isActive })
            )
            SetupChecklistManager.shared.markFirstCreation(
                .firstBudget,
                totalOfKind: total,
                practiceItem: PracticeCleanupItem(
                    stepID: .firstBudget,
                    itemName: name,
                    persistentID: savedID
                )
            )
        } catch {
            #if DEBUG
            print("BudgetEditorView: Error counting budgets: \(error)")
            #endif
            // Sin recuento no se sabe si es el primero: no se ofrece borrarlo como prueba.
            SetupChecklistManager.shared.markCompleted(.firstBudget)
        }
    }

    /// Rellena el formulario con lo respondido en el asistente. Las subcategorías llegan por su `shortcutID`.
    private func applyPrefill(_ prefill: BudgetEditorPrefill) {
        name = prefill.name
        if let code = prefill.currencyCode {
            currencyCode = code
            currencyIsChosen = true
        }
        if let limit = prefill.limit { limitAmount = AmountInputHelper.formatWithGrouping(limit) }
        selectedPeriodType = prefill.periodType
        startDate = prefill.startDate
        endDate = prefill.endDate
        let wanted = Set(prefill.subcategoryIDs)
        selectedSubcategories = Set(
            viewModel.allSubcategories.filter { wanted.contains($0.shortcutID) }.map(\.persistentModelID)
        )
        alertEnabled = !prefill.alertThresholds.isEmpty
        selectedThresholds = prefill.alertThresholds
        applyLimitPrefill(prefill)
    }

    /// El límite y su regla del prefill, también sobre un presupuesto que ya existe: «Ajustar a S/ X» del aviso «a punto
    /// de pasarte» (lote 3) abre este editor con el monto escrito y, si la trae, la regla.
    private func applyLimitPrefill(_ prefill: BudgetEditorPrefill) {
        if let limit = prefill.limit { limitAmount = AmountInputHelper.formatWithGrouping(limit) }
        if let raw = prefill.limitRule { limitRule = LimiteDelPresupuesto.Regla(guardada: raw) }
        if let percent = prefill.limitRulePercent, percent > 0 { limitRulePercentText = Self.percentText(percent) }
    }

    /// «Mostrar en el widget» con el mismo orden que Perfil › Presupuestos: entra al final de los favoritos.
    private func applyShowInWidget(savedID: PersistentIdentifier) {
        guard let saved = modelContext.model(for: savedID) as? Budget, saved.isActive,
              saved.isFavorite != showInWidget else { return }
        do {
            let active = try modelContext.fetch(FetchDescriptor<Budget>(predicate: #Predicate { $0.isActive }))
            BudgetWidgetFavoriteLogic.setShownInWidget(showInWidget, for: saved, among: active)
            try modelContext.save()
            WidgetDataCache.updateCache(context: modelContext)
        } catch {
            #if DEBUG
            print("BudgetEditorView: Error saving widget favorite: \(error)")
            #endif
        }
    }

    /// Grupos que la persona ve: un grupo borrado para todos no cuenta.
    private func countVisibleGroups() -> Int {
        do {
            return try modelContext.fetchCount(FetchDescriptor<SplitGroup>(predicate: #Predicate { !$0.isHiddenForAll }))
        } catch {
            #if DEBUG
            print("BudgetEditorView: Error counting groups: \(error)")
            #endif
            // Sin poder contar, se enseña: esconder un ajuste que existe es peor que enseñarlo de más.
            return 1
        }
    }

    /// Enciende el interruptor general de Perfil › Notificaciones › Alertas de presupuesto y, si iOS no lo ha preguntado,
    /// pide el permiso. Con el permiso denegado, abre los Ajustes de iOS: es el único sitio donde se cambia.
    /// Si iOS dice que no, el interruptor no se enciende: el aviso se quedaría escondido sin que llegara nada.
    private func activateGlobalBudgetAlerts() {
        guard !UITestHooks.isActive else {
            appPreferences.budgetAlertsEnabled = true
            return
        }
        Task { @MainActor in
            let status = await NotificationService.shared.checkPermissionStatus()
            switch status {
            case .notDetermined:
                if await NotificationService.shared.requestPermission() {
                    appPreferences.budgetAlertsEnabled = true
                }
            case .denied:
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            default:
                appPreferences.budgetAlertsEnabled = true
            }
        }
    }

    private func deleteBudget() {
        guard let budget = budget else { return }

        if viewModel.deleteBudget(budget) {
            DS.Haptic.warning()
            // Trigger widget refresh
            sessionState.needsBudgetsWidgetRefresh = true
            dismiss()
        }
    }
}

// MARK: - El límite propuesto

/// Qué límite enseña el editor al abrir un presupuesto que ya existe: el propuesto si llega uno válido, si no el guardado.
nonisolated enum BudgetEditorInitialLimit {
    static func value(saved: Double, proposed: Double?) -> Double {
        guard let proposed, proposed.isFinite, proposed > 0 else { return saved }
        return proposed
    }
}

// MARK: - La moneda (YAL-918)

/// «S/ ▾» junto al monto, la cápsula de Nuevo registro: abre el selector de moneda del formulario de cuentas. La usan el
/// formulario y el asistente.
struct MonedaDelPresupuestoCapsula: View {
    let moneda: String
    let identifierPrefix: String
    let alTocar: () -> Void

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        AmountCurrencyCapsule(label: appPreferences.currencyIdentifier(for: moneda), options: [], current: moneda,
                              identifierPrefix: identifierPrefix, onTapInsteadOfMenu: alTocar, onChoose: { _ in })
    }
}

extension View {
    /// El selector de moneda en su hoja. `alElegir` se llama también al tocar la que ya estaba: es elegirla a mano.
    func hojaDeMonedaDelPresupuesto(_ isPresented: Binding<Bool>, moneda: String,
                                    alElegir: @escaping (String) -> Void) -> some View {
        modifier(MonedaDelPresupuestoHoja(isPresented: isPresented, moneda: moneda, alElegir: alElegir))
    }
}

private struct MonedaDelPresupuestoHoja: ViewModifier {
    @Binding var isPresented: Bool
    let moneda: String
    let alElegir: (String) -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            NavigationStack {
                CurrencySelectorView(selectedCurrency: Binding(
                    get: { CurrencyCode(rawValue: moneda) ?? .usd }, set: { alElegir($0.rawValue) }))
            }
        }
    }
}

// MARK: - Lo que llega del asistente

/// Lo respondido en el asistente de «Nuevo presupuesto», tal cual lo recibe el formulario
/// (`AsistentePresupuestoLogica.alFormulario`). Lo que no se contestó va vacío y el formulario lo deja como siempre.
nonisolated struct BudgetEditorPrefill: Equatable {
    var name: String
    var limit: Double?
    var periodType: BudgetPeriodType
    var startDate: Date
    var endDate: Date
    /// `Subcategory.shortcutID`. Vacío = todos los gastos.
    var subcategoryIDs: [UUID]
    /// Umbrales del aviso. Vacío = sin aviso.
    var alertThresholds: Set<Int>
    /// Cómo se fija el límite (`LimiteDelPresupuesto.Regla.rawValue`). `nil` = como esté.
    var limitRule: String? = nil
    /// El porcentaje de «según lo que ganas». `nil` = como esté.
    var limitRulePercent: Double? = nil
    /// La moneda elegida a mano en el asistente. `nil` = la que propone el formulario.
    var currencyCode: String? = nil
}

/// Con lo respondido en el asistente, ni la X ni el gesto de bajar la hoja tiran nada sin preguntar (los mismos textos
/// que el asistente). En su propio modificador para no alargar el `body` (`swiftui-ds.md`, el compilador del CI).
private struct BudgetPrefillDiscardPresentation: ViewModifier {
    let isActive: Bool
    @Binding var isPresented: Bool
    let onDiscard: () -> Void

    func body(content: Content) -> some View {
        content
            .onSheetDismissAttempt(isActive: isActive) { isPresented = true }
            .alert(L10n.AsistentePresupuesto.descartarTitulo, isPresented: $isPresented) {
                Button(AsistenteCreacionTexto.descartar, role: .destructive, action: onDiscard)
                    .accessibilityIdentifier("asistente_discard_confirm")
                Button(AsistenteCreacionTexto.seguir, role: .cancel) {}
                    .accessibilityIdentifier("asistente_discard_keep")
            } message: {
                Text(AsistenteCreacionTexto.descartarMensaje)
            }
    }
}

/// Texto del chip de categorías elegidas del presupuesto: la primera categoría (por su orden y luego su nombre) y
/// «+N» con las demás. Una categoría elegida a medias cuenta como esa categoría; una subcategoría sin categoría cuenta
/// por su propio nombre. `nil` si no hay nada elegido.
enum BudgetWhatCountsChipText {
    static func text(for subcategorias: [Subcategory]) -> String? {
        guard let partes = parts(for: subcategorias) else { return nil }
        return partes.mas.map { "\(partes.nombre) \($0)" } ?? partes.nombre
    }

    /// El nombre y el «+N» por separado: el chip acorta el nombre y deja siempre a la vista la cuenta.
    static func parts(for subcategorias: [Subcategory]) -> (nombre: String, mas: String?)? {
        var vistas = Set<ObjectIdentifier>()
        var grupos: [(orden: Int, nombre: String)] = []
        for sub in subcategorias {
            if let categoria = sub.category {
                guard vistas.insert(ObjectIdentifier(categoria)).inserted else { continue }
                grupos.append((categoria.sortOrder, categoria.name))
            } else {
                guard vistas.insert(ObjectIdentifier(sub)).inserted else { continue }
                grupos.append((Int.max, sub.name))
            }
        }
        let ordenados = grupos.sorted {
            $0.orden != $1.orden ? $0.orden < $1.orden
                : $0.nombre.localizedStandardCompare($1.nombre) == .orderedAscending
        }
        guard let primera = ordenados.first else { return nil }
        return (primera.nombre, ordenados.count > 1 ? "+\(ordenados.count - 1)" : nil)
    }
}
