//
//  BudgetsListView.swift
//  Yala
//
//  Main view for budget management with period filtering and status grouping
//

import SwiftData
import SwiftUI

struct BudgetsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @Environment(SessionState.self) private var sessionState

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.isRootPageShown) private var isRootPageShown

    // ViewModel
    @State private var viewModel = BudgetsViewModel()
    @State private var selectedSegment: Int = 1  // 0=Weekly, 1=Monthly, 2=Yearly, 3=Unique
    @State private var showPeriodSelector = false
    @State private var isChoosingPayday = false
    @State private var showUpgradeSheet = false
    /// «Presupuestos para ti» (2.4, lote 3).
    @State private var showParaTi = false
    /// Sube al cerrarse el editor: es cuando se pregunta «¿era de prueba?» (UX 2.2 · L5-5).
    @State private var budgetEditorClosedToken = 0
    /// Lo respondido en el asistente de «Nuevo presupuesto». Vive aquí, en quien presenta la hoja, y se tira al cerrarla:
    /// el contenido de una hoja puede rehacerse sin cerrarla (`swiftui-ds.md`).
    @State private var newBudgetWizard = AsistentePresupuestoEstado()
    /// Llegaron datos nuevos con Planificación oculta: la próxima aparición recarga (tirones 2.3.1, `PaginaOcultaEspera`).
    @State private var recargaApuntada = false
    /// La primera carga, un cuadro después de aparecer (tirones 2.3.1 · 8); se cancela si la página se va antes.
    @State private var primeraCarga: Task<Void, Never>?

    private var activeBudgetsCount: Int {
        viewModel.activeBudgetsCount
    }

    private var isAtLimit: Bool {
        FeatureGateService.shared.isAtLimit(.budgets, currentCount: activeBudgetsCount)
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xs) {
                    // Limit reached banner
                    if isAtLimit {
                        LimitReachedBanner(
                            feature: .budgets,
                            currentCount: activeBudgetsCount
                        ) {
                            showUpgradeSheet = true
                        }
                    }

                    // La acción principal arriba, bajo el hero, y sin «+» flotante al bajar: la fila es la única entrada (Jürgen,
                    // 2-dic-2026, encargo de fluidez). A su derecha y en la misma fila, el selector de tipo (Semanal / Mensual / Anual / Único) con la píldora de calendario de las
                    // demás pantallas, en vez del segmento a lo ancho (Jürgen, 2026-10-28, card ca00).
                    // Con texto de accesibilidad no caben en una fila y los dos rótulos se partían: uno debajo del otro.
                    AdaptiveRowStack(spacing: DS.Spacing.sm, minSpacerLength: 0) {
                        TopPrimaryActionPill(
                            title: L10n.Accessibility.newBudget,
                            systemImage: "plus",
                            accessibilityIdentifier: "budgets_create_button",
                            action: createBudget
                        )
                    } trailing: {
                        periodTypeMenu
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.Spacing.xs)

                    // PeriodNavigationHeader shared (oculto en .unique mode)
                    if selectedSegment != 3 {
                        PeriodNavigationHeader(
                            currentLabel: viewModel.periodLabel,
                            fitsLabelInOneLine: showsPayCycle,
                            onPrevious: {
                                viewModel.previousPeriod()
                                recalculatePeriodFilters()
                            },
                            onNext: {
                                viewModel.nextPeriod()
                                recalculatePeriodFilters()
                            },
                            onTapLabel: { showPeriodSelector = true }
                        )
                        .padding(.horizontal, DS.Spacing.lg)
                    }

                    // Mascota Yala IA, punto 16: un presupuesto cerca o pasado, una vez por período, arriba de la lista.
                    MascotaPresupuestoAvisoHueco(
                        summaries: viewModel.groupedBudgets.flatMap(\.budgets),
                        intervalo: { viewModel.getBudgetDateInterval(budget: $0) },
                        paginaVisible: isRootPageShown,
                        onAjustar: ajustarDesdeLaMascota)
                        // Al pasar de «Mensual» a «Mi mes» cambian las cifras: la tarjeta se vuelve a decidir con ellas.
                        .id(viewModel.groupedByPayCycle)

                    // Presupuestos y avisos con IA 2.4, lote 3: ajustes y presupuestos nuevos que propone la IA.
                    PresupuestosParaTiEntrada(onTap: { showParaTi = true }, onSembrado: refreshData)

                    listContent
                }
                .frame(maxWidth: .infinity)
                .padding(.top, DS.Spacing.sm)
            }
            .scrollViewGlassEdges()
        }
        .yalaScreenBackground(.panel)
        .navigationDestination(for: BudgetNavigationID.self) { navID in
            BudgetDetailDestination(budgetID: navID.id, viewModel: viewModel)
                .announcesShownInDetailColumn(id: navID.id)
                // En la columna de detalle SwiftUI reutiliza el destino al abrir otro presupuesto, y el resumen
                // (`@State`, calculado en `onAppear`) se quedaba con el gastado del anterior (medido en el iPad el
                // 2026-10-12). Con la identidad del presupuesto, cada uno es una vista nueva.
                .id(navID.id)
        }
        // `editingBudget`: `nil` crea (el FAB y el empty state lo ponen a `nil` antes); un presupuesto lo edita
        // (menú contextual de la fila, fase 3). Crear abre el asistente por pasos, con «Usar formulario» arriba
        // (encargo del 17-nov); editar sigue abriendo el formulario.
        .sheet(isPresented: $viewModel.showBudgetEditor, onDismiss: {
            newBudgetWizard.empezar(periodo: viewModel.selectedPeriodType)
            budgetEditorClosedToken += 1
        }) {
            budgetSheetContent
                .onDisappear {
                    viewModel.editingBudget = nil
                    refreshData()
                }
        }
        .modifier(PresupuestosParaTiPresentacion(isPresented: $showParaTi, onCambio: refreshData))
        .sheet(isPresented: $showPeriodSelector) {
            BudgetPeriodSelectorSheet(
                viewModel: viewModel,
                oldestRecordDate: viewModel.oldestTransactionDate,
                onPeriodChange: { refreshData() }
            )
            .yalaSheetDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isChoosingPayday) {
            CicloDeCobroDiaSheet { day in
                SessionState.shared.savePayday(day)
                choosePeriodType(1, byPayCycle: true)
            }
        }
        .modifier(PayCycleVisit(viewModel: viewModel, isPageShown: isRootPageShown, onPeriodReset: { recalculatePeriodFilters() }))
        // Si compra Pro ahí, al cerrarse se abre el presupuesto nuevo que se quería crear (UX 2.2 · L17-9).
        .proUpgradeSheet(isPresented: $showUpgradeSheet, feature: .budgets, context: .limitReached) {
            openNewBudget()
        }
        // Tocar una alerta abre ESE presupuesto, en su tipo y su período actual (UX 2.2 · L9-5).
        .modifier(BudgetAlertOpening(viewModel: viewModel, selectedSegment: $selectedSegment, onPeriodReset: { recalculatePeriodFilters() }))
        // «¿Era de prueba?» del primer presupuesto, al cerrar el editor y aquí mismo (UX 2.2 · L5-5).
        .practiceCleanupPrompt(for: [.firstBudget], editorClosedToken: budgetEditorClosedToken) { refreshData() }
        .appliesPendingRemoteChanges(sessionState)
        .onAppear {
            // La primera entrada lee y calcula un cuadro después (tirones 2.3.1 · 8): dentro del `onAppear`, la lectura de
            // los movimientos y el cálculo de cada presupuesto (~65 ms en el iPhone 14 con la cuenta real) se sumaban al
            // armado de la página en el mismo congelamiento. Mientras, la lista no enseña el vacío (`hasLoadedOnce`).
            guard viewModel.hasLoadedOnce else {
                primeraCargaTrasPintar()
                return
            }
            viewModel.setContext(modelContext)
            cargarLoApuntado()
            viewModel.refreshBudgetData(
                hideInactive: appPreferences.budgetsHideInactive,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
            )

            // Auto-open editor from setup checklist — routed via AppRouter now;
            // drain handler below sets showBudgetEditor on .autoOpenBudgetEditor.
        }
        .onDisappear {
            primeraCarga?.cancel()
            primeraCarga = nil
            viewModel.cancelRecalculation()
        }
        .onChange(of: scenePhase) { _, phase in
            viewModel.setBackground(phase != .active)
        }
        // Tirones 2.3.1: con Planificación oculta, los datos nuevos se apuntan y se recargan al volver a la vista.
        .modifier(RecargaApuntadaAlVolver(
            dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown,
            recargaApuntada: $recargaApuntada, recargar: refreshData))
        // Peek first so we only drain intents this view handles —
        // ScheduledPaymentsView shares the .planning consumer.
        .routerConsumer(.planning) {
            if case .autoOpenBudgetEditor = AppRouter.shared.peekNext(for: .planning, in: navigation.id) {
                _ = AppRouter.shared.drainNext(for: .planning, in: navigation.id)
                openNewBudget()
            }
        }
    }

    // MARK: - Period Type Menu

    /// Las cuatro opciones del tipo, en el orden de siempre: 0=Semanal, 1=Mensual, 2=Anual, 3=Único.
    private static let periodTypeOptions: [(tag: Int, key: String, id: String)] = [
        (0, "budgets.period.weekly", "weekly"),
        (1, "budgets.period.monthly", "monthly"),
        (2, "budgets.period.yearly", "yearly"),
        (3, "budgets.period.unique", "unique"),
    ]

    /// «Mi mes» puesto: los mensuales, del día en que te pagan al anterior del mes siguiente (YAL-27).
    private var showsPayCycle: Bool { selectedSegment == 1 && viewModel.monthlyUsesPayCycle }

    private var periodTypeTitle: String {
        if showsPayCycle { return CicloDeCobroText.name }
        let key = Self.periodTypeOptions.first { $0.tag == selectedSegment }?.key ?? "budgets.period.monthly"
        return NSLocalizedString(key, comment: "")
    }

    /// El mismo selector de período que Panel, Estadísticas o Grupos: píldora de calendario con un menú dentro.
    private var periodTypeMenu: some View {
        Menu {
            ForEach(Self.periodTypeOptions, id: \.tag) { option in
                Button {
                    choosePeriodType(option.tag, byPayCycle: false)
                } label: {
                    HStack {
                        Text(NSLocalizedString(option.key, comment: ""))
                        if selectedSegment == option.tag, !(option.tag == 1 && showsPayCycle) {
                            Image(systemName: "checkmark").accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityIdentifier("budgets_period_type_\(option.id)")
                if option.tag == 1 { payCycleItem }
            }
            if let payday = CicloDeCobroStore.shared.day {
                Divider()
                Button(CicloDeCobroText.Day.row(payday)) { isChoosingPayday = true }
            }
        } label: {
            PeriodSelectorLabel(title: periodTypeTitle)
        }
        .accessibilityLabel(L10n.Budgets.periodTypeLabel)
        .accessibilityValue(periodTypeTitle)
        .accessibilityIdentifier("budgets_period_type_picker")
        .onChange(of: selectedSegment) { _, newValue in
            switch newValue {
            case 0: viewModel.selectedPeriodType = .weekly
            case 1: viewModel.selectedPeriodType = .monthly
            case 2: viewModel.selectedPeriodType = .yearly
            case 3: viewModel.selectedPeriodType = .unique
            default: break
            }
            recalculatePeriodFilters()
        }
    }

    /// «Mi mes», con el nombre y los subtítulos del menú del Panel: sus fechas o, sin día elegido, qué es; ahí tocarla
    /// pregunta «¿Qué día te pagan?».
    private var payCycleItem: some View {
        Button {
            if CicloDeCobroStore.shared.day == nil {
                isChoosingPayday = true
            } else {
                choosePeriodType(1, byPayCycle: true)
            }
        } label: {
            Text(CicloDeCobroText.name)
            Text(DetailPeriod.payCycle.payCycleDates() ?? CicloDeCobroText.whatItIs)
            if showsPayCycle { Image(systemName: "checkmark") }
        }
        .accessibilityIdentifier("budgets_period_type_pay_cycle")
    }

    /// Semanal, Anual y Único no tocan lo elegido entre «Mensual» y «Mi mes».
    private func choosePeriodType(_ tag: Int, byPayCycle: Bool) {
        // Lo guardado puede no ser lo que se ve: una alerta o un aviso ponen su mes sin cambiar lo elegido.
        if tag == 1, viewModel.monthlyUsesPayCycle != byPayCycle
            || CicloDeCobroStore.shared.budgetsUsePayCycle != byPayCycle {
            viewModel.chooseMonthly(byPayCycle: byPayCycle)
            // Con otro tipo puesto, recalcula el cambio de tipo.
            if selectedSegment == 1 { recalculatePeriodFilters() }
        }
        selectedSegment = tag
    }

    // MARK: - List Content

    /// Card 1jvv: borrar el último presupuesto o crear el primero releva la lista y el vacío fundiéndose, en el sitio.
    /// Los ids, sin el filtro de borrados de las filas: la lista se vacía cuando recarga, no cuando la fila se esconde.
    private var listContent: some View {
        ZStack(alignment: .top) {
            if viewModel.groupedBudgets.isEmpty {
                // Antes de la primera carga (tirones 2.3.1 · 8) no se sabe si hay presupuestos: el esqueleto (YAL-912), ni
                // vacío ni filas.
                if viewModel.hasLoadedOnce {
                    emptyState
                        .transition(.stateSwap)
                } else {
                    BudgetsListSkeleton()
                        .transition(.loadingPlaceholder)
                }
            } else {
                budgetsList
                    .transition(.stateSwap)
            }
        }
        .animatesEmptyStateSwap(
            ids: Array(viewModel.groupedBudgets.lazy.flatMap { $0.budgets }.prefix(4).map(\.id)),
            settled: viewModel.hasLoadedOnce
        )
    }

    // MARK: - Empty State

    /// Sin ningún presupuesto, el vacío de siempre; con presupuestos de otro tipo, el del tipo elegido.
    private var emptyState: some View {
        YalaEmptyState.noBudgets(
            title: viewModel.allBudgets.isEmpty ? nil : L10n.Budgets.emptyTitle(for: viewModel.selectedPeriodType)
        )
        .padding(.top, DS.Spacing.xxxl * 2)
    }

    // MARK: - Budgets List

    /// El rótulo «Te quedan» sube al título en las secciones donde ninguna fila se pasó, y a tamaños normales (a los de
    /// accesibilidad la cifra baja bajo el nombre y pierde la columna).
    private func sectionShowsRemainingLabel(_ section: (status: BudgetStatus, budgets: [BudgetSummary])) -> Bool {
        section.status != .exceeded && !dynamicTypeSize.isAccessibilitySize
    }

    /// ¿El período de la sección ya cerró? `nil` si mezcla cerrados y en curso (los «Único» llevan fechas propias): ahí
    /// el título no dice nada y cada fila lleva su rótulo.
    private func sectionIsClosed(_ section: (status: BudgetStatus, budgets: [BudgetSummary])) -> Bool? {
        let closed = Set(section.budgets.map { $0.daysRemaining < 0 })
        return closed.count == 1 ? closed.first : nil
    }

    /// «28 días» para el título de la sección, o nil si la sección no comparte fin: los «Único» llevan fechas propias
    /// y los inactivos no corren.
    private func sectionDaysLeft(_ section: (status: BudgetStatus, budgets: [BudgetSummary])) -> String? {
        guard selectedSegment != 3, section.status != .inactive, let first = section.budgets.first else { return nil }
        return L10n.UXL9.shortDays(first.daysRemaining)
    }

    private var budgetsList: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            // Lo que queda entre todos, si se pueden sumar (PRE-21, YAL-889).
            if let total = viewModel.totalDeLaLista {
                BudgetsTotalCard(total: total, periodo: viewModel.periodLabel)
                    .padding(.top, DS.Spacing.sm)
            }
            ForEach(viewModel.groupedBudgets, id: \.status) { section in
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    // Section header. Con período compartido, los días van aquí una vez y no en cada fila. «Te quedan», una
                    // vez sobre la columna de cifras (no en «Excedidos»: ahí cada fila dice «Te pasaste por»).
                    HStack(alignment: .firstTextBaseline) {
                        if let days = sectionDaysLeft(section) {
                            Text("\(section.status.localizedName) · \(days)")
                                .font(DS.Typography.subheadlineEmphasized)
                                .foregroundStyle(.primary)
                        } else {
                            Text(section.status.localizedName)
                                .font(DS.Typography.subheadlineEmphasized)
                                .foregroundStyle(.primary)
                        }
                        if sectionShowsRemainingLabel(section), let closed = sectionIsClosed(section) {
                            Spacer(minLength: DS.Spacing.sm)
                            // Con el período ya cerrado, lo que no se gastó sobró (lote 04 de mejoras necesarias 2.3).
                            Text(closed ? L10n.UXL9.leftoverLabel : L10n.UXL9.remainingLabel)
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .padding(.trailing, DS.Spacing.lg)
                                .accessibilityIdentifier(closed ? "budgets_section_leftover_label" : "budgets_section_remaining_label")
                        }
                    }

                    // Budget cards. Sin los ya borrados: la lista recarga 150 ms después de borrar y, mientras, leer uno
                    // aborta en iOS 27.x (`BudgetRowView`).
                    ForEach(section.budgets.filter { !$0.budget.isDeleted && $0.budget.modelContext != nil }) { summary in
                        BudgetRowView(
                            summary: summary,
                            currencyCode: summary.budget.currencyCode,
                            showsDaysLeft: sectionDaysLeft(section) == nil,
                            showsRemainingLabel: !sectionShowsRemainingLabel(section) || sectionIsClosed(section) == nil,
                            predictsMonthEnd: !viewModel.groupedByPayCycle,
                            spentApproximateMagnitude: viewModel.spentApproximateMagnitudes[summary.budget.persistentModelID] ?? 0
                        )
                        .seExpandeAlAbrirse(radio: DS.Radius.md)
                        // Clic secundario en el iPad, pulsación larga en el iPhone: el editor de siempre.
                        .contextMenu {
                            Button(L10n.Action.edit, systemImage: "pencil") {
                                viewModel.editingBudget = summary.budget
                                viewModel.showBudgetEditor = true
                            }
                            // Elegir lo que sale en el widget desde la propia lista (UX 2.2 · L9-12). Solo activos: el
                            // Panel y Perfil › Presupuestos no enseñan los inactivos.
                            if summary.budget.isActive {
                            Button(
                                summary.budget.isFavorite ? L10n.UXL9.hideFromWidget : L10n.UXL9.showInWidget,
                                systemImage: summary.budget.isFavorite ? "star.slash" : "star"
                            ) {
                                toggleShownInWidget(summary.budget)
                            }
                            }
                        }
                    }
                }
            }
        }
        .padding(.bottom, DS.Spacing.xxl)  // Sin «+» flotante en Presupuestos (Jürgen, 2-dic-2026)
        // Card C3: crear o borrar un presupuesto se anima; cambiar de tipo de período, no. Los ids, con el mismo filtro
        // que las filas (sin los borrados que esperan la recarga).
        .animatesRowEdits(ids: viewModel.groupedBudgets.flatMap { section in
            section.budgets.filter { !$0.budget.isDeleted && $0.budget.modelContext != nil }.map(\.id)
        })
    }

    // MARK: - New Budget FAB

    /// «Nuevo presupuesto», del botón de arriba o del flotante: el asistente, o el paywall si se llegó al límite.
    private func createBudget() {
        if FeatureGateService.shared.canCreate(.budgets, currentCount: activeBudgetsCount) {
            openNewBudget()
        } else {
            showUpgradeSheet = true
        }
    }

    /// El asistente de cero, en el tipo de la pestaña que se miraba (UX 2.2 · L9-3).
    /// «Ajustar» de la tarjeta de Yala IA (punto 16): el editor de ese presupuesto.
    private func ajustarDesdeLaMascota(_ id: UUID) {
        guard let budget = viewModel.allBudgets.first(where: { $0.id == id && !$0.isDeleted }) else { return }
        viewModel.editingBudget = budget
        viewModel.showBudgetEditor = true
    }

    private func openNewBudget() {
        newBudgetWizard.empezar(periodo: viewModel.selectedPeriodType)
        viewModel.editingBudget = nil
        viewModel.showBudgetEditor = true
    }

    /// Editar abre el formulario; crear, el asistente (que lleva dentro «Usar formulario»).
    @ViewBuilder
    private var budgetSheetContent: some View {
        if let budget = viewModel.editingBudget {
            BudgetEditorView(budget: budget, initialPeriodType: viewModel.selectedPeriodType)
        } else {
            NuevoPresupuestoHoja(estado: newBudgetWizard) { viewModel.showBudgetEditor = false }
        }
    }

    // MARK: - Widget (UX 2.2 · L9-12)

    private func toggleShownInWidget(_ budget: Budget) {
        BudgetWidgetFavoriteLogic.setShownInWidget(
            !budget.isFavorite, for: budget, among: viewModel.allBudgets.filter(\.isActive))
        do {
            try modelContext.save()
            WidgetDataCache.updateCache(context: modelContext)
            sessionState.needsBudgetsWidgetRefresh = true
        } catch {
            #if DEBUG
            print("BudgetsListView: Error saving widget favorite: \(error)")
            #endif
        }
        refreshData()
    }

    // MARK: - Data Management

    /// Reload from DB + recompute. Use when DB mutations could have occurred
    /// (editor dismiss, PeriodSelector, dataVersion bump).
    private func refreshData() {
        viewModel.reloadAndRecalculate(
            hideInactive: appPreferences.budgetsHideInactive,
            defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
        )
    }

    /// La primera aparición: deja pintar la página y, una vuelta del hilo después, lee y calcula lo que el `onAppear`
    /// hacía en el acto. Las mismas llamadas, en el mismo orden.
    private func primeraCargaTrasPintar() {
        primeraCarga?.cancel()
        primeraCarga = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(1)) } catch { return }
            guard !Task.isCancelled else { return }
            viewModel.setContext(modelContext)
            cargarLoApuntado()
            viewModel.refreshBudgetData(
                hideInactive: appPreferences.budgetsHideInactive,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
            )
        }
    }

    /// La aparición recarga lo que se apuntó oculta, antes de calcular (`refreshBudgetData` solo calcula).
    private func cargarLoApuntado() {
        guard recargaApuntada else { return }
        recargaApuntada = false
        viewModel.loadData()
    }

    /// Recompute only (no re-fetch). Use when a filter or period changed
    /// but the DB is unchanged.
    private func recalculatePeriodFilters() {
        viewModel.recalculateData(
            hideInactive: appPreferences.budgetsHideInactive,
            defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
        )
    }

}

// MARK: - «Mi mes» desde otra pantalla (YAL-27)

/// Abre los mensuales en el mes que pide otra pantalla (`SceneNavigation.pendingBudgetsByPayCycle`) y vuelve a lo elegido al
/// salir de Presupuestos. También sigue al día en que te pagan, que se cambia en varios sitios.
private struct PayCycleVisit: ViewModifier {
    let viewModel: BudgetsViewModel
    let isPageShown: Bool
    let onPeriodReset: () -> Void

    @Environment(SceneNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onAppear {
                // La primera carga calcula después, ya con el mes puesto.
                if viewModel.applyPayCycleChoice(), viewModel.hasLoadedOnce { onPeriodReset() }
                openPendingIfAny()
            }
            .onChange(of: navigation.pendingBudgetsByPayCycle) { _, _ in openPendingIfAny() }
            .onChange(of: isPageShown) { _, shown in
                if !shown, viewModel.endPayCycleVisit() { onPeriodReset() }
            }
            .onChange(of: CicloDeCobroStore.shared.day) { _, _ in
                if viewModel.applyPayCycleChoice() { onPeriodReset() }
            }
            // Lo elegido en otro aparato o en la web (YAL-858).
            .onChange(of: CicloDeCobroStore.shared.budgetsUsePayCycle) { _, _ in
                if viewModel.applyPayCycleChoice() { onPeriodReset() }
            }
    }

    private func openPendingIfAny() {
        guard let byPayCycle = navigation.pendingBudgetsByPayCycle else { return }
        navigation.pendingBudgetsByPayCycle = nil
        if viewModel.visit(byPayCycle: byPayCycle) { onPeriodReset() }
    }
}

// MARK: - Abrir desde una alerta (UX 2.2 · L9-5)

/// Consume el presupuesto que pidió una alerta en ESTA ventana (`SceneNavigation.pendingBudgetID`): pone su pestaña, vuelve al período actual —el de
/// la alerta— y abre su detalle. En la columna de lista de una ventana ancha, el destino se presenta en la de detalle.
private struct BudgetAlertOpening: ViewModifier {
    @Bindable var viewModel: BudgetsViewModel
    @Binding var selectedSegment: Int
    let onPeriodReset: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @State private var openedBudget: BudgetNavigationID?

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $openedBudget) { navID in
                BudgetDetailDestination(budgetID: navID.id, viewModel: viewModel)
                    .announcesShownInDetailColumn(id: navID.id)
                    .id(navID.id)
            }
            .onAppear { openPendingIfAny() }
            .onChange(of: navigation.pendingBudgetID) { _, _ in openPendingIfAny() }
    }

    private func openPendingIfAny() {
        guard let budgetID = navigation.pendingBudgetID else { return }
        navigation.pendingBudgetID = nil
        // Este `onAppear` puede correr antes que el de la lista, que es quien le da el contexto al ViewModel: sin él no
        // hay presupuestos que buscar y el aviso se perdía (lo cazó `BudgetsLote9UITests`).
        viewModel.setContext(modelContext)
        viewModel.loadData()
        guard let budget = viewModel.allBudgets.first(where: { $0.id == budgetID }) else { return }
        let type = BudgetPeriodType(rawValue: budget.periodType) ?? .monthly
        let calendar = userConfiguredCalendar()
        viewModel.selectedWeek = calendar.startOfWeek(for: Date.now)
        // La alerta se calculó por mes de calendario: con «Mi mes» puesto, sus cifras no cuadrarían con las del detalle.
        viewModel.visit(byPayCycle: false)
        viewModel.showMonthly(byPayCycle: false)
        viewModel.selectedYear = calendar.component(.year, from: Date.now)
        viewModel.selectedPeriodType = type
        selectedSegment = BudgetAlertOpening.segment(for: type)
        onPeriodReset()
        openedBudget = BudgetNavigationID(id: budget.persistentModelID)
    }

    /// El índice del selector de la lista (0 semanal, 1 mensual, 2 anual, 3 único).
    static func segment(for type: BudgetPeriodType) -> Int {
        switch type {
        case .weekly: return 0
        case .monthly: return 1
        case .yearly: return 2
        case .unique: return 3
        }
    }
}

// MARK: - Budget Detail Destination

/// Helper view that resolves PersistentIdentifier to Budget for navigation
private struct BudgetDetailDestination: View {
    let budgetID: PersistentIdentifier
    @Bindable var viewModel: BudgetsViewModel

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let budget = modelContext.model(for: budgetID) as? Budget {
            BudgetDetailView(budget: budget, viewModel: viewModel)
        } else {
            ContentUnavailableView(
                L10n.BudgetDetail.notFound,
                systemImage: "exclamationmark.triangle"
            )
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        BudgetsListView()
    }
    .environment(SceneNavigation())
}

// MARK: - Esqueleto

/// Lo que se ve hasta la primera carga de la lista (YAL-912): el sitio del título de la sección y de tres filas.
private struct BudgetsListSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            barra(ancho: 120, alto: 14)
            ForEach(0..<3, id: \.self) { _ in fila }
        }
        .shimmer()
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("budgets_list_skeleton")
    }

    private var fila: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.md) {
                Circle()
                    .fill(.thSecondaryText.opacity(0.15))
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    barra(ancho: 110, alto: 14)
                    barra(ancho: 150, alto: 10)
                }
                Spacer(minLength: DS.Spacing.sm)
                barra(ancho: 72, alto: 16)
            }
            RoundedRectangle(cornerRadius: DS.Radius.sm)
                .fill(.thSecondaryText.opacity(0.1))
                .frame(height: DS.Sizing.budgetRowProgressBarHeight)
            barra(ancho: 180, alto: 10)
        }
        .padding(DS.Spacing.lg)
        .solidCard(radius: DS.Radius.md)
    }

    private func barra(ancho: CGFloat, alto: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: DS.Radius.sm)
            .fill(.thSecondaryText.opacity(0.15))
            .frame(width: ancho, height: alto)
    }
}
