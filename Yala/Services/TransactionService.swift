//
//  TransactionService.swift
//  Yala
//
//  Service for common transaction operations.
//  Fase C.3: Arquitectura - Services para ModelContext
//

import Foundation
import SwiftData
import WidgetKit

// MARK: - TransactionService

/// Service for managing common transaction operations
@MainActor
@Observable
final class TransactionService {

    // MARK: - Singleton

    static let shared = TransactionService()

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
            throw TransactionServiceError.noContext
        }
        return context
    }

    // MARK: - Create Operations

    /// Inserts and saves a new transaction
    /// - Parameter transaction: The transaction to insert
    func create(_ transaction: TransactionItem) throws {
        let context = try requireContext()
        // Modo Nube I2: born-cloud identity capture (gateado DARK; no-op en producción hoy).
        SyncIdentityService.captureIfEnabled(transaction)
        context.insert(transaction)
        try context.save()

        // Update widgets
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()

        // Check budget alerts
        Task {
            await BudgetAlertService.shared.checkBudgetsAndNotify()
        }
    }

    // MARK: - Update Operations

    /// Saves changes to a transaction (just save, transaction is already in context)
    func save(_ transaction: TransactionItem) throws {
        let context = try requireContext()
        try context.save()
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Delete Operations

    /// Deletes a transaction and saves. Las devoluciones de un gasto borrado pasan a ingreso en «Reembolsos».
    /// - Parameter transaction: The transaction to delete
    func delete(_ transaction: TransactionItem) throws {
        let context = try requireContext()
        try DevolucionesService.soltarDevoluciones(deLosQueSeBorran: [transaction], context: context)
        context.delete(transaction)
        try context.save()

        // Update widgets
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    /// Deletes multiple transactions and saves
    /// - Parameter transactions: The transactions to delete
    func deleteMultiple(_ transactions: [TransactionItem]) throws {
        let context = try requireContext()
        try DevolucionesService.soltarDevoluciones(deLosQueSeBorran: transactions, context: context)
        for transaction in transactions {
            context.delete(transaction)
        }
        try context.save()

        // Update widgets
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Bulk Update Operations

    // **Aquí había un `bulkUpdateAccount` y se BORRÓ el 2026-09-08, no se arregló**
    // (`bulk-update-account-leaves-converted-amount-stale`). Reasignaba la cuenta y con ella
    // `currencyCode` —el input de la conversión— y guardaba sin recomputar las derivadas, así que las
    // cuatro columnas DERIVADAS del grupo `money` se quedaban con la divisa anterior (el grupo tiene
    // CINCO: la quinta es `amount`, que esta operación no tocaba). La nota vale la línea porque **la
    // papelera no se lee y este método invitaba a llamarlo**:
    //
    // - **Nunca tuvo un llamador, en toda la historia del repo** (`git log -S`, todas las ramas, cero
    //   commits). Nació especulativo en el refactor C.3 (`461cc0ea`, 29-ene) para "estandarizar
    //   operaciones", y la UI nunca migró: `BulkEditSheet.swift` llama a `RecordsViewModel` para las
    //   seis operaciones bulk. Un mes más tarde `2eb7acc6` arregló la integridad del bulk edit **en el
    //   ViewModel**, y esta copia se quedó atrás sin que nadie lo notara.
    // - **Tenía DOS divergencias con la ruta viva, no la una que se reportó.** Además del recalculo
    //   faltaba el bloqueo de transferencias que `RecordsViewModel.bulkUpdateAccount` sí hace: una
    //   transferencia tiene dos cuentas inherentes ligadas por `transferPairID`, y colapsarlas a una
    //   sola parte el par y descuadra ambos balances. Añadir solo la línea del recalculo habría dejado
    //   ese segundo daño dentro y —peor— el método con aspecto de revisado.
    // - **El canario no lo habría cazado, y el mecanismo no es el que parece.** Ni `currency_code` ni
    //   `account_ref` pertenecen a ningún grupo de coherencia en `EntityEmissionMap` (el grupo `money`
    //   lo forman `amount`, `amount_in_preferred_currency`, `preferred_currency_code`, `exchange_rate`
    //   e `is_exchange_rate_provisional`). Como `DeltaEmitter` construye `touchedGroups` **a partir de
    //   las columnas cambiadas que tienen grupo**, tocar solo esas dos lo deja VACÍO: no expande el
    //   grupo, no lo mete en `fields`, no avanza su `field_hlcs` y el guard `coherenceGroupPartial`
    //   itera sobre el conjunto vacío. O sea que no es que emitiera un grupo `money` aparentemente
    //   coherente —eso invitaría a buscar el fallo en el guard—: **es que el guard no llegaba a
    //   evaluarse nunca**, y el PATCH viajaba con la divisa nueva junto al monto convertido viejo.
    //
    // ⇒ Si algún día hace falta esta operación desde el servicio, la referencia es
    // `RecordsViewModel.bulkUpdateAccount` —no este hueco— y cualquier reimplementación debe hacer las
    // dos cosas: bloquear transferencias y llamar `recalculatePreferredCurrency` tras reasignar la
    // divisa. Quien vigila que este fichero siga cumpliéndolo es el source-scan
    // `BulkAccountCurrencyRecalcSourceScanTests` (mutante comprobado: repegar el método de arriba tal
    // cual lo pone rojo). El comportamiento de la ruta viva lo fija, aparte,
    // `RecordsViewModelBulkAccountCurrencyTests`.

    // MARK: - Devoluciones de un gasto

    /// Une una devolución a su gasto (`DevolucionesService.enlazar`).
    func linkRefund(_ refund: TransactionItem, to expense: TransactionItem) throws {
        try DevolucionesService.enlazar(refund, con: expense, context: try requireContext())
    }

    /// «Quitar de este gasto»: la devolución pasa a ingreso en «Reembolsos».
    func unlinkRefund(_ refund: TransactionItem) throws {
        try DevolucionesService.quitarUnion(refund, context: try requireContext())
    }

    /// Updates subcategory for multiple transactions.
    /// Throws si la selección contiene transferencias — usan subcat sistema obligatoria.
    func bulkUpdateSubcategory(_ transactions: [TransactionItem], subcategory: Subcategory) throws {
        let context = try requireContext()
        if transactions.contains(where: { $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer }) {
            throw TransactionServiceError.transferSubcategoryNotEditable
        }
        for transaction in transactions {
            transaction.subcategory = subcategory
            transaction.category = subcategory.safeCategory
        }
        // Las devoluciones de un gasto siguen su categoría.
        try DevolucionesService.llevarCategoria(deLosGastos: transactions, context: context)
        try context.save()
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }

    /// Adds tags to multiple transactions.
    /// Propaga al partner — MERGE con tags propios del partner (no clobber). Skip collision.
    /// CSV-first read (resolvedTagIDs) con auto-heal: evita clobber cuando M2M lazy nil.
    func bulkAddTags(_ transactions: [TransactionItem], tags: [Tag]) throws {
        let context = try requireContext()
        let toAddIDs = Set(tags.map(\.id))
        var processedPairIDs: Set<String> = []

        // Si el fetch lanza, propaga el error (no clobber silent — el old code
        // tampoco perdía tags ante fetch failure porque no fetcheaba).
        func applyAdd(to tx: TransactionItem) throws {
            let currentIDs = tx.resolvedTagIDs(scheduleBackfill: true) ?? []
            let newIDs = currentIDs.union(toAddIDs)
            guard newIDs != currentIDs else { return }   // idempotent
            let resolved = try TagResolver.fetch(ids: newIDs, in: context)
            tx.setTags(from: resolved)
        }

        for transaction in transactions {
            try applyAdd(to: transaction)
            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                try applyAdd(to: partner)
            }
        }
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    /// Removes tags from multiple transactions.
    /// Propaga al partner. Skip collision.
    /// CSV-first read with auto-heal (idem bulkAddTags).
    func bulkRemoveTags(_ transactions: [TransactionItem], tags: [Tag]) throws {
        let context = try requireContext()
        let toRemoveIDs = Set(tags.map(\.id))
        var processedPairIDs: Set<String> = []

        func applyRemove(from tx: TransactionItem) throws {
            let currentIDs = tx.resolvedTagIDs(scheduleBackfill: true) ?? []
            let newIDs = currentIDs.subtracting(toRemoveIDs)
            guard newIDs != currentIDs else { return }   // idempotent
            let resolved = try TagResolver.fetch(ids: newIDs, in: context)
            tx.setTags(from: resolved)
        }

        for transaction in transactions {
            try applyRemove(from: transaction)
            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                try applyRemove(from: partner)
            }
        }
        try context.save()
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    /// Updates note for multiple transactions.
    /// Propaga al partner SOLO si su nota actual ya coincide con tx (preserva divergencia).
    func bulkUpdateNote(_ transactions: [TransactionItem], note: String) throws {
        let context = try requireContext()
        let finalNote = note.isEmpty ? nil : note
        var processedPairIDs: Set<String> = []
        for transaction in transactions {
            let originalNote = transaction.note
            transaction.note = finalNote

            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                if (originalNote ?? "") == (partner.note ?? "") {
                    partner.note = finalNote
                }
            }
        }
        try context.save()
        SessionState.shared.incrementDataVersion()
    }

    /// Updates amount for multiple transactions.
    /// Propaga al partner con signo opuesto para mantener balance del transfer. Throws si la
    /// selección contiene cross-currency transfers (preservar exchange rate).
    func bulkUpdateAmount(_ transactions: [TransactionItem], amount: Double) throws {
        let context = try requireContext()
        // Preserve exchange rate: throw si transfer cross-currency.
        for tx in transactions {
            if let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: tx, in: context),
               tx.currencyCode != partner.currencyCode {
                throw TransactionServiceError.transferAmountCrossCurrencyNotEditable
            }
        }
        var processedPairIDs: Set<String> = []
        for transaction in transactions {
            // Preserve sign (expense = negative, income = positive)
            let sign: Double = transaction.amount < 0 ? -1 : 1
            transaction.amount = sign * abs(amount)
            // Grupo de coherencia "money" (Modo Nube §d.4bis): al tocar `amount` SIEMPRE recomputar
            // las derivadas (amountInPreferredCurrency/exchangeRate/preferredCurrencyCode), o el
            // drain de sync emitiría un money-group incoherente (canario cloudSyncCoherenceGroupPartial).
            transaction.recalculatePreferredCurrency(context: context)

            if let pairID = transaction.transferPairID, !processedPairIDs.contains(pairID),
               let partner = TransferPartnerLookup.partnerSkipIfAmbiguous(of: transaction, in: context) {
                processedPairIDs.insert(pairID)
                let partnerSign: Double = partner.amount < 0 ? -1 : 1
                partner.amount = partnerSign * abs(amount)
                partner.recalculatePreferredCurrency(context: context)
            }
        }
        try context.save()
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }
}

// MARK: - Errors

enum TransactionServiceError: LocalizedError {
    case noContext
    case saveFailed(Error)
    case transferSubcategoryNotEditable
    case transferAmountCrossCurrencyNotEditable

    var errorDescription: String? {
        switch self {
        case .transferSubcategoryNotEditable:
            return L10n.BulkEdit.cannotEditTransferSubcategory
        case .transferAmountCrossCurrencyNotEditable:
            return L10n.BulkEdit.cannotEditTransferAmountCrossCurrency
        case .noContext:
            return "TransactionService: No ModelContext available"
        case .saveFailed(let error):
            return "TransactionService: Save failed - \(error.localizedDescription)"
        }
    }
}

// MARK: - Relaciones en lote (lote L30)

/// Cambia o suelta la cuenta, la categoría, la subcategoría y las etiquetas de muchos registros a la vez sin el coste
/// cuadrático de hacerlo fila a fila.
///
/// Medido el 16-dic-2026 en el simulador (`LoteL30MedicionTests.sonda`): al asignar `tx.subcategory = otra` o al borrar
/// un registro, SwiftData lo saca de la lista `transactions` de su dueño anterior buscándolo uno a uno, y eso crece con el
/// cuadrado. Cambiar la subcategoría de 10.000 registros tardaba 58 s; guardar el borrado de 5.000, 72 s. Quitar de una
/// vez de la lista del dueño todos los que se van (una asignación por dueño) cuesta 0,04 s, y el guardado de después,
/// 0,4 s. El resultado en la base es el mismo: cada registro acaba con el mismo dueño que fila a fila.
nonisolated enum RelacionesEnLote {

    /// Lleva cada registro a su dueño nuevo (o a ninguno, con `nil`). Los que ya lo tienen no se tocan.
    static func reasignar<Dueno: PersistentModel>(
        _ cambios: [(registro: TransactionItem, a: Dueno?)],
        uno: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        muchos: ReferenceWritableKeyPath<Dueno, [TransactionItem]?>
    ) {
        var vistos: Set<PersistentIdentifier> = []
        var quienesSeVan: [PersistentIdentifier: (dueno: Dueno, ids: Set<PersistentIdentifier>)] = [:]
        var quienesLlegan: [PersistentIdentifier: (dueno: Dueno, registros: [TransactionItem])] = [:]
        for (registro, destino) in cambios {
            guard vistos.insert(registro.persistentModelID).inserted else { continue }
            let actual = registro[keyPath: uno]
            guard actual?.persistentModelID != destino?.persistentModelID else { continue }
            if let actual {
                quienesSeVan[actual.persistentModelID, default: (actual, [])].ids.insert(registro.persistentModelID)
            }
            if let destino {
                quienesLlegan[destino.persistentModelID, default: (destino, [])].registros.append(registro)
            }
        }
        // Primero se sueltan: así quien llega ya no está en la lista de nadie y entrar en la nueva no busca nada.
        for (dueno, ids) in quienesSeVan.values {
            dueno[keyPath: muchos] = dueno[keyPath: muchos]?.filter { !ids.contains($0.persistentModelID) }
        }
        for (dueno, registros) in quienesLlegan.values {
            dueno[keyPath: muchos] = (dueno[keyPath: muchos] ?? []) + registros
        }
    }

    /// Lleva todos los registros al mismo dueño.
    static func reasignar<Dueno: PersistentModel>(
        _ registros: [TransactionItem], a destino: Dueno?,
        uno: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        muchos: ReferenceWritableKeyPath<Dueno, [TransactionItem]?>
    ) {
        reasignar(registros.map { (registro: $0, a: destino) }, uno: uno, muchos: muchos)
    }

    /// Suelta los registros de la cuenta, la categoría, la subcategoría y las etiquetas antes de borrarlos. Sin esto, el
    /// guardado del borrado los busca uno a uno en esas listas.
    static func soltarAntesDeBorrar(_ registros: [TransactionItem]) {
        guard !registros.isEmpty else { return }
        reasignar(registros, a: nil as Account?, uno: \.account, muchos: \.transactions)
        reasignar(registros, a: nil as Category?, uno: \.category, muchos: \.transactions)
        reasignar(registros, a: nil as Subcategory?, uno: \.subcategory, muchos: \.transactions)
        var porEtiqueta: [PersistentIdentifier: (etiqueta: Tag, ids: Set<PersistentIdentifier>)] = [:]
        for registro in registros {
            for etiqueta in registro.tags ?? [] {
                porEtiqueta[etiqueta.persistentModelID, default: (etiqueta, [])].ids.insert(registro.persistentModelID)
            }
        }
        for (etiqueta, ids) in porEtiqueta.values {
            etiqueta.transactions = etiqueta.transactions?.filter { !ids.contains($0.persistentModelID) }
        }
    }

    /// Deja a cada registro con estas etiquetas, como `setTags(from:)` (relación y espejo `tagIDs`), pero cambiando la
    /// lista de cada etiqueta una sola vez. Fila a fila, añadir una etiqueta a 10.000 registros tardaba 53 s (lote L30).
    static func ponerEtiquetas(_ cambios: [(registro: TransactionItem, etiquetas: [Tag])]) {
        var vistos: Set<PersistentIdentifier> = []
        var pierden: [PersistentIdentifier: (etiqueta: Tag, ids: Set<PersistentIdentifier>)] = [:]
        var ganan: [PersistentIdentifier: (etiqueta: Tag, registros: [TransactionItem])] = [:]
        for (registro, etiquetas) in cambios {
            guard vistos.insert(registro.persistentModelID).inserted else { continue }
            let actuales = registro.tags ?? []
            let idsActuales = Set(actuales.map(\.persistentModelID))
            let idsNuevas = Set(etiquetas.map(\.persistentModelID))
            for etiqueta in actuales where !idsNuevas.contains(etiqueta.persistentModelID) {
                pierden[etiqueta.persistentModelID, default: (etiqueta, [])].ids.insert(registro.persistentModelID)
            }
            var añadidas: Set<PersistentIdentifier> = []
            for etiqueta in etiquetas
            where !idsActuales.contains(etiqueta.persistentModelID) && añadidas.insert(etiqueta.persistentModelID).inserted {
                ganan[etiqueta.persistentModelID, default: (etiqueta, [])].registros.append(registro)
            }
            registro.tagIDs = CSVMirrorCodec.encode(etiquetas.map(\.id))
        }
        for (etiqueta, ids) in pierden.values {
            etiqueta.transactions = etiqueta.transactions?.filter { !ids.contains($0.persistentModelID) }
        }
        for (etiqueta, registros) in ganan.values {
            etiqueta.transactions = (etiqueta.transactions ?? []) + registros
        }
    }

    /// Las etiquetas de estos ids, en una sola búsqueda. Un id puede traer más de una etiqueta (identidades colapsadas):
    /// van todas, como en `TagResolver.fetch`.
    static func etiquetasPorID(_ ids: Set<UUID>, in context: ModelContext) throws -> [UUID: [Tag]] {
        Dictionary(grouping: try TagResolver.fetch(ids: ids, in: context), by: \.id)
    }
}
