//
//  ScheduledPaymentEditorViewModel.swift
//  Yala
//
//  ViewModel for ScheduledPaymentEditorView - handles data loading and save/delete operations.
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class ScheduledPaymentEditorViewModel {

    /// Guarda el logo propio solo si cambió: una foto nueva estrena referencia (el otro teléfono en el Modo Nube la
    /// baja por ella) y la misma foto conserva la suya, así guardar otra cosa del pago no la vuelve a subir.
    static func applyCustomLogo(_ photo: Data?, to payment: ScheduledPayment) {
        guard photo != payment.customLogoData else { return }
        payment.customLogoData = photo
        payment.customLogoRef = photo == nil ? nil : PagoLogoPropioFoto.nuevaReferencia()
        if photo != nil { PagoLogoPropioSync.shared.noteLocalChange() }
    }

    /// Qué se guarda del logo: solo lo que cambió en esta edición (`.none` = no tocar lo guardado), también en un pago
    /// compartido (8-dic-2026): el logo es del pago planificado de la persona y no viaja al gasto del grupo. Guardar a
    /// ciegas lo que se leyó al abrir pisaría una foto o un logo que llegó de otro teléfono mientras el editor estaba
    /// abierto.
    static func logoEdit<T: Equatable>(_ current: T?, loaded: T?, isGroupExpense: Bool) -> T?? {
        return current == loaded ? .none : .some(current)
    }

    // MARK: - Dependencies

    private var modelContext: ModelContext?
    private var deletionService: EntityDeletionService?

    // MARK: - Data

    private(set) var allAccounts: [Account] = []
    private(set) var allTags: [Tag] = []

    // MARK: - State

    private(set) var showSaveError = false

    // MARK: - Computed Properties

    /// A0-Bridge: excluye cuentas sistema (`isSystemAccount`) de pickers manuales.
    var activeAccounts: [Account] {
        allAccounts.filter { !$0.isArchived && !$0.isSystemAccount }
    }

    var activeTags: [Tag] {
        allTags.filter { $0.isActive }
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext, deletionService: EntityDeletionService) {
        self.modelContext = context
        self.deletionService = deletionService
        loadData()
    }

    // MARK: - Data Loading

    func loadData() {
        guard let context = modelContext else { return }

        // Load accounts
        let accountDescriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            allAccounts = try context.fetch(accountDescriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditorViewModel: Error loading accounts: \(error)")
            #endif
            allAccounts = []
        }

        // Load tags
        let tagDescriptor = FetchDescriptor<Tag>(sortBy: [SortDescriptor(\Tag.name)])
        do {
            allTags = try context.fetch(tagDescriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditorViewModel: Error loading tags: \(error)")
            #endif
            allTags = []
        }
    }

    // MARK: - Cuenta por defecto (UX 2.2 · L10-4)

    /// La cuenta del último registro apuntado que siga activa; si no hay, la única cuenta activa. `nil` si hay varias y
    /// ningún registro: la persona elige.
    func lastUsedAccount() -> Account? {
        let active = activeAccounts
        guard let context = modelContext, !active.isEmpty else { return nil }
        var descriptor = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        descriptor.fetchLimit = 30 // Perf: solo hace falta el último con una cuenta activa
        do {
            let recent = try context.fetch(descriptor)
            let activeIDs = Set(active.map(\.persistentModelID))
            if let account = recent.lazy.compactMap(\.account).first(where: { activeIDs.contains($0.persistentModelID) }) {
                return account
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditorViewModel: Error fetching last used account: \(error)")
            #endif
        }
        return active.count == 1 ? active.first : nil
    }

    // MARK: - Save Operation

    func savePayment(
        existing: ScheduledPayment?,
        name: String,
        amount: Double,
        note: String,
        currencyCode: String,
        transactionType: String,
        paymentCategory: PaymentCategory,
        account: Account?,
        subcategory: Subcategory?,
        selectedTags: Set<PersistentIdentifier>,
        isRecurring: Bool,
        recurrenceType: RecurrenceType,
        recurrenceInterval: Int,
        paymentDate: Date,
        dayOfMonth: Int?,
        selectedWeekdays: Set<Int>,
        yearlyMonth: Int?,
        yearlyDay: Int?,
        endDate: Date?,
        notifyOnDueDate: Bool,
        notifyDaysBefore: Int,
        isActive: Bool,
        needOverride: String? = nil,
        isVariableAmount: Bool = false,
        splitTotalAmount: Double? = nil,
        groupZoneID: String? = nil,
        splitType: String? = nil,
        splitParticipantIDs: [UUID] = [],
        splitValues: [UUID: Double] = [:],
        // Logo de suscripción (card 9nn7): `.none` = no tocar lo guardado; `.some(nil)` = automático por el nombre.
        brandLogoID: String?? = .none,
        // Logo propio (2026-11-20): `.none` = no tocar lo guardado; `.some(nil)` = sin foto.
        customLogoData: Data?? = .none,
        // Préstamo del banco (Cuotas 2.4): `.none` = no tocar lo guardado; `.some(nil)` = ya no es un préstamo.
        loan: PrestamoBancoLogic.Datos?? = .none
    ) -> UUID? {
        guard let context = modelContext else { return nil }

        // Get tags array
        let tagsArray = activeTags.filter { selectedTags.contains($0.persistentModelID) }

        // Convert selectedWeekdays set to comma-separated string
        let weekdaysStr = selectedWeekdays.sorted().map { String($0) }.joined(separator: ",")

        // El primer vencimiento es la primera fecha del calendario desde la de inicio, no la de inicio: si no, el pago
        // «vencía» ese día y dejaba un borrador en la Bandeja por una fecha que no toca (B10 del lote 10).
        let dueDate = isRecurring
            ? Self.firstDueDate(
                start: paymentDate, recurrenceType: recurrenceType, recurrenceInterval: recurrenceInterval,
                dayOfMonth: dayOfMonth, weekdays: weekdaysStr, yearlyMonth: yearlyMonth, yearlyDay: yearlyDay,
                endDate: endDate
            )
            : paymentDate

        let paymentID: UUID
        let savedPayment: ScheduledPayment
        var createdNew = false

        if let existingPayment = existing {
            // Update existing
            existingPayment.name = name
            existingPayment.amount = amount
            existingPayment.note = note.isEmpty ? nil : note
            existingPayment.currencyCode = currencyCode
            existingPayment.transactionType = transactionType
            existingPayment.paymentCategory = paymentCategory.rawValue
            existingPayment.account = account
            existingPayment.subcategory = subcategory
            existingPayment.setTags(from: tagsArray)
            existingPayment.needOverride = needOverride
            if case .some(let logo) = brandLogoID { existingPayment.brandLogoID = logo }
            if case .some(let photo) = customLogoData { Self.applyCustomLogo(photo, to: existingPayment) }

            // Recurrence
            existingPayment.isRecurring = isRecurring
            existingPayment.recurrenceType = recurrenceType.rawValue
            existingPayment.recurrenceInterval = recurrenceInterval
            existingPayment.nextDueDate = dueDate
            existingPayment.dayOfMonth = recurrenceType == .monthly ? dayOfMonth : nil
            existingPayment.selectedWeekdays = recurrenceType == .weekly ? weekdaysStr : nil
            existingPayment.yearlyMonth = recurrenceType == .yearly ? yearlyMonth : nil
            existingPayment.yearlyDay = recurrenceType == .yearly ? yearlyDay : nil
            existingPayment.endDate = isRecurring ? endDate : nil

            existingPayment.notifyOnDueDate = notifyOnDueDate
            existingPayment.notifyDaysBefore = notifyDaysBefore
            existingPayment.isActive = isActive
            existingPayment.isVariableAmount = isVariableAmount

            // Group shared expense (F3) — nil/[] limpia los campos si se apagó el toggle.
            existingPayment.groupZoneID = groupZoneID
            existingPayment.splitTotalAmount = splitTotalAmount
            existingPayment.splitType = splitType
            existingPayment.setSplitConfig(participantIDs: splitParticipantIDs, values: splitValues)

            paymentID = existingPayment.id
            savedPayment = existingPayment
        } else {
            // Create new
            let newPayment = ScheduledPayment(
                name: name,
                note: note.isEmpty ? nil : note,
                amount: amount,
                currencyCode: currencyCode,
                transactionType: transactionType,
                account: account,
                subcategory: subcategory,
                tags: tagsArray,
                needOverride: needOverride,
                isRecurring: isRecurring,
                recurrenceType: recurrenceType.rawValue,
                recurrenceInterval: recurrenceInterval,
                nextDueDate: dueDate,
                dayOfMonth: recurrenceType == .monthly ? dayOfMonth : nil,
                selectedWeekdays: recurrenceType == .weekly ? weekdaysStr : nil,
                yearlyMonth: recurrenceType == .yearly ? yearlyMonth : nil,
                yearlyDay: recurrenceType == .yearly ? yearlyDay : nil,
                endDate: isRecurring ? endDate : nil,
                paymentCategory: paymentCategory.rawValue,
                notifyOnDueDate: notifyOnDueDate,
                notifyDaysBefore: notifyDaysBefore,
                isActive: isActive,
                isVariableAmount: isVariableAmount
            )
            context.insert(newPayment)

            if case .some(let logo) = brandLogoID { newPayment.brandLogoID = logo }
            if case .some(let photo) = customLogoData { Self.applyCustomLogo(photo, to: newPayment) }

            // Group shared expense (F3)
            newPayment.groupZoneID = groupZoneID
            newPayment.splitTotalAmount = splitTotalAmount
            newPayment.splitType = splitType
            newPayment.setSplitConfig(participantIDs: splitParticipantIDs, values: splitValues)

            paymentID = newPayment.id
            savedPayment = newPayment
            createdNew = true
        }

        if case .some(let datos) = loan { Self.applyLoan(datos, to: savedPayment) }

        do {
            try context.save()
            // Vence hoy o ya venció: su borrador entra en la Bandeja ahora, no en el próximo arranque. Una vuelta del
            // main actor después, cuando quien guarda ya terminó (ver `bandejaTrasGuardar`).
            Self.bandejaTrasGuardar = Self.llevarALaBandejaTrasEsteGuardado(savedPayment, context: context)
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            ScheduledPaymentNotificationService.shared.requestSummaryReplan()
            // Telemetría del usuario nuevo (card 4b7h): el primer pago planificado, si se queda.
            if createdNew { NewUserMetrics.created(.scheduledPayment) }

            return paymentID
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditorViewModel: Error saving payment: \(error)")
            #endif
            DS.Haptic.error()
            showSaveError = true
            return nil
        }
    }

    // MARK: - Préstamo del banco (Cuotas 2.4)

    /// Escribe los datos del préstamo en el pago (o los quita). La cuota que se paga sigue en `amount`.
    static func applyLoan(_ datos: PrestamoBancoLogic.Datos?, to payment: ScheduledPayment) {
        payment.loanPrincipal = datos?.monto
        payment.loanAnnualRate = datos.flatMap { $0.tea > 0 ? $0.tea : nil }   // vacío = sin intereses, como las cuotas
        payment.loanInstallmentCount = datos?.cuotas
        payment.loanFirstDueDate = datos.map { Calendar.current.startOfDay(for: $0.primerVencimiento) }
    }

    // MARK: - A la Bandeja en el acto

    /// El paso a la Bandeja que dejó pendiente el último guardado. No va dentro de `savePayment` sino una vuelta del
    /// main actor después: quien guarda puede marcar en esa misma vuelta el registro de origen como primer pago, ya
    /// pagado (`RecurringFromRecordService.linkAsFirstPayment` desde el `onSaved` de «Hacer recurrente», del registro,
    /// de la Bandeja o de un gasto de grupo), y entonces el pago ya no vence hoy. Dentro del guardado, ese registro
    /// recién apuntado dejaba su gemelo pendiente en la Bandeja (lo cazaron `RecurrenteDesdeRegistroUITests` y
    /// `ReusarRegistroGruposUITests` en el gate del 7-dic-2026). Las pruebas lo esperan con `.value`.
    private(set) static var bandejaTrasGuardar: Task<Void, Never>?

    /// Programa `llevarALaBandejaSiVence` para cuando termine la vuelta actual del main actor, con el pago tal como lo
    /// haya dejado quien guardó. Un pago borrado entre medias no se lee.
    static func llevarALaBandejaTrasEsteGuardado(_ payment: ScheduledPayment, context: ModelContext) -> Task<Void, Never> {
        Task { @MainActor in
            guard !payment.isDeleted, payment.modelContext != nil else { return }
            if llevarALaBandejaSiVence(payment, context: context) > 0 {
                SessionState.shared.incrementDataVersion()
            }
        }
    }

    /// Si el pago, ya guardado, vence hoy o venció antes y está activo. Solo entonces hace falta crear su borrador ahora.
    static func venceHoyOAntes(isActive: Bool, nextDueDate: Date, now: Date = .now,
                               calendar: Calendar = .current) -> Bool {
        guard isActive else { return false }
        guard let manana = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else {
            return false
        }
        return nextDueDate < manana
    }

    /// Crea en el acto el borrador de un pago que vence hoy o ya venció (encargo del 7-dic-2026: un pago de hoy no salía
    /// en la Bandeja hasta cerrar y volver a abrir Yala, porque los borradores de los vencidos solo se creaban al
    /// arrancar y al volver del fondo). Pasa por `processDuePayments`, el mismo camino del arranque: no duplica lo que
    /// ya tiene borrador, junta los gemelos y respeta la pausa de «Solo grupos» y la importación de iCloud. Lo usan
    /// guardar (asistente, formulario, editar, activar, guiado de Yala IA) y reanudar. Devuelve los borradores creados.
    @discardableResult
    static func llevarALaBandejaSiVence(_ payment: ScheduledPayment, context: ModelContext, now: Date = .now) -> Int {
        guard venceHoyOAntes(isActive: payment.isActive, nextDueDate: payment.nextDueDate, now: now) else { return 0 }
        return ScheduledPaymentDraftService.processDuePayments(context: context)
    }

    /// La primera fecha del calendario del pago en `start` o después (`ScheduledPaymentDateCalculator.firstOccurrence`).
    /// Si no hay ninguna (una fecha de fin anterior), `start`, como antes.
    static func firstDueDate(
        start: Date,
        recurrenceType: RecurrenceType,
        recurrenceInterval: Int,
        dayOfMonth: Int?,
        weekdays: String,
        yearlyMonth: Int?,
        yearlyDay: Int?,
        endDate: Date?,
        calendar: Calendar = .current
    ) -> Date {
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true,
            recurrenceType: recurrenceType.rawValue,
            recurrenceInterval: recurrenceInterval,
            nextDueDate: start,
            createdAt: start,
            endDate: endDate,
            dayOfMonth: recurrenceType == .monthly ? dayOfMonth : nil,
            selectedWeekdays: recurrenceType == .weekly ? weekdays : nil,
            yearlyMonth: recurrenceType == .yearly ? yearlyMonth : nil,
            yearlyDay: recurrenceType == .yearly ? yearlyDay : nil
        )
        return ScheduledPaymentDateCalculator.firstOccurrence(onOrAfter: start, params: params, calendar: calendar) ?? start
    }

    // MARK: - Delete Operation

    func deletePayment(_ payment: ScheduledPayment) -> Bool {
        guard let context = modelContext, let service = deletionService else { return false }

        service.setContext(context)
        do {
            try service.deleteScheduledPayment(payment)
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            return true
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditorViewModel: Error deleting payment: \(error)")
            #endif
            // Sin háptico: este borrado corre diferido, con el editor ya cerrado y sin alerta que lo explique.
            showSaveError = true
            return false
        }
    }

    func dismissSaveError() {
        showSaveError = false
    }
}
