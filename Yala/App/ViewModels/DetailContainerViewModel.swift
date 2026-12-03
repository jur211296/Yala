//
//  DetailContainerViewModel.swift
//  Yala
//
//  ViewModel para DetailContainerView - maneja carga de datos para Statistics tabs.
//  Refactor D.8: @Query → ViewModel
//

import Foundation
import SwiftData

@MainActor
@Observable
final class DetailContainerViewModel {

    // MARK: - Dependencies

    /// Card 7e60: atado al almacén con el que se dio (`BoundStoreContext`); con otro almacén montado se lee `nil`.
    private var boundStore = BoundStoreContext()
    private var modelContext: ModelContext? { boundStore.liveContext }

    /// El almacén de este ViewModel ya no es el montado: quien recalcule con sus arrays (filas de ese almacén) para.
    var isDetachedFromMountedStore: Bool { boundStore.isDetached }

    // MARK: - Data

    private(set) var allTransactions: [TransactionItem] = []
    private(set) var accounts: [Account] = []
    private(set) var categories: [Category] = []
    private(set) var allSubcategories: [Subcategory] = []
    private(set) var tags: [Tag] = []
    private(set) var budgets: [Budget] = []
    private(set) var scheduledPayments: [ScheduledPayment] = []

    /// Avanza cuando una recarga del store trae algo nuevo. Es la señal de «los datos cambiaron» para quien precalcula a
    /// partir de estos arrays (hoy, Distribución).
    ///
    /// Los arrays solos no sirven de señal: editar el importe de un movimiento deja las MISMAS filas,
    /// `fetched != allTransactions` da `false` y nada aguas abajo se entera. Por eso cuenta también `dataVersion`, que
    /// todo mutador sube (alta, edición, borrado, ediciones masivas, sync). Observar `dataVersion` directamente tampoco
    /// vale: salta 150 ms antes de esta recarga (el debounce del contenedor) y quien lo mirara leería los arrays viejos.
    ///
    /// **No avanza en una recarga que no trae nada.** El contenedor recarga dos veces por alta —al guardar, por
    /// `dataVersion`, y al cerrar la pantalla de éxito, por el `onDisappear` del sheet— y también al cerrar un sheet sin
    /// guardar o al volver de segundo plano. Avanzar en cada una recalcularía Distribución más veces por gesto que el
    /// `.count` al que sustituye (medido: el Sankey pasaba de 1 a 2 por alta).
    private(set) var dataGeneration = 0
    /// Ya hubo una carga del store. Antes de ella no hay cuentas en memoria y «lo que falta» no se puede afirmar.
    private(set) var hasLoadedOnce = false
    /// La última lectura de los movimientos falló (decisión 78 de 2.3). Con la lista vacía, Registros enseña el error y
    /// «Reintentar» en vez de «Sin registros»; una lectura buena lo apaga.
    private(set) var transactionsLoadFailed = false

    /// `dataVersion` de la última recarga: lo que permite saber si la siguiente trae una mutación nueva.
    private var lastLoadedDataVersion: Int?

    // MARK: - Setup

    func setContext(_ context: ModelContext) {
        let isNewContext = self.modelContext !== context
        boundStore.bind(context)
        if isNewContext { loadData() }
    }

    /// - Parameter dataVersion: el `SessionState.dataVersion` en el momento de recargar; `nil` lo lee del singleton.
    ///   Inyectable para que los tests no dependan de él.
    func loadData(dataVersion: Int? = nil) {
        guard let context = modelContext else { return }
        let dataVersion = dataVersion ?? SessionState.shared.dataVersion
        var changed = false

        // Load transactions
        let transactionsDescriptor = FetchDescriptor<TransactionItem>(
            sortBy: [
                SortDescriptor(\.date, order: .reverse),
                SortDescriptor(\.createdAt, order: .reverse)
            ]
        )
        do {
            // Lo que espera su borrado con «Deshacer» no cuenta en ninguna cifra (`RecordPendingDeletion`).
            #if DEBUG
            if UITestHooks.recordsLoadFails { throw UITestHooks.SimulatedLoadFailure() }
            #endif
            let fetched = RecordPendingDeletion.shared.visible(try context.fetch(transactionsDescriptor))
            if fetched != allTransactions { allTransactions = fetched; changed = true }
            if transactionsLoadFailed { transactionsLoadFailed = false }
        } catch {
            if !transactionsLoadFailed { transactionsLoadFailed = true }
            #if DEBUG
            print("DetailContainerViewModel: Error loading transactions: \(error)")
            #endif
        }

        // Load accounts
        let accountsDescriptor = FetchDescriptor<Account>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let fetched = try context.fetch(accountsDescriptor)
            if fetched != accounts { accounts = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading accounts: \(error)")
            #endif
        }

        // Load categories
        let categoriesDescriptor = FetchDescriptor<Category>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        do {
            let fetched = try context.fetch(categoriesDescriptor)
            if fetched != categories { categories = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading categories: \(error)")
            #endif
        }

        // Load subcategories
        let subcategoriesDescriptor = FetchDescriptor<Subcategory>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let fetched = try context.fetch(subcategoriesDescriptor)
            if fetched != allSubcategories { allSubcategories = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading subcategories: \(error)")
            #endif
        }

        // Load tags
        let tagsDescriptor = FetchDescriptor<Tag>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let fetched = try context.fetch(tagsDescriptor)
            if fetched != tags { tags = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading tags: \(error)")
            #endif
        }

        // Load budgets (for Insights commitments section)
        let budgetsDescriptor = FetchDescriptor<Budget>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let fetched = try context.fetch(budgetsDescriptor)
            if fetched != budgets { budgets = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading budgets: \(error)")
            #endif
        }

        // Load scheduled payments (for Insights commitments section)
        let paymentsDescriptor = FetchDescriptor<ScheduledPayment>(
            sortBy: [SortDescriptor(\.nextDueDate)]
        )
        do {
            // Un pago que espera su borrado con «Deshacer» no cuenta (`ScheduledPaymentPendingDeletion`).
            let fetched = ScheduledPaymentPendingDeletion.shared.visible(try context.fetch(paymentsDescriptor))
            if fetched != scheduledPayments { scheduledPayments = fetched; changed = true }
        } catch {
            #if DEBUG
            print("DetailContainerViewModel: Error loading scheduled payments: \(error)")
            #endif
        }

        if dataVersion != lastLoadedDataVersion {
            lastLoadedDataVersion = dataVersion
            changed = true
        }
        if changed { dataGeneration &+= 1 }
        if !hasLoadedOnce { hasLoadedOnce = true }
    }

    // MARK: - Computed Properties

    /// Se puede registrar: hay cuenta y alguna subcategoría que elegir. La misma regla que el Panel.
    var canUseVoiceInput: Bool {
        quickActionsState == .ready
    }

    /// Qué falta para registrar (card 7jfp): la regla del Panel, `PanelQuickActionsGateLogic`. Antes contaba también las
    /// subcategorías de sistema de Grupos, que el selector no ofrece, y el «+» salía activo sin nada que elegir.
    var quickActionsState: PanelQuickActionsGateLogic.State {
        PanelQuickActionsGateLogic.state(
            hasActiveAccount: accounts.contains { !$0.isArchived },
            hasVisibleSubcategory: PanelQuickActionsGateLogic.hasPickableSubcategory(allSubcategories)
        )
    }

    /// Lo que la fila y el flotante enseñan como «falta»: nada hasta la primera carga, para no hacer destellar «Crea tu
    /// primera cuenta» antes de leer las cuentas (mientras, salen apagados, como antes).
    var visibleMissingStep: PanelQuickActionsGateLogic.State {
        hasLoadedOnce ? quickActionsState : .ready
    }

    /// «Crear categorías» fuera del Panel: crea las de siempre si no hay ninguna propia, o pide abrir Ajustes ›
    /// Categorías. Igual que `PanelViewModel.createCategoriesAction()`.
    func createCategoriesAction() -> PanelQuickActionsGateLogic.CreateCategoriesAction {
        let action = PanelQuickActionsGateLogic.createCategoriesAction(
            userCategoryCount: categories.filter { !$0.isSystem }.count)
        guard action == .seedDefaults, let context = modelContext else { return action }
        if seedDefaultCategoriesOnUserRequest(in: context) {
            SessionState.shared.incrementDataVersion()
        }
        return action
    }

    /// Compute date range of all transactions (for custom period picker limits)
    ///
    /// Una pasada (mínimo y máximo), no un `sorted()`: Registros y Estadísticas lo leen en su `body`, así que corre en
    /// cada repintado sobre todo el histórico (2026-10-30, encargo `eficiencia-carga-por-vista`). Mismo resultado.
    ///
    /// Desde el 2-dic-2026 (fluidez del Panel y del scroll) se guarda con la `dataGeneration` que lo calculó: la pasada
    /// leía la fecha de SwiftData de cada movimiento en cada repintado (~26 ms con 16.004 en el iPhone 14, y Registros
    /// repinta al desplazarse). Toda recarga que cambie una fecha cambia la generación (edición en sitio incluida, por
    /// `dataVersion`), así que lo guardado nunca es de otros datos. Sin movimientos no se guarda: «hoy» cambia.
    func computeTransactionDateRange() -> (start: Date, end: Date) {
        if let cached = cachedDateRange, cached.generation == dataGeneration, !allTransactions.isEmpty {
            return cached.range
        }
        guard var start = allTransactions.first?.date else { return (Date.now, Date.now) }
        var end = start
        for tx in allTransactions.dropFirst() {
            let date = tx.date
            if date < start { start = date }
            if date > end { end = date }
        }
        dateRangeComputations &+= 1
        cachedDateRange = (dataGeneration, (start, end))
        return (start, end)
    }

    @ObservationIgnored private var cachedDateRange: (generation: Int, range: (start: Date, end: Date))?
    /// Cuántas veces recorrió el historial de verdad (testigo de `YalaTests/FluidezPanelScroll/`).
    @ObservationIgnored private(set) var dateRangeComputations = 0
}
