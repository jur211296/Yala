//
//  RecordsViewModel.swift
//  Yala
//
//  Created by Yala - Records Feature.
//

import Foundation
import OSLog
import SwiftData
import SwiftUI

// MARK: - Records ViewModel

/// ViewModel for the Records list view
/// Manages filter state, selection, and computed data
@MainActor
@Observable
final class RecordsViewModel: Filterable {

    // DIAG (caso "registro de grupo desaparece al clasificar"). Quitar tras QA.
    private static let diagLogger = Logger(subsystem: "com.yala", category: "GroupBridge")

    // MARK: - Filter State (SSOT: Read/Write from SessionState.shared)

    /// Selected accounts for filtering
    var selectedAccounts: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedAccountIDs }
        set { SessionState.shared.selectedAccountIDs = newValue }
    }

    /// Selected categories for filtering
    var selectedCategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedCategoryIDs }
        set { SessionState.shared.selectedCategoryIDs = newValue }
    }

    /// Selected subcategories for filtering
    var selectedSubcategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedSubcategoryIDs }
        set { SessionState.shared.selectedSubcategoryIDs = newValue }
    }

    /// Selected needs for filtering
    var selectedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.selectedNeeds }
        set { SessionState.shared.selectedNeeds = newValue }
    }

    /// Selected transaction natures for filtering (empty = all)
    /// Used for income/expense filter chips
    var selectedTransactionNatures: Set<TransactionNature> {
        get { SessionState.shared.selectedTransactionNatures }
        set { SessionState.shared.selectedTransactionNatures = newValue }
    }

    /// Selected tags for filtering
    var selectedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedTags }
        set { SessionState.shared.selectedTags = newValue }
    }

    /// Transaction type filter (local - not shared between views)
    var transactionTypeFilter: TransactionTypeFilter = .all

    /// El que filtra y se pinta: en «Solo gastos» el tipo no se elige, así que no cuenta.
    var effectiveTransactionTypeFilter: TransactionTypeFilter {
        SessionState.shared.isExpensesOnlyMode ? .all : transactionTypeFilter
    }

    /// Amount filter condition
    var amountCondition: AmountFilterCondition {
        get { SessionState.shared.amountCondition }
        set { SessionState.shared.amountCondition = newValue }
    }

    /// Period filter (unified with Trends)
    var period: DetailPeriod {
        get { SessionState.shared.selectedPeriod }
        set { SessionState.shared.selectedPeriod = newValue }
    }

    /// Custom date range (synced from SessionState)
    var customDateRange: DateInterval? {
        get { SessionState.shared.customDateRange }
        set { SessionState.shared.customDateRange = newValue }
    }

    /// Selected currencies for filtering
    var selectedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.selectedCurrencies }
        set { SessionState.shared.selectedCurrencies = newValue }
    }

    /// Search text for note filtering
    var searchText: String {
        get { SessionState.shared.searchText }
        set { SessionState.shared.searchText = newValue }
    }

    /// Exclude mode for entity filters
    var excludedAccounts: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedAccountIDs }
        set { SessionState.shared.excludedAccountIDs = newValue }
    }

    var excludedCategories: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedCategoryIDs }
        set { SessionState.shared.excludedCategoryIDs = newValue }
    }

    var excludedSubcategories: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedSubcategoryIDs }
        set { SessionState.shared.excludedSubcategoryIDs = newValue }
    }

    var excludedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.excludedNeeds }
        set { SessionState.shared.excludedNeeds = newValue }
    }

    var excludedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedTags }
        set { SessionState.shared.excludedTags = newValue }
    }

    var excludedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.excludedCurrencies }
        set { SessionState.shared.excludedCurrencies = newValue }
    }

    var sharedExpenseFilter: SharedExpenseFilter = .all

    // MARK: - UI State

    /// Whether search bar is expanded
    var isSearchExpanded: Bool = false

    /// Whether selection mode is active
    var isSelectionMode: Bool = false

    /// Selected record IDs for bulk actions
    var selectedRecordIDs: Set<PersistentIdentifier> = []

    /// Whether "identify duplicates" mode is active (ephemeral, per-view — resets on view/tab change)
    var duplicateModeActive: Bool = false

    /// Registros de un comercio (Estadísticas › Resumen, opción B): efímero como el modo duplicados. Lo pone el Resumen
    /// al tocar un gasto hormiga y se quita al salir del chip Registros o con la ✕ de su cápsula.
    var merchantFilter: RecordsMerchantFilter?

    /// Which fields must match for two records to count as duplicates (default: all 4)
    var duplicateCriteria = RecordsDuplicateLogic.Criteria(
        amount: true, note: true, subcategory: true, date: true
    )

    /// Modo duplicados (L8-11): los grupos que casan entre sí, cada uno con el que se queda delante. Vacío fuera del
    /// modo. Los calcula `applyFilters` sobre lo ya filtrado.
    private(set) var duplicateGroups: [[TransactionItem]] = []
    /// «2 posibles duplicados en 1 grupo».
    private(set) var duplicateTally = RecordsDuplicateLogic.Tally(duplicates: 0, groups: 0)
    private var duplicateCandidateGroups: [[RecordsDuplicateLogic.Candidate<PersistentIdentifier>]] = []

    /// «Quitar repetidos»: lo que va a borrar, medido al tocar el botón (la confirmación lo cuenta).
    private(set) var duplicateRemovalPlan = RecordsDuplicateLogic.RemovalPlan<PersistentIdentifier>(
        toDelete: [], keptGroupRecords: 0
    )
    var isConfirmingDuplicateRemoval = false
    /// Sube en cada «Quitar repetidos» confirmado que borra algo. La vista anima con él (card 0mzg): el borrado en bloque
    /// quita más filas de las que `animatesRowEdits` funde, y sin esto la lista pasaba al vacío en seco.
    private(set) var duplicateRemovalCount = 0

    /// Sheet states
    var showFiltersSheet: Bool = false
    var showNewTransaction: Bool = false
    var showEditTransaction: Bool = false
    var showTransactionDetail: Bool = false
    var editingTransaction: TransactionItem?

    /// Difiere la limpieza de `editingTransaction` cuando el detalle cede el paso
    /// al editor (botón Editar): el detalle se cierra y el padre, en su `onDismiss`,
    /// consume este flag para presentar NewTransactionView con la misma TX.
    private var pendingEditAfterDetail = false

    /// Registro abierto en la columna de detalle (ventana ancha). Vive aquí, fuera del
    /// `NavigationSplitView`, para que sobreviva a un redimensionado: si la ventana se estrecha,
    /// el split se pliega y lo enseña empujado.
    var openRecordID: PersistentIdentifier?

    /// `true` cuando la vista que monta este VM tiene columna de detalle y la ventana es ancha.
    /// Lo escriben, con el size class de la ventana, `RecordsStandaloneView` (columna del split) y
    /// `DetailContainerView` (panel de Estadísticas › Registros). En compacta, la hoja de siempre.
    var opensDetailInColumn = false

    // MARK: - Vista calendario

    /// Lista o calendario, el día elegido y el mes a la vista. Viven aquí y no en `RecordsTabView`: en el iPad la vista
    /// calendario pasa la página de Registros a una sola columna (decisión 66 de 2.3), el split se pliega y vuelve a
    /// montar la lista; como estado de la vista, el calendario volvía a «Lista» en el acto.
    var recordsViewMode: RecordsViewMode = .list
    var selectedCalendarDay: Date?
    var calendarMonth: Date = .now

    /// Menú contextual y teclado (iPad, fase 3): el editor se abre ya en modo «duplicar». Lo limpian los hosts al
    /// cerrarse el editor, junto con `editingTransaction`.
    var editorStartsAsDuplicate = false

    /// «Editar» del aviso tras guardar un registro (UX 2.2 · L2-5): la misma hoja de editar de siempre.
    var savedRecordEditorOpener: SavedRecordEditorOpener {
        SavedRecordEditorOpener { [weak self] record in
            guard let self else { return }
            self.editingTransaction = record
            self.editorStartsAsDuplicate = false
            self.showEditTransaction = true
        }
    }

    /// Menú contextual y ⌫: el registro que espera la confirmación de borrado.
    var pendingDeleteRecordID: PersistentIdentifier?
    var isConfirmingSingleDelete = false
    /// Las devoluciones que se quedarían sin su gasto: de la fila que espera confirmación y de lo elegido. Se miden al pedir el
    /// borrado, no en el `body`.
    var pendingDeleteRefunds: DevolucionesAlEliminar?
    var bulkDeleteRefunds: DevolucionesAlEliminar?

    /// Menú contextual: el registro al que se le elige otra categoría.
    var categoryChangeRecord: TransactionItem?

    /// Menú contextual «Hacer recurrente» (encargo del 15-nov): el registro con el que se abre el editor de recurrentes.
    var recurringFromRecord: TransactionItem?

    /// ↑↓: el día que enseña la vista calendario, si hay uno elegido. Lo escribe `RecordsTabView`, que es quien filtra
    /// la lista por él (`displayedGroups`); sin él, las flechas abrirían registros que no se ven.
    var keyboardDayFilter: Date?

    /// Mensaje de error surfaceado por `BulkEditSheet` cuando una operación bulk rechaza
    /// la mutación (e.g., subcategoría sobre transferencias).
    var bulkUpdateError: String?

    // MARK: - Computed Data

    /// Grouped records by date (pre-computed for performance)
    var groupedRecords: [(date: Date, records: [TransactionItem])] = [] {
        // Cualquier escritura —`applyFilters`, «Quitar repetidos», un test— deja viejo lo que la lista guardó por meses.
        didSet { groupedRecordsRevision &+= 1 }
    }

    /// Cuántas veces se escribió `groupedRecords`: la firma de `monthSections`. Sin observar: no repinta nada.
    @ObservationIgnored private var groupedRecordsRevision = 0

    /// Firma de la lista por meses: qué `groupedRecords` y en qué divisa se sumó lo gastado.
    struct MonthSectionsKey: Equatable {
        let revision: Int
        let currencyCode: String
    }

    /// La lista por meses con lo gastado de cada día (tirones 2.3.1). Sin observar: guardarla no repinta la lista.
    @ObservationIgnored private var monthSectionsMemory =
        StatisticsPageMemory<MonthSectionsKey, [RecordsMonthSectionsLogic.Month<TransactionItem>]>()

    /// Cuántas veces la lista tuvo que calcular sus meses por su cuenta (testigo de `RegistrosMesesGuardadosTests`).
    @ObservationIgnored private(set) var monthSectionsComputations = 0

    /// La lista por meses (decisión 17 de 2.3) con lo gastado de cada día, para `RecordsTabView`.
    ///
    /// Se agrupaba y se sumaba dentro del `body`: 80-106 ms por evaluación con 3.100 registros en el iPhone 14, en cada
    /// repintado (tirones de 2.3.1, encargo 3). Ahora `applyFilters` la deja hecha en la pasada del resumen, que ya lee
    /// las mismas propiedades con la misma regla; aquí solo se calcula si `groupedRecords` cambió por otro camino
    /// (quitar repetidos) o con otra divisa, con la regla de siempre (`DailySpendingCalculator.dayTotals`).
    ///
    /// Lo gastado del día deja de observar cada registro (regla de `swiftui-ds.md`): se refresca por los mismos caminos
    /// que el resumen del hero, que ya estaba guardado así (`applyFilters` tras cada `dataVersion`).
    func monthSections(
        currencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [RecordsMonthSectionsLogic.Month<TransactionItem>] {
        let key = MonthSectionsKey(revision: groupedRecordsRevision, currencyCode: currencyCode)
        if let stored = monthSectionsMemory.recall(key) { return stored }
        monthSectionsComputations += 1
        let adjustment = statsAdjustment
        let months = RecordsMonthSectionsLogic.months(groupedRecords) { records in
            DailySpendingCalculator.dayTotals(
                records: records, adjustment: adjustment, currencyCode: currencyCode, converter: converter
            ).expense
        }
        monthSectionsMemory.remember(months, for: key)
        return months
    }

    /// `true` desde el primer `applyFilters`. Antes, una lista vacía no quiere decir «sin registros» sino «aún no se ha
    /// filtrado», y la pantalla no enseña el vacío (card C7: «Sin registros» salía un instante antes de cargar).
    private(set) var hasAppliedFilters = false

    /// Con qué se publicó la última pasada por tramos (tirones 2.3.1 · 7): con la misma firma, volver a Registros no la
    /// repite. `nil` hasta la primera, y tras cualquier cambio de la lista que no pase por la pasada.
    private var ultimaFirmaPasada: RegistrosPasadaFirma?
    /// Cuántas pasadas por tramos se calcularon de verdad. Lo leen los tests de `Rendimiento231b7`.
    private(set) var pasadasCalculadas = 0

    /// Proyección "mi parte" (neto) de los gastos de grupo bridgeados, construida en `applyFilters`
    /// desde el set AMPLIO. La consumen el chip de resumen y el calendario (DailySpendingCalculator).
    private(set) var statsAdjustment: GroupBridgeStatsAdjustment = .none

    /// Los tres números del resumen de Registros más la marca «≈» de cada uno.
    ///
    /// Era una tupla de tres `Double`. Pasa a struct al ganar las señales: seis elementos sin
    /// nombre en el punto de asignación es donde se cruzan dos campos del mismo tipo sin que
    /// nada se ponga rojo.
    struct RecordsSummary: Equatable {
        var balance: Double = 0
        var income: Double = 0
        var expense: Double = 0

        /// Las tres van **por lado**, igual que en `CashFlowSummary` y por el mismo motivo: la
        /// pantalla pinta los tres números por separado, y una señal única le pondría «≈» al
        /// total de ingresos por culpa de un gasto mal convertido.
        var incomeIsApproximate: Bool = false
        var expenseIsApproximate: Bool = false
        var balanceIsApproximate: Bool = false
    }

    /// Cached summary - updated when groupedRecords changes
    var recordsSummary = RecordsSummary()

    /// Total count of filtered records
    var filteredCount: Int {
        groupedRecords.reduce(0) { $0 + $1.records.count }
    }

    // MARK: - Computed Properties

    /// Build FilterCriteria including transactionTypeFilter (Records-specific, not in Filterable)
    private var currentCriteria: FilterCriteria {
        var c = filterCriteria
        c.transactionTypeFilter = effectiveTransactionTypeFilter
        return c
    }

    /// Whether any filter is active (for UI indicator)
    var hasActiveFilters: Bool { currentCriteria.hasActiveFilters }

    /// Whether transaction nature filter shows a chip (exactly 1 selected)
    var hasTransactionNatureFilter: Bool {
        selectedTransactionNatures.count == 1
    }

    /// Number of active filter types (for badge)
    var activeFilterCount: Int { currentCriteria.activeFilterCount }

    // MARK: - Initialization

    init() {}

    /// Initialize with context from Panel
    init(context: RecordsFilterContext) {
        if let accountID = context.accountID {
            selectedAccounts = [accountID]
        }
        if let categoryID = context.categoryID {
            selectedCategories = [categoryID]
        }
        if let need = context.need {
            selectedNeeds = [need]
        }
        // Note: period is NOT set here because it's a computed property that writes to SessionState.
        // Setting it would overwrite the user's period selection. The period comes from SessionState directly.
        if let type = context.transactionType {
            self.transactionTypeFilter = type
        }
        if let search = context.searchText, !search.isEmpty {
            self.searchText = search
        }
    }

    // MARK: - Filter Application

    /// Apply all filters and group results by date
    func applyFilters(
        transactions: [TransactionItem],
        accounts: [Account],
        categories: [Category],
        tags: [Tag],
        context: ModelContext,
        currencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) {
        // Proyección "mi parte" desde el set AMPLIO (con AMBAS hermanas del bridge, antes de
        // cualquier filtro por cuenta/tag) — cierra el edge account-filter.
        // La pasada de una vez no guarda firma: la siguiente por tramos recalcula.
        ultimaFirmaPasada = nil
        statsAdjustment = GroupBridgeStatsAdjustment.build(from: transactions, context: context)
        let criteria = filterPassCriteria(tags: tags)
        let eligibleTransactions = transactions.filter(eligibilityRule(for: transactions))

        // Use FilterService for filtering and grouping
        groupedRecords = FilterService.filterAndGroup(
            transactions: eligibleTransactions,
            criteria: criteria
        )
        finishApplyingFilters(eligibleCount: eligibleTransactions.count, currencyCode: currencyCode, converter: converter)
    }

    /// La misma pasada que `applyFilters`, por tramos que ceden el hilo (tirones de 2.3.1, encargo 3).
    ///
    /// Medido en el iPhone 14 con 3.100 registros: entrar en Registros filtraba todo de una vez en el `onAppear` (178 ms)
    /// y lo pegaba al repintado de la lista. Aquí la proyección de grupos, el filtro de elegibilidad, los filtros de la
    /// persona y la agrupación ceden el hilo cada ~25 ms (`CesionDelHilo`, el molde del Panel), y lo calculado se publica
    /// junto al final, como en `applyFilters`: si la cesión se corta (otra petición, la app se fue), no se publica nada y
    /// la pantalla sigue con lo de antes. Las reglas son las mismas piezas que usa `applyFilters`; el resultado, el mismo.
    func applyFiltersInSteps(
        transactions: [TransactionItem],
        tags: [Tag],
        context: ModelContext,
        currencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared,
        cesion: CesionDelHilo
    ) async throws {
        // Volver sin que nada haya cambiado no repite la pasada (tirones 2.3.1 · 7): lo que se ve ya es lo que saldría.
        let firma = firmaDeLaPasada(transactions: transactions, tags: tags, currencyCode: currencyCode)
        if RegistrosPasadaFirma.puedeSaltar(
            ultima: ultimaFirmaPasada, actual: firma, yaPublicada: hasAppliedFilters,
            hayCambiosSinGuardar: context.hasChanges
        ) {
            cesion.cerrar()
            return
        }
        pasadasCalculadas += 1
        let adjustment = GroupBridgeStatsAdjustment.build(from: transactions, context: context)
        try await cesion.cederSiToca()
        let criteria = filterPassCriteria(tags: tags)
        let eligibleTransactions = try await cesion.filtrar(transactions, eligibilityRule(for: transactions))
        let filtered = try await cesion.porTrozos(eligibleTransactions, tamano: 512) {
            FilterService.filter(transactions: $0, criteria: criteria)
        }
        try await cesion.cederSiToca()
        let grouped = FilterService.groupByDate(filtered)
        // El resumen y la lista por meses, en su propio tramo: juntos con la agrupación pasaban del límite.
        try await cesion.ceder()
        statsAdjustment = adjustment
        groupedRecords = grouped
        finishApplyingFilters(eligibleCount: eligibleTransactions.count, currencyCode: currencyCode, converter: converter)
        // Si algo cambió mientras cedía, lo publicado no corresponde a la firma del principio: la siguiente vuelta recalcula.
        let alPublicar = firmaDeLaPasada(transactions: transactions, tags: tags, currencyCode: currencyCode)
        ultimaFirmaPasada = alPublicar == firma ? firma : nil
        cesion.cerrar()
    }

    /// Lo que lee la pasada por tramos, para no repetirla si no cambió (`RegistrosPasadaFirma`).
    private func firmaDeLaPasada(transactions: [TransactionItem], tags: [Tag], currencyCode: String) -> RegistrosPasadaFirma {
        let pendiente = RecordPendingDeletion.shared
        return RegistrosPasadaFirma(
            criteria: filterPassCriteria(tags: tags),
            dataVersion: SessionState.shared.dataVersion,
            storeSaves: StoreSaveCounter.shared.count,
            registros: transactions.count,
            etiquetas: tags.count,
            borradoPendiente: pendiente.pendingIDs,
            borradoPendienteParejas: pendiente.pendingTransferPairIDs,
            incluyeGrupos: Self.includesGroupTransactionsInFeed,
            comercio: merchantFilter,
            repetidosActivo: duplicateModeActive,
            repetidosCriterio: duplicateCriteria,
            currencyCode: currencyCode
        )
    }

    /// Los filtros de la persona, leídos del estado de ahora. La comparten `applyFilters` y `applyFiltersInSteps`.
    private func filterPassCriteria(tags: [Tag]) -> FilterCriteria {
        // In expenses-only mode, force expense transaction nature filter
        let effectiveTransactionNatures: Set<TransactionNature> =
            SessionState.shared.isExpensesOnlyMode ? [.expense] : selectedTransactionNatures

        // Build FilterCriteria from current state
        var criteria = FilterCriteria(
            selectedAccounts: selectedAccounts,
            selectedCategories: selectedCategories,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            selectedTransactionNatures: effectiveTransactionNatures,
            selectedCurrencies: selectedCurrencies,
            excludedAccounts: excludedAccounts,
            excludedCategories: excludedCategories,
            excludedSubcategories: excludedSubcategories,
            excludedTags: excludedTags,
            excludedNeeds: excludedNeeds,
            excludedCurrencies: excludedCurrencies,
            transactionTypeFilter: effectiveTransactionTypeFilter,
            amountCondition: amountCondition,
            searchText: searchText,
            dateInterval: effectiveDateInterval()
        )
        criteria.populateTagUUIDs(fromCatalog: tags)
        return criteria
    }

    /// Qué filas pueden salir en Registros antes de los filtros de la persona. La comparten `applyFilters` y
    /// `applyFiltersInSteps`.
    private func eligibilityRule(for transactions: [TransactionItem]) -> (TransactionItem) -> Bool {
        // A0-Bridge: respeta toggle global "incluir transacciones de grupos en feed".
        // Si OFF, oculta TX bridgeadas (splitExpenseID/splitSettlementID != nil).
        // Default true; user lo desactiva en RecordsFiltersView (F10).
        let includeGroupTxs = Self.includesGroupTransactionsInFeed

        // Pre-filter: hide transactions from accounts that hide their history (`Account.keepsHistory`: an archived
        // account always shows them, decisión 6 de 2.3)
        // Lo que espera su borrado con «Deshacer» no se ve (UX 2.2 · L15-13, `RecordPendingDeletion`).
        let pendingDeletion = RecordPendingDeletion.shared
        // La entrada de una recarga de tu parte se oculta con su salida (card oibr): no lleva puntero de grupo (D4).
        let bridgedTransferPairs: Set<String> = includeGroupTxs ? [] : Set(transactions.compactMap {
            $0.splitExpenseID != nil ? $0.transferPairID : nil
        })
        return { tx in
            if pendingDeletion.hides(tx.persistentModelID, transferPairID: tx.transferPairID) { return false }
            guard let account = tx.account else { return true }
            if !account.keepsHistory { return false }
            if !includeGroupTxs && (tx.splitExpenseID != nil || tx.splitSettlementID != nil) {
                return false
            }
            if GroupSplitLineEntryGroupLogic.hiddenWithItsExit(
                hasGroupPointer: tx.splitExpenseID != nil || tx.splitSettlementID != nil,
                transferPairID: tx.transferPairID, bridgedTransferPairs: bridgedTransferPairs,
                includeGroups: includeGroupTxs) {
                return false
            }
            return true
        }
    }

    /// «Incluir transacciones de grupos en el feed» (F10); sin valor guardado, sí.
    private static var includesGroupTransactionsInFeed: Bool {
        UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInFeed) as? Bool ?? true
    }

    /// Lo que sigue a la agrupación: el comercio tocado, los repetidos, el resumen del hero y la lista por meses. La
    /// comparten `applyFilters` y `applyFiltersInSteps`.
    private func finishApplyingFilters(eligibleCount: Int, currencyCode: String, converter: CurrencyConverting) {
        let includeGroupTxs = Self.includesGroupTransactionsInFeed
        // Opción B del Resumen: solo los registros del comercio tocado, antes de buscar duplicados entre ellos.
        groupedRecords = RecordsMerchantFilter.applying(merchantFilter, to: groupedRecords)

        // DIAG (caso "registro de grupo desaparece al clasificar"): cuántas TX bridgeadas
        // quedan visibles en el feed tras este refresh. Sin PII. Quitar tras QA.
        let bridgedVisible = groupedRecords.flatMap(\.records).filter {
            $0.splitExpenseID != nil || $0.splitSettlementID != nil
        }.count
        Self.diagLogger.info("recordsRefresh visibleBridged=\(bridgedVisible, privacy: .public) totalEligible=\(eligibleCount, privacy: .public) includeGroupTxs=\(includeGroupTxs, privacy: .public)")

        // "Identify duplicates" mode: post-filter the result to keep only records with
        // at least one potential duplicate (exact match over selected criteria). Runs on
        // the already-filtered set ("duplicates within what you're filtering"). Excludes
        // transfers/adjustments — their pair is legitimate, not a duplicate to delete.
        if duplicateModeActive && !duplicateCriteria.isEmpty {
            var recordsByID: [PersistentIdentifier: TransactionItem] = [:]
            let candidates = groupedRecords.flatMap(\.records).compactMap {
                tx -> RecordsDuplicateLogic.Candidate<PersistentIdentifier>? in
                guard tx.balanceAdjustmentType == nil else { return nil }
                recordsByID[tx.persistentModelID] = tx
                return .init(
                    id: tx.persistentModelID,
                    amount: tx.amount,
                    currencyCode: tx.currencyCode,
                    note: tx.note,
                    subcategoryID: tx.subcategory?.shortcutID.uuidString,
                    date: tx.date,
                    createdAt: tx.createdAt,
                    isDeletable: RecordBulkActionLogic.allows(.delete, .init(record: tx)),
                    tiebreak: tx.syncID?.uuidString ?? "",
                    accountID: tx.account?.shortcutID.uuidString
                )
            }
            // L8-11: los grupos de duplicados, cada uno junto y con el que se queda delante.
            let candidateGroups = RecordsDuplicateLogic.duplicateGroups(in: candidates, criteria: duplicateCriteria)
            duplicateCandidateGroups = candidateGroups
            duplicateGroups = candidateGroups.map { group in group.compactMap { recordsByID[$0.id] } }
            duplicateTally = RecordsDuplicateLogic.tally(candidateGroups)
            let dupIDs = Set(candidateGroups.flatMap { $0.map(\.id) })
            groupedRecords = groupedRecords.compactMap { group in
                let kept = group.records.filter { dupIDs.contains($0.persistentModelID) }
                return kept.isEmpty ? nil : (group.date, kept)
            }
        } else {
            duplicateCandidateGroups = []
            duplicateGroups = []
            duplicateTally = RecordsDuplicateLogic.Tally(duplicates: 0, groups: 0)
        }

        // Update cached summary (calculated once per filter change, not per render)
        calculateSummary(currencyCode: currencyCode, converter: converter)
        if !hasAppliedFilters { hasAppliedFilters = true }
    }

    /// Deja en cada día solo lo que casa con la búsqueda de la lista, y quita los días que se quedan vacíos.
    static func applyingListSearch(
        _ rawQuery: String,
        to groups: [(date: Date, records: [TransactionItem])],
        tags: [Tag]
    ) -> [(date: Date, records: [TransactionItem])] {
        let query = RecordsListSearchLogic.query(rawQuery)
        guard !query.isEmpty else { return groups }
        var tagNames: [UUID: String] = [:]
        for tag in tags { tagNames[tag.id] = tag.name }
        return groups.compactMap { group in
            let kept = group.records.filter { record in
                let fields = RecordsListSearchLogic.Fields(
                    note: record.note,
                    category: record.category?.name,
                    subcategory: record.subcategory?.name,
                    account: record.account?.name,
                    tags: (record.resolvedTagIDs() ?? []).compactMap { tagNames[$0] },
                    signedAmount: record.amount
                )
                return RecordsListSearchLogic.matches(fields, query: query)
            }
            return kept.isEmpty ? nil : (group.date, kept)
        }
    }

    /// Calculate summary from grouped records (called once when data changes)
    /// Balance = Income - Expense (excludes adjustments and transfers for consistency)
    ///
    /// `currencyCode` es la divisa principal en la que la pantalla pinta los tres números: cada
    /// importe se lleva a ella antes de sumar, con la misma regla que el Panel
    /// (`CashFlowCalculator.resolvedAmount`).
    private func calculateSummary(currencyCode: String, converter: CurrencyConverting) {
        var income: Double = 0
        var expense: Double = 0
        // Magnitudes sumadas (nunca netos) para el cociente de `ApproximateMarkThreshold`: los
        // errores de dos conversiones distintas no se cancelan entre sí. Mismo razonamiento que
        // el `exposedBase` de `FXPnLLogic` y que `CashFlowCalculator`.
        var incomeApproximateMagnitude: Double = 0
        var incomeTotalMagnitude: Double = 0
        var expenseApproximateMagnitude: Double = 0
        var expenseTotalMagnitude: Double = 0
        // Lo gastado de cada día, para la lista por meses (`monthSections`): la regla de `DailySpendingCalculator.dayTotals`
        // es la de este bucle (mismas filas fuera, misma clasificación, acumulación signed), así que se suma aquí y la
        // lista no vuelve a leer SwiftData (tirones 2.3.1).
        var daySpent = [Double](repeating: 0, count: groupedRecords.count)

        for (dayIndex, group) in groupedRecords.enumerated() {
            for record in group.records {
                guard let account = record.account else { continue }
                if !account.keepsHistory { continue }
                // Excluir patas de préstamo derivadas del bridge (préstamo a grupos).
                if statsAdjustment.isSuppressed(record) { continue }

                // Exclude balance adjustments and transfers from summary
                let isBalanceAdjustment = record.balanceAdjustmentType != nil
                if !isBalanceAdjustment {
                    // La categoría decide el bucket; acumulación signed (paridad
                    // con CashFlowCalculator): un monto de signo contrario a su
                    // categoría reduce el bucket (reembolso), no suma magnitud.
                    // `statsAdjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto).
                    // Paridad con el Panel: el monto guardado solo vale si se guardó en ESTA divisa
                    // principal; si se guardó en otra (el usuario cambió de divisa y la fila aún no
                    // se recalculó), se reconvierte desde el nativo. La marca sale de la rama que
                    // decidió: el flag (vía `statsAdjustment`) o la calidad de la conversión.
                    let resolved = CashFlowCalculator.resolvedAmount(
                        record, currencyCode: currencyCode,
                        adjustment: statsAdjustment, converter: converter
                    )
                    let amount = resolved.value
                    let magnitude = abs(amount)
                    let approximate = resolved.approximateMagnitude
                    if TransactionClassificationLogic.isIncome(record) {
                        income += amount
                        incomeTotalMagnitude += magnitude
                        incomeApproximateMagnitude += approximate
                    } else {
                        expense -= amount
                        daySpent[dayIndex] -= amount
                        expenseTotalMagnitude += magnitude
                        expenseApproximateMagnitude += approximate
                    }
                }
            }
        }

        // Balance is simply the difference (cash flow)
        let newSummary = RecordsSummary(
            balance: income - expense,
            income: income,
            expense: expense,
            incomeIsApproximate: ApproximateMarkThreshold.marks(
                approximate: incomeApproximateMagnitude, total: incomeTotalMagnitude
            ),
            expenseIsApproximate: ApproximateMarkThreshold.marks(
                approximate: expenseApproximateMagnitude, total: expenseTotalMagnitude
            ),
            // El neto necesita su propio cociente y NO el OR de los dos lados: con umbrales por
            // lado, un ingreso grande con un 4,9 % dudoso y un gasto grande exacto pueden dejar
            // un neto pequeño con una incertidumbre mayor que él mismo, y saldría sin marca.
            balanceIsApproximate: ApproximateMarkThreshold.marks(
                approximate: incomeApproximateMagnitude + expenseApproximateMagnitude,
                total: income - expense
            )
        )
        if newSummary != recordsSummary { recordsSummary = newSummary }
        monthSectionsMemory.remember(
            RecordsMonthSectionsLogic.months(groupedRecords) { daySpent[$0] },
            for: MonthSectionsKey(revision: groupedRecordsRevision, currencyCode: currencyCode)
        )
    }

    /// Get effective date interval from current period
    private func effectiveDateInterval() -> DateInterval? {
        // DetailPeriod always has a valid dateInterval
        return period.dateInterval(customRange: customDateRange)
    }

    // MARK: - Selection Actions

    /// Toggle selection for a record
    func toggleSelection(_ id: PersistentIdentifier) {
        if selectedRecordIDs.contains(id) {
            selectedRecordIDs.remove(id)
        } else {
            selectedRecordIDs.insert(id)
        }
    }

    /// Select all visible records
    func selectAll() {
        for group in groupedRecords {
            for record in group.records {
                selectedRecordIDs.insert(record.persistentModelID)
            }
        }
    }

    /// Cuántos registros marca «Seleccionar todo»: todos los del período filtrado, no solo los que se ven en pantalla
    /// (decisión 18 de 2.3, E2: el botón lo dice, «Seleccionar los 2.334»).
    var selectableRecordCount: Int {
        groupedRecords.reduce(0) { $0 + $1.records.count }
    }

    /// `true` si todo lo del período ya está elegido. Mira que cada registro del período filtrado esté en la selección, no
    /// solo cuántos hay: una selección hecha con otro filtro puede tener tantos ids como el período sin incluir ninguno de
    /// los que se ven, y el botón diría «Deseleccionar todo» sin nada visible marcado (revisión con IA, YAL-607).
    var allRecordsSelected: Bool {
        guard selectableRecordCount > 0 else { return false }
        return groupedRecords.allSatisfy { group in
            group.records.allSatisfy { selectedRecordIDs.contains($0.persistentModelID) }
        }
    }

    /// «Seleccionar día» (E2): marca los registros de ese día; si ya estaban todos, los quita.
    func toggleDaySelection(_ records: [TransactionItem]) {
        let ids = records.map(\.persistentModelID)
        if isDayFullySelected(records) {
            selectedRecordIDs.subtract(ids)
        } else {
            selectedRecordIDs.formUnion(ids)
        }
    }

    func isDayFullySelected(_ records: [TransactionItem]) -> Bool {
        !records.isEmpty && records.allSatisfy { selectedRecordIDs.contains($0.persistentModelID) }
    }

    /// Deselect all records
    func deselectAll() {
        selectedRecordIDs.removeAll()
    }

    /// Enter selection mode
    func enterSelectionMode() {
        isSelectionMode = true
        selectedRecordIDs.removeAll()
    }

    /// Exit selection mode
    func exitSelectionMode() {
        isSelectionMode = false
        selectedRecordIDs.removeAll()
    }

    /// Exit "identify duplicates" mode (ephemeral — also called on view/tab change)
    func exitDuplicateMode() {
        duplicateModeActive = false
    }

    /// Quita el filtro por comercio. `true` si había uno: quien llama vuelve a filtrar la lista.
    @discardableResult
    func clearMerchantFilter() -> Bool {
        guard merchantFilter != nil else { return false }
        merchantFilter = nil
        return true
    }

    /// «Quitar repetidos»: mide qué se borraría y pide la confirmación. Con un día elegido en el calendario, solo los
    /// grupos que se ven (los que tocan ese día): borrar repetidos de días que no están delante sorprende.
    func requestDuplicateRemoval(limitedToDay day: Date? = nil) {
        let groups = day.map { day in
            duplicateCandidateGroups.filter { group in group.contains { Calendar.current.isDate($0.date, inSameDayAs: day) } }
        } ?? duplicateCandidateGroups
        duplicateRemovalPlan = RecordsDuplicateLogic.removalPlan(groups)
        duplicateRemovalGroupIDs = Set(groups.flatMap { $0.map(\.id) })
        isConfirmingDuplicateRemoval = true
    }

    /// Los registros (todos, también los que se quedan) de los grupos medidos al pedir «Quitar repetidos».
    private var duplicateRemovalGroupIDs: Set<PersistentIdentifier> = []

    /// Al confirmar se vuelve a medir con lo que hay AHORA en el store: con la alerta abierta, otro dispositivo pudo
    /// borrar el que se queda o cambiarle la nota. Solo se borra lo que sigue repetido y con su registro de referencia
    /// vivo (revisión adversarial del lote 8).
    private func currentRemovalIDs(context: ModelContext) -> Set<PersistentIdentifier> {
        let planned = Set(duplicateRemovalPlan.toDelete)
        guard !planned.isEmpty, !duplicateCriteria.isEmpty else { return [] }
        let fresh = fetchTransactions(ids: duplicateRemovalGroupIDs, context: context).filter {
            !$0.isDeleted && $0.balanceAdjustmentType == nil
        }
        let candidates = fresh.map { tx in
            RecordsDuplicateLogic.Candidate(
                id: tx.persistentModelID,
                amount: tx.amount,
                currencyCode: tx.currencyCode,
                note: tx.note,
                subcategoryID: tx.subcategory?.shortcutID.uuidString,
                date: tx.date,
                createdAt: tx.createdAt,
                isDeletable: RecordBulkActionLogic.allows(.delete, .init(record: tx)),
                tiebreak: tx.syncID?.uuidString ?? "",
                accountID: tx.account?.shortcutID.uuidString
            )
        }
        let regrouped = RecordsDuplicateLogic.duplicateGroups(in: candidates, criteria: duplicateCriteria)
        return Set(RecordsDuplicateLogic.removalPlan(regrouped).toDelete).intersection(planned)
    }

    /// Borra los repetidos medidos al pedirlo, con el borrado de siempre (`deleteRecords`), que vuelve a dejar fuera lo
    /// de grupo y borra la pareja de una transferencia (los candidatos ya no llevan transferencias ni ajustes).
    func confirmDuplicateRemoval(context: ModelContext) {
        let ids = currentRemovalIDs(context: context)
        duplicateRemovalPlan = RecordsDuplicateLogic.RemovalPlan(toDelete: [], keptGroupRecords: 0)
        duplicateRemovalGroupIDs = []
        guard !ids.isEmpty else { return }
        deleteRecords(ids: ids, context: context)
        // La recarga llega por `dataVersion` (el host la difiere 150 ms). Mientras, la lista no puede seguir pintando
        // los registros borrados: se quitan ya de lo que se enseña. Lo que se ve ya no es lo de la última pasada.
        ultimaFirmaPasada = nil
        groupedRecords = groupedRecords.compactMap { group in
            let kept = group.records.filter { !ids.contains($0.persistentModelID) }
            return kept.isEmpty ? nil : (group.date, kept)
        }
        duplicateCandidateGroups = duplicateCandidateGroups
            .map { group in group.filter { !ids.contains($0.id) } }
            .filter { $0.count >= 2 }
        duplicateGroups = duplicateGroups
            .map { group in group.filter { !ids.contains($0.persistentModelID) } }
            .filter { $0.count >= 2 }
        duplicateTally = RecordsDuplicateLogic.tally(duplicateCandidateGroups)
        duplicateRemovalCount += 1
    }

    /// Borra lo elegido con unos segundos para deshacerlo (decisión 18 de 2.3, E1): el mismo borrado diferido que el de un
    /// registro (`RecordPendingDeletion`). Nada se borra de la base hasta que vence el aviso, así que «Deshacer» no
    /// tiene que rehacer nada ni sube nada a iCloud. Al vencer, `deleteRecords` borra todo lo que sigue esperando con UN
    /// guardado, y con él las parejas de las transferencias. Lo de un grupo no entra (lo dice la pregunta).
    /// `nameFor`: cómo se llama cada registro en el aviso si es el único que se borra («Eliminaste «Uber · S/ 26»»).
    /// `alcance`: qué pasa con las devoluciones de los gastos elegidos que no están elegidas también.
    func deleteSelected(
        context: ModelContext, alcance: DevolucionesService.AlcanceDelBorrado = .soloElGasto,
        nameFor: (TransactionItem) -> String = { $0.note ?? "" }
    ) {
        let selected = getSelectedTransactions(context: context)
            .filter { !$0.isDeleted && RecordBulkActionLogic.allows(.delete, .init(record: $0)) }
        guard let refunds = prepareRefunds(of: selected, alcance: alcance, context: context) else { return }
        let entries = (selected + refunds.alsoDeleted)
            .map { tx in
                (id: tx.persistentModelID,
                 transferPairID: tx.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
                    ? tx.transferPairID : nil,
                 name: nameFor(tx))
            }
        exitSelectionMode()
        guard !entries.isEmpty else { return }
        if let openRecordID, entries.contains(where: { $0.id == openRecordID }) { self.openRecordID = nil }
        RecordPendingDeletion.shared.requestBatch(
            entries,
            refreshAfterUndo: { WidgetDataCache.updateCache(context: context) },
            onUndo: refunds.onUndo
        ) { stillPending in
            // Fuerte a propósito, como el borrado de uno: si la persona sale de Registros en esos segundos, el borrado
            // se tiene que hacer igual. Solo lo retiene el lote que espera, que termina.
            self.deleteRecords(ids: Self.existing(stillPending, context: context), context: context)
        }
    }

    /// Qué hacer con las devoluciones de los gastos que se eliminan: o se eliminan también, o pasan a «Reembolsos» ya y
    /// «Deshacer» las une otra vez. `nil` si no se pudo: entonces no se elimina nada.
    private func prepareRefunds(
        of records: [TransactionItem], alcance: DevolucionesService.AlcanceDelBorrado, context: ModelContext
    ) -> (alsoDeleted: [TransactionItem], onUndo: [PersistentIdentifier: @MainActor () -> Void])? {
        do {
            switch alcance {
            case .conSusDevoluciones:
                return (try DevolucionesService.devolucionesQueQuedan(alEliminar: records, context: context), [:])
            case .soloElGasto:
                let released = try DevolucionesService.soltarParaEliminar(records, context: context)
                return ([], released.mapValues { refunds in { refunds.unirDeNuevo(context: context) } })
            }
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error preparing refunds before delete: \(error)")
            #endif
            return nil
        }
    }

    /// Los que siguen en la base. Un fetch por lote y no `model(for:)`, que fabrica un objeto aunque el registro se haya
    /// borrado por otro camino mientras esperaba (Buscar, su pareja, otro dispositivo).
    private static func existing(_ ids: Set<PersistentIdentifier>, context: ModelContext) -> Set<PersistentIdentifier> {
        guard !ids.isEmpty else { return [] }
        let wanted = Array(ids)
        let descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { wanted.contains($0.persistentModelID) })
        do {
            return Set(try context.fetch(descriptor).map(\.persistentModelID))
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error checking records before bulk delete: \(error)")
            #endif
            return []
        }
    }

    /// Elimina en el acto un registro, sin «Deshacer» (Buscar). `alcance`: con sus devoluciones o solo el gasto.
    func deleteRecord(_ record: TransactionItem, alcance: DevolucionesService.AlcanceDelBorrado, context: ModelContext) {
        var ids: Set<PersistentIdentifier> = [record.persistentModelID]
        if alcance == .conSusDevoluciones {
            do {
                ids.formUnion(try DevolucionesService.devolucionesQueQuedan(alEliminar: [record], context: context)
                    .map(\.persistentModelID))
            } catch {
                #if DEBUG
                print("RecordsViewModel: Error reading refunds before delete: \(error)")
                #endif
                return
            }
        }
        deleteRecords(ids: ids, context: context)
    }

    /// Borra estos registros y, de las transferencias, también su pareja. Es el borrado del modo selección; el menú
    /// contextual y ⌫ lo usan con un solo id.
    func deleteRecords(ids: Set<PersistentIdentifier>, context: ModelContext) {
        // Collect transfer pair IDs from selected records
        var transferPairIDs: Set<String> = []
        var recordsToDelete: [TransactionItem] = []

        for id in ids {
            guard let record = context.model(for: id) as? TransactionItem else { continue }
            // Lo que viene de un grupo se borra desde el grupo (`RecordBulkActionLogic`). El guard va aquí, dentro del
            // único borrado de Registros, para que ningún camino —selección, menú, ⌫— pueda saltárselo.
            guard RecordBulkActionLogic.allows(.delete, .init(record: record)) else {
                #if DEBUG
                print("RecordsViewModel: registro de grupo fuera del borrado en lote")
                #endif
                continue
            }
            recordsToDelete.append(record)
            if record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer, let pairID = record.transferPairID {
                transferPairIDs.insert(pairID)
            }
        }

        // Delete transfer pairs that weren't already selected
        if !transferPairIDs.isEmpty {
            for pairID in transferPairIDs {
                let fetchPairID = pairID
                let descriptor = FetchDescriptor<TransactionItem>(
                    predicate: #Predicate { $0.transferPairID == fetchPairID }
                )
                do {
                    let pairs = try context.fetch(descriptor)
                    for pair in pairs where !ids.contains(pair.persistentModelID) {
                        recordsToDelete.append(pair)
                    }
                } catch {
                    #if DEBUG
                    print("RecordsViewModel: Error fetching transfer pairs: \(error)")
                    #endif
                }
            }
        }

        // Una devolución que no se elimina con su gasto pasa a «Reembolsos»: su dinero sí llegó. Si no se puede leer la
        // unión, no se elimina nada.
        do {
            try DevolucionesService.soltarDevoluciones(deLosQueSeBorran: recordsToDelete, context: context)
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error releasing refunds: \(error)")
            #endif
            return
        }

        // Se sueltan de sus listas antes de borrar: sin esto, el guardado busca cada registro en la lista de su cuenta,
        // categoría y subcategoría, y borrar 10.000 tardaba 95 s con la pantalla parada (lote L30).
        RelacionesEnLote.soltarAntesDeBorrar(recordsToDelete)
        for record in recordsToDelete {
            context.delete(record)
        }

        do {
            try context.save()
            context.processPendingChanges()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("Error deleting records: \(error)")
            #endif
        }
    }

    // MARK: - Menú contextual y teclado (iPad, fase 3)

    /// Duplicar desde el menú: el editor de siempre, que arranca ya convertido en un registro nuevo con los mismos
    /// datos y la fecha de hoy (`NewTransactionView(startsAsDuplicate:)`).
    func duplicateRecord(_ record: TransactionItem) {
        editorStartsAsDuplicate = true
        editingTransaction = record
        showEditTransaction = true
    }

    /// Eliminar desde el menú o con ⌫: primero la confirmación.
    func requestDelete(_ record: TransactionItem) {
        pendingDeleteRecordID = record.persistentModelID
        pendingDeleteRefunds = record.modelContext.flatMap { DevolucionesAlEliminar.medir([record], context: $0) }
        isConfirmingSingleDelete = true
    }

    func confirmPendingDelete(
        context: ModelContext, undoName: String?, alcance: DevolucionesService.AlcanceDelBorrado = .soloElGasto
    ) {
        guard let id = pendingDeleteRecordID else { return }
        pendingDeleteRecordID = nil
        // ⌫ con el registro abierto en la columna: la columna se vacía, como con «Eliminar» del propio detalle.
        if openRecordID == id { openRecordID = nil }
        deleteRecordWithUndo(id: id, undoName: undoName, alcance: alcance, context: context)
    }

    /// Un registro borrado desde el menú, ⌫ o su detalle espera unos segundos con «Deshacer» (y ⌘Z) antes de borrarse
    /// de verdad (UX 2.2 · L15-13, `RecordPendingDeletion`). El modo selección y el editor siguen borrando en el acto.
    /// Lo de un grupo no entra: `deleteRecords` lo rechaza igual, y aquí ni se esconde.
    private func deleteRecordWithUndo(
        id: PersistentIdentifier, undoName: String?, alcance: DevolucionesService.AlcanceDelBorrado, context: ModelContext
    ) {
        do {
            // Un fetch y no `model(for:)`, que fabrica un objeto aunque el registro ya se haya borrado.
            var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.persistentModelID == id })
            descriptor.fetchLimit = 1
            guard let record = try context.fetch(descriptor).first,
                  RecordBulkActionLogic.allows(.delete, .init(record: record))
            else { return }
            let transferPairID = record.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer
                ? record.transferPairID : nil
            let name = undoName ?? RecordDeleteConfirmationLogic.displayName(
                note: record.note, subcategoryName: record.subcategory?.name, categoryName: record.category?.name)
                ?? String(format: "%.2f", abs(record.amount))
            guard let refunds = prepareRefunds(of: [record], alcance: alcance, context: context) else { return }
            guard refunds.alsoDeleted.isEmpty else {
                // El gasto y sus devoluciones se van y vuelven juntos.
                RecordPendingDeletion.shared.requestBatch(
                    ([record] + refunds.alsoDeleted).map { (id: $0.persistentModelID, transferPairID: nil, name: name) },
                    refreshAfterUndo: { WidgetDataCache.updateCache(context: context) }
                ) { stillPending in
                    self.deleteRecords(ids: Self.existing(stillPending, context: context), context: context)
                }
                return
            }
            RecordPendingDeletion.shared.request(
                id: id,
                transferPairID: transferPairID,
                name: name,
                // La foto de los widgets pudo rehacerse sin este registro mientras esperaba.
                refreshAfterUndo: { WidgetDataCache.updateCache(context: context) },
                onUndo: refunds.onUndo[id]
            ) {
                // Fuerte a propósito: si la persona sale de Registros en esos segundos, el borrado se tiene que hacer
                // igual. Solo lo retiene la tarea del aviso, que termina. Y con un fetch antes: si entretanto se borró
                // por otro camino (Buscar, su pareja de transferencia), `model(for:)` fabricaría un objeto muerto.
                var stillThere = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.persistentModelID == id })
                stillThere.fetchLimit = 1
                do {
                    guard try context.fetchCount(stillThere) > 0 else { return }
                } catch {
                    #if DEBUG
                    print("RecordsViewModel: Error checking record before delete: \(error)")
                    #endif
                    return
                }
                self.deleteRecords(ids: [id], context: context)
            }
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error fetching record to delete: \(error)")
            #endif
        }
    }

    /// ↑↓: abre en la columna el registro vecino del abierto, en el orden de la lista.
    func openNeighbor(_ direction: KeyboardCommandLogic.Direction) {
        let groups = keyboardDayFilter.map { day in
            groupedRecords.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
        } ?? groupedRecords
        let ids = groups.flatMap(\.records).map(\.persistentModelID)
        guard let next = KeyboardCommandLogic.neighbor(of: openRecordID, in: ids, direction: direction) else { return }
        openRecordID = next
    }

    // MARK: - Filter Actions

    /// Clear all filters
    func clearFilters() {
        selectedAccounts.removeAll()
        selectedCategories.removeAll()
        selectedSubcategories.removeAll()
        selectedNeeds.removeAll()
        // In expenses-only mode, keep expense filter forced
        if SessionState.shared.isExpensesOnlyMode {
            selectedTransactionNatures = [.expense]
        } else {
            selectedTransactionNatures.removeAll()
        }
        selectedTags.removeAll()
        transactionTypeFilter = .all
        excludedAccounts.removeAll()
        excludedCategories.removeAll()
        excludedSubcategories.removeAll()
        excludedNeeds.removeAll()
        excludedTags.removeAll()
        excludedCurrencies.removeAll()
        amountCondition = .any
        // period = .thisMonth // Do not reset period
        selectedCurrencies = []
        searchText = ""
    }

    /// Clear search
    func clearSearch() {
        searchText = ""
        isSearchExpanded = false
    }

    // MARK: - Edit Actions

    /// Tap de una row: abre el detalle read-only (TransactionDetailSheet);
    /// la edición se alcanza desde ahí con el botón Editar.
    func showRecordDetail(_ record: TransactionItem) {
        if opensDetailInColumn {
            openRecordID = record.persistentModelID
            return
        }
        editingTransaction = record
        showTransactionDetail = true
    }

    /// Editar desde la columna de detalle: el registro sigue abierto en su columna y el editor se
    /// presenta directo, sin el encadenado de la hoja (no hay hoja que cerrar antes).
    func editOpenRecord(_ record: TransactionItem) {
        editorStartsAsDuplicate = false
        editingTransaction = record
        showEditTransaction = true
    }

    /// Botón Editar del detalle: cierra el detalle (slide-down) sin perder la TX.
    /// El padre presenta NewTransactionView al recibir el `onDismiss` del detalle.
    func requestEditFromDetail() {
        pendingEditAfterDetail = true
        showTransactionDetail = false
    }

    /// Consume el flag en el `onDismiss` del detalle. `true` → presentar el editor
    /// (conservar la TX, sin recalcular); `false` → cierre normal del detalle.
    func consumePendingEditAfterDetail() -> Bool {
        defer { pendingEditAfterDetail = false }
        return pendingEditAfterDetail
    }

    // MARK: - Duplicar y Eliminar desde el detalle (auditoría UX 2.2, L8-4)

    /// Detalle › Eliminar, ya confirmado en el propio detalle. La hoja se cierra primero y el borrado corre en su
    /// `onDismiss` (`consumePendingDeleteAfterDetail`): así la hoja no repinta un registro que ya no existe.
    private var pendingDeleteAfterDetail: PersistentIdentifier?
    private var pendingDeleteAfterDetailName: String?
    private var pendingDeleteAfterDetailScope: DevolucionesService.AlcanceDelBorrado = .soloElGasto

    /// Detalle › Duplicar (hoja): se cierra el detalle y el editor sube ya como copia, por el mismo encadenado que
    /// Editar.
    func requestDuplicateFromDetail() {
        editorStartsAsDuplicate = true
        requestEditFromDetail()
    }

    func requestDeleteFromDetail(
        _ record: TransactionItem, alcance: DevolucionesService.AlcanceDelBorrado = .soloElGasto, undoName: String
    ) {
        pendingDeleteAfterDetailScope = alcance
        pendingDeleteAfterDetail = record.persistentModelID
        pendingDeleteAfterDetailName = undoName
        showTransactionDetail = false
    }

    /// En el `onDismiss` del detalle: borra lo que se pidió borrar desde él, con unos segundos para deshacerlo. `true` si
    /// había algo.
    func consumePendingDeleteAfterDetail(context: ModelContext) -> Bool {
        guard let id = pendingDeleteAfterDetail else { return false }
        pendingDeleteAfterDetail = nil
        let name = pendingDeleteAfterDetailName
        pendingDeleteAfterDetailName = nil
        deleteRecordWithUndo(id: id, undoName: name, alcance: pendingDeleteAfterDetailScope, context: context)
        return true
    }

    /// Eliminar desde la columna o el panel de una ventana ancha: se cierra lo abierto y se borra, con unos segundos para
    /// deshacerlo.
    func deleteOpenRecord(
        _ record: TransactionItem, context: ModelContext,
        alcance: DevolucionesService.AlcanceDelBorrado = .soloElGasto, undoName: String
    ) {
        let id = record.persistentModelID
        if openRecordID == id { openRecordID = nil }
        deleteRecordWithUndo(id: id, undoName: undoName, alcance: alcance, context: context)
    }

    /// «Deshacer» del aviso tras cambiar la subcategoría desde el menú (L8-9): deja la subcategoría y la categoría que
    /// tenía. Directo y no por `updateSubcategory`, que no admite volver a «sin subcategoría».
    func restoreSubcategory(
        _ subcategory: Subcategory?,
        category: Category?,
        id: PersistentIdentifier,
        ifStillIs applied: Subcategory,
        context: ModelContext
    ) {
        do {
            // Un fetch y no `model(for:)`, que fabrica un objeto aunque el registro ya se haya borrado.
            var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.persistentModelID == id })
            descriptor.fetchLimit = 1
            guard let transaction = try context.fetch(descriptor).first else { return }
            // Si en los segundos del aviso la subcategoría cambió por otro camino, Deshacer no pisa ese cambio.
            guard transaction.subcategory?.persistentModelID == applied.persistentModelID else { return }
            transaction.subcategory = subcategory
            transaction.category = category
            // Sus devoluciones siguieron el cambio: también vuelven.
            try DevolucionesService.llevarCategoria(deLosGastos: [transaction], context: context)
            try context.save()
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error restoring subcategory: \(error)")
            #endif
        }
    }

    /// Handle edit action for selected records
    func editSelectedRecords(transactions: [TransactionItem]) -> EditAction {
        guard !selectedRecordIDs.isEmpty else { return .none }

        if selectedRecordIDs.count == 1,
            let id = selectedRecordIDs.first,
            let record = transactions.first(where: { $0.persistentModelID == id })
        {
            return .single(record)
        } else {
            return .multiple(selectedRecordIDs.count)
        }
    }

    enum EditAction {
        case none
        case single(TransactionItem)
        case multiple(Int)
    }

    // MARK: - Bulk Edit Operations

    /// Update account for all selected transactions.
    /// Bloqueado si la selección contiene transferencias — una transferencia tiene dos cuentas
    /// inherentes (origen y destino) ligadas por `transferPairID`; colapsarlas a una sola cuenta
    /// partiría el par entre cuentas no relacionadas y descuadraría ambos balances (y el exchange
    /// rate en cross-currency). Editar la cuenta de un transfer debe hacerse desde su editor dedicado.
    func bulkUpdateAccount(_ account: Account, context: ModelContext) {
        let transactions = getSelectedTransactions(context: context)
        if let blocker = accountBlocker(account, in: transactions) {
            bulkUpdateError = blocker
            return
        }
        // Un movimiento en OTRA divisa se convierte a la de la cuenta destino con la tasa de SU fecha, como al cambiar
        // la divisa de una cuenta. Antes solo se cambiaba la etiqueta: 50 USD pasaban a ser 50 PEN (ticket
        // `bulk-move-to-another-currency-account-relabels-the-amount`). Los de grupo en otra divisa y las
        // transferencias no llegan aquí: los para `accountBlocker`.
        let destination = normalizeCurrencyCode(account.currencyCode)
        let mismatched = transactions.filter { normalizeCurrencyCode($0.currencyCode) != destination }
        AccountCurrencyMigrationService.convertHistory(rows: mismatched, to: account.currencyCode, context: context)
        // La cuenta se cambia de una vez (`RelacionesEnLote`): fila a fila, SwiftData busca cada registro en la lista de
        // su cuenta anterior y con miles tarda minutos (lote L30).
        RelacionesEnLote.reasignar(transactions, a: account, uno: \.account, muchos: \.transactions)
        for transaction in transactions {
            transaction.currencyCode = account.currencyCode
            transaction.recalculatePreferredCurrency(context: context)
        }
        do {
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk account update: \(error)")
            #endif
        }
    }

    /// Update subcategory for all selected transactions.
    /// Bloqueado si la selección contiene transferencias — usan subcat sistema obligatoria.
    func bulkUpdateSubcategory(_ subcategory: Subcategory, context: ModelContext) {
        updateSubcategory(subcategory, ids: selectedRecordIDs, context: context)
    }

    /// El cambio de subcategoría del modo selección, para estos registros. El menú contextual lo usa con uno solo.
    func updateSubcategory(_ subcategory: Subcategory, ids: Set<PersistentIdentifier>, context: ModelContext) {
        let chosen = fetchTransactions(ids: ids, context: context)
        if let blocker = subcategoryBlocker(in: chosen) {
            bulkUpdateError = blocker
            return
        }
        // Una devolución tiene la categoría de su gasto: si el gasto no está elegido, conserva la suya.
        let transactions: [TransactionItem]
        do {
            let keep = try DevolucionesService.siguenASuGasto(chosen, context: context)
            transactions = keep.isEmpty ? chosen : chosen.filter { !keep.contains($0.persistentModelID) }
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error reading refunds before subcategory update: \(error)")
            #endif
            return
        }
        // De una vez, no fila a fila: con «Seleccionar todo» sobre 10.000 registros, fila a fila tardaba 58 s (lote L30).
        RelacionesEnLote.reasignar(transactions, a: subcategory, uno: \.subcategory, muchos: \.transactions)
        RelacionesEnLote.reasignar(transactions, a: subcategory.safeCategory, uno: \.category, muchos: \.transactions)
        do {
            try DevolucionesService.llevarCategoria(deLosGastos: transactions, context: context)
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk subcategory update: \(error)")
            #endif
        }
    }

    /// Add tags to all selected transactions.
    /// Propaga al partner para transferencias — MERGE con tags propios del partner (no clobber).
    /// Usa `partnerSkipIfAmbiguous` para no propagar en collisions 3+ (evita widening desync).
    /// CSV-first read (resolvedTagIDs) — fixes lazy nil → tag loss bug.
    func bulkAddTags(_ tags: [Tag], context: ModelContext) {
        let transactions = getSelectedTransactions(context: context)
        if let blocker = groupBlocker(.tags, in: transactions) {
            bulkUpdateError = blocker
            return
        }
        let toAddIDs = Set(tags.map(\.id))
        // Si el fetch lanza, abortamos toda la operación (no clobber con `setTags(from: [])`).
        do {
            try applyBulkTagChange(transactions, context: context) { $0.union(toAddIDs) }
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk tags update: \(error)")
            #endif
        }
    }

    /// Las etiquetas nuevas de cada registro elegido y de la pareja de cada transferencia (`partnerSkipIfAmbiguous`), con
    /// una sola búsqueda de etiquetas y puestas de una vez (`RelacionesEnLote.ponerEtiquetas`). Lee el espejo CSV primero
    /// (`resolvedTagIDs`). Si la búsqueda lanza, no toca nada.
    private func applyBulkTagChange(
        _ transactions: [TransactionItem], context: ModelContext, wanted: (Set<UUID>) -> Set<UUID>
    ) throws {
        var processedPairIDs: Set<String> = []
        var targets: [(record: TransactionItem, ids: Set<UUID>)] = []
        func plan(_ tx: TransactionItem) {
            let currentIDs = tx.resolvedTagIDs(scheduleBackfill: true) ?? []
            let newIDs = wanted(currentIDs)
            guard newIDs != currentIDs else { return }   // idempotent
            targets.append((tx, newIDs))
        }
        for transaction in transactions {
            plan(transaction)
            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                plan(partner)
            }
        }
        guard !targets.isEmpty else { return }
        let byID = try RelacionesEnLote.etiquetasPorID(
            targets.reduce(into: Set<UUID>()) { $0.formUnion($1.ids) }, in: context)
        RelacionesEnLote.ponerEtiquetas(targets.map { target in
            (registro: target.record, etiquetas: target.ids.flatMap { byID[$0] ?? [] })
        })
    }

    /// Remove tags from all selected transactions.
    /// Propaga al partner para transferencias. Skip si collision (3+).
    /// CSV-first read (resolvedTagIDs).
    func bulkRemoveTags(_ tags: [Tag], context: ModelContext) {
        let transactions = getSelectedTransactions(context: context)
        if let blocker = groupBlocker(.tags, in: transactions) {
            bulkUpdateError = blocker
            return
        }
        let toRemoveIDs = Set(tags.map(\.id))
        do {
            try applyBulkTagChange(transactions, context: context) { $0.subtracting(toRemoveIDs) }
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error applying bulk remove: \(error)")
            #endif
            return  // abort early — no save (preserva tags previos)
        }
        do {
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk tags removal: \(error)")
            #endif
        }
    }

    /// Update note for all selected transactions.
    /// Propaga al partner SOLO si su nota actual ya coincide con la de tx (sincronizadas).
    /// Si las notas divergían intencionalmente, preserva la divergencia. Empty→nil para evitar
    /// schema noise en CloudKit.
    func bulkUpdateNote(_ note: String, context: ModelContext) {
        let transactions = getSelectedTransactions(context: context)
        if let blocker = groupBlocker(.note, in: transactions) {
            bulkUpdateError = blocker
            return
        }
        let finalNote = note.isEmpty ? nil : note
        var processedPairIDs: Set<String> = []
        for transaction in transactions {
            let originalNote = transaction.note
            transaction.note = finalNote

            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                // Solo propagar si las notas estaban sincronizadas — preserva divergencia legacy.
                if (originalNote ?? "") == (partner.note ?? "") {
                    partner.note = finalNote
                }
            }
        }
        do {
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk note update: \(error)")
            #endif
        }
    }

    /// Update amount for all selected transactions.
    /// Propaga al partner con signo opuesto preservado para mantener balance del transfer.
    /// Bloquea si la selección contiene transferencias cross-currency (cambiar el amount destruiría
    /// el exchange rate). Skip si collision (3+).
    func bulkUpdateAmount(_ amount: Double, context: ModelContext) {
        let transactions = getSelectedTransactions(context: context)
        if let blocker = amountBlocker(in: transactions, context: context) {
            bulkUpdateError = blocker
            return
        }
        var processedPairIDs: Set<String> = []
        for transaction in transactions {
            // Preserve sign: expenses are negative, income positive
            transaction.amount = transaction.amount < 0 ? -abs(amount) : abs(amount)
            transaction.recalculatePreferredCurrency(context: context)

            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                partner.amount = partner.amount < 0 ? -abs(amount) : abs(amount)
                partner.recalculatePreferredCurrency(context: context)
            }
        }
        do {
            try commitBulkStep(context)
        } catch {
            bulkBatchFailed = true
            #if DEBUG
            print("RecordsViewModel: Error saving bulk amount update: \(error)")
            #endif
        }
    }

    /// Get tags for all selected transactions (for bulk tag editing UI).
    /// CSV-mirror SSOT: lee UUIDs vía `resolvedTagIDs(scheduleBackfill: true)` y los
    /// resuelve a Tag objects via `TagResolver.fetch(ids:in:)`. Sobrevive lazy
    /// hydration de la M2M `tx.tags`.
    /// Las etiquetas de cada registro seleccionado. Con miles seleccionados (lote L30) se busca cada registro en un
    /// diccionario y las etiquetas en UNA búsqueda: buscar cada registro en la lista entera y pedir sus etiquetas una a
    /// una dejaba la hoja de etiquetas en lote ~30 s quieta con 2.332 registros.
    func getSelectedTransactionTags(context: ModelContext) -> [[Tag]] {
        var byID: [PersistentIdentifier: TransactionItem] = [:]
        for tx in groupedRecords.flatMap(\.records) where byID[tx.persistentModelID] == nil {
            byID[tx.persistentModelID] = tx
        }
        let tagIDsPerRecord = selectedRecordIDs.compactMap { id -> Set<UUID>? in
            guard let tx = byID[id] else { return nil }
            return tx.resolvedTagIDs(scheduleBackfill: true) ?? []
        }
        let tagsByID: [UUID: [Tag]]
        do {
            tagsByID = try RelacionesEnLote.etiquetasPorID(
                tagIDsPerRecord.reduce(into: Set<UUID>()) { $0.formUnion($1) }, in: context)
        } catch {
            #if DEBUG
            print("RecordsViewModel: getSelectedTransactionTags fetch error: \(error)")
            #endif
            return tagIDsPerRecord.map { _ in [] }
        }
        return tagIDsPerRecord.map { ids in ids.flatMap { tagsByID[$0] ?? [] } }
    }

    /// Detect the transaction type of selected records for bulk edit filtering
    /// Returns .income if all non-transfer selections are income,
    /// .expense if all are expense, nil if mixed or only transfers
    func getSelectedTransactionType() -> TransactionType? {
        let flatTransactions = groupedRecords.flatMap { $0.records }
        let selected = flatTransactions.filter { selectedRecordIDs.contains($0.persistentModelID) }

        var hasIncome = false
        var hasExpense = false

        for transaction in selected {
            // Skip transactions without subcategory and transfers (system subcategory)
            guard let subcategory = transaction.subcategory else { continue }
            if subcategory.isAnySystem { continue }

            if subcategory.safeCategory.isIncome {
                hasIncome = true
            } else {
                hasExpense = true
            }
            // Early exit if mixed
            if hasIncome && hasExpense { return nil }
        }

        if hasIncome && !hasExpense { return .income }
        if hasExpense && !hasIncome { return .expense }
        return nil  // Mixed or only transfers
    }

    /// Si algún registro viene de un grupo y en esta operación manda el grupo, avisa y no se toca ninguno: el mismo
    /// molde que el bloqueo de las transferencias (todo o nada, nunca a medias).
    private func groupBlocker(_ operation: RecordBulkActionLogic.Operation, in transactions: [TransactionItem]) -> String? {
        guard transactions.contains(where: { !RecordBulkActionLogic.allows(operation, .init(record: $0)) }) else {
            return nil
        }
        return L10n.BulkEdit.cannotEditGroupRecords
    }

    // MARK: - Bloqueos de «Editar varios» (uno por operación)
    //
    // Cada operación en lote y la comprobación previa de `bulkEditBlocker` leen la MISMA regla: si se copiaran, la
    // hoja podría ofrecer «Aplicar» para algo que la operación luego rechaza a medias.

    private func accountBlocker(_ account: Account, in transactions: [TransactionItem]) -> String? {
        if transactions.contains(where: { $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer }) {
            return L10n.BulkEdit.cannotEditTransferAccount
        }
        if let blocker = groupBlocker(.account, in: transactions) { return blocker }
        // Y aunque el caso A deje cambiar la cuenta, no a una de OTRA divisa: el editor tampoco lo ofrece
        // (`currencyFilter`), porque el puente de grupos exige la divisa del gasto y, si no casa, borra el registro y
        // lo devuelve como borrador al siguiente re-puente (`GroupTransactionBridge`, `.currencyChanged`).
        let destination = normalizeCurrencyCode(account.currencyCode)
        if transactions.contains(where: {
            ($0.splitExpenseID != nil || $0.splitSettlementID != nil) && normalizeCurrencyCode($0.currencyCode) != destination
        }) {
            return L10n.BulkEdit.cannotEditGroupRecords
        }
        return nil
    }

    private func subcategoryBlocker(in transactions: [TransactionItem]) -> String? {
        if transactions.contains(where: { $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer }) {
            return L10n.BulkEdit.cannotEditTransferSubcategory
        }
        // La pata con tu parte partida en líneas: su categoría sale de ellas (card 6u5f). Antes que el motivo genérico,
        // que mandaría al grupo, donde esto no se cambia.
        if transactions.contains(where: { RecordContextActionLogic.Shape(record: $0).holdsSplitRecipe }) {
            return L10n.BulkEdit.cannotEditSplitRecipeCategory
        }
        return groupBlocker(.subcategory, in: transactions)
    }

    /// Preserve exchange rate: bloquear bulk-edit en transfers cross-currency.
    private func amountBlocker(in transactions: [TransactionItem], context: ModelContext) -> String? {
        for tx in transactions {
            if let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: tx, in: context),
               tx.currencyCode != partner.currencyCode {
                return L10n.BulkEdit.cannotEditTransferAmountCrossCurrency
            }
        }
        return groupBlocker(.amount, in: transactions)
    }

    // MARK: - «Editar varios»: elegir primero, aplicar después (UX 2.2 · L8-13)

    /// Los registros elegidos, para que la hoja enseñe qué tienen hoy.
    func selectedTransactions(context: ModelContext) -> [TransactionItem] {
        getSelectedTransactions(context: context)
    }

    /// Por qué no se puede aplicar lo pendiente, o `nil`. Mira todas las operaciones antes de tocar nada: así
    /// «Aplicar» es todo o nada, como cada operación por separado (el molde del bloqueo de transferencias).
    func bulkEditBlocker(_ changes: BulkEditChanges, context: ModelContext) -> String? {
        let transactions = getSelectedTransactions(context: context)
        if changes.subcategory != nil, let blocker = subcategoryBlocker(in: transactions) { return blocker }
        if let account = changes.account, let blocker = accountBlocker(account, in: transactions) { return blocker }
        if !changes.tagsToAdd.isEmpty || !changes.tagsToRemove.isEmpty,
           let blocker = groupBlocker(.tags, in: transactions) {
            return blocker
        }
        if changes.note != nil, let blocker = groupBlocker(.note, in: transactions) { return blocker }
        if changes.amount != nil, let blocker = amountBlocker(in: transactions, context: context) { return blocker }
        return nil
    }

    /// Aplica todo lo pendiente de una vez. Si algo está bloqueado no aplica nada, deja el motivo en
    /// `bulkUpdateError` y devuelve `false`.
    ///
    /// Orden: categoría, cuenta, etiquetas, nota y, al final, el monto, que recalcula la divisa principal con la
    /// cuenta ya cambiada.
    @discardableResult
    func applyBulkEdit(_ changes: BulkEditChanges, context: ModelContext) -> Bool {
        if let blocker = bulkEditBlocker(changes, context: context) {
            bulkUpdateError = blocker
            return false
        }
        bulkUpdateError = nil
        // Todo o nada también ante un fallo del store (revisión adversarial del lote 8): los pasos no guardan cada uno
        // por su cuenta; se guarda una vez al final, y si un paso falla o se bloquea, se deshace lo que ya se tocó.
        isBatchingBulkEdit = true
        bulkBatchFailed = false
        defer { isBatchingBulkEdit = false }
        // La foto del «antes» para «Deshacer» (decisión 18 de 2.3, E1), antes de tocar nada.
        var undo: RecordBulkEditUndo
        do {
            undo = try RecordBulkEditUndo.capture(getSelectedTransactions(context: context), context: context)
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error capturing records before bulk edit: \(error)")
            #endif
            bulkUpdateError = L10n.UXL8.bulkSaveFailed
            return false
        }
        if let subcategory = changes.subcategory { bulkUpdateSubcategory(subcategory, context: context) }
        if let account = changes.account { bulkUpdateAccount(account, context: context) }
        if !changes.tagsToAdd.isEmpty { bulkAddTags(changes.tagsToAdd, context: context) }
        if !changes.tagsToRemove.isEmpty { bulkRemoveTags(changes.tagsToRemove, context: context) }
        if let note = changes.note { bulkUpdateNote(note, context: context) }
        if let amount = changes.amount { bulkUpdateAmount(amount, context: context) }
        guard bulkUpdateError == nil, !bulkBatchFailed else {
            context.rollback()
            if bulkUpdateError == nil { bulkUpdateError = L10n.UXL8.bulkSaveFailed }
            return false
        }
        do {
            try context.save()
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error saving bulk edit: \(error)")
            #endif
            context.rollback()
            bulkUpdateError = L10n.UXL8.bulkSaveFailed
            return false
        }
        undo.sealAfter()
        lastBulkEditUndo = undo
        offerBulkEditUndo(undo, changes: changes, context: context)
        releaseBulkEditUndoAfterNotice()
        return true
    }

    /// La foto retiene los registros del lote (miles con «Seleccionar todo»): se suelta cuando el aviso ya no se ve.
    private func releaseBulkEditUndoAfterNotice() {
        let token = UUID()
        bulkEditUndoToken = token
        Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: RecordPendingDeletion.commitDelay)
            } catch {
                return
            }
            guard let self, self.bulkEditUndoToken == token else { return }
            self.lastBulkEditUndo = nil
        }
    }

    private var bulkEditUndoToken: UUID?

    /// El último lote aplicado, con su foto de antes, mientras su aviso puede deshacerlo. Lo leen los tests.
    private(set) var lastBulkEditUndo: RecordBulkEditUndo?

    /// El aviso tras aplicar el lote: «3 registros ahora son Transporte público · Deshacer», el mismo aviso que el
    /// borrado de uno. Sin ⌘Z: el atajo es de los borrados (L15-13).
    private func offerBulkEditUndo(_ undo: RecordBulkEditUndo, changes: BulkEditChanges, context: ModelContext) {
        guard undo.changedRecordCount > 0 else { return }
        let count = max(undo.changedCount, 1)
        let onlySubcategory = changes.subcategory != nil && changes.account == nil && changes.tagsToAdd.isEmpty
            && changes.tagsToRemove.isEmpty && changes.note == nil && changes.amount == nil
        let message = onlySubcategory
            ? L10n.RecordsBulkUndo.editedInto(count, changes.subcategory?.name ?? "")
            : L10n.RecordsBulkUndo.edited(count)
        DraftDiscardUndoNotice.show(
            message: message,
            systemImage: "pencil",
            undoTitle: L10n.Inbox.undoDiscard,
            noticeIdentifier: "records_bulk_edit_notice",
            undoIdentifier: "records_bulk_edit_undo"
        ) { [weak self] in
            self?.undoLastBulkEdit(context: context)
        }
    }

    /// «Deshacer» del aviso: vuelve lo de antes en los registros que nadie cambió después. Devuelve cuántos volvieron.
    @discardableResult
    func undoLastBulkEdit(context: ModelContext) -> Int {
        guard let undo = lastBulkEditUndo else { return 0 }
        lastBulkEditUndo = nil
        let restored = undo.restore(context: context)
        guard restored > 0 else { return 0 }
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        // Háptico en quien deshace, y solo si deshizo algo (regla de fluidez).
        DS.Haptic.success()
        return restored
    }

    /// `applyBulkEdit` en curso: los pasos no guardan (lo hace él al final, una vez).
    private var isBatchingBulkEdit = false
    /// Algún paso de `applyBulkEdit` falló contra el store (lectura o guardado).
    private var bulkBatchFailed = false

    /// El guardado de un paso de edición en lote: suelto, guarda y avisa; dentro de `applyBulkEdit`, espera al final.
    private func commitBulkStep(_ context: ModelContext) throws {
        guard !isBatchingBulkEdit else { return }
        try context.save()
        SessionState.shared.incrementDataVersion()
    }

    /// Lo que dice la confirmación del borrado en lote. Se mide al tocar la papelera (`prepareBulkDelete`), no en cada
    /// repintado del diálogo: con «Seleccionar todo» serían miles de búsquedas por pasada.
    var bulkDeleteDialog = RecordBulkActionLogic.deleteDialog(deletable: 0, groupRecords: 0)

    func prepareBulkDelete(context: ModelContext) {
        bulkDeleteDialog = selectionDeleteDialog(context: context)
        bulkDeleteRefunds = DevolucionesAlEliminar.medir(
            getSelectedTransactions(context: context)
                .filter { RecordBulkActionLogic.allows(.delete, .init(record: $0)) },
            context: context)
    }

    /// La confirmación del borrado en lote: cuántos de los elegidos se borran y cuántos se quedan por venir de un grupo.
    func selectionDeleteDialog(context: ModelContext) -> RecordBulkActionLogic.DeleteDialog {
        let selected = getSelectedTransactions(context: context)
        let deletable = selected.filter { RecordBulkActionLogic.allows(.delete, .init(record: $0)) }
        let groupRecords = selected.count - deletable.count
        return RecordBulkActionLogic.deleteDialog(
            deletable: deletable.count,
            groupRecords: groupRecords,
            summary: RecordBulkActionLogic.summary(
                of: Self.oncePerTransfer(deletable).map {
                    (date: $0.date, amount: $0.amount, currencyCode: $0.currencyCode,
                     amountInPreferred: $0.amountInPreferredCurrency)
                },
                preferredCurrencyCode: CurrencyDefaults.currentPreferred))
    }

    /// Una transferencia es un movimiento con dos patas: en la cifra de la pregunta cuenta una vez (review del lote: con
    /// las dos patas elegidas, S/ 100 salían como «S/ 200 en total»).
    private static func oncePerTransfer(_ records: [TransactionItem]) -> [TransactionItem] {
        var seenPairs: Set<String> = []
        return records.filter { tx in
            guard tx.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer, let pair = tx.transferPairID else {
                return true
            }
            return seenPairs.insert(pair).inserted
        }
    }

    /// Cuántas devoluciones elegidas conservan la categoría de su gasto al cambiar la del lote: lo avisa la hoja.
    func refundsKeepingCategory(context: ModelContext) -> Int {
        do {
            return try DevolucionesService.siguenASuGasto(getSelectedTransactions(context: context), context: context).count
        } catch {
            #if DEBUG
            print("RecordsViewModel: Error counting refunds: \(error)")
            #endif
            return 0
        }
    }

    /// Helper to fetch selected transactions from context
    private func getSelectedTransactions(context: ModelContext) -> [TransactionItem] {
        fetchTransactions(ids: selectedRecordIDs, context: context)
    }

    private func fetchTransactions(ids: Set<PersistentIdentifier>, context: ModelContext) -> [TransactionItem] {
        var transactions: [TransactionItem] = []
        for id in ids {
            if let transaction = context.model(for: id) as? TransactionItem {
                transactions.append(transaction)
            }
        }
        return transactions
    }
}
