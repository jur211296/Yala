//
//  ScheduledPaymentsView.swift
//  Yala
//
//  Main container view for scheduled payments with tab selection
//

import SwiftData
import SwiftUI

struct ScheduledPaymentsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @Environment(SessionState.self) private var sessionState
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isRootPageShown) private var isRootPageShown

    @Environment(AppPreferences.self) private var appPreferences

    // ViewModel
    @State private var viewModel = ScheduledPaymentsViewModel()
    /// Sube al cerrarse el editor: es cuando se pregunta «¿era de prueba?» (UX 2.2 · L5-5).
    @State private var paymentEditorClosedToken = 0
    /// El pago recién creado, para avisar al cerrar el editor cuándo es su primer pago (UX 2.2 · L10-5).
    @State private var newlySavedPaymentID: UUID?
    /// «Desde un registro» (encargo del 15-nov): el selector de registros que lleva al editor prellenado.
    @State private var showsRecordPicker = false
    /// Lo respondido en el asistente de «Nuevo pago planificado». Vive aquí, en quien presenta la hoja, y se olvida al
    /// cerrarla: el contenido de una hoja puede rehacerse sin cerrarla (`swiftui-ds.md`).
    @State private var newPaymentWizard = AsistentePagoPlanificadoEstado()
    /// Llegaron datos nuevos con Planificación oculta: la próxima aparición recarga (tirones 2.3.1, `PaginaOcultaEspera`).
    @State private var recargaApuntada = false
    /// «Agregar préstamo» (acceso temporal del pie) abre el formulario del préstamo del banco.
    @State private var showsLoanEditor = false

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: DS.Spacing.none) {
                    // Pagos que se repiten: un banner con cuántos encontró Yala en el historial, arriba de la lista
                    // mientras haya algo por responder; la lista va en su hoja (Jürgen, 17-nov).
                    RecurringProposalsBanner { month in
                        viewModel.selectedMonth = month
                        viewModel.recalculateData()
                    }

                    // S2: los pagos que cambiaron de precio o dejaron de cobrarse, con su respuesta en un toque.
                    RecurringChangesCards(
                        onUpdateAmount: { payment, amount in viewModel.updateAmount(payment, to: amount) },
                        onPause: { payment in viewModel.setPaused(payment, paused: true) }
                    )

                    // Ventas en cuotas 2.4: lo que te pagan por algo que vendiste, con su detalle propio.
                    VentasPlanificadosSection()

                    // Tab segmented control
                    tabSelector
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.top, DS.Spacing.md)
                        .padding(.bottom, DS.Spacing.md)

                    // Content - unified view for all tabs
                    ScheduledPaymentsListView(
                        viewModel: viewModel,
                        payments: filteredPaymentsForCurrentTab,
                        tab: viewModel.selectedTab,
                        currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                        onRefresh: { refreshData() },
                        onCreateFromRecord: { showsRecordPicker = true }
                    )

                    // Volver a encender las propuestas o recuperar lo descartado sin banner a la vista (lote S1).
                    RecurringProposalsFooterLink()

                    // Acceso TEMPORAL a «Agregar préstamo» (11-dic-2026): la sección de arriba se retiró y el préstamo se
                    // crea en el asistente cuando entre su pieza («Préstamo del banco»). Hasta entonces, aquí, discreto.
                    if viewModel.selectedTab != .subscriptions {
                        addLoanFooterLink
                    }
                }
                // Sin «+» flotante en esta página (Jürgen, 2-dic-2026): bajo el enlace del pie, solo el aire de siempre.
                .padding(.bottom, DS.Spacing.xxl)
            }
        }
        .yalaScreenBackground(.panel)
        // Crear abre el asistente por pasos, con «Usar formulario» arriba (encargo del 17-nov); editar sigue abriendo el
        // formulario.
        .sheet(isPresented: $viewModel.showPaymentEditor, onDismiss: {
            newPaymentWizard.olvidar()
            paymentEditorClosedToken += 1
            announceFirstPaymentIfNew()
        }) {
            if let payment = viewModel.editingPayment {
                ScheduledPaymentEditorView(payment: payment)
                    .onDisappear {
                        viewModel.editingPayment = nil
                        refreshData()
                    }
            } else {
                NuevoPagoPlanificadoHoja(
                    estado: newPaymentWizard,
                    defaultCategory: viewModel.selectedTab.categoryFilter,
                    alGuardar: { newlySavedPaymentID = $0 },
                    alCerrar: { viewModel.showPaymentEditor = false }
                )
                    .onDisappear {
                        refreshData()
                    }
            }
        }
        .sheet(isPresented: $showsLoanEditor, onDismiss: { refreshData() }) {
            PrestamoBancoEditorView(payment: nil)
        }
        .sheet(isPresented: $showsRecordPicker, onDismiss: { refreshData() }) {
            // «Reusar»: grande desde el principio, como Registros (encargo del 17-nov).
            RecurringRecordPickerSheet()
                .presentationDetents([.large])
        }
        // «¿Era de prueba?» del primer pago, al cerrar el editor y aquí mismo (UX 2.2 · L5-5).
        .practiceCleanupPrompt(for: [.scheduledPayment], editorClosedToken: paymentEditorClosedToken) { refreshData() }
        .appliesPendingRemoteChanges(sessionState)
        .onAppear {
            viewModel.setContext(modelContext)
            cargarLoApuntado()
            viewModel.calculatePaymentData(payments: viewModel.allPayments)

            // Auto-open editor from setup checklist — routed via AppRouter now.
        }
        .onDisappear {
            viewModel.cancelRecalculation()
        }
        .onChange(of: scenePhase) { _, phase in
            viewModel.setBackground(phase != .active)
        }
        .onChange(of: viewModel.selectedTab) { _, _ in
            viewModel.recalculateData()
        }
        .onChange(of: viewModel.selectedMonth) { _, _ in
            viewModel.recalculateData()
        }
        // Tirones 2.3.1: con Planificación oculta, los datos nuevos se apuntan y se recargan al volver a la vista.
        .modifier(RecargaApuntadaAlVolver(
            dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown,
            recargaApuntada: $recargaApuntada, recargar: refreshData))
        .modifier(ScheduledPaymentAlertOpening(viewModel: viewModel))
        .navigationDestination(for: PersistentIdentifier.self) { paymentID in
            ScheduledPaymentDetailDestination(paymentID: paymentID, viewModel: viewModel)
                .announcesShownInDetailColumn()
        }
        .navigationDestination(for: VentaRuta.self) { ruta in
            VentaCuotasDetailView(id: ruta.id)
                .announcesShownInDetailColumn()
        }
        // Peek first so we only drain intents this view handles —
        // BudgetsListView shares the .planning consumer.
        .routerConsumer(.planning) {
            if case .autoOpenScheduledEditor = AppRouter.shared.peekNext(for: .planning, in: navigation.id) {
                _ = AppRouter.shared.drainNext(for: .planning, in: navigation.id)
                viewModel.editingPayment = nil
                viewModel.showPaymentEditor = true
            }
        }
    }

    // MARK: - Tab Selector

    private var tabSelector: some View {
        // El nombre es lo que VoiceOver lee del segmentado: decía «Tab» (lote 04 de mejoras necesarias 2.3).
        Picker(L10n.Scheduled.Tab.pickerLabel, selection: $viewModel.selectedTab) {
            ForEach(ScheduledPaymentsTab.allCases) { tab in
                Text(tab.localizedName).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        // Un segmentado no pasa el título del `Picker` a accesibilidad (medido en el árbol: etiqueta vacía).
        .accessibilityLabel(L10n.Scheduled.Tab.pickerLabel)
        .accessibilityIdentifier("scheduled_tab_picker")
    }


    // MARK: - Préstamo (acceso temporal)

    private var addLoanFooterLink: some View {
        // El mismo peso que el enlace de «Pagos que se repiten» de arriba: gris, pequeño, a la altura de un dedo.
        Button { showsLoanEditor = true } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "plus.circle")
                    .accessibilityHidden(true)
                Text(Cuotas24Text.prestamoAdd)
            }
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prestamo_add_button")
        .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Filtered Payments

    private var filteredPaymentsForCurrentTab: [ScheduledPayment] {
        // Las ventas en cuotas van en su sección («Por cobrar · ventas»), no repetidas en la lista.
        let pagos = VentasEnFlujo.sinVentas(viewModel.allPayments)
        switch viewModel.selectedTab {
        case .all:
            return pagos
        case .recurring:
            return viewModel.getRecurringPayments(from: pagos)
        case .subscriptions:
            return viewModel.getSubscriptions(from: pagos)
        }
    }

    // MARK: - Data Management

    private func refreshData() {
        viewModel.reloadAndRecalculate()
    }

    /// La aparición recarga lo que se apuntó oculta, antes de calcular (`calculatePaymentData` solo calcula).
    private func cargarLoApuntado() {
        guard recargaApuntada else { return }
        recargaApuntada = false
        viewModel.loadPayments()
    }

    /// «Listo. Primer pago: 1 de noviembre · Ver» (UX 2.2 · L10-5, opción B). Si el primer pago cae otro mes, la lista de
    /// este no cambia y la persona creía que no se había guardado; «Ver» la lleva a ese mes.
    private func announceFirstPaymentIfNew() {
        guard let id = newlySavedPaymentID else { return }
        newlySavedPaymentID = nil
        let descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
        let payment: ScheduledPayment
        do {
            guard let found = try modelContext.fetch(descriptor).first else { return }
            payment = found
        } catch {
            #if DEBUG
            print("ScheduledPaymentsView: Error: \(error)")
            #endif
            return
        }
        let firstDate = payment.nextDueDate
        DraftDiscardUndoNotice.show(
            message: L10n.UXL10.savedFirstPayment(ScheduledPaymentDateText.dayMonthLong(firstDate)),
            systemImage: "checkmark.circle",
            undoTitle: L10n.UXL10.savedView,
            noticeIdentifier: "scheduled_saved_notice",
            undoIdentifier: "scheduled_saved_view"
        ) {
            viewModel.selectedMonth = firstDate
            viewModel.recalculateData()
        }
    }
}

/// Abre el pago de un recordatorio tocado (`SceneNavigation.pendingScheduledPaymentID`, UX 2.2 · L10-13): vuelve al mes
/// en curso y empuja su detalle. Prepara él mismo el contexto del ViewModel: su `onAppear` puede correr antes que el de
/// la lista (la trampa que midió el lote 9 con las alertas de presupuesto).
private struct ScheduledPaymentAlertOpening: ViewModifier {
    @Bindable var viewModel: ScheduledPaymentsViewModel

    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @State private var openedPayment: ScheduledPaymentNavigationID?

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $openedPayment) { navID in
                ScheduledPaymentDetailDestination(paymentID: navID.id, viewModel: viewModel)
                    .announcesShownInDetailColumn()
            }
            .onAppear { openPendingIfAny() }
            .onChange(of: navigation.pendingScheduledPaymentID) { _, _ in openPendingIfAny() }
    }

    private func openPendingIfAny() {
        guard let paymentID = navigation.pendingScheduledPaymentID else { return }
        navigation.pendingScheduledPaymentID = nil
        viewModel.setContext(modelContext)
        viewModel.loadPayments()
        guard let payment = viewModel.allPayments.first(where: { $0.id == paymentID }) else { return }
        viewModel.selectedMonth = Date.now
        // Una vuelta del main actor después: el recordatorio llega con la pestaña de Pagos montándose en ese mismo
        // instante (cambia el chip de Planificación), y un empuje pedido en su primer `onAppear` se perdía sin aviso
        // (medido con `-uitest-scheduled-alert-tap`).
        let navID = ScheduledPaymentNavigationID(id: payment.persistentModelID)
        Task { @MainActor in
            openedPayment = navID
        }
    }
}

/// Identidad del pago abierto desde un recordatorio, para `navigationDestination(item:)`.
struct ScheduledPaymentNavigationID: Hashable, Identifiable {
    let id: PersistentIdentifier
}

// MARK: - Detail Destination Helper

/// Helper view that resolves PersistentIdentifier to ScheduledPayment for navigation
private struct ScheduledPaymentDetailDestination: View {
    let paymentID: PersistentIdentifier
    @Bindable var viewModel: ScheduledPaymentsViewModel

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let payment = modelContext.model(for: paymentID) as? ScheduledPayment {
            ScheduledPaymentDetailView(payment: payment, viewModel: viewModel)
                // Mismo caso que el presupuesto: en la columna de detalle la vista se reutiliza al abrir otro pago, y
                // sus `@State` (los registros enlazados de la `.task`, la ocurrencia elegida) serían del anterior.
                .id(paymentID)
        } else {
            ContentUnavailableView(
                NSLocalizedString("scheduled.detail.not.found", comment: "Payment not found"),
                systemImage: "exclamationmark.triangle"
            )
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ScheduledPaymentsView()
    }
    .environment(SceneNavigation())
}
