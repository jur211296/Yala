//
//  ScheduledPaymentDraftService.swift
//  Yala
//
//  Service to create InboxDrafts from due scheduled payments.
//  Phase 10: Refinamiento & Notificaciones
//

import Foundation
import SwiftData
import OSLog

/// Service that checks for due scheduled payments and creates drafts in the inbox
@MainActor
struct ScheduledPaymentDraftService {

    // MARK: - Main Entry Point

    /// Process all due payments and create drafts for them
    /// Returns the number of drafts created
    @discardableResult
    static func processDuePayments(context: ModelContext) -> Int {
        // Card p0iu (decisión 2 de Jürgen): los pagos programados se pausan mientras dura «Solo grupos» sobre Yala
        // completo, también los de grupo (sus borradores caen en la bandeja, que no se ve). Al volver no salen de golpe
        // (encargo S11e, 2026-10-27): `UsageModeService` salta antes lo que venció durante la pausa
        // (`skipOccurrencesMissedDuringPause`) y luego llama aquí, que solo saca lo de hoy.
        guard !PersonalRemindersPause.isPaused() else { return 0 }
        // Gate de quiescencia: crea InboxDrafts + `save()` del store personal; diferir durante el
        // import del restore de iCloud (idempotente: re-evalúa los vencimientos en el próximo arranque).
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("ScheduledPaymentDraftService.processDuePayments", "import not quiescent")
            return 0
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let endOfToday = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: today) ?? today

        // Fetch active payments with nextDueDate <= today
        let predicate = #Predicate<ScheduledPayment> { payment in
            payment.isActive && payment.nextDueDate <= endOfToday
        }

        let descriptor = FetchDescriptor<ScheduledPayment>(predicate: predicate)

        let duePayments: [ScheduledPayment]
        do {
            duePayments = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching due payments: \(error)")
            #endif
            return 0
        }

        var draftsCreated = 0
        // Los borradores nuevos, para su aviso (2.4) una vez guardados.
        var createdForNotice: [(draft: InboxDraft, payment: ScheduledPayment)] = []
        // Antes de nada, un vencimiento con varios borradores idénticos (uno por dispositivo) se queda con uno.
        var hasChanges = mergeIdenticalPendingDrafts(context: context)
        // Antes de crear nada: los pendientes de una ocurrencia que la persona ya descartó se archivan.
        if archiveDraftsOfDismissedOccurrences(context: context) { hasChanges = true }
        // Y las copias de una ocurrencia que ya tiene su registro (las crea otro dispositivo antes de bajar la nube) se quitan.
        if retireDraftsOfPaidOccurrences(context: context) > 0 { hasChanges = true }
        // Y los «elige categoría» que dejó aprobar un gasto compartido planificado antes del arreglo.
        if classifyPointersOfApprovedGroupPlannedExpenses(context: context) { hasChanges = true }

        for payment in duePayments {
            // Skip if this date has been pre-skipped by user
            if payment.isDateSkipped(payment.nextDueDate) {
                advanceToNextDueDate(payment: payment)
                hasChanges = true
                continue
            }

            // Safety: skip if already paid for this date or later (prevents duplicates from stale nextDueDate)
            if let lastPaid = payment.lastPaidDate,
               calendar.startOfDay(for: lastPaid) >= calendar.startOfDay(for: payment.nextDueDate) {
                advanceToNextDueDate(payment: payment)
                hasChanges = true
                continue
            }

            // Gasto de grupo: validar estado del grupo/membresía antes de materializar el draft.
            // No pausar por una race de sync (grupo aún no importado) — reintentar next launch.
            if payment.isGroupPayment {
                switch groupGateDecision(for: payment, context: context) {
                case .proceed:
                    break
                case .retryLater:
                    continue
                case .pause:
                    payment.isActive = false
                    hasChanges = true
                    continue
                }
            }

            // Check if draft already exists for this payment (pending or approved)
            if hasExistingDraft(for: payment, on: payment.nextDueDate, context: context) {
                continue
            }

            // Check if a transaction already exists linked to this payment for this date
            if hasLinkedTransaction(for: payment, on: payment.nextDueDate, context: context) {
                advanceToNextDueDate(payment: payment)
                hasChanges = true
                continue
            }

            // Create draft
            let draft = createDraft(from: payment, context: context)
            context.insert(draft)
            draftsCreated += 1
            hasChanges = true
            createdForNotice.append((draft, payment))
        }

        // Save changes (includes advances from skipped/paid dates, not just new drafts)
        if hasChanges {
            do {
                SaveBreadcrumb.willSave("ScheduledPaymentDraftService.processDuePayments")
                try context.save()
                SaveBreadcrumb.didSave("ScheduledPaymentDraftService.processDuePayments")
                // «Netflix · S/ 44.90 listo para aprobar» (2.4): solo con el borrador ya guardado, que es lo que abre.
                if !createdForNotice.isEmpty {
                    Task { await Avisos24PagoAutomatico.avisar(borradores: createdForNotice, context: context) }
                }
            } catch {
                #if DEBUG
                print("ScheduledPaymentDraftService: Error saving drafts: \(error)")
                #endif
            }
        }

        return draftsCreated
    }

    // MARK: - Vuelta de «Solo grupos»

    /// Lleva cada pago recurrente a su primer vencimiento desde hoy, sin borrador, cuando lo que se salta venció durante
    /// la pausa de «Solo grupos» (encargo S11e, decisión de Jürgen del 2026-10-27: al volver no aparecen de golpe; siguen
    /// suspendidos hasta su ciclo normal). Qué pago entra lo decide `UsageModeLogic.skipsOccurrencesMissedDuringPause`.
    ///
    /// **Avanza `nextDueDate`, no marca fechas saltadas**: `skippedDates` viaja, y en otro dispositivo en Yala completo
    /// `archiveDraftsOfDismissedOccurrences` archivaría los borradores que ese dispositivo sí sacó durante la pausa.
    /// No mira `PersonalRemindersPause`: la vuelta lo llama ANTES de levantarla, para que un kill entre las dos no deje
    /// que el siguiente arranque saque todo de golpe, y otra vez DESPUÉS de `processDuePayments`, que saca el borrador
    /// del vencimiento de antes de la pausa: con él pendiente, lo de la pausa que venía detrás ya se puede saltar.
    /// Devuelve cuántos pagos movió.
    @discardableResult
    static func skipOccurrencesMissedDuringPause(context: ModelContext, pausedSince: Date?, now: Date = .now) -> Int {
        // Mismo gate que `processDuePayments`: no se guarda el store personal durante el import del restore de iCloud.
        // Residual aceptado: volver justo en esa ventana deja que el siguiente arranque saque lo vencido como antes.
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("ScheduledPaymentDraftService.skipOccurrencesMissedDuringPause", "import not quiescent")
            return 0
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let pauseStartDay = pausedSince.map { calendar.startOfDay(for: $0) }

        let candidates: [ScheduledPayment]
        let pendingPaymentIDs: Set<String>
        do {
            candidates = try context.fetch(FetchDescriptor<ScheduledPayment>(predicate: #Predicate<ScheduledPayment> {
                $0.isActive && $0.isRecurring && $0.nextDueDate < today
            }))
            guard !candidates.isEmpty else { return 0 }
            let pending = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == "pending" && $0.sourceScheduledPaymentID != nil
            }))
            pendingPaymentIDs = Set(pending.compactMap(\.sourceScheduledPaymentID))
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching payments missed during the pause: \(error)")
            #endif
            return 0
        }

        var moved = 0
        for payment in candidates {
            let hasPendingDraft = pendingPaymentIDs.contains(payment.id.uuidString)
            guard UsageModeLogic.skipsOccurrencesMissedDuringPause(
                isActive: payment.isActive, isRecurring: payment.isRecurring, hasPendingDraft: hasPendingDraft,
                nextDueDay: calendar.startOfDay(for: payment.nextDueDate),
                followingDueDay: hasPendingDraft ? followingDueDay(of: payment, calendar: calendar) : nil,
                pauseStartDay: pauseStartDay, today: today
            ) else { continue }
            // Un pago con su serie terminada sale apagado (`advanceToNextDueDate` mira `endDate`). El tope y la fecha que
            // no avanza cubren una recurrencia ilegible.
            var steps = 0
            while payment.isActive, calendar.startOfDay(for: payment.nextDueDate) < today, steps < 10_000 {
                let before = payment.nextDueDate
                advanceToNextDueDate(payment: payment)
                guard payment.nextDueDate != before else { break }
                steps += 1
            }
            moved += 1
        }
        guard moved > 0 else { return 0 }
        do {
            SaveBreadcrumb.willSave("ScheduledPaymentDraftService.skipOccurrencesMissedDuringPause")
            try context.save()
            SaveBreadcrumb.didSave("ScheduledPaymentDraftService.skipOccurrencesMissedDuringPause")
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error saving payments missed during the pause: \(error)")
            #endif
            return 0
        }
        return moved
    }

    /// El vencimiento que sigue a la próxima fecha, sin tocar el pago (`nil` si la serie acaba ahí).
    private static func followingDueDay(of payment: ScheduledPayment, calendar: Calendar) -> Date? {
        let nextDueDate = payment.nextDueDate
        let isActive = payment.isActive
        defer {
            payment.nextDueDate = nextDueDate
            payment.isActive = isActive
        }
        advanceToNextDueDate(payment: payment)
        guard payment.isActive, payment.nextDueDate != nextDueDate else { return nil }
        return calendar.startOfDay(for: payment.nextDueDate)
    }

    // MARK: - Dismissed Occurrences

    /// Archiva (rechaza, no borra) cada borrador PENDIENTE de un pago programado cuya ocurrencia está saltada.
    ///
    /// Es el caso de dos dispositivos: el otro teléfono corrió `processDuePayments` antes de enterarse de que la
    /// persona descartó ese vencimiento aquí, y su borrador llega por el espejo de iCloud o por el pull de la nube
    /// (o aquí llega el salto y el borrador es el propio). Es la misma ocurrencia que la persona ya descartó, así
    /// que se archiva como hace Planificación al saltar. «Volver a pendientes» quita la marca
    /// (`DraftService.returnToPending`), así que un borrador devuelto no vuelve a caer aquí. Devuelve si cambió algo.
    private static func archiveDraftsOfDismissedOccurrences(context: ModelContext) -> Bool {
        let drafts: [InboxDraft]
        let payments: [ScheduledPayment]
        do {
            drafts = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == "pending" && $0.sourceScheduledPaymentID != nil
            }))
            guard !drafts.isEmpty else { return false }
            payments = try context.fetch(FetchDescriptor<ScheduledPayment>())
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching drafts of dismissed occurrences: \(error)")
            #endif
            return false
        }
        let paymentsByID = Dictionary(payments.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { first, _ in first })

        var changed = false
        for draft in drafts where ScheduledDraftOccurrenceLogic.holdsAnOccurrence(draft.sourceType) {
            guard let paymentID = draft.sourceScheduledPaymentID, let payment = paymentsByID[paymentID],
                  !payment.skippedDatesRaw.isEmpty,
                  ScheduledDraftOccurrenceLogic.belongsToADismissedOccurrence(
                    draftDate: draft.scheduledOccurrenceDate, schedule: payment.occurrenceSchedule,
                    isSkipped: payment.isDateSkipped
                  ) else { continue }
            DraftService.cacheArchiveDisplayValues(draft)
            draft.status = .rejected
            draft.updatedAt = Date.now
            changed = true
        }
        return changed
    }

    // MARK: - Copias de un pago ya registrado

    private static let bandejaLogger = Logger(subsystem: "com.yala", category: "BandejaSinReaparecer")

    /// Quita (borra) cada borrador PENDIENTE de un pago planificado que es, con certeza, la copia de una ocurrencia que ya
    /// tiene su registro (`PagoYaRegistradoLogic`; encargo de la card YAL-380, 11-dic-2026). Es el caso de dos
    /// dispositivos: uno abre Yala sin haber bajado la nube, `processDuePayments` crea con lo que tiene en local el
    /// borrador de un pago que el otro ya pagó, y la copia llega al otro por el pull. Se borra y no se archiva: es una copia
    /// que hizo la app, no una decisión de la persona (mismo criterio que `mergeIdenticalPendingDrafts`), y archivada
    /// «Volver a pendientes» la devolvería a este barrido. Lo dudoso no se toca. Idempotente; NO guarda: guarda quien llama.
    ///
    /// `whileInboxLoads`: la Bandeja lo pide al abrirse, antes de montar sus filas (ninguna hoja de borrador puede estar
    /// abierta todavía). Los demás llamadores esperan, como la fusión de idénticos, a que la Bandeja no esté a la vista.
    /// Devuelve cuántos quitó.
    @discardableResult
    static func retireDraftsOfPaidOccurrences(context: ModelContext, whileInboxLoads: Bool = false) -> Int {
        guard whileInboxLoads || !inboxIsOnScreen() else { return 0 }
        // Borra y quien llama guarda: no durante el import del restore de iCloud (mismo gate que `processDuePayments`).
        guard iCloudSyncService.shared.isImportQuiescent else { return 0 }
        let drafts: [InboxDraft]
        do {
            drafts = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == "pending" && $0.sourceScheduledPaymentID != nil && $0.joinRecordRaw == nil
            }))
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching drafts of paid occurrences: \(error)")
            #endif
            return 0
        }
        let candidates = drafts.filter {
            $0.sourceType == .scheduledPayment || $0.sourceType == .subscription
        }
        guard !candidates.isEmpty else { return 0 }

        let paymentIDs = Set(candidates.compactMap(\.sourceScheduledPaymentID))
        let payments: [ScheduledPayment]
        let linked: [TransactionItem]
        do {
            payments = try context.fetch(FetchDescriptor<ScheduledPayment>())
            linked = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate<TransactionItem> {
                $0.scheduledPaymentID != nil
            }))
        } catch {
            // Sin leer el pago o sus registros no hay certeza: no se quita nada.
            #if DEBUG
            print("ScheduledPaymentDraftService: Error reading payments for paid occurrences: \(error)")
            #endif
            return 0
        }
        let paymentsByID = Dictionary(payments.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { first, _ in first })
        var recordDatesByPayment: [String: [Date]] = [:]
        for transaction in linked {
            guard let paymentID = transaction.scheduledPaymentID, paymentIDs.contains(paymentID) else { continue }
            recordDatesByPayment[paymentID, default: []].append(transaction.date)
        }

        var retired = 0
        for draft in candidates {
            guard let paymentID = draft.sourceScheduledPaymentID, let payment = paymentsByID[paymentID],
                  let records = recordDatesByPayment[paymentID] else { continue }
            let borrador = PagoYaRegistradoLogic.Borrador(
                fecha: draft.date ?? draft.createdAt, createdAt: draft.createdAt, updatedAt: draft.updatedAt,
                tieneUnion: draft.joinRecordRaw != nil, esDeGrupo: draft.splitGroupZoneID != nil || payment.isGroupPayment,
                esAdelanto: draft.originReasonKey == PagoYaRegistradoLogic.marcaDeAdelanto)
            guard PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
                borrador, schedule: payment.occurrenceSchedule, pagoActivo: payment.isActive,
                fechasDeRegistrosEnlazados: records) else { continue }
            // La fila se desmonta antes del borrado (crash de iOS 27 al leer un modelo borrado, card f8rj).
            InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
            context.delete(draft)
            retired += 1
        }
        if retired > 0 {
            bandejaLogger.notice("Copias de pagos ya registrados quitadas de la Bandeja: \(retired, privacy: .public)")
        }
        return retired
    }

    // MARK: - Borradores idénticos

    /// Si alguna ventana enseña la Bandeja o tiene algo presentado (el borrador abierto en su hoja, «Pagar ahora» en
    /// Planificación). Así el barrido de idénticos espera a la pasada siguiente: la persona podría tener abierto justo
    /// el que sobra, y borrarlo debajo de una hoja la deja con un objeto muerto. Los tests lo sustituyen.
    static var inboxIsOnScreen: @MainActor () -> Bool = {
        SceneRegistry.shared.allNavigations.contains(where: \.isInboxSheetVisible) || ModalPresentationProbe.isAnythingPresented
    }

    /// Funde los borradores PENDIENTES idénticos de la misma ocurrencia de un pago (ticket
    /// `scheduled-payment-identical-drafts-in-the-inbox`, reporte de Jürgen del 2026-10-26 en 2.1). Cada dispositivo
    /// materializa el vencimiento con lo que ve (`hasExistingDraft`), y el borrador del otro llega después por el espejo
    /// de iCloud o por el pull de la nube: con dos o tres dispositivos, la Bandeja enseñaba dos o tres borradores
    /// iguales. Se queda el de menor `createdAt` y los demás se BORRAN (son copias, no decisiones de la persona: en
    /// Archivados solo serían ruido). Todos los dispositivos eligen el mismo, así que los borrados que viajan no se
    /// llevan el que se queda. Uno editado ya no es idéntico y no se toca. Idempotente: con uno por ocurrencia no hace
    /// nada. Devuelve si cambió algo.
    static func mergeIdenticalPendingDrafts(context: ModelContext) -> Bool {
        guard !inboxIsOnScreen() else { return false }
        let drafts: [InboxDraft]
        do {
            drafts = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == "pending" && $0.sourceScheduledPaymentID != nil
            }))
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching drafts to merge: \(error)")
            #endif
            return false
        }
        guard drafts.count > 1 else { return false }
        let payments: [ScheduledPayment]
        do {
            payments = try context.fetch(FetchDescriptor<ScheduledPayment>())
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching payments to merge drafts: \(error)")
            #endif
            return false
        }
        let paymentsByID = Dictionary(payments.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { first, _ in first })
        let calendar = Calendar.current

        var candidates: [ScheduledDraftOccurrenceLogic.DuplicateCandidate] = []
        for (index, draft) in drafts.enumerated() where ScheduledDraftOccurrenceLogic.holdsAnOccurrence(draft.sourceType) {
            guard let paymentID = draft.sourceScheduledPaymentID, let payment = paymentsByID[paymentID] else { continue }
            let draftDate = draft.date ?? draft.createdAt
            let key = ScheduledDraftOccurrenceLogic.DuplicateKey(
                paymentID: paymentID,
                sourceTypeRaw: draft.sourceTypeRaw,
                occurrence: ScheduledDraftOccurrenceLogic.heldOccurrence(
                    draftDate: draft.scheduledOccurrenceDate, schedule: payment.occurrenceSchedule, calendar: calendar),
                day: calendar.startOfDay(for: draftDate),
                amount: draft.amount,
                note: draft.note,
                accountID: draft.account?.shortcutID,
                subcategoryID: draft.subcategory?.shortcutID,
                tagIDs: draft.tagIDs ?? "",
                evidence: draft.evidence,
                groupZoneID: draft.splitGroupZoneID
            )
            candidates.append(.init(key: key, createdAt: draft.createdAt, index: index))
        }
        let losers = ScheduledDraftOccurrenceLogic.duplicatesToRemove(candidates)
        for index in losers { context.delete(drafts[index]) }
        return !losers.isEmpty
    }

    // MARK: - Approved Group Planned Expenses

    /// Resuelve cada borrador PENDIENTE «elige categoría» de un gasto de grupo que nació de aprobar un pago planificado
    /// de grupo con categoría, como si la persona lo aprobara con esa categoría. Devuelve si cambió algo.
    ///
    /// Ticket `shared-scheduled-expense-shows-twice-in-inbox`: hasta el arreglo, el formulario de grupo que abre la
    /// Bandeja no recibía la categoría del pago, el gasto nacía sin clasificar y el puente dejaba ese borrador del mismo
    /// gasto (misma nota, importe y fecha). Esto barre los que ya están en los teléfonos. Solo cuando todo lo prueba:
    /// el borrador pide solo la categoría (ni opt-in ni puntero a otra transacción), la transacción REAL del gasto sigue
    /// sin categoría y `handleGroupScheduledExpenseApproved` la enlazó a un pago planificado de grupo que tiene una de
    /// usuario. Con el puente apagado no hay transacción real enlazada al pago y no se toca (residual del ticket).
    /// Idempotente: resuelto, el borrador ya no existe y la transacción ya tiene categoría, así que el puente tampoco lo
    /// vuelve a crear.
    private static func classifyPointersOfApprovedGroupPlannedExpenses(context: ModelContext) -> Bool {
        let groupExpenseRaw = DraftSourceType.groupExpense.rawValue
        let pointers: [InboxDraft]
        do {
            pointers = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == "pending" && $0.sourceTypeRaw == groupExpenseRaw && $0.splitExpenseID != nil
            })).filter {
                !$0.optInPersonalOnly && $0.targetTransactionID == nil
                    && $0.needsUserInput == [DraftInputRequirement.subcategory]
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching group category drafts: \(error)")
            #endif
            return false
        }
        guard !pointers.isEmpty else { return false }

        var changed = false
        for pointer in pointers {
            guard let splitID = pointer.splitExpenseID else { continue }
            let real: TransactionItem
            let payment: ScheduledPayment
            do {
                let txs = try context.fetch(FetchDescriptor<TransactionItem>(
                    predicate: #Predicate<TransactionItem> { $0.splitExpenseID == splitID }))
                guard let found = txs.first(where: { $0.account?.isSystemAccount == false }),
                      found.subcategory == nil,
                      let paymentID = found.scheduledPaymentID.flatMap(UUID.init(uuidString:)) else { continue }
                var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == paymentID })
                descriptor.fetchLimit = 1
                guard let foundPayment = try context.fetch(descriptor).first else { continue }
                real = found
                payment = foundPayment
            } catch {
                #if DEBUG
                print("ScheduledPaymentDraftService: Error resolving group category draft: \(error)")
                #endif
                continue
            }
            guard payment.isGroupPayment, let subcategory = payment.subcategory, !subcategory.isAnySystem else { continue }

            // Lo mismo que aprobar ese borrador desde la Bandeja (`DraftService.approveDraft`, rama del puntero).
            real.subcategory = subcategory
            real.category = subcategory.safeCategory
            InboxRowPruneCoordinator.shared.pruneRow(pointer.persistentModelID)
            context.delete(pointer)
            changed = true
        }
        return changed
    }

    // MARK: - Draft Creation

    /// Check if a pending or approved draft already exists for this payment on the given date
    private static func hasExistingDraft(for payment: ScheduledPayment, on date: Date, context: ModelContext) -> Bool {
        let paymentID = payment.id.uuidString
        let calendar = Calendar.current

        let predicate = #Predicate<InboxDraft> { draft in
            draft.sourceScheduledPaymentID == paymentID &&
            (draft.statusRaw == "pending" || draft.statusRaw == "approved")
        }

        let descriptor = FetchDescriptor<InboxDraft>(predicate: predicate)

        do {
            let drafts = try context.fetch(descriptor)
            // Un draft PENDING (cualquier fecha) ya cubre la próxima ocurrencia — no crear otro.
            // Cubre el draft adelantado (fechado hoy, no en nextDueDate) que de otro modo dejaría
            // que processDuePayments creara un segundo draft al llegar la fecha → doble cobro.
            if drafts.contains(where: { $0.statusRaw == "pending" }) { return true }
            // Los APPROVED se filtran por fecha: uno viejo no debe bloquear una ocurrencia nueva.
            return drafts.contains { draft in
                guard !isLearnedMark(draft), let draftDate = draft.date else { return false }
                return calendar.isDate(draftDate, inSameDayAs: date)
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error checking for existing draft: \(error)")
            #endif
            return false
        }
    }

    /// Check if a transaction already exists linked to this payment within ±1 day of the given date.
    /// The wider window covers timezone offsets or date adjustments during draft approval.
    ///
    /// En un pago semanal de varios días la ventana alcanza a la ocurrencia anterior: el lunes de un pago de lunes y
    /// jueves pagado el miércoles o el viernes deja su registro en la ventana del jueves, y el jueves se daba por pagado
    /// (ticket `pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia`). Por eso no cuenta el registro
    /// que pagó la ocurrencia anterior (`transactionPaidByPreviousOccurrence`).
    private static func hasLinkedTransaction(for payment: ScheduledPayment, on date: Date, context: ModelContext) -> Bool {
        let paymentIDString = payment.id.uuidString
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let windowStart = calendar.date(byAdding: .day, value: -1, to: startOfDay),
              let windowEnd = calendar.date(byAdding: .day, value: 2, to: startOfDay) else { return false }

        let predicate = #Predicate<TransactionItem> { tx in
            tx.scheduledPaymentID == paymentIDString &&
            tx.date >= windowStart &&
            tx.date < windowEnd
        }

        let descriptor = FetchDescriptor<TransactionItem>(predicate: predicate)
        do {
            let transactions = try context.fetch(descriptor)
            guard !transactions.isEmpty else { return false }
            guard let paidPrevious = try transactionPaidByPreviousOccurrence(
                of: payment, before: startOfDay, until: windowEnd, context: context) else { return true }
            return transactions.contains { $0.persistentModelID != paidPrevious }
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error checking for linked transaction: \(error)")
            #endif
            return false
        }
    }

    /// El registro que pagó la ocurrencia anterior a `day` en un pago semanal de varios días, o `nil`.
    ///
    /// El registro no guarda qué ocurrencia pagó, así que se deduce: si la ocurrencia anterior quedó pagada (la fecha de
    /// pago llega a ella y no está saltada), su registro es el primero enlazado desde la víspera de esa ocurrencia. Así
    /// el lunes pagado el miércoles se queda con el registro del miércoles, y el jueves pagado por adelantado el
    /// miércoles, con el lunes pagado el lunes, sigue contando como el del jueves. Solo varios días por semana: con un
    /// día, o mensual, las ocurrencias quedan a una semana o más y la ventana de ±1 día no las cruza; el diario no cambia.
    private static func transactionPaidByPreviousOccurrence(
        of payment: ScheduledPayment, before day: Date, until windowEnd: Date, context: ModelContext
    ) throws -> PersistentIdentifier? {
        guard payment.recurrenceType == RecurrenceType.weekly.rawValue,
              ScheduledPaymentDateCalculator.parseWeekdays(payment.selectedWeekdays).count > 1,
              let lastPaid = payment.lastPaidDate else { return nil }
        let calendar = Calendar.current
        let schedule = payment.occurrenceSchedule
        let maxBack = 7 * max(1, payment.recurrenceInterval)
        var previous: Date?
        for back in 1...maxBack {
            guard let candidate = calendar.date(byAdding: .day, value: -back, to: day) else { break }
            if ScheduledDraftOccurrenceLogic.isOccurrence(candidate, before: day, schedule: schedule, calendar: calendar) {
                previous = calendar.startOfDay(for: candidate)
                break
            }
        }
        guard let previous, !payment.isDateSkipped(previous),
              calendar.startOfDay(for: lastPaid) >= previous,
              let claimStart = calendar.date(byAdding: .day, value: -1, to: previous) else { return nil }

        let paymentIDString = payment.id.uuidString
        var descriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { tx in
                tx.scheduledPaymentID == paymentIDString && tx.date >= claimStart && tx.date < windowEnd
            },
            sortBy: [SortDescriptor(\.date)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first?.persistentModelID
    }

    /// Evalúa el estado del grupo/membresía de un pago planificado de grupo (fetch concreto + do/catch).
    /// La decisión (proceder / reintentar / pausar) es pure-logic en `GroupScheduledPaymentGate`.
    static func groupGateDecision(for payment: ScheduledPayment, context: ModelContext) -> GroupScheduledPaymentGate.Decision {
        guard let zone = payment.groupZoneID else { return .proceed }

        let group: SplitGroup?
        do {
            var d = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zone })
            d.fetchLimit = 1
            group = try context.fetch(d).first
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching group for gate: \(error)")
            #endif
            return .retryLater
        }

        let member: SplitMember?
        do {
            // Identidad RESUELTA: con el flag pelado, al recién llegado el gate lo trataba como
            // no-miembro y el borrador del pago programado del grupo no se creaba nunca.
            let resolved = try GroupExpenseService.resolveCurrentUserMember(inZone: zone, context: context)
            // Un `pendingApproval` se pasa como AUSENTE a propósito. El gate solo distingue «existe» de
            // «está activo», y su rama de no-activo es `.pause`, que escribe `payment.isActive = false`:
            // apagar el pago recurrente de alguien a quien el admin todavía no ha contestado, y que nadie
            // vuelve a encender cuando lo aprueban. El comentario del propio gate dice qué quiere pausar
            // —«removido/salido»— y un pendiente no es ninguno de los dos: es el mismo «todavía no se
            // sabe» que `.retryLater` ya cubre.
            //
            // Sin esto, resolver la identidad EMPEORABA justo al usuario que vino a arreglar: antes su
            // member no se resolvía y el gate reintentaba; ahora se resuelve y le apagaría el pago.
            member = (resolved?.isPendingApproval == true) ? nil : resolved
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching member for gate: \(error)")
            #endif
            return .retryLater
        }

        return GroupScheduledPaymentGate.decide(
            groupExists: group != nil,
            isArchived: group?.isArchived ?? false,
            isHidden: group?.isHiddenForAll ?? false,
            memberExists: member != nil,
            memberIsActive: member?.isActive ?? false
        )
    }

    /// La cuenta del borrador (tarjeta con varias divisas, entrega 3, decisión D10): la de la tarjeta del pago en la divisa
    /// del pago (`AccountCardLogic.route`). Hoy el editor estampa la divisa de la cuenta, así que es la misma cuenta; cuenta
    /// cuando la cuenta del pago se vinculó después como principal o línea de una tarjeta. Un gasto de grupo recurrente
    /// conserva la suya (su divisa es la del grupo). Sin divisa o si el fetch falla, la cuenta del pago.
    static func draftAccount(for payment: ScheduledPayment, context: ModelContext) -> Account? {
        let currency = payment.currencyCode
        guard let account = payment.account, !payment.isGroupPayment, !currency.isEmpty else { return payment.account }
        do {
            let all = try context.fetch(FetchDescriptor<Account>())
            // Sin cuenta de la tarjeta en esa divisa (p. ej. la línea del pago se archivó), la del pago: saltar a la principal
            // cambiaría la divisa del borrador sin convertir (review del 2026-10-18).
            guard let route = AccountCardLogic.route(
                chosenID: account.shortcutID, currencyCode: currency, nodes: all.map { AccountLineNode($0) }),
                  !route.isFallback
            else { return account }
            return all.first { $0.shortcutID == route.accountID } ?? account
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error: fetch de cuentas para la tarjeta: \(error)")
            #endif
            return account
        }
    }

    /// Create an InboxDraft from a ScheduledPayment
    private static func createDraft(from payment: ScheduledPayment, context: ModelContext) -> InboxDraft {
        // Determine source type: gasto de grupo recurrente > suscripción > recurrente normal.
        let sourceType: DraftSourceType
        if payment.isGroupPayment {
            sourceType = .groupScheduledExpense
        } else if payment.paymentCategory == PaymentCategory.subscription.rawValue {
            sourceType = .subscription
        } else {
            sourceType = .scheduledPayment
        }

        // Amount with sign (negative for expenses, positive for income)
        let signedAmount: Double
        if payment.transactionType == TransactionType.income.rawValue {
            signedAmount = abs(payment.amount)
        } else {
            signedAmount = -abs(payment.amount)
        }

        // CSV-mirror SSOT: resolver + TagResolver para evitar lazy hydration race.
        let draftTags = TagResolver.fetchOrEmpty(
            ids: payment.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: context,
            errorContext: "ScheduledPaymentDraftService/createDraft"
        )
        let draft = InboxDraft(
            note: payment.name,
            amount: signedAmount,
            date: payment.nextDueDate,
            account: draftAccount(for: payment, context: context),
            subcategory: payment.subcategory,
            tags: draftTags,
            sourceType: sourceType,
            rawText: nil,
            evidence: payment.note,
            confidenceAmount: 1.0,
            confidenceDate: 1.0,
            confidenceMerchant: 1.0,
            confidenceSubcategory: payment.subcategory != nil ? 1.0 : nil,
            needsUserInput: payment.isGroupPayment
                ? []
                : (payment.subcategory == nil ? [DraftInputRequirement.subcategory] : []),
            status: .pending
        )

        // Link to the source payment
        draft.sourceScheduledPaymentID = payment.id.uuidString

        // Gasto de grupo recurrente: zona para el routing/fetch rápido en el Inbox.
        // La config de split (participantes/modo/valores) NO se snapshotea aquí — se lee del
        // ScheduledPayment vía sourceScheduledPaymentID al abrir el form de grupo (SSOT).
        if payment.isGroupPayment {
            draft.splitGroupZoneID = payment.groupZoneID
        }

        return draft
    }

    // MARK: - Draft Recreation (Unskip)

    /// Recreate a draft when user unskips a date that is today or in the past.
    /// Only creates if no pending/approved draft already exists for this payment in that month.
    static func recreateDraftIfNeeded(for payment: ScheduledPayment, date: Date, context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let targetDate = calendar.startOfDay(for: date)

        // Only recreate for dates that are today or past
        guard targetDate <= today else { return }

        // Don't duplicate if pending/approved draft exists for this date
        guard !hasExistingDraft(for: payment, on: date, context: context) else { return }

        // Check no approved draft exists for this payment in the same month
        let paymentID = payment.id.uuidString
        guard let monthInterval = calendar.dateInterval(of: .month, for: date) else { return }
        let monthStart = monthInterval.start
        let monthEnd = monthInterval.end

        do {
            let predicate = #Predicate<InboxDraft> { draft in
                draft.sourceScheduledPaymentID == paymentID &&
                (draft.statusRaw == "approved" || draft.statusRaw == "pending")
            }
            let descriptor = FetchDescriptor<InboxDraft>(predicate: predicate)
            let existingDrafts = try context.fetch(descriptor)

            // Check if any existing draft falls within the same month
            for draft in existingDrafts where !isLearnedMark(draft) {
                let draftDate = draft.date ?? draft.createdAt
                if draftDate >= monthStart && draftDate < monthEnd {
                    return // Already has a draft for this month
                }
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error checking existing drafts for unskip: \(error)")
            #endif
            return
        }

        // Create draft with the specific unskipped date (not payment.nextDueDate)
        let draft = createDraft(from: payment, context: context)
        draft.date = targetDate
        context.insert(draft)
    }

    // MARK: - Next Due Date Calculation

    /// Advance the payment's nextDueDate to the next occurrence
    static func advanceToNextDueDate(payment: ScheduledPayment) {
        guard payment.isRecurring else {
            // One-time payment: deactivate instead of advancing
            payment.isActive = false
            return
        }

        let calendar = Calendar.current
        guard let recurrenceType = RecurrenceType(rawValue: payment.recurrenceType) else {
            return
        }

        let interval = payment.recurrenceInterval

        switch recurrenceType {
        case .daily:
            if let nextDate = calendar.date(byAdding: .day, value: interval, to: payment.nextDueDate) {
                payment.nextDueDate = nextDate
            }

        case .weekly:
            // Con varios días elegidos (lunes y jueves), al siguiente día elegido: sumando semanas enteras solo vencía el
            // primero (lote nocturno A de 2.3.1). Con uno solo, semanas enteras, como siempre.
            if let nextDay = ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
                after: payment.nextDueDate, selectedWeekdays: payment.selectedWeekdays, interval: interval,
                calendar: calendar) {
                payment.nextDueDate = nextDay
            } else if let nextDate = calendar.date(byAdding: .weekOfYear, value: interval, to: payment.nextDueDate) {
                payment.nextDueDate = nextDate
            }

        case .monthly:
            // For monthly, keep the same day of month
            if let nextDate = calendar.date(byAdding: .month, value: interval, to: payment.nextDueDate) {
                // Adjust if the day doesn't exist in the target month
                let targetDay = payment.dayOfMonth ?? calendar.component(.day, from: payment.nextDueDate)
                let maxDay = calendar.range(of: .day, in: .month, for: nextDate)?.count ?? 28
                let adjustedDay = min(targetDay, maxDay)

                var components = calendar.dateComponents([.year, .month], from: nextDate)
                components.day = adjustedDay
                if let adjustedDate = calendar.date(from: components) {
                    payment.nextDueDate = adjustedDate
                } else {
                    payment.nextDueDate = nextDate
                }
            }

        case .yearly:
            // Sumar un año deja el 29 de febrero en el 28 y, sin volver a la fecha del pago, se quedaba en el 28 para
            // siempre (lote P1): se reancla en el día del pago, acotado al largo del mes.
            if let nextDate = calendar.date(byAdding: .year, value: interval, to: payment.nextDueDate) {
                let targetDay = payment.yearlyDay ?? calendar.component(.day, from: payment.nextDueDate)
                payment.nextDueDate = ScheduledPaymentDateCalculator.yearlyDate(
                    year: calendar.component(.year, from: nextDate),
                    month: calendar.component(.month, from: nextDate),
                    day: targetDay,
                    calendar: calendar
                ) ?? nextDate
            }
        }

        // Check if we've passed the end date
        if let endDate = payment.endDate, payment.nextDueDate > endDate {
            payment.isActive = false
        }
    }

    // MARK: - Advance Payment (create draft early)

    /// Create a draft for the next occurrence with today's date (advance payment).
    /// Returns the created draft, or nil if a pending draft already exists.
    @discardableResult
    static func createAdvancedDraft(from payment: ScheduledPayment, context: ModelContext) -> InboxDraft? {
        // Guard: don't create if a pending draft already exists for this payment
        let paymentID = payment.id.uuidString
        do {
            let predicate = #Predicate<InboxDraft> { draft in
                draft.sourceScheduledPaymentID == paymentID &&
                draft.statusRaw == "pending"
            }
            var descriptor = FetchDescriptor<InboxDraft>(predicate: predicate)
            descriptor.fetchLimit = 1
            let existing = try context.fetch(descriptor)
            if !existing.isEmpty { return nil }
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error checking existing drafts for advance: \(error)")
            #endif
            return nil
        }

        // Create draft with today's date
        let draft = createDraft(from: payment, context: context)
        draft.date = Calendar.current.startOfDay(for: Date.now)
        // Para que el barrido de copias no lo tome por copia de la ocurrencia de hoy si ya está pagada (card YAL-380).
        draft.originReasonKey = PagoYaRegistradoLogic.marcaDeAdelanto
        context.insert(draft)

        // Do NOT advance nextDueDate / set lastPaidDate here: same contract as
        // processDuePayments. The advance happens exactly once when the draft is
        // approved (handleDraftApproved). Advancing here too would double-advance
        // and skip an occurrence for an early-paid payment.
        return draft
    }

    /// Un borrador para UNA fecha concreta del pago, con esa fecha («Ya lo pagué → Apuntarlo ahora» y «Pagar ahora»,
    /// UX 2.2 · L10-9/L10-11). Lo inserta sin guardar: lo guarda quien lo apruebe. Como `createAdvancedDraft`, no
    /// avanza la próxima fecha: eso lo hace la aprobación (`handleDraftApproved`), una sola vez.
    static func createDraftForOccurrence(from payment: ScheduledPayment, date: Date, context: ModelContext) -> InboxDraft {
        let draft = createDraft(from: payment, context: context)
        draft.date = Calendar.current.startOfDay(for: date)
        context.insert(draft)
        return draft
    }

    // MARK: - Post-Approval Update

    /// Called after a draft from a scheduled payment is approved
    /// Updates lastPaidDate and advances nextDueDate
    static func handleDraftApproved(draft: InboxDraft, context: ModelContext) {
        guard let paymentIDString = draft.sourceScheduledPaymentID,
              let paymentUUID = UUID(uuidString: paymentIDString) else { return }

        // Fetch the specific scheduled payment by ID
        let predicate = #Predicate<ScheduledPayment> { payment in
            payment.id == paymentUUID
        }
        var descriptor = FetchDescriptor<ScheduledPayment>(predicate: predicate)
        descriptor.fetchLimit = 1

        let payment: ScheduledPayment
        do {
            guard let found = try context.fetch(descriptor).first else { return }
            payment = found
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: Error fetching payment for approval: \(error)")
            #endif
            return
        }

        // Paid date (use draft's date for retroactive approvals) + advance to next due date. Antes de enlazar la
        // transacción: la propia no cuenta como «otra que ya cubre la ocurrencia».
        recordPaidOccurrence(of: draft, on: payment, context: context)

        // Link approved transaction to this scheduled payment
        draft.approvedTransaction?.scheduledPaymentID = payment.id.uuidString

        // Re-plan de las summaries agendadas (la aprobación cambia el conteo de hoy y
        // la próxima ocurrencia).
        ScheduledPaymentNotificationService.shared.requestSummaryReplan()
    }

    /// Marca pagada la ocurrencia del borrador aprobado y avanza la próxima fecha, salvo que el borrador sea de una
    /// ocurrencia que la próxima fecha ya dejó atrás sin cubrirla (se rechazó, la app pasó de largo y volvió a
    /// pendientes desde Archivados): avanzar ahí se comería la ocurrencia siguiente. Una ocurrencia cuenta como
    /// cubierta si está saltada o tiene OTRA transacción enlazada (la ventana de `hasLinkedTransaction`). La fecha
    /// de pago nunca retrocede. Llamar ANTES de enlazar la transacción del borrador.
    private static func recordPaidOccurrence(of draft: InboxDraft, on payment: ScheduledPayment, context: ModelContext) {
        let paidDate = draft.date ?? Date.now
        // Un pago que absorbió un cargo lleva la fecha del banco: la ocurrencia es la de antes de unir (YAL-705 en los de
        // grupo, YAL-748 en los personales).
        let occurrenceDate = draft.scheduledOccurrenceDate
        let advances = ScheduledDraftOccurrenceLogic.approvalAdvancesPointer(
            draftDate: occurrenceDate, schedule: payment.occurrenceSchedule,
            isAccountedFor: { day in
                payment.isDateSkipped(day) || hasLinkedTransaction(for: payment, on: day, context: context)
            }
        )
        let previousPaidDate = payment.lastPaidDate
        let resolvedOccurrence = payment.nextDueDate
        payment.lastPaidDate = max(previousPaidDate ?? paidDate, paidDate)
        if advances {
            advanceToNextDueDate(payment: payment)
        }
        // También sin avanzar: un atrasado que absorbió un cargo del día de la próxima fecha la daría por pagada (YAL-705).
        if let lastPaid = payment.lastPaidDate {
            payment.lastPaidDate = paidDateBelowNextDue(
                lastPaid, previous: previousPaidDate, resolved: advances ? resolvedOccurrence : occurrenceDate,
                nextDue: payment.nextDueDate)
        }
    }

    /// La fecha de pago tras avanzar no puede quedar en la nueva próxima fecha ni después: el arranque siguiente
    /// (`processDuePayments`, «ya pagado ese día o después») la saltaría sin dejar pendiente. Pasa con un pago de varios
    /// días: el lunes aprobado con la fecha del viernes avanza al jueves y el jueves se perdía (revisor con checklist,
    /// lote nocturno A). Entonces queda la ocurrencia resuelta, como hace asociar cuando no avanza; nunca por debajo de la
    /// fecha de pago anterior.
    nonisolated static func paidDateBelowNextDue(
        _ lastPaid: Date, previous: Date?, resolved: Date, nextDue: Date, calendar: Calendar = .current
    ) -> Date {
        let nextDueDay = calendar.startOfDay(for: nextDue)
        guard calendar.startOfDay(for: lastPaid) >= nextDueDay else { return lastPaid }
        let floor = max(previous ?? resolved, resolved)
        return calendar.startOfDay(for: floor) < nextDueDay ? floor : lastPaid
    }

    /// Cierra el ciclo tras crear el SplitExpense desde un draft `.groupScheduledExpense`
    /// (F4): marca el pago pagado, avanza la fecha, vincula `scheduledPaymentID` en la TX real
    /// bridgeada (dedup cross-device D1) y borra el draft. Llamado desde el `onExpenseCreated`
    /// del form. A diferencia de `handleDraftApproved`, el resultado es un SplitExpense (+ TX
    /// bridgeadas), no una `approvedTransaction` en el draft.
    static func handleGroupScheduledExpenseApproved(draft: InboxDraft, expenseID: String, context: ModelContext) {
        // Antes de borrarlo: las claves del borrador y de los cargos que absorbió.
        let keys = DraftService.draftKeys([draft])
        if let paymentIDString = draft.sourceScheduledPaymentID,
           let paymentUUID = UUID(uuidString: paymentIDString) {
            var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == paymentUUID })
            descriptor.fetchLimit = 1
            do {
                if let payment = try context.fetch(descriptor).first {
                    recordPaidOccurrence(of: draft, on: payment, context: context)
                }
            } catch {
                #if DEBUG
                print("ScheduledPaymentDraftService: error fetching payment for group approval: \(error)")
                #endif
            }

            // Vincular scheduledPaymentID en la TX real (no sistema) para el dedup cross-device.
            let realDescriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == expenseID && $0.account?.isSystemAccount == false }
            )
            do {
                if let realTx = try context.fetch(realDescriptor).first {
                    realTx.scheduledPaymentID = paymentIDString
                }
            } catch {
                #if DEBUG
                print("ScheduledPaymentDraftService: error linking scheduledPaymentID: \(error)")
                #endif
            }
        }

        if !keepAsLearnedMark(draft) { context.delete(draft) }
        do {
            try context.save()
            DraftService.shared.closeAlertsOfResolvedDraft(keys: keys)
        } catch {
            #if DEBUG
            print("ScheduledPaymentDraftService: error saving after group scheduled approval: \(error)")
            #endif
        }

        // Re-plan de las summaries agendadas (misma razón que handleDraftApproved).
        ScheduledPaymentNotificationService.shared.requestSummaryReplan()
    }

    /// La marca de `keepAsLearnedMark`: no es una ocurrencia con borrador, así que no tapa ninguna (el pago hecho lo dice su
    /// transacción, `hasLinkedTransaction`).
    private static func isLearnedMark(_ draft: InboxDraft) -> Bool {
        draft.sourceType == .groupScheduledExpense && draft.status == .approved
    }

    /// El borrador de un gasto de grupo se borra al aprobarlo, y con él se iría lo aprendido: qué comercio cobra ese gasto y
    /// por cuánto (YAL-705). Si absorbió un cargo, se queda como marca aprobada, igual que el de un pago personal: sin
    /// cuenta cacheada no sale en Archivados, sin zona no entra en la baja de un grupo, y no cuenta como pago hecho
    /// (`ScheduledPaymentPaidStatusHelper`; el pago lo dice su transacción). Devuelve si se quedó.
    private static func keepAsLearnedMark(_ draft: InboxDraft) -> Bool {
        guard case .record(let record) = InboxJoinRecord.read(draft.joinRecordRaw), record.holderIsPlanned else { return false }
        draft.status = .approved
        draft.cachedAccountName = nil
        draft.account = nil
        draft.splitGroupZoneID = nil
        draft.updatedAt = Date.now
        return true
    }
}
