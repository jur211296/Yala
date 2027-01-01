//
//  NewTransactionViewModel.swift
//  Yala
//
//  Created by Yala - New Transaction Form.
//

import Foundation
import SwiftData
import SwiftUI
import UserNotifications
import WidgetKit

// MARK: - New Transaction ViewModel

/// ViewModel para el formulario de nuevo registro de transacción
@MainActor
@Observable
final class NewTransactionViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Loaded Data

    private(set) var accounts: [Account] = []
    private(set) var categories: [Category] = []
    private(set) var tags: [Tag] = []
    private(set) var subcategories: [Subcategory] = []
    private(set) var transactions: [TransactionItem] = []

    // MARK: - Form State

    /// Tipo de transacción seleccionado.
    /// didSet limpia state propio de transfer SOLO al SALIR de `.transfer` (not en toggles
    /// .expense ↔ .income). Esto preserva `exchangeRate` para TXs foreign-currency no-transfer.
    var transactionType: TransactionType = .expense {
        didSet {
            // Solo un ingreso puede ser la devolución de un gasto.
            if transactionType != .income, gastoElegido != nil { gastoElegido = nil }
            guard oldValue == .transfer, transactionType != .transfer else { return }
            editingTransferPair = nil
            destinationAccount = nil
            exchangeRate = 1.0
            destinationAmount = 0.0
            isExchangeRateManual = false
        }
    }

    /// Monto como string para el teclado numérico. Vacío = nada escrito: el campo enseña el «0.00» gris de ejemplo
    /// (UX 2.2 · L2-16). Antes arrancaba en «0.00» escrito, en el color del tipo, y parecía ya puesto.
    var amountString: String = "" {
        didSet {
            // Update destination amount if we have a valid transfer context
            if needsExchangeRate {
                updateDestinationAmount()
            }
        }
    }

    /// Cuenta seleccionada (obligatoria para gasto/ingreso)
    var selectedAccount: Account?

    /// Cuenta origen (solo para transferencias)
    var sourceAccount: Account?

    /// Cuenta destino (solo para transferencias)
    var destinationAccount: Account?

    /// Subcategoría seleccionada (obligatoria, salvo en la devolución de un gasto, que toma la del gasto)
    var selectedSubcategory: Subcategory? {
        didSet {
            if selectedSubcategory != nil, gastoElegido != nil { gastoElegido = nil }
        }
    }

    // MARK: - Devolución de un gasto (propuesta E, pieza 6)

    private var gastoElegido: TransactionItem?
    /// Lo que ya devolvieron los demás ingresos unidos a ese gasto, en la moneda del gasto.
    private var otrasDevoluciones: [Double] = []
    /// Cuánto de eso salió de una tasa que no es la exacta.
    private var dudaDeOtras: Double = 0

    /// El gasto del que este ingreso es devolución. Nada se une hasta «Guardar». `nil` si se borró con el formulario
    /// abierto: en iOS 27.x leer un modelo borrado aborta.
    var gastoDevuelto: TransactionItem? {
        guard let gasto = gastoElegido, !gasto.isDeleted, gasto.modelContext != nil else { return nil }
        return gasto
    }

    /// Naturaleza seleccionada (nil = usar la de subcategoría)
    var selectedNeed: SubcategoryNeed?

    /// Fecha de la transacción
    var transactionDate: Date = Date.now

    /// Etiquetas seleccionadas
    var selectedTags: [Tag] = []

    /// Nota libre
    var note: String = ""

    /// Descripciones de registros anteriores (card y6du, 2.3). Se arma una vez en `loadData`.
    private(set) var descriptionSuggestionIndex: [DescriptionSuggestionEntry] = []
    /// La última sugerencia elegida: mientras la descripción siga siendo ese texto, no se propone nada más.
    private var pickedDescriptionSuggestion: String?

    /// Hasta 5 descripciones anteriores para lo escrito, del mismo lado (gasto o ingreso). Nada en transferencias.
    var descriptionSuggestions: [String] {
        guard transactionType != .transfer, note != pickedDescriptionSuggestion else { return [] }
        return DescriptionSuggestionLogic.suggestions(
            for: note, isIncome: transactionType == .income, in: descriptionSuggestionIndex)
    }

    /// Lo que los registros anteriores con cada descripción tienen en común (ajuste 4 de la hoja B1). Se arma con el
    /// mismo fetch que las sugerencias.
    private(set) var descriptionAutofillIndex: [String: DescriptionAutofillConsensus<PersistentIdentifier>] = [:]
    /// Lo que puso el último autocompletado: si sigue igual, otra sugerencia puede cambiarlo.
    private var lastDescriptionAutofill: DescriptionAutofillConsensus<PersistentIdentifier> = .none

    /// Completa la descripción con el texto exacto de la sugerencia y, en un registro nuevo, la cuenta, la subcategoría y
    /// las etiquetas en las que coinciden todos los registros anteriores con ese texto (ajuste 4 de Jürgen sobre la
    /// hoja B1). Lo que la persona eligió en este registro no se pisa: la cuenta, si ya no es la precargada al abrir
    /// (`baselineAccount`); la subcategoría y las etiquetas, si ya hay alguna puesta.
    func applyDescriptionSuggestion(_ text: String, baselineAccount: PersistentIdentifier? = nil, autofills: Bool = false) {
        pickedDescriptionSuggestion = text
        note = text
        if autofills { completarDescripciones() }
        guard autofills, !isTransfer,
              let consensus = descriptionAutofillIndex[
                DescriptionAutofillLogic.key(note: text, isIncome: transactionType == .income)]
        else { return }
        let current = DescriptionAutofillCurrent(
            account: selectedAccount?.persistentModelID,
            baselineAccount: baselineAccount,
            subcategory: selectedSubcategory?.persistentModelID,
            tags: Set(selectedTags.map(\.id)),
            lastAutofill: lastDescriptionAutofill
        )
        let plan = DescriptionAutofillLogic.plan(consensus, current: current)
        var applied = DescriptionAutofillConsensus<PersistentIdentifier>.none
        if let id = plan.account,
           let account = accounts.first(where: { $0.persistentModelID == id && !$0.isArchived }) {
            selectedAccount = account
            currencyCode = account.currencyCode
            applied.account = id
        }
        if gastoDevuelto == nil, let id = plan.subcategory,
           let subcategory = subcategories.first(where: { $0.persistentModelID == id }),
           ManualSubcategoryPickerLogic.isPickable(subcategory, for: transactionType) {
            selectedSubcategory = subcategory
            applied.subcategory = id
        }
        if let ids = plan.tags {
            let lookup = Tag.byIDLookup(tags)
            let found = ids.compactMap { lookup[$0] }.filter(\.isActive).sorted { $0.name < $1.name }
            // Solo si siguen existiendo todas: media lista de etiquetas no es lo que tenían los anteriores.
            if found.count == ids.count {
                selectedTags = found
                applied.tags = ids
            }
        }
        lastDescriptionAutofill = DescriptionAutofillConsensus(
            account: applied.account ?? lastDescriptionAutofill.account,
            subcategory: applied.subcategory ?? lastDescriptionAutofill.subcategory,
            tags: applied.tags ?? lastDescriptionAutofill.tags
        )
    }

    // MARK: - La cápsula de moneda «S/ ▾» (hoja B1)

    /// Las cuentas que la cápsula de moneda tiene en cuenta: activas y de la persona.
    private var currencyMenuAccounts: [AmountCurrencyAccount<PersistentIdentifier>] {
        accounts.filter { !$0.isArchived && !$0.isSystemAccount }.map { account in
            AmountCurrencyAccount(
                id: account.persistentModelID,
                currencyCode: normalizeCurrencyCode(account.currencyCode),
                cardMembers: cardMembers(of: account).map(\.persistentModelID)
            )
        }
    }

    /// Las monedas que ofrece la cápsula. Con una sola, la cápsula no abre nada.
    var amountCurrencyOptions: [AmountCurrencyOption] {
        AmountCurrencyMenuLogic.options(accounts: currencyMenuAccounts, current: amountCurrencyCode)
    }

    /// Elegir una moneda es elegir la cuenta que la tiene: la línea de la tarjeta en esa moneda o la primera cuenta en
    /// ella. El monto escrito no se convierte (L2-16).
    func chooseAmountCurrency(_ code: String) {
        guard let id = AmountCurrencyMenuLogic.target(
            for: code, selected: selectedAccount?.persistentModelID, accounts: currencyMenuAccounts),
              let account = accounts.first(where: { $0.persistentModelID == id }) else { return }
        amountCurrencyOverride = nil
        selectedAccount = account
        currencyCode = account.currencyCode
    }

    /// Código de divisa para el registro
    var currencyCode: String = CurrencyDefaults.defaultCode

    // MARK: - Transfer Exchange Rate

    /// Tipo de cambio para transferencias entre divisas, y en un gasto o ingreso en otra divisa, de la del importe a la
    /// preferida (UX 2.2 · L2-11).
    var exchangeRate: Double = 1.0

    /// Monto en divisa destino (calculado o editado manualmente)
    var destinationAmount: Double = 0.0

    /// Indica si el tipo de cambio fue editado manualmente. En un gasto o ingreso en otra divisa, la tasa editada es la
    /// que se guarda (L2-11): el importe convertido sale de monto × tasa.
    var isExchangeRateManual: Bool = false

    // MARK: - Sheet States

    var showAccountSelector: Bool = false
    var showSourceAccountSelector: Bool = false
    var showDestinationAccountSelector: Bool = false
    var showSubcategorySelector: Bool = false
    var showTagSelector: Bool = false
    var showFavoritesSheet: Bool = false
    var showDatePicker: Bool = false
    var showNeedSelector: Bool = false

    // Quick actions sheets
    var showDeleteConfirmation: Bool = false
    var showSaveAsFavoriteSheet: Bool = false
    var showSaveAsRecurringSheet: Bool = false
    var showSplitCalculator: Bool = false

    // Notification primer
    var showNotificationPrimer: Bool = false

    // MARK: - Validation State

    var showValidationErrors: Bool = false
    var showFutureDateAlert: Bool = false
    var isSaving: Bool = false
    var saveError: String?

    // MARK: - Computed Properties

    /// La región con que se rellena y se lee `amountString`: tienen que ser la misma, o «12.50» se lee como 1250 en las
    /// regiones de punto de miles (es-ES, pt-BR; YAL-382). Se inyecta en las pruebas.
    var amountLocale: Locale = .current

    /// Monto como Double. Con una cuenta escrita («12+8.50»), su resultado; 0 si no se puede guardar.
    var amount: Double {
        MontoConSignosLogic.monto(amountString, locale: amountLocale)
    }

    /// Monto formateado para display
    var formattedAmount: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: amount)) ?? "0.00"
    }

    /// Color del monto según el tipo: el de los tres formularios de registro (`Color.recordFormAmount`, registro
    /// unificado). La transferencia, en el gris de su tipo.
    var amountColor: Color {
        switch transactionType {
        case .expense: return Color.recordFormAmount(isIncome: false)
        case .income: return Color.recordFormAmount(isIncome: true)
        case .transfer: return transactionType.color
        }
    }

    /// Indica si es una transferencia
    var isTransfer: Bool {
        transactionType == .transfer
    }

    /// La fila de categorías a un toque bajo el importe (decisión 21 de 2.3, C2): las tres más usadas en los registros
    /// que el formulario ya carga y, si no llegan a tres, las de arranque de un gasto (Restaurantes, Supermercados y
    /// Taxis y apps). Solo categorías que se pueden elegir a mano para este tipo; vacía en una transferencia.
    var quickPickSubcategories: [Subcategory] {
        guard !isTransfer else { return [] }
        let pickable = subcategories.filter { ManualSubcategoryPickerLogic.isPickable($0, for: transactionType) }
        guard !pickable.isEmpty else { return [] }
        let byID = Dictionary(pickable.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        let used = transactions.compactMap { $0.subcategory?.persistentModelID }.filter { byID[$0] != nil }
        let starters: [PersistentIdentifier] = transactionType == .expense
            ? CategoryQuickPickLogic.expenseStarterSeeds.compactMap { seed in
                pickable.first { CategoryEverydayWords.seed(forName: $0.name) == seed }?.persistentModelID
            }
            : []
        return CategoryQuickPickLogic.pick(usedNewestFirst: used, starters: starters).compactMap { byID[$0] }
    }

    /// Indica si las divisas son diferentes (requiere tipo de cambio)
    var needsExchangeRate: Bool {
        guard isTransfer,
            let source = sourceAccount,
            let dest = destinationAccount
        else {
            return false
        }
        return source.currencyCode != dest.currencyCode
    }

    /// Cuenta efectiva para mostrar (según tipo de transacción)
    var effectiveAccount: Account? {
        isTransfer ? sourceAccount : selectedAccount
    }

    /// Código de divisa efectivo
    var effectiveCurrencyCode: String {
        if let account = effectiveAccount {
            return account.currencyCode
        }
        return currencyCode
    }

    /// La divisa en la que está el IMPORTE que el formulario enseña y guarda.
    ///
    /// **Al editar sin cambiar de cuenta es la de la transacción, no la de la cuenta.** Una fila
    /// desemparejada —50 USD dentro de una cuenta en soles, que dejaba un cambio de divisa de cuenta
    /// o el chat antiguo— se pintaba «S/ 50» y se guardaba como 50 PEN: el número se quedaba y la
    /// divisa cambiaba, sin convertir (ticket `saving-a-mismatched-transaction-relabels-it-without-converting`).
    /// Ahora se pinta, se guarda y se convierte a la preferida en la divisa en la que está. Si la
    /// persona elige otra cuenta, o crea un movimiento, manda la cuenta, como siempre: mover una fila
    /// de cuenta es otro problema (`bulk-update-account-leaves-converted-amount-stale`).
    ///
    /// Las transferencias no entran: cada pata vive en su cuenta y su divisa la fija la cuenta.
    var amountCurrencyCode: String {
        if !isTransfer,
           let editing = editingTransaction,
           let account = selectedAccount,
           editing.account?.persistentModelID == account.persistentModelID {
            return normalizeCurrencyCode(editing.currencyCode)
        }
        if !isTransfer,
           let override = amountCurrencyOverride,
           override.accountID == selectedAccount?.persistentModelID {
            return override.currencyCode
        }
        return effectiveCurrencyCode
    }

    /// La divisa de un importe que llega de fuera con su propia divisa —un favorito o la copia de un registro— y no es
    /// la de su cuenta (card `tablero-desde-un-movimiento-en-dolares-de-una-cu-4k2q`): 50 USD en una cuenta en soles
    /// siguen siendo 50 USD, sin convertir, mientras la cuenta sea esa. Elegir otra cuenta la descarta, como al editar.
    struct AmountCurrencyOverride: Equatable {
        let currencyCode: String
        let accountID: PersistentIdentifier
    }

    var amountCurrencyOverride: AmountCurrencyOverride?

    /// Fija la divisa del importe si no es la de la cuenta; si lo es, no hace falta nada.
    func keepAmountCurrency(_ code: String?, for account: Account?) {
        guard let code, let account else {
            amountCurrencyOverride = nil
            return
        }
        let normalized = normalizeCurrencyCode(code)
        amountCurrencyOverride = normalized == normalizeCurrencyCode(account.currencyCode)
            ? nil
            : AmountCurrencyOverride(currencyCode: normalized, accountID: account.persistentModelID)
    }

    /// Suelta el registro (y su pareja de transferencia) que el formulario acaba de borrar. El formulario sigue presentado
    /// mientras se cierra y su `body` lee `amountCurrencyCode`, que leía el registro: en iOS 27.x leer un modelo borrado
    /// aborta (card 1w89). La divisa que se enseñaba —leída ANTES de borrar— se conserva, como al duplicar.
    func releaseDeletedRecord(keepingAmountCurrency code: String) {
        if !isTransfer {
            keepAmountCurrency(code, for: selectedAccount)
        }
        editingTransaction = nil
        editingTransferPair = nil
    }

    // MARK: - Context Setup

    func setContext(_ context: ModelContext) {
        self.modelContext = context
        loadData()
    }

    func loadData() {
        guard let context = modelContext else { return }

        // Load accounts
        let accountsDescriptor = FetchDescriptor<Account>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            accounts = try context.fetch(accountsDescriptor)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading accounts: \(error)")
            #endif
        }

        // Load categories
        let categoriesDescriptor = FetchDescriptor<Category>(
            sortBy: [SortDescriptor(\.sortOrder)]
        )
        do {
            categories = try context.fetch(categoriesDescriptor)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading categories: \(error)")
            #endif
        }

        // Load tags
        let tagsDescriptor = FetchDescriptor<Tag>(
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            tags = try context.fetch(tagsDescriptor)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading tags: \(error)")
            #endif
        }

        // Load visible subcategories
        let subcategoriesDescriptor = FetchDescriptor<Subcategory>(
            predicate: #Predicate<Subcategory> { $0.isVisible },
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            subcategories = try context.fetch(subcategoriesDescriptor)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading subcategories: \(error)")
            #endif
        }

        // Load transactions (for recent suggestions)
        var transactionsDescriptor = FetchDescriptor<TransactionItem>(
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
        transactionsDescriptor.fetchLimit = 100
        do {
            transactions = try context.fetch(transactionsDescriptor)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading transactions: \(error)")
            #endif
        }

        pedirDescripciones(context: context)
    }

    // MARK: - Descripciones anteriores

    /// La lectura de descripciones pedida que aún no corrió.
    private var cargaDescripciones: Task<Void, Never>?
    private var almacenDeDescripciones = BoundStoreContext()
    /// Lo que espera: la hoja ya entró. Nadie llega a escribir una descripción antes.
    static let esperaDescripciones: Duration = .milliseconds(600)

    /// Las descripciones se leen con el formulario ya en pantalla (YAL-913): leer 1.000 registros y armar los dos índices
    /// ocupaba el hilo principal ~64 ms en un iPhone 14 mientras la hoja se abría, y hasta enfocar el concepto no hacen falta.
    private func pedirDescripciones(context: ModelContext) {
        cargaDescripciones?.cancel()
        almacenDeDescripciones.bind(context)
        cargaDescripciones = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.esperaDescripciones)
            } catch {
                return
            }
            self?.completarDescripciones()
        }
    }

    /// Lee ya lo pedido, si sigue pendiente. Quien necesite los índices antes de la espera llama aquí.
    func completarDescripciones() {
        guard cargaDescripciones != nil else { return }
        cargaDescripciones?.cancel()
        cargaDescripciones = nil
        guard let context = almacenDeDescripciones.liveContext else { return }
        // Las últimas 1.000 con texto (card y6du). Basta para la frecuencia de lo que la persona escribe a diario y se
        // lee una vez por apertura.
        var notesDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { $0.note != nil },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        notesDescriptor.fetchLimit = 1000
        do {
            let withNotes = try context.fetch(notesDescriptor)
            descriptionSuggestionIndex = DescriptionSuggestionLogic.buildIndex(from: withNotes)
            descriptionAutofillIndex = Self.buildDescriptionAutofillIndex(from: withNotes)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error loading description suggestions: \(error)")
            #endif
        }
    }

    /// El acuerdo por descripción de los registros ya leídos (sin transferencias ni ajustes, como las sugerencias).
    static func buildDescriptionAutofillIndex(
        from transactions: [TransactionItem]
    ) -> [String: DescriptionAutofillConsensus<PersistentIdentifier>] {
        DescriptionAutofillLogic.index(rows: transactions.compactMap { tx in
            guard tx.balanceAdjustmentType == nil, let note = tx.note else { return nil }
            let sample = DescriptionAutofillSample(
                account: tx.account?.persistentModelID,
                subcategory: tx.subcategory?.persistentModelID,
                tags: tx.resolvedTagIDs() ?? []
            )
            return (note, TransactionClassificationLogic.isIncome(tx), sample)
        })
    }

    // MARK: - Validation

    var isAmountValid: Bool {
        amount > 0 && amount <= 999_999_999
    }

    var isAccountValid: Bool {
        if isTransfer {
            return sourceAccount != nil && destinationAccount != nil
        }
        return selectedAccount != nil
    }

    var isTransferAccountsValid: Bool {
        guard isTransfer else { return true }
        guard let source = sourceAccount, let dest = destinationAccount else {
            return false
        }
        return source.persistentModelID != dest.persistentModelID
    }

    /// Prepara el estado para una transferencia (UX 2.2 · L2-1): el origen es la cuenta que ya tenía el formulario (la de
    /// la regla de la cuenta precargada, o la que eligió la persona) y, si no había, la misma regla. El destino va vacío
    /// salvo que haya exactamente dos cuentas: entonces, la otra. Antes ponía la primera por nombre en los dos, también
    /// con cinco cuentas, y la persona pasaba dinero a una cuenta que no había elegido.
    func prepareForTransfer(allAccounts: [Account]) {
        if sourceAccount == nil {
            sourceAccount = selectedAccount
        }
        if sourceAccount == nil {
            sourceAccount = prefilledAccount()
        }
        if destinationAccount == nil {
            let destinationID = TransactionAccountPrefillLogic.transferDestination(
                candidates: prefillCandidates(),
                filter: accountPrefillFilter,
                source: sourceAccount?.persistentModelID
            )
            destinationAccount = destinationID.flatMap { id in accounts.first { $0.persistentModelID == id } }
        }
    }

    // MARK: - Cuenta precargada (UX 2.2 · L2-1)

    /// El filtro de cuentas de `SessionState` en el momento de abrir el formulario. Lo pone la vista.
    var accountPrefillFilter: TransactionAccountPrefillLogic.Filter<PersistentIdentifier> = .none

    /// La última cuenta usada (`LastUsedAccountStore`) al abrir el formulario. La pone la vista.
    var lastUsedAccountShortcutID: String?

    /// Las cuentas cargadas tal como las ve la regla.
    func prefillCandidates() -> [TransactionAccountPrefillLogic.Candidate<PersistentIdentifier>] {
        let roles = AccountLineLogic.resolve(accounts.map { AccountLineNode($0) })
        return accounts.map { account in
            TransactionAccountPrefillLogic.Candidate(
                id: account.persistentModelID,
                shortcutID: account.shortcutID.uuidString,
                isActive: !account.isArchived && !account.isSystemAccount,
                isLine: roles[account.shortcutID]?.isLine ?? false
            )
        }
    }

    /// La cuenta que da la regla, o `nil`.
    func prefilledAccount() -> Account? {
        guard let id = TransactionAccountPrefillLogic.account(
            candidates: prefillCandidates(),
            filter: accountPrefillFilter,
            lastUsedShortcutID: lastUsedAccountShortcutID
        ) else { return nil }
        return accounts.first { $0.persistentModelID == id }
    }

    /// Pone la cuenta de la regla en un registro nuevo. No pisa una cuenta ya puesta.
    func applyAccountPrefillRule() {
        guard selectedAccount == nil, let account = prefilledAccount() else { return }
        selectedAccount = account
        sourceAccount = account
        currencyCode = account.currencyCode
    }

    var isSubcategoryValid: Bool {
        // Para transferencias, subcategoría es opcional
        if isTransfer {
            return true
        }
        return selectedSubcategory != nil || gastoDevuelto != nil
    }

    var canSave: Bool {
        isAmountValid && isAccountValid && isTransferAccountsValid && isSubcategoryValid
    }

    // MARK: - Lo que falta para guardar (UX 2.2 · L2-2)

    /// Un campo obligatorio que aún no está.
    enum MissingField: Equatable {
        case amount, account, category, sourceAccount, destinationAccount

        /// Cómo se nombra en la línea de encima de «Guardar» («la cuenta», «la categoría»…).
        var phrase: String {
            switch self {
            case .amount: return L10n.UXL2.missingAmount
            case .account: return L10n.UXL2.missingAccount
            case .category: return L10n.UXL2.missingCategory
            case .sourceAccount: return L10n.UXL2.missingSourceAccount
            case .destinationAccount: return L10n.UXL2.missingDestinationAccount
            }
        }
    }

    /// Lo que falta, en el orden en que se ve en pantalla (monto, cuenta, categoría).
    var missingFieldsForSave: [MissingField] {
        var missing: [MissingField] = []
        if !isAmountValid { missing.append(.amount) }
        if isTransfer {
            if sourceAccount == nil { missing.append(.sourceAccount) }
            if destinationAccount == nil { missing.append(.destinationAccount) }
        } else {
            if selectedAccount == nil { missing.append(.account) }
            if !isSubcategoryValid { missing.append(.category) }
        }
        return missing
    }

    /// La línea viva sobre «Guardar» mientras está apagado: «Para guardar, falta la cuenta y la categoría», o «Elige dos
    /// cuentas distintas» si origen y destino coinciden. `nil` cuando se puede guardar.
    var saveBlockedMessage: String? {
        guard !canSave else { return nil }
        switch MontoConSignosLogic.estado(amountString, locale: amountLocale) {
        case .noPositivo: return MontoYFavoritoText.noPositivo
        case .noSeEntiende: return MontoYFavoritoText.noSeEntiende
        case .sinCuenta, .resultado: break
        }
        if isTransfer, sourceAccount != nil, destinationAccount != nil, !isTransferAccountsValid {
            return L10n.UXL2.chooseTwoDifferentAccounts
        }
        let phrases = missingFieldsForSave.map(\.phrase)
        guard !phrases.isEmpty else { return nil }
        return L10n.UXL2.missingToSave(phrases.formatted(.list(type: .and).locale(AppLocale.current)))
    }

    /// ¿Este chip lleva el borde de «falta»? Solo con monto: el formulario recién abierto no se llena de bordes.
    func marksMissing(_ field: MissingField) -> Bool {
        isAmountValid && missingFieldsForSave.contains(field)
    }

    // MARK: - ¿Hay algo escrito? (UX 2.2 · L2-4)

    /// Lo que la persona puede escribir o elegir en el formulario. Dos fotos iguales = nada cambió.
    struct FormSnapshot: Equatable {
        let type: TransactionType
        let amount: Double
        let account: PersistentIdentifier?
        let source: PersistentIdentifier?
        let destination: PersistentIdentifier?
        let subcategory: PersistentIdentifier?
        /// La naturaleza efectiva (la elegida o la de la subcategoría): la elegida se rellena en un `onChange` después de
        /// abrir, y compararla a secas daba «cambió» en un registro que nadie tocó.
        let need: SubcategoryNeed?
        let day: Date
        let tags: [PersistentIdentifier]
        let note: String
        let splitTotal: Double?
        let refundExpense: PersistentIdentifier?
    }

    var formSnapshot: FormSnapshot {
        FormSnapshot(
            type: transactionType,
            amount: amount,
            account: selectedAccount?.persistentModelID,
            source: isTransfer ? sourceAccount?.persistentModelID : nil,
            destination: isTransfer ? destinationAccount?.persistentModelID : nil,
            subcategory: selectedSubcategory?.persistentModelID,
            need: selectedNeed ?? selectedSubcategory?.need,
            day: Calendar.current.startOfDay(for: transactionDate),
            tags: selectedTags.map(\.persistentModelID),
            note: note,
            splitTotal: splitTotalAmount,
            refundExpense: gastoDevuelto?.persistentModelID
        )
    }

    // MARK: - Field Validation States

    var amountValidation: FieldValidationState {
        if !showValidationErrors { return .empty }
        return isAmountValid ? .valid : .invalid(message: L10n.Validation.enterAmountGreaterThanZero)
    }

    var accountValidation: FieldValidationState {
        if isTransfer {
            // Same-account error shows immediately (no showValidationErrors gate)
            if sourceAccount != nil, destinationAccount != nil, !isTransferAccountsValid {
                return .invalid(message: L10n.Validation.accountsMustBeDifferent)
            }
            if !showValidationErrors { return .empty }
            if sourceAccount == nil {
                return .invalid(message: L10n.Validation.selectSourceAccount)
            }
            if destinationAccount == nil {
                return .invalid(message: L10n.Validation.selectDestinationAccount)
            }
            return .valid
        }
        if !showValidationErrors { return .empty }
        return selectedAccount != nil ? .valid : .invalid(message: L10n.Validation.selectAccount)
    }

    var subcategoryValidation: FieldValidationState {
        if !showValidationErrors { return .empty }
        if isTransfer { return .valid }
        return isSubcategoryValid
            ? .valid : .invalid(message: L10n.Validation.selectSubcategory)
    }

    // MARK: - Tarjeta con varias divisas (entrega 3)

    /// La cuenta de la tarjeta de `account` en la divisa `currency` (`AccountCardLogic.route`): la decisión 6 de Jürgen, se
    /// elige la tarjeta y la divisa del importe decide la línea. Si la tarjeta no tiene cuenta en esa divisa, la cuenta
    /// elegida tal cual (no se salta a la principal: una línea archivada o una divisa sin línea no cambian de cuenta). Una
    /// cuenta sin líneas vuelve tal cual.
    func routed(_ account: Account, toCurrency currency: String) -> Account {
        let nodes = accounts.map { AccountLineNode($0) }
        guard let route = AccountCardLogic.route(chosenID: account.shortcutID, currencyCode: currency, nodes: nodes),
              !route.isFallback,
              let target = accounts.first(where: { $0.shortcutID == route.accountID }) else { return account }
        return target
    }

    /// Las cuentas de la tarjeta de `account` (la principal y sus líneas vivas), si tiene líneas; si no, vacío. Son las
    /// pastillas de divisa del formulario.
    func cardMembers(of account: Account?) -> [Account] {
        guard let account else { return [] }
        let members = AccountCardLogic.liveMembers(of: account.shortcutID, nodes: accounts.map { AccountLineNode($0) })
        guard members.count > 1 else { return [] }
        return members.compactMap { member in accounts.first { $0.shortcutID == member.id } }
    }

    /// Elegir una divisa de la tarjeta es elegir su línea (o la principal).
    func selectCardMember(_ member: Account) {
        selectedAccount = member
        currencyCode = member.currencyCode
    }

    // MARK: - Prefill

    /// Pre-rellena el formulario desde contexto externo
    func prefill(
        accountID: PersistentIdentifier?,
        categoryID: PersistentIdentifier?,
        subcategoryName: String?,
        accounts: [Account],
        subcategories: [Subcategory]
    ) {
        // Pre-rellenar cuenta
        if let accountID = accountID,
            let account = accounts.first(where: { $0.persistentModelID == accountID })
        {
            selectedAccount = account
            sourceAccount = account
            currencyCode = account.currencyCode
        }

        // Pre-rellenar subcategoría
        if let subcategoryName = subcategoryName,
            let subcategory = subcategories.first(where: { $0.name == subcategoryName })
        {
            selectedSubcategory = subcategory
            // Ajustar tipo según la categoría
            if subcategory.safeCategory.isIncome {
                transactionType = .income
            } else {
                transactionType = .expense
            }
        }
    }

    /// Overload para prefill desde el chat (`Edit` en `ChatTransactionDraftCard`).
    /// Acepta IDs directos (no busca por name), monto, fecha, nota, tags e isExpense.
    /// Si los IDs están stale, los campos quedan vacíos y el user puede corregirlos.
    func prefill(
        fromChatDraft draft: ChatDraftPrefill,
        accounts: [Account],
        subcategories: [Subcategory]
    ) {
        if let accountID = draft.accountID,
            let account = accounts.first(where: { $0.persistentModelID == accountID })
        {
            // Con una tarjeta, la divisa del borrador decide la línea (entrega 3).
            let target = routed(account, toCurrency: draft.currencyCode)
            selectedAccount = target
            sourceAccount = account
            currencyCode = target.currencyCode
        } else {
            currencyCode = draft.currencyCode
        }

        if let subcategoryID = draft.subcategoryID,
            let subcategory = subcategories.first(where: { $0.persistentModelID == subcategoryID })
        {
            selectedSubcategory = subcategory
        }

        transactionType = draft.isExpense ? .expense : .income

        if let amount = draft.amount {
            let amountDouble = NSDecimalNumber(decimal: amount).doubleValue
            amountString = MontoEditableLocal.texto(amountDouble, locale: amountLocale)
        }

        transactionDate = draft.date

        if !draft.note.isEmpty {
            note = draft.note
        }

        // Tags: matchear por ID contra los tags fetcheados al setContext.
        // Si los tagIDs están stale, simplemente se ignoran.
        if !draft.tagIDs.isEmpty, !tags.isEmpty {
            let matched = tags.filter { draft.tagIDs.contains($0.persistentModelID) }
            if !matched.isEmpty {
                selectedTags = matched
            }
        }
    }

    // MARK: - Borrador que sobrevive al cierre (card 77j1)

    /// Lo escrito en el formulario, para guardarlo al pasar a segundo plano (`NewRecordDraftStore`). Las entidades van
    /// por su identidad estable: el `PersistentIdentifier` no se puede volver a buscar con seguridad tras relanzar.
    func makeDraft(now: Date = .now) -> SavedNewRecordDraft {
        SavedNewRecordDraft(
            savedAt: now,
            type: transactionType.rawValue,
            // Una cuenta se guarda ya hecha, como al salir del campo.
            amountString: MontoConSignosLogic.cerrado(amountString, locale: amountLocale),
            currencyCode: currencyCode,
            accountID: selectedAccount?.shortcutID,
            sourceAccountID: isTransfer ? sourceAccount?.shortcutID : nil,
            destinationAccountID: isTransfer ? destinationAccount?.shortcutID : nil,
            subcategoryID: selectedSubcategory?.shortcutID,
            need: selectedNeed?.rawValue,
            date: transactionDate,
            tagIDs: selectedTags.map(\.id),
            note: note,
            exchangeRate: exchangeRate,
            isExchangeRateManual: isExchangeRateManual,
            destinationAmount: destinationAmount,
            refundExpense: gastoDevuelto.map {
                .init(createdAt: $0.createdAt, syncID: $0.syncID, date: $0.date, amount: $0.amount)
            }
        )
    }

    /// Vuelve a poner en el formulario un borrador guardado. Lo que ya no existe (una cuenta archivada o borrada, una
    /// subcategoría, una etiqueta) se queda como estaba: vacío, para que la persona lo elija otra vez.
    func apply(_ draft: SavedNewRecordDraft) {
        if let type = TransactionType(rawValue: draft.type) {
            transactionType = type
        }
        if let id = draft.accountID, let account = accounts.first(where: { $0.shortcutID == id }) {
            selectedAccount = account
        }
        if let id = draft.sourceAccountID, let account = accounts.first(where: { $0.shortcutID == id }) {
            sourceAccount = account
        }
        if let id = draft.destinationAccountID, let account = accounts.first(where: { $0.shortcutID == id }) {
            destinationAccount = account
        }
        currencyCode = draft.currencyCode
        if let id = draft.subcategoryID {
            let all = categories.flatMap { $0.subcategories ?? [] }
            selectedSubcategory = all.first { $0.shortcutID == id }
        }
        selectedNeed = draft.need.flatMap(SubcategoryNeed.init(rawValue:))
        transactionDate = draft.date
        if !draft.tagIDs.isEmpty {
            selectedTags = tags.filter { draft.tagIDs.contains($0.id) }
        }
        note = draft.note
        exchangeRate = draft.exchangeRate
        isExchangeRateManual = draft.isExchangeRateManual
        amountString = draft.amountString
        destinationAmount = draft.destinationAmount
        if transactionType == .income, let gasto = draft.refundExpense.flatMap(buscarGasto) { elegirGasto(gasto) }
    }

    // MARK: - El gasto de una devolución

    /// Marca el ingreso como devolución de `gasto`. Ocupa el sitio de la categoría: la pone el gasto al guardar.
    func elegirGasto(_ gasto: TransactionItem) {
        selectedSubcategory = nil
        gastoElegido = gasto
        otrasDevoluciones = []
        dudaDeOtras = 0
        guard let modelContext else { return }
        do {
            let otras = try DevolucionesService.devoluciones(de: gasto, context: modelContext)
                .filter { $0.persistentModelID != editingTransaction?.persistentModelID }
                .map {
                    GroupBridgeStatsAdjustment.refundInExpenseCurrency(
                        $0, expense: gasto, converter: CurrencyConverter.shared)
                }
            otrasDevoluciones = otras.map(\.value)
            dudaDeOtras = otras.reduce(0) { $0 + $1.approximateMagnitude }
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error: reading the refunds of the expense: \(error)")
            #endif
        }
    }

    /// Quita el gasto. Un registro guardado vuelve a la categoría que tenía, o a «Reembolsos» si ya era devolución, como
    /// en el resto de la app; uno nuevo se queda sin categoría.
    func quitarGasto() {
        gastoElegido = nil
        guard let editing = editingTransaction, !editing.isDeleted, let modelContext else { return }
        guard let bolsa = editing.refundBagID, !bolsa.isEmpty else {
            selectedSubcategory = editing.subcategory
            return
        }
        do {
            selectedSubcategory = try DevolucionesService.subcategoriaDeReembolsos(context: modelContext)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error: reading the refunds category: \(error)")
            #endif
        }
    }

    /// Al abrir una devolución guardada: es un ingreso con su gasto. Si el gasto aún no llegó por la nube, no cambia nada.
    func cargarDevolucion(de tx: TransactionItem) {
        guard tx.amount > 0, let modelContext else { return }
        do {
            guard let gasto = try DevolucionesService.gasto(de: tx, context: modelContext) else { return }
            transactionType = .income
            elegirGasto(gasto)
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error: reading the expense of a refund: \(error)")
            #endif
        }
    }

    /// `true` si este ingreso puede marcarse como devolución: uno nuevo, o uno guardado corriente.
    var puedeSerDevolucion: Bool {
        guard transactionType == .income, let modelContext else { return false }
        guard let editing = editingTransaction else { return true }
        return !editing.isDeleted && DevolucionesService.puedeSerDevolucion(editing, context: modelContext)
    }

    /// Cómo queda tu parte del gasto al guardar este ingreso. `nil` sin gasto o sin monto.
    var previaDevolucion: VistaPreviaDevolucion? {
        guard let gasto = gastoDevuelto, amount > 0 else { return nil }
        var esta = amount
        var duda = 0.0
        if amountCurrencyCode != gasto.currencyCode {
            if let tasa = ForeignManualRateLogic.manualRate(
                isManual: isExchangeRateManual, isTransfer: false, rate: exchangeRate,
                amountCurrency: amountCurrencyCode, preferredCurrency: gasto.currencyCode),
               gasto.currencyCode == CurrencyDefaults.currentPreferred {
                esta = (ForeignManualRateLogic.converted(amount, rate: tasa) as NSDecimalNumber).doubleValue
            } else {
                let convertido = CurrencyConverter.shared.convertChecked(
                    Decimal(amount), from: amountCurrencyCode, to: gasto.currencyCode, on: transactionDate)
                esta = (convertido.amount as NSDecimalNumber).doubleValue
                duda = convertido.quality.isExact ? 0 : esta
            }
        }
        return VistaPreviaDevolucion(
            gasto: gasto.amount, otras: otrasDevoluciones, esta: esta, dudaDeOtras: dudaDeOtras, dudaDeEsta: duda)
    }

    private func buscarGasto(_ guardado: SavedNewRecordDraft.RefundExpense) -> TransactionItem? {
        guard let modelContext else { return nil }
        let desde = guardado.createdAt.addingTimeInterval(-0.001)
        let hasta = guardado.createdAt.addingTimeInterval(0.001)
        do {
            let candidatos = try modelContext.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.createdAt >= desde && $0.createdAt <= hasta }))
            let gasto = candidatos.first { guardado.syncID != nil && $0.syncID == guardado.syncID }
                ?? candidatos.first { $0.amount == guardado.amount && $0.date == guardado.date }
            guard let gasto, DevolucionesService.puedeRecibirDevoluciones(gasto, context: modelContext) else { return nil }
            return gasto
        } catch {
            #if DEBUG
            print("NewTransactionViewModel: Error: restoring the expense of a refund: \(error)")
            #endif
            return nil
        }
    }

    // MARK: - Numeric Keypad

    /// Añade un dígito al monto
    func appendDigit(_ digit: String) {
        if amountString == "0" && digit != "." {
            amountString = digit
        } else if digit == "." {
            if !amountString.contains(".") {
                amountString += digit
            }
        } else {
            // Limitar decimales a 2
            if let dotIndex = amountString.firstIndex(of: ".") {
                let decimalPart = amountString[amountString.index(after: dotIndex)...]
                if decimalPart.count >= 2 {
                    return
                }
            }
            amountString += digit
        }
        updateDestinationAmount()
    }

    /// Borra el último dígito
    func deleteLastDigit() {
        if amountString.count > 1 {
            amountString.removeLast()
        } else {
            amountString = "0"
        }
        updateDestinationAmount()
    }

    /// Limpia el monto
    func clearAmount() {
        amountString = "0"
        updateDestinationAmount()
    }

    // MARK: - Exchange Rate

    /// Actualiza el monto destino basado en el tipo de cambio
    func updateDestinationAmount() {
        if needsExchangeRate {
            destinationAmount = amount * exchangeRate
        }
    }

    /// Actualiza el tipo de cambio cuando se edita el monto destino
    func updateExchangeRateFromDestination() {
        guard amount > 0 else { return }
        exchangeRate = destinationAmount / amount
        isExchangeRateManual = true
    }

    /// Carga el tipo de cambio del servicio (solo para transfers entre cuentas de diferente divisa)
    func loadExchangeRate(context: ModelContext) async {
        // Only load exchange rate for transfers between accounts with different currencies
        // For regular transactions, the rate is set during prefill and should not be reset here
        guard needsExchangeRate,
            let source = sourceAccount,
            let dest = destinationAccount
        else {
            // Don't reset exchangeRate here - it may have been set during prefill for display purposes
            return
        }

        // Ensure we have rates for the transaction date
        let dateInterval = DateInterval(start: transactionDate, duration: 0)

        // If date is today, fetch latest rates specifically (timeseries might lag)
        if Calendar.current.isDateInToday(transactionDate) {
            await ExchangeRateService.shared.updateTodayIfNeeded(context: context)
        }

        await ExchangeRateService.shared.ensureRates(for: dateInterval, context: context)

        if let rate = CurrencyConverter.shared.getDisplayRate(
            from: source.currencyCode,
            to: dest.currencyCode,
            date: transactionDate,
            context: context
        ) {
            exchangeRate = rate
            isExchangeRateManual = false
            updateDestinationAmount()
        }
    }

    // MARK: - Tipo de cambio de un gasto o ingreso en otra divisa (UX 2.2 · L2-11)

    /// ¿El importe está en una divisa que no es la preferida? Entonces el formulario enseña la equivalencia y la tasa.
    var showsForeignEquivalence: Bool {
        !isTransfer && effectiveAccount != nil
            && normalizeCurrencyCode(amountCurrencyCode) != normalizeCurrencyCode(CurrencyDefaults.currentPreferred)
    }

    /// Carga la tasa de la divisa del importe a la preferida para la fecha del registro, también al crear (antes solo se
    /// cargaba al editar, y una cuenta en dólares no enseñaba cuánto era en soles). Una tasa escrita a mano se respeta si
    /// `keepManual`; al cambiar de cuenta se descarta.
    ///
    /// Al editar sin cambiar de cuenta ni de día se queda la tasa guardada en el registro, la que ya enseñaba.
    func loadForeignExchangeRate(context: ModelContext, keepManual: Bool) async {
        guard showsForeignEquivalence else { return }
        if keepManual && isExchangeRateManual { return }
        if let editing = editingTransaction,
           editing.account?.persistentModelID == selectedAccount?.persistentModelID,
           Calendar.current.isDate(editing.date, inSameDayAs: transactionDate),
           editing.exchangeRate != 1.0 {
            exchangeRate = editing.exchangeRate
            isExchangeRateManual = false
            return
        }
        let from = amountCurrencyCode
        let to = CurrencyDefaults.currentPreferred
        let date = transactionDate
        if Calendar.current.isDateInToday(date) {
            await ExchangeRateService.shared.updateTodayIfNeeded(context: context)
        }
        await ExchangeRateService.shared.ensureRates(for: DateInterval(start: date, duration: 0), context: context)
        // Mientras llegaba la tasa la persona pudo cambiar de cuenta o de fecha: solo vale si sigue siendo la misma pregunta.
        guard showsForeignEquivalence, amountCurrencyCode == from, transactionDate == date,
              !(keepManual && isExchangeRateManual) else { return }
        if let rate = CurrencyConverter.shared.getDisplayRate(from: from, to: to, date: date, context: context),
           CurrencyConverter.isUsableRate(rate) {
            exchangeRate = rate
            isExchangeRateManual = false
        }
    }

    /// La tasa escrita a mano en la cápsula (L2-11).
    func setManualForeignRate(_ rate: Double) {
        guard rate > 0, rate.isFinite else { return }
        exchangeRate = rate
        isExchangeRateManual = true
    }

    // MARK: - Editing State

    /// Transaction being edited (if any)
    var editingTransaction: TransactionItem?

    /// Transfer pair being edited (outflow, inflow)
    var editingTransferPair: (out: TransactionItem, in: TransactionItem)?

    // ... (rest of the class)

    // MARK: - Save

    /// Guarda la transacción en el contexto
    /// - Returns: The created or updated transactions (useful for tracking IDs)
    /// Fast validation (no I/O) — safe to call before optimistic UI
    func preValidate() -> Bool {
        showValidationErrors = true
        if Calendar.current.compare(transactionDate, to: Date.now, toGranularity: .day) == .orderedDescending {
            showFutureDateAlert = true
            // Validación que no deja seguir (card C4; mapa de `DS.Haptic`): vibra con la alerta.
            DS.Haptic.error()
            return false
        }
        return canSave
    }

    func save(context: ModelContext) -> [TransactionItem]? {
        guard preValidate() else { return nil }

        // Capture before save — editingTransaction gets set during saveNormalTransaction
        let isNewTransaction = editingTransaction == nil && editingTransferPair == nil

        isSaving = true

        do {
            var result: [TransactionItem] = []
            if isTransfer {
                let (outTx, inTx) = try saveTransfer(context: context)
                editingTransferPair = (outTx, inTx)
                result = [outTx, inTx]
            } else {
                let tx = try saveNormalTransaction(context: context)
                editingTransaction = tx
                result = [tx]
            }
            try context.save()
            SessionState.shared.incrementDataVersion()

            // Memoria per-device (App Group) para fallback de QuickExpenseIntent.
            if let savedAccount = result.first?.account {
                LastUsedAccountStore.write(savedAccount.shortcutID.uuidString)
                // Con la última cuenta usada cambia la moneda de la notificación de Apple Pay (L15-8). Una vuelta después:
                // relee cuentas y borradores (~10 ms) y nadie lo espera para cerrar el formulario (YAL-120).
                // La tarea retiene el contenedor: un contexto cuyo contenedor ya se soltó tumba el proceso al leer.
                let container = context.container
                Task {
                    withExtendedLifetime(container) { ApplePayDraftService.refreshCurrencyHint(context: context) }
                }
            }

            // Update widget cache deferred — don't block save UI
            Task {
                WidgetDataCache.updateCache(context: context)
            }

            // Track new transaction count for notification primer
            if isNewTransaction {
                // Telemetría propia: «usó esta función», como mucho una vez al día (solo altas, no ediciones).
                MetricsService.used(isTransfer ? .transferencia : .registrarMovimiento)
                // Telemetría del usuario nuevo (card 4b7h): el primer gasto o ingreso propio, si no era de prueba.
                if !isTransfer { NewUserMetrics.created(.firstExpense) }
                let count = UserDefaults.standard.integer(forKey: "transactionsSavedCount") + 1
                UserDefaults.standard.set(count, forKey: "transactionsSavedCount")

                // Check if we should prompt for App Store review
                if ReviewPromptService.shouldPrompt(transactionCount: count) {
                    RouterEntryGate.shared.submit(.requestAppStoreReview)
                }

                // Check milestone upgrade for Free users
                if !FeatureGateService.shared.isProUser,
                   ProUpsellService.shared.shouldShowMilestone(transactionCount: count),
                   let milestone = ProUpsellService.shared.nextMilestone(for: count) {
                    // El one-shot lo quema MilestoneUpgradeSheet.onAppear: quemarlo
                    // aquí (antes de presentar) perdía el milestone si el sheet
                    // quedaba tapado. Dedup en cola por id "milestone:n".
                    RouterEntryGate.shared.submit(.presentMilestoneUpgrade(milestone))
                }
            }

            isSaving = false
            return result
        } catch DevolucionesService.Fallo.noEsUnGasto {
            // Otro teléfono lo borró o lo cambió mientras el formulario estaba abierto. Aún no se escribió nada.
            saveError = DevolucionesEIngresoText.fallo
            DS.Haptic.error()
            isSaving = false
            return nil
        } catch {
            #if DEBUG
            print("Error saving transaction: \(error)")
            #endif
            saveError = L10n.Common.saveError
            DS.Haptic.error()
            isSaving = false
            return nil
        }
    }

    /// El importe con el signo que se guarda: lo pone el tipo, salvo al editar una DEVOLUCIÓN (un importe contrario a su
    /// categoría, +30 en Comida) que sigue en su lado. El formulario la enseña sin signo, y ponerlo por el tipo la
    /// convertía en un gasto con solo abrirla y guardarla. Se lee antes de tocar el registro. Una pata de transferencia no
    /// es una devolución: su signo dice si entra o sale.
    private func signedAmountToSave(context: ModelContext) throws -> Double {
        let byType = transactionType.isNegative ? -amount : amount
        guard let editing = editingTransaction,
              editing.balanceAdjustmentType != TransactionItem.adjustmentTypeTransfer else { return byType }
        let wasIncome = TransactionClassificationLogic.isIncome(editing)
        let isRefund = wasIncome ? editing.amount < 0 : editing.amount > 0
        // La devolución de un gasto se abre como ingreso: si ahora es un gasto, es porque la persona cambió el tipo.
        if isRefund, !wasIncome, try DevolucionesService.gasto(de: editing, context: context) != nil { return byType }
        return isRefund && wasIncome == (transactionType == .income) ? -byType : byType
    }

    private func saveNormalTransaction(context: ModelContext) throws -> TransactionItem {
        let gasto = gastoDevuelto
        guard let account = selectedAccount, gasto != nil || selectedSubcategory != nil else {
            throw TransactionSaveError.missingRequiredFields
        }
        // Antes de tocar nada: un fallo aquí no deja el registro a medias.
        if let gasto, !DevolucionesService.puedeRecibirDevoluciones(gasto, context: context) {
            throw DevolucionesService.Fallo.noEsUnGasto
        }
        // Una devolución lleva la categoría de su gasto, para restar de ella.
        let subcategory = gasto == nil ? selectedSubcategory : gasto?.subcategory

        let finalAmount = try signedAmountToSave(context: context)
        let preferredCode = CurrencyDefaults.currentPreferred
        // Se lee ANTES de tocar `editingTransaction`: es la divisa en la que la pantalla enseñaba el
        // importe, y es la que se guarda.
        let stampedCurrency = amountCurrencyCode

        // `convertChecked`: el flujo principal de la app PERSISTE este número. `convert` tira la
        // calidad de la tasa, así que una conversión aproximada nacía sellada como definitiva.
        //
        // Con la tasa escrita a mano en la cápsula (UX 2.2 · L2-11) manda esa: es la que usó su banco y la que la persona
        // vio en la equivalencia. Es exacta por definición.
        let amountInPreferred: Decimal
        let isExactConversion: Bool
        if let manualRate = ForeignManualRateLogic.manualRate(
            isManual: isExchangeRateManual,
            isTransfer: isTransfer,
            rate: exchangeRate,
            amountCurrency: stampedCurrency,
            preferredCurrency: preferredCode
        ) {
            amountInPreferred = ForeignManualRateLogic.converted(finalAmount, rate: manualRate)
            isExactConversion = true
        } else {
            let outcome = CurrencyConverter.shared.convertChecked(
                Decimal(finalAmount),
                from: stampedCurrency,
                to: preferredCode,
                on: transactionDate,
                context: context
            )
            amountInPreferred = outcome.amount
            isExactConversion = outcome.quality.isExact
        }

        let effectiveRate: Double
        if abs(finalAmount) > 0.0001 {
            effectiveRate = (amountInPreferred as NSDecimalNumber).doubleValue / finalAmount
        } else {
            effectiveRate = 1.0
        }

        var transaction: TransactionItem
        if let existing = editingTransaction {
            let previous = (amount: existing.amount, account: existing.account)
            // Si esta TX venía de una transferencia y el usuario cambió el tipo a gasto/ingreso,
            // el partner (inflow) quedaría huérfano con balanceAdjustmentType == transfer y el mismo
            // transferPairID, inflando el saldo de la cuenta destino sin posibilidad de auto-cura
            // (el reconciler solo empareja N=2 con signos opuestos). Borramos el partner y limpiamos
            // los campos de transfer en la TX editada para convertirla en un movimiento normal.
            if existing.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer {
                if let partner = TransferPartnerLookup.partner(of: existing, in: context) {
                    context.delete(partner)
                }
                existing.transferPairID = nil
                existing.balanceAdjustmentType = nil
            }

            try DevolucionesService.antesDeEditar(
                existing, nuevoImporte: finalAmount, conGasto: gasto != nil, context: context)

            transaction = existing
            transaction.date = FechaDeRegistro.guardable(transactionDate)
            transaction.amount = finalAmount
            transaction.currencyCode = stampedCurrency
            transaction.note = note.isEmpty ? nil : note
            transaction.category = gasto == nil ? subcategory?.safeCategory : gasto?.category
            transaction.subcategory = subcategory
            transaction.account = account
            AltaDeMovimiento.etiquetar(transaction, con: selectedTags, en: context)
            transaction.exchangeRate = abs(effectiveRate)
            transaction.amountInPreferredCurrency =
                (amountInPreferred as NSDecimalNumber).doubleValue
            transaction.preferredCurrencyCode = preferredCode
            transaction.isExchangeRateProvisional = !isExactConversion
            // Save need override if different from subcategory's need
            transaction.needOverride = selectedNeed?.rawValue
            // El saldo inicial de una tarjeta pasa a otra fila, como al editarlo desde la cuenta (YAL-748).
            if transaction.amount != previous.amount, transaction.account === previous.account {
                transaction = SaldoInicialEnCuotasService.reemplazarAlEditar(transaction, context: context)
            }
            // Las devoluciones de un gasto restan de su categoría: si cambia, la siguen.
            try DevolucionesService.llevarCategoria(deLosGastos: [transaction], context: context)
        } else {
            transaction = TransactionItem(
                date: transactionDate,
                amount: finalAmount,
                currencyCode: stampedCurrency,
                note: note.isEmpty ? nil : note,
                exchangeRate: abs(effectiveRate),
                amountInPreferredCurrency: (amountInPreferred as NSDecimalNumber).doubleValue,
                preferredCurrencyCode: preferredCode,
                isExchangeRateProvisional: !isExactConversion
            )
            // Save need override for new transactions
            transaction.needOverride = selectedNeed?.rawValue
            // La cuenta, la categoría y las etiquetas van por el alta directa: asignarlas aquí cargaba todos sus
            // movimientos (YAL-120, YAL-785).
            AltaDeMovimiento.insertar(
                transaction, cuenta: account, categoria: gasto == nil ? subcategory?.category : gasto?.category,
                subcategoria: subcategory,
                etiquetas: selectedTags, en: context)
        }

        // Persist split data (same for both edit and new)
        applySplitData(to: transaction)

        // En el mismo guardado que el ingreso: o quedan los dos, o ninguno.
        if let gasto { try DevolucionesService.unir(transaction, con: gasto, context: context) }

        return transaction
    }

    private func saveTransfer(context: ModelContext) throws -> (TransactionItem, TransactionItem) {
        guard let source = sourceAccount,
            let dest = destinationAccount
        else {
            throw TransactionSaveError.missingRequiredFields
        }

        // Las dos patas las calcula `TransferPairFactory`, la misma pieza que usa la Bandeja al convertir un movimiento
        // detectado en transferencia (YAL-362): un solo cálculo para los dos caminos.
        let legs = try TransferPairFactory.legs(
            source: source,
            destination: dest,
            amount: amount,
            destinationAmount: needsExchangeRate ? destinationAmount : amount,
            date: transactionDate,
            converter: CurrencyConverter.shared,
            context: context
        )

        guard let pair = editingTransferPair else {
            return TransferPairFactory.insertNewPair(
                legs, source: source, destination: dest, date: transactionDate, note: note, tags: selectedTags,
                context: context)
        }

        let outTransaction = pair.out
        let inTransaction = pair.in

        // Update Out (Otros/Transferencia entre cuentas)
        outTransaction.date = FechaDeRegistro.guardable(transactionDate)
        outTransaction.amount = legs.outAmount
        outTransaction.currencyCode = source.currencyCode
        outTransaction.note = note.isEmpty ? L10n.Transfer.transferTo(dest.name) : note
        outTransaction.category = legs.outflowSubcategory.safeCategory
        outTransaction.subcategory = legs.outflowSubcategory
        outTransaction.account = source
        AltaDeMovimiento.etiquetar(outTransaction, con: selectedTags, en: context)
        outTransaction.exchangeRate = abs(legs.outRate)
        outTransaction.amountInPreferredCurrency = legs.outAmountInPreferred
        outTransaction.preferredCurrencyCode = legs.preferredCode
        outTransaction.isExchangeRateProvisional = !legs.outIsExact
        outTransaction.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer

        // Update In (Ingresos/Transferencia entre cuentas)
        inTransaction.date = FechaDeRegistro.guardable(transactionDate)
        inTransaction.amount = legs.inAmount
        inTransaction.currencyCode = dest.currencyCode
        inTransaction.note = note.isEmpty ? L10n.Transfer.transferFrom(source.name) : note
        inTransaction.category = legs.inflowSubcategory.safeCategory
        inTransaction.subcategory = legs.inflowSubcategory
        inTransaction.account = dest
        AltaDeMovimiento.etiquetar(inTransaction, con: selectedTags, en: context)
        inTransaction.exchangeRate = abs(legs.inRate)
        inTransaction.amountInPreferredCurrency = legs.inAmountInPreferred
        inTransaction.preferredCurrencyCode = legs.preferredCode
        inTransaction.isExchangeRateProvisional = !legs.inIsExact
        inTransaction.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer

        // Preserve existing pairID when editing — regenerating breaks the link
        // and can produce orphan TXs if a later fetch by pairID fails.
        // Symmetric fallback: try out then in; uses `candidates` para no perder un pairID
        // válido en `in` cuando `out` es empty-string (corrupción asimétrica).
        let pairID = Self.resolveTransferPairID(candidates: [pair.out.transferPairID, pair.in.transferPairID])
        outTransaction.transferPairID = pairID
        inTransaction.transferPairID = pairID

        return (outTransaction, inTransaction)
    }

    /// Returns the first candidate that's a valid UUID after trimming, canonicalized to
    /// uppercase. Otherwise generates a fresh UUID. Canonicalization previene case-mismatch
    /// que rompería groupings case-sensitive (Dictionary, fetch predicate) en downstream code.
    nonisolated static func resolveTransferPairID(candidates: [String?]) -> String {
        for candidate in candidates {
            guard let raw = candidate else { continue }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let uuid = UUID(uuidString: trimmed) {
                return uuid.uuidString  // canonical uppercase
            }
        }
        return UUID().uuidString
    }

    /// Backward-compat overload — usado por tests existentes.
    nonisolated static func resolveTransferPairID(existingPairID: String?) -> String {
        resolveTransferPairID(candidates: [existingPairID])
    }

    private func ensureTransferCategory(context: ModelContext) throws -> Subcategory {
        try TransferCategoryResolver.outflow(context: context)
    }

    private func ensureIncomeTransferCategory(context: ModelContext) throws -> Subcategory {
        try TransferCategoryResolver.inflow(context: context)
    }

    // MARK: - Notification Primer

    /// El tercer registro es el RESPALDO del permiso de notificaciones (UX 2.2 · L5-14): lo normal es pedirlo al
    /// guardar el primer pago planificado o encender la alerta de un presupuesto (`NotificationPrimerMoments`).
    func checkNotificationPrimer(_ context: NotificationPrimerContext = .records) async {
        if await NotificationPrimerMoments.claim(context) {
            showNotificationPrimer = true
        }
    }

    // MARK: - Split Calculator State

    /// Split state (transient, loaded from/saved to TransactionItem)
    var splitTotalAmount: Double?
    var splitType: SplitType?
    var splitMyValue: Double?
    var splitDivisor: Double?
    var isSplitStale: Bool = false

    var hasSplitData: Bool {
        splitTotalAmount != nil && splitType != nil
    }

    /// El chip del formulario tras «Mi parte» (UX 2.2 · L2-12): «Tu parte de S/ 120.00 · ÷ 3 personas», «· 60 %»,
    /// «· 2 de 5 partes», «· monto exacto». `format` pone la moneda (la vista, con la preferencia de símbolo o código).
    /// Antes decía «% ÷ 3 personas», sin el total del que salía.
    func splitChipText(format: (Double) -> String) -> String? {
        guard let type = splitType, let total = splitTotalAmount, let myValue = splitMyValue else { return nil }
        if type == .shares, splitDivisor == nil { return nil }
        return SplitSummaryLogic.chipText(type: type, total: total, myValue: myValue, divisor: splitDivisor, format: format)
    }

    func applySplitResult(amount: Double, splitType: SplitType, totalAmount: Double, myValue: Double, divisor: Double?) {
        self.splitTotalAmount = totalAmount
        self.splitType = splitType
        self.splitMyValue = myValue
        self.splitDivisor = divisor
        self.isSplitStale = false
        // Update amount string — programmatic, not manual edit
        self.amountString = AmountInputHelper.formatWithGrouping(amount)

        // Save last used preferences
        UserDefaults.standard.set(splitType.rawValue, forKey: "lastSplitType")
        if splitType == .percentage {
            UserDefaults.standard.set(myValue, forKey: "lastSplitPercentage")
        }
    }

    private func applySplitData(to transaction: TransactionItem) {
        transaction.splitTotalAmount = splitTotalAmount
        transaction.splitType = splitType?.rawValue
        transaction.splitMyValue = splitMyValue
        transaction.splitDivisor = splitDivisor
    }

    func clearSplitData() {
        splitTotalAmount = nil
        splitType = nil
        splitMyValue = nil
        splitDivisor = nil
        isSplitStale = false
    }

    // MARK: - Reset

    /// Resetea el formulario a valores iniciales
    func reset() {
        transactionType = .expense
        amountString = ""
        selectedAccount = nil
        sourceAccount = nil
        destinationAccount = nil
        selectedSubcategory = nil
        gastoElegido = nil
        transactionDate = Date.now
        selectedTags = []
        note = ""
        exchangeRate = 1.0
        destinationAmount = 0.0
        isExchangeRateManual = false
        showValidationErrors = false
        isSaving = false
        amountCurrencyOverride = nil
        clearSplitData()
    }
}

// MARK: - Errors

enum TransactionSaveError: Error {
    case missingRequiredFields
    case saveFailed
}
