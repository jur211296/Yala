//
//  DeltaEmitter.swift
//  Yala
//
//  Proyecta un `@Model` mutado + el set de columnas TOCADAS al `fields` (dominio limpio, PATCH parcial)
//  y `field_hlcs` (por unidad de coherencia) que sube un delta del Modo Nube (incremento I8c). Es el
//  puente entre el drain de I3 (`CloudSyncEngine`) y el codec canónico c1 de I8a: DeltaEmitter arma el
//  mapa `[columna: CanonValue]` (NO lo codifica — eso lo hace `Canonc1Codec.encode` en el consumidor,
//  que puede lanzar) + el mapa `[unidad: hlc]`.
//
//  INVARIANTE DE EMISIÓN (§d.4bis): si una columna tocada pertenece a un grupo de coherencia
//  (money/split/budget/tx_split), se EXPANDE al grupo ENTERO — se leen del modelo los valores actuales
//  de las columnas del grupo NO tocadas y se emite el grupo completo. Un grupo NUNCA viaja parcial (o el
//  merge por-campo del backend divergiría el "número mal convertido"). La expansión es total por
//  construcción; el guard client-side (`coherenceGroupPartial`) es una RED defensiva — no debe dispararse.
//
//  UNIDADES de `field_hlcs` (§d.4bis): la unidad de una columna emitida = su `group_key` si lo tiene, si
//  no la columna misma (singleton field-level). TODAS las unidades tocadas en esta transacción reciben el
//  MISMO `hlc` (el de la transacción de History) → `{"money": hlc, "note": hlc}`.
//
//  `@MainActor`: los builders leen `@Model`/relaciones.
//

import Foundation

@MainActor
enum DeltaEmitter {

    /// Resultado de una emisión: el `fields` (columna → valor canónico tipado) y el `field_hlcs`
    /// (unidad de coherencia → HLC). `fields` va al codec c1; `field_hlcs` se serializa como JSON plano.
    struct Result: Equatable {
        let fields: [String: CanonValue]
        let fieldHlcs: [String: String]
    }

    /// Emite el delta para `model` dado el set de columnas Postgres tocadas.
    /// - Parameters:
    ///   - model: la entidad mutada.
    ///   - emission: la proyección declarativa de la entidad (`EntityEmissionMap.*`).
    ///   - changedColumns: columnas Postgres TOCADAS (PATCH parcial). En un INSERT = todas las columnas.
    ///   - hlc: el HLC de la transacción de History (el mismo para todas las unidades de esta emisión).
    ///   - calendar: calendario para derivar `local_day` (inyectable para determinismo; default `.current`).
    ///   - capabilityLevel: versión del manifest que habla el teléfono (`SyncCapability`). Una columna posterior
    ///     NO viaja aunque esté en `changedColumns`: el backend todavía no la conoce y rechazaría la fila entera.
    /// - Returns: `fields` (dominio limpio) + `field_hlcs` (por unidad).
    static func emit<Model: AnyObject>(
        model: Model,
        emission: EntityEmission<Model>,
        changedColumns: Set<String>,
        hlc: String,
        calendar: Calendar = .current,
        capabilityLevel: Int = SyncCapability.declaredLevel
    ) -> Result {
        let emitters = emission.emitters(upTo: capabilityLevel)
        // Una fila entera (alta, foto de la migración, remap) con un enlace de tarjeta que esta versión no puede
        // mandar: se apunta para reemitirlo al subir (`SyncCapability`). Con el enlace a `nil` no hace falta: la
        // columna nace NULL en el servidor. Los cambios sueltos los apunta el drain, antes de filtrar.
        if capabilityLevel < SyncCapability.accountLinksSince, changedColumns.contains("parent_account_id"),
           let account = model as? Account, account.parentAccountID != nil {
            SyncCapability.noteSuppressedAccountLink(account.shortcutID)
        }
        // Lo mismo con los cambios de monto «desde este mes» de una línea del flujo de caja (v3, UX 2.2 · L18-8).
        if capabilityLevel < SyncCapability.cashFlowAmountChangesSince, changedColumns.contains("amount_changes_raw"),
           let line = model as? CashFlowLine, line.amountChangesRaw != nil {
            SyncCapability.noteSuppressedCashFlowAmountChange(line.id)
        }
        // Y con el destino de un favorito de transferencia (v4, card da5d).
        if capabilityLevel < SyncCapability.favoriteDestinationSince, changedColumns.contains("destination_account_ref"),
           let favorite = model as? FavoritePayment, favorite.destinationAccount != nil, let syncID = favorite.syncID {
            SyncCapability.noteSuppressedFavoriteDestination(syncID)
        }
        // Y con el día de corte y los días de aviso de una tarjeta (v5, card nmtk): solo las que no están en su valor por
        // defecto, que es el NULL con el que nacen en el servidor.
        if capabilityLevel < SyncCapability.creditCardCycleSince,
           !changedColumns.isDisjoint(with: SyncCapability.creditCardCycleColumns),
           let account = model as? Account {
            var withValue: Set<String> = []
            if account.creditCardStatementDay != nil { withValue.insert("credit_card_statement_day") }
            if account.creditCardReminderDaysBefore != 0 { withValue.insert("credit_card_reminder_days_before") }
            SyncCapability.noteSuppressedCreditCardCycle(account.shortcutID, columns: withValue.intersection(changedColumns))
        }
        // Y con la categoría que el grupo le puso al registro (v12, 2026-12-03).
        if capabilityLevel < SyncCapability.subcategoryFromGroupSince, changedColumns.contains("subcategory_from_group_id"),
           let item = model as? TransactionItem, item.subcategoryFromGroupID != nil, let syncID = item.syncID {
            SyncCapability.noteSuppressedSubcategoryFromGroup(syncID)
        }
        // Y con la receta de líneas de tu parte de un gasto de grupo (v6, Grupos B · card 1).
        if capabilityLevel < SyncCapability.splitLinesSince, changedColumns.contains("split_lines_raw"),
           let item = model as? TransactionItem, item.splitLinesRaw != nil, let syncID = item.syncID {
            SyncCapability.noteSuppressedSplitLines(syncID)
        }
        // Y con los límites del flujo de caja con pagos y en otra moneda (v8, 2026-11-20): solo las columnas con valor,
        // que es el NULL con el que nacen en el servidor.
        if capabilityLevel < SyncCapability.cashFlowLimitsSince,
           !changedColumns.isDisjoint(with: SyncCapability.cashFlowLimitColumns),
           let line = model as? CashFlowLine {
            var withValue: Set<String> = []
            if line.scheduledPaymentIDsRaw != nil { withValue.insert("scheduled_payment_ids_raw") }
            if line.limitExtraAmount != nil { withValue.insert("limit_extra_amount") }
            if line.limitCurrencyCode != nil { withValue.insert("limit_currency_code") }
            if line.limitForeignAmount != nil { withValue.insert("limit_foreign_amount") }
            SyncCapability.noteSuppressedCashFlowLimits(line.id, columns: withValue.intersection(changedColumns))
        }
        // Y con la compra en cuotas y el préstamo del banco (Cuotas 2.4): solo las columnas con valor, que es el NULL con
        // el que nacen en el servidor.
        if capabilityLevel < SyncCapability.cuotasSince,
           !changedColumns.isDisjoint(with: SyncCapability.installmentColumns),
           let item = model as? TransactionItem, let itemSyncID = item.syncID {
            var withValue: Set<String> = []
            if item.installmentCount != nil { withValue.insert("installment_count") }
            if item.installmentAnnualRate != nil { withValue.insert("installment_annual_rate") }
            if item.installmentFirstDueDate != nil { withValue.insert("installment_first_due_date") }
            SyncCapability.noteSuppressedInstallments(itemSyncID, columns: withValue.intersection(changedColumns))
        }
        if capabilityLevel < SyncCapability.cuotasSince,
           !changedColumns.isDisjoint(with: SyncCapability.loanColumns),
           let payment = model as? ScheduledPayment {
            var withValue: Set<String> = []
            if payment.loanPrincipal != nil { withValue.insert("loan_principal") }
            if payment.loanAnnualRate != nil { withValue.insert("loan_annual_rate") }
            if payment.loanInstallmentCount != nil { withValue.insert("loan_installment_count") }
            if payment.loanFirstDueDate != nil { withValue.insert("loan_first_due_date") }
            SyncCapability.noteSuppressedLoans(payment.id, columns: withValue.intersection(changedColumns))
        }
        // Y con la TREA y el vencimiento de una cuenta de ahorro (Metas 2.4, v17): por columna, solo las que tienen valor.
        if capabilityLevel < SyncCapability.metasSince,
           !changedColumns.isDisjoint(with: SyncCapability.savingsYieldColumns),
           let account = model as? Account {
            var withValue: Set<String> = []
            if account.annualYieldRate != nil { withValue.insert("annual_yield_rate") }
            if account.termDepositMaturity != nil { withValue.insert("term_deposit_maturity") }
            SyncCapability.noteSuppressedSavingsYields(account.shortcutID, columns: withValue.intersection(changedColumns))
        }
        // Y con la meta de la que salió un gasto (Metas 2.4, v17).
        if capabilityLevel < SyncCapability.metasSince, changedColumns.contains("meta_ref"),
           let item = model as? TransactionItem, item.metaRef != nil, let itemSyncID = item.syncID {
            SyncCapability.noteSuppressedMetaRef(itemSyncID)
        }
        // Y con las cuotas adelantadas (card YAL-598, v19).
        if capabilityLevel < SyncCapability.cuotasAdelantoSince, changedColumns.contains("installment_prepaid_count"),
           let item = model as? TransactionItem, item.installmentPrepaidCount != nil, let itemSyncID = item.syncID {
            SyncCapability.noteSuppressedInstallmentPrepaid(itemSyncID)
        }
        // Y con la unión entre un gasto y sus devoluciones (card YAL-920, v20).
        if capabilityLevel < SyncCapability.devolucionesSince, changedColumns.contains("refund_bag_id"),
           let item = model as? TransactionItem, item.refundBagID != nil, let itemSyncID = item.syncID {
            SyncCapability.noteSuppressedRefundBag(itemSyncID)
        }
        // Y la meta ENTERA (Metas 2.4, v17): la tabla no existe para el backend.
        if !emission.exists(at: capabilityLevel), let goal = model as? SavingsGoal {
            SyncCapability.noteSuppressedSavingsGoal(goal.id)
        }
        // Y con la venta en cuotas (Ventas en cuotas 2.4): solo las columnas con valor.
        if capabilityLevel < SyncCapability.ventasCuotasSince,
           !changedColumns.isDisjoint(with: SyncCapability.saleColumns),
           let payment = model as? ScheduledPayment {
            var withValue: Set<String> = []
            if payment.saleTotal != nil { withValue.insert("sale_total") }
            if payment.saleInstallmentCount != nil { withValue.insert("sale_installment_count") }
            if payment.saleFirstDueDate != nil { withValue.insert("sale_first_due_date") }
            if payment.saleCountsAs != nil { withValue.insert("sale_counts_as") }
            if payment.salePersonZoneID != nil { withValue.insert("sale_person_zone_id") }
            SyncCapability.noteSuppressedSales(payment.id, columns: withValue.intersection(changedColumns))
        }
        // Y con lo que la Bandeja unió al llegar (v11, 2026-11-24).
        if capabilityLevel < SyncCapability.inboxJoinRecordSince, changedColumns.contains("join_record_raw"),
           let draft = model as? InboxDraft, draft.joinRecordRaw != nil, let draftSyncID = draft.syncID {
            SyncCapability.noteSuppressedInboxJoinRecord(draftSyncID)
        }
        // Y con el grupo elegido de un borrador de la Bandeja (v13, 2026-12-04).
        if capabilityLevel < SyncCapability.inboxChosenGroupSince, changedColumns.contains("chosen_group_id"),
           let draft = model as? InboxDraft, draft.chosenGroupID != nil, let draftSyncID = draft.syncID {
            SyncCapability.noteSuppressedInboxChosenGroup(draftSyncID)
        }
        // Y con lo que propuso Yala IA en un pendiente (v21, YAL-937).
        if capabilityLevel < SyncCapability.inboxAISuggestionSince, changedColumns.contains("ai_suggestion_raw"),
           let draft = model as? InboxDraft, draft.aiSuggestionRaw != nil, let draftSyncID = draft.syncID {
            SyncCapability.noteSuppressedInboxAISuggestion(draftSyncID)
        }
        // Y con el límite de una tarjeta (v10, 2026-11-22).
        if capabilityLevel < SyncCapability.creditLimitSince, changedColumns.contains("credit_limit"),
           let account = model as? Account, account.creditLimit != nil {
            SyncCapability.noteSuppressedCreditLimit(account.shortcutID)
        }
        // Y con las reglas de captura de una cuenta (v9, 2026-11-21).
        if capabilityLevel < SyncCapability.captureRulesSince, changedColumns.contains("capture_rules_raw"),
           let account = model as? Account, account.captureRulesRaw != nil {
            SyncCapability.noteSuppressedCaptureRules(account.shortcutID)
        }
        // Y con el logo propio de un pago planificado (v7, 2026-11-20).
        if capabilityLevel < SyncCapability.customLogoSince, changedColumns.contains("custom_logo_ref"),
           let payment = model as? ScheduledPayment, payment.customLogoRef != nil {
            SyncCapability.noteSuppressedCustomLogo(payment.id)
        }
        // Y con el logo del catálogo de un pago planificado (v14, 2026-12-06).
        if capabilityLevel < SyncCapability.brandLogoSince, changedColumns.contains("brand_logo_id"),
           let payment = model as? ScheduledPayment, payment.brandLogoID != nil {
            SyncCapability.noteSuppressedBrandLogo(payment.id)
        }
        // Y con la regla del límite de un presupuesto (v15, 2026-12-10): solo las que no están en su valor por defecto
        // («fijo» y 0), que es el NULL con el que nacen en el servidor.
        if capabilityLevel < SyncCapability.budgetLimitRuleSince,
           !changedColumns.isDisjoint(with: SyncCapability.budgetLimitRuleColumns),
           let budget = model as? Budget {
            let withValue = BudgetLimitRuleWire.columnsWithValue(rule: budget.limitRule,
                                                                 percent: budget.limitRulePercent)
            SyncCapability.noteSuppressedBudgetLimitRule(budget.id, columns: withValue.intersection(changedColumns))
        }
        // 1) Índices de grupo desde los emisores: group_key → [columnas], y columna → group_key.
        var columnsByGroup: [String: [String]] = [:]
        var groupByColumn: [String: String] = [:]
        for emitter in emitters {
            guard let group = emitter.group else { continue }
            columnsByGroup[group, default: []].append(emitter.column)
            groupByColumn[emitter.column] = group
        }

        // 2) Expansión del invariante: toda columna tocada que pertenezca a un grupo arrastra el grupo
        //    ENTERO. `targetColumns` = tocadas ∪ (columnas de los grupos tocados).
        var touchedGroups: Set<String> = []
        for column in changedColumns {
            if let group = groupByColumn[column] { touchedGroups.insert(group) }
        }
        var targetColumns = changedColumns
        for group in touchedGroups {
            for column in columnsByGroup[group] ?? [] { targetColumns.insert(column) }
        }

        // 3) Construir `fields` para las columnas objetivo (leyendo el estado ACTUAL del modelo).
        var fields: [String: CanonValue] = [:]
        for emitter in emitters where targetColumns.contains(emitter.column) {
            fields[emitter.column] = emitter.build(model, calendar)
        }

        // 4) Guard client-side del invariante (RED defensiva §d.4bis): tras la expansión, todo grupo
        //    tocado debe tener TODAS sus columnas en `fields`. Si no, es un bug del emisor → canario.
        for group in touchedGroups {
            let groupColumns = columnsByGroup[group] ?? []
            let present = groupColumns.filter { fields[$0] != nil }.count
            if present != groupColumns.count {
                CloudSyncBreadcrumb.coherenceGroupPartial(entity: emission.table, group: group)
                MetricsService.cloudSyncCoherenceGroupPartial(entity: emission.table, group: group)
            }
        }

        // 5) `field_hlcs`: unidad de cada columna que VIAJARÁ en `fields` = su grupo, si no la columna
        //    misma. Todas las unidades reciben el mismo `hlc` de la transacción.
        //    §d.4bis (MODO-NUBE-ARQUITECTURA:487): "field_hlcs con SOLO las unidades cuyas columnas están
        //    en `fields`". El codec OMITE del wire toda `.uuidArray` VACÍA **SINGLETON** (§d.1/O8 —
        //    sin-filtro ≠ null ≠ []) → esa columna NO está en el `fields` que viaja → su unidad NO debe ir
        //    en `field_hlcs`. Derivar las unidades de `fields.keys` a secas embarcaba un unit huérfano
        //    (p.ej. "tag_refs" en un insert sin tags) sin columna en el wire: el Worker
        //    (`validateUpsertShape` solo valida fields→field_hlcs, no el reverso) lo ACEPTA y el RPC
        //    avanzaría el reloj de esa unidad SIN valor → rechazo espurio de un update legítimo posterior
        //    de OTRO device (LWW por unidad). Excluir aquí las columnas que el codec omitirá reproduce el
        //    contrato del wire. Una `.uuidArray` vacía DENTRO de un grupo SÍ viaja (`[]` explícito,
        //    DIFERIDOS #25 opción 1) → su unidad SÍ cuenta (el skip es solo-singleton).
        var units: Set<String> = []
        for (column, value) in fields {
            if case .uuidArray(let ids) = value, ids.isEmpty, groupByColumn[column] == nil {
                continue  // singleton vacía: el codec la OMITE → no viaja
            }
            units.insert(groupByColumn[column] ?? column)
        }
        var fieldHlcs: [String: String] = [:]
        for unit in units { fieldHlcs[unit] = hlc }

        return Result(fields: fields, fieldHlcs: fieldHlcs)
    }
}
