//
//  AccountLinkReemit.swift
//  Yala
//
//  Tarjeta con varias divisas + `SyncCapability`: lo que hace el teléfono cuando pasa de hablar `v1` a hablar una
//  versión que conoce `accounts.parent_account_id`. Mientras hablaba `v1`:
//   (a) lo que BAJÓ llegó proyectado sin la columna, y el cursor ya pasó de largo: aquí puede haber una línea que
//       se lee suelta porque otro teléfono la vinculó;
//   (b) lo que ESTE teléfono cambió en la columna no subió (la emisión la filtra, a propósito: el Worker viejo
//       rechazaría la fila entera). Quien la filtró lo apuntó (`SyncCapability.noteSuppressedAccountLink`).
//
//  Al subir, en este orden y antes de pedir la página siguiente:
//   1. se encola (b): una fila por cuenta apuntada, con SOLO esa columna. En el outbox, el guard del apply (D-1)
//      protege su unidad de lo que baje;
//   2. el cursor del pull vuelve a 0: el re-pull con la versión nueva repone (a). Es el mismo re-pull completo que
//      la remediación del Merkle, una vez en la vida del teléfono;
//   3. se retira la petición.
//  Si (1) o (2) fallan, la petición se queda y el pull se corta: re-bajar sin haber encolado (b) pisaría esos
//  enlaces con el valor del servidor, que no los tiene.
//
//  Desde la v3 (UX 2.2 · L18-8) hace lo mismo con los cambios de monto «desde este mes» de las líneas del flujo de
//  caja (`cashflow_lines.amount_changes_raw`), apuntados por `SyncCapability.noteSuppressedCashFlowAmountChange`.
//  Y desde la v4 (card da5d), con el destino de los favoritos de transferencia (`favorite_payments.destination_account_ref`).
//  Y desde la v5 (card nmtk), con el día de corte y los días de aviso de una tarjeta (`accounts.credit_card_statement_day`,
//  `accounts.credit_card_reminder_days_before`).
//  Y desde la v6 (Grupos B, card 1), con la receta de líneas de tu parte de un gasto de grupo (`tx_items.split_lines_raw`).
//  Y desde la v7 (2026-11-20), con el logo propio de un pago planificado (`scheduled_payments.custom_logo_ref`).
//  Y desde la v9 (2026-11-21), con las reglas de captura de una cuenta (`accounts.capture_rules_raw`).
//  Y desde la v11 (2026-11-24), con lo que la Bandeja unió al llegar (`inbox_drafts.join_record_raw`).
//  Y desde la v12 (2026-12-03), con la categoría que el grupo le puso a tu registro (`tx_items.subcategory_from_group_id`).
//  Y desde la v13 (2026-12-04), con el grupo elegido de un borrador de la Bandeja (`inbox_drafts.chosen_group_id`).
//  Y desde la v21 (YAL-937), con lo que propuso Yala IA en un pendiente (`inbox_drafts.ai_suggestion_raw`).
//  Y desde la v14 (2026-12-06), con el logo del catálogo de un pago planificado (`scheduled_payments.brand_logo_id`).
//  Y desde la v15 (2026-12-10), con la regla del límite de un presupuesto (`budgets.limit_rule` y `limit_rule_percent`).
//  Y desde la v10 (2026-11-22), con el límite de una tarjeta de crédito (`accounts.credit_limit`).
//  Y desde la v17 (Metas 2.4), con la TABLA entera de las metas (`savings_goals`, la fila completa de cada meta apuntada),
//  la TREA y el vencimiento de una cuenta (por columna) y la meta de la que salió un gasto (`tx_items.meta_ref`).
//  Y desde la v8 (2026-11-20), con los límites del flujo de caja con pagos y en otra moneda (las cuatro columnas de
//  `SyncCapability.cashFlowLimitColumns`), por columna como la v5.
//
//  Por qué no «reemitir toda cuenta con enlace»: subiría con un HLC fresco copias de lo que bajó antes de que otro
//  teléfono lo cambiara, y le ganaría por LWW a ese cambio más nuevo (lo cazó la review).
//
//  Residual aceptado: lo apuntado sale con el HLC de AHORA, no el de cuando se hizo (`enqueueSnapshotRows` estampa con
//  `send(now)`). Si en esa ventana otro teléfono cambió el MISMO enlace, gana el de este. Solo existe si la app habló
//  `v1` con enlaces creados, es decir, si la app salió antes que el Worker.
//

import Foundation
import SwiftData

extension CloudSyncEngine {

    /// Cumple la subida de versión si está pedida (`SyncCapability.upgradePending`) y el teléfono ya habla una
    /// versión que conoce los enlaces. Devuelve `true` si la cumplió. LANZA si no pudo leer, encolar o mover el
    /// cursor: entonces la petición sigue puesta y quien llama no debe aplicar nada (el bucle del pull se corta).
    @discardableResult
    func applyCapabilityUpgradeIfPending(context: ModelContext, now: Date = .now) throws -> Bool {
        guard SyncCapability.upgradeDue else { return false }
        let level = SyncCapability.declaredLevel

        let pendingIDs = SyncCapability.suppressedAccountLinks
        var reemitted = 0
        if !pendingIDs.isEmpty {
            let accounts = try context.fetch(FetchDescriptor<Account>()).filter { pendingIDs.contains($0.shortcutID) }
            let emission = EntityEmissionMap.account
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = accounts.map { account in
                SnapshotRowInput(syncID: account.shortcutID, entityType: SyncEntityType.account) { hlc in
                    let result = DeltaEmitter.emit(model: account, emission: emission,
                                                   changedColumns: ["parent_account_id"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la fila: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.account, reason: "linkReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted = inputs.count
        }

        // Los cambios de monto «desde este mes» del flujo de caja (v3, UX 2.2 · L18-8), con el mismo molde. Solo si el
        // teléfono ya habla la versión que los conoce: con un Worker vuelto atrás a la v2 la columna no viajaría y lo
        // apuntado se queda para la subida siguiente.
        let pendingLineIDs = level >= SyncCapability.cashFlowAmountChangesSince
            ? SyncCapability.suppressedCashFlowAmountChanges : []
        if !pendingLineIDs.isEmpty {
            let lines = try context.fetch(FetchDescriptor<CashFlowLine>()).filter { pendingLineIDs.contains($0.id) }
            let emission = EntityEmissionMap.cashFlowLine
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = lines.map { line in
                SnapshotRowInput(syncID: line.id, entityType: SyncEntityType.cashFlowLine) { hlc in
                    let result = DeltaEmitter.emit(model: line, emission: emission,
                                                   changedColumns: ["amount_changes_raw"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la línea: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.cashFlowLine,
                                                           reason: "amountChangesReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El destino de un favorito de transferencia (v4, card da5d), con el mismo molde.
        let pendingFavoriteIDs = level >= SyncCapability.favoriteDestinationSince
            ? SyncCapability.suppressedFavoriteDestinations : []
        if !pendingFavoriteIDs.isEmpty {
            let favorites = try context.fetch(FetchDescriptor<FavoritePayment>()).filter {
                $0.syncID.map(pendingFavoriteIDs.contains) ?? false
            }
            let emission = EntityEmissionMap.favoritePayment
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = favorites.compactMap { favorite in
                guard let syncID = favorite.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.favoritePayment) { hlc in
                    let result = DeltaEmitter.emit(model: favorite, emission: emission,
                                                   changedColumns: ["destination_account_ref"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el favorito: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.favoritePayment,
                                                           reason: "favoriteDestinationReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El día de corte y los días de aviso de una tarjeta (v5, card nmtk), con el mismo molde.
        // Por columna: solo sube la que este teléfono cambió, o pisaría la del otro (`SyncCapability`).
        let pendingCycles = level >= SyncCapability.creditCardCycleSince
            ? SyncCapability.suppressedCreditCardCycles : [:]
        if !pendingCycles.isEmpty {
            let accounts = try context.fetch(FetchDescriptor<Account>()).filter { pendingCycles[$0.shortcutID] != nil }
            let emission = EntityEmissionMap.account
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = accounts.map { account in
                SnapshotRowInput(syncID: account.shortcutID, entityType: SyncEntityType.account) { hlc in
                    let result = DeltaEmitter.emit(model: account, emission: emission,
                                                   changedColumns: pendingCycles[account.shortcutID] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la tarjeta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.account,
                                                           reason: "creditCardCycleReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // La receta de líneas de tu parte de un gasto de grupo (v6, Grupos B · card 1), con el mismo molde.
        let pendingSplitLines = level >= SyncCapability.splitLinesSince ? SyncCapability.suppressedSplitLines : []
        if !pendingSplitLines.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map(pendingSplitLines.contains) ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: ["split_lines_raw"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "splitLinesReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El logo propio de un pago planificado (v7, 2026-11-20), con el mismo molde.
        let pendingCustomLogos = level >= SyncCapability.customLogoSince ? SyncCapability.suppressedCustomLogos : []
        if !pendingCustomLogos.isEmpty {
            let payments = try context.fetch(FetchDescriptor<ScheduledPayment>()).filter {
                pendingCustomLogos.contains($0.id)
            }
            let emission = EntityEmissionMap.scheduledPayment
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = payments.compactMap { payment in
                SnapshotRowInput(syncID: payment.id, entityType: SyncEntityType.scheduledPayment) { hlc in
                    let result = DeltaEmitter.emit(model: payment, emission: emission,
                                                   changedColumns: ["custom_logo_ref"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el pago: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.scheduledPayment,
                                                           reason: "customLogoReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El logo del catálogo de un pago planificado (v14, 2026-12-06), con el molde del logo propio. A diferencia de las
        // columnas de antes, `brandLogoID` ya lo escribía la 2.3 sin apuntar nada, así que lo apuntado no basta: también
        // sube el pago con logo cuyo reloj por unidad no tiene `brand_logo_id` (el servidor nunca recibió ese valor). Sin
        // eso, la re-bajada desde 0 trae NULL y borra el logo elegido. Un valor que bajó de otro teléfono v14 sí tiene
        // reloj y no se reemite: no pisa por LWW un cambio más nuevo. Un pago sin fila de reloj no se ha subido nunca y
        // sale entero con el drain. La lectura de los relojes LANZA: «no pude leer» no es «no hay reloj».
        let notedBrandLogos = level >= SyncCapability.brandLogoSince ? SyncCapability.suppressedBrandLogos : []
        var brandLogoPayments: [ScheduledPayment] = []
        if level >= SyncCapability.brandLogoSince {
            let withLogo = try context.fetch(FetchDescriptor<ScheduledPayment>()).filter {
                notedBrandLogos.contains($0.id) || $0.brandLogoID != nil
            }
            let clocks = try SyncUnitClockStore.findRows(
                syncIDs: withLogo.filter { !notedBrandLogos.contains($0.id) }.map(\.id), context: context)
            brandLogoPayments = withLogo.filter { payment in
                if notedBrandLogos.contains(payment.id) { return true }
                guard let clock = clocks[payment.id] else { return false }
                return SyncUnitClockStore.decodeMap(clock.unitHlcsJSON)["brand_logo_id"] == nil
            }
        }
        let pendingBrandLogos = notedBrandLogos
        if !brandLogoPayments.isEmpty {
            let payments = brandLogoPayments
            let emission = EntityEmissionMap.scheduledPayment
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = payments.compactMap { payment in
                SnapshotRowInput(syncID: payment.id, entityType: SyncEntityType.scheduledPayment) { hlc in
                    let result = DeltaEmitter.emit(model: payment, emission: emission,
                                                   changedColumns: ["brand_logo_id"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el pago: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.scheduledPayment,
                                                           reason: "brandLogoReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // La regla del límite de un presupuesto (v15, 2026-12-10), por columna como la v5 y con el molde del logo del
        // catálogo (v14) para lo que no se apuntó: el lote 2 ya guardaba la regla sin apuntar nada, así que también sube
        // la columna con valor cuyo reloj no la tiene. Sin eso, la re-bajada desde 0 trae NULL («fijo», 0) y borra la
        // regla elegida. Lo que bajó de otro teléfono v15 tiene reloj y no se reemite. Un presupuesto sin fila de reloj no
        // se ha subido nunca y sale entero con el drain. La lectura de los relojes LANZA, como arriba.
        let notedLimitRules = level >= SyncCapability.budgetLimitRuleSince ? SyncCapability.suppressedBudgetLimitRules : [:]
        var limitRuleColumns: [(Budget, Set<String>)] = []
        if level >= SyncCapability.budgetLimitRuleSince {
            func withValue(_ budget: Budget) -> Set<String> {
                BudgetLimitRuleWire.columnsWithValue(rule: budget.limitRule, percent: budget.limitRulePercent)
            }
            let candidates = try context.fetch(FetchDescriptor<Budget>()).filter {
                notedLimitRules[$0.id] != nil || !withValue($0).isEmpty
            }
            let clocks = try SyncUnitClockStore.findRows(syncIDs: candidates.map(\.id), context: context)
            for budget in candidates {
                var columns = notedLimitRules[budget.id] ?? []
                if let clock = clocks[budget.id] {
                    let units = SyncUnitClockStore.decodeMap(clock.unitHlcsJSON)
                    columns.formUnion(withValue(budget).filter { units[$0] == nil })
                }
                if !columns.isEmpty { limitRuleColumns.append((budget, columns)) }
            }
        }
        let pendingLimitRules = notedLimitRules
        if !limitRuleColumns.isEmpty {
            let pending = limitRuleColumns
            let emission = EntityEmissionMap.budget
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = pending.compactMap { budget, columns in
                SnapshotRowInput(syncID: budget.id, entityType: SyncEntityType.budget) { hlc in
                    let result = DeltaEmitter.emit(model: budget, emission: emission,
                                                   changedColumns: columns, hlc: hlc, capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el presupuesto: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.budget,
                                                           reason: "budgetLimitRuleReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // Las reglas de captura de una cuenta (v9, 2026-11-21), con el molde del logo propio.
        let pendingCaptureRules = level >= SyncCapability.captureRulesSince ? SyncCapability.suppressedCaptureRules : []
        if !pendingCaptureRules.isEmpty {
            let accounts = try context.fetch(FetchDescriptor<Account>()).filter {
                pendingCaptureRules.contains($0.shortcutID)
            }
            let emission = EntityEmissionMap.account
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = accounts.compactMap { account in
                SnapshotRowInput(syncID: account.shortcutID, entityType: SyncEntityType.account) { hlc in
                    let result = DeltaEmitter.emit(model: account, emission: emission,
                                                   changedColumns: ["capture_rules_raw"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la cuenta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.account,
                                                           reason: "captureRulesReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El límite de una tarjeta (v10, 2026-11-22), con el molde de las reglas de captura.
        let pendingCreditLimits = level >= SyncCapability.creditLimitSince ? SyncCapability.suppressedCreditLimits : []
        if !pendingCreditLimits.isEmpty {
            let accounts = try context.fetch(FetchDescriptor<Account>()).filter {
                pendingCreditLimits.contains($0.shortcutID)
            }
            let emission = EntityEmissionMap.account
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = accounts.compactMap { account in
                SnapshotRowInput(syncID: account.shortcutID, entityType: SyncEntityType.account) { hlc in
                    let result = DeltaEmitter.emit(model: account, emission: emission,
                                                   changedColumns: ["credit_limit"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la cuenta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.account,
                                                           reason: "creditLimitReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // Lo que la Bandeja unió al llegar (v11, 2026-11-24), con el molde de las reglas de captura.
        let pendingJoinRecords = level >= SyncCapability.inboxJoinRecordSince
            ? SyncCapability.suppressedInboxJoinRecords : []
        if !pendingJoinRecords.isEmpty {
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>()).filter {
                $0.syncID.map(pendingJoinRecords.contains) ?? false
            }
            let emission = EntityEmissionMap.inboxDraft
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = drafts.compactMap { draft in
                guard let syncID = draft.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.inboxDraft) { hlc in
                    let result = DeltaEmitter.emit(model: draft, emission: emission,
                                                   changedColumns: ["join_record_raw"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el borrador: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.inboxDraft,
                                                           reason: "inboxJoinRecordReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // El grupo elegido de un borrador de la Bandeja (v13, 2026-12-04), con el molde de la unión al llegar.
        let pendingChosenGroups = level >= SyncCapability.inboxChosenGroupSince
            ? SyncCapability.suppressedInboxChosenGroups : []
        if !pendingChosenGroups.isEmpty {
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>()).filter {
                $0.syncID.map(pendingChosenGroups.contains) ?? false
            }
            let emission = EntityEmissionMap.inboxDraft
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = drafts.compactMap { draft in
                guard let syncID = draft.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.inboxDraft) { hlc in
                    let result = DeltaEmitter.emit(model: draft, emission: emission,
                                                   changedColumns: ["chosen_group_id"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el borrador: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.inboxDraft,
                                                           reason: "inboxChosenGroupReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // Lo que propuso Yala IA en un pendiente (v21, YAL-937), con el molde del grupo elegido.
        let pendingAISuggestions = level >= SyncCapability.inboxAISuggestionSince
            ? SyncCapability.suppressedInboxAISuggestions : []
        if !pendingAISuggestions.isEmpty {
            let drafts = try context.fetch(FetchDescriptor<InboxDraft>()).filter {
                $0.syncID.map(pendingAISuggestions.contains) ?? false
            }
            let emission = EntityEmissionMap.inboxDraft
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = drafts.compactMap { draft in
                guard let syncID = draft.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.inboxDraft) { hlc in
                    let result = DeltaEmitter.emit(model: draft, emission: emission,
                                                   changedColumns: ["ai_suggestion_raw"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el borrador: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.inboxDraft,
                                                           reason: "inboxAISuggestionReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // La categoría que el grupo le puso a tu registro (v12, 2026-12-03), con el molde de la receta de líneas.
        let pendingFromGroup = level >= SyncCapability.subcategoryFromGroupSince
            ? SyncCapability.suppressedSubcategoriesFromGroup : []
        if !pendingFromGroup.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map(pendingFromGroup.contains) ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: ["subcategory_from_group_id"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "subcategoryFromGroupReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // Los límites del flujo de caja con pagos y en otra moneda (v8, 2026-11-20), por columna como la v5.
        let pendingLimits = level >= SyncCapability.cashFlowLimitsSince ? SyncCapability.suppressedCashFlowLimits : [:]
        if !pendingLimits.isEmpty {
            let lines = try context.fetch(FetchDescriptor<CashFlowLine>()).filter { pendingLimits[$0.id] != nil }
            let emission = EntityEmissionMap.cashFlowLine
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = lines.map { line in
                SnapshotRowInput(syncID: line.id, entityType: SyncEntityType.cashFlowLine) { hlc in
                    let result = DeltaEmitter.emit(model: line, emission: emission,
                                                   changedColumns: pendingLimits[line.id] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la línea: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.cashFlowLine,
                                                           reason: "cashFlowLimitsReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // La compra en cuotas y el préstamo del banco (Cuotas 2.4), por columna como la v8. Nadie escribía estas columnas
        // antes de este build, así que lo apuntado basta (no hace falta el barrido por reloj de la v14).
        let pendingInstallments = level >= SyncCapability.cuotasSince ? SyncCapability.suppressedInstallments : [:]
        if !pendingInstallments.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map { pendingInstallments[$0] != nil } ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: pendingInstallments[syncID] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "installmentsReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }
        let pendingLoans = level >= SyncCapability.cuotasSince ? SyncCapability.suppressedLoans : [:]
        if !pendingLoans.isEmpty {
            let payments = try context.fetch(FetchDescriptor<ScheduledPayment>()).filter { pendingLoans[$0.id] != nil }
            let emission = EntityEmissionMap.scheduledPayment
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = payments.map { payment in
                SnapshotRowInput(syncID: payment.id, entityType: SyncEntityType.scheduledPayment) { hlc in
                    let result = DeltaEmitter.emit(model: payment, emission: emission,
                                                   changedColumns: pendingLoans[payment.id] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el pago: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.scheduledPayment,
                                                           reason: "loansReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        // Metas 2.4 (v17). Nadie escribía estas columnas ni esta tabla antes de este build: lo apuntado basta.
        let pendingGoals = level >= SyncCapability.metasSince ? SyncCapability.suppressedSavingsGoals : []
        if !pendingGoals.isEmpty {
            let goals = try context.fetch(FetchDescriptor<SavingsGoal>()).filter { pendingGoals.contains($0.id) }
            let emission = EntityEmissionMap.savingsGoal
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = goals.map { goal in
                SnapshotRowInput(syncID: goal.id, entityType: SyncEntityType.savingsGoal) { hlc in
                    let result = DeltaEmitter.emit(model: goal, emission: emission,
                                                   changedColumns: emission.columns, hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la meta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.savingsGoal,
                                                           reason: "savingsGoalReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
            reemitted += try enqueueSuppressedSavingsGoalTombstones(  // YAL-131: lo borrado con nivel < 17
                pending: pendingGoals, liveGoalIDs: Set(goals.map(\.id)), context: context, now: now)
        }
        let pendingYields = level >= SyncCapability.metasSince ? SyncCapability.suppressedSavingsYields : [:]
        if !pendingYields.isEmpty {
            let accounts = try context.fetch(FetchDescriptor<Account>()).filter { pendingYields[$0.shortcutID] != nil }
            let emission = EntityEmissionMap.account
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = accounts.map { account in
                SnapshotRowInput(syncID: account.shortcutID, entityType: SyncEntityType.account) { hlc in
                    let result = DeltaEmitter.emit(model: account, emission: emission,
                                                   changedColumns: pendingYields[account.shortcutID] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la cuenta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.account,
                                                           reason: "savingsYieldReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }
        let pendingMetaRefs = level >= SyncCapability.metasSince ? SyncCapability.suppressedMetaRefs : []
        if !pendingMetaRefs.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map { pendingMetaRefs.contains($0) } ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: ["meta_ref"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "metaRefReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }
        // Las cuotas adelantadas (card YAL-598, v19): una sola columna, molde de `meta_ref`.
        let pendingPrepaid = level >= SyncCapability.cuotasAdelantoSince
            ? SyncCapability.suppressedInstallmentPrepaid : []
        if !pendingPrepaid.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map { pendingPrepaid.contains($0) } ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: ["installment_prepaid_count"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "installmentPrepaidReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }
        // La unión entre un gasto y sus devoluciones (card YAL-920, v20): una sola columna, molde de `meta_ref`.
        let pendingRefundBags = level >= SyncCapability.devolucionesSince
            ? SyncCapability.suppressedRefundBags : []
        if !pendingRefundBags.isEmpty {
            let items = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.syncID.map { pendingRefundBags.contains($0) } ?? false
            }
            let emission = EntityEmissionMap.transactionItem
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs: [SnapshotRowInput] = items.compactMap { item in
                guard let syncID = item.syncID else { return nil }
                return SnapshotRowInput(syncID: syncID, entityType: SyncEntityType.transactionItem) { hlc in
                    let result = DeltaEmitter.emit(model: item, emission: emission,
                                                   changedColumns: ["refund_bag_id"], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó el movimiento: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.transactionItem,
                                                           reason: "refundBagReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }
        // Ventas en cuotas 2.4 (v18).
        let pendingSales = level >= SyncCapability.ventasCuotasSince ? SyncCapability.suppressedSales : [:]
        if !pendingSales.isEmpty {
            let payments = try context.fetch(FetchDescriptor<ScheduledPayment>()).filter { pendingSales[$0.id] != nil }
            let emission = EntityEmissionMap.scheduledPayment
            let groupedColumns = Set(emission.groupByColumn.keys)
            let inputs = payments.map { payment in
                SnapshotRowInput(syncID: payment.id, entityType: SyncEntityType.scheduledPayment) { hlc in
                    let result = DeltaEmitter.emit(model: payment, emission: emission,
                                                   changedColumns: pendingSales[payment.id] ?? [], hlc: hlc,
                                                   capabilityLevel: level)
                    do {
                        let fieldsJSON = try Canonc1Codec.encode(result.fields, groupedColumns: groupedColumns)
                        return (fieldsJSON, self.encodeFieldHlcs(result.fieldHlcs))
                    } catch {
                        #if DEBUG
                        print("CloudSyncEngine.applyCapabilityUpgrade: codec c1 rechazó la venta: \(error)")
                        #endif
                        CloudSyncBreadcrumb.encodeRejected(entity: SyncEntityType.scheduledPayment,
                                                           reason: "salesReemit:\(error)")
                        return nil
                    }
                }
            }
            try enqueueSnapshotRows(inputs, context: context, now: now)
            reemitted += inputs.count
        }

        let cursor = try loadOrCreateCursor(context)
        if cursor.serverSeqCursor != 0 {
            try saveWithAuthor(context, Self.outboxSaveAuthor) {
                cursor.serverSeqCursor = 0
            }
        }
        // Lo apuntado de cuentas que ya no existen se retira igual: no hay nada que subir de ellas.
        SyncCapability.clearSuppressedAccountLinks(pendingIDs)
        SyncCapability.clearSuppressedCashFlowAmountChanges(pendingLineIDs)
        SyncCapability.clearSuppressedFavoriteDestinations(pendingFavoriteIDs)
        SyncCapability.clearSuppressedCreditCardCycles(pendingCycles)
        SyncCapability.clearSuppressedSplitLines(pendingSplitLines)
        SyncCapability.clearSuppressedCustomLogos(pendingCustomLogos)
        SyncCapability.clearSuppressedCashFlowLimits(pendingLimits)
        SyncCapability.clearSuppressedCaptureRules(pendingCaptureRules)
        SyncCapability.clearSuppressedCreditLimits(pendingCreditLimits)
        SyncCapability.clearSuppressedInboxJoinRecords(pendingJoinRecords)
        SyncCapability.clearSuppressedSubcategoriesFromGroup(pendingFromGroup)
        SyncCapability.clearSuppressedInboxChosenGroups(pendingChosenGroups)
        SyncCapability.clearSuppressedInboxAISuggestions(pendingAISuggestions)
        SyncCapability.clearSuppressedBrandLogos(pendingBrandLogos)
        SyncCapability.clearSuppressedInstallments(pendingInstallments)
        SyncCapability.clearSuppressedLoans(pendingLoans)
        SyncCapability.clearSuppressedBudgetLimitRules(pendingLimitRules)
        SyncCapability.clearSuppressedSavingsGoals(pendingGoals)
        SyncCapability.clearSuppressedSavingsYields(pendingYields)
        SyncCapability.clearSuppressedMetaRefs(pendingMetaRefs)
        SyncCapability.clearSuppressedSales(pendingSales)
        SyncCapability.clearSuppressedInstallmentPrepaid(pendingPrepaid)
        SyncCapability.clearSuppressedRefundBags(pendingRefundBags)
        SyncCapability.upgradePending = false
        CloudSyncBreadcrumb.capabilityUpgradeApplied(reemittedLinks: reemitted)
        return true
    }
}
