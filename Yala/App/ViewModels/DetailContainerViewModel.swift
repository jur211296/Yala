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
    /// Leer los movimientos falló y no hay ninguno en memoria: Resumen, Tendencias y Distribución enseñan el mismo error
    /// con «Reintentar» que Registros, y no sus cifras en cero ni «Sin datos aún» (YAL-440, 14-dic-2026). Con los de la
    /// carga anterior en memoria (el fallo fue al recargar), siguen enseñándolos, como la lista (`RecordsListStateLogic`).
    var showsTransactionsLoadError: Bool {
        Self.muestraErrorDeLectura(fallo: transactionsLoadFailed, hayMovimientos: !allTransactions.isEmpty)
    }

    nonisolated static func muestraErrorDeLectura(fallo: Bool, hayMovimientos: Bool) -> Bool { fallo && !hayMovimientos }

    /// `dataVersion` de la última recarga: lo que permite saber si la siguiente trae una mutación nueva.
    private var lastLoadedDataVersion: Int?

    // MARK: - Setup

    func setContext(_ context: ModelContext) {
        if bindContext(context) { loadData() }
    }

    /// Ata el contexto sin leer nada. `true` si es otro que el de antes: quien lo llama debe cargar (Registros lo hace por
    /// tramos, `loadDataInSlices`; Estadísticas sigue con `setContext`, que lee de una vez).
    @discardableResult
    func bindContext(_ context: ModelContext) -> Bool {
        let isNewContext = self.modelContext !== context
        boundStore.bind(context)
        return isNewContext
    }

    /// - Parameter dataVersion: el `SessionState.dataVersion` en el momento de recargar; `nil` lo lee del singleton.
    ///   Inyectable para que los tests no dependan de él.
    func loadData(dataVersion: Int? = nil) {
        guard let context = modelContext else { return }
        let dataVersion = dataVersion ?? SessionState.shared.dataVersion

        // Load transactions
        let transactionsDescriptor = FetchDescriptor<TransactionItem>(
            sortBy: [
                SortDescriptor(\.date, order: .reverse),
                SortDescriptor(\.createdAt, order: .reverse)
            ]
        )
        let fetchedTransactions: [TransactionItem]?
        do {
            #if DEBUG
            if UITestHooks.recordsLoadFails { throw UITestHooks.SimulatedLoadFailure() }
            #endif
            fetchedTransactions = try context.fetch(transactionsDescriptor)
        } catch {
            fetchedTransactions = nil
            #if DEBUG
            print("DetailContainerViewModel: Error loading transactions: \(error)")
            #endif
        }
        publish(fetchedTransactions: fetchedTransactions, context: context, dataVersion: dataVersion)
    }

    /// Lo que lee `loadDataInSlices` en cada tramo: ~20 ms en el iPhone 14 (1.500, el tramo del Panel, eran ~43 ms;
    /// medido el 5-dic-2026), por debajo de los 25 ms de `CesionDelHilo`.
    nonisolated static let transactionSliceSize = 750

    /// La misma carga que `loadData`, con los movimientos leídos por tramos que ceden el hilo entre uno y otro (tirones
    /// 2.3.1 · 6, 5-dic-2026). Leídos de una vez, entrar en Registros con 3.100 registros bloqueaba ~93 ms en el iPhone 14
    /// dentro del `onAppear`. La lectura es la del Panel (`LecturaMovimientosPorTramos`): mismo orden, mismas filas.
    ///
    /// Devuelve `false` si se cortó (tarea cancelada, almacén soltado u otro contexto montado): entonces **no publica
    /// nada**, ni los movimientos ni las tablas pequeñas, y quien la pidió vuelve a pedirla. Con `true` el estado queda
    /// exactamente como lo dejaría `loadData` (`dataGeneration`, `hasLoadedOnce`, `transactionsLoadFailed`).
    func loadDataInSlices(dataVersion: Int? = nil, sliceSize: Int = DetailContainerViewModel.transactionSliceSize) async -> Bool {
        guard let context = modelContext else { return false }
        let dataVersion = dataVersion ?? SessionState.shared.dataVersion
        #if DEBUG
        if UITestHooks.recordsLoadFails {
            publish(fetchedTransactions: nil, context: context, dataVersion: dataVersion)
            return true
        }
        #endif
        let lectura = LecturaMovimientosPorTramos(context: context, tamano: sliceSize)
        repeat {
            // Cede ANTES de cada tramo, también del primero: al entrar, el montaje de la página ya tuvo el hilo ~340 ms
            // (medido) y leer pegado a él alargaba el congelamiento. Un milisegundo y no `Task.yield()`: lo que hace
            // falta es que el run loop atienda toques y pintados.
            do { try await Task.sleep(for: .milliseconds(1)) } catch { return false }
            guard !Task.isCancelled, !boundStore.isDetached, let current = modelContext, current === context else {
                return false
            }
        } while !lectura.leerTramo()
        lastLoadSlices = lectura.tramos
        if let fallo = lectura.fallo {
            #if DEBUG
            print("DetailContainerViewModel: Error loading transactions (tramo \(lectura.tramos)): \(fallo)")
            #endif
            publish(fetchedTransactions: nil, context: context, dataVersion: dataVersion)
        } else {
            publish(fetchedTransactions: lectura.vivos, context: context, dataVersion: dataVersion)
        }
        return true
    }

    /// Tramos de la última `loadDataInSlices` (testigo de `YalaTests/RendimientoRegistros231b/`).
    @ObservationIgnored private(set) var lastLoadSlices = 0

    /// Publica una carga: los movimientos ya leídos (`nil` si la lectura falló) y las tablas pequeñas, que se leen aquí de
    /// una vez. Solo escribe lo que cambia, para no repintar de más.
    private func publish(fetchedTransactions: [TransactionItem]?, context: ModelContext, dataVersion: Int) {
        var changed = false

        // Lo que espera su borrado con «Deshacer» no cuenta en ninguna cifra (`RecordPendingDeletion`).
        if let fetchedTransactions {
            let fetched = RecordPendingDeletion.shared.visible(fetchedTransactions)
            if fetched != allTransactions { allTransactions = fetched; changed = true }
            if transactionsLoadFailed { transactionsLoadFailed = false }
        } else {
            if !transactionsLoadFailed { transactionsLoadFailed = true }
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
