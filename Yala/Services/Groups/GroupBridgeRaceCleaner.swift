//
//  GroupBridgeRaceCleaner.swift
//  Yala
//
//  M6: cleanup de drafts pendientes Caso A para los que ya existe TX cuenta real.
//
//  Race típico: device A crea expense Caso A con cuenta "BCP". Sync de grupos lleva
//  el SplitExpense a device B. Pero el sync personal de la TX cuenta real puede llegar
//  más tarde. Mientras tanto, device B crea un draft pendiente con hint contextual.
//
//  Cuando llega la TX personal vía sync, el draft queda obsoleto. Este helper detecta
//  el caso y lo borra automáticamente. Disparado por observer de `.transactionsImportedFromSync`.
//

import Foundation
import SwiftData

@MainActor
enum GroupBridgeRaceCleaner {

    /// Cleanup drafts pendientes Caso A para los que ya existe TX cuenta real.
    /// Se invoca tras cada import successful vía `.transactionsImportedFromSync`.
    ///
    /// Single-fetch + Set lookup evita N+1 (un fetch por draft).
    ///
    /// Excluye drafts `optInPersonalOnly` — representan intent del user pendiente de
    /// aprobación (crear su TX personal más tarde) y NO deben borrarse aunque ya exista
    /// una TX real con el mismo `splitExpenseID` (ej. la TX real de otro device llegó
    /// vía sync). Simétrico con la protección del bridge (`GroupTransactionBridge` ~:163).
    ///
    /// - Returns: Cantidad de drafts eliminados (para logging/telemetría).
    @discardableResult
    static func cleanupPendingDraftsWithMatchingTX(in context: ModelContext) -> Int {
        // Gate de quiescencia: borra `InboxDraft` (store personal) + `save()`; corre desde el observer
        // `.NSPersistentStoreRemoteChange`, que dispara DURANTE el import del restore. Diferir
        // (idempotente: re-corre en el próximo cambio remoto, ya quiescente).
        guard iCloudSyncService.shared.isImportQuiescent else {
            SaveBreadcrumb.deferred("GroupBridgeRaceCleaner.cleanup", "import not quiescent")
            return 0
        }
        let drafts: [InboxDraft]
        do {
            drafts = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate {
                    $0.sourceTypeRaw == "groupExpense"
                        && $0.splitExpenseID != nil
                        && $0.optInPersonalOnly == false
                }
            ))
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: fetch drafts failed: \(error)")
            #endif
            return 0
        }

        // Single fetch de todas las TXs cuenta real bridgeadas → Set para lookup O(1).
        let realTxs = (try? context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { tx in
                tx.splitExpenseID != nil && tx.account?.isSystemAccount == false
            }
        ))) ?? []
        let realTxSplitIDs = Set(realTxs.compactMap(\.splitExpenseID))

        var deleted = 0
        for draft in drafts where draft.needsUserInput.contains(DraftInputRequirement.account) {
            guard let splitID = draft.splitExpenseID, realTxSplitIDs.contains(splitID) else { continue }
            context.delete(draft)
            deleted += 1
        }

        if deleted > 0 {
            do {
                SaveBreadcrumb.willSave("GroupBridgeRaceCleaner.cleanup")
                try context.save()
                SaveBreadcrumb.didSave("GroupBridgeRaceCleaner.cleanup")
                #if DEBUG
                print("GroupBridgeRaceCleaner: removed \(deleted) stale draft(s)")
                #endif
            } catch {
                #if DEBUG
                print("GroupBridgeRaceCleaner: save after cleanup failed: \(error)")
                #endif
            }
        }
        return deleted
    }

    // MARK: - Lo que le sobra al puente: borrador «Elige cuenta» y préstamo repetido (bug del 2026-11-09)

    /// Desde cuándo actúa la limpieza AUTOMÁTICA de lo que sobra (`GroupBridgeLeftoverLogic`). Se sella la primera vez
    /// que se pide, que es el primer arranque con el arreglo: lo de antes se queda para el aviso de la Bandeja, donde la
    /// persona ve qué se quita (decisión de Jürgen, «solo lo nuevo + botón»). Es del TELÉFONO: no viaja.
    static let leftoverAutoSinceKey = "groupBridge.leftoverAutoSince"

    static func leftoverAutoSince(defaults: UserDefaults = .standard, now: Date = .now) -> Date {
        if let stamped = defaults.object(forKey: leftoverAutoSinceKey) as? Date { return stamped }
        defaults.set(now, forKey: leftoverAutoSinceKey)
        return now
    }

    /// Lo que sobra hoy, leído del store. LANZA si no puede leer: una lectura fallida no es «no sobra nada».
    struct Leftovers {
        let plan: GroupBridgeLeftoverLogic.Plan
        let drafts: [InboxDraft]
        let legs: [TransactionItem]
        /// Lo que sobra de las liquidaciones (2026-12-14). El aviso de la Bandeja no lo cuenta: es de gastos.
        var settlementPlan = GroupBridgeLeftoverLogic.SettlementPlan()
        var settlementDrafts: [InboxDraft] = []
        var settlementLegs: [TransactionItem] = []
    }

    /// Desde cuándo actúa la limpieza AUTOMÁTICA de lo que sobra en las LIQUIDACIONES (2026-12-14): su propia marca, sellada
    /// en el primer arranque con este arreglo, por la misma decisión de «solo lo nuevo». Es del TELÉFONO: no viaja.
    static let settlementLeftoverAutoSinceKey = "groupBridge.settlementLeftoverAutoSince"

    static func settlementLeftoverAutoSince(defaults: UserDefaults = .standard, now: Date = .now) -> Date {
        if let stamped = defaults.object(forKey: settlementLeftoverAutoSinceKey) as? Date { return stamped }
        defaults.set(now, forKey: settlementLeftoverAutoSinceKey)
        return now
    }

    /// Lo que sobra de las liquidaciones, leído del store (`GroupBridgeLeftoverLogic.settlementPlan`). LANZA si no puede leer.
    static func settlementLeftovers(in context: ModelContext, since: Date?) throws
        -> (plan: GroupBridgeLeftoverLogic.SettlementPlan, drafts: [InboxDraft], legs: [TransactionItem]) {
        let legs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitSettlementID != nil }))
        let settlementRaw = DraftSourceType.groupSettlement.rawValue
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == settlementRaw && $0.splitSettlementID != nil }))
        let plan = GroupBridgeLeftoverLogic.settlementPlan(
            legs: legs.map { tx in
                .init(settlementID: tx.splitSettlementID ?? "",
                      accountKey: tx.account?.shortcutID.uuidString,
                      accountIsSystem: tx.account?.isSystemAccount == true,
                      amount: tx.amount, currencyCode: tx.currencyCode, createdAt: tx.createdAt,
                      tiebreak: tx.syncID?.uuidString ?? "")
            },
            drafts: drafts.map { draft in
                .init(settlementID: draft.splitSettlementID, status: draft.status, isOptIn: draft.optInPersonalOnly,
                      isAmountChangeNotice: draft.isSettlementAmountChangeNotice, createdAt: draft.createdAt,
                      tiebreak: draft.syncID?.uuidString ?? "")
            },
            onlyCreatedSince: since)
        return (plan, drafts, legs)
    }

    /// La lectura del aviso de la Bandeja: solo gastos. Lo que sobra de las liquidaciones no se enseña en su hoja, así que
    /// su botón no se lo lleva (revisor con checklist del 2026-12-14: «la persona ve qué se quita»). `distantFuture` deja
    /// el plan de liquidaciones vacío.
    static func leftovers(in context: ModelContext, since: Date?) throws -> Leftovers {
        try leftovers(in: context, since: since, settlementsSince: .distantFuture)
    }

    static func leftovers(in context: ModelContext, since: Date?, settlementsSince: Date?) throws -> Leftovers {
        let loanIDs = try GroupBridgeSystemEntities.subcategoryIDs(roles: [.loanToGroups], context: context)[.loanToGroups] ?? []
        let legs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID != nil && $0.splitSettlementID == nil }))
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == "groupExpense" && $0.splitExpenseID != nil && $0.statusRaw == "pending" }))
        let plan = GroupBridgeLeftoverLogic.plan(
            legs: legs.map { tx in
                .init(expenseID: tx.splitExpenseID ?? "",
                      accountKey: tx.account?.shortcutID.uuidString,
                      accountIsSystem: tx.account?.isSystemAccount == true,
                      isLoanToGroups: tx.subcategory.map { loanIDs.contains($0.persistentModelID) } ?? false,
                      isManagedApart: GroupSplitLinesBridgeLogic.isDerivedMarker(tx.splitLinesRaw)
                          || GroupCollectedLegLogic.isCollected(tx.splitLinesRaw),
                      amount: tx.amount, currencyCode: tx.currencyCode, createdAt: tx.createdAt,
                      tiebreak: tx.syncID?.uuidString ?? "")
            },
            drafts: drafts.map { draft in
                .init(expenseID: draft.splitExpenseID, isPending: draft.status == .pending,
                      isGroupExpense: draft.sourceType == .groupExpense, isOptIn: draft.optInPersonalOnly,
                      needsAccount: draft.needsUserInput.contains(DraftInputRequirement.account),
                      createdAt: draft.createdAt)
            },
            onlyCreatedSince: since)
        let settlements = try settlementLeftovers(in: context, since: settlementsSince)
        return Leftovers(plan: plan, drafts: drafts, legs: legs, settlementPlan: settlements.plan,
                         settlementDrafts: settlements.drafts, settlementLegs: settlements.legs)
    }

    /// Quita lo que sobra y guarda. Devuelve cuántos gastos se arreglaron. Las filas de la Bandeja se podan antes de
    /// borrar (crash de iOS 27 con la fila montada, `InboxRowPruneCoordinator`).
    @discardableResult
    static func removeLeftovers(in context: ModelContext, since: Date?) throws -> Int {
        try removeLeftovers(in: context, since: since, settlementsSince: .distantFuture)
    }

    /// Devuelve cuántos gastos y liquidaciones se arreglaron.
    @discardableResult
    static func removeLeftovers(in context: ModelContext, since: Date?, settlementsSince: Date?) throws -> Int {
        let found = try leftovers(in: context, since: since, settlementsSince: settlementsSince)
        guard !found.plan.isEmpty || !found.settlementPlan.isEmpty else { return 0 }
        for index in found.plan.draftIndices {
            let draft = found.drafts[index]
            InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
            context.delete(draft)
        }
        for index in found.plan.legIndices { context.delete(found.legs[index]) }
        for index in found.settlementPlan.draftIndices {
            let draft = found.settlementDrafts[index]
            InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
            context.delete(draft)
        }
        for index in found.settlementPlan.legIndices { context.delete(found.settlementLegs[index]) }
        // Sin `rollback()` si falla: el contexto es el compartido del arranque y se llevaría cambios ajenos sin guardar
        // (regla de `swiftdata-cloudkit.md`). Lo borrado queda pendiente y lo guarda el siguiente `save()`, que es lo que
        // se quería quitar.
        SaveBreadcrumb.willSave("GroupBridgeRaceCleaner.removeLeftovers")
        try context.save()
        SaveBreadcrumb.didSave("GroupBridgeRaceCleaner.removeLeftovers")
        SessionState.shared.incrementDataVersion()
        return found.plan.expenseIDs.count + found.settlementPlan.settlementIDs.count
    }

    /// La limpieza AUTOMÁTICA tras una sincronización, en los dos almacenes: la nube (`.cloudSyncAppliedRemoteChanges`) e
    /// iCloud (`.transactionsImportedFromSync`). Solo lo nuevo (`leftoverAutoSince`), y solo con el almacén quieto: borra y
    /// guarda, y en iCloud el import puede estar a medias. Difiere si no lo está: corre en la siguiente.
    ///
    /// En iCloud corre DESPUÉS de `cleanupPendingDraftsWithMatchingTX`, la limpieza de antes, que sigue igual: quita
    /// borradores sin fecha de corte (y sin mirar su estado). Lo de «solo lo nuevo» es de esta pasada, no de aquella.
    static func convergeAfterSync(in context: ModelContext) {
        let quiet: Bool
        switch StorageModeSignalRouter.quiescenceSource(mode: CloudSyncFlags.storageMode) {
        case .cloudEngine: quiet = SyncQuiescenceCoordinator.shared.isQuiescentForEngineSaves
        case .icloudImport: quiet = iCloudSyncService.shared.isImportQuiescent
        }
        do {
            let fixed = try autoRemoveLeftovers(in: context, isQuiet: quiet, since: leftoverAutoSince(), settlementsSince: settlementLeftoverAutoSince())
            if fixed > 0 { MetricsService.canary(.groupBridgeLeftoversRemoved, detail: "\(fixed)") }
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: convergeAfterSync: Error: \(error)")
            #endif
        }
        do {
            _ = try autoMergeTwinDrafts(in: context, isQuiet: quiet,
                                        inboxOnScreen: ScheduledPaymentDraftService.inboxIsOnScreen())
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: convergeAfterSync: mergeTwinDrafts: Error: \(error)")
            #endif
        }
        do {
            _ = try autoRemovePointersOfSplitExpenses(in: context, isQuiet: quiet,
                                                      inboxOnScreen: ScheduledPaymentDraftService.inboxIsOnScreen())
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: convergeAfterSync: removePointersOfSplitExpenses: Error: \(error)")
            #endif
        }
    }

    /// El cuerpo de la limpieza automática, sin los singletons: con el almacén a medias no toca nada, y nunca quita lo
    /// anterior a `since`.
    @discardableResult
    static func autoRemoveLeftovers(in context: ModelContext, isQuiet: Bool, since: Date) throws -> Int {
        try autoRemoveLeftovers(in: context, isQuiet: isQuiet, since: since, settlementsSince: .distantFuture)
    }

    /// Con las liquidaciones medidas desde su propia marca (`settlementLeftoverAutoSince`).
    @discardableResult
    static func autoRemoveLeftovers(in context: ModelContext, isQuiet: Bool, since: Date,
                                    settlementsSince: Date) throws -> Int {
        guard isQuiet else {
            SaveBreadcrumb.deferred("GroupBridgeRaceCleaner.convergeAfterSync", "store not quiescent")
            return 0
        }
        return try removeLeftovers(in: context, since: since, settlementsSince: settlementsSince)
    }

    // MARK: - El mismo gasto de grupo, dos borradores (card YAL-442, 14-dic-2026)

    /// Si el almacén está quieto para borrar y guardar, en el modo que toque: la nube mira su motor, iCloud su import.
    /// La misma lectura que hace `convergeAfterSync` (que la conserva escrita en su cuerpo: la fija un scan).
    static func storeIsQuiet() -> Bool {
        switch StorageModeSignalRouter.quiescenceSource(mode: CloudSyncFlags.storageMode) {
        case .cloudEngine: return SyncQuiescenceCoordinator.shared.isQuiescentForEngineSaves
        case .icloudImport: return iCloudSyncService.shared.isImportQuiescent
        }
    }

    /// Funde los borradores PENDIENTES repetidos de un mismo gasto de grupo y guarda. Devuelve cuántos quitó.
    ///
    /// Los repite la cuenta con dos dispositivos: cada uno puentea el gasto que pagó otro antes de ver el borrador del
    /// otro, y los dos bajan por la sincronización con identidad distinta. El puente no lo arregla porque solo vuelve a
    /// pasar por un gasto cuando el gasto cambia. Qué se queda lo decide `GroupExpenseTwinDraftLogic`, igual en los dos
    /// teléfonos. No toca el gasto, los repartos ni los registros: solo borradores. Las filas de la Bandeja se podan
    /// antes de borrar (crash de iOS 27, `InboxRowPruneCoordinator`), y sin `rollback()` si el guardado falla: el
    /// contexto es el compartido y se llevaría cambios ajenos.
    @discardableResult
    static func mergeTwinDrafts(in context: ModelContext) throws -> Int {
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == "groupExpense" && $0.splitExpenseID != nil && $0.statusRaw == "pending" }))
        guard drafts.count > 1 else { return 0 }
        let losers = GroupExpenseTwinDraftLogic.indicesToRemove(drafts.map { draft in
            .init(expenseID: draft.splitExpenseID, isPending: draft.status == .pending,
                  isGroupExpense: draft.sourceType == .groupExpense, isOptIn: draft.optInPersonalOnly,
                  settlementID: draft.splitSettlementID, reasonKey: draft.originReasonKey,
                  needs: draft.needsUserInput, amount: draft.amount,
                  createdAt: draft.createdAt, updatedAt: draft.updatedAt,
                  tiebreak: draft.syncID?.uuidString ?? "")
        })
        guard !losers.isEmpty else { return 0 }
        for index in losers {
            let draft = drafts[index]
            InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
            context.delete(draft)
        }
        SaveBreadcrumb.willSave("GroupBridgeRaceCleaner.mergeTwinDrafts")
        try context.save()
        SaveBreadcrumb.didSave("GroupBridgeRaceCleaner.mergeTwinDrafts")
        SessionState.shared.incrementDataVersion()
        #if DEBUG
        print("GroupBridgeRaceCleaner: merged \(losers.count) repeated group-expense draft(s)")
        #endif
        return losers.count
    }

    /// La fusión tras una sincronización: solo con el almacén quieto y sin la Bandeja a la vista (la persona podría
    /// tener abierto justo el que sobra; borrarlo debajo de su hoja la deja con un objeto muerto). Sin fecha de corte:
    /// lo repetido de antes también se arregla, porque lo que sale es una copia sin tocar idéntica a la que queda.
    @discardableResult
    static func autoMergeTwinDrafts(in context: ModelContext, isQuiet: Bool, inboxOnScreen: Bool) throws -> Int {
        guard isQuiet else {
            SaveBreadcrumb.deferred("GroupBridgeRaceCleaner.mergeTwinDrafts", "store not quiescent")
            return 0
        }
        guard !inboxOnScreen else { return 0 }
        return try mergeTwinDrafts(in: context)
    }

    /// Al abrir la Bandeja, antes de montar sus filas: ninguna hoja de borrador puede estar abierta todavía.
    static func mergeTwinDraftsWhileInboxLoads(in context: ModelContext) {
        let quiet = storeIsQuiet()
        do {
            _ = try autoMergeTwinDrafts(in: context, isQuiet: quiet, inboxOnScreen: false)
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: mergeTwinDraftsWhileInboxLoads: Error: \(error)")
            #endif
        }
        do {
            _ = try autoRemovePointersOfSplitExpenses(in: context, isQuiet: quiet, inboxOnScreen: false)
        } catch {
            #if DEBUG
            print("GroupBridgeRaceCleaner: mergeTwinDraftsWhileInboxLoads: removePointersOfSplitExpenses: Error: \(error)")
            #endif
        }
    }

    // MARK: - Gasto ya repartido: su «Falta: Categoría» sobra (card YAL-619, 19-dic-2026)

    /// Quita los punteros PENDIENTES «Falta: Categoría» de un gasto de grupo cuya parte ya está repartida en líneas (una
    /// pata del gasto lleva la receta de «Partir»), y guarda. Devuelve cuántos quitó.
    ///
    /// Los rehacía el puente en una pasada que no aplicaba la receta (cuenta destino que aún no llegó, otro dispositivo
    /// sin la receta todavía) y nadie los volvía a mirar: el puente solo pasa de nuevo si el gasto cambia. Qué sale lo
    /// decide `GroupDraftFinalizationLogic.pointersCoveredBySplitLines`. No toca el gasto, los repartos ni los registros:
    /// solo borradores. Filas podadas antes de borrar y sin `rollback()`, como `mergeTwinDrafts`.
    @discardableResult
    static func removePointersOfSplitExpenses(in context: ModelContext) throws -> Int {
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == "groupExpense" && $0.splitExpenseID != nil && $0.statusRaw == "pending" }))
        guard !drafts.isEmpty else { return 0 }
        let legs = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID != nil && $0.splitLinesRaw != nil }))
        let repartidos = Set(legs.compactMap { tx -> String? in
            GroupSplitLinesBridgeLogic.mayCarryRecipe(tx.splitLinesRaw) ? tx.splitExpenseID : nil
        })
        guard !repartidos.isEmpty else { return 0 }
        let losers = GroupDraftFinalizationLogic.pointersCoveredBySplitLines(drafts.map { draft in
            .init(expenseID: draft.splitExpenseID, isPending: draft.status == .pending,
                  isGroupExpense: draft.sourceType == .groupExpense, isOptIn: draft.optInPersonalOnly,
                  settlementID: draft.splitSettlementID, needs: draft.needsUserInput,
                  isSplitLinesMismatchNotice: draft.isSplitLinesMismatchNotice)
        }, repartidoExpenseIDs: repartidos)
        guard !losers.isEmpty else { return 0 }
        for index in losers {
            let draft = drafts[index]
            InboxRowPruneCoordinator.shared.pruneRow(draft.persistentModelID)
            context.delete(draft)
        }
        SaveBreadcrumb.willSave("GroupBridgeRaceCleaner.removePointersOfSplitExpenses")
        try context.save()
        SaveBreadcrumb.didSave("GroupBridgeRaceCleaner.removePointersOfSplitExpenses")
        SessionState.shared.incrementDataVersion()
        #if DEBUG
        print("GroupBridgeRaceCleaner: removed \(losers.count) category pointer(s) of already split group expenses")
        #endif
        return losers.count
    }

    /// Con las mismas puertas que la fusión: almacén quieto y Bandeja fuera de la vista. Sin fecha de corte: lo que sale
    /// es un borrador que la app creó y cuya pregunta ya contestó «Partir».
    @discardableResult
    static func autoRemovePointersOfSplitExpenses(in context: ModelContext, isQuiet: Bool, inboxOnScreen: Bool) throws -> Int {
        guard isQuiet else {
            SaveBreadcrumb.deferred("GroupBridgeRaceCleaner.removePointersOfSplitExpenses", "store not quiescent")
            return 0
        }
        guard !inboxOnScreen else { return 0 }
        return try removePointersOfSplitExpenses(in: context)
    }

    /// Pure-logic helper para tests sin contexto.
    /// Recibe colección de drafts + closure que indica si existe TX real para cada splitID.
    /// Devuelve los drafts que deberían eliminarse.
    /// Excluye drafts `optInPersonalOnly` (intent pendiente del user — ver doc de
    /// `cleanupPendingDraftsWithMatchingTX`).
    static func computeCleanupPlan(
        drafts: [InboxDraft],
        realTxExistsForSplitID: (String) -> Bool
    ) -> [InboxDraft] {
        drafts.filter { draft in
            guard draft.sourceType == .groupExpense,
                  !draft.optInPersonalOnly,
                  draft.needsUserInput.contains(DraftInputRequirement.account),
                  let splitID = draft.splitExpenseID
            else { return false }
            return realTxExistsForSplitID(splitID)
        }
    }
}

/// Qué borradores pendientes de un mismo gasto de grupo sobran (card YAL-442). Lógica pura: la eligen igual los dos
/// teléfonos, o entre los dos no quedaría ninguno (regla de fundir duplicados de `swiftdata-cloudkit.md`).
///
/// - Solo pendientes de gasto de grupo con gasto, sin liquidación y sin el «Sí, registrar» (`optInPersonalOnly`, una
///   decisión de la persona). Se juntan por gasto y forma: motivo, lo que piden e importe al céntimo. Formas distintas no
///   se tocan: una es más vieja y no se adivina cuál (la próxima pasada del puente por ese gasto las rehace).
/// - Editado es `updatedAt` más de 1 s después de `createdAt` (el margen de `PagoYaRegistradoLogic`). Un editado nunca
///   sale: si hay alguno, salen solo los sin editar; si hay dos editados, se quedan los dos.
/// - Sin editados se queda el MÁS NUEVO por `createdAt` (el puente borra y rehace, así que es el de la última pasada;
///   molde `GroupBridgeLeftoverLogic`), desempate el menor `tiebreak` (`syncID`).
enum GroupExpenseTwinDraftLogic {
    static let editedMargin: TimeInterval = 1

    struct Draft {
        let expenseID: String?
        let isPending: Bool
        let isGroupExpense: Bool
        let isOptIn: Bool
        let settlementID: String?
        let reasonKey: String?
        let needs: [String]
        let amount: Double?
        let createdAt: Date
        let updatedAt: Date
        let tiebreak: String
    }

    private struct Shape: Hashable {
        let expenseID: String
        let reasonKey: String
        let needs: [String]
        let cents: Int?
    }

    static func isEdited(_ draft: Draft) -> Bool {
        draft.updatedAt.timeIntervalSince(draft.createdAt) > editedMargin
    }

    /// Índices de los que sobran, en orden ascendente. Idempotente: con uno por gasto y forma devuelve vacío.
    static func indicesToRemove(_ drafts: [Draft]) -> [Int] {
        var groups: [Shape: [Int]] = [:]
        for (index, draft) in drafts.enumerated() {
            guard draft.isPending, draft.isGroupExpense, !draft.isOptIn, draft.settlementID == nil,
                  let expenseID = draft.expenseID, !expenseID.isEmpty else { continue }
            let cents = draft.amount.flatMap { $0.isFinite ? Int(($0 * 100).rounded()) : nil }
            let shape = Shape(expenseID: expenseID, reasonKey: draft.reasonKey ?? "",
                              needs: draft.needs.sorted(), cents: cents)
            groups[shape, default: []].append(index)
        }
        var losers: [Int] = []
        for indices in groups.values where indices.count > 1 {
            let edited = indices.filter { isEdited(drafts[$0]) }
            if !edited.isEmpty {
                losers += indices.filter { !isEdited(drafts[$0]) }
                continue
            }
            let survivor = indices.max { lhs, rhs in
                let l = drafts[lhs], r = drafts[rhs]
                if l.createdAt != r.createdAt { return l.createdAt < r.createdAt }
                return l.tiebreak > r.tiebreak
            }
            losers += indices.filter { $0 != survivor }
        }
        return losers.sorted()
    }
}
