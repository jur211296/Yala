//
//  DraftService.swift
//  Yala
//
//  Service for managing InboxDraft operations (create, approve, reject, delete).
//  Fase C.1: Arquitectura - Services para ModelContext
//

import Foundation
import OSLog
import SwiftData
import SwiftUI
import WidgetKit

// MARK: - DraftService Implementation

/// Service for managing InboxDraft operations
@MainActor
@Observable
final class DraftService {

    // MARK: - Singleton

    static let shared = DraftService()

    // MARK: - Properties

    private var modelContext: ModelContext?

    // MARK: - Init

    private init() {}

    // MARK: - Context Injection

    /// Sets the model context (call this from views that use the service)
    func setContext(_ context: ModelContext?) {
        self.modelContext = context
    }

    // MARK: - Private Helpers

    private func requireContext() throws -> ModelContext {
        guard let context = modelContext else {
            throw DraftServiceError.noContext
        }
        return context
    }

    /// Caches display values on a draft for when relationships are deleted
    private func cacheDisplayValues(_ draft: InboxDraft) {
        Self.cacheArchiveDisplayValues(draft)
    }

    /// Lo mismo, para quien archiva un borrador fuera del servicio (el barrido de `processDuePayments`): sin estos
    /// valores un rechazado no sale en Archivados (`InboxDraft.isShownInArchive`) y no se puede devolver.
    static func cacheArchiveDisplayValues(_ draft: InboxDraft) {
        if let account = draft.account {
            draft.cachedAccountName = account.name
            draft.cachedCurrencyCode = account.currencyCode
        }
        if let subcategory = draft.subcategory {
            draft.cachedSubcategoryName = subcategory.name
            draft.cachedCategoryColorHex = subcategory.safeCategory.colorHex
            draft.cachedSubcategoryIcon = subcategory.iconName ?? subcategory.safeCategory.iconName
        }
    }

    /// Updates needsUserInput array based on draft state
    private func updateNeedsUserInput(_ draft: InboxDraft) {
        var needs: [String] = []
        if draft.account == nil { needs.append("account") }
        if draft.subcategory == nil { needs.append("subcategory") }
        if draft.amount == nil { needs.append("amount") }
        draft.needsUserInput = needs
    }

    // MARK: - Create Operations

    func createDraft(_ draft: InboxDraft) throws {
        let context = try requireContext()
        // Modo Nube I2: born-cloud identity capture (gateado DARK; no-op en producción hoy).
        SyncIdentityService.captureIfEnabled(draft)
        context.insert(draft)
        try context.save()
    }

    func createDrafts(_ drafts: [InboxDraft]) throws {
        let context = try requireContext()
        for draft in drafts {
            // Modo Nube I2: born-cloud identity capture (gateado DARK; no-op en producción hoy).
            SyncIdentityService.captureIfEnabled(draft)
            context.insert(draft)
        }
        try context.save()
    }

    // MARK: - Inbox Row Pruning (crash iOS 27)

    /// Borra un `InboxDraft` PODANDO PRIMERO su fila del `InboxViewModel` (si la bandeja está
    /// montada). Obligatorio en TODO borrado de draft de los flujos de grupo (aprobar/finalizar/
    /// convertir): `InboxDraftRowView` observa el @Model y re-renderiza al invalidarse aunque esté
    /// cubierto por un sheet → SIGTRAP de SwiftData en iOS 27 si la fila sigue montada. El prune es
    /// síncrono (mismo hilo MainActor) y no-op si el Inbox no está abierto. Ver
    /// `InboxRowPruneCoordinator`. El path personal genérico (`status = .approved`, sin borrar) NO
    /// lo necesita — su @Model nunca se invalida.
    private func deleteInboxDraftPruningRow(_ draft: InboxDraft, in context: ModelContext) {
        InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
        context.delete(draft)
    }

    // MARK: - Marca de aprobación de una liquidación

    /// **La marca de que el borrador de una liquidación ya se aprobó** (ticket
    /// `settlement-approval-leaves-no-trace-so-a-rebridge-asks-again`). La transacción real no lleva `splitSettlementID`
    /// (D7), así que sin esto el re-puente de la liquidación —convergencia, retome— no veía
    /// el pago ya registrado y volvía a preguntar: aprobado dos veces, el banco lo cuenta doble.
    ///
    /// La marca es un borrador APROBADO de la liquidación enlazado a su transacción, el mecanismo del camino personal,
    /// que viaja por el espejo sin campos nuevos. **Es un registro NUEVO, no el pendiente que se aprueba:** ese nació con
    /// la pata virtual, y un receptor tardío que importó la virtual lo importó con ella; su borrado llegaría después y se
    /// llevaría la marca. El nuevo nace en el mismo guardado que la transacción real y corre su suerte: si un receptor se
    /// lleva la real, se lleva la marca, y volver a preguntar es lo correcto. `GroupSettlementDraftResolutionLogic` es
    /// quien la lee.
    private func insertSettlementApprovalMark(
        for draft: InboxDraft, transaction: TransactionItem, in context: ModelContext
    ) {
        let mark = InboxDraft(
            note: draft.note,
            amount: draft.amount,
            date: draft.effectiveDate,
            account: draft.account,
            subcategory: draft.subcategory,
            sourceType: .groupSettlement,
            confidenceAmount: draft.confidenceAmount,
            confidenceDate: draft.confidenceDate,
            confidenceMerchant: draft.confidenceMerchant,
            confidenceSubcategory: draft.confidenceSubcategory,
            needsUserInput: [],
            status: .approved,
            splitGroupZoneID: draft.splitGroupZoneID,
            splitSettlementID: draft.splitSettlementID,
            originReasonKey: draft.originReasonKey,
            originActorName: draft.originActorName,
            originGroupName: draft.originGroupName,
            optInPersonalOnly: draft.optInPersonalOnly
        )
        mark.approvedTransaction = transaction
        cacheDisplayValues(mark)
        context.insert(mark)
    }

    // MARK: - Aviso de importe cambiado tras aprobar

    /// **«Ajustar» del aviso de importe cambiado** (ticket `settlement-amount-edited-after-approval-leaves-the-bank-stale`):
    /// pone la transacción real en el importe nuevo, y la marca de aprobación con ella, para que el re-puente no vuelva a
    /// avisar de la misma corrección. Es un AJUSTE, no una suma: aplicarlo dos veces (dos avisos de dos dispositivos) deja
    /// el mismo importe. Retira todos los avisos de esa liquidación en el mismo guardado.
    ///
    /// La transacción se resuelve por la marca (`GroupTransactionBridge.amountChangeTarget`), nunca por el aviso, y tiene
    /// que seguir en la divisa de la liquidación: si la persona cambió la divisa de la cuenta, el importe del aviso ya no
    /// significa lo mismo. La transacción sigue siendo independiente (D7): sin `splitSettlementID`, solo cambia porque la
    /// persona lo aceptó aquí.
    private func applySettlementAmountChange(_ notice: InboxDraft, context: ModelContext) throws -> TransactionItem {
        guard let amount = notice.amount else { throw DraftServiceError.missingAmount }
        guard let target = try GroupTransactionBridge.amountChangeTarget(
            settlementID: notice.splitSettlementID, in: context),
              let settlementUUID = notice.splitSettlementID.flatMap(UUID.init(uuidString:)) else {
            throw DraftServiceError.settlementAmountChangeTransactionGone
        }
        var settlementDescriptor = FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == settlementUUID })
        settlementDescriptor.fetchLimit = 1
        guard let settlement = try context.fetch(settlementDescriptor).first,
              target.transaction.currencyCode == settlement.currencyCode else {
            throw DraftServiceError.settlementAmountChangeTransactionGone
        }
        let transaction = target.transaction

        if transaction.amount != amount {
            transaction.amount = amount
            transaction.recalculatePreferredCurrency(context: context)
        }
        if target.mark.amount != amount {
            target.mark.amount = amount
            target.mark.updatedAt = Date.now
        }

        let settlementID = notice.splitSettlementID
        let settlementRaw = DraftSourceType.groupSettlement.rawValue
        let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == settlementRaw && $0.splitSettlementID == settlementID }))
        for other in siblings where other.isSettlementAmountChangeNotice
            && other.persistentModelID != notice.persistentModelID {
            deleteInboxDraftPruningRow(other, in: context)
        }
        deleteInboxDraftPruningRow(notice, in: context)
        try context.save()

        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        return transaction
    }

    /// **Aprobar una liquidación ya aprobada no crea otra transacción.** Un borrador pendiente puede convivir con la marca:
    /// otro dispositivo lo creó antes de que la marca le llegara por el espejo, o lo creó una versión anterior de la app.
    /// Si hay marca de la misma liquidación, se rechaza con un error que se lo dice a la persona, y el pendiente se queda
    /// para que lo descarte (o lo poda el arranque siguiente, `pruneSettlementDraftsAlreadyResolved`); no se borra aquí
    /// porque la hoja que lo muestra sigue montada.
    ///
    /// **Basta el estado, no la transacción enlazada:** CloudKit puede traer la marca antes que su transacción, y en esa
    /// ventana la relación está a `nil`; exigirla creaba justo la segunda transacción que esto evita. Es el mismo criterio
    /// que el re-puente (`GroupSettlementDraftResolutionLogic`). Si la persona borró la transacción, se re-aprueba desde la
    /// marca en Archivados, que al tocarla vuelve a pendiente.
    private func ensureSettlementNotAlreadyApproved(_ draft: InboxDraft, in context: ModelContext) throws {
        guard let settlementID = draft.splitSettlementID else { return }
        let approvedRaw = DraftStatus.approved.rawValue
        var descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitSettlementID == settlementID && $0.statusRaw == approvedRaw }
        )
        descriptor.fetchLimit = 1
        // **O una pata en cuenta real ya enlazada a la liquidación** (2026-12-14, ticket
        // `dormant-convergence-request-from-a-groups-only-wipe`). El pago registrado desde el formulario (Caso C con cuenta)
        // no deja marca de aprobación: deja su transacción real con `splitSettlementID`. Un borrador pendiente de la misma
        // liquidación —el que crea un re-puente antes de que esa transacción baje por el espejo, tras restaurar— la
        // registraría otra vez. Una pata de cuenta de sistema no cuenta: es la virtual de «Grupos».
        let approved = try !context.fetch(descriptor).isEmpty
        let registeredInAnAccount = try !approved && context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID == settlementID }))
            .contains { $0.account.map { !$0.isSystemAccount } ?? false }
        guard approved || registeredInAnAccount else { return }
        Logger(subsystem: "com.yala", category: "GroupBridge").notice(
            "groupSettlement draft for an already registered settlement; no second transaction"
        )
        throw DraftServiceError.groupSettlementAlreadyRegistered
    }

    // MARK: - Convert to Group Expense

    /// Cierra el ciclo tras convertir un draft PERSONAL de gasto en un `SplitExpense` de grupo.
    /// El form (`GroupExpenseFormView`) ya creó el gasto + la contraparte personal vía el bridge
    /// Caso A (`GroupExpenseService.createExpense`), e invoca esto desde su `onExpenseCreated`.
    /// A diferencia de `handleGroupScheduledExpenseApproved`, NO hay `ScheduledPayment` que
    /// avanzar: solo se borra el draft y se refresca. NO invoca `approveDraft` (no crea una
    /// `TransactionItem` personal — el gasto ya vive en el grupo).
    func handleDraftConvertedToGroupExpense(_ draft: InboxDraft, context: ModelContext) {
        // Antes de borrar: leer un `@Model` borrado aborta.
        let keys = Self.draftKeys([draft])
        do {
            deleteInboxDraftPruningRow(draft, in: context)
            try context.save()
            closeAlertsOfResolvedDraft(keys: keys)
            SessionState.shared.incrementDataVersion()
            WidgetDataCache.updateCache(context: context)
        } catch {
            #if DEBUG
            print("DraftService: Error convirtiendo draft a gasto de grupo: \(error)")
            #endif
        }
    }

    // MARK: - Approve Operations

    /// - Parameter splitLines: Grupos B (card 5): tu parte de un gasto de grupo partida en líneas desde la hoja de la
    ///   Bandeja. Solo con más de una línea o una recarga: una sola línea de gasto es lo de siempre y la hoja la aprueba
    ///   como tal, con esa categoría en `draft.subcategory`.
    func approveDraft(
        _ draft: InboxDraft,
        currencyConverter: CurrencyConverter,
        splitLines: [GroupSplitLinesRecipe.Line]? = nil
    ) throws -> TransactionItem {
        // Con el gasto elegido en la Bandeja, aprobarlo por otro camino («Apuntarlo ahora») también lo une.
        if let gasto = Self.gastoApuntado(de: draft, in: try requireContext()) {
            guard !DraftFutureDateLogic.isFuture(draft.effectiveDate) else { throw DraftServiceError.futureDateNotAllowed }
            return try approveDraftAsRefund(draft, of: gasto, currencyConverter: currencyConverter)
        }
        // Antes de aprobar: el borrador se borra al aprobarlo, y leer un `@Model` borrado aborta.
        let createsAnOwnRecord = Self.approvalCreatesAnOwnRecord(draft)
        let keys = Self.draftKeys([draft])
        let transaction = try approveDraftCore(draft, currencyConverter: currencyConverter, splitLines: splitLines)
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: true)
        // Telemetría del usuario nuevo (card 4b7h): el primer gasto o ingreso propio, si no era de prueba.
        if createsAnOwnRecord { NewUserMetrics.created(.firstExpense) }
        return transaction
    }

    /// Si aprobar este borrador APUNTA un gasto o ingreso de la persona (voz, foto, Apple Pay, Siri, correo, un pago
    /// planificado). Lo que viene de un grupo no: lo apuntó quien añadió el gasto o la liquidación, y aquí solo se clasifica.
    static func approvalCreatesAnOwnRecord(_ draft: InboxDraft) -> Bool {
        !draft.sourceType.isFromGroup && !draft.isSettlementAmountChangeNotice
            && draft.subcategory?.systemRole != .transfer
    }

    private func approveDraftCore(
        _ draft: InboxDraft,
        currencyConverter: CurrencyConverter,
        splitLines: [GroupSplitLinesRecipe.Line]?
    ) throws -> TransactionItem {
        let context = try requireContext()

        // Gasto planificado de grupo: se aprueba SOLO vía GroupExpenseFormView (crea el
        // SplitExpense de grupo). Nunca por este path — crearía una TransactionItem personal
        // y marcaría el pago pagado sin compartir el gasto. Defensa dura: swipe/bulk ya lo
        // excluyen (requiresApprovalForm); esto cubre cualquier otro caller.
        guard draft.sourceType != .groupScheduledExpense else {
            throw DraftServiceError.groupScheduledExpenseRequiresForm
        }

        // Aviso de importe cambiado de una liquidación ya aprobada: aprobarlo es AJUSTAR la transacción que ya existe, nunca
        // crear otra. Va antes que todo lo demás porque el aviso es un `.groupSettlement` con cuenta, importe y subcategoría,
        // y el camino de la liquidación de abajo lo leería como un pago por registrar.
        if draft.isSettlementAmountChangeNotice {
            return try applySettlementAmountChange(draft, context: context)
        }

        // Grupos B: el aviso de que las líneas de tu parte ya no cuadran. Va antes del camino de los punteros
        // `[.subcategory]`, que clasificaría una pata cualquiera sin categoría: aprobarlo es clasificar la pata que lleva
        // la receta y retirar la receta (tu parte queda en una línea).
        if draft.isSplitLinesMismatchNotice {
            if let splitLines {
                return try approveGroupExpenseWithSplitLines(draft, lines: splitLines, context: context)
            }
            return try approveSplitLinesMismatch(draft, context: context)
        }

        // Draft opt-in de settlement (bridge OFF): crea TX manual independiente SIN bridge —
        // el virtual del settlement ya es de signo opuesto al real, compensa sin doble conteo.
        // (Los opt-in de groupExpense NO se bifurcan aquí: caen al path de cuenta de abajo —
        // crea la TX real Y reconcilia el virtual vía el bridge (+lent, sin doble conteo
        // B6-25). El flag opt-in no altera ese flujo, así que comparten función.)
        if draft.optInPersonalOnly, draft.sourceType == .groupSettlement {
            return try approveGroupSettlementOptInPersonalDraft(draft, currencyConverter: currencyConverter, context: context)
        }

        // M6: drafts groupExpense Caso A pendiente cuenta (incluye opt-in personal). Crea TX
        // cuenta real con splitExpenseID + invoca el bridge → regenera/reconcilia la TX virtual.
        // Detección: groupExpense + targetTransactionID==nil + needsUserInput contains "account".
        if draft.sourceType == .groupExpense,
           draft.targetTransactionID == nil,
           draft.needsUserInput.contains(DraftInputRequirement.account) {
            return try approveGroupExpenseAccountDraft(
                draft, currencyConverter: currencyConverter, splitLines: splitLines, context: context)
        }

        // Grupos B (card 5): pagó otro y partiste tu parte en la Bandeja. La pata que el puente conserva toma la receta.
        if draft.sourceType == .groupExpense, let splitLines {
            return try approveGroupExpenseWithSplitLines(draft, lines: splitLines, context: context)
        }

        // Drafts groupExpense apuntan a una TX virtual con subcategory=nil creada por
        // GroupTransactionBridge. Aprobar = asignar subcat a la TX existente, no crear una nueva.
        if draft.sourceType == .groupExpense, let subcategory = draft.subcategory,
           let splitID = draft.splitExpenseID {
            let descriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == splitID && $0.subcategory == nil }
            )
            if let targetTx = try context.fetch(descriptor).first {
                // Dos dispositivos puentearon el mismo gasto y tu parte está repetida: se concilia antes de clasificar, para
                // que gane la pata que lleve etiquetas o categoría y no la que se clasificó hace un instante.
                if let kept = try reconcileRepeatedShare(
                    splitID: splitID, approving: draft, subcategory: subcategory, context: context) {
                    cacheDisplayValues(draft)
                    deleteInboxDraftPruningRow(draft, in: context)
                    try context.save()
                    SessionState.shared.incrementDataVersion()
                    WidgetDataCache.updateCache(context: context)
                    return kept
                }
                targetTx.subcategory = subcategory
                targetTx.category = subcategory.safeCategory
                cacheDisplayValues(draft)
                deleteInboxDraftPruningRow(draft, in: context)
                try context.save()
                SessionState.shared.incrementDataVersion()
                return targetTx
            }
            // Target con subcategory==nil ausente: o el gasto ya se clasificó en otro device (y
            // sincronizó), o el expense se borró remotamente. NO caer al path genérico de abajo
            // — insertaría una TransactionItem nueva SIN splitExpenseID (fantasma duplicada, ya
            // que account/amount/subcategory no-nil pasarían los guard let). Resolver según
            // exista CUALQUIER TX para este splitExpenseID.
            let logger = Logger(subsystem: "com.yala", category: "GroupBridge")
            let anyTxDescriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == splitID }
            )
            // Caso A puede tener 2 TX con el mismo splitExpenseID (la real en cuenta del usuario
            // + la virtual "Préstamo a grupos" en cuenta sistema). Preferir la real para el
            // retorno idempotente; .first como fallback determinista si solo hubiera virtuales.
            let candidateTxs = try context.fetch(anyTxDescriptor)
            let existingTx = candidateTxs.first { $0.account?.isSystemAccount == false } ?? candidateTxs.first

            if case .discardRedundant = GroupDraftFinalizationLogic.resolveMissingPointerTarget(
                existsAnyTxForSplitID: existingTx != nil
            ), let existingTx {
                // Idempotente: el draft era redundante (la TX ya existía, clasificada en otro device). Es un éxito: la
                // hoja se cierra en el acto, como con cualquier aprobación.
                cacheDisplayValues(draft)
                deleteInboxDraftPruningRow(draft, in: context)
                try context.save()
                SessionState.shared.incrementDataVersion()
                logger.error(
                    "groupExpense draft for splitExpenseID=\(splitID, privacy: .public) already classified elsewhere; discarded redundant draft."
                )
                return existingTx
            }
            // No existe ninguna TX → el expense desapareció. **El borrador NO se borra aquí** (card ouka): la hoja que
            // lo muestra sigue montada y pinta su alerta leyendo el `@Model` —el SIGTRAP de `InboxRowPruneCoordinator`—.
            // Lo retira la hoja al cerrarse (`retireGroupExpenseDraftIfTargetGone`), que vuelve a medir.
            logger.error(
                "groupExpense draft target TX missing and no TX exists for splitExpenseID=\(splitID, privacy: .public); the sheet retires it on close."
            )
            throw DraftServiceError.groupExpenseTargetMissing
        }

        // A0-Bridge V2.0 (D7): drafts groupSettlement crean TX nueva en cuenta real
        // (subcat sistema "Liquidación enviada/recibida" ya asignada por el bridge).
        // La TX queda como TX MANUAL INDEPENDIENTE — NO setear splitSettlementID/splitGroupZoneID.
        // Razón: el bridge hace delete+recreate sobre TX con splitSettlementID al editar el
        // settlement. Mantener esos campos haría que una edición posterior del settlement
        // borre la TX manual del user (ej: transferiste vía Yape, después editas el monto del
        // settlement → tu TX en Yape desaparece). La TX virtual (lado bridge) sigue ligada
        // al settlement y se regenera correctamente.
        // Lo que sí queda ligado a la liquidación es la MARCA de aprobación (`insertSettlementApprovalMark`):
        // sin ella, un re-puente posterior volvía a preguntar por un pago ya registrado.
        if draft.sourceType == .groupSettlement, let account = draft.account,
           let amount = draft.amount, let subcategory = draft.subcategory {
            try ensureSettlementNotAlreadyApproved(draft, in: context)
            let preferredCode = CurrencyDefaults.currentPreferred
            // `convertChecked` y no `convert`: lo que sigue PERSISTE el monto convertido, y
            // `convert` tira la calidad de la tasa.
            let outcome = currencyConverter.convertChecked(
                Decimal(amount),
                from: account.currencyCode,
                to: preferredCode,
                on: draft.effectiveDate,
                context: context
            )
            let amountInPreferred = outcome.amount

            let exchangeRate: Double = abs(amount) > 0.0001
                ? (amountInPreferred as NSDecimalNumber).doubleValue / amount
                : 1.0

            let tx = TransactionItem(
                date: draft.effectiveDate,
                amount: amount,
                currencyCode: account.currencyCode
            )
            tx.note = draft.note.isEmpty ? nil : draft.note
            AltaDeMovimiento.insertar(
                tx, cuenta: account, categoria: subcategory.safeCategory, subcategoria: subcategory, en: context)
            tx.exchangeRate = abs(exchangeRate)
            tx.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
            tx.preferredCurrencyCode = preferredCode
            tx.isExchangeRateProvisional = !outcome.quality.isExact
            // D7: NO setear tx.splitSettlementID ni tx.splitGroupZoneID — TX queda manual independiente.

            insertSettlementApprovalMark(for: draft, transaction: tx, in: context)
            deleteInboxDraftPruningRow(draft, in: context)
            try context.save()

            SessionState.shared.incrementDataVersion()
            WidgetDataCache.updateCache(context: context)
            return tx
        }

        // Validate: block future dates. Por DÍA, no por instante: la foto y la voz fijan la fecha a las 12:00, y un
        // registro de hoy era «futuro» hasta el mediodía (`DraftFutureDateLogic`).
        guard !DraftFutureDateLogic.isFuture(draft.effectiveDate) else {
            throw DraftServiceError.futureDateNotAllowed
        }

        guard let account = draft.account else {
            throw DraftServiceError.missingAccount
        }
        guard let amount = draft.amount else {
            throw DraftServiceError.missingAmount
        }
        guard let subcategory = draft.subcategory else {
            throw DraftServiceError.missingSubcategory
        }

        // Marcado como transferencia entre cuentas (YAL-362): crea el par, no un gasto o ingreso con la categoría de
        // transferencia. Sin la cuenta de enfrente en este teléfono no se guarda: la pide su editor.
        if subcategory.systemRole == .transfer {
            guard let counterparty = transferCounterparty(of: draft) else {
                throw DraftServiceError.transferCounterpartyMissing
            }
            let transaction = try insertTransferApproval(
                draft, counterparty: counterparty, partner: nil, currencyConverter: currencyConverter, context: context)
            try context.save()
            finishTransferApproval(approvedCount: 1, context: context)
            return transaction
        }

        // Calculate amount in preferred currency for charts/statistics
        let preferredCode = CurrencyDefaults.currentPreferred
        let outcome = currencyConverter.convertChecked(
            Decimal(amount),
            from: account.currencyCode,
            to: preferredCode,
            on: draft.effectiveDate,
            context: context
        )
        let amountInPreferred = outcome.amount

        let exchangeRate: Double
        if abs(amount) > 0.0001 {
            exchangeRate = (amountInPreferred as NSDecimalNumber).doubleValue / amount
        } else {
            exchangeRate = 1.0
        }

        // Create TransactionItem
        let transaction = TransactionItem(
            date: draft.effectiveDate,
            amount: amount,
            currencyCode: account.currencyCode
        )
        transaction.note = draft.note.isEmpty ? nil : draft.note
        AltaDeMovimiento.insertar(
            transaction, cuenta: account, categoria: subcategory.safeCategory, subcategoria: subcategory, en: context)
        // Read draft tags via CSV mirror — evita perder tags si la M2M del draft
        // está lazy nil tras CloudKit sync (mismo bug que motivó el CSV mirror).
        if let draftTagIDs = draft.resolvedTagIDs(scheduleBackfill: true), !draftTagIDs.isEmpty {
            do {
                let resolved = try TagResolver.fetch(ids: draftTagIDs, in: context)
                AltaDeMovimiento.etiquetar(transaction, con: resolved, en: context)
            } catch {
                #if DEBUG
                print("DraftService: approveDraft tag fetch error: \(error)")
                #endif
            }
        }
        transaction.exchangeRate = abs(exchangeRate)
        transaction.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
        transaction.preferredCurrencyCode = preferredCode
        transaction.isExchangeRateProvisional = !outcome.quality.isExact
        // La compra en cuotas que mandó la conciliación (YAL-742).
        let cuotas = CuotasDelBorrador.de(draft)
        if let cuotas { CompraEnCuotasService.escribir(cuotas, en: transaction) }

        // Cache display values BEFORE changing status
        cacheDisplayValues(draft)

        // Update draft status and link to transaction
        draft.status = .approved
        draft.approvedTransaction = transaction
        draft.updatedAt = Date.now

        // Update merchant memory (learn from approved drafts)
        if !draft.note.trimmingCharacters(in: .whitespaces).isEmpty {
            let merchantService = MerchantMemoryService(modelContext: context)
            merchantService.updateMemory(
                merchantRaw: draft.note,
                subcategory: subcategory,
                wasCorrection: false,
                source: draft.sourceType
            )
        }

        // Update scheduled payment if this draft came from one
        ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: context)

        try context.save()
        if cuotas != nil { CompraEnCuotasService.trasGuardar([transaction], context: context) }

        // Count approved draft toward transaction total (for review prompt)
        let txCount = UserDefaults.standard.integer(forKey: "transactionsSavedCount") + 1
        UserDefaults.standard.set(txCount, forKey: "transactionsSavedCount")

        if ReviewPromptService.shouldPrompt(transactionCount: txCount) {
            RouterEntryGate.shared.submit(.requestAppStoreReview)
        }

        // Check milestone upgrade for Free users
        if !FeatureGateService.shared.isProUser,
           ProUpsellService.shared.shouldShowMilestone(transactionCount: txCount),
           let milestone = ProUpsellService.shared.nextMilestone(for: txCount) {
            // El one-shot lo quema MilestoneUpgradeSheet.onAppear (ver
            // NewTransactionViewModel — mismo racional anti-pérdida).
            RouterEntryGate.shared.submit(.presentMilestoneUpgrade(milestone))
        }

        // Update widgets
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()

        // Check budget alerts
        Task {
            await BudgetAlertService.shared.checkBudgetsAndNotify()
        }

        return transaction
    }

    func bulkApprove(
        _ drafts: [InboxDraft],
        currencyConverter: CurrencyConverter
    ) throws -> [TransactionItem] {
        try bulkApproveOutcome(drafts, currencyConverter: currencyConverter).transactions
    }

    /// Lo que guardó un lote y lo que dejó en la Bandeja por parecerse a un registro que ya existe.
    struct BulkApproveOutcome {
        let transactions: [TransactionItem]
        /// Borradores personales que se quedaron pendientes por posible duplicado (o porque la comprobación no se pudo
        /// leer: entonces tampoco se guardan, para no contar dos veces el mismo dinero).
        let skippedPossibleDuplicates: [InboxDraft]

        var skippedAsPossibleDuplicate: Int { skippedPossibleDuplicates.count }
    }

    /// Guardar de un toque varios borradores. Los personales pasan por la misma comprobación de duplicado que el
    /// borrador abierto (`InboxDuplicateCheck`), contra lo ya guardado y contra lo que este mismo lote acaba de crear;
    /// los que se parecen se quedan pendientes y el llamador lo dice. Lote 03 de las necesarias 2.3.
    func bulkApproveOutcome(
        _ drafts: [InboxDraft],
        currencyConverter: CurrencyConverter
    ) throws -> BulkApproveOutcome {
        let context = try requireContext()
        // Antes de aprobar: el borrador aprobado se borra, y leer un `@Model` borrado aborta.
        let liveCardKeys = Self.draftKeys(drafts)
        var transactions: [TransactionItem] = []
        var genericApprovedCount = 0
        /// Las compras en cuotas de este lote: sus intereses y su aviso se ponen al día al guardar.
        var comprasEnCuotas: [TransactionItem] = []
        var skippedPossibleDuplicates: [InboxDraft] = []
        var transferApprovedCount = 0
        let preferredCode = CurrencyDefaults.currentPreferred
        // La otra pierna de una transferencia marcada que vino en el mismo lote se guarda DENTRO de esa transferencia, no
        // aparte: se aparta antes de recorrer, así da igual en qué orden lleguen.
        let transferPartners = transferPartnersInBatch(drafts)
        let absorbedPartners = Set(transferPartners.values.map(\.persistentModelID))

        // `.groupScheduledExpense` se excluye: solo se aprueba vía GroupExpenseFormView (crea el
        // SplitExpense). En bulk queda pendiente para finalizar con un tap individual.
        for draft in drafts {
            // Aprobar uno puede retirar a su hermano del mismo gasto de grupo (`reconcileRepeatedShare`): leer un `@Model`
            // borrado aborta en el iPhone.
            guard !draft.isDeleted, draft.modelContext != nil else { continue }
            guard draft.isReadyToApprove && !draft.requiresApprovalForm else { continue }
            // Drafts de grupo → delegar a approveDraft (SSOT del ruteo de grupo). El path
            // genérico de abajo insertaría una TransactionItem NUEVA sin splitExpenseID →
            // doble conteo del gasto + la TX virtual del bridge quedaría sin subcategoría.
            // (Un draft Caso A pendiente-cuenta cae al branch TX-puntero de approveDraft —no
            // al que crea TX real— porque bulkUpdateAccount ya vació needsUserInput.)
            if BulkApproveRoutingLogic.destination(isFromGroup: draft.isFromGroup) == .delegateToIndividual {
                do {
                    transactions.append(try approveDraft(draft, currencyConverter: currencyConverter))
                } catch {
                    #if DEBUG
                    print("DraftService.bulkApprove: group draft delegation failed: \(error)")
                    #endif
                    // Card ouka: el gasto ya no está. Aquí no hay hoja montada, así que se retira en el acto (antes lo
                    // hacía `approveDraft`, que ahora deja esa retirada a quien tiene la hoja).
                    if case DraftServiceError.groupExpenseTargetMissing = error {
                        retireStaleGroupExpenseDraftWithoutSheet(draft)
                    }
                    // Resiliente: el draft queda pendiente para finalizar individual; sigue el resto.
                }
                continue
            }

            // La otra pierna de una transferencia de este lote: la guarda esa transferencia.
            guard !absorbedPartners.contains(draft.persistentModelID) else { continue }

            // Skip drafts with future dates (solo path genérico personal). Por día, como `approveDraft`.
            guard !DraftFutureDateLogic.isFuture(draft.effectiveDate) else { continue }

            guard let account = draft.account,
                  !account.isArchived,
                  let amount = draft.amount,
                  let subcategory = draft.subcategory else { continue }

            // Posible duplicado: se queda en la Bandeja. La lectura incluye lo que este lote ya insertó, así que dos
            // borradores del mismo pago en el mismo lote guardan uno solo.
            do {
                if try InboxDuplicateCheck.findDuplicate(
                    amount: amount,
                    date: draft.effectiveDate,
                    account: account,
                    fromSource: draft.sourceType,
                    in: context
                ) != nil {
                    skippedPossibleDuplicates.append(draft)
                    continue
                }
            } catch {
                #if DEBUG
                print("DraftService.bulkApprove: Error checking duplicates: \(error)")
                #endif
                skippedPossibleDuplicates.append(draft)
                continue
            }

            // Marcado como transferencia: el par de Nuevo registro. Sin la cuenta de enfrente se queda pendiente (se abre
            // con un toque), y si la otra pierna ya está guardada, también: guardarla de nuevo la contaría dos veces.
            if subcategory.systemRole == .transfer {
                guard let counterparty = transferCounterparty(of: draft) else { continue }
                let partner = transferPartners[draft.persistentModelID]
                if partner == nil {
                    do {
                        if let facts = TransferLegFacts(draft),
                           try transferCounterLegDuplicate(for: facts, counterparty: counterparty) != nil {
                            skippedPossibleDuplicates.append(draft)
                            continue
                        }
                    } catch {
                        #if DEBUG
                        print("DraftService.bulkApprove: Error checking the transfer's other leg: \(error)")
                        #endif
                        skippedPossibleDuplicates.append(draft)
                        continue
                    }
                }
                do {
                    transactions.append(try insertTransferApproval(
                        draft, counterparty: counterparty, partner: partner, currencyConverter: currencyConverter,
                        context: context))
                    transferApprovedCount += 1
                } catch {
                    #if DEBUG
                    print("DraftService.bulkApprove: transfer draft failed: \(error)")
                    #endif
                }
                continue
            }

            // Calculate amount in preferred currency
            let outcome = currencyConverter.convertChecked(
                Decimal(amount),
                from: account.currencyCode,
                to: preferredCode,
                on: draft.effectiveDate,
                context: context
            )
            let amountInPreferred = outcome.amount

            let exchangeRate: Double
            if abs(amount) > 0.0001 {
                exchangeRate = (amountInPreferred as NSDecimalNumber).doubleValue / amount
            } else {
                exchangeRate = 1.0
            }

            let transaction = TransactionItem(
                date: draft.effectiveDate,
                amount: amount,
                currencyCode: account.currencyCode
            )
            transaction.note = draft.note.isEmpty ? nil : draft.note
            AltaDeMovimiento.insertar(
                transaction, cuenta: account, categoria: subcategory.safeCategory, subcategoria: subcategory, en: context)
            // Read draft tags via CSV mirror — evita perder tags si la M2M del draft
            // está lazy nil tras CloudKit sync.
            if let draftTagIDs = draft.resolvedTagIDs(scheduleBackfill: true), !draftTagIDs.isEmpty {
                do {
                    let resolved = try TagResolver.fetch(ids: draftTagIDs, in: context)
                    AltaDeMovimiento.etiquetar(transaction, con: resolved, en: context)
                } catch {
                    #if DEBUG
                    print("DraftService: approveDraft tag fetch error: \(error)")
                    #endif
                }
            }
            transaction.exchangeRate = abs(exchangeRate)
            transaction.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
            transaction.preferredCurrencyCode = preferredCode
            transaction.isExchangeRateProvisional = !outcome.quality.isExact
            if let cuotas = CuotasDelBorrador.de(draft) {
                CompraEnCuotasService.escribir(cuotas, en: transaction)
                comprasEnCuotas.append(transaction)
            }

            // Cache display values
            cacheDisplayValues(draft)

            // Update draft
            draft.status = .approved
            draft.approvedTransaction = transaction
            draft.updatedAt = Date.now

            // Update scheduled payment
            ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: context)

            // Update merchant memory (learn from approved drafts)
            if !draft.note.trimmingCharacters(in: .whitespaces).isEmpty {
                let merchantService = MerchantMemoryService(modelContext: context)
                merchantService.updateMemory(
                    merchantRaw: draft.note,
                    subcategory: subcategory,
                    wasCorrection: false,
                    source: draft.sourceType
                )
            }

            transactions.append(transaction)
            genericApprovedCount += 1
        }

        try context.save()
        CompraEnCuotasService.trasGuardar(comprasEnCuotas, context: context)

        // Count approved drafts toward transaction total — SOLO los personales inline.
        // Los drafts de grupo delegados a approveDraft NO cuentan (sus branches de grupo no
        // tocan el counter ni el review prompt), consistente con el flujo individual.
        if genericApprovedCount > 0 {
            let txCount = UserDefaults.standard.integer(forKey: "transactionsSavedCount") + genericApprovedCount
            UserDefaults.standard.set(txCount, forKey: "transactionsSavedCount")

            if ReviewPromptService.shouldPrompt(transactionCount: txCount) {
                RouterEntryGate.shared.submit(.requestAppStoreReview)
            }
            // Telemetría del usuario nuevo (card 4b7h): el primer gasto o ingreso propio. Los de grupo que este lote
            // delega a `approveDraft` no cuentan, igual que allí.
            NewUserMetrics.created(.firstExpense)
        }
        if transferApprovedCount > 0 {
            let txCount = UserDefaults.standard.integer(forKey: "transactionsSavedCount") + transferApprovedCount
            UserDefaults.standard.set(txCount, forKey: "transactionsSavedCount")
            MetricsService.used(.transferencia)
        }

        // Update widgets
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()

        // Check budget alerts
        Task {
            await BudgetAlertService.shared.checkBudgetsAndNotify()
        }

        clearNoticesOfResolvedDrafts()
        closeLiveCards(ofResolvedAmong: liveCardKeys, approved: true, context: context)
        return BulkApproveOutcome(transactions: transactions, skippedPossibleDuplicates: skippedPossibleDuplicates)
    }

    // MARK: - Convertir en transferencia (YAL-362)

    /// La cuenta de enfrente de un borrador marcado como transferencia, si este teléfono la tiene apuntada y sigue
    /// disponible (no archivada ni de sistema). `nil` también si el borrador no es una transferencia.
    func transferCounterparty(of draft: InboxDraft) -> Account? {
        guard let context = modelContext else { return nil }
        return Self.transferCounterparty(of: draft, in: context)
    }

    /// Lo mismo con un contexto dado (la fila de la Bandeja, que no pasa por el servicio).
    static func transferCounterparty(of draft: InboxDraft, in context: ModelContext) -> Account? {
        guard draft.subcategory?.systemRole == .transfer,
              let id = BandejaTransferenciaMarca.contraparte(clave: ClaveBorrador.de(draft.createdAt)) else { return nil }
        var descriptor = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.shortcutID == id })
        descriptor.fetchLimit = 1
        do {
            guard let account = try context.fetch(descriptor).first,
                  !account.isArchived, !account.isSystemAccount else { return nil }
            return account
        } catch {
            #if DEBUG
            print("DraftService: Error: fetch de la cuenta de enfrente de una transferencia: \(error)")
            #endif
            return nil
        }
    }

    /// Guarda un borrador como transferencia entre su cuenta y `counterparty`, con el par que crea Nuevo registro
    /// (`TransferPairFactory`). El borrador queda aprobado con SU pata (la salida si es un cargo, la entrada si es un
    /// abono); `partner`, la otra pierna que también llegó a la Bandeja, queda aprobada con la otra pata, así que no se
    /// guarda dos veces. Lo usan el editor del borrador (que antes escribe cuenta, importe y fecha en el borrador),
    /// deslizar y «Guardar los listos» (por `approveDraft` / `bulkApproveOutcome`).
    @discardableResult
    func approveDraftAsTransfer(
        _ draft: InboxDraft,
        counterparty: Account,
        partner: InboxDraft? = nil,
        currencyConverter: CurrencyConverter
    ) throws -> TransactionItem {
        let context = try requireContext()
        let keys = Self.draftKeys([draft, partner].compactMap { $0 })
        let transaction = try insertTransferApproval(
            draft, counterparty: counterparty, partner: partner, currencyConverter: currencyConverter, context: context)
        try context.save()
        finishTransferApproval(approvedCount: 1, context: context)
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: true)
        return transaction
    }

    /// Crea el par y aprueba el borrador (y la otra pierna) sin guardar. Lanza antes de tocar nada si falta algo.
    private func insertTransferApproval(
        _ draft: InboxDraft,
        counterparty: Account,
        partner: InboxDraft?,
        currencyConverter: CurrencyConverter,
        context: ModelContext
    ) throws -> TransactionItem {
        guard !DraftFutureDateLogic.isFuture(draft.effectiveDate) else { throw DraftServiceError.futureDateNotAllowed }
        guard let account = draft.account else { throw DraftServiceError.missingAccount }
        guard let amount = draft.amount, abs(amount) > 0 else { throw DraftServiceError.missingAmount }
        guard counterparty.shortcutID != account.shortcutID else { throw DraftServiceError.transferSameAccount }

        let isOutflow = BandejaATransferenciaLogic.borradorEsSalida(importe: amount)
        let source = isOutflow ? account : counterparty
        let destination = isOutflow ? counterparty : account
        let sameCurrency = source.currencyCode.uppercased() == destination.currencyCode.uppercased()
        let date = draft.effectiveDate

        // Con monedas distintas, la otra cifra: la de la otra pierna si llegó, o la tasa del día.
        let partnerAmount = partner?.amount
        var converted: Double?
        if !sameCurrency, partnerAmount == nil {
            let from = account.currencyCode
            let to = counterparty.currencyCode
            let outcome = currencyConverter.convertChecked(Decimal(abs(amount)), from: from, to: to, on: date, context: context)
            converted = (outcome.amount as NSDecimalNumber).doubleValue
        }
        guard let amounts = BandejaATransferenciaLogic.importes(
            detectado: amount, borradorEsSalida: isOutflow, mismaMoneda: sameCurrency,
            otraPierna: partnerAmount, convertido: converted) else {
            throw DraftServiceError.missingAmount
        }

        var tags: [Tag] = []
        if let tagIDs = draft.resolvedTagIDs(scheduleBackfill: true), !tagIDs.isEmpty {
            do {
                tags = try TagResolver.fetch(ids: tagIDs, in: context)
            } catch {
                #if DEBUG
                print("DraftService: approveDraftAsTransfer tag fetch error: \(error)")
                #endif
            }
        }

        let legs = try TransferPairFactory.legs(
            source: source, destination: destination, amount: amounts.origen, destinationAmount: amounts.destino,
            date: date, converter: currencyConverter, context: context)
        let pair = TransferPairFactory.insertNewPair(
            legs, source: source, destination: destination, date: date, note: draft.note, tags: tags, context: context)
        let ownLeg = isOutflow ? pair.out : pair.in
        let otherLeg = isOutflow ? pair.in : pair.out

        approveAsTransferLeg(draft, leg: ownLeg)
        if let partner, partner.status == .pending, partner.persistentModelID != draft.persistentModelID {
            approveAsTransferLeg(partner, leg: otherLeg)
            BandejaTransferenciaMarca.retirar(clave: ClaveBorrador.de(partner.createdAt))
        }
        ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: context)
        BandejaTransferenciaMarca.retirar(clave: ClaveBorrador.de(draft.createdAt))
        return ownLeg
    }

    /// El borrador pasa a aprobado con su pata, como cualquier guardado: con la subcategoría de transferencia (la que
    /// enseña en Archivados) y sin grupo. La memoria de comercios no aprende nada: una transferencia no es un comercio.
    private func approveAsTransferLeg(_ draft: InboxDraft, leg: TransactionItem) {
        draft.subcategory = leg.subcategory
        draft.chosenGroupID = nil
        cacheDisplayValues(draft)
        draft.status = .approved
        draft.approvedTransaction = leg
        draft.updatedAt = Date.now
    }

    /// Lo de después de guardar, como el camino de siempre: la cuenta para la reseña, los widgets y el aviso de datos
    /// nuevos. Sin alertas de presupuesto: una transferencia no gasta.
    private func finishTransferApproval(approvedCount: Int, context: ModelContext) {
        let txCount = UserDefaults.standard.integer(forKey: "transactionsSavedCount") + approvedCount
        UserDefaults.standard.set(txCount, forKey: "transactionsSavedCount")
        if ReviewPromptService.shouldPrompt(transactionCount: txCount) {
            RouterEntryGate.shared.submit(.requestAppStoreReview)
        }
        MetricsService.used(.transferencia)
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    /// Un movimiento de la Bandeja visto como pata de una transferencia: lo que la otra pierna tiene que casar.
    struct TransferLegFacts {
        let account: Account
        /// Con signo, como en el borrador: negativo sale, positivo entra.
        let amount: Double
        let date: Date
        let note: String

        init(account: Account, amount: Double, date: Date, note: String) {
            self.account = account
            self.amount = amount
            self.date = date
            self.note = note
        }

        init?(_ draft: InboxDraft) {
            guard let account = draft.account, let amount = draft.amount, amount != 0 else { return nil }
            self.init(account: account, amount: amount, date: draft.effectiveDate, note: draft.note)
        }

        func pierna(id: Int) -> BandejaATransferenciaLogic.Pierna {
            BandejaATransferenciaLogic.Pierna(
                id: id, dia: BandejaATransferenciaLogic.dia(date), importe: amount,
                moneda: account.currencyCode.uppercased(), cuenta: account.shortcutID.uuidString, nota: note)
        }
    }

    /// La otra pierna de una transferencia entre los borradores PENDIENTES de este teléfono, por la regla de
    /// `BandejaATransferenciaLogic.otraPierna` (única, o ninguna). La pregunta «¿es la otra parte?» la hace el editor; esto
    /// solo la encuentra. Una lectura que falla no encuentra nada: el borrador se guarda solo y la otra pierna, si existe,
    /// sigue pendiente con su aviso de posible duplicado.
    func transferPartner(for leg: TransferLegFacts, of draft: InboxDraft, counterparty: Account) -> InboxDraft? {
        guard let context = modelContext else { return nil }
        let pending = DraftStatus.pending.rawValue
        do {
            let candidates = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.statusRaw == pending
            }))
            return Self.transferPartner(for: leg, of: draft, counterparty: counterparty, among: candidates)
        } catch {
            #if DEBUG
            print("DraftService: Error: fetch de pendientes para la otra pierna de una transferencia: \(error)")
            #endif
            return nil
        }
    }

    /// Lo mismo sobre una lista ya leída (el lote). Fuera quedan el propio borrador, lo que no está pendiente, lo de un grupo
    /// y otra transferencia marcada.
    private static func transferPartner(
        for leg: TransferLegFacts, of draft: InboxDraft, counterparty: Account, among drafts: [InboxDraft]
    ) -> InboxDraft? {
        var byID: [Int: InboxDraft] = [:]
        var legs: [BandejaATransferenciaLogic.Pierna] = []
        for (index, other) in drafts.enumerated()
        where other.persistentModelID != draft.persistentModelID && other.status == .pending && !other.isFromGroup
            && other.subcategory?.systemRole != .transfer {
            guard let facts = TransferLegFacts(other) else { continue }
            byID[index] = other
            legs.append(facts.pierna(id: index))
        }
        guard let id = BandejaATransferenciaLogic.otraPierna(
            de: leg.pierna(id: -1), cuentaDeEnfrente: counterparty.shortcutID.uuidString, entre: legs) else {
            return nil
        }
        return byID[id]
    }

    /// Para el lote: cada transferencia marcada con su otra pierna, si vino en el mismo lote. Una pierna no se reparte entre
    /// dos transferencias: la segunda que la reclama se queda sin ella.
    private func transferPartnersInBatch(_ drafts: [InboxDraft]) -> [PersistentIdentifier: InboxDraft] {
        var result: [PersistentIdentifier: InboxDraft] = [:]
        var taken = Set<PersistentIdentifier>()
        for draft in drafts where draft.status == .pending && !draft.isFromGroup
            && draft.subcategory?.systemRole == .transfer {
            guard let facts = TransferLegFacts(draft),
                  let counterparty = transferCounterparty(of: draft),
                  let partner = Self.transferPartner(for: facts, of: draft, counterparty: counterparty, among: drafts),
                  !taken.contains(partner.persistentModelID) else { continue }
            taken.insert(partner.persistentModelID)
            result[draft.persistentModelID] = partner
        }
        return result
    }

    /// La pata de enfrente ya guardada (el mismo movimiento en la otra cuenta, del día anterior al siguiente): con la
    /// misma moneda, el criterio de siempre de la Bandeja (`InboxDuplicateCheck`) sobre el importe con el signo opuesto.
    /// Con monedas distintas no se busca: el importe del otro lado no se conoce sin la otra pierna.
    func transferCounterLegDuplicate(for leg: TransferLegFacts, counterparty: Account) throws -> TransactionItem? {
        guard let context = modelContext,
              leg.account.currencyCode.uppercased() == counterparty.currencyCode.uppercased() else { return nil }
        return try InboxDuplicateCheck.findDuplicate(amount: -leg.amount, date: leg.date, account: counterparty, in: context)
    }

    /// La marca de transferencia de un borrador que se guarda sin aprobar: la subcategoría de transferencia de su lado
    /// (salida o entrada) y, en este teléfono, la cuenta de enfrente. Sin `asTransfer` quita la cuenta apuntada; la
    /// subcategoría la pone quien llama.
    func setTransferMark(on draft: InboxDraft, asTransfer: Bool, counterparty: Account?, isOutflow: Bool) throws {
        let key = ClaveBorrador.de(draft.createdAt)
        guard asTransfer else {
            BandejaTransferenciaMarca.retirar(clave: key)
            return
        }
        let context = try requireContext()
        draft.subcategory = isOutflow
            ? try TransferCategoryResolver.outflow(context: context)
            : try TransferCategoryResolver.inflow(context: context)
        draft.chosenGroupID = nil
        if let counterparty {
            BandejaTransferenciaMarca.apuntar(clave: key, contraparte: counterparty.shortcutID)
        } else {
            BandejaTransferenciaMarca.retirar(clave: key)
        }
    }

    // MARK: - Devolución de un gasto (propuesta E, pieza 7)

    /// Guarda el ingreso de la Bandeja como devolución de `gasto`, en la cuenta donde llegó y con la categoría del gasto.
    /// El ingreso, su unión y el borrador van en un solo guardado: o queda todo, o nada. El editor escribe antes nota,
    /// monto, fecha, cuenta y etiquetas en el borrador.
    @discardableResult
    func approveDraftAsRefund(
        _ draft: InboxDraft, of gasto: TransactionItem, currencyConverter: CurrencyConverter
    ) throws -> TransactionItem {
        let context = try requireContext()
        // Antes de tocar nada: el gasto pudo borrarse o cambiar en otro teléfono con el editor abierto.
        guard !gasto.isDeleted, gasto.modelContext != nil,
              DevolucionesService.puedeRecibirDevoluciones(gasto, context: context) else {
            throw DevolucionesService.Fallo.noEsUnGasto
        }
        guard let account = draft.account else { throw DraftServiceError.missingAccount }
        guard let amount = draft.amount, amount > 0 else { throw DraftServiceError.missingAmount }

        let preferredCode = CurrencyDefaults.currentPreferred
        let outcome = currencyConverter.convertChecked(
            Decimal(amount), from: account.currencyCode, to: preferredCode, on: draft.effectiveDate, context: context)
        let inPreferred = (outcome.amount as NSDecimalNumber).doubleValue
        let transaction = TransactionItem(date: draft.effectiveDate, amount: amount, currencyCode: account.currencyCode)
        transaction.note = draft.note.isEmpty ? nil : draft.note
        transaction.exchangeRate = abs(inPreferred / amount)
        transaction.amountInPreferredCurrency = inPreferred
        transaction.preferredCurrencyCode = preferredCode
        transaction.isExchangeRateProvisional = !outcome.quality.isExact

        var tags: [Tag] = []
        if let tagIDs = draft.resolvedTagIDs(scheduleBackfill: true), !tagIDs.isEmpty {
            do {
                tags = try TagResolver.fetch(ids: tagIDs, in: context)
            } catch {
                #if DEBUG
                print("DraftService: approveDraftAsRefund tag fetch error: \(error)")
                #endif
            }
        }

        let keys = Self.draftKeys([draft])
        do {
            AltaDeMovimiento.insertar(
                transaction, cuenta: account, categoria: gasto.category, subcategoria: gasto.subcategory,
                etiquetas: tags, en: context)
            try DevolucionesService.unir(transaction, con: gasto, context: context)
            // El gasto sigue apuntado: si la persona borra el registro y reabre este ingreso, vuelve con él.
            Self.apuntarGasto(gasto, en: draft)
            draft.chosenGroupID = nil
            draft.status = .approved
            draft.approvedTransaction = transaction
            draft.updatedAt = Date.now
            // La memoria de comercios no aprende nada: quien devuelve no es un comercio de esa categoría.
            cacheDisplayValues(draft)
            draft.cachedSubcategoryName = DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: gasto))
            draft.cachedCategoryColorHex = Color.incomeAmountLightHex
            draft.cachedSubcategoryIcon = "arrow.uturn.backward"
            ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: context)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        NewUserMetrics.created(.firstExpense)
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: true)
        return transaction
    }

    // MARK: - Reject Operations

    func rejectDraft(_ draft: InboxDraft) throws {
        // A0-Bridge: los punteros `.groupExpense` no se rechazan desde Inbox: solo se eliminan desde el
        // grupo. Los de liquidación sí (`blocksInboxDismissal`), y el re-puente respeta el rechazo.
        if draft.sourceType.blocksInboxDismissal {
            throw DraftServiceError.cannotRejectGroupDraft
        }

        let context = try requireContext()

        // Pago programado (personal, suscripción o de grupo): rechazar = saltar la ocurrencia que retiene, o
        // `processDuePayments` lo recrea en el arranque siguiente. Antes de cambiar el estado: solo un pendiente
        // retiene una ocurrencia.
        let skipped = dismissScheduledOccurrence(of: draft, in: context, keepsTheOccurrenceDate: true)

        // Cache values for display in archived list
        cacheDisplayValues(draft)

        draft.status = .rejected
        draft.updatedAt = Date.now

        try context.save()
        let keys = Self.draftKeys([draft])
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: false)
        if skipped { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    func bulkReject(_ drafts: [InboxDraft]) throws {
        let context = try requireContext()
        let liveCardKeys = Self.draftKeys(drafts)

        var skipped = false
        for draft in drafts {
            // A0-Bridge: skip de los que no se pueden descartar (silent skip en bulk).
            if draft.sourceType.blocksInboxDismissal { continue }
            if dismissScheduledOccurrence(of: draft, in: context, keepsTheOccurrenceDate: true) { skipped = true }
            cacheDisplayValues(draft)
            draft.status = .rejected
            draft.updatedAt = Date.now
        }

        try context.save()
        clearNoticesOfResolvedDrafts()
        closeLiveCards(ofResolvedAmong: liveCardKeys, approved: false, context: context)
        if skipped { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    // MARK: - Delete Operations

    func deleteDraft(_ draft: InboxDraft) throws {
        // A0-Bridge: los punteros `.groupExpense` no se eliminan desde Inbox: solo al borrar el gasto
        // origen en el grupo. Los de liquidación sí (`blocksInboxDismissal`).
        // El aviso de importe cambiado tampoco: se resuelve ajustando o dejándolo (rechazar). Borrado, el siguiente
        // re-puente volvería a preguntar por la misma corrección.
        if draft.sourceType.blocksInboxDismissal || draft.isLiveSettlementApprovalMark
            || draft.isSettlementAmountChangeNotice {
            throw DraftServiceError.cannotDeleteGroupDraft
        }
        let context = try requireContext()
        let skipped = dismissScheduledOccurrence(of: draft, in: context)
        let keys = Self.draftKeys([draft])
        // Poda la fila ANTES de borrar: desde el editor («Eliminar para siempre», lote 4) la fila sigue montada bajo la
        // hoja, y leía el `InboxDraft` borrado al volver a pintarse (crash de TestFlight 2.2 (2), card f8rj).
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: false)
        if skipped { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    func bulkDelete(_ drafts: [InboxDraft]) throws {
        let context = try requireContext()
        // Antes de borrar: leer un `@Model` borrado aborta.
        let liveCardKeys = Self.draftKeys(drafts)
        var skipped = false
        for draft in drafts {
            // A0-Bridge: skip de los que no se pueden descartar (silent skip en bulk). La marca viva de una
            // liquidación tampoco: sin ella el siguiente re-puente volvería a preguntar por el pago.
            if draft.sourceType.blocksInboxDismissal || draft.isLiveSettlementApprovalMark
                || draft.isSettlementAmountChangeNotice { continue }
            if dismissScheduledOccurrence(of: draft, in: context) { skipped = true }
            // La hoja de acciones en lote también deja las filas montadas debajo.
            deleteInboxDraftPruningRow(draft, in: context)
        }
        try context.save()
        clearNoticesOfResolvedDrafts()
        closeLiveCards(ofResolvedAmong: liveCardKeys, approved: false, context: context)
        if skipped { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    /// Descartar (rechazar o borrar) el borrador PENDIENTE de un pago programado salta la ocurrencia que retiene
    /// (`ScheduledDraftOccurrenceLogic`): si no, `processDuePayments` la recrea en el arranque siguiente. Vale para
    /// los tres orígenes —pago programado, suscripción y de grupo— y es la misma marca que «Saltar» en
    /// Planificación. Un borrador ya archivado no retiene nada (borrarlo desde Archivados no salta otra
    /// ocurrencia), y el duplicado de una ocurrencia ya pagada tampoco.
    ///
    /// Si otro pendiente retiene ESA misma ocurrencia, no se salta nada y ese pendiente se queda en la Bandeja: descartar
    /// quita solo el borrador descartado (desde el 2026-10-29; antes los archivaba todos). El que llega de otro
    /// dispositivo DESPUÉS del salto lo archiva `processDuePayments`. No hace save (lo hace el caller). Devuelve si saltó
    /// algo, para re-planear los avisos.
    ///
    /// Si la ocurrencia saltada es la próxima fecha y ya venció, la próxima fecha avanza en el acto, igual que hace
    /// `processDuePayments` con una fecha saltada: si esperara al arranque siguiente, «Adelantar» en Planificación
    /// en la misma sesión pagaría la siguiente y `processDuePayments` la volvería a crear (doble pago). Y el
    /// rechazado vuelve a la fecha de su vencimiento (`keepsTheOccurrenceDate`): la x guarda antes la fecha
    /// editada, y una fecha fuera del calendario del pago no diría, al devolverlo, qué ocurrencia era.
    @discardableResult
    private func dismissScheduledOccurrence(
        of draft: InboxDraft, in context: ModelContext, keepsTheOccurrenceDate: Bool = false
    ) -> Bool {
        guard draft.status == .pending,
              ScheduledDraftOccurrenceLogic.holdsAnOccurrence(draft.sourceType),
              let payment = scheduledPayment(of: draft, in: context) else { return false }
        let draftDate = draft.scheduledOccurrenceDate
        let schedule = payment.occurrenceSchedule
        guard let occurrence = ScheduledDraftOccurrenceLogic.occurrenceToSkipOnDismiss(
            draftDate: draftDate, schedule: schedule
        ) else { return false }

        // Otro pendiente que retiene la misma ocurrencia la sigue cubriendo: descartar este no la salta ni toca a ese
        // (ticket `scheduled-payment-identical-drafts-in-the-inbox`). Hasta el 2026-10-29 se archivaban todos, y con
        // los borradores idénticos que deja cada dispositivo, descartar uno se llevaba los demás. La ocurrencia se salta
        // al descartar el último; si la lectura falla, no se salta (el pendiente sigue y nada se recrea encima).
        let paymentID = payment.id.uuidString
        let draftID = draft.persistentModelID
        do {
            let others = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.sourceScheduledPaymentID == paymentID && $0.statusRaw == "pending"
            }))
            let stillHeld = others.contains { other in
                // `status` en memoria además del predicado: en un lote, el anterior ya está rechazado sin guardar. En iOS 27.0
                // el fetch ya lo excluye (medido con el mutante, 2026-10-29); se queda por los runtimes donde no.
                other.persistentModelID != draftID && !other.isDeleted && other.status == .pending
                    && ScheduledDraftOccurrenceLogic.holdsAnOccurrence(other.sourceType)
                    && ScheduledDraftOccurrenceLogic.heldOccurrence(
                        draftDate: other.scheduledOccurrenceDate, schedule: schedule
                    ) == occurrence
            }
            if stillHeld { return false }
        } catch {
            #if DEBUG
            print("DraftService: error fetching the other drafts of a dismissed occurrence: \(error)")
            #endif
            return false
        }
        payment.skipDate(occurrence)

        let today = Calendar.current.startOfDay(for: Date.now)
        if keepsTheOccurrenceDate, occurrence <= today,
           !Calendar.current.isDate(draftDate, inSameDayAs: occurrence) {
            draft.setScheduledOccurrenceDate(occurrence)
        }
        if Calendar.current.isDate(occurrence, inSameDayAs: schedule.nextDueDate), occurrence <= today {
            ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
        }
        return true
    }

    /// El pago programado del borrador, o `nil`.
    private func scheduledPayment(of draft: InboxDraft, in context: ModelContext) -> ScheduledPayment? {
        guard let paymentIDString = draft.sourceScheduledPaymentID,
              let paymentUUID = UUID(uuidString: paymentIDString) else { return nil }
        var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == paymentUUID })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("DraftService: error fetching the scheduled payment of a draft: \(error)")
            #endif
            return nil
        }
    }

    /// «Volver a pendientes» deshace el salto que hizo el descarte: la persona quiere esa ocurrencia. Si la app ya
    /// pasó de largo, aprobarla no vuelve a avanzar la próxima fecha (`ScheduledDraftOccurrenceLogic
    /// .approvalAdvancesPointer`). Devuelve si deshizo algo.
    @discardableResult
    private func restoreScheduledOccurrence(of draft: InboxDraft, in context: ModelContext) -> Bool {
        guard ScheduledDraftOccurrenceLogic.holdsAnOccurrence(draft.sourceType),
              let payment = scheduledPayment(of: draft, in: context),
              let occurrence = ScheduledDraftOccurrenceLogic.occurrenceToRestoreOnReturn(
                draftDate: draft.scheduledOccurrenceDate, schedule: payment.occurrenceSchedule,
                isSkipped: payment.isDateSkipped
              ) else { return false }
        payment.unskipDate(occurrence)
        return true
    }

    // MARK: - Return to Pending

    func returnToPending(_ draft: InboxDraft) throws {
        let context = try requireContext()
        // La marca viva de una liquidación no vuelve a pendientes: aprobarla otra vez sería el mismo pago dos veces.
        guard !draft.isLiveSettlementApprovalMark else { return }

        let restored = draft.status != .pending && restoreScheduledOccurrence(of: draft, in: context)
        draft.status = .pending
        draft.updatedAt = Date.now
        updateNeedsUserInput(draft)

        try context.save()
        if restored { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    func bulkReturnToPending(_ drafts: [InboxDraft]) throws {
        let context = try requireContext()

        // La marca viva de una liquidación se salta (silent skip en bulk), como en `returnToPending`.
        var restored = false
        for draft in drafts where !draft.isLiveSettlementApprovalMark {
            if draft.status != .pending, restoreScheduledOccurrence(of: draft, in: context) { restored = true }
            draft.status = .pending
            draft.updatedAt = Date.now
            updateNeedsUserInput(draft)
        }

        try context.save()
        if restored { ScheduledPaymentNotificationService.shared.requestSummaryReplan() }
    }

    // MARK: - Save (without approve)

    func saveDraft(_ draft: InboxDraft) throws {
        let context = try requireContext()

        draft.updatedAt = Date.now
        updateNeedsUserInput(draft)

        try context.save()
        // Guardarlo editado es interactuar con él: su aviso ya no hace falta, aunque siga pendiente (2.3).
        clearNotices(ofDraftKeys: [ClaveBorrador.de(draft.createdAt)])
    }

    // MARK: - Avisos que se limpian solos (2.3)

    #if DEBUG
    /// Solo pruebas: qué claves van a la limpieza de avisos y al cierre de tarjetas, que en los unit tests no corren.
    @ObservationIgnored var onNoticeKeysForTests: ((Set<String>) -> Void)?
    @ObservationIgnored var onLiveCardKeysForTests: ((Set<String>) -> Void)?
    #endif

    /// Retira los avisos de estos borradores (Centro de Notificaciones y agendados). Best-effort, fuera del guardado.
    private func clearNotices(ofDraftKeys keys: Set<String>) {
        #if DEBUG
        onNoticeKeysForTests?(keys)
        #endif
        guard !SwiftDataConfiguration.isRunningTests else { return }
        Task { await NotificationService.shared.limpiarAvisos(deBorradores: keys) }
    }

    /// Cierra el aviso y la tarjeta de un borrador que se guardó como gasto de grupo, y los de los cargos que absorbió
    /// (YAL-748). Lo mismo que `approveDraft`, para los dos caminos que no pasan por él: el formulario de grupo de un pago
    /// planificado y el de un gasto personal convertido. `keys` sale de `draftKeys`, leído ANTES de borrar.
    func closeAlertsOfResolvedDraft(keys: Set<String>) {
        clearNotices(ofDraftKeys: keys)
        closeLiveCards(ofDraftKeys: keys, approved: true)
    }

    /// Tras un lote: retira los avisos de los borradores que ya no están pendientes. Los que el lote dejó en la Bandeja
    /// (posible duplicado, grupo que no se descarta) conservan el suyo.
    private func clearNoticesOfResolvedDrafts() {
        guard !SwiftDataConfiguration.isRunningTests else { return }
        Task { await AvisosDeBandeja.shared.actualizar(incluyeGenerales: false) }
    }

    // MARK: - Tarjetas de Live Activities (card YAL-631)

    /// Cierra las tarjetas (Apple Pay y correo) de estos borradores resueltos y cancela su respaldo. Best-effort, fuera
    /// del guardado. Guardar editado no las cierra: el gasto sigue pendiente y conserva su tarjeta.
    private func closeLiveCards(ofDraftKeys keys: Set<String>, approved: Bool) {
        #if DEBUG
        onLiveCardKeysForTests?(keys)
        #endif
        guard !SwiftDataConfiguration.isRunningTests else { return }
        LiveActivities24CierreBandeja.cerrar(deBorradores: keys, aprobado: approved)
    }

    /// Tras un lote: solo los que ya no están pendientes. Los que el lote dejó en la Bandeja conservan su tarjeta.
    private func closeLiveCards(ofResolvedAmong keys: Set<String>, approved: Bool, context: ModelContext) {
        guard !keys.isEmpty else { return }
        let pendingRaw = DraftStatus.pending.rawValue
        let descriptor = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.statusRaw == pendingRaw })
        do {
            let pending = Self.draftKeys(try context.fetch(descriptor))
            closeLiveCards(ofDraftKeys: Self.resolvedKeys(keys, stillPending: pending), approved: approved)
        } catch {
            // Sin saber qué sigue pendiente no se cierra nada: una tarjeta de más se va sola a su hora.
            #if DEBUG
            print("DraftService: Error: fetch de pendientes para cerrar tarjetas: \(error)")
            #endif
        }
    }

    /// Las claves (`ClaveBorrador`) de estos borradores y de los que absorbieron al unirse («Es el mismo» o la unión al
    /// llegar): sus tarjetas y avisos nacieron con la clave del absorbido, que ya no existe. Se leen ANTES de aprobar o
    /// borrar.
    static func draftKeys(_ drafts: [InboxDraft]) -> Set<String> {
        drafts.reduce(into: Set<String>()) { keys, draft in
            keys.insert(ClaveBorrador.de(draft.createdAt))
            keys.formUnion(ClavesDeAbsorbidos.de(joinRecordRaw: draft.joinRecordRaw))
        }
    }

    /// De las claves de un lote, las que ya no siguen pendientes.
    static func resolvedKeys(_ keys: Set<String>, stillPending: Set<String>) -> Set<String> {
        keys.subtracting(stillPending)
    }

    // MARK: - Bulk Updates

    func bulkUpdateAccount(_ drafts: [InboxDraft], account: Account) throws {
        let context = try requireContext()

        // El aviso de importe cambiado ajusta una transacción concreta: su cuenta es la de ella y no se cambia en lote.
        for draft in drafts where !draft.isSettlementAmountChangeNotice {
            draft.account = account
            draft.updatedAt = Date.now
            updateNeedsUserInput(draft)
        }

        try context.save()
    }

    func bulkUpdateSubcategory(_ drafts: [InboxDraft], subcategory: Subcategory) throws {
        let context = try requireContext()

        for draft in drafts where !draft.isSettlementAmountChangeNotice {
            draft.subcategory = subcategory
            // Elegir una categoría es soltar el gasto, también en lote.
            if draft.tieneGastoApuntado { Self.apuntarGasto(nil, en: draft) }
            draft.updatedAt = Date.now
            updateNeedsUserInput(draft)
        }

        try context.save()
    }

    // MARK: - Grupos B: aviso de líneas que no cuadran

    /// Deja tu parte en una línea con la categoría elegida: la pata que lleva la receta toma la categoría y pierde la
    /// receta, y el aviso se va. No crea ningún registro: el puente ya dejó tu parte en esa pata al detectar que no cuadraba.
    /// Si la receta ya no está (otro aparato la retiró o la reescribió), el aviso sobra y se retira igual.
    private func approveSplitLinesMismatch(_ draft: InboxDraft, context: ModelContext) throws -> TransactionItem {
        guard let splitID = draft.splitExpenseID else { throw DraftServiceError.groupExpenseTargetMissing }
        let legs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == splitID }))
        let holder = legs.first { tx in
            if case .recipe = GroupSplitLinesRecipe.parse(tx.splitLinesRaw) { return true }
            return false
        }
        guard let target = holder ?? legs.first(where: { $0.account?.isSystemAccount == false }) ?? legs.first else {
            throw DraftServiceError.groupExpenseTargetMissing
        }
        // Solo si la receta sigue sin cuadrar con la parte del aviso: si otro aparato ya la reescribió y cuadra, el aviso
        // sobra y la receta se queda. Y la categoría solo va a una pata que ya es tu parte en una línea: si aquí aún tiene
        // la forma de una recarga (el puente de este aparato no ha pasado), la pasada siguiente la pondría ella.
        if let holder, case let .recipe(lines) = GroupSplitLinesRecipe.parse(holder.splitLinesRaw),
           let noticeAmount = draft.amount,
           GroupSplitLinesRecipe.balance(
               of: lines, share: GroupSplitLinesBridgeLogic.decimal(abs(noticeAmount)),
               currencyCode: holder.currencyCode) != .balanced {
            if let subcategory = draft.subcategory, holder.balanceAdjustmentType == nil {
                holder.subcategory = subcategory
                holder.category = subcategory.safeCategory
            }
            holder.splitLinesRaw = nil
        }
        cacheDisplayValues(draft)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        SessionState.shared.incrementDataVersion()
        return target
    }

    // MARK: - Grupos B: aprobar con «Partir» (card 5)

    /// Pagó otro (o es el aviso de «no cuadra») y partiste tu parte en la hoja: la pata que el puente conserva toma la
    /// receta nueva y el puente, al pasar, crea las demás patas y clasifica la ancla. El borrador se va, y con él los
    /// punteros hermanos que pedían clasificar una parte que ya está clasificada.
    private func approveGroupExpenseWithSplitLines(
        _ draft: InboxDraft, lines: [GroupSplitLinesRecipe.Line], context: ModelContext
    ) throws -> TransactionItem {
        guard let splitID = draft.splitExpenseID,
              let target = try GroupSplitLinesService.target(splitExpenseID: splitID, context: context),
              let holder = target.holder, !holder.isDeleted
        else {
            // Como en el puntero de siempre: la hoja retira el borrador al cerrarse, no aquí (card ouka).
            throw DraftServiceError.groupExpenseTargetMissing
        }
        holder.splitLinesRaw = GroupSplitLinesRecipe.encode(lines)
        try GroupTransactionBridge.shared.withSkippedDraftCleanup {
            try GroupTransactionBridge.shared.bridgeExpense(target.expense, in: target.group, shouldSave: false)
        }
        let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == splitID }))
        for sibling in siblings where sibling.persistentModelID != draft.persistentModelID
            && !sibling.optInPersonalOnly
            && sibling.targetTransactionID == nil
            && sibling.needsUserInput.contains(DraftInputRequirement.subcategory)
            && !sibling.needsUserInput.contains(DraftInputRequirement.account) {
            deleteInboxDraftPruningRow(sibling, in: context)
        }
        cacheDisplayValues(draft)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        return holder
    }

    // MARK: - Tu parte repetida por dos dispositivos (card YAL-123)

    /// Al aprobar el borrador de categoría de un gasto con tu parte repetida en «Grupos», pasa el puente con el borrador
    /// protegido: deja una sola pata (`BridgeBranchLogic.partitionVirtualTxs`) y aquí se retiran los borradores hermanos,
    /// que pedían la categoría de una pata que ya no está. Sin esto, aprobar los dos contaba tu parte dos veces.
    ///
    /// Devuelve la pata que queda, con la categoría elegida, o `nil` si no había nada que conciliar o el puente no pudo
    /// decidir (sin el gasto o su grupo en este teléfono, grupo oculto, partes sin bajar): entonces la aprobación sigue como
    /// siempre y la pata repetida espera a que el puente vuelva a pasar por el gasto (ticket
    /// `repeated-group-share-stays-when-the-group-is-not-on-this-phone`). No guarda: lo hace quien llama.
    private func reconcileRepeatedShare(
        splitID: String, approving draft: InboxDraft, subcategory: Subcategory, context: ModelContext
    ) throws -> TransactionItem? {
        let legs = try classifiableShareLegs(splitID: splitID, in: context).count
        guard legs > 1, let expense = try fetchSplitExpense(splitID, in: context) else { return nil }
        let zoneID = expense.groupZoneID
        guard let group = try context.fetch(FetchDescriptor<SplitGroup>(
                predicate: #Predicate { $0.cloudKitZoneID == zoneID })).first,
              let me = try GroupExpenseService.resolveCurrentUserMember(inZone: zoneID, context: context),
              BridgeBranchLogic.reconcilesRepeatedShare(
                classifiableLegs: legs,
                isPayer: expense.paidByMemberID == me.id.uuidString,
                caseAPath: BridgeBranchLogic.decideCaseAPath(
                    isGroupsOnlySession: !SessionState.shared.hasPrivateSession,
                    effectiveBridgeEnabled: BridgeModeResolver.shared.isBridgeEnabled(for: group, context: context)))
        else { return nil }

        // Si lanza, el borrador se queda para reintentar: aún no se ha escrito nada más.
        try GroupTransactionBridge.shared.withSkippedDraftCleanup {
            try GroupTransactionBridge.shared.bridgeExpense(expense, in: group, shouldSave: false)
        }

        let remaining = try classifiableShareLegs(splitID: splitID, in: context)
        // Siguen repetidas: el puente no llegó a conciliar.
        guard remaining.count <= 1 else { return nil }
        let kept: TransactionItem
        if let share = remaining.first {
            kept = share
            // La que queda puede tener ya categoría (se aprobó antes que llegara la otra): lleva la que se acaba de elegir.
            // Con la receta de líneas, la categoría que tenga la puso el puente desde sus líneas.
            if kept.subcategory == nil || !GroupSplitLinesBridgeLogic.mayCarryRecipe(kept.splitLinesRaw),
               kept.subcategory?.persistentModelID != subcategory.persistentModelID {
                kept.subcategory = subcategory
                kept.category = subcategory.safeCategory
            }
        } else {
            // Tu parte ya no va en «Grupos» (la compensa un registro real, o el gasto te dejó fuera): no hay qué clasificar.
            let legs = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == splitID }))
            guard let other = legs.first(where: { $0.account?.isSystemAccount == false }) ?? legs.first else {
                throw DraftServiceError.groupExpenseTargetMissing
            }
            kept = other
        }
        // También el que el puente acaba de crear si la pata que quedó no tenía categoría.
        let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == splitID }))
        for sibling in siblings where sibling.persistentModelID != draft.persistentModelID && isShareCategoryDraft(sibling) {
            deleteInboxDraftPruningRow(sibling, in: context)
        }
        return kept
    }

    /// ¿Es un borrador que pide la categoría de tu parte en «Grupos»? Se reconoce también con la categoría ya elegida sin
    /// aprobar (`needsUserInput` queda vacío): el puente lo crea con la cuenta de «Grupos», y el que pide una cuenta, no.
    private func isShareCategoryDraft(_ draft: InboxDraft) -> Bool {
        draft.sourceType == .groupExpense && draft.status == .pending
            && !draft.optInPersonalOnly && draft.targetTransactionID == nil
            && !draft.isSplitLinesMismatchNotice
            && !draft.needsUserInput.contains(DraftInputRequirement.account)
            && draft.account?.isSystemAccount == true
    }

    /// Las patas de «Grupos» que pueden ser tu parte de este gasto. Más de una es tu parte repetida.
    private func classifiableShareLegs(splitID: String, in context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == splitID }))
            .filter { tx in
                guard !tx.isDeleted, tx.account?.isSystemAccount == true,
                      !GroupCollectedLegLogic.isCollected(tx.splitLinesRaw) else { return false }
                return BridgeBranchLogic.VirtualTxShape(
                    subcategoryIsNil: tx.subcategory == nil,
                    subcategoryIsSystem: tx.subcategory?.isAnySystem == true,
                    hasUserMetadata: false, date: tx.date, createdAt: tx.createdAt,
                    isDerivedLine: GroupSplitLinesBridgeLogic.isDerivedMarker(tx.splitLinesRaw),
                    carriesRecipe: GroupSplitLinesBridgeLogic.mayCarryRecipe(tx.splitLinesRaw)
                ).isClassifiable
            }
    }

    // MARK: - M6: Approve groupExpense Caso A pendiente cuenta

    /// Crea TX cuenta real con `splitExpenseID` setteado e invoca el bridge para regenerar/
    /// reconciliar la TX virtual. La TX cuenta real recién creada activa el path preserve+update
    /// del bridge (no se duplica). Cubre tanto drafts auto (pending-account) como opt-in personal
    /// (bridge OFF) — el flag `optInPersonalOnly` no altera este flujo: con bridge OFF el bridge
    /// reconcilia el virtual a `+lent` (sin doble conteo B6-25), con bridge ON regenera el par.
    ///
    /// **Orden de operaciones**:
    /// 1. Guard: campos requeridos del draft.
    /// 2. Fetch SplitExpense + SplitGroup origen.
    /// 3. Crear TX cuenta real con todos los fields del expense.
    /// 4. Set bridge.skipDraftCleanup=true (defer reset) para que el bridge no borre el draft activo.
    /// 5. Invocar bridge.bridgeExpense(...) → preserve+update detecta TX recién creada,
    ///    regenera virtual lent.
    /// 6. Cache display + delete draft + save.
    private func approveGroupExpenseAccountDraft(
        _ draft: InboxDraft,
        currencyConverter: CurrencyConverter,
        splitLines: [GroupSplitLinesRecipe.Line]?,
        context: ModelContext
    ) throws -> TransactionItem {
        // 1. Guards.
        guard let account = draft.account else {
            throw DraftServiceError.missingAccount
        }
        guard let amount = draft.amount else {
            throw DraftServiceError.missingAmount
        }
        guard let splitID = draft.splitExpenseID,
              let zoneID = draft.splitGroupZoneID else {
            // Inválido: draft groupExpense sin splitExpenseID/zoneID — no pertenece al M6 path.
            throw DraftServiceError.missingAccount  // reuse error code; UX displays generic message.
        }
        // SwiftData no soporta `$0.id.uuidString == String` con tipos valor — convertir antes.
        guard let splitUUID = UUID(uuidString: splitID) else {
            // splitExpenseID malformado: no se puede resolver SplitExpense origen.
            throw DraftServiceError.missingAccount
        }

        // 2. Fetch SplitExpense + SplitGroup.
        let expenseDescriptor = FetchDescriptor<SplitExpense>(
            predicate: #Predicate { $0.id == splitUUID }
        )
        guard let expense = try context.fetch(expenseDescriptor).first else {
            // Expense origen ya no existe (sync race con remote delete). **El borrador NO se borra aquí** (card ouka,
            // molde de 9o4n): la hoja sigue montada y pinta su alerta leyendo el `@Model`. Lanza su propio error y la
            // hoja lo retira al cerrarse (`retireGroupExpenseDraftIfTargetGone`).
            throw DraftServiceError.groupExpenseTargetMissing
        }
        let groupDescriptor = FetchDescriptor<SplitGroup>(
            predicate: #Predicate { $0.cloudKitZoneID == zoneID }
        )
        guard let group = try context.fetch(groupDescriptor).first else {
            throw DraftServiceError.missingAccount
        }

        // 2-bis. Card 9o4n: el gasto YA tiene su pata real. Pasa cuando conviven dos borradores de cuenta del mismo gasto
        // —el opt-in («Sí, registrar» con el puente apagado) sobrevive a los re-puentes, y encender el puente con
        // «Importar todo el historial» crea otro—: aprobar el segundo dejaba dos movimientos `-total` y el gasto contado
        // dos veces. Mismo criterio que «¿Ya lo apuntaste?» (`linkAllowed`): pata en una cuenta que no es del sistema.
        //
        // **El borrador NO se borra aquí**: la hoja que lo muestra sigue montada y pinta su alerta leyendo el `@Model`
        // (un borrado ahí es el SIGTRAP de `InboxRowPruneCoordinator`), el mismo motivo que en
        // `ensureSettlementNotAlreadyApproved`. Lo retira la hoja al cerrarse (`retireGroupExpenseDraftIfAlreadyRegistered`).
        if try hasRealLeg(splitID: splitID, in: context) {
            Logger(subsystem: "com.yala", category: "GroupBridge").notice(
                "groupExpense account draft for an expense that already has a real leg; no second transaction"
            )
            throw DraftServiceError.groupExpenseAlreadyRegistered
        }

        // 3. Crear TX cuenta real. Currency desde el expense (fuente de verdad del grupo).
        // Enfoque B: si el user asignó subcategoría (sheet "cuenta + categoría"), usarla
        // (override del auto-match). Si no, fallback al auto-match por nombre desde el grupo.
        let realSubcat: Subcategory?
        if let userAssigned = draft.subcategory {
            realSubcat = userAssigned
        } else {
            let matchedSubcat = GroupTransactionBridge.matchSubcategory(name: expense.subcategoryName, context: context)
            realSubcat = (matchedSubcat?.isAnySystem == true) ? nil : matchedSubcat
        }
        let preferredCode = CurrencyDefaults.currentPreferred
        let outcome = currencyConverter.convertChecked(
            Decimal(amount),
            from: expense.currencyCode,
            to: preferredCode,
            on: draft.effectiveDate,
            context: context
        )
        let amountInPreferred = outcome.amount
        let exchangeRate: Double = abs(amount) > 0.0001
            ? (amountInPreferred as NSDecimalNumber).doubleValue / amount
            : 1.0

        let realTx = TransactionItem(
            date: expense.date,
            amount: amount,  // -totalAmount (draft fue creado con -expense.amount).
            currencyCode: expense.currencyCode,
            note: expense.expenseDescription.isEmpty ? nil : expense.expenseDescription,
            category: realSubcat?.safeCategory,
            subcategory: realSubcat,
            account: account
        )
        realTx.splitExpenseID = splitID
        realTx.splitGroupZoneID = expense.groupZoneID
        realTx.splitTotalAmount = expense.amount
        realTx.splitType = expense.splitType
        realTx.exchangeRate = abs(exchangeRate)
        realTx.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
        realTx.preferredCurrencyCode = preferredCode
        realTx.isExchangeRateProvisional = !outcome.quality.isExact
        // Grupos B (card 5): tu parte partida en la Bandeja. La pata real lleva la receta (D2) y el puente, al pasar, crea
        // las demás patas y le pone la categoría de la primera línea de gasto.
        if let splitLines { realTx.splitLinesRaw = GroupSplitLinesRecipe.encode(splitLines) }
        context.insert(realTx)

        // 4 + 5. Invocar bridge con flag para no borrar este draft activo.
        // Bridge detecta realTx existente → preserve+update path → regenera virtual lent.
        // El closure `withSkippedDraftCleanup` garantiza reset del flag aunque body lance.
        do {
            try GroupTransactionBridge.shared.withSkippedDraftCleanup {
                try GroupTransactionBridge.shared.bridgeExpense(
                    expense,
                    in: group,
                    accountForCurrentUser: account,
                    isRemoteSync: false,
                    shouldSave: false  // save abajo en step 6.
                )
            }
        } catch {
            #if DEBUG
            print("DraftService.approveGroupExpenseAccountDraft: bridge failed: \(error)")
            #endif
            // Bridge falló — TX real ya creada, draft permanece para retry.
            throw error
        }

        // 6. Cura de punteros residuales (B6-26): si la TX real quedó clasificada, tras la
        // reconciliación ninguna TX del gasto queda con subcat nil — cualquier puntero
        // [.subcategory] hermano (creado por un re-bridge mientras este draft esperaba)
        // apunta a nada y quedaría huérfano en el Inbox. Si realSubcat es nil, se preserva:
        // sigue siendo la vía para clasificar la TX real recién creada.
        if realSubcat != nil {
            let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == splitID }
            ))
            for pointer in siblings where pointer.persistentModelID != draft.persistentModelID
                && !pointer.optInPersonalOnly
                && pointer.targetTransactionID == nil
                && pointer.needsUserInput.contains(DraftInputRequirement.subcategory)
                && !pointer.needsUserInput.contains(DraftInputRequirement.account) {
                deleteInboxDraftPruningRow(pointer, in: context)
            }
        }

        // Cache + delete draft + save.
        cacheDisplayValues(draft)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()

        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        return realTx
    }

    /// Card 9o4n · retira el borrador de cuenta de un gasto de grupo que ya tiene su pata real. Lo llama la hoja de la
    /// Bandeja AL CERRARSE tras `groupExpenseAlreadyRegistered` (con la hoja montada, borrarlo la tumbaría). Vuelve a
    /// medir: si entretanto la pata desapareció, el borrador se queda y la persona puede aprobarlo.
    func retireGroupExpenseDraftIfAlreadyRegistered(_ draft: InboxDraft) throws {
        let context = try requireContext()
        guard draft.sourceType == .groupExpense,
              draft.targetTransactionID == nil,
              let splitID = draft.splitExpenseID,
              try hasRealLeg(splitID: splitID, in: context) else { return }
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    /// Lo que la hoja de la Bandeja llama al cerrarse, con el motivo que vio al fallar la aprobación (cards 9o4n y ouka).
    func retireGroupExpenseDraft(_ draft: InboxDraft, after retirement: GroupExpenseDraftRetirement) throws {
        switch retirement {
        case .alreadyRegistered: try retireGroupExpenseDraftIfAlreadyRegistered(draft)
        case .targetGone: try retireGroupExpenseDraftIfTargetGone(draft)
        }
    }

    /// Card ouka · retira el borrador de un gasto de grupo cuyo gasto ya no está (borrado en remoto con la hoja abierta).
    /// Lo llama la hoja de la Bandeja AL CERRARSE tras `groupExpenseTargetMissing`: con la hoja montada, borrarlo la
    /// tumbaría. Vuelve a medir con el mismo criterio con el que lanzó la aprobación: si entretanto el gasto volvió (un
    /// pull que lo trae de nuevo), el borrador se queda.
    func retireGroupExpenseDraftIfTargetGone(_ draft: InboxDraft) throws {
        let context = try requireContext()
        guard draft.sourceType == .groupExpense,
              draft.targetTransactionID == nil,
              let splitID = draft.splitExpenseID,
              try isGroupExpenseDraftTargetGone(draft, splitID: splitID, in: context) else { return }
        cacheDisplayValues(draft)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    /// Card ouka · la retirada para los caminos SIN hoja (deslizar para aprobar, aprobar en bloque): el borrador sin gasto
    /// se retira en el acto, como hacía `approveDraft` antes. Un fallo deja el borrador, que la hoja retirará al abrirse.
    func retireStaleGroupExpenseDraftWithoutSheet(_ draft: InboxDraft) {
        do {
            try retireGroupExpenseDraftIfTargetGone(draft)
        } catch {
            #if DEBUG
            print("DraftService.retireStaleGroupExpenseDraftWithoutSheet: \(error)")
            #endif
        }
    }

    /// El criterio de «el gasto ya no está» de cada camino de `approveDraft`: el borrador de cuenta lo mide por el
    /// `SplitExpense`; el borrador-puntero de subcategoría, por que no quede NINGUNA transacción del gasto (con una, la
    /// aprobación lo da por redundante y no lanza).
    private func isGroupExpenseDraftTargetGone(
        _ draft: InboxDraft, splitID: String, in context: ModelContext
    ) throws -> Bool {
        if draft.needsUserInput.contains(DraftInputRequirement.account) {
            guard UUID(uuidString: splitID) != nil else { return false }
            return try fetchSplitExpense(splitID, in: context) == nil
        }
        let anyTx = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == splitID }
        ))
        return anyTx.isEmpty
    }

    // MARK: - «¿Ya lo apuntaste?» (UX 2.2 · L13-15)

    /// Movimientos que la persona ya apuntó y que pueden ser este gasto de grupo: mismo día, misma divisa y mismo importe
    /// (`GroupExpenseLinkCandidateLogic`). Solo para el borrador de un gasto que pagaste tú y que pide la cuenta (el que
    /// crearía la pata real), y solo si ese gasto aún no tiene pata real. Lo más reciente primero, como mucho tres.
    func groupExpenseLinkCandidates(for draft: InboxDraft) throws -> [TransactionItem] {
        let context = try requireContext()
        guard draft.sourceType == .groupExpense,
              draft.targetTransactionID == nil,
              draft.needsUserInput.contains(DraftInputRequirement.account),
              let splitID = draft.splitExpenseID,
              let expense = try fetchSplitExpense(splitID, in: context) else { return [] }
        let zoneID = expense.groupZoneID
        var groupDescriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zoneID })
        groupDescriptor.fetchLimit = 1
        guard let group = try context.fetch(groupDescriptor).first,
              try linkAllowed(for: expense, in: group, splitID: splitID, context: context) else { return [] }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: expense.date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let sameDay = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        ))
        let matches = sameDay.filter { isLinkCandidate($0, for: expense, calendar: calendar) }
        return Array(matches.prefix(GroupExpenseLinkCandidateLogic.maxShown))
    }

    /// Enlaza un movimiento ya apuntado con el gasto de grupo de este borrador: el movimiento pasa a ser la pata real del
    /// gasto (como si se hubiera creado al aprobar), el puente rehace la virtual y el borrador se va.
    ///
    /// **Enlazar no cambia el importe, la cuenta, la nota ni la subcategoría del movimiento**: solo se elige uno con el
    /// importe exacto, y el puente (preserve+update) reescribe el importe a `-total`, que es el mismo. Lo que sí toma es
    /// la fecha del gasto, del mismo día, como cualquier pata real.
    ///
    /// **Desde ese momento es el gasto del grupo en tus cuentas**, y lo sigue como cualquier movimiento que el puente
    /// creó: si alguien corrige el importe del gasto, cambia; si se borra el gasto, se va de tus cuentas (el diálogo de
    /// borrar ya lo dice, L13-4). Es lo que significa enlazar: no queda un movimiento suelto que cuente el gasto aparte.
    @discardableResult
    func linkGroupExpenseDraft(_ draft: InboxDraft, to transaction: TransactionItem) throws -> TransactionItem {
        let context = try requireContext()
        guard draft.sourceType == .groupExpense,
              draft.targetTransactionID == nil,
              let splitID = draft.splitExpenseID,
              let zoneID = draft.splitGroupZoneID,
              let expense = try fetchSplitExpense(splitID, in: context) else {
            throw DraftServiceError.groupExpenseTargetMissing
        }
        let groupDescriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zoneID })
        guard let group = try context.fetch(groupDescriptor).first else {
            throw DraftServiceError.groupExpenseTargetMissing
        }
        // Se vuelve a comprobar aquí y no solo al listar: entre las dos cosas el movimiento pudo editarse, o el gasto pudo
        // ganar su pata real por otro camino (otro dispositivo, el puente). Enlazar entonces duplicaría o cambiaría importes.
        guard isLinkCandidate(transaction, for: expense, calendar: .current),
              try linkAllowed(for: expense, in: group, splitID: splitID, context: context) else {
            throw DraftServiceError.groupExpenseLinkNoLongerMatches
        }

        transaction.splitExpenseID = splitID
        transaction.splitGroupZoneID = expense.groupZoneID
        transaction.splitTotalAmount = expense.amount
        transaction.splitType = expense.splitType

        func undoLink() {
            transaction.splitExpenseID = nil
            transaction.splitGroupZoneID = nil
            transaction.splitTotalAmount = nil
            transaction.splitType = nil
        }
        do {
            // `false` = el puente no pudo decidir (dominio cerrado, miembro propio sin resolver): no concilió la virtual,
            // y dejar el movimiento enlazado sin ella contaría el gasto dos veces con el puente apagado.
            let attended = try GroupTransactionBridge.shared.withSkippedDraftCleanup {
                try GroupTransactionBridge.shared.bridgeExpense(
                    expense,
                    in: group,
                    accountForCurrentUser: transaction.account,
                    isRemoteSync: false,
                    shouldSave: false
                )
            }
            guard attended else {
                undoLink()
                throw DraftServiceError.groupExpenseLinkNoLongerMatches
            }
        } catch DraftServiceError.groupExpenseLinkNoLongerMatches {
            throw DraftServiceError.groupExpenseLinkNoLongerMatches
        } catch {
            #if DEBUG
            print("DraftService.linkGroupExpenseDraft: bridge failed: \(error)")
            #endif
            // Se deshace solo lo propio (el contexto es compartido: un `rollback()` se llevaría ediciones ajenas sin
            // guardar). El borrador se queda para reintentar, como al aprobar con cuenta.
            undoLink()
            throw error
        }

        // Mismos punteros residuales que al aprobar con cuenta: con el movimiento clasificado, un puntero
        // [.subcategory] hermano apuntaría a nada.
        if transaction.subcategory != nil {
            let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == splitID }
            ))
            for pointer in siblings where pointer.persistentModelID != draft.persistentModelID
                && !pointer.optInPersonalOnly
                && pointer.targetTransactionID == nil
                && pointer.needsUserInput.contains(DraftInputRequirement.subcategory)
                && !pointer.needsUserInput.contains(DraftInputRequirement.account) {
                deleteInboxDraftPruningRow(pointer, in: context)
            }
        }

        cacheDisplayValues(draft)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()

        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        return transaction
    }

    private func fetchSplitExpense(_ splitID: String, in context: ModelContext) throws -> SplitExpense? {
        guard let uuid = UUID(uuidString: splitID) else { return nil }
        var descriptor = FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == uuid })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Enlazar solo tiene sentido donde el puente CONSERVA la pata real: el gasto lo pagaste tú (Caso A) y hay finanzas
    /// personales. Con otro pagador el puente borra una pata real (con el puente encendido), y en una sesión solo-grupos
    /// la borra siempre: enlazar ahí se llevaría el movimiento de la persona. Y si el gasto ya tiene pata real, sobra.
    ///
    /// Tampoco donde el puente no haría nada: grupo oculto, gasto conservado como movimiento al desasociar, o miembro
    /// propio inactivo (`bridgeExpense` sale antes de conciliar en los tres).
    private func linkAllowed(
        for expense: SplitExpense, in group: SplitGroup, splitID: String, context: ModelContext
    ) throws -> Bool {
        guard SessionState.shared.hasPrivateSession, !group.isHiddenForAll else { return false }
        guard let me = try GroupExpenseService.resolveCurrentUserMember(inZone: expense.groupZoneID, context: context),
              me.isActive,
              expense.paidByMemberID == me.id.uuidString else { return false }
        guard !GroupsDetachedBridgeLedger.isConserved(
            expenseID: splitID, associatedSub: GroupsAccountAssociation.shared.associatedSub) else { return false }
        return try !hasRealLeg(splitID: splitID, in: context)
    }

    /// ¿El gasto ya tiene su pata real (un movimiento con su puntero en una cuenta que no es del sistema)?
    private func hasRealLeg(splitID: String, in context: ModelContext) throws -> Bool {
        let legs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == splitID }
        ))
        return legs.contains { $0.account.map { !$0.isSystemAccount } ?? false }
    }

    private func isLinkCandidate(_ tx: TransactionItem, for expense: SplitExpense, calendar: Calendar) -> Bool {
        GroupExpenseLinkCandidateLogic.isCandidate(
            GroupExpenseLinkCandidateLogic.Movement(
                date: tx.date,
                amount: tx.amount,
                currencyCode: tx.currencyCode,
                hasGroupPointer: tx.splitExpenseID != nil || tx.splitSettlementID != nil || tx.splitGroupZoneID != nil,
                isTransfer: tx.transferPairID != nil,
                isBalanceAdjustment: tx.balanceAdjustmentType != nil,
                isOnRealAccount: tx.account.map { !$0.isSystemAccount } ?? false,
                isGroupPaymentRecord: tx.approvedDraft?.sourceType == .groupSettlement,
                isConservedFromDetach: GroupsDetachedBridgeLedger.claimsMovement(tx)
            ),
            expenseTotal: expense.amount,
            expenseCurrency: expense.currencyCode,
            expenseDate: expense.date,
            calendar: calendar
        )
    }

    // MARK: - Opt-In Personal Draft (bridge effective OFF flow)

    /// Crea un draft `groupExpense` con `optInPersonalOnly=true` para que el user pueda
    /// aprobar más tarde la creación de TX real en cuenta personal. La TX virtual del
    /// expense ya fue creada por el bridge en el save original (branch `optoutVirtualOnly`).
    ///
    /// Enfoque B (B6-26): si el gasto no hereda subcategoría del grupo, el draft pide cuenta
    /// **y** subcategoría juntas (sheet combinado) en vez de solo cuenta — alineado con el draft
    /// del path auto-bridge (`createDraftCaseA`). Así el Inbox no muestra dos drafts (cuenta +
    /// subcategoría) ni deja un puntero `[.subcategory]` huérfano cuando el virtual se reconcilia.
    @discardableResult
    func createGroupExpenseOptInDraft(
        splitExpenseID: String,
        groupZoneID: String
    ) throws -> InboxDraft {
        let context = try requireContext()
        guard let splitUUID = UUID(uuidString: splitExpenseID) else {
            throw DraftServiceError.missingAccount
        }
        let descriptor = FetchDescriptor<SplitExpense>(
            predicate: #Predicate { $0.id == splitUUID }
        )
        guard let expense = try context.fetch(descriptor).first else {
            throw DraftServiceError.missingAccount
        }

        // Espeja la resolución de subcategoría del bridge (`bridgeExpense`): un match a una
        // subcat de SISTEMA no cuenta como clasificado. Si no se resuelve → pedir subcategoría.
        let matchedSubcat = GroupTransactionBridge.matchSubcategory(name: expense.subcategoryName, context: context)
        let resolvedSubcat: Subcategory? = (matchedSubcat?.isAnySystem == true) ? nil : matchedSubcat
        let needsSubcategory = resolvedSubcat == nil

        // El bridge ya creó (en el save del gasto) un draft TX-puntero `[.subcategory]` para el
        // virtual `-myShare` cuando la subcat no se resolvió. El draft opt-in combinado ya pide
        // la subcategoría, así que ese puntero queda redundante — y su virtual se borra al
        // aprobar (reconciliación B6-25), dejándolo huérfano. Borrarlo aquí evita el doble draft
        // y el huérfano (B6-26). Solo el puntero solo-subcategoría del mismo gasto; el resto de
        // drafts se preserva.
        if needsSubcategory {
            let siblings = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitExpenseID == splitExpenseID }
            ))
            for pointer in siblings where !pointer.optInPersonalOnly
                && pointer.targetTransactionID == nil
                && pointer.needsUserInput.contains(DraftInputRequirement.subcategory)
                && !pointer.needsUserInput.contains(DraftInputRequirement.account) {
                deleteInboxDraftPruningRow(pointer, in: context)
            }
        }

        let draft = InboxDraft(
            note: expense.expenseDescription,
            amount: -expense.amount,
            date: expense.date,
            sourceType: .groupExpense,
            confidenceAmount: 1.0,
            confidenceDate: 1.0,
            confidenceMerchant: 1.0,
            confidenceSubcategory: needsSubcategory ? nil : 1.0,
            needsUserInput: GroupDraftFinalizationLogic.caseADraftNeedsUserInput(needsSubcategory: needsSubcategory),
            splitExpenseID: splitExpenseID,
            splitGroupZoneID: groupZoneID,
            targetTransactionID: nil,
            optInPersonalOnly: true
        )
        context.insert(draft)
        try context.save()
        return draft
    }

    /// Crea un draft `groupSettlement` con `optInPersonalOnly=true` para opt-in Caso C.
    @discardableResult
    func createGroupSettlementOptInDraft(
        splitSettlementID: String,
        groupZoneID: String
    ) throws -> InboxDraft {
        let context = try requireContext()
        guard let settlementUUID = UUID(uuidString: splitSettlementID) else {
            throw DraftServiceError.missingAccount
        }
        let descriptor = FetchDescriptor<SplitSettlement>(
            predicate: #Predicate { $0.id == settlementUUID }
        )
        guard let settlement = try context.fetch(descriptor).first else {
            throw DraftServiceError.missingAccount
        }
        let draft = InboxDraft(
            note: settlement.note ?? "",
            amount: -settlement.amount,
            date: settlement.date,
            sourceType: .groupSettlement,
            confidenceAmount: 1.0,
            confidenceDate: 1.0,
            confidenceMerchant: 1.0,
            confidenceSubcategory: 1.0,
            needsUserInput: [DraftInputRequirement.account],
            splitExpenseID: nil,
            splitGroupZoneID: groupZoneID,
            splitSettlementID: splitSettlementID,
            targetTransactionID: nil,
            optInPersonalOnly: true
        )
        context.insert(draft)
        try context.save()
        return draft
    }

    /// Aprueba un draft `groupSettlement` opt-in: crea TX manual ligada al settlement
    /// SIN invocar el bridge (TX virtual ya existe). NO setea `splitSettlementID` en la
    /// TX (mismo patrón M6/D7 — preserva edición independiente).
    private func approveGroupSettlementOptInPersonalDraft(
        _ draft: InboxDraft,
        currencyConverter: CurrencyConverter,
        context: ModelContext
    ) throws -> TransactionItem {
        guard let account = draft.account else { throw DraftServiceError.missingAccount }
        guard let amount = draft.amount else { throw DraftServiceError.missingAmount }
        try ensureSettlementNotAlreadyApproved(draft, in: context)

        let preferredCode = CurrencyDefaults.currentPreferred
        let outcome = currencyConverter.convertChecked(
            Decimal(amount), from: account.currencyCode, to: preferredCode,
            on: draft.effectiveDate, context: context
        )
        let amountInPreferred = outcome.amount
        let exchangeRate: Double = abs(amount) > 0.0001
            ? (amountInPreferred as NSDecimalNumber).doubleValue / amount
            : 1.0

        let tx = TransactionItem(
            date: draft.effectiveDate,
            amount: amount,
            currencyCode: account.currencyCode
        )
        tx.note = draft.note.isEmpty ? nil : draft.note
        AltaDeMovimiento.insertar(
            tx, cuenta: account, categoria: draft.subcategory?.safeCategory, subcategoria: draft.subcategory, en: context)
        tx.exchangeRate = abs(exchangeRate)
        tx.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
        tx.preferredCurrencyCode = preferredCode
        tx.isExchangeRateProvisional = !outcome.quality.isExact
        // NO setear splitSettlementID / splitGroupZoneID — preserva edición independiente.

        insertSettlementApprovalMark(for: draft, transaction: tx, in: context)
        deleteInboxDraftPruningRow(draft, in: context)
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
        return tx
    }
}

// MARK: - Errors

/// Por qué la hoja de un borrador de gasto de grupo lo retira al cerrarse, y nunca con ella montada (cards 9o4n y ouka).
enum GroupExpenseDraftRetirement: Equatable {
    /// El gasto ya tiene su pata real: aprobarlo lo contaría dos veces.
    case alreadyRegistered
    /// El gasto se borró en remoto con la hoja abierta.
    case targetGone

    /// `nil` para cualquier otro fallo: el borrador se queda y la persona puede reintentar.
    init?(after error: Error) {
        switch error {
        case DraftServiceError.groupExpenseAlreadyRegistered: self = .alreadyRegistered
        case DraftServiceError.groupExpenseTargetMissing: self = .targetGone
        default: return nil
        }
    }
}

enum DraftServiceError: LocalizedError {
    case noContext
    case missingAccount
    case missingAmount
    case missingSubcategory
    case futureDateNotAllowed
    case saveFailed(Error)
    /// A0-Bridge: los drafts `.groupExpense` no permiten eliminar/rechazar (`blocksInboxDismissal`).
    /// Solo se borran al eliminar el expense origen en el grupo.
    case cannotDeleteGroupDraft
    case cannotRejectGroupDraft
    /// Borrador `.groupExpense` cuyo gasto origen se borró remotamente. El borrador NO se borra al lanzar (la hoja sigue
    /// montada): la hoja lo retira al cerrarse con `retireGroupExpenseDraftIfTargetGone` (card ouka).
    case groupExpenseTargetMissing
    /// `.groupScheduledExpense` solo se aprueba vía GroupExpenseFormView (crea el SplitExpense),
    /// nunca por el path genérico de approveDraft. Defensa interna — no debería alcanzar al usuario.
    case groupScheduledExpenseRequiresForm
    /// El borrador de una liquidación cuyo pago ya se registró (hay marca de aprobación): aprobarlo lo contaría dos veces.
    case groupSettlementAlreadyRegistered
    /// El aviso de importe cambiado ya no se puede aplicar: su transacción ya no está, hay dos, o cambió de divisa.
    case settlementAmountChangeTransactionGone
    /// UX 2.2 · L13-15: el movimiento elegido ya no coincide con el gasto (se editó, o el gasto ganó su pata real).
    case groupExpenseLinkNoLongerMatches
    /// Card 9o4n: el borrador de cuenta de un gasto de grupo que ya tiene su pata real. Aprobarlo lo contaría dos veces;
    /// la hoja lo retira al cerrarse.
    case groupExpenseAlreadyRegistered
    /// YAL-362: un borrador marcado como transferencia en otro dispositivo llega sin la cuenta de enfrente (vive en el
    /// teléfono que lo marcó). Se pide en su editor.
    case transferCounterpartyMissing
    /// La cuenta de enfrente es la misma del borrador.
    case transferSameAccount

    var errorDescription: String? {
        switch self {
        case .noContext:
            return L10n.Common.saveError
        case .missingAccount:
            return L10n.Inbox.errorNoAccount
        case .missingAmount:
            return L10n.Inbox.errorNoAmount
        case .missingSubcategory:
            return L10n.Inbox.errorNoSubcategory
        case .futureDateNotAllowed:
            return L10n.Inbox.errorFutureDate
        case .saveFailed:
            return L10n.Common.saveError
        case .cannotDeleteGroupDraft, .cannotRejectGroupDraft:
            return L10n.Inbox.groupDraftCannotDelete
        case .groupExpenseTargetMissing:
            return L10n.Inbox.errorGroupExpenseGone
        case .groupScheduledExpenseRequiresForm:
            return L10n.Common.saveError
        case .groupSettlementAlreadyRegistered:
            return L10n.Inbox.GroupSettlementDraft.alreadyRegistered
        case .settlementAmountChangeTransactionGone:
            return L10n.Inbox.GroupSettlementAmountChange.transactionGone
        case .groupExpenseLinkNoLongerMatches:
            return L10n.Groups.Errors.actionFailed
        case .groupExpenseAlreadyRegistered:
            return L10n.Inbox.GroupExpenseDraft.alreadyRegistered
        case .transferCounterpartyMissing:
            return L10n.Inbox.Transfer.counterpartyMissing
        case .transferSameAccount:
            return L10n.UXL2.chooseTwoDifferentAccounts
        }
    }
}

// MARK: - Las claves de los borradores absorbidos (YAL-716)

/// Las claves de los borradores que una unión absorbió, desde su registro (`InboxDraft.joinRecordRaw`).
nonisolated enum ClavesDeAbsorbidos {
    /// El registro guarda la fecha como milisegundos desde 1970, y ese viaje no devuelve siempre los mismos 64 bits que
    /// usa `ClaveBorrador`: medido, cambia en la mitad de las fechas, hasta 3 valores consecutivos de `Double` arriba o
    /// abajo, y repetirlo no lo aumenta. Por eso se dan también las vecinas: 4 a cada lado son medio microsegundo.
    static let vecinas = 4

    static func de(joinRecordRaw raw: String?) -> Set<String> {
        guard case .record(let record) = InboxJoinRecord.read(raw) else { return [] }
        return record.members.reduce(into: Set<String>()) { $0.formUnion(claves(deFechaGuardada: $1.createdAt)) }
    }

    static func claves(deFechaGuardada fecha: Date) -> Set<String> {
        var claves: Set<String> = [ClaveBorrador.de(fecha)]
        var arriba = fecha.timeIntervalSinceReferenceDate
        var abajo = arriba
        for _ in 0..<vecinas {
            arriba = arriba.nextUp
            abajo = abajo.nextDown
            claves.insert(ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: arriba)))
            claves.insert(ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: abajo)))
        }
        return claves
    }
}
