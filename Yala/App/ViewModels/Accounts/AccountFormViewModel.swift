//
//  AccountFormViewModel.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI
import WidgetKit

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

@MainActor
@Observable
final class AccountFormViewModel {

    // MARK: - Dependencies
    private var modelContext: ModelContext?
    /// El contexto, para la extensión de las líneas (`AccountFormViewModel+Lines.swift`).
    var modelContextForLines: ModelContext? { modelContext }
    var accountToEdit: Account?
    /// El formulario borró la cuenta que editaba y la soltó (`releaseDeletedAccount`): sigue siendo una edición, pero ya
    /// no hay cuenta que leer ni que guardar.
    private(set) var releasedDeletedAccount = false
    var existingNames: [String] = []
    private(set) var allTransactions: [TransactionItem] = []

    /// Lo que no es historial y también cuelga de una cuenta: se convierte con ella al cambiar su
    /// divisa (ticket `account-currency-change-leaves-scheduled-and-favorites-stale`).
    private(set) var allScheduledPayments: [ScheduledPayment] = []
    private(set) var allFavoritePayments: [FavoritePayment] = []
    /// Solo los PENDIENTES: aprobados y rechazados guardan su propia divisa.
    private(set) var pendingInboxDrafts: [InboxDraft] = []

    /// Los borradores que esta conversión ya reexpresó.
    ///
    /// **A diferencia de una transacción, un borrador no guarda divisa**: no hay estado que diga «ya
    /// está en la nueva». Sin esta marca, el re-chequeo de `saveAccount` justo después de convertir
    /// los volvía a contar como pendientes y la cuenta no se guardaba nunca; y un segundo «Convertir»
    /// los habría convertido dos veces.
    private var reexpressedDraftIDs: Set<PersistentIdentifier> = []

    /// El guardado del formulario. Solo existe para que un test lo haga fallar: `ModelContext.save()` no se puede forzar
    /// a lanzar (ticket `save-error-alert-lies-when-the-context-autosaves`).
    @ObservationIgnored
    var persistChanges: (ModelContext) throws -> Void = { try $0.save() }

    // MARK: - Form State
    var name: String = ""
    var selectedType: AccountType = .general
    var accountNumber: String = ""
    /// Las reglas de captura de la cuenta («Reglas de captura», parte 2 de la cuenta sola al leer). Se guardan con la
    /// cuenta (`Account.captureRulesRaw`).
    var captureRules: [AccountCaptureRule] = []
    /// Reglas que «Pasarla» saca de OTRAS cuentas (por `shortcutID`) al guardar este formulario.
    var captureRulesMovedFrom: [UUID: [AccountCaptureRule]] = [:]

    // Balance - new transaction-based system
    var isPositive: Bool = true  // Sign selector for balance
    var balanceText: String = ""  // Amount without sign
    /// La región con que se rellena y se lee `balanceText`: las dos tienen que ser la misma o «1000.00» se lee como
    /// 100000 en las regiones de punto de miles (es-ES, pt-BR; YAL-381). Se inyecta en las pruebas.
    var locale: Locale = .current
    var adjustmentDate: Date = Date.now

    // Currency
    var selectedCurrency: CurrencyCode = .pen

    // Adjustment Mode
    var selectedAdjustmentMode: AdjustmentMode = .changeInitialBalance

    // Color
    var selectedColorHex: String = AppConstants.defaultColorHex
    var customColor: Color = Color(hex: "6366F1")
    var isPresentingColorPicker: Bool = false

    // Actions
    var excludeFromStatistics: Bool = false
    /// Si la cuenta suma en «Tu dinero hoy» (2026-11-16). No es un campo de la cuenta: vive en la preferencia sincronizada
    /// `panelMoneyAccountOverrides`, que la vista lee al abrir (`loadCountsInMoney`) y escribe al guardar.
    var countsInMoney: Bool = true {
        didSet { if isApplyingCountsInMoney == false { countsInMoneyWasChosen = true } }
    }
    /// La persona eligió el valor: lo tocó en el formulario, o la cuenta ya tenía uno guardado. Desde ahí deja de seguir
    /// al tipo de cuenta (cambiar «Ahorros» a «Corriente» no borra una exclusión que la persona hizo antes).
    private(set) var countsInMoneyWasChosen = false
    @ObservationIgnored private var isApplyingCountsInMoney = false
    /// Se carga una sola vez: el `onAppear` de la raíz del formulario vuelve a correr al volver de «Moneda» o de
    /// «Ajuste», y recargar ahí borraba lo que la persona acababa de elegir.
    @ObservationIgnored private var countsInMoneyLoaded = false

    /// Pone el interruptor como abre: lo guardado o el valor del tipo. Va antes de la foto de partida del formulario.
    func loadCountsInMoney(overrides: [UUID: Bool]) {
        guard !countsInMoneyLoaded else { return }
        countsInMoneyLoaded = true
        applyCountsInMoney(AccountMoneyToggleLogic.initialValue(
            shortcutID: accountToEdit?.shortcutID, type: selectedType, overrides: overrides
        ))
        if let id = accountToEdit?.shortcutID, overrides[id] != nil { countsInMoneyWasChosen = true }
    }

    /// El tipo cambió: el interruptor lo sigue si nadie lo tocó.
    func followTypeForCountsInMoney() {
        applyCountsInMoney(AccountMoneyToggleLogic.valueAfterTypeChange(
            current: countsInMoney, wasChosen: countsInMoneyWasChosen, newType: selectedType
        ))
    }

    private func applyCountsInMoney(_ value: Bool) {
        isApplyingCountsInMoney = true
        countsInMoney = value
        isApplyingCountsInMoney = false
    }

    /// Si el formulario enseña el interruptor de «Tu dinero hoy». Con «Solo gastos» no hay saldo que sumar.
    var showsCountsInMoneyToggle: Bool {
        guard !hidesBalances else { return false }
        return AccountMoneyToggleLogic.showsToggle(
            isArchived: isArchived, excludeFromStatistics: excludeFromStatistics, ownsCardSettings: ownsCardSettings
        )
    }

    /// La preferencia tras guardar la cuenta `account` con el interruptor como está. Sin cambio, la misma.
    func moneyOverridesAfterSave(for account: Account, stored: String) -> String {
        guard showsCountsInMoneyToggle else { return stored }
        return PanelMoneyScopeLogic.setting(countsInMoney, for: account.shortcutID, type: selectedType, in: stored)
    }
    /// El toggle lo escribe por binding; la vista llama a `setArchived(_:)` en su `onChange` para preguntar si se
    /// archivan también las líneas de la tarjeta.
    var isArchived: Bool = false

    /// Archivada: el formulario dice lo que pasa —deja de sumar en el saldo y de salir entre las cuentas del Panel y al
    /// registrar, y sus gastos e ingresos siguen contando— y no enseña «Excluir de las estadísticas», que con la cuenta archivada no haría
    /// nada (`AccountScopeLogic`, decisión 6 de 2.3).
    var showsArchiveKeepsHistoryNotice: Bool { isArchived }

    /// Archivar ya no toca «Excluir de las estadísticas»: saca la cuenta del saldo y conserva su historial por sí sola
    /// (opción A del 2026-10-08, adelantada a 2.3). Hasta entonces lo encendía, y los registros de la cuenta
    /// desaparecían de Registros y de las estadísticas de todos los períodos.
    func setArchived(_ archived: Bool) {
        isArchived = archived
        askArchiveLinesIfNeeded(archived: archived)
    }

    // Credit card
    var creditCardPaymentReminder: Bool = false
    var creditCardPaymentDay: Int = 1
    /// Día de corte (card nmtk). `nil` = «Sin definir».
    var creditCardStatementDay: Int?
    /// Días antes del pago para el aviso (0, 1, 3 o 5). Sin día de corte el aviso es el mismo día.
    var creditCardReminderDaysBefore: Int = 0
    /// El límite de la tarjeta tal como se escribe (`""` = sin límite). Se guarda con `LimiteTarjetaLogica.paraGuardar`.
    var creditLimitText: String = ""

    /// Las antelaciones que ofrece el selector «Cuándo»: solo con día de corte (sin corte no hay importe que adelantar).
    var creditCardReminderLeadOptions: [Int] {
        creditCardStatementDay == nil ? [0] : CreditCardStatementLogic.reminderLeadOptions
    }

    /// La antelación que vale de verdad: sin día de corte, el mismo día.
    var effectiveCreditCardReminderDaysBefore: Int {
        creditCardStatementDay == nil ? 0 : CreditCardStatementLogic.validLead(creditCardReminderDaysBefore)
    }

    /// El próximo día de aviso con lo elegido, para el pie de la sección («Te avisamos el lunes 2 de noviembre…»). Solo
    /// con día de corte: sin él, el pie dice que avisa el mismo día del pago y sin importe.
    func nextCreditCardReminderDay(now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard creditCardPaymentReminder, let statementDay = creditCardStatementDay else { return nil }
        return CreditCardStatementLogic.reminders(
            statementDay: statementDay, paymentDay: creditCardPaymentDay,
            leadDays: effectiveCreditCardReminderDaysBefore,
            hour: CreditCardStatementLogic.defaultReminderHour, minute: CreditCardStatementLogic.defaultReminderMinute,
            now: now, calendar: calendar
        ) { _ in [.init(amount: 1, currencyCode: "")] }
            .first { calendar.startOfDay(for: $0.day) >= calendar.startOfDay(for: now) }?.day
    }

    // MARK: - Tarjeta con varias divisas (entrega 2)

    /// Todas las cuentas, archivadas incluidas: `AccountLineLogic` decide con ellas qué es esta cuenta. Las reglas viven
    /// en `AccountFormViewModel+Lines.swift`.
    var allAccounts: [Account] = []
    /// Archivar una tarjeta con líneas vivas pregunta qué hacer con ellas.
    var isAskingArchiveLines: Bool = false
    /// La respuesta: `true` archiva también las líneas al guardar, `false` las deja como cuentas sueltas, `nil` sin
    /// preguntar todavía.
    var archiveLinesChoice: Bool?
    /// Un añadir, vincular o desvincular que falló, con su motivo ya traducido.
    var lineActionError: String?
    var isShowingLineActionError: Bool = false {
        didSet { Self.vibrateIfErrorAppeared(isShowingLineActionError, was: oldValue) }
    }
    /// Editar cuenta con varias divisas (S30): la línea elegida en el selector de moneda (`nil` = la propia cuenta) y
    /// un borrador del saldo inicial por línea, que se guarda con el «Guardar» del formulario.
    var selectedLineID: UUID?
    var lineDrafts: [LineBalanceDraft] = []

    // MARK: - UI State
    // Las tres alertas de error vibran `error()` al aparecer, quien sea que las levante (card C4; mapa de `DS.Haptic`).
    var isShowingDeleteError: Bool = false {
        didSet { Self.vibrateIfErrorAppeared(isShowingDeleteError, was: oldValue) }
    }
    var deleteErrorMessage: String = ""
    var isShowingSaveError: Bool = false {
        didSet { Self.vibrateIfErrorAppeared(isShowingSaveError, was: oldValue) }
    }

    private static func vibrateIfErrorAppeared(_ isShowing: Bool, was: Bool) {
        if isShowing && !was { DS.Haptic.error() }
    }
    var hasInitializedBalance: Bool = false  // Track if balance was initialized from transactions

    // MARK: - Cambio de divisa con histórico

    /// La divisa que tenía la cuenta al abrir el formulario. `nil` al crear.
    ///
    /// Se congela en el `init` y no se vuelve a tocar: es el punto de comparación para saber si el
    /// usuario ha pedido un cambio de divisa. Leer `accountToEdit.currencyCode` en su lugar no
    /// serviría — `applyBaseAccountProperties` lo sobrescribe al guardar, así que después del primer
    /// intento la pregunta «¿ha cambiado?» se respondería siempre que no.
    private let originalCurrencyCode: String?
    /// El nombre de la cuenta al abrir el formulario. `isNameUnique` lo lee de aquí y no de `accountToEdit`: el
    /// formulario sigue montado mientras se cierra la hoja de eliminar, con la cuenta ya eliminada, y leer un
    /// modelo borrado puede tumbar la app.
    private let originalName: String?

    /// La conversión que espera un sí del usuario. `nil` = no hay nada pendiente.
    ///
    /// Espeja el patrón de `currencyToSuggestAsSecondary`: un opcional que la vista convierte en
    /// `isPresented`, en vez de un `Bool` y un payload que pueden desincronizarse.
    var pendingCurrencyConversion: PendingCurrencyConversion?

    /// Se pidió cambiar la divisa de una cuenta cuyo histórico no admite reexpresión.
    var isShowingCurrencyChangeBlocked: Bool = false

    /// La conversión está corriendo (refresco de tasas incluido). La vista tapa y bloquea la
    /// pantalla mientras: a media conversión el histórico está partido entre dos divisas.
    var isConvertingCurrency: Bool = false

    /// Lo que enseña la pantalla del cambio de divisa (cuentas 2.4): el avance mientras convierte, y después el resumen,
    /// el «no se cambió nada» o el «sin conexión». `nil` = no hay pantalla.
    var cambioDeDivisa: CambioDeDivisaAvance?

    /// La conversión en marcha, para poder cancelarla desde la pantalla.
    private var currencyConversionTask: Task<Bool, Never>?

    /// No se pudieron reunir las tasas que la conversión necesitaba, así que **no se convirtió nada**.
    var isShowingCurrencyRatesUnavailable: Bool = false

    /// El último `fetch` de transacciones falló. No es lo mismo que no tener ninguna.
    private(set) var didFailToLoadTransactions: Bool = false

    /// El último `fetch` de programados, favoritos o borradores falló. Bloquea igual que el de
    /// transacciones: «no hay nada que convertir» y «no pude saberlo» llevan a decisiones opuestas.
    private(set) var didFailToLoadPlans: Bool = false

    #if DEBUG
    /// Finge un fetch fallido para poder fijar con un test que el gate falla **cerrado**.
    ///
    /// Hace falta un seam porque el único camino real es que `context.fetch` lance, y un
    /// `ModelContext` in-memory sano no lanza. Sin esto, el guard que impide que un fetch roto
    /// abra la puerta al bug original sería precisamente el que ninguna aserción puede tocar.
    func _testSimulateTransactionsLoadFailure() {
        allTransactions = []
        didFailToLoadTransactions = true
    }
    #endif

    /// Lo que la confirmación necesita saber para poder redactarse sin volver a calcular nada.
    struct PendingCurrencyConversion: Equatable {
        let rowCount: Int
        let fromCurrencyCode: String
        let toCurrencyCode: String
        /// Borradores pendientes de la Bandeja que se convierten con la tasa de su fecha.
        var draftCount: Int = 0
        /// Pagos programados y favoritos con importe que pasan a la tasa de hoy.
        var planCount: Int = 0
        /// Los primeros de esos, con su importe antes y después, para enseñarlos en el aviso.
        var planPreview: [PlanPreviewItem] = []
        /// El saldo antes y después de convertir: «Tu saldo pasará de MXN 2,000.00 a ≈ USD 110.40» (L7-7).
        /// `nil` sin registros, o sin contexto para leer las tasas.
        var balancePreview: AccountCurrencyBalancePreviewLogic.Preview?
        /// Entre los registros que se convierten está el saldo inicial: el aviso lo nombra, porque la persona
        /// no lo reconoce como «un registro» (L7-7).
        var includesInitialBalance: Bool = false

        /// ¿Hay algo que el aviso tenga que enseñar? Sin nada, no se pregunta (decisión D6).
        var hasAnythingToConvert: Bool { rowCount > 0 || draftCount > 0 || planCount > 0 }
    }

    /// Un pago programado o favorito tal como lo enseña el aviso: «Alquiler: PEN 3.500 → USD 930».
    struct PlanPreviewItem: Equatable {
        let name: String
        let fromCurrencyCode: String
        let fromAmount: Double
        let toAmount: Double
        /// La tasa de hoy aún no era la exacta al pintar el aviso: el importe sale con «≈».
        let isEstimate: Bool
    }

    /// Cuántos programados y favoritos se enseñan con su importe en el aviso. El resto se cuenta.
    static let planPreviewLimit = 3

    // MARK: - Secondary Currency Suggestion

    /// Tras guardar una cuenta en otra moneda: ofrecer verla en el Panel (o cambiar una de las dos que ya se
    /// ven por ella). Auditoría UX 2.2, lote 7, L7-8.
    var secondaryCurrencySuggestion: SecondaryCurrencySuggestionLogic.Suggestion? = nil

    // MARK: - Otra divisa tras crear (S12j)

    /// La cuenta que este formulario acaba de crear; `nil` al editar o antes de guardar. Con ella la hoja ofrece añadir
    /// una línea en otra divisa (Jürgen, 2026-10-27): «Otras divisas» solo salía al editar, y casi nadie edita.
    private(set) var createdAccount: Account?

    /// Tras crear, ¿se ofrece añadir otra divisa? Solo si la cuenta nueva puede tener líneas (de usuario, sin archivar).
    var offersLineAfterCreate: Bool {
        guard let createdAccount else { return false }
        return AccountCardLogic.canHaveLines(AccountLineNode(createdAccount))
    }

    // MARK: - Editar el saldo (L7-6)

    /// La pantalla «Editar el saldo» (pantalla 8 del rediseño de cuentas, auditoría UX 2.2, L7-6): al
    /// editar, la persona escribe cuánto tiene HOY y elige cómo se corrige. La vista lo enciende fuera del
    /// modo «solo gastos», donde el saldo de hoy no se enseña y el campo sigue pidiendo el saldo de partida.
    ///
    /// Va apagado por defecto: los dos sentidos del campo conviven.
    var editsTodayBalance: Bool = false

    // MARK: - «Solo gastos»: sin saldos (lote A de la auditoría 2.4)

    /// Con «Solo gastos» el formulario no habla de saldos: al crear no pide «Saldo inicial» (la cuenta nace en 0) y al
    /// editar enseña «Gastado hasta hoy» en vez de «Ajuste» y «Nuevo saldo». La vista lo pone desde el modo.
    var hidesBalances: Bool = false

    /// Qué enseña el formulario en el sitio del saldo.
    enum BalanceArea: Equatable {
        /// Nada: una cuenta nueva con «Solo gastos».
        case none
        /// «Saldo inicial»: una cuenta nueva sin el modo.
        case entry
        /// «Gastado hasta hoy» y «Agregar un gasto que faltó»: editar con el modo.
        case spentToDate
        /// «Editar el saldo» (L7-6): editar sin el modo.
        case todayBalanceEditor
        /// El editor de antes («Ajuste» y «Nuevo saldo»): editar con `editsTodayBalance` apagado y sin el modo.
        case legacyEditor
    }

    var balanceArea: BalanceArea {
        switch (isEditing, hidesBalances) {
        case (true, true): return .spentToDate
        case (false, true): return .none
        case (true, false): return editsTodayBalance ? .todayBalanceEditor : .legacyEditor
        case (false, false): return .entry
        }
    }

    /// «Mi parte» de los gastos con devoluciones, leído con los movimientos.
    private var refunds: GroupBridgeStatsAdjustment = .none

    /// Lo gastado en la cuenta hasta hoy, con la regla de la tarjeta de cuenta del Panel.
    var gastadoHastaHoy: GastadoHastaHoyLogica.Resumen {
        GastadoHastaHoyLogica.resumen(accountTransactions.filter { !refunds.isSuppressed($0) }.map {
            GastadoHastaHoyLogica.Fila(
                fecha: $0.date, importe: $0.amount, importeAjustado: refunds.amount($0),
                tipoAjuste: $0.balanceAdjustmentType, categoriaEsIngreso: $0.category?.isIncome)
        })
    }

    /// La corrección que se aplicará al guardar, con la diferencia y el saldo de partida nuevo.
    /// `nil` al crear la cuenta o con el campo vacío.
    var balanceCorrection: AccountBalanceCorrectionLogic.Plan? {
        guard isEditing, editsTodayBalance, let target = parsedBalanceAmount else { return nil }
        return AccountBalanceCorrectionLogic.plan(
            current: currentBalance, currentInitialBalance: existingInitialBalance, target: target)
    }

    // MARK: - Cambios sin guardar (L7-5)

    /// Lo que la persona puede cambiar en el formulario, para saber si cerrar tiraría algo.
    private struct FormSnapshot: Equatable {
        let name: String
        let type: AccountType
        let accountNumber: String
        let isPositive: Bool
        /// El importe ya interpretado, con «vacío» igual a cero: el campo arranca en «0.00» y se vacía al
        /// enfocarlo, y eso no es un cambio que se pierda.
        let balanceValue: Double
        let currency: CurrencyCode
        let mode: AdjustmentMode
        let adjustmentDate: Date
        let colorHex: String
        let excludeFromStatistics: Bool
        let isArchived: Bool
        let countsInMoney: Bool
        let creditCardPaymentReminder: Bool
        let creditCardPaymentDay: Int
        let creditCardStatementDay: Int?
        let creditCardReminderDaysBefore: Int
        let creditLimit: Double?
        let captureRules: [AccountCaptureRule]
    }

    private var baseline: FormSnapshot?

    private var snapshot: FormSnapshot {
        FormSnapshot(
            name: trimmedName, type: selectedType,
            accountNumber: accountNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            // Sin importe escrito, el signo solo no es un cambio que se pierda.
            isPositive: balanceText.isEmpty ? true : isPositive,
            balanceValue: ((parsedBalanceAmount ?? 0) * 100).rounded() / 100, currency: selectedCurrency, mode: selectedAdjustmentMode,
            adjustmentDate: adjustmentDate, colorHex: selectedColorHex,
            excludeFromStatistics: excludeFromStatistics, isArchived: isArchived, countsInMoney: countsInMoney,
            creditCardPaymentReminder: creditCardPaymentReminder, creditCardPaymentDay: creditCardPaymentDay,
            creditCardStatementDay: creditCardStatementDay, creditCardReminderDaysBefore: creditCardReminderDaysBefore,
            creditLimit: LimiteTarjetaLogica.desdeTexto(creditLimitText),
            captureRules: captureRules
        )
    }

    /// ¿Cerrar ahora tiraría algo escrito? La X y el gesto de cerrar preguntan si es así (L7-5).
    ///
    /// La foto de partida se toma la primera vez que el formulario recibe su contexto, DESPUÉS de que
    /// `initializeBalanceIfNeeded` deje el signo y el campo como los ve la persona al abrir: tomarla en el
    /// `init` contaría como cambio lo que el propio formulario rellenó solo.
    var hasUnsavedChanges: Bool {
        guard let baseline else { return false }
        return snapshot != baseline || lineDraftsHaveChanges
    }

    // MARK: - Computed Balance Properties

    /// El saldo de HOY de la cuenta: el mismo que enseña su tarjeta, sin los movimientos con fecha futura
    /// (`LiveBalanceCalculator.TodayCutoff`). «Editar el saldo» corrige contra este número, así que lo que se
    /// escribe es lo que la persona ve en su banco hoy.
    var currentBalance: Double {
        guard let account = accountToEdit else { return 0 }
        let balance = AccountBalanceCalculator.currentBalance(for: account, allTransactions: allTransactions)
        return (balance as NSDecimalNumber).doubleValue
    }

    /// Existing initial balance transaction amount (for editing)
    var existingInitialBalance: Double {
        guard let account = accountToEdit else { return 0 }
        // Need to get from context, but we don't have it here
        // So we calculate: current balance - sum of non-initial transactions
        // Con el mismo corte de fecha que `currentBalance`: si no, un movimiento futuro restaría aquí sin haber
        // sumado allí, y el saldo de partida saldría desplazado en su importe.
        let cutoff = LiveBalanceCalculator.TodayCutoff()
        let nonInitialTransactions = allTransactions.filter {
            $0.account?.persistentModelID == account.persistentModelID
                && $0.balanceAdjustmentType != InitialBalanceService.typeInitialBalance
                && cutoff.counts($0.date)
        }
        let otherTransactionsSum = nonInitialTransactions.reduce(0.0) { $0 + $1.amount }
        return currentBalance - otherTransactionsSum
    }

    /// The parsed balance amount from user input
    var parsedBalanceAmount: Double? {
        // Con «Solo gastos» no hay campo de saldo: lo que quedara escrito no se guarda.
        guard !hidesBalances else { return nil }
        let trimmed = balanceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        let magnitude = AmountInputHelper.parseDecimal(trimmed, locale: locale)
        if magnitude == 0 && trimmed != "0" && !trimmed.hasPrefix("0") { return nil }
        return isPositive ? magnitude : -magnitude
    }

    /// For "Cambiar saldo inicial" mode: what the final balance will be
    var calculatedFinalBalance: Double? {
        guard selectedAdjustmentMode == .changeInitialBalance else { return nil }
        guard let newInitial = parsedBalanceAmount else { return nil }
        // Final = Current - OldInitial + NewInitial
        let oldInitial = existingInitialBalance
        return currentBalance - oldInitial + newInitial
    }

    /// For "Ajustar por registro" mode: the adjustment amount needed
    var adjustmentAmount: Double? {
        guard selectedAdjustmentMode == .byEntry else { return nil }
        guard let targetBalance = parsedBalanceAmount else { return nil }
        return targetBalance - currentBalance
    }

    /// Whether an adjustment is needed
    var needsAdjustment: Bool {
        // «Editar el saldo» (L7-6): las dos opciones corrigen la MISMA diferencia, la del saldo de hoy.
        if isEditing && editsTodayBalance {
            return balanceCorrection?.needsCorrection ?? false
        }
        if selectedAdjustmentMode == .changeInitialBalance {
            guard let newInitial = parsedBalanceAmount else { return false }
            return abs(newInitial - existingInitialBalance) > 0.01
        } else {
            guard let adjustment = adjustmentAmount else { return false }
            return abs(adjustment) > 0.01
        }
    }

    // MARK: - Initialization

    init(
        accountToEdit: Account?,
        existingNames: [String],
        allTransactions: [TransactionItem] = [],
        scheduledPayments: [ScheduledPayment] = [],
        favoritePayments: [FavoritePayment] = [],
        pendingInboxDrafts: [InboxDraft] = []
    ) {
        self.accountToEdit = accountToEdit
        self.existingNames = existingNames
        self.allTransactions = allTransactions
        self.allScheduledPayments = scheduledPayments
        self.allFavoritePayments = favoritePayments
        self.pendingInboxDrafts = pendingInboxDrafts
        self.originalCurrencyCode = accountToEdit.map { normalizeCurrencyCode($0.currencyCode) }
        self.originalName = accountToEdit?.name

        if let account = accountToEdit {
            self.name = account.name
            self.selectedType = AccountType(rawValue: account.type) ?? .general
            self.accountNumber = account.accountNumber ?? ""
            self.captureRules = AccountCaptureRule.decode(account.captureRulesRaw)

            self.selectedCurrency =
                CurrencyCode(rawValue: normalizeCurrencyCode(account.currencyCode)) ?? .pen

            // Default to "Ajustar por registro" when editing
            self.selectedAdjustmentMode = .byEntry

            self.selectedColorHex = account.colorHex
            self.customColor = colorForHex(account.colorHex)

            self.excludeFromStatistics = account.excludeFromStatistics
            self.isArchived = account.isArchived
            self.creditCardPaymentReminder = account.creditCardPaymentReminder
            self.creditCardPaymentDay = account.creditCardPaymentDay
            self.creditCardStatementDay = CreditCardStatementLogic.validDay(account.creditCardStatementDay)
            self.creditCardReminderDaysBefore = CreditCardStatementLogic.validLead(account.creditCardReminderDaysBefore)
            self.creditLimitText = LimiteTarjetaLogica.texto(account.creditLimit)

            // Don't pre-fill balance here - will be done in initializeBalanceIfNeeded()
            // after transactions are loaded
            self.isPositive = true
            self.balanceText = ""
        } else {
            // Creation mode - default to "Cambiar saldo inicial"
            self.selectedAdjustmentMode = .changeInitialBalance
            self.selectedColorHex = AppConstants.defaultColorHex
            self.customColor = Color(hex: "6366F1")
            self.isPositive = true
            self.balanceText = ""
        }
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext) {
        self.modelContext = context
        loadAccounts()
        loadTransactions()
        loadPlans()
        initializeBalanceIfNeeded()
        syncLineDrafts()
        if baseline == nil { baseline = snapshot }
    }

    /// Carga lo que se convierte con la cuenta además del historial.
    ///
    /// Se filtra por cuenta en memoria, como `accountTransactions`: un `#Predicate` sobre la
    /// relación (`$0.account?.persistentModelID`) es justo la forma que SwiftData no garantiza, y
    /// estas tablas son pequeñas.
    func loadPlans() {
        guard let context = modelContext else { return }
        do {
            allScheduledPayments = try context.fetch(FetchDescriptor<ScheduledPayment>())
            allFavoritePayments = try context.fetch(FetchDescriptor<FavoritePayment>())
            let pending = DraftStatus.pending.rawValue
            pendingInboxDrafts = try context.fetch(
                FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.statusRaw == pending }))
            didFailToLoadPlans = false
        } catch {
            #if DEBUG
            print("AccountFormViewModel: Error loading plans: \(error)")
            #endif
            allScheduledPayments = []
            allFavoritePayments = []
            pendingInboxDrafts = []
            didFailToLoadPlans = true
        }
    }

    /// La hoja de eliminar va a mover o borrar filas de esta cuenta, y el formulario sigue montado mientras se
    /// cierra: suelta las que tenía cargadas para que su `body` no lea filas ya borradas. Se llama justo antes
    /// del guardado, sin `await` de por medio; si el guardado falla, `loadTransactions()` y `loadPlans()` las
    /// vuelven a traer.
    func releaseLoadedRows() {
        allAccounts = []
        allTransactions = []
        allScheduledPayments = []
        allFavoritePayments = []
        pendingInboxDrafts = []
    }

    /// Suelta la cuenta que el formulario acaba de eliminar, con sus filas. El formulario sigue presentado mientras se
    /// cierra y su `body` la lee por todas partes (`canSave`, `lineRole`, el saldo…): en iOS 27.x leer un modelo borrado
    /// aborta (card 1w89). Sigue contando como edición, para que la pantalla no cambie de forma mientras baja.
    func releaseDeletedAccount() {
        releaseLoadedRows()
        accountToEdit = nil
        releasedDeletedAccount = true
    }

    func loadTransactions() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<TransactionItem>()
        do {
            allTransactions = try context.fetch(descriptor)
            refunds = GroupBridgeStatsAdjustment.build(from: [], context: context).refundsOnly
            didFailToLoadTransactions = false
        } catch {
            #if DEBUG
            print("AccountFormViewModel: Error loading transactions: \(error)")
            #endif
            allTransactions = []
            // **El fallo se registra porque «no hay movimientos» y «no pude saberlo» llevan a
            // decisiones OPUESTAS.** Con la lista vacía el veredicto es `.free` y la divisa se cambia
            // sin convertir nada — que es exactamente el bug original. Un gate que se abre cuando su
            // entrada falla no es una red.
            didFailToLoadTransactions = true
        }
    }

    /// Call this after transactions are loaded to pre-fill the initial balance
    func initializeBalanceIfNeeded() {
        guard isEditing, !hasInitializedBalance, !hidesBalances else { return }

        // If the account has no initial balance transaction, show "Saldo inicial" mode
        // instead of "Ajustar por registro" — e.g., default account from onboarding
        let hasInitialBalanceTx = allTransactions.contains {
            $0.account?.persistentModelID == accountToEdit?.persistentModelID
                && $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance
        }
        if !hasInitialBalanceTx {
            selectedAdjustmentMode = .changeInitialBalance
        }

        guard !allTransactions.isEmpty else { return }

        // «Editar el saldo» (L7-6): el campo pide el saldo de HOY y arranca vacío en las dos opciones, con
        // el signo del saldo de hoy (B6). Prellenarlo con el saldo de partida era justo la confusión de B7.
        if editsTodayBalance {
            isPositive = currentBalanceIsNotNegative
            hasInitializedBalance = true
            return
        }

        if selectedAdjustmentMode == .changeInitialBalance {
            let existingInitial = existingInitialBalance
            isPositive = existingInitial >= 0
            balanceText = MontoEditableLocal.texto(abs(existingInitial), locale: locale)
        } else {
            // .byEntry: el campo queda vacío (hay que escribir el saldo nuevo), pero el signo arranca en el
            // del saldo de hoy. Con «Positivo» fijo, quien debe S/ 1,200 en su tarjeta y escribe «1200»
            // obtenía +1,200 y un ajuste de +2,400 (auditoría UX 2.2, lote 7, B6).
            isPositive = currentBalanceIsNotNegative
        }

        hasInitializedBalance = true
    }

    /// El signo con que arranca el campo: el del saldo de hoy, y «Positivo» con un saldo que se pinta como cero (una cuenta
    /// cuyos movimientos suman cero deja un residuo de coma flotante, `-1e-14`, que arrancaba en «Negativo»).
    private var currentBalanceIsNotNegative: Bool {
        currentBalance >= 0 || CurrencyFormattingHelper.isShownAsZero(currentBalance)
    }

    /// Handle adjustment mode change — reset balanceText based on new mode semantics
    func adjustmentModeChanged() {
        guard isEditing else { return }
        // En «Editar el saldo» las dos opciones leen el mismo número: cambiar de opción no lo toca (L7-6).
        guard !editsTodayBalance else { return }
        if selectedAdjustmentMode == .changeInitialBalance {
            let existingInitial = existingInitialBalance
            isPositive = existingInitial >= 0
            balanceText = MontoEditableLocal.texto(abs(existingInitial), locale: locale)
        } else {
            // .byEntry: clear to require explicit user input; el signo, el del saldo de hoy (B6).
            balanceText = ""
            isPositive = currentBalanceIsNotNegative
        }
    }

    // MARK: - Computed Properties (Validation)

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isNameValid: Bool {
        !trimmedName.isEmpty
    }

    var isNameUnique: Bool {
        let lower = trimmedName.lowercased()
        if let originalName, originalName.lowercased() == lower {
            return true
        }
        return
            !existingNames
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .contains(lower)
    }

    var isCurrencyValid: Bool {
        CurrencyCode.allCases.contains(where: { $0.rawValue == selectedCurrency.rawValue })
    }

    var isBalanceValid: Bool {
        // Con «Solo gastos» no se pide saldo: la cuenta nace en 0.
        if hidesBalances { return true }
        // For new accounts, must have an initial balance
        // For existing accounts, balance change is optional
        if isEditing {
            return balanceText.isEmpty || parsedBalanceAmount != nil
        } else {
            return parsedBalanceAmount != nil
        }
    }

    var canSave: Bool {
        isNameValid && isNameUnique && isCurrencyValid && isBalanceValid && currencyCollidingLine == nil
            && lineDraftsAreValid
    }

    var isEditing: Bool {
        accountToEdit != nil || releasedDeletedAccount
    }

    // MARK: - Computed Properties (cambio de divisa)

    /// Las transacciones que cuelgan de la cuenta en edición.
    ///
    /// El `guard let` no es defensivo de más: sin él, `accountToEdit?.persistentModelID` vale `nil` al
    /// crear una cuenta y la comparación casaría con toda fila cuya cuenta tampoco esté resuelta
    /// —las de la ventana lazy de CloudKit—, dando por movimientos de esta cuenta los de ninguna.
    var accountTransactions: [TransactionItem] {
        guard let account = accountToEdit else { return [] }
        return allTransactions.filter {
            $0.account?.persistentModelID == account.persistentModelID
        }
    }

    /// Los pagos programados de la cuenta que se convierten con ella: los personales
    /// (`AccountCurrencyPlanLogic.convertsScheduledPayment`) que no están ya en la divisa elegida.
    var scheduledPendingReexpression: [ScheduledPayment] {
        guard let account = accountToEdit else { return [] }
        let target = normalizeCurrencyCode(selectedCurrency.rawValue)
        return allScheduledPayments.filter {
            $0.account?.persistentModelID == account.persistentModelID
                && AccountCurrencyPlanLogic.convertsScheduledPayment(isGroupPayment: $0.isGroupPayment)
                && normalizeCurrencyCode($0.currencyCode) != target
        }
    }

    /// Los favoritos de la cuenta que no están ya en la divisa elegida. Un favorito sin divisa se lee
    /// en la de la cuenta al abrir, que es la que usaba al precargarse.
    var favoritesPendingReexpression: [FavoritePayment] {
        guard let account = accountToEdit else { return [] }
        let target = normalizeCurrencyCode(selectedCurrency.rawValue)
        let fallback = originalCurrencyCode ?? target
        return allFavoritePayments.filter {
            $0.account?.persistentModelID == account.persistentModelID
                && normalizeCurrencyCode($0.currencyCode ?? fallback) != target
        }
    }

    /// Los borradores pendientes de la cuenta que se convierten con el historial (decisión D1).
    var draftsPendingReexpression: [InboxDraft] {
        guard let account = accountToEdit, isCurrencyChangeRequested else { return [] }
        return pendingInboxDrafts.filter {
            $0.account?.persistentModelID == account.persistentModelID
                && !reexpressedDraftIDs.contains($0.persistentModelID)
                && AccountCurrencyPlanLogic.convertsDraft(.init(
                    isPending: $0.status == .pending,
                    sourceType: $0.sourceType,
                    hasGroupPointer: $0.splitExpenseID != nil
                        || $0.splitSettlementID != nil
                        || $0.splitGroupZoneID != nil,
                    hasAmount: $0.amount != nil
                ))
        }
    }

    /// El usuario ha elegido una divisa distinta de la que la cuenta tenía al abrir.
    var isCurrencyChangeRequested: Bool {
        guard let original = originalCurrencyCode else { return false }
        return normalizeCurrencyCode(selectedCurrency.rawValue) != original
    }

    /// Qué se puede hacer con la divisa de esta cuenta, dado su histórico.
    var currencyChangeVerdict: AccountCurrencyChangeLogic.Verdict {
        AccountCurrencyChangeLogic.verdict(
            for: accountTransactions.map {
                AccountCurrencyChangeLogic.RowShape(
                    isTransferType: $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer,
                    hasTransferPairID: $0.transferPairID != nil,
                    hasSplitExpenseID: $0.splitExpenseID != nil,
                    hasSplitSettlementID: $0.splitSettlementID != nil
                )
            }
        )
    }

    /// La divisa con la que rotular importes que **todavía no se han convertido**.
    ///
    /// `currentBalance` suma los `amount` crudos, que siguen en la divisa de la cuenta hasta que el
    /// usuario confirma. Rotularlos con `selectedCurrency` —que cambia en cuanto sale del selector—
    /// enseñaba «$ 900,00» sobre novecientos soles, e invitaba a teclear un ajuste pensando en
    /// dólares. Al crear no hay cuenta detrás, así que manda lo elegido.
    var balanceDisplayCurrency: CurrencyCode {
        guard let original = originalCurrencyCode,
              let code = CurrencyCode(rawValue: original) else { return selectedCurrency }
        return code
    }

    /// Si el selector de divisa se puede abrir.
    ///
    /// Al **crear** siempre se puede: no hay histórico que desemparejar.
    var isCurrencyEditable: Bool {
        guard isEditing else { return true }
        if case .blocked = currencyChangeVerdict { return false }
        return true
    }

    /// Los motivos por los que la divisa está bloqueada, en orden estable para que el texto de la
    /// pantalla no baile entre aperturas (`Set` no tiene orden y el copy los concatena).
    var blockedCurrencyReasons: [AccountCurrencyChangeLogic.BlockReason] {
        guard case .blocked(let reasons, _) = currencyChangeVerdict else { return [] }
        return AccountCurrencyChangeLogic.BlockReason.allCases.filter { reasons.contains($0) }
    }

    /// Whether to show the adjustment mode selector (only when account already has an initial balance)
    var showAdjustmentMode: Bool {
        guard isEditing else { return false }
        return allTransactions.contains {
            $0.account?.persistentModelID == accountToEdit?.persistentModelID
                && $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance
        }
    }

    var colorOptions: [String] {
        ["#FF0080", "#D62246", "#FF7F11", "#4CB963", "#6366F1", "#1B065E", "#0F172A"]
    }

    // MARK: - Actions

    func updateColorFromCustom() {
        selectedColorHex = hexString(from: customColor)
        isPresentingColorPicker = false
    }

    /// Guarda la cuenta. Devuelve `false` si no se guardó nada.
    ///
    /// **`false` ya no significa solo «error»**: también significa «esto necesita que el usuario diga
    /// algo antes». Los dos casos nuevos dejan su propio estado publicado
    /// (`pendingCurrencyConversion`, `isShowingCurrencyChangeBlocked`) y la vista, que ya distinguía
    /// entre cerrar y no cerrar, se limita a no cerrar — igual que hacía con `canSave == false`.
    func saveAccount(context: ModelContext) -> Bool {
        // Sin cuenta tras eliminarla, guardar CREARÍA una nueva.
        guard !releasedDeletedAccount, canSave else { return false }
        guard passesCurrencyChangeGate() else { return false }

        let trimmedAccountNumber = accountNumber.trimmingCharacters(in: .whitespacesAndNewlines)

        // La subcategoría «Ajustes de saldo», solo si hay un saldo que apuntar. Se busca en cualquier idioma y, si no
        // existe, se crea: sin ella el saldo escrito no se guardaba y el formulario se cerraba igual, con la cuenta en
        // otra cifra de la que la pantalla prometía («Al guardar, queda en…», review de UX 2.2 · L7-6). Si ni así
        // aparece, no se cierra: se avisa.
        let writesBalanceRow = parsedBalanceAmount != nil && (accountToEdit == nil || needsAdjustment)
            || (accountToEdit != nil && lineDraftsHaveChanges)
        let subcategory = writesBalanceRow
            ? InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context) : nil
        if writesBalanceRow && subcategory == nil {
            isShowingSaveError = true
            return false
        }

        var created: Account?
        if let account = accountToEdit {
            // El saldo inicial de cada línea, desde el selector de moneda (S30). Antes de archivarlas: archivadas ya no
            // son líneas vivas y lo escrito se perdería sin aviso.
            if let sub = subcategory { applyLineDrafts(subcategory: sub, in: context) }
            // Archivar la tarjeta con «también las líneas»: se leen ANTES de escribir `isArchived` en la principal (con
            // ella archivada sus líneas se leerían sueltas), y van en el mismo guardado.
            if isArchived, !account.isArchived, archiveLinesChoice == true {
                AccountLineService.archiveLines(of: account, among: allAccounts)
            }
            // Update account properties. El nombre de antes, para que sus líneas lo sigan (S30).
            let previousName = account.name
            applyBaseAccountProperties(to: account, trimmedAccountNumber: trimmedAccountNumber)
            applyCaptureRules(to: account)
            AccountLineService.renameLines(of: account, from: previousName, among: allAccounts)

            // Handle balance adjustment if specified
            if let balanceValue = parsedBalanceAmount, needsAdjustment, let sub = subcategory {
                if selectedAdjustmentMode == .changeInitialBalance {
                    // «Editar el saldo» (L7-6): lo escrito es el saldo de HOY, así que el saldo de partida nuevo
                    // es el de ahora más la diferencia. Fuera de esa pantalla, lo escrito ya es el de partida.
                    let initialAmount = editsTodayBalance
                        ? (balanceCorrection?.newInitialBalance ?? balanceValue) : balanceValue
                    _ = InitialBalanceService.setInitialBalance(
                        amount: initialAmount,
                        for: account,
                        subcategory: sub,
                        allTransactions: allTransactions,
                        context: context
                    )
                } else {
                    _ = InitialBalanceService.createAdjustment(
                        targetBalance: balanceValue,
                        currentBalance: currentBalance,
                        for: account,
                        subcategory: sub,
                        date: adjustmentDate,
                        context: context
                    )
                }
            }
        } else {
            // Create new account
            let newAccount = Account(
                name: trimmedName,
                currencyCode: normalizeCurrencyCode(selectedCurrency.rawValue),
                colorHex: selectedColorHex,
                iconName: iconName(for: selectedType),
                type: selectedType.rawValue,
                accountNumber: trimmedAccountNumber.isEmpty ? nil : trimmedAccountNumber,
                adjustmentMode: selectedAdjustmentMode.rawValue,
                excludeFromStatistics: excludeFromStatistics,
                isArchived: isArchived
            )
            if selectedType == .creditCard {
                newAccount.creditCardPaymentReminder = creditCardPaymentReminder
                newAccount.creditCardPaymentDay = creditCardPaymentDay
                newAccount.creditCardStatementDay = creditCardStatementDay
                newAccount.creditCardReminderDaysBefore = effectiveCreditCardReminderDaysBefore
                newAccount.creditLimit = LimiteTarjetaLogica.paraGuardar(esTarjetaDeCredito: true, texto: creditLimitText)
            }
            context.insert(newAccount)
            created = newAccount
            applyCaptureRules(to: newAccount)

            // Create initial balance transaction if amount specified
            if let initialAmount = parsedBalanceAmount, let sub = subcategory {
                _ = InitialBalanceService.setInitialBalance(
                    amount: initialAmount,
                    for: newAccount,
                    subcategory: sub,
                    allTransactions: [],
                    context: context
                )
            }
        }

        // Force save to ensure @Query observers are notified of changes
        do {
            try persistChanges(context)
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("AccountFormViewModel: Error saving account: \(error)")
            #endif
            // Lo escrito sigue en el contexto (es compartido: no se deshace). Releerlo hace que un segundo «Guardar» vea
            // las filas de saldo inicial que este dejó y las sustituya, en vez de añadir otra al lado (review S30).
            // **Y no se deshace con `rollback()`, a propósito** (decisión A de Jürgen, 2026-11-05): medido, con un campo de
            // la cuenta cambiado antes de reescribir su saldo inicial, `rollback()` aborta la app dentro de SwiftData
            // (`docs/aprendizajes-tecnicos.md`). Por eso el aviso no dice «no se guardó»: dice que puede verse parte.
            loadTransactions()
            isShowingSaveError = true
            return false
        }
        createdAccount = created
        // Telemetría del usuario nuevo (card 4b7h): la segunda cuenta propia.
        if created?.isBillableUserAccount == true { NewUserMetrics.accountCreated(in: context) }

        // Suggest adding currency as secondary if applicable
        suggestSecondaryCurrencyIfNeeded()

        return true
    }

    // MARK: - Cambio de divisa con histórico

    /// Las filas de la cuenta que siguen estampadas en una divisa distinta de la elegida.
    ///
    /// Es el estado real, no una intención: por eso sirve a la vez para decidir si hay que preguntar
    /// y para saber si ya se convirtió. Un `Bool` «el usuario ya dijo que sí» respondería que sí
    /// aunque la conversión hubiera fallado a medias, que es justo el caso en el que no se debe
    /// guardar la cuenta con la divisa nueva.
    var rowsPendingReexpression: [TransactionItem] {
        let target = normalizeCurrencyCode(selectedCurrency.rawValue)
        return accountTransactions.filter { normalizeCurrencyCode($0.currencyCode) != target }
    }

    /// ¿Puede el guardado seguir adelante con la divisa elegida?
    ///
    /// **Está aquí a propósito, aunque la vista ya impida abrir el selector cuando está bloqueado.**
    /// El gate de la vista es comodidad —no llevar al usuario a un callejón— y el de aquí es la red:
    /// si mañana otra pantalla reusa este ViewModel, o el selector deja de gatearse en un refactor,
    /// el histórico sigue sin poder desemparejarse. Un guard puesto solo en la capa que se ve es un
    /// guard medio puesto.
    private func passesCurrencyChangeGate() -> Bool {
        guard isEditing, isCurrencyChangeRequested else { return true }

        // Sin saber qué cuelga de la cuenta no se puede decidir nada, y la lista vacía de un fetch
        // fallido se lee igual que una cuenta sin movimientos. Se bloquea.
        guard !didFailToLoadTransactions, !didFailToLoadPlans else {
            isShowingCurrencyChangeBlocked = true
            return false
        }

        switch currencyChangeVerdict {
        case .blocked:
            isShowingCurrencyChangeBlocked = true
            return false

        case .free, .needsConversion:
            // **`.free` ya no es «cambia sin preguntar»**: una cuenta sin movimientos puede tener un
            // alquiler programado o un favorito, y sus importes también se reescriben. Se pregunta en
            // cuanto hay ALGO que convertir; sin nada, la divisa se cambia como siempre (D6).
            let pending = makePendingConversion()
            guard pending.hasAnythingToConvert else { return true }
            // El saldo tecleado solo se descarta cuando hay MOVIMIENTOS que reexpresar (lo de abajo).
            // Sin ellos —solo programados, favoritos o borradores— no hay nada contra lo que compararlo
            // y borrarlo perdía el saldo inicial que la persona acababa de escribir.
            guard pending.rowCount > 0 else {
                pendingCurrencyConversion = pending
                return false
            }
            // **El importe tecleado en la sección de saldo se descarta al pedir la conversión.**
            // `balanceText` está en la divisa VIEJA —lo escribió el usuario, o lo plantó
            // `adjustmentModeChanged` desde `existingInitialBalance`— mientras que `currentBalance` y
            // `existingInitialBalance` pasan a leer los importes ya convertidos. Dejarlo puesto hace
            // que `needsAdjustment` compare 1.000 (soles) contra 266,67 (dólares) y meta un ajuste de
            // saldo de +733 que el usuario nunca vio en pantalla, o que `setInitialBalance` reescriba
            // el saldo inicial multiplicado por el tipo de cambio. La sección va deshabilitada en la
            // vista mientras hay cambio de divisa pendiente; esto es la mitad que no depende de la UI.
            balanceText = ""
            pendingCurrencyConversion = pending
            return false
        }
    }

    /// Lo que la confirmación va a enseñar: cuántos movimientos y borradores, y los programados y
    /// favoritos con su importe antes y después.
    ///
    /// Los importes «después» salen de `AccountCurrencyMigrationService.convertToday`, la MISMA
    /// función que los escribe al confirmar: si el aviso calculara por otro camino, la persona
    /// confirmaría una cifra y se guardaría otra. Si la tasa de hoy aún no es la exacta, el importe
    /// sale con «≈» y la conversión real espera a traerla (decisión D2).
    func makePendingConversion(now: Date = .now) -> PendingCurrencyConversion {
        let target = normalizeCurrencyCode(selectedCurrency.rawValue)
        let source = originalCurrencyCode ?? target

        let scheduled = scheduledPendingReexpression.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        let favorites = favoritesPendingReexpression
            .filter { $0.amount != nil }
            .sorted { $0.displayOrder < $1.displayOrder }
        // El recuento no depende del contexto: sin él no habría vista previa, pero la pregunta tiene
        // que salir igual — un recuento a cero cambiaría la divisa sin convertir nada.
        let planCount = scheduled.count + favorites.count

        var preview: [PlanPreviewItem] = []
        if let context = modelContext ?? accountToEdit?.modelContext {
            for payment in scheduled {
                guard preview.count < Self.planPreviewLimit else { break }
                let from = normalizeCurrencyCode(payment.currencyCode)
                let result = AccountCurrencyMigrationService.convertToday(
                    payment.amount, from: from, to: target, context: context, now: now)
                preview.append(PlanPreviewItem(
                    name: payment.name,
                    fromCurrencyCode: from,
                    fromAmount: payment.amount,
                    toAmount: (result.to as NSDecimalNumber).doubleValue,
                    isEstimate: !result.isExact
                ))
            }
            for favorite in favorites {
                guard preview.count < Self.planPreviewLimit else { break }
                guard let amount = favorite.amount else { continue }
                let from = normalizeCurrencyCode(favorite.currencyCode ?? source)
                let result = AccountCurrencyMigrationService.convertToday(
                    amount, from: from, to: target, context: context, now: now)
                preview.append(PlanPreviewItem(
                    name: favorite.name,
                    fromCurrencyCode: from,
                    fromAmount: amount,
                    toAmount: (result.to as NSDecimalNumber).doubleValue,
                    isEstimate: !result.isExact
                ))
            }
        }

        let pendingRows = rowsPendingReexpression
        return PendingCurrencyConversion(
            rowCount: pendingRows.count,
            fromCurrencyCode: source,
            toCurrencyCode: target,
            draftCount: draftsPendingReexpression.count,
            planCount: planCount,
            planPreview: preview,
            balancePreview: makeBalancePreview(to: target, hasPendingRows: !pendingRows.isEmpty),
            includesInitialBalance: pendingRows.contains {
                $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance
            }
        )
    }

    /// El saldo de la cuenta antes y después de convertir, con el MISMO conversor que `convertHistory`
    /// (`CurrencyConverter.convertChecked` con la fecha de cada registro): si el aviso calculara por otro
    /// camino, la persona confirmaría una cifra y se guardaría otra.
    ///
    /// **Es una estimación y lo dice («≈»)**: se calcula antes de traer las tasas de cada fecha, y la
    /// conversión de verdad corre después de traerlas. Por eso sale con «≈» salvo que todas las fechas ya
    /// tuvieran su tasa exacta.
    private func makeBalancePreview(
        to target: String, hasPendingRows: Bool
    ) -> AccountCurrencyBalancePreviewLogic.Preview? {
        guard hasPendingRows, let context = modelContext ?? accountToEdit?.modelContext else { return nil }
        // «Tu saldo pasará de X a Y» habla del saldo de hoy, el mismo que el «Saldo actual» de este formulario: sin lo
        // fechado en el futuro (`LiveBalanceCalculator.TodayCutoff`). La conversión del histórico sí lo incluye.
        let cutoff = LiveBalanceCalculator.TodayCutoff()
        let rows = accountTransactions.filter { cutoff.counts($0.date) }.map {
            AccountCurrencyBalancePreviewLogic.Row(amount: $0.amount, currencyCode: $0.currencyCode, date: $0.date)
        }
        return AccountCurrencyBalancePreviewLogic.preview(rows: rows, to: target) { amount, from, to, date in
            let outcome = CurrencyConverter.shared.convertChecked(
                Decimal(amount), from: from, to: to, on: date, context: context)
            return (outcome.amount, outcome.quality.isExact)
        }
    }

    /// El usuario ha confirmado: refresca las tasas, reexpresa el histórico y guarda la cuenta.
    ///
    /// Devuelve `true` si la cuenta quedó guardada (la vista cierra el formulario).
    ///
    /// **El `pending` entra por parámetro y no se lee del estado.** SwiftUI escribe `false` en el
    /// `isPresented` del alert al pulsar CUALQUIER botón de `actions`, así que un cuerpo `async` que
    /// leyera `pendingCurrencyConversion` correría contra ese setter y podría encontrárselo ya en
    /// `nil`. Con el dato viajando en la llamada, el orden deja de importar.
    ///
    /// Por lo mismo, la divisa destino se toma de `pending` y se **reafirma** en `selectedCurrency`
    /// antes de guardar: si algo la hubiera revertido durante el `await`, `saveAccount` escribiría la
    /// divisa vieja sobre un histórico ya convertido — el bug de este ticket, creado por su arreglo.
    ///
    /// **Las tasas antes que los importes**, y por el mismo motivo que en el cambio de divisa
    /// preferida: convertir sobre tasas que no están todavía sella un importe con lo que hubiera —en
    /// el caso normal, `1.0`— y repoblarlas después **no vuelve a convertir nada**.
    ///
    /// **Con progreso, cancelable y sin empezar sin red** (cuentas 2.4, ticket
    /// `account-currency-conversion-overlay-has-no-ceiling`): el avance va en `cambioDeDivisa`; la tarea se puede
    /// cancelar mientras baja tasas o calcula, que es cuando aún no se escribió nada. `service` e `isOnline` son para los
    /// tests (`nil` = el servicio compartido y `NetworkMonitor`).
    func confirmCurrencyConversion(
        _ pending: PendingCurrencyConversion,
        context: ModelContext,
        service: ExchangeRateService? = nil,
        isOnline: (() -> Bool)? = nil
    ) async -> Bool {
        pendingCurrencyConversion = nil

        if let code = CurrencyCode(rawValue: pending.toCurrencyCode) {
            selectedCurrency = code
        }

        // **Sin conexión no se empieza** (cuentas 2.4). Solo si faltan tasas: con todas en el teléfono la conversión no
        // toca la red y se hace igual. Se mira ANTES de tapar nada, y no se escribe nada.
        let missingDays = AccountCurrencyMigrationService.missingRateDates(
            rows: rowsPendingReexpression,
            extra: planRateNeeds(),
            to: pending.toCurrencyCode,
            context: context
        )
        let avance = CambioDeDivisaAvance(
            nombreCuenta: trimmedName,
            desde: originalCurrencyCode ?? pending.fromCurrencyCode,
            hacia: normalizeCurrencyCode(pending.toCurrencyCode),
            diasDeTasas: Self.distinctDayCount(missingDays),
            registros: rowsPendingReexpression.count,
            fase: .registros(hechos: 0, total: rowsPendingReexpression.count)
        )
        if !missingDays.isEmpty, !(isOnline ?? { NetworkMonitor.shared.isConnected })() {
            var sinRed = avance
            sinRed.fase = .sinConexion(dias: avance.diasDeTasas)
            cambioDeDivisa = sinRed
            cancelCurrencyConversion()
            return false
        }

        isConvertingCurrency = true
        defer { isConvertingCurrency = false }
        cambioDeDivisa = avance
        if avance.diasDeTasas > 0 {
            cambioDeDivisa?.fase = .tasas(hechos: 0, total: avance.diasDeTasas)
        }

        let ratesReady = await AccountCurrencyMigrationService.prepareRates(
            rows: rowsPendingReexpression,
            extra: planRateNeeds(),
            to: pending.toCurrencyCode,
            context: context,
            service: service,
            progress: { [weak self] done, total in
                guard let self, self.cambioDeDivisa?.enCurso == true else { return }
                self.cambioDeDivisa?.fase = .tasas(hechos: done, total: total)
            }
        )
        // **Cancelar antes que «no hay tasas»**: la red cortada a propósito también deja huecos, y decir «no se pudieron
        // traer las tasas» a quien tocó Cancelar sería mentirle.
        if Task.isCancelled {
            finishCancelledCurrencyConversion()
            return false
        }
        guard ratesReady else {
            // Sin las tasas del día de cada fila, convertir escribiría en la columna cruda un número
            // salido de la tabla estática —y esa columna no tiene reparador—. Se prefiere no hacer
            // nada y decirlo.
            cambioDeDivisa = nil
            isShowingCurrencyRatesUnavailable = true
            cancelCurrencyConversion()
            return false
        }

        // **Calcular sin escribir, por tramos y cancelable** (cuentas 2.4). Hasta `applyHistory` ningún modelo cambia:
        // cancelar aquí deja la cuenta y sus registros como estaban, en este teléfono y en los demás (no hay nada que
        // guardar ni que viaje).
        let rowsToPlan = rowsPendingReexpression
        cambioDeDivisa?.fase = .registros(hechos: 0, total: rowsToPlan.count)
        let plan: AccountCurrencyMigrationService.HistoryPlan
        do {
            plan = try await AccountCurrencyMigrationService.planHistoryInSteps(
                rows: rowsToPlan,
                to: pending.toCurrencyCode,
                context: context,
                progress: { [weak self] done, total in
                    guard let self, self.cambioDeDivisa?.enCurso == true else { return }
                    self.cambioDeDivisa?.fase = .registros(hechos: done, total: total)
                }
            )
        } catch {
            #if DEBUG
            print("AccountFormViewModel: conversión de divisa cancelada al calcular: \(error)")
            #endif
            finishCancelledCurrencyConversion()
            return false
        }

        // **De aquí al `save` no hay ningún `await`**: lo que sigue se comprueba y se escribe de una vez, y ya no se
        // puede cancelar (`.guardando`). Así ninguna otra tarea escribe entre la comprobación y el guardado.
        cambioDeDivisa?.fase = .guardando

        // **Refetch DESPUÉS de los `await`, y no antes.** `allTransactions` se cargó al abrir el
        // formulario, y el refresco de tasas hace red: en esa ventana el sync puede haber escrito en
        // el store una fila nueva de esta cuenta. Convertir sobre el snapshot viejo la dejaría en la
        // divisa anterior, y el gate volvería a leer el mismo array congelado y la daría por
        // convertida. Es lo que ya hace `CurrencyChangeService`, que fetchea fresco justo antes.
        loadTransactions()
        loadPlans()
        guard !didFailToLoadTransactions, !didFailToLoadPlans else {
            cambioDeDivisa = nil
            isShowingSaveError = true
            cancelCurrencyConversion()
            return false
        }

        // **El veredicto se vuelve a pedir ANTES de convertir, no solo en `saveAccount`.** En la
        // ventana del `await` el sync puede traer una transferencia o un gasto de grupo de esta
        // cuenta: el gate de `saveAccount` lo bloquearía, pero DESPUÉS de haber reescrito en memoria
        // historial, programados y borradores, que el siguiente guardado (o el autosave) persistiría
        // bajo la divisa vieja. Un borrador no lleva etiqueta de divisa: ese daño sería invisible.
        if case .blocked = currencyChangeVerdict {
            cambioDeDivisa = nil
            isShowingCurrencyChangeBlocked = true
            return false
        }

        // **Se vuelve a medir la cobertura con lo refetcheado**: en la ventana del `await` el sync
        // pudo traer un programado en una tercera divisa o un borrador de otra fecha, y convertirlo
        // sin su tasa lo sellaría con la tabla estática. Sin red no hay nada que esperar: si falta,
        // no se convierte nada, como el historial (D2).
        guard AccountCurrencyMigrationService.missingRateDates(
            rows: rowsPendingReexpression,
            extra: planRateNeeds(),
            to: pending.toCurrencyCode,
            context: context
        ).isEmpty else {
            cambioDeDivisa = nil
            isShowingCurrencyRatesUnavailable = true
            cancelCurrencyConversion()
            return false
        }

        // Los borradores y los programados se leen ANTES de convertir el historial: sus filtros
        // comparan contra la divisa elegida, y no cambian con él, pero así el orden no depende de eso.
        let drafts = draftsPendingReexpression
        let scheduled = scheduledPendingReexpression
        let favorites = favoritesPendingReexpression
        let source = originalCurrencyCode ?? pending.fromCurrencyCode

        // Lo calculado se escribe sobre las filas de AHORA: una que llegó o cambió durante el cálculo se convierte aquí
        // con el dato que tiene (`applyHistory`).
        let history = AccountCurrencyMigrationService.applyHistory(
            plan,
            rows: rowsPendingReexpression,
            context: context
        )
        let draftsOutcome = AccountCurrencyMigrationService.convertPendingDrafts(
            drafts, from: source, to: pending.toCurrencyCode, context: context)
        reexpressedDraftIDs.formUnion(drafts.map(\.persistentModelID))
        let plansOutcome = AccountCurrencyMigrationService.convertPlans(
            scheduled: scheduled,
            favorites: favorites,
            fallbackSourceCode: source,
            to: pending.toCurrencyCode,
            context: context
        )

        let saved = saveAccount(context: context)
        if saved {
            cambioDeDivisa?.fase = .terminada(CambioDeDivisaAvance.Resumen(
                registros: history.convertedCount,
                aproximados: history.approximateCount + draftsOutcome.approximateCount
                    + plansOutcome.approximateCount,
                planes: plansOutcome.convertedCount,
                borradores: draftsOutcome.convertedCount
            ))
        } else {
            cambioDeDivisa = nil
        }
        return saved
    }

    /// Empieza la conversión en una tarea que la pantalla puede cancelar. Devuelve si quedó guardada.
    @discardableResult
    func startCurrencyConversion(
        _ pending: PendingCurrencyConversion,
        context: ModelContext,
        service: ExchangeRateService? = nil,
        isOnline: (() -> Bool)? = nil
    ) async -> Bool {
        currencyConversionTask?.cancel()
        let task = Task { @MainActor [weak self] () -> Bool in
            guard let self else { return false }
            return await self.confirmCurrencyConversion(
                pending, context: context, service: service, isOnline: isOnline)
        }
        currencyConversionTask = task
        let saved = await task.value
        if currencyConversionTask == task { currencyConversionTask = nil }
        return saved
    }

    /// «Cancelar» en la pantalla de conversión. Solo corta mientras no se escribe nada (`sePuedeCancelar`).
    func cancelRunningCurrencyConversion() {
        guard cambioDeDivisa?.sePuedeCancelar == true else { return }
        currencyConversionTask?.cancel()
    }

    /// Cierra la pantalla del cambio de divisa (tras el resumen, el «no se cambió nada» o el «sin conexión»).
    func dismissCurrencyConversionScreen() {
        guard cambioDeDivisa?.enCurso != true else { return }
        cambioDeDivisa = nil
    }

    /// Cancelada: la divisa del formulario vuelve a la de la cuenta y la pantalla dice que no se cambió nada.
    private func finishCancelledCurrencyConversion() {
        cancelCurrencyConversion()
        cambioDeDivisa?.fase = .cancelada
    }

    /// Días distintos (por su clave UTC, la de las filas de tasas) de una lista de fechas.
    private static func distinctDayCount(_ dates: [Date]) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return Set(dates.map { calendar.startOfDay(for: $0) }).count
    }

    /// Las fechas y divisas que piden los borradores (su fecha, en la divisa de la cuenta) y los
    /// programados y favoritos (hoy, en su divisa).
    private func planRateNeeds() -> AccountCurrencyMigrationService.RateNeeds {
        var needs = AccountCurrencyMigrationService.RateNeeds()
        let source = originalCurrencyCode ?? normalizeCurrencyCode(selectedCurrency.rawValue)
        let drafts = draftsPendingReexpression
        if !drafts.isEmpty {
            needs.currencies.insert(source)
            for draft in drafts { needs.dates.insert(draft.date ?? draft.createdAt) }
        }
        for payment in scheduledPendingReexpression {
            needs.currencies.insert(normalizeCurrencyCode(payment.currencyCode))
        }
        for favorite in favoritesPendingReexpression where favorite.amount != nil {
            needs.currencies.insert(normalizeCurrencyCode(favorite.currencyCode ?? source))
        }
        return needs
    }

    /// Descarta el cambio de divisa y deja el formulario como estaba al abrirlo.
    ///
    /// Sin esto, cancelar la confirmación dejaría el selector enseñando la divisa nueva sobre una
    /// cuenta que sigue en la vieja: el siguiente Guardar volvería a preguntar y el usuario no
    /// tendría forma de ver cuál es la divisa de verdad.
    func cancelCurrencyConversion() {
        pendingCurrencyConversion = nil
        if let original = originalCurrencyCode,
           let code = CurrencyCode(rawValue: original) {
            selectedCurrency = code
        }
    }

    /// Las reglas de captura de este formulario en su cuenta, y fuera de las otras las que «Pasarla» movió aquí. Solo se
    /// escribe lo que cambia: reescribir el mismo valor viajaría igual. Si las reglas de esta cuenta no se tocaron en el
    /// formulario, el campo no se reescribe: volver a codificar lo leído perdería lo que esta versión no entiende de una
    /// regla (un campo de una versión futura) y lo subiría con un reloj nuevo a todos los aparatos.
    private func applyCaptureRules(to account: Account) {
        if captureRules != baseline?.captureRules {
            CuentaSolaReglasStore.setRules(captureRules, on: account)
        }
        for (otherID, moved) in captureRulesMovedFrom where otherID != account.shortcutID {
            guard let other = allAccounts.first(where: { $0.shortcutID == otherID }) else { continue }
            let kept = CuentaSolaReglasStore.rules(of: other).filter { rule in !moved.contains { $0.isSameCondition(as: rule) } }
            CuentaSolaReglasStore.setRules(kept, on: other)
        }
        captureRulesMovedFrom = [:]
    }

    /// Apply common account properties (shared between create and update paths)
    private func applyBaseAccountProperties(to account: Account, trimmedAccountNumber: String) {
        account.name = trimmedName
        account.currencyCode = normalizeCurrencyCode(selectedCurrency.rawValue)
        account.colorHex = selectedColorHex
        // El ícono sale del tipo y solo cambia con él: el que la persona eligió en Yala web se conserva (CTA-34).
        if account.iconName.isEmpty || account.type != selectedType.rawValue {
            account.iconName = iconName(for: selectedType)
        }
        account.type = selectedType.rawValue
        account.accountNumber = trimmedAccountNumber.isEmpty ? nil : trimmedAccountNumber
        account.adjustmentMode = selectedAdjustmentMode.rawValue
        account.excludeFromStatistics = excludeFromStatistics
        account.isArchived = isArchived
        account.creditCardPaymentReminder = selectedType == .creditCard ? creditCardPaymentReminder : false
        account.creditCardPaymentDay = selectedType == .creditCard ? creditCardPaymentDay : 1
        account.creditCardStatementDay = selectedType == .creditCard ? creditCardStatementDay : nil
        account.creditCardReminderDaysBefore = selectedType == .creditCard ? effectiveCreditCardReminderDaysBefore : 0
        // Sin reescribir el mismo valor: el `save()` se lo ahorra (regla de `hasChanges` de swiftdata-cloudkit).
        let creditLimit = LimiteTarjetaLogica.paraGuardar(esTarjetaDeCredito: selectedType == .creditCard,
                                                          texto: creditLimitText)
        if account.creditLimit != creditLimit { account.creditLimit = creditLimit }
    }

    /// Tras guardar en una moneda que no es la principal: ofrece verla en el Panel. Con las dos secundarias
    /// ya puestas, ofrece cambiar una por la nueva en vez de callar (L7-8).
    private func suggestSecondaryCurrencyIfNeeded() {
        secondaryCurrencySuggestion = SecondaryCurrencySuggestionLogic.suggestion(
            saved: selectedCurrency.rawValue,
            preferred: CurrencyDefaults.currentPreferred,
            stored: UserDefaults.standard.string(forKey: "secondaryCurrencies") ?? ""
        )
    }

    func deleteAccount(context: ModelContext) -> Bool {
        guard let account = accountToEdit else { return false }
        context.delete(account)
        return true
    }

    // MARK: - Helpers

    private func hexString(from color: Color) -> String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        var success = false

        #if canImport(UIKit)
            let uiColor = UIColor(color)
            success = uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #elseif canImport(AppKit)
            let nsColor = NSColor(color)
            if let rgbColor = nsColor.usingColorSpace(.sRGB) {
                rgbColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
                success = true
            }
        #endif

        if success {
            let r = Int(red * 255)
            let g = Int(green * 255)
            let b = Int(blue * 255)
            return String(format: "#%02X%02X%02X", r, g, b)
        } else {
            return selectedColorHex
        }
    }
}
