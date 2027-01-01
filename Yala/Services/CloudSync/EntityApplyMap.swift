//
//  EntityApplyMap.swift
//  Yala
//
//  Mapa DECLARATIVO INVERSO de `EntityEmissionMap` (Modo Nube, incremento I8f-1): por entidad CABLEADA,
//  `columna Postgres → ColumnApplier` que decodifica el valor de wire (`WireValue`) y lo ESCRIBE en el
//  `@Model` local. Es el consumidor del pull (§d.6, D-7). Cobertura: las 16 entidades de dominio (I12
//  completa) — las 6 originales por `syncID` sintético, las 10 restantes por su UUID EXISTENTE
//  (`Account.shortcutID`/`Subcategory.shortcutID`; `.id` en el resto). Solo un `entity_type` fuera del
//  manifest (drift futuro) caería en cuarentena (`isWired` → false). La tabla → `EntityApply` la resuelve
//  el dispatch de `SyncApplyEngine`, espejo invertido de `EntityEmissionMap.table(forClass:)`.
//
//  REGLAS (§d.7, D-7):
//   - **money/rate**: STRING decimal o número JSON → `Double` (`WireValueDecoder.double`). VERBATIM: el
//     grupo de coherencia `money` viaja entero y es AUTORITATIVO → JAMÁS `recalculatePreferredCurrency`
//     (machacaría el snapshot remoto — el "número mal convertido").
//   - **timestamps**: texto ISO → `Date` (`WireValueDecoder.date`, parse entero D-2c).
//   - **`local_day`**: derivada de `date` (no hay storage local) → NO tiene applier (se ignora).
//   - **refs**: `category_ref`/`approved_transaction_ref` → por `syncID`; `account_ref`/`subcategory_ref`
//     → por `shortcutID`; `scheduled_payment_ref` → `scheduledPaymentID` (String local, uppercase). Ref
//     que NO resuelve → `nil` + breadcrumb `applyDanglingRef` (NO canario: esperado con 6 entidades
//     cableadas; el CSV mirror preserva). Fetchers CONCRETOS por tipo (regla inviolable `#Predicate`). Un
//     destino que NO SE DEJA LEER no es un destino que no está: la lectura lanza y la página no se aplica.
//   - **tag_refs**: `[UUID]` del wire → `[Tag]` locales (`setTags`, dual-write M2M+CSV) y LUEGO el CSV se
//     sobrescribe con los UUIDs del WIRE COMPLETOS (no el subset resuelto) — CSV-first auto-cura cuando
//     el Tag llegue (gotcha CSV-stale del repo: el wire ES la verdad).
//   - **null explícito** → `nil` (columnas opcionales); **key ausente** → no se toca (el apply itera solo
//     las columnas presentes en `fields`).
//
//  `@MainActor`: los appliers/fetchers manipulan `@Model`/`ModelContext` (regla inviolable del repo).
//

import Foundation
import SwiftData

// MARK: - ColumnApplier / EntityApply

/// Aplicador de UNA columna: decodifica el `WireValue` y lo setea en el `@Model`. LANZA si una lectura de la que
/// depende (el destino de una ref, su registro `SyncDanglingRef`, los destinos M2M) no se deja leer: la página entera
/// no se aplica (rollback en `applyPage`/`drainQuarantineOnce`, los dos únicos llamadores) en vez de escribir un `nil`
/// o un `[]` que no es verdad.
@MainActor
struct ColumnApplier<Model: AnyObject> {
    let apply: (Model, WireValue, ModelContext) throws -> Void
    /// Columna de dinero o tasa (`Apply.moneyReq`/`moneyOpt`): la que el emisor rechaza si no es finita. Un delta
    /// que trae aquí un no finito no se aplica: va a cuarentena (`EntityApply.nonFiniteMoneyColumns`).
    let isMoney: Bool
    init(isMoney: Bool = false, _ apply: @escaping (Model, WireValue, ModelContext) throws -> Void) {
        self.isMoney = isMoney
        self.apply = apply
    }
}

/// Proyección inversa de una entidad cableada: tabla, factory born-remote, setter de `syncID`, fetch por
/// identidad, ancla de contenido (para la fila testigo `SyncIdentity`), el mapa columna→group (LWW
/// por-unidad, reusado de `EntityEmissionMap`) y los appliers por columna.
@MainActor
struct EntityApply<Model: PersistentModel> {
    let table: String
    /// NOMBRE DE CLASE (`SyncEntityType.*`, ej. `"TransactionItem"`) para la fila testigo `SyncIdentity`
    /// del born-remote (D-8). Distinto de `table` (Postgres) — invariante de rebind.
    let entityTypeName: String
    let make: (ModelContext) -> Model
    let setSyncID: (Model, UUID) -> Void
    /// Búsqueda de la fila por su id de sync. LANZA si no se puede leer: en el apply «no pude buscar» no es
    /// «no hay fila» (un tombstone se daría por hecho; un upsert crearía un duplicado).
    let fetchBySyncID: (UUID, ModelContext) throws -> Model?
    let anchor: (Model) -> String
    let groupByColumn: [String: String]
    let appliers: [String: ColumnApplier<Model>]

    /// Unidad de coherencia de una columna = su grupo (si lo tiene) o la columna misma (singleton). Para
    /// el guard LWW por-unidad del apply (D-1).
    func unit(for column: String) -> String { groupByColumn[column] ?? column }

    /// Columnas de dinero o tasa de `fields` cuyo valor no es finito, ordenadas. Vacío = el delta se puede aplicar.
    /// Con alguna, el apply manda el delta ENTERO a cuarentena (ticket `wire-decoder-accepts-non-finite-money`):
    /// aplicarlo sin esa columna dejaría un born-remote en 0 o un grupo `money` mezclado, y con ella el valor
    /// rompería cualquier total y no podría volver a subir (`Canonc1Codec` lo rechaza al emitir).
    func nonFiniteMoneyColumns(in fields: [String: WireValue]) -> [String] {
        fields.compactMap { column, value in
            guard let applier = appliers[column], applier.isMoney,
                  WireValueDecoder.isNonFiniteNumber(value) else { return nil }
            return column
        }.sorted()
    }
}

// MARK: - Factories de applier (reducen boilerplate; ReferenceWritableKeyPath concreto)

@MainActor
private enum Apply {
    /// money/rate → `Double` requerido (columna non-optional). `null`/no-parseable → no toca (default). Un no
    /// finito no llega aquí: el apply cuarentena el delta antes (`isMoney`).
    static func moneyReq<M>(_ kp: ReferenceWritableKeyPath<M, Double>) -> ColumnApplier<M> {
        ColumnApplier(isMoney: true) { m, v, _ in if let d = WireValueDecoder.double(v) { m[keyPath: kp] = d } }
    }
    /// money → `Double?` (columna optional). `null` → `nil`; número/string → valor. Un no finito, como arriba.
    static func moneyOpt<M>(_ kp: ReferenceWritableKeyPath<M, Double?>) -> ColumnApplier<M> {
        ColumnApplier(isMoney: true) { m, v, _ in m[keyPath: kp] = WireValueDecoder.double(v) }
    }
    /// confidence (`Double?` almacenado, TEXT en el wire) → `Double?`.
    static func doubleTextOpt<M>(_ kp: ReferenceWritableKeyPath<M, Double?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.double(v) }
    }
    static func stringReq<M>(_ kp: ReferenceWritableKeyPath<M, String>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in if let s = WireValueDecoder.string(v) { m[keyPath: kp] = s } }
    }
    static func textOpt<M>(_ kp: ReferenceWritableKeyPath<M, String?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.string(v) }
    }
    static func boolReq<M>(_ kp: ReferenceWritableKeyPath<M, Bool>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in if let b = WireValueDecoder.bool(v) { m[keyPath: kp] = b } }
    }
    /// bool → `Bool?` (columna optional, ej. `GroupBridgePreference.bridgeOverride`). `null` → `nil`.
    static func boolOpt<M>(_ kp: ReferenceWritableKeyPath<M, Bool?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.bool(v) }
    }
    /// uuid → `UUID?` crudo (no se resuelve a un objeto). `null` o un string que no es UUID → `nil`. Para un enlace
    /// que se guarda como UUID y no como relación (`Account.parentAccountID`): no hay nada que resolver ni que
    /// apuntar como colgado, el UUID se conserva aunque el destino no haya llegado.
    static func uuidOpt<M>(_ kp: ReferenceWritableKeyPath<M, UUID?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.uuid(v) }
    }
    static func intReq<M>(_ kp: ReferenceWritableKeyPath<M, Int>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in if let i = WireValueDecoder.int(v) { m[keyPath: kp] = i } }
    }
    static func intOpt<M>(_ kp: ReferenceWritableKeyPath<M, Int?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.int(v) }
    }
    /// int → `Int` donde NULL significa 0 (el emisor manda 0 como NULL para casar con las filas que nacieron sin la
    /// columna). Un valor que no es entero tampoco pisa nada.
    static func intNullAsZero<M>(_ kp: ReferenceWritableKeyPath<M, Int>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in
            if case .null = v { m[keyPath: kp] = 0 } else if let i = WireValueDecoder.int(v) { m[keyPath: kp] = i }
        }
    }
    static func dateReq<M>(_ kp: ReferenceWritableKeyPath<M, Date>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in if let d = WireValueDecoder.date(v) { m[keyPath: kp] = d } }
    }
    /// Como `dateReq`, pero si la fecha local es la misma al milisegundo se queda la local. El servidor guarda milisegundos
    /// y el cambio propio también vuelve a bajar: aplicarlo recortaría una fecha cuyos bits exactos identifican al borrador
    /// (`ClaveBorrador`), y su tarjeta y su aviso se quedaban sin cerrar (YAL-833); y al movimiento importado, que «Deshacer
    /// importación» ya no encontraba (YAL-834). Lo que sube es idéntico con las dos.
    static func dateReqKeepingLocalPrecision<M>(_ kp: ReferenceWritableKeyPath<M, Date>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in
            guard let d = WireValueDecoder.date(v),
                  CanonicalTime.physicalMillis(from: d) != CanonicalTime.physicalMillis(from: m[keyPath: kp]) else { return }
            m[keyPath: kp] = d
        }
    }
    static func dateOpt<M>(_ kp: ReferenceWritableKeyPath<M, Date?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.date(v) }
    }
    static func stringArrayReq<M>(_ kp: ReferenceWritableKeyPath<M, [String]>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.stringArray(v) ?? [] }
    }
    /// text[] del wire → CSV `String?` local (inverso EXACTO de `Emit.csvTextArray`). `null` → `nil`;
    /// array → `join(",")` (array vacío `[]` → `""`, distinto de `nil`). Ej. Budget.natures/alertThresholds,
    /// ScheduledPayment.selectedWeekdays.
    static func csvOpt<M>(_ kp: ReferenceWritableKeyPath<M, String?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in
            if let arr = WireValueDecoder.stringArray(v) { m[keyPath: kp] = arr.joined(separator: ",") }
            else { m[keyPath: kp] = nil }  // null → nil (columna opcional puesta a NULL)
        }
    }
    /// text[] del wire → CSV `String` NO-opcional local. `null` → `""` (no puede ser nil; ej.
    /// ScheduledPayment.skippedDatesRaw, default `""`); array → `join(",")`.
    static func csvReq<M>(_ kp: ReferenceWritableKeyPath<M, String>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = (WireValueDecoder.stringArray(v) ?? []).joined(separator: ",") }
    }
    /// FK guardada como `String?` local (`scheduledPaymentID`) — uuid del wire → uuidString (uppercase
    /// local-convention de Foundation); `null`/no-uuid → `nil`.
    static func refUUIDStringOpt<M>(_ kp: ReferenceWritableKeyPath<M, String?>) -> ColumnApplier<M> {
        ColumnApplier { m, v, _ in m[keyPath: kp] = WireValueDecoder.uuid(v)?.uuidString }
    }
}

// MARK: - EntityApplyMap

@MainActor
enum EntityApplyMap {

    // MARK: tx_items — TransactionItem

    static let transactionItem = EntityApply<TransactionItem>(
        table: "tx_items",
        entityTypeName: SyncEntityType.transactionItem,
        make: { ctx in
            let m = TransactionItem(date: .now, amount: 0, currencyCode: "USD")
            ctx.insert(m)
            return m
        },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findTransactionItem(bySyncID: $0, context: $1) },
        anchor: { m in
            SyncContentAnchor.transactionItem(
                createdAt: m.createdAt, date: m.date, amount: m.amount,
                currencyCode: m.currencyCode, accountShortcutID: m.account?.shortcutID
            )
        },
        groupByColumn: EntityEmissionMap.transactionItem.groupByColumn,
        appliers: [
            "date": Apply.dateReq(\.date),
            // "local_day" → derivada de `date`, sin storage local (D-7): sin applier → se ignora.
            "amount": Apply.moneyReq(\.amount),
            "currency_code": Apply.stringReq(\.currencyCode),
            "note": Apply.textOpt(\.note),
            "category_ref": ColumnApplier { m, v, ctx in
                m.category = try resolveRef(v, entity: "tx_items", column: "category_ref",
                                        rowSyncID: m.syncID, context: ctx) {
                    try findCategory(bySyncID: $0, context: ctx)
                }
            },
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "tx_items", column: "subcategory_ref",
                                           rowSyncID: m.syncID, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "account_ref": ColumnApplier { m, v, ctx in
                m.account = try resolveRef(v, entity: "tx_items", column: "account_ref",
                                       rowSyncID: m.syncID, context: ctx) {
                    try findAccount(byShortcutID: $0, context: ctx)
                }
            },
            "tag_refs": ColumnApplier { m, v, ctx in try applyTagRefs(v, into: m, setter: { m.setTags(from: $0) },
                                                                  csv: { m.tagIDs = $0 }, context: ctx) },
            "amount_in_preferred_currency": Apply.moneyReq(\.amountInPreferredCurrency),
            "preferred_currency_code": Apply.stringReq(\.preferredCurrencyCode),
            "exchange_rate": Apply.moneyReq(\.exchangeRate),
            "is_exchange_rate_provisional": Apply.boolReq(\.isExchangeRateProvisional),
            "need_override": Apply.textOpt(\.needOverride),
            "scheduled_payment_ref": Apply.refUUIDStringOpt(\.scheduledPaymentID),
            "balance_adjustment_type": Apply.textOpt(\.balanceAdjustmentType),
            "transfer_pair_id": Apply.textOpt(\.transferPairID),
            "split_expense_id": Apply.textOpt(\.splitExpenseID),
            "split_group_zone_id": Apply.textOpt(\.splitGroupZoneID),
            "split_settlement_id": Apply.textOpt(\.splitSettlementID),
            "split_total_amount": Apply.moneyOpt(\.splitTotalAmount),
            "split_type": Apply.textOpt(\.splitType),
            "split_my_value": Apply.moneyOpt(\.splitMyValue),
            "split_divisor": Apply.moneyOpt(\.splitDivisor),
            // «Deshacer importación» reconoce lo que creó por esta fecha exacta (YAL-834). Lo que la app apunta sola (patas de
            // Grupos, ajustes, transferencias, intereses) sí la recorta: de dos copias, cada teléfono decide por ella cuál se
            // queda (`survivorFirst`, `InteresCuotasLogic.reconciliar`) y todos tienen que ver la misma. Una transferencia
            // importada se deshace igual, por el milisegundo.
            "created_at": ColumnApplier { m, v, ctx in
                let puedeTenerCopias = m.splitExpenseID != nil || m.splitSettlementID != nil
                    || m.balanceAdjustmentType != nil || m.metaRef != nil
                let applier: ColumnApplier<TransactionItem> = puedeTenerCopias
                    ? Apply.dateReq(\.createdAt) : Apply.dateReqKeepingLocalPrecision(\.createdAt)
                try applier.apply(m, v, ctx)
            },
            "split_lines_raw": Apply.textOpt(\.splitLinesRaw),
            // La categoría que el grupo le puso al registro (`since: 12`): solo llega si este teléfono pidió `v12`. Con la
            // key presente manda el servidor, también con NULL.
            "subcategory_from_group_id": Apply.textOpt(\.subcategoryFromGroupID),
            // La compra en cuotas (`since: Cuotas 2.4`): con la key presente manda el servidor, también con NULL (se
            // quitaron las cuotas). La TEA pasa por el factory de dinero para que un no finito vaya a cuarentena.
            "installment_count": Apply.intOpt(\.installmentCount),
            "installment_annual_rate": Apply.moneyOpt(\.installmentAnnualRate),
            "installment_first_due_date": Apply.dateOpt(\.installmentFirstDueDate),
            // Las cuotas adelantadas (`since: 19`, card YAL-598): con la key presente manda el servidor, también con NULL.
            "installment_prepaid_count": Apply.intOpt(\.installmentPrepaidCount),
            // La unión con las devoluciones (`since: 20`): con la key presente manda el servidor, también con NULL (se quitó).
            "refund_bag_id": Apply.textOpt(\.refundBagID),
            // De qué meta salió el gasto (`since: Metas 2.4`): con la key presente manda el servidor, también con NULL.
            "meta_ref": Apply.textOpt(\.metaRef),
        ]
    )

    // MARK: inbox_drafts — InboxDraft

    static let inboxDraft = EntityApply<InboxDraft>(
        table: "inbox_drafts",
        entityTypeName: SyncEntityType.inboxDraft,
        make: { ctx in let m = InboxDraft(); ctx.insert(m); return m },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findInboxDraft(bySyncID: $0, context: $1) },
        anchor: { m in
            SyncContentAnchor.inboxDraft(
                createdAt: m.createdAt, sourceTypeRaw: m.sourceTypeRaw, rawText: m.rawText
            )
        },
        groupByColumn: EntityEmissionMap.inboxDraft.groupByColumn,
        appliers: [
            "note": Apply.stringReq(\.note),
            "amount": Apply.moneyOpt(\.amount),
            "date": Apply.dateOpt(\.date),
            "account_ref": ColumnApplier { m, v, ctx in
                m.account = try resolveRef(v, entity: "inbox_drafts", column: "account_ref",
                                       rowSyncID: m.syncID, context: ctx) {
                    try findAccount(byShortcutID: $0, context: ctx)
                }
            },
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "inbox_drafts", column: "subcategory_ref",
                                           rowSyncID: m.syncID, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "tag_refs": ColumnApplier { m, v, ctx in try applyTagRefs(v, into: m, setter: { m.setTags(from: $0) },
                                                                  csv: { m.tagIDs = $0 }, context: ctx) },
            "approved_transaction_ref": ColumnApplier { m, v, ctx in
                m.approvedTransaction = try resolveRef(v, entity: "inbox_drafts", column: "approved_transaction_ref",
                                                   rowSyncID: m.syncID, context: ctx) {
                    try findTransactionItem(bySyncID: $0, context: ctx)
                }
            },
            "source_type_raw": Apply.stringReq(\.sourceTypeRaw),
            "raw_text": Apply.textOpt(\.rawText),
            "evidence": Apply.textOpt(\.evidence),
            "confidence_amount": Apply.doubleTextOpt(\.confidenceAmount),
            "confidence_date": Apply.doubleTextOpt(\.confidenceDate),
            "confidence_merchant": Apply.doubleTextOpt(\.confidenceMerchant),
            "confidence_subcategory": Apply.doubleTextOpt(\.confidenceSubcategory),
            "needs_user_input": Apply.stringArrayReq(\.needsUserInput),
            "newly_created_tag_names": Apply.stringArrayReq(\.newlyCreatedTagNames),
            "status_raw": Apply.stringReq(\.statusRaw),
            "cached_account_name": Apply.textOpt(\.cachedAccountName),
            "cached_subcategory_name": Apply.textOpt(\.cachedSubcategoryName),
            "cached_category_color_hex": Apply.textOpt(\.cachedCategoryColorHex),
            "cached_subcategory_icon": Apply.textOpt(\.cachedSubcategoryIcon),
            "cached_currency_code": Apply.textOpt(\.cachedCurrencyCode),
            // Lo que la Bandeja unió al llegar (`since: 11`): solo llega si este teléfono pidió `v11`. Con la key presente
            // manda el servidor, también con NULL (nada unido, o separado).
            "join_record_raw": Apply.textOpt(\.joinRecordRaw),
            // El grupo elegido de un borrador dejado para después (`since: 13`): solo llega si este teléfono pidió `v13`.
            // Con la key presente manda el servidor, también con NULL (el grupo se quitó).
            "chosen_group_id": Apply.textOpt(\.chosenGroupID),
            // Lo que propuso Yala IA (`since: 21`, YAL-937): solo llega si este teléfono pidió `v21`.
            "ai_suggestion_raw": Apply.textOpt(\.aiSuggestionRaw),
            "source_scheduled_payment_ref": Apply.refUUIDStringOpt(\.sourceScheduledPaymentID),
            "split_expense_id": Apply.textOpt(\.splitExpenseID),
            "split_group_zone_id": Apply.textOpt(\.splitGroupZoneID),
            "split_settlement_id": Apply.textOpt(\.splitSettlementID),
            "opt_in_personal_only": Apply.boolReq(\.optInPersonalOnly),
            "origin_reason_key": Apply.textOpt(\.originReasonKey),
            "origin_actor_name": Apply.textOpt(\.originActorName),
            "origin_group_name": Apply.textOpt(\.originGroupName),
            "created_at": Apply.dateReqKeepingLocalPrecision(\.createdAt),
            "updated_at_domain": Apply.dateReq(\.updatedAt),
        ]
    )

    // MARK: categories — Category

    static let category = EntityApply<Category>(
        table: "categories",
        entityTypeName: SyncEntityType.category,
        make: { ctx in
            let m = Category(name: "", colorHex: "#6366F1", isIncome: false, isDefaultSeed: false)
            ctx.insert(m)
            return m
        },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findCategory(bySyncID: $0, context: $1) },
        anchor: { SyncContentAnchor.category(name: $0.name) },
        groupByColumn: EntityEmissionMap.category.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "color_hex": Apply.stringReq(\.colorHex),
            "is_income": Apply.boolReq(\.isIncome),
            "is_default_seed": Apply.boolReq(\.isDefaultSeed),
            "is_visible": Apply.boolReq(\.isVisible),
            "sort_order": Apply.intReq(\.sortOrder),
            "icon_name": Apply.textOpt(\.iconName),
            "is_system": Apply.boolReq(\.isSystem),
        ]
    )

    // MARK: favorite_payments — FavoritePayment

    static let favoritePayment = EntityApply<FavoritePayment>(
        table: "favorite_payments",
        entityTypeName: SyncEntityType.favoritePayment,
        make: { ctx in let m = FavoritePayment(name: ""); ctx.insert(m); return m },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findFavoritePayment(bySyncID: $0, context: $1) },
        anchor: { m in
            SyncContentAnchor.favoritePayment(
                name: m.name, amount: m.amount, createdAt: m.createdAt, displayOrder: m.displayOrder
            )
        },
        groupByColumn: EntityEmissionMap.favoritePayment.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "transaction_type": Apply.stringReq(\.transactionType),
            "amount": Apply.moneyOpt(\.amount),
            "note": Apply.textOpt(\.note),
            "account_ref": ColumnApplier { m, v, ctx in
                m.account = try resolveRef(v, entity: "favorite_payments", column: "account_ref",
                                       rowSyncID: m.syncID, context: ctx) {
                    try findAccount(byShortcutID: $0, context: ctx)
                }
            },
            // Card da5d (`since: 4`): solo llega si este teléfono pidió `v4` (`SyncCapability`).
            "destination_account_ref": ColumnApplier { m, v, ctx in
                m.destinationAccount = try resolveRef(v, entity: "favorite_payments", column: "destination_account_ref",
                                                  rowSyncID: m.syncID, context: ctx) {
                    try findAccount(byShortcutID: $0, context: ctx)
                }
            },
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "favorite_payments", column: "subcategory_ref",
                                           rowSyncID: m.syncID, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "tag_refs": ColumnApplier { m, v, ctx in try applyTagRefs(v, into: m, setter: { m.setTags(from: $0) },
                                                                  csv: { m.tagIDs = $0 }, context: ctx) },
            "need_override": Apply.textOpt(\.needOverride),
            "currency_code": Apply.textOpt(\.currencyCode),
            "created_at": Apply.dateReq(\.createdAt),
            "display_order": Apply.intReq(\.displayOrder),
        ]
    )

    // MARK: merchant_memory — MerchantMemory

    static let merchantMemory = EntityApply<MerchantMemory>(
        table: "merchant_memory",
        entityTypeName: SyncEntityType.merchantMemory,
        make: { ctx in let m = MerchantMemory(merchantCanonical: ""); ctx.insert(m); return m },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findMerchantMemory(bySyncID: $0, context: $1) },
        anchor: { SyncContentAnchor.merchantMemory(merchantCanonical: $0.merchantCanonical) },
        groupByColumn: EntityEmissionMap.merchantMemory.groupByColumn,
        appliers: [
            "merchant_canonical": Apply.stringReq(\.merchantCanonical),
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "merchant_memory", column: "subcategory_ref",
                                           rowSyncID: m.syncID, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "count_approved": Apply.intReq(\.countApproved),
            "count_corrected": Apply.intReq(\.countCorrected),
            "last_approved_at": Apply.dateReq(\.lastApprovedAt),
            "aliases": Apply.stringArrayReq(\.aliases),
        ]
    )

    // MARK: exchange_rates — ExchangeRate

    static let exchangeRate = EntityApply<ExchangeRate>(
        table: "exchange_rates",
        entityTypeName: SyncEntityType.exchangeRate,
        make: { ctx in let m = ExchangeRate(dateKey: "", base: "USD", rates: Data()); ctx.insert(m); return m },
        setSyncID: { $0.syncID = $1 },
        fetchBySyncID: { try findExchangeRate(bySyncID: $0, context: $1) },
        anchor: { SyncContentAnchor.exchangeRate(dateKey: $0.dateKey, base: $0.base) },
        groupByColumn: EntityEmissionMap.exchangeRate.groupByColumn,
        appliers: [
            "date_key": Apply.stringReq(\.dateKey),
            "base": Apply.stringReq(\.base),
            "rates": ColumnApplier { m, v, _ in if let d = WireValueDecoder.jsonData(v) { m.rates = d } },
            "timestamp": Apply.dateOpt(\.timestamp),
        ]
    )

    // MARK: budgets — Budget (I12; identidad = `id`)

    static let budget = EntityApply<Budget>(
        table: "budgets",
        entityTypeName: SyncEntityType.budget,
        make: { ctx in let m = Budget(currencyCode: "USD", limitAmount: 0); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findBudget(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.budget.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "currency_code": Apply.stringReq(\.currencyCode),
            "limit_amount": Apply.moneyReq(\.limitAmount),
            "category_id": ColumnApplier { m, v, ctx in
                m.category = try resolveRef(v, entity: "budgets", column: "category_id",
                                        rowSyncID: m.id, context: ctx) {
                    try findCategory(bySyncID: $0, context: ctx)
                }
            },
            "period_type": Apply.stringReq(\.periodType),
            "start_date": Apply.dateOpt(\.startDate),
            "end_date": Apply.dateOpt(\.endDate),
            "natures": Apply.csvOpt(\.natures),
            // uuid[] M2M mirrors: resuelve por `shortcutID` (subcat/account) o `id` (tags) → M2M para el
            // cascade .nullify + CSV = wire COMPLETO (SSOT; CSV-first auto-cura cuando el destino llegue).
            "subcategory_ids": ColumnApplier { m, v, ctx in
                try applyUUIDArrayRefs(v, fetch: { try findSubcategories(byShortcutIDs: $0, context: $1) },
                                   setM2M: { m.subcategories = $0 }, csv: { m.subcategoryIDs = $0 }, context: ctx)
            },
            "account_ids": ColumnApplier { m, v, ctx in
                try applyUUIDArrayRefs(v, fetch: { try findAccounts(byShortcutIDs: $0, context: $1) },
                                   setM2M: { m.accounts = $0 }, csv: { m.accountIDs = $0 }, context: ctx)
            },
            "tag_refs": ColumnApplier { m, v, ctx in
                try applyTagRefs(v, into: m, setter: { m.tags = $0 }, csv: { m.tagIDs = $0 }, context: ctx)
            },
            "is_active": Apply.boolReq(\.isActive),
            "created_at": Apply.dateReq(\.createdAt),
            "is_favorite": Apply.boolReq(\.isFavorite),
            "favorite_order": Apply.intReq(\.favoriteOrder),
            "alert_enabled": Apply.boolReq(\.alertEnabled),
            "alert_thresholds": Apply.csvOpt(\.alertThresholds),
            "include_shared_expenses": Apply.boolReq(\.includeSharedExpenses),
            // La regla del límite (`since: 15`): solo llega si este teléfono pidió `v15`. Con la key presente manda el
            // servidor, también con NULL, que es «fijo» y 0 (la vuelta a fijo de otro teléfono). Una regla que esta
            // versión no entiende se guarda tal cual: `LimiteDelPresupuesto.Regla(guardada:)` la lee como fijo.
            "limit_rule": ColumnApplier { m, v, _ in
                m.limitRule = BudgetLimitRuleWire.ruleFromWire(WireValueDecoder.string(v))
            },
            "limit_rule_percent": ColumnApplier(isMoney: true) { m, v, _ in
                m.limitRulePercent = BudgetLimitRuleWire.percentFromWire(WireValueDecoder.double(v))
            },
        ]
    )

    // MARK: scheduled_payments — ScheduledPayment (I12; identidad = `id`)

    static let scheduledPayment = EntityApply<ScheduledPayment>(
        table: "scheduled_payments",
        entityTypeName: SyncEntityType.scheduledPayment,
        make: { ctx in
            let m = ScheduledPayment(name: "", amount: 0, currencyCode: "USD", nextDueDate: .now)
            ctx.insert(m)
            return m
        },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findScheduledPayment(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.scheduledPayment.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "note": Apply.textOpt(\.note),
            "amount": Apply.moneyReq(\.amount),
            "currency_code": Apply.stringReq(\.currencyCode),
            "is_variable_amount": Apply.boolReq(\.isVariableAmount),
            "transaction_type": Apply.stringReq(\.transactionType),
            "account_ref": ColumnApplier { m, v, ctx in
                m.account = try resolveRef(v, entity: "scheduled_payments", column: "account_ref",
                                       rowSyncID: m.id, context: ctx) {
                    try findAccount(byShortcutID: $0, context: ctx)
                }
            },
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "scheduled_payments", column: "subcategory_ref",
                                           rowSyncID: m.id, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "tag_refs": ColumnApplier { m, v, ctx in
                try applyTagRefs(v, into: m, setter: { m.setTags(from: $0) }, csv: { m.tagIDs = $0 }, context: ctx)
            },
            "need_override": Apply.textOpt(\.needOverride),
            "is_recurring": Apply.boolReq(\.isRecurring),
            "recurrence_type": Apply.stringReq(\.recurrenceType),
            "recurrence_interval": Apply.intReq(\.recurrenceInterval),
            "next_due_date": Apply.dateReq(\.nextDueDate),
            "day_of_month": Apply.intOpt(\.dayOfMonth),
            "selected_weekdays": Apply.csvOpt(\.selectedWeekdays),
            "yearly_month": Apply.intOpt(\.yearlyMonth),
            "yearly_day": Apply.intOpt(\.yearlyDay),
            "end_date": Apply.dateOpt(\.endDate),
            "payment_category": Apply.stringReq(\.paymentCategory),
            "notify_on_due_date": Apply.boolReq(\.notifyOnDueDate),
            "notify_days_before": Apply.intReq(\.notifyDaysBefore),
            "is_active": Apply.boolReq(\.isActive),
            "created_at": Apply.dateReq(\.createdAt),
            "last_paid_date": Apply.dateOpt(\.lastPaidDate),
            "skipped_dates_raw": Apply.csvReq(\.skippedDatesRaw),
            "group_zone_id": Apply.textOpt(\.groupZoneID),
            "split_total_amount": Apply.moneyOpt(\.splitTotalAmount),
            "split_type": Apply.textOpt(\.splitType),
            "split_participant_ids_raw": Apply.textOpt(\.splitParticipantIDsRaw),
            "split_values_raw": Apply.textOpt(\.splitValuesRaw),
            // Logo propio (2026-11-20): una referencia NUEVA suelta la foto que había, y `PagoLogoPropioSync` baja la
            // nueva. La misma (el eco de lo que este teléfono subió) no toca nada.
            "custom_logo_ref": ColumnApplier { m, v, _ in
                let ref = WireValueDecoder.string(v)
                guard ref != m.customLogoRef else { return }
                m.customLogoRef = ref
                m.customLogoData = nil
            },
            // Logo del catálogo elegido a mano (`since: 14`): solo llega si este teléfono pidió `v14`. Con la key presente
            // manda el servidor, también con NULL (volvió a automático). La foto propia no se toca: si la hay, se pinta.
            "brand_logo_id": Apply.textOpt(\.brandLogoID),
            // El préstamo del banco (`since: Cuotas 2.4`): con la key presente manda el servidor, también con NULL.
            "loan_principal": Apply.moneyOpt(\.loanPrincipal),
            "loan_annual_rate": Apply.moneyOpt(\.loanAnnualRate),
            "loan_installment_count": Apply.intOpt(\.loanInstallmentCount),
            "loan_first_due_date": Apply.dateOpt(\.loanFirstDueDate),
            // La venta en cuotas (`since: 18`): con la key presente manda el servidor, también con NULL.
            "sale_total": Apply.moneyOpt(\.saleTotal),
            "sale_installment_count": Apply.intOpt(\.saleInstallmentCount),
            "sale_first_due_date": Apply.dateOpt(\.saleFirstDueDate),
            "sale_counts_as": Apply.textOpt(\.saleCountsAs),
            "sale_person_zone_id": Apply.textOpt(\.salePersonZoneID),
        ]
    )

    // MARK: accounts — Account (I12 commit B; identidad = `shortcutID`)

    static let account = EntityApply<Account>(
        table: "accounts",
        entityTypeName: SyncEntityType.account,
        make: { ctx in
            let m = Account(name: "", currencyCode: "USD", colorHex: "#6366F1",
                            iconName: "creditcard", type: "checking")
            ctx.insert(m)
            return m
        },
        setSyncID: { $0.shortcutID = $1 },
        fetchBySyncID: { try findAccount(byShortcutID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.shortcutID) },
        groupByColumn: EntityEmissionMap.account.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "currency_code": Apply.stringReq(\.currencyCode),
            "color_hex": Apply.stringReq(\.colorHex),
            "icon_name": Apply.stringReq(\.iconName),
            "type": Apply.stringReq(\.type),
            "account_number": Apply.textOpt(\.accountNumber),
            "adjustment_mode": Apply.stringReq(\.adjustmentMode),
            "exclude_from_statistics": Apply.boolReq(\.excludeFromStatistics),
            "is_archived": Apply.boolReq(\.isArchived),
            "is_system_account": Apply.boolReq(\.isSystemAccount),
            "credit_card_payment_reminder": Apply.boolReq(\.creditCardPaymentReminder),
            "credit_card_payment_day": Apply.intReq(\.creditCardPaymentDay),
            // Tarjeta con varias divisas (`since: 2`): solo llega si este teléfono pidió `v2` (`SyncCapability`).
            "parent_account_id": Apply.uuidOpt(\.parentAccountID),
            // Card nmtk (`since: 5`): solo llegan si este teléfono pidió `v5` (`SyncCapability`). En los días de aviso,
            // NULL es 0: así viaja el «mismo día» (`EntityEmissionMap.account`).
            "credit_card_statement_day": Apply.intOpt(\.creditCardStatementDay),
            "credit_card_reminder_days_before": Apply.intNullAsZero(\.creditCardReminderDaysBefore),
            // Reglas de captura (`since: 9`): solo llegan si este teléfono pidió `v9`. Con la key presente manda el
            // servidor, también con NULL (sin reglas).
            "capture_rules_raw": Apply.textOpt(\.captureRulesRaw),
            // El límite de la tarjeta (`since: 10`): solo llega si este teléfono pidió `v10`. Con la key presente manda el
            // servidor, también con NULL (sin límite). Dinero: un no finito va a cuarentena, como el resto.
            "credit_limit": Apply.moneyOpt(\.creditLimit),
            // La TREA y el vencimiento (`since: Metas 2.4`). La TREA pasa por el factory de dinero para que un no finito
            // vaya a cuarentena.
            "annual_yield_rate": Apply.moneyOpt(\.annualYieldRate),
            "term_deposit_maturity": Apply.dateOpt(\.termDepositMaturity),
        ]
    )

    // MARK: subcategories — Subcategory (I12 commit B; identidad = `shortcutID`)

    static let subcategory = EntityApply<Subcategory>(
        table: "subcategories",
        entityTypeName: SyncEntityType.subcategory,
        make: { ctx in let m = Subcategory(name: "", category: nil); ctx.insert(m); return m },
        setSyncID: { $0.shortcutID = $1 },
        fetchBySyncID: { try findSubcategory(byShortcutID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.shortcutID) },
        groupByColumn: EntityEmissionMap.subcategory.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "color_hex": Apply.textOpt(\.colorHex),
            "is_default_seed": Apply.boolReq(\.isDefaultSeed),
            "is_visible": Apply.boolReq(\.isVisible),
            "sort_order": Apply.intReq(\.sortOrder),
            "nature_raw_value": Apply.textOpt(\.natureRawValue),
            "icon_name": Apply.textOpt(\.iconName),
            "is_system": Apply.boolReq(\.isSystem),
            "category_ref": ColumnApplier { m, v, ctx in
                m.category = try resolveRef(v, entity: "subcategories", column: "category_ref",
                                        rowSyncID: m.shortcutID, context: ctx) {
                    try findCategory(bySyncID: $0, context: ctx)
                }
            },
        ]
    )

    // MARK: tags — Tag (I12 commit B; identidad = `id`)

    static let tag = EntityApply<Tag>(
        table: "tags",
        entityTypeName: SyncEntityType.tag,
        make: { ctx in let m = Tag(name: ""); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findTag(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.tag.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "color_hex": Apply.stringReq(\.colorHex),
            "icon_name": Apply.stringReq(\.iconName),
            "is_active": Apply.boolReq(\.isActive),
            "created_at": Apply.dateReq(\.createdAt),
        ]
    )

    // MARK: notification_items — NotificationItem (I12 commit B; identidad = `id`)

    static let notificationItem = EntityApply<NotificationItem>(
        table: "notification_items",
        entityTypeName: SyncEntityType.notificationItem,
        make: { ctx in
            let m = NotificationItem(name: "", text: "", hour: 12, minute: 0, type: .custom)
            ctx.insert(m)
            return m
        },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findNotificationItem(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.notificationItem.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "text": Apply.stringReq(\.text),
            "hour": Apply.intReq(\.hour),
            "minute": Apply.intReq(\.minute),
            "type_raw": Apply.stringReq(\.typeRaw),
            "is_active": Apply.boolReq(\.isActive),
            "icon_name": Apply.stringReq(\.iconName),
            "color_hex": Apply.stringReq(\.colorHex),
            "created_at": Apply.dateReq(\.createdAt),
            "sort_order": Apply.intReq(\.sortOrder),
            // report_data_type / report_day_preference: el STORAGE es `configurationData` (JSON). Se
            // reconstruye con read-modify-write DIRECTO del blob (NO vía el computed `reportConfig`, cuyo
            // getter se cierra por `isReportType` — order-independiente frente al orden no determinista de
            // `delta.fields`). null → no-op (ambos campos viajan juntos, gateados por `isReportType`; el
            // wire ignora `configurationData` para tipos no-reporte → round-trip fiel; ver header + emit).
            "report_data_type": ColumnApplier { m, v, _ in
                applyReportField(m, v) { $0.dataType = ReportDataType(rawValue: $1) ?? $0.dataType }
            },
            "report_day_preference": ColumnApplier { m, v, _ in
                applyReportField(m, v) { $0.dayPreference = ReportDayPreference(rawValue: $1) ?? $0.dayPreference }
            },
            "weekdays_raw": Apply.csvOpt(\.weekdaysRaw),
        ]
    )

    // MARK: cashflow_plans — CashFlowPlan (I12 commit B; identidad = `id`)

    static let cashFlowPlan = EntityApply<CashFlowPlan>(
        table: "cashflow_plans",
        entityTypeName: SyncEntityType.cashFlowPlan,
        make: { ctx in let m = CashFlowPlan(); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findCashFlowPlan(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.cashFlowPlan.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "starting_balance": Apply.moneyReq(\.startingBalance),
            "default_months_ahead": Apply.intReq(\.defaultMonthsAhead),
            "default_months_back": Apply.intReq(\.defaultMonthsBack),
            "show_other_expenses": Apply.boolReq(\.showOtherExpenses),
            "show_accumulated_balance": Apply.boolReq(\.showAccumulatedBalance),
            "starting_balance_date": Apply.dateOpt(\.startingBalanceDate),
            "created_at": Apply.dateReq(\.createdAt),
            "updated_at_domain": Apply.dateReq(\.updatedAt),
        ]
    )

    // MARK: cashflow_lines — CashFlowLine (I12 commit B; identidad = `id`)

    static let cashFlowLine = EntityApply<CashFlowLine>(
        table: "cashflow_lines",
        entityTypeName: SyncEntityType.cashFlowLine,
        make: { ctx in let m = CashFlowLine(name: ""); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findCashFlowLine(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.cashFlowLine.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "is_income": Apply.boolReq(\.isIncome),
            "sort_order": Apply.intReq(\.sortOrder),
            "is_enabled": Apply.boolReq(\.isEnabled),
            "estimation_method": Apply.stringReq(\.estimationMethod),
            "manual_amount": Apply.moneyOpt(\.manualAmount),
            "custom_months_raw": Apply.csvOpt(\.customMonthsRaw),
            "amount_changes_raw": Apply.textOpt(\.amountChangesRaw),
            "scheduled_payment_ids_raw": Apply.textOpt(\.scheduledPaymentIDsRaw),
            "limit_extra_amount": Apply.moneyOpt(\.limitExtraAmount),
            "limit_currency_code": Apply.textOpt(\.limitCurrencyCode),
            "limit_foreign_amount": Apply.moneyOpt(\.limitForeignAmount),
            "category_ref": ColumnApplier { m, v, ctx in
                m.category = try resolveRef(v, entity: "cashflow_lines", column: "category_ref",
                                        rowSyncID: m.id, context: ctx) {
                    try findCategory(bySyncID: $0, context: ctx)
                }
            },
            "subcategory_ref": ColumnApplier { m, v, ctx in
                m.subcategory = try resolveRef(v, entity: "cashflow_lines", column: "subcategory_ref",
                                           rowSyncID: m.id, context: ctx) {
                    try findSubcategory(byShortcutID: $0, context: ctx)
                }
            },
            "scheduled_payment_ref": ColumnApplier { m, v, ctx in
                m.scheduledPayment = try resolveRef(v, entity: "cashflow_lines", column: "scheduled_payment_ref",
                                                rowSyncID: m.id, context: ctx) {
                    try findScheduledPayment(byID: $0, context: ctx)
                }
            },
            "plan_ref": ColumnApplier { m, v, ctx in
                m.plan = try resolveRef(v, entity: "cashflow_lines", column: "plan_ref",
                                    rowSyncID: m.id, context: ctx) {
                    try findCashFlowPlan(byID: $0, context: ctx)
                }
            },
        ]
    )

    // MARK: cashflow_overrides — CashFlowOverride (I12 commit B; identidad = `id`)

    static let cashFlowOverride = EntityApply<CashFlowOverride>(
        table: "cashflow_overrides",
        entityTypeName: SyncEntityType.cashFlowOverride,
        make: { ctx in let m = CashFlowOverride(monthKey: "", amount: 0); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findCashFlowOverride(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.cashFlowOverride.groupByColumn,
        appliers: [
            "month_key": Apply.stringReq(\.monthKey),
            "amount": Apply.moneyReq(\.amount),
            "note": Apply.stringReq(\.note),
            "line_ref": ColumnApplier { m, v, ctx in
                m.cashFlowLine = try resolveRef(v, entity: "cashflow_overrides", column: "line_ref",
                                    rowSyncID: m.id, context: ctx) {
                    try findCashFlowLine(byID: $0, context: ctx)
                }
            },
        ]
    )

    // MARK: group_bridge_prefs — GroupBridgePreference (I12 commit B; identidad = `id`)
    // D6: entidad del store PERSONAL por diseño (manifest/DDL). group_zone_id es TEXT opaco cross-store
    // (FK a SplitGroup.cloudKitZoneID) → se copia byte a byte, NUNCA se remapea.

    static let groupBridgePreference = EntityApply<GroupBridgePreference>(
        table: "group_bridge_prefs",
        entityTypeName: SyncEntityType.groupBridgePreference,
        make: { ctx in let m = GroupBridgePreference(); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findGroupBridgePreference(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.groupBridgePreference.groupByColumn,
        appliers: [
            "group_zone_id": Apply.stringReq(\.groupZoneID),
            "bridge_override": Apply.boolOpt(\.bridgeOverride),
            "created_at": Apply.dateReq(\.createdAt),
        ]
    )

    // MARK: - Resolución de un `_ref` (dangling → nil + breadcrumb + registro durable F-2)

    /// Decodifica un `WireValue` FK y lo resuelve con `fetch`. `null` → `nil` SIN breadcrumb (borrado
    /// legítimo del vínculo). `uuid` presente que NO resuelve (destino aún no sincronizado / no cableado)
    /// → `nil` + `applyDanglingRef` + **registro durable `SyncDanglingRef`** (F-2): con materialized-rows
    /// el orden por `server_seq` NO es causal (el destino puede llegar en una página POSTERIOR — una
    /// Category editada re-estampa un seq MAYOR que la TX que la referencia) y un crash entre páginas
    /// haría el huérfano PERMANENTE. El pase de re-resolución al final de `pullAndApplyOnce` lo cura.
    ///
    /// LANZA si no se deja leer el destino o el registro del dangler (ticket
    /// `dangling-ref-repair-is-lost-when-its-row-cannot-be-read`). «No pude leer el destino» no es «no está»: leído
    /// como `nil`, pisaba una ref local buena y registraba un dangler que no hacía falta. Y «no pude leer el
    /// registro» no es «no hay registro»: tragado, perdía la nota nueva (la fila se quedaba sin ref y sin rastro del
    /// destino) o dejaba viva la vieja, que al llegar su destino re-adjuntaba una relación que el wire ya había
    /// cambiado. El throw cae en el rollback de la página: cursor quieto y reintento.
    private static func resolveRef<T>(
        _ value: WireValue, entity: String, column: String, rowSyncID: UUID?,
        context: ModelContext, fetch: (UUID) throws -> T?
    ) throws -> T? {
        switch value {
        case .null:
            // El wire puso el vínculo a NULL → un dangler previo de esta (fila, columna) queda OBSOLETO
            // y DEBE borrarse (dejarlo re-adjuntaría una relación stale en la re-resolución y el Merkle
            // usaría un target que el server ya no tiene).
            if let rowSyncID { try clearDangler(rowSyncID: rowSyncID, column: column, context: context) }
            return nil
        case .string(let s):
            guard let id = UUID(uuidString: s) else { return nil }
            let resolved = try fetch(id)
            if resolved == nil {
                CloudSyncBreadcrumb.applyDanglingRef(entity: entity, column: column)
                if let rowSyncID {
                    try registerDangler(entityTable: entity, rowSyncID: rowSyncID, column: column,
                                        targetUUID: id, context: context)
                }
            } else if let rowSyncID {
                // Resolvió en caliente → un dangler previo queda obsoleto (higiene simétrica).
                try clearDangler(rowSyncID: rowSyncID, column: column, context: context)
            }
            return resolved
        default:
            return nil
        }
    }

    /// El dangler de una (fila, columna), si existe. LANZA si no se puede leer: el que llama decide sobre ese
    /// registro (borrarlo, reapuntarlo o crear uno), y un `nil` por avería sería un duplicado o una nota perdida.
    private static func findDangler(rowSyncID: UUID, column: String, context: ModelContext) throws -> SyncDanglingRef? {
        if let lookups = pageLookups, lookups.context === context, let hit = lookups.dangler(row: rowSyncID, column: column) {
            return hit
        }
        return try fetchFirstOrThrow(FetchDescriptor<SyncDanglingRef>(
            predicate: #Predicate { $0.rowSyncID == rowSyncID && $0.column == column }
        ), context)
    }

    /// Borra el dangler de una (fila, columna) si existe — el wire lo dejó obsoleto (NULL explícito o
    /// resolución en caliente). No-op si no hay. LANZA si no se puede leer (ver `resolveRef`).
    private static func clearDangler(rowSyncID: UUID, column: String, context: ModelContext) throws {
        if let existing = try findDangler(rowSyncID: rowSyncID, column: column, context: context) {
            context.delete(existing)
            pageLookups(for: context)?.noteDanglerDeleted(existing, row: rowSyncID, column: column)
        }
    }

    /// Inserta/actualiza el registro durable de un ref colgado. Dedup por `(rowSyncID, column)`: si ya
    /// existe, REEMPLAZA el `targetUUID` (el delta más nuevo manda). El insert ocurre dentro del save de
    /// página del apply (autor del motor) → atómico con el cursor. LANZA si no se puede leer (ver `resolveRef`).
    private static func registerDangler(
        entityTable: String, rowSyncID: UUID, column: String, targetUUID: UUID, context: ModelContext
    ) throws {
        if let existing = try findDangler(rowSyncID: rowSyncID, column: column, context: context) {
            existing.targetUUID = targetUUID
        } else {
            let dangler = SyncDanglingRef(entityTable: entityTable, rowSyncID: rowSyncID,
                                          column: column, targetUUID: targetUUID)
            context.insert(dangler)
            pageLookups(for: context)?.noteDanglerInserted(dangler)
        }
    }

    // MARK: - Re-resolución de danglers (F-2, pase final de pullAndApplyOnce)

    /// Resultado del intento de re-resolver un dangler.
    enum DanglerOutcome {
        /// El destino ya es local → relación seteada. Borrar el dangler.
        case resolved
        /// La fila ORIGEN ya no existe (borrada/nunca llegó) → dangler obsoleto. Borrar.
        case rowGone
        /// El destino sigue sin existir → conservar el dangler (reintento en el próximo ciclo).
        case targetMissing
        /// La fila origen o el destino NO se dejaron leer → conservar el dangler (reintento en el próximo ciclo).
        /// No es `.rowGone`: el dangler es el ÚNICO sitio con el UUID del destino (las refs singulares no tienen
        /// espejo CSV), así que borrarlo por una avería dejaba la fila sin su categoría o su cuenta para siempre
        /// (ticket `dangling-ref-repair-is-lost-when-its-row-cannot-be-read`).
        case unreadable
    }

    /// Intenta re-resolver UNA referencia colgada: fetch de la fila origen (dispatch concreto por tabla)
    /// + fetch del destino (por el tipo de la columna) + set de la relación. Cubre los `_ref` SINGULARES
    /// de las 16 entidades cableadas (`tag_refs`/`subcategory_ids`/`account_ids` se auto-curan vía CSV
    /// mirror y NUNCA se registran). Matiz `scheduled_payment_ref`: en TX/InboxDraft es String plano
    /// (sin relación que colgar, no se registra); en `cashflow_lines` SÍ es `@Relationship` → tiene caso.
    ///
    /// Las dos lecturas son ESTRICTAS (`find*`): una que lanza devuelve `.unreadable`, nunca `.rowGone` ni
    /// `.targetMissing` — «no pude leer la fila» no es «la fila ya no existe».
    ///
    /// Con `batch`, las tres refs de un movimiento (categoría, subcategoría, cuenta) no se asignan aquí: se apuntan y el
    /// pase las asigna en bloque al final (`DanglerRelationshipBatch.flush`). Sin él, como siempre.
    static func reresolveDangler(
        _ dangler: SyncDanglingRef, context: ModelContext, batch: DanglerRelationshipBatch? = nil
    ) -> DanglerOutcome {
        do {
            return try reresolveDanglerReadingStrictly(dangler, context: context, batch: batch)
        } catch {
            #if DEBUG
            print("EntityApplyMap.reresolveDangler: lectura ilegible (\(dangler.entityTable).\(dangler.column)): \(error)")
            #endif
            return .unreadable
        }
    }

    private static func reresolveDanglerReadingStrictly(
        _ dangler: SyncDanglingRef, context: ModelContext, batch: DanglerRelationshipBatch?
    ) throws -> DanglerOutcome {
        let target = dangler.targetUUID
        switch (dangler.entityTable, dangler.column) {
        case (transactionItem.table, "category_ref"):
            guard let row = try findTransactionItem(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCategory(bySyncID: target, context: context) else { return .targetMissing }
            if let batch { batch.assign(row, category: t) } else { row.category = t }
            return .resolved
        case (transactionItem.table, "subcategory_ref"):
            guard let row = try findTransactionItem(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            if let batch { batch.assign(row, subcategory: t) } else { row.subcategory = t }
            return .resolved
        case (transactionItem.table, "account_ref"):
            guard let row = try findTransactionItem(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findAccount(byShortcutID: target, context: context) else { return .targetMissing }
            if let batch { batch.assign(row, account: t) } else { row.account = t }
            return .resolved
        case (inboxDraft.table, "account_ref"):
            guard let row = try findInboxDraft(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findAccount(byShortcutID: target, context: context) else { return .targetMissing }
            row.account = t
            return .resolved
        case (inboxDraft.table, "subcategory_ref"):
            guard let row = try findInboxDraft(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            row.subcategory = t
            return .resolved
        case (inboxDraft.table, "approved_transaction_ref"):
            guard let row = try findInboxDraft(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findTransactionItem(bySyncID: target, context: context) else { return .targetMissing }
            row.approvedTransaction = t
            return .resolved
        case (favoritePayment.table, "account_ref"):
            guard let row = try findFavoritePayment(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findAccount(byShortcutID: target, context: context) else { return .targetMissing }
            row.account = t
            return .resolved
        case (favoritePayment.table, "destination_account_ref"):
            guard let row = try findFavoritePayment(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findAccount(byShortcutID: target, context: context) else { return .targetMissing }
            row.destinationAccount = t
            return .resolved
        case (favoritePayment.table, "subcategory_ref"):
            guard let row = try findFavoritePayment(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            row.subcategory = t
            return .resolved
        case (merchantMemory.table, "subcategory_ref"):
            guard let row = try findMerchantMemory(bySyncID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            row.subcategory = t
            return .resolved
        case (budget.table, "category_id"):
            guard let row = try findBudget(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCategory(bySyncID: target, context: context) else { return .targetMissing }
            row.category = t
            return .resolved
        case (scheduledPayment.table, "account_ref"):
            guard let row = try findScheduledPayment(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findAccount(byShortcutID: target, context: context) else { return .targetMissing }
            row.account = t
            return .resolved
        case (scheduledPayment.table, "subcategory_ref"):
            guard let row = try findScheduledPayment(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            row.subcategory = t
            return .resolved
        // I12 commit B: refs singulares de las nuevas entidades.
        case (subcategory.table, "category_ref"):
            guard let row = try findSubcategory(byShortcutID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCategory(bySyncID: target, context: context) else { return .targetMissing }
            row.category = t
            return .resolved
        case (cashFlowLine.table, "category_ref"):
            guard let row = try findCashFlowLine(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCategory(bySyncID: target, context: context) else { return .targetMissing }
            row.category = t
            return .resolved
        case (cashFlowLine.table, "subcategory_ref"):
            guard let row = try findCashFlowLine(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findSubcategory(byShortcutID: target, context: context) else { return .targetMissing }
            row.subcategory = t
            return .resolved
        case (cashFlowLine.table, "scheduled_payment_ref"):
            guard let row = try findCashFlowLine(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findScheduledPayment(byID: target, context: context) else { return .targetMissing }
            row.scheduledPayment = t
            return .resolved
        case (cashFlowLine.table, "plan_ref"):
            guard let row = try findCashFlowLine(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCashFlowPlan(byID: target, context: context) else { return .targetMissing }
            row.plan = t
            return .resolved
        case (cashFlowOverride.table, "line_ref"):
            guard let row = try findCashFlowOverride(byID: dangler.rowSyncID, context: context) else { return .rowGone }
            guard let t = try findCashFlowLine(byID: target, context: context) else { return .targetMissing }
            row.cashFlowLine = t
            return .resolved
        default:
            // Combinación desconocida (drift futuro) → tratar como obsoleto para no acumular basura.
            return .rowGone
        }
    }

    /// Aplica `tag_refs`: resuelve los `[UUID]` del wire a `[Tag]` locales (dual-write M2M+CSV vía
    /// `setter`) y LUEGO sobrescribe el CSV mirror con los UUIDs del WIRE COMPLETOS (`csv`) — preserva
    /// refs a tags aún no locales (CSV-first auto-cura; gotcha CSV-stale). `null` → sin tags. LANZA si la tabla de
    /// tags no se deja leer: un `[]` por avería vaciaba la relación de una fila que sí tenía sus tags.
    private static func applyTagRefs<M>(
        _ value: WireValue, into _: M, setter: ([Tag]) -> Void, csv: (String?) -> Void, context: ModelContext
    ) throws {
        let wireUUIDs = WireValueDecoder.uuidArray(value) ?? []
        let tags = try findTags(byIDs: wireUUIDs, context: context)
        setter(tags)                                   // dual-write M2M + CSV (subset resuelto)
        csv(CSVMirrorCodec.encode(wireUUIDs))          // CSV = wire COMPLETO (SSOT; preserva no-locales)
    }

    /// Generalización de `applyTagRefs` a cualquier columna `uuid[]` de refs M2M (Budget
    /// subcategory_ids/account_ids/tag_refs): resuelve los `[UUID]` del wire a `[T]` locales
    /// (`setM2M`, para el cascade `.nullify`) y sobrescribe el CSV mirror con los UUIDs del WIRE
    /// COMPLETOS (`csv`) — preserva refs a destinos aún no locales (CSV-first auto-cura; gotcha
    /// CSV-stale). `null` → sin refs (`[]`/`""`). El orden del CSV lo canonicaliza `CSVMirrorCodec`.
    private static func applyUUIDArrayRefs<T: PersistentModel>(
        _ value: WireValue,
        fetch: ([UUID], ModelContext) throws -> [T],
        setM2M: ([T]) -> Void, csv: (String?) -> Void, context: ModelContext
    ) throws {
        let wireUUIDs = WireValueDecoder.uuidArray(value) ?? []
        setM2M(try fetch(wireUUIDs, context))
        csv(CSVMirrorCodec.encode(wireUUIDs))
    }

    /// Reconstruye UNO de los dos campos de `reportConfig` (`report_data_type`/`report_day_preference`)
    /// en `configurationData` de un `NotificationItem`, sin pasar por el computed `reportConfig` (cuyo
    /// getter se cierra por `isReportType`). Read-modify-write DIRECTO del blob JSON → order-independiente
    /// (los dos campos llegan en el mismo delta pero en orden no determinista). `null` → no-op (los dos
    /// campos viajan juntos gateados por `isReportType`; el wire ignora `configurationData` para tipos no
    /// reporte → el blob stale es inofensivo, round-trip fiel).
    private static func applyReportField(
        _ m: NotificationItem, _ value: WireValue, mutate: (inout ReportConfig, String) -> Void
    ) {
        guard case .string(let s) = value else { return }  // null/otro → no-op
        var config = m.configurationData.flatMap(ReportConfig.fromData) ?? .default
        mutate(&config, s)
        m.configurationData = config.toData()
    }

    // MARK: savings_goals — SavingsGoal (Metas 2.4, v17; identidad = `id`)

    /// Solo baja si este teléfono pidió `v17`: el Worker salta la tabla entera para un nivel menor.
    static let savingsGoal = EntityApply<SavingsGoal>(
        table: "savings_goals",
        entityTypeName: SyncEntityType.savingsGoal,
        make: { ctx in let m = SavingsGoal(name: "", targetAmount: 0); ctx.insert(m); return m },
        setSyncID: { $0.id = $1 },
        fetchBySyncID: { try findSavingsGoal(byID: $0, context: $1) },
        anchor: { SyncContentAnchor.stableID($0.id) },
        groupByColumn: EntityEmissionMap.savingsGoal.groupByColumn,
        appliers: [
            "name": Apply.stringReq(\.name),
            "target_amount": Apply.moneyReq(\.targetAmount),
            "target_date": Apply.dateOpt(\.targetDate),
            "monthly_amount": Apply.moneyReq(\.monthlyAmount),
            "currency_code": Apply.stringReq(\.currencyCode),
            "account_ids_raw": Apply.stringReq(\.accountIDsRaw),
            "initial_allocations_raw": Apply.stringReq(\.initialAllocationsRaw),
            "movements_raw": Apply.stringReq(\.movementsRaw),
            "color_hex": Apply.stringReq(\.colorHex),
            "icon_name": Apply.stringReq(\.iconName),
            "sort_order": Apply.intReq(\.sortOrder),
            "completed_at": Apply.dateOpt(\.completedAt),
            "is_archived": Apply.boolReq(\.isArchived),
            "created_at": Apply.dateReq(\.createdAt),
        ]
    )

    // MARK: - Dispatch tabla → EntityApply (invierte EntityEmissionMap.table(forClass:))

    /// Las 6 tablas cableadas al apply (las que el cliente MATERIALIZA en v1). Consumidas también por
    /// la verificación Merkle (I8f-3, regla 5: solo estos entityHash se comparan).
    static var wiredTables: Set<String> {
        [transactionItem.table, inboxDraft.table, category.table,
         favoritePayment.table, merchantMemory.table, exchangeRate.table,
         budget.table, scheduledPayment.table,
         account.table, subcategory.table, tag.table, notificationItem.table,
         cashFlowPlan.table, cashFlowLine.table, cashFlowOverride.table, groupBridgePreference.table,
         savingsGoal.table]
    }

    /// `true` si la tabla está cableada al apply. El apply consulta esto para decidir materializar vs
    /// cuarentenar; el dispatch concreto por tipo lo hace `SyncApplyEngine`. I12 completa: las 16 de las
    /// 16 tablas de dominio están cableadas → `isWired` es `true` para toda tabla de dominio (solo un
    /// `entity_type` NO presente en el manifest [drift futuro] caería en el `default` = cuarentena).
    static func isWired(table: String) -> Bool {
        switch table {
        case transactionItem.table, inboxDraft.table, category.table,
             favoritePayment.table, merchantMemory.table, exchangeRate.table,
             budget.table, scheduledPayment.table,
             account.table, subcategory.table, tag.table, notificationItem.table,
             cashFlowPlan.table, cashFlowLine.table, cashFlowOverride.table, groupBridgePreference.table,
             savingsGoal.table:
            return true
        default:
            return false
        }
    }

    /// Columnas de dinero o tasa con un valor no finito en un UPSERT de una tabla cableada (ticket
    /// `wire-decoder-accepts-non-finite-money`). Vacío = se puede aplicar; con alguna, el delta va a cuarentena en
    /// vez de al `@Model`. Un tombstone no trae `fields`, y una tabla sin cablear ya va a cuarentena por `isWired`.
    static func nonFiniteMoneyColumns(table: String, fields: [String: WireValue]) -> [String] {
        switch table {
        case transactionItem.table:       return transactionItem.nonFiniteMoneyColumns(in: fields)
        case inboxDraft.table:            return inboxDraft.nonFiniteMoneyColumns(in: fields)
        case category.table:              return category.nonFiniteMoneyColumns(in: fields)
        case favoritePayment.table:       return favoritePayment.nonFiniteMoneyColumns(in: fields)
        case merchantMemory.table:        return merchantMemory.nonFiniteMoneyColumns(in: fields)
        case exchangeRate.table:          return exchangeRate.nonFiniteMoneyColumns(in: fields)
        case budget.table:                return budget.nonFiniteMoneyColumns(in: fields)
        case scheduledPayment.table:      return scheduledPayment.nonFiniteMoneyColumns(in: fields)
        case account.table:               return account.nonFiniteMoneyColumns(in: fields)
        case subcategory.table:           return subcategory.nonFiniteMoneyColumns(in: fields)
        case tag.table:                   return tag.nonFiniteMoneyColumns(in: fields)
        case notificationItem.table:      return notificationItem.nonFiniteMoneyColumns(in: fields)
        case cashFlowPlan.table:          return cashFlowPlan.nonFiniteMoneyColumns(in: fields)
        case cashFlowLine.table:          return cashFlowLine.nonFiniteMoneyColumns(in: fields)
        case cashFlowOverride.table:      return cashFlowOverride.nonFiniteMoneyColumns(in: fields)
        case groupBridgePreference.table: return groupBridgePreference.nonFiniteMoneyColumns(in: fields)
        case savingsGoal.table:           return savingsGoal.nonFiniteMoneyColumns(in: fields)
        default:                          return []
        }
    }

    // MARK: - Barrido de la reversa (§h.3, I11-2) — reuso del mapa tabla→tipo concreto

    /// Barrido de zombies (§h.3): para una TABLA Postgres y un conjunto de `syncIDs` tombstoneados por el
    /// backend, BORRA las filas VIVAS que los porten. UN fetch por tabla (dispatch CONCRETO por tipo — regla
    /// inviolable `#Predicate`) + match EN MEMORIA; JAMÁS un fetch por tombstone. El `context.save()` lo hace
    /// el caller (bajo `outboxSaveAuthor` — el barrido ES semánticamente un apply de tombstones del backend →
    /// sin eco al outbox). Devuelve el nº de filas borradas. Tabla desconocida → 0. LANZA si una tabla no se
    /// puede leer: «no pude borrar» no es «no había nada que borrar», y el caller debe hacer rollback.
    static func deleteLiveRows(table: String, syncIDs: Set<UUID>, context: ModelContext) throws -> Int {
        guard !syncIDs.isEmpty else { return 0 }
        switch table {
        case transactionItem.table:   return try deleteMatching(TransactionItem.self, id: { $0.syncID }, syncIDs, context)
        case inboxDraft.table:        return try deleteMatching(InboxDraft.self, id: { $0.syncID }, syncIDs, context)
        case category.table:          return try deleteMatching(Category.self, id: { $0.syncID }, syncIDs, context)
        case favoritePayment.table:   return try deleteMatching(FavoritePayment.self, id: { $0.syncID }, syncIDs, context)
        case merchantMemory.table:    return try deleteMatching(MerchantMemory.self, id: { $0.syncID }, syncIDs, context)
        case exchangeRate.table:      return try deleteMatching(ExchangeRate.self, id: { $0.syncID }, syncIDs, context)
        case budget.table:            return try deleteMatching(Budget.self, id: { $0.id }, syncIDs, context)
        case scheduledPayment.table:  return try deleteMatching(ScheduledPayment.self, id: { $0.id }, syncIDs, context)
        case account.table:           return try deleteMatching(Account.self, id: { $0.shortcutID }, syncIDs, context)
        case subcategory.table:       return try deleteMatching(Subcategory.self, id: { $0.shortcutID }, syncIDs, context)
        case tag.table:               return try deleteMatching(Tag.self, id: { $0.id }, syncIDs, context)
        case notificationItem.table:  return try deleteMatching(NotificationItem.self, id: { $0.id }, syncIDs, context)
        case cashFlowPlan.table:      return try deleteMatching(CashFlowPlan.self, id: { $0.id }, syncIDs, context)
        case cashFlowLine.table:      return try deleteMatching(CashFlowLine.self, id: { $0.id }, syncIDs, context)
        case cashFlowOverride.table:  return try deleteMatching(CashFlowOverride.self, id: { $0.id }, syncIDs, context)
        case groupBridgePreference.table: return try deleteMatching(GroupBridgePreference.self, id: { $0.id }, syncIDs, context)
        case savingsGoal.table:       return try deleteMatching(SavingsGoal.self, id: { $0.id }, syncIDs, context)
        default:                      return 0
        }
    }

    /// Fetch CONCRETO de TODAS las filas del tipo + delete de las que portan un `syncID` tombstoneado (match
    /// en memoria). El caller saveea (bajo `outboxSaveAuthor`). Fetch fallido → LANZA (antes devolvía `0`,
    /// indistinguible de «no había nada» → el barrido se daba por hecho con los zombies vivos).
    private static func deleteMatching<M: PersistentModel>(
        _ type: M.Type, id identity: (M) -> UUID?, _ syncIDs: Set<UUID>, _ context: ModelContext
    ) throws -> Int {
        let models: [M]
        do {
            if _testThrowOnFetchOf.contains(String(describing: M.self)) { throw EntityApplyFetchError.unreadable(String(describing: M.self)) }
            models = try context.fetch(FetchDescriptor<M>())
        } catch {
            #if DEBUG
            print("EntityApplyMap.deleteMatching<\(M.self)> error: \(error)")
            #endif
            throw error
        }
        var deleted = 0
        for model in models {
            guard let sid = identity(model), syncIDs.contains(sid) else { continue }
            context.delete(model)
            deleted += 1
        }
        return deleted
    }

    /// §h.3 `rebindingUUIDs`: ¿existe una fila VIVA que porte `syncID` para el `entityTypeName` (nombre de
    /// clase, `SyncEntityType.*`)? Reusa los fetchers concretos por tipo. Tipo desconocido → false.
    static func liveRowExists(entityTypeName: String, syncID: UUID, context: ModelContext) -> Bool {
        switch entityTypeName {
        case SyncEntityType.transactionItem:      return fetchTransactionItem(bySyncID: syncID, context: context) != nil
        case SyncEntityType.inboxDraft:           return fetchInboxDraft(bySyncID: syncID, context: context) != nil
        case SyncEntityType.category:             return fetchCategory(bySyncID: syncID, context: context) != nil
        case SyncEntityType.favoritePayment:      return fetchFavoritePayment(bySyncID: syncID, context: context) != nil
        case SyncEntityType.merchantMemory:       return fetchMerchantMemory(bySyncID: syncID, context: context) != nil
        case SyncEntityType.exchangeRate:         return fetchExchangeRate(bySyncID: syncID, context: context) != nil
        case SyncEntityType.budget:               return fetchBudget(byID: syncID, context: context) != nil
        case SyncEntityType.scheduledPayment:     return fetchScheduledPayment(byID: syncID, context: context) != nil
        case SyncEntityType.account:              return fetchAccount(byShortcutID: syncID, context: context) != nil
        case SyncEntityType.subcategory:          return fetchSubcategory(byShortcutID: syncID, context: context) != nil
        case SyncEntityType.tag:                  return fetchTag(byID: syncID, context: context) != nil
        case SyncEntityType.notificationItem:     return fetchNotificationItem(byID: syncID, context: context) != nil
        case SyncEntityType.cashFlowPlan:         return fetchCashFlowPlan(byID: syncID, context: context) != nil
        case SyncEntityType.cashFlowLine:         return fetchCashFlowLine(byID: syncID, context: context) != nil
        case SyncEntityType.cashFlowOverride:     return fetchCashFlowOverride(byID: syncID, context: context) != nil
        case SyncEntityType.groupBridgePreference: return fetchGroupBridgePreference(byID: syncID, context: context) != nil
        case SyncEntityType.savingsGoal:          return fetchSavingsGoal(byID: syncID, context: context) != nil
        default:                                  return false
        }
    }

    // MARK: - Fetchers CONCRETOS por tipo (regla inviolable `#Predicate`: nunca genérico por protocolo)

    static func fetchTransactionItem(bySyncID id: UUID, context: ModelContext) -> TransactionItem? {
        lenient("TransactionItem") { try findTransactionItem(bySyncID: id, context: context) }
    }
    static func findTransactionItem(bySyncID id: UUID, context: ModelContext) throws -> TransactionItem? {
        if let hit = pageLookup(TransactionItem.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchInboxDraft(bySyncID id: UUID, context: ModelContext) -> InboxDraft? {
        lenient("InboxDraft") { try findInboxDraft(bySyncID: id, context: context) }
    }
    static func findInboxDraft(bySyncID id: UUID, context: ModelContext) throws -> InboxDraft? {
        if let hit = pageLookup(InboxDraft.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchCategory(bySyncID id: UUID, context: ModelContext) -> Category? {
        lenient("Category") { try findCategory(bySyncID: id, context: context) }
    }
    static func findCategory(bySyncID id: UUID, context: ModelContext) throws -> Category? {
        if let hit = pageLookup(Category.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<Category>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchFavoritePayment(bySyncID id: UUID, context: ModelContext) -> FavoritePayment? {
        lenient("FavoritePayment") { try findFavoritePayment(bySyncID: id, context: context) }
    }
    static func findFavoritePayment(bySyncID id: UUID, context: ModelContext) throws -> FavoritePayment? {
        if let hit = pageLookup(FavoritePayment.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<FavoritePayment>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchMerchantMemory(bySyncID id: UUID, context: ModelContext) -> MerchantMemory? {
        lenient("MerchantMemory") { try findMerchantMemory(bySyncID: id, context: context) }
    }
    static func findMerchantMemory(bySyncID id: UUID, context: ModelContext) throws -> MerchantMemory? {
        if let hit = pageLookup(MerchantMemory.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<MerchantMemory>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchExchangeRate(bySyncID id: UUID, context: ModelContext) -> ExchangeRate? {
        lenient("ExchangeRate") { try findExchangeRate(bySyncID: id, context: context) }
    }
    static func findExchangeRate(bySyncID id: UUID, context: ModelContext) throws -> ExchangeRate? {
        if let hit = pageLookup(ExchangeRate.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<ExchangeRate>(predicate: #Predicate { $0.syncID == id }), context)
    }
    static func fetchAccount(byShortcutID id: UUID, context: ModelContext) -> Account? {
        lenient("Account") { try findAccount(byShortcutID: id, context: context) }
    }
    static func findAccount(byShortcutID id: UUID, context: ModelContext) throws -> Account? {
        if let hit = pageLookup(Account.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<Account>(predicate: #Predicate { $0.shortcutID == id }), context)
    }
    static func fetchSubcategory(byShortcutID id: UUID, context: ModelContext) -> Subcategory? {
        lenient("Subcategory") { try findSubcategory(byShortcutID: id, context: context) }
    }
    static func findSubcategory(byShortcutID id: UUID, context: ModelContext) throws -> Subcategory? {
        if let hit = pageLookup(Subcategory.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<Subcategory>(predicate: #Predicate { $0.shortcutID == id }), context)
    }
    static func fetchBudget(byID id: UUID, context: ModelContext) -> Budget? {
        lenient("Budget") { try findBudget(byID: id, context: context) }
    }
    static func findBudget(byID id: UUID, context: ModelContext) throws -> Budget? {
        if let hit = pageLookup(Budget.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<Budget>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchScheduledPayment(byID id: UUID, context: ModelContext) -> ScheduledPayment? {
        lenient("ScheduledPayment") { try findScheduledPayment(byID: id, context: context) }
    }
    static func findScheduledPayment(byID id: UUID, context: ModelContext) throws -> ScheduledPayment? {
        if let hit = pageLookup(ScheduledPayment.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchTag(byID id: UUID, context: ModelContext) -> Tag? {
        lenient("Tag") { try findTag(byID: id, context: context) }
    }
    static func findTag(byID id: UUID, context: ModelContext) throws -> Tag? {
        if let hit = pageLookup(Tag.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<Tag>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchNotificationItem(byID id: UUID, context: ModelContext) -> NotificationItem? {
        lenient("NotificationItem") { try findNotificationItem(byID: id, context: context) }
    }
    static func findNotificationItem(byID id: UUID, context: ModelContext) throws -> NotificationItem? {
        if let hit = pageLookup(NotificationItem.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<NotificationItem>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchCashFlowPlan(byID id: UUID, context: ModelContext) -> CashFlowPlan? {
        lenient("CashFlowPlan") { try findCashFlowPlan(byID: id, context: context) }
    }
    static func findCashFlowPlan(byID id: UUID, context: ModelContext) throws -> CashFlowPlan? {
        if let hit = pageLookup(CashFlowPlan.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<CashFlowPlan>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchCashFlowLine(byID id: UUID, context: ModelContext) -> CashFlowLine? {
        lenient("CashFlowLine") { try findCashFlowLine(byID: id, context: context) }
    }
    static func findCashFlowLine(byID id: UUID, context: ModelContext) throws -> CashFlowLine? {
        try fetchFirstOrThrow(FetchDescriptor<CashFlowLine>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchCashFlowOverride(byID id: UUID, context: ModelContext) -> CashFlowOverride? {
        lenient("CashFlowOverride") { try findCashFlowOverride(byID: id, context: context) }
    }
    static func findCashFlowOverride(byID id: UUID, context: ModelContext) throws -> CashFlowOverride? {
        try fetchFirstOrThrow(FetchDescriptor<CashFlowOverride>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchSavingsGoal(byID id: UUID, context: ModelContext) -> SavingsGoal? {
        lenient("SavingsGoal") { try findSavingsGoal(byID: id, context: context) }
    }
    static func findSavingsGoal(byID id: UUID, context: ModelContext) throws -> SavingsGoal? {
        if let hit = pageLookup(SavingsGoal.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<SavingsGoal>(predicate: #Predicate { $0.id == id }), context)
    }
    static func fetchGroupBridgePreference(byID id: UUID, context: ModelContext) -> GroupBridgePreference? {
        lenient("GroupBridgePreference") { try findGroupBridgePreference(byID: id, context: context) }
    }
    static func findGroupBridgePreference(byID id: UUID, context: ModelContext) throws -> GroupBridgePreference? {
        if let hit = pageLookup(GroupBridgePreference.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<GroupBridgePreference>(predicate: #Predicate { $0.id == id }), context)
    }

    /// `[Subcategory]` por sus `shortcutID` (CSV mirror de Budget). Fetch de TODAS + lookup en memoria
    /// (patrón `findTags`; tolera ids duplicados quedándose con la primera). Orden = el de `ids` (wire).
    /// LANZA si no se puede leer (solo la llaman los appliers, que tiran la página).
    static func findSubcategories(byShortcutIDs ids: [UUID], context: ModelContext) throws -> [Subcategory] {
        guard !ids.isEmpty else { return [] }
        var lookup: [UUID: Subcategory] = [:]
        let all = try pageTable(Subcategory.self, context) ?? fetchAllOrThrow(FetchDescriptor<Subcategory>(), context)
        for s in all where lookup[s.shortcutID] == nil {
            lookup[s.shortcutID] = s
        }
        return ids.compactMap { lookup[$0] }
    }

    /// `[Account]` por sus `shortcutID` (CSV mirror de Budget). LANZA si no se puede leer.
    static func findAccounts(byShortcutIDs ids: [UUID], context: ModelContext) throws -> [Account] {
        guard !ids.isEmpty else { return [] }
        var lookup: [UUID: Account] = [:]
        let all = try pageTable(Account.self, context) ?? fetchAllOrThrow(FetchDescriptor<Account>(), context)
        for a in all where lookup[a.shortcutID] == nil {
            lookup[a.shortcutID] = a
        }
        return ids.compactMap { lookup[$0] }
    }

    /// `SyncIdentity` de un `syncID` (para el born-remote insert y el tombstone delete). Store sync-meta.
    static func fetchSyncIdentity(bySyncID id: UUID, context: ModelContext) -> SyncIdentity? {
        lenient("SyncIdentity") { try findSyncIdentity(bySyncID: id, context: context) }
    }
    static func findSyncIdentity(bySyncID id: UUID, context: ModelContext) throws -> SyncIdentity? {
        if let hit = pageLookup(SyncIdentity.self, id, context) { return hit }
        return try fetchFirstOrThrow(FetchDescriptor<SyncIdentity>(predicate: #Predicate { $0.syncID == id }), context)
    }

    /// `[Tag]` por sus `id` (CSV mirror). Fetch de TODOS + lookup en memoria (los Tags son pocos; evita
    /// las esquinas de `Array.contains` en `#Predicate`). Tolera ids duplicados (`Tag.byIDLookup`). LANZA si no se
    /// puede leer.
    static func findTags(byIDs ids: [UUID], context: ModelContext) throws -> [Tag] {
        guard !ids.isEmpty else { return [] }
        let lookup = Tag.byIDLookup(try pageTable(Tag.self, context) ?? fetchAllOrThrow(FetchDescriptor<Tag>(), context))
        return ids.compactMap { lookup[$0] }
    }

    /// Primera fila del descriptor. LANZA si el fetch falla: el que decide qué significa un fallo es el
    /// llamador (`find*` lo propaga; `fetch*` lo convierte en `nil` con `lenient`).
    private static func fetchFirstOrThrow<T: PersistentModel>(
        _ descriptor: FetchDescriptor<T>, _ context: ModelContext
    ) throws -> T? {
        if _testThrowOnFetchOf.contains(String(describing: T.self)) { throw EntityApplyFetchError.unreadable(String(describing: T.self)) }
        _testSingleRowFetches += 1
        var d = descriptor
        d.fetchLimit = 1
        return try context.fetch(d).first
    }

    /// Todas las filas del descriptor, con el mismo seam que `fetchFirstOrThrow`. LANZA si el fetch falla.
    private static func fetchAllOrThrow<T: PersistentModel>(
        _ descriptor: FetchDescriptor<T>, _ context: ModelContext
    ) throws -> [T] {
        if _testThrowOnFetchOf.contains(String(describing: T.self)) { throw EntityApplyFetchError.unreadable(String(describing: T.self)) }
        return try context.fetch(descriptor)
    }

    /// Semántica HISTÓRICA de los `fetch*`: un fetch fallido se lee `nil`. La conservan los llamadores que leen una
    /// señal y no deciden sobre ningún dato (`liveRowExists`). La resolución de refs y el pase de danglers usan
    /// `find*` desde el ticket `dangling-ref-repair-is-lost-when-its-row-cannot-be-read`.
    private static func lenient<T>(_ site: String, _ body: () throws -> T?) -> T? {
        do {
            return try body()
        } catch {
            #if DEBUG
            print("EntityApplyMap.fetch\(site) error: \(error)")
            #endif
            return nil
        }
    }

    // MARK: - Búsquedas de una página por LOTE (YALA-IOS-J, 2026-11-13)

    /// Las búsquedas de la página que `applyPage` está aplicando, o del pase de refs colgadas, o `nil` fuera de ellos. Las
    /// ponen y las quitan `CloudSyncEngine.applyPage` y `reresolveDanglingRefs` alrededor de su bucle; solo las consultan
    /// las búsquedas de ESE contexto.
    static var pageLookups: ApplyPageLookups?

    /// Las búsquedas de la página en curso si son de `context`; si no, `nil`.
    static func pageLookups(for context: ModelContext) -> ApplyPageLookups? {
        guard let lookups = pageLookups, lookups.context === context else { return nil }
        return lookups
    }

    /// Lo que la página ya tiene leído para `id`, o `nil` si no lo cubre (y entonces se busca como siempre).
    private static func pageLookup<M: PersistentModel>(_ type: M.Type, _ id: UUID, _ context: ModelContext) -> M?? {
        guard let lookups = pageLookups, lookups.context === context else { return nil }
        return lookups.lookup(type, id)
    }

    /// La tabla ENTERA de `M` si la página la leyó de una vez (destinos de refs y M2M), o `nil`.
    private static func pageTable<M: PersistentModel>(_ type: M.Type, _ context: ModelContext) -> [M]? {
        guard let lookups = pageLookups, lookups.context === context else { return nil }
        return lookups.wholeTable(type)
    }

    /// Lee por LOTE lo que una página va a buscar fila a fila: sus filas por tabla (un `IN` por tabla), sus identidades,
    /// relojes por unidad y danglers, y las tablas pequeñas que sus refs apuntan (cuentas, categorías, subcategorías,
    /// etiquetas) enteras.
    ///
    /// Sin esto, cada delta hacía de cinco a diez lecturas sueltas, y ninguna columna de búsqueda tiene índice: cada una
    /// recorría la tabla entera. Una página de 500 cambios sobre 4.000 movimientos tardaba 2,8 s en el hilo principal
    /// del simulador (4,8 s con 500 nuevos), y en el iPhone 14 de producción ~4 s por página durante toda la primera
    /// bajada de la nube (YALA-IOS-J, y con ella YALA-IOS-A).
    ///
    /// **Una lectura por lote que falla NO lanza: deja esa tabla sin cubrir**, y la búsqueda de esa fila va al `fetch` de
    /// siempre, que lanza como antes («no pude leer» nunca es «no hay nada»). Así la página falla exactamente donde
    /// fallaba, y una tabla que la página no llega a necesitar no la tumba.
    static func prepareLookups(for page: PulledPage, context: ModelContext) -> ApplyPageLookups {
        let lookups = ApplyPageLookups(context: context)
        var idsByTable: [String: [UUID]] = [:]
        for delta in page.deltas where isWired(table: delta.entityType) {
            idsByTable[delta.entityType, default: []].append(delta.syncID)
        }
        guard !idsByTable.isEmpty else { return lookups }
        let pageIDs = Array(Set(idsByTable.values.joined()))

        // Destinos de refs y M2M: tablas pequeñas, enteras.
        lookups.loadWholeTable(Account.self, key: { $0.shortcutID }) { try fetchAllOrThrow(FetchDescriptor<Account>(), context) }
        lookups.loadWholeTable(Category.self, key: { $0.syncID }) { try fetchAllOrThrow(FetchDescriptor<Category>(), context) }
        lookups.loadWholeTable(Subcategory.self, key: { $0.shortcutID }) {
            try fetchAllOrThrow(FetchDescriptor<Subcategory>(), context)
        }
        lookups.loadWholeTable(Tag.self, key: { $0.id }) { try fetchAllOrThrow(FetchDescriptor<Tag>(), context) }

        // Las filas de la página, por tabla. `CashFlowLine` y `CashFlowOverride` no: los borra en cascada su plan, y esa
        // cascada solo la ve un `fetch` (ver `ApplyPageLookups`).
        for (table, ids) in idsByTable {
            loadRows(table, ids: ids, into: lookups, context: context)
        }

        // Testigos de identidad, relojes por unidad y danglers de las filas de la página.
        lookups.load(SyncIdentity.self, ids: pageIDs, key: { $0.syncID }) { chunk in
            try fetchAllOrThrow(FetchDescriptor<SyncIdentity>(predicate: #Predicate { chunk.contains($0.syncID) }), context)
        }
        lookups.load(SyncUnitClock.self, ids: pageIDs, key: { $0.syncID }) { chunk in
            try fetchAllOrThrow(FetchDescriptor<SyncUnitClock>(predicate: #Predicate { chunk.contains($0.syncID) }), context)
        }
        lookups.loadDanglers(rows: pageIDs) { chunk in
            try fetchAllOrThrow(FetchDescriptor<SyncDanglingRef>(predicate: #Predicate { chunk.contains($0.rowSyncID) }), context)
        }
        return lookups
    }

    /// Lee por `IN` las filas `ids` de `table` en `lookups`. Sin caso: cuentas, categorías, subcategorías y etiquetas (van
    /// enteras con `loadWholeTable`) y `CashFlowLine`/`CashFlowOverride` (los borra en cascada su plan): se buscan como
    /// siempre. Lo comparten la página del apply y el pase de refs colgadas.
    private static func loadRows(_ table: String, ids: [UUID], into lookups: ApplyPageLookups, context: ModelContext) {
        switch table {
        case transactionItem.table:
            lookups.load(TransactionItem.self, ids: ids, key: { $0.syncID }) { chunk in
                let keys = chunk.map { Optional($0) }
                return try fetchAllOrThrow(FetchDescriptor<TransactionItem>(predicate: #Predicate { keys.contains($0.syncID) }), context)
            }
        case inboxDraft.table:
            lookups.load(InboxDraft.self, ids: ids, key: { $0.syncID }) { chunk in
                let keys = chunk.map { Optional($0) }
                return try fetchAllOrThrow(FetchDescriptor<InboxDraft>(predicate: #Predicate { keys.contains($0.syncID) }), context)
            }
        case favoritePayment.table:
            lookups.load(FavoritePayment.self, ids: ids, key: { $0.syncID }) { chunk in
                let keys = chunk.map { Optional($0) }
                return try fetchAllOrThrow(FetchDescriptor<FavoritePayment>(predicate: #Predicate { keys.contains($0.syncID) }), context)
            }
        case merchantMemory.table:
            lookups.load(MerchantMemory.self, ids: ids, key: { $0.syncID }) { chunk in
                let keys = chunk.map { Optional($0) }
                return try fetchAllOrThrow(FetchDescriptor<MerchantMemory>(predicate: #Predicate { keys.contains($0.syncID) }), context)
            }
        case exchangeRate.table:
            lookups.load(ExchangeRate.self, ids: ids, key: { $0.syncID }) { chunk in
                let keys = chunk.map { Optional($0) }
                return try fetchAllOrThrow(FetchDescriptor<ExchangeRate>(predicate: #Predicate { keys.contains($0.syncID) }), context)
            }
        case budget.table:
            lookups.load(Budget.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<Budget>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        case scheduledPayment.table:
            lookups.load(ScheduledPayment.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<ScheduledPayment>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        case notificationItem.table:
            lookups.load(NotificationItem.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<NotificationItem>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        case cashFlowPlan.table:
            lookups.load(CashFlowPlan.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<CashFlowPlan>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        case groupBridgePreference.table:
            lookups.load(GroupBridgePreference.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<GroupBridgePreference>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        case savingsGoal.table:
            lookups.load(SavingsGoal.self, ids: ids, key: { $0.id }) { chunk in
                try fetchAllOrThrow(FetchDescriptor<SavingsGoal>(predicate: #Predicate { chunk.contains($0.id) }), context)
            }
        default:
            break  // cuentas, categorías, subcategorías y etiquetas ya van enteras; el resto se busca como siempre.
        }
    }

    /// Lee por LOTE lo que el pase final de refs colgadas (`CloudSyncEngine.reresolveDanglingRefs`) va a buscar de dos en dos
    /// por dangler: la fila origen (un `IN` por tabla), los destinos que son filas de tablas grandes (movimientos, pagos
    /// planificados, planes de flujo) y enteras las tablas pequeñas a las que apuntan las refs (cuentas, categorías,
    /// subcategorías).
    ///
    /// Sin esto, el pase hacía dos lecturas sueltas por dangler, sin índice, en el hilo principal y al final de CADA ciclo de
    /// la nube: 800 danglers sobre 4.000 movimientos eran 3,5 s en el simulador (YALA-IOS-13, 2026-11-20). Mismo contrato
    /// que `prepareLookups`: una lectura por lote que falla deja la tabla sin cubrir y la búsqueda de esa fila va al `fetch`
    /// de siempre, que lanza (`.unreadable`, el dangler se conserva). El pase solo fija relaciones y borra danglers, que
    /// esta caché no guarda: lo que lee no cambia mientras vive.
    static func prepareDanglerLookups(for danglers: [SyncDanglingRef], context: ModelContext) -> ApplyPageLookups {
        let lookups = ApplyPageLookups(context: context)
        guard !danglers.isEmpty else { return lookups }
        // Enteras, solo las que algún dangler va a consultar: un dangler que nunca se resuelve no hace leer cuentas,
        // categorías y subcategorías en cada ciclo si no apunta a ellas.
        var whole: Set<DanglerWholeTable> = []
        for dangler in danglers { whole.formUnion(danglerWholeTables(dangler)) }
        if whole.contains(.account) {
            lookups.loadWholeTable(Account.self, key: { $0.shortcutID }) { try fetchAllOrThrow(FetchDescriptor<Account>(), context) }
        }
        if whole.contains(.category) {
            lookups.loadWholeTable(Category.self, key: { $0.syncID }) { try fetchAllOrThrow(FetchDescriptor<Category>(), context) }
        }
        if whole.contains(.subcategory) {
            lookups.loadWholeTable(Subcategory.self, key: { $0.shortcutID }) {
                try fetchAllOrThrow(FetchDescriptor<Subcategory>(), context)
            }
        }
        var idsByTable: [String: [UUID]] = [:]
        for dangler in danglers {
            idsByTable[dangler.entityTable, default: []].append(dangler.rowSyncID)
            if let targetTable = danglerTargetRowTable(dangler) {
                idsByTable[targetTable, default: []].append(dangler.targetUUID)
            }
        }
        for (table, ids) in idsByTable {
            loadRows(table, ids: ids, into: lookups, context: context)
        }
        return lookups
    }

    enum DanglerWholeTable: Hashable { case account, category, subcategory }

    /// Las tablas pequeñas, leídas enteras, que consulta la re-resolución de un dangler: la del destino de cada ref a
    /// cuenta, categoría o subcategoría, y la de la fila origen cuando es una subcategoría. Espejo de las ramas de
    /// `reresolveDanglerReadingStrictly`, como `danglerTargetRowTable`.
    private static func danglerWholeTables(_ dangler: SyncDanglingRef) -> Set<DanglerWholeTable> {
        switch (dangler.entityTable, dangler.column) {
        case (subcategory.table, "category_ref"): return [.category, .subcategory]
        case (_, "account_ref"), (_, "destination_account_ref"): return [.account]
        case (_, "category_ref"), (_, "category_id"): return [.category]
        case (_, "subcategory_ref"): return [.subcategory]
        default: return []
        }
    }

    /// La tabla del DESTINO de un dangler cuando el destino es una fila de las que se leen por `IN` (no una tabla que ya va
    /// entera). Espejo de los destinos de `reresolveDanglerReadingStrictly`: un caso nuevo ahí con destino en otra tabla
    /// grande se añade aquí, o su destino se sigue buscando fila a fila.
    private static func danglerTargetRowTable(_ dangler: SyncDanglingRef) -> String? {
        switch (dangler.entityTable, dangler.column) {
        case (inboxDraft.table, "approved_transaction_ref"): return transactionItem.table
        case (cashFlowLine.table, "scheduled_payment_ref"): return scheduledPayment.table
        case (cashFlowLine.table, "plan_ref"): return cashFlowPlan.table
        default: return nil  // cuentas, categorías y subcategorías van enteras; la línea del ajuste, como siempre (cascada)
        }
    }

    /// Tipos (nombre de clase) cuyas lecturas estrictas (`find*`, `fetchAllOrThrow` de los M2M, el registro
    /// `SyncDanglingRef`) y cuyo barrido `deleteLiveRows` LANZAN como si la base no se dejara leer. Vacío = nunca.
    /// SOLO tests (tickets `apply-overwrites-a-pending-local-write-without-its-guards` y
    /// `dangling-ref-repair-is-lost-when-its-row-cannot-be-read`).
    static var _testThrowOnFetchOf: Set<String> = []

    /// Búsquedas de UNA fila que llegaron al almacén (`fetchFirstOrThrow`). Testigo de `SentryHangs2026Nov`: con las
    /// búsquedas por lote, una página no hace una por delta. Solo lo leen y lo ponen a cero los tests.
    static var _testSingleRowFetches = 0
}

/// Las refs de movimientos que el pase de refs colgadas resolvió, para asignarlas EN BLOQUE desde el lado de la lista
/// (`Category.transactions`, `Subcategory.transactions`, `Account.transactions`).
///
/// Asignar `tx.category = c` una a una cuesta lo que mide la lista inversa de `c`: SwiftData la reescribe en cada asignación.
/// Con una categoría de 3.200 movimientos eran ~3 ms por asignación en el simulador (200 asignaciones, 0,6 s); añadir los
/// 200 de una vez a la lista, 0,009 s (YALA-IOS-13, 2026-11-20). El resultado es el mismo: SwiftData mantiene el otro lado.
///
/// Si el mismo movimiento recibe dos destinos para la misma columna (danglers duplicados, sin `.unique`), gana el último,
/// como con la asignación suelta. Un movimiento que ya apunta a su destino no se vuelve a añadir.
@MainActor
final class DanglerRelationshipBatch {
    private var category: [ObjectIdentifier: (row: TransactionItem, target: Category)] = [:]
    private var subcategory: [ObjectIdentifier: (row: TransactionItem, target: Subcategory)] = [:]
    private var account: [ObjectIdentifier: (row: TransactionItem, target: Account)] = [:]

    func assign(_ row: TransactionItem, category target: Category) { category[ObjectIdentifier(row)] = (row, target) }
    func assign(_ row: TransactionItem, subcategory target: Subcategory) { subcategory[ObjectIdentifier(row)] = (row, target) }
    func assign(_ row: TransactionItem, account target: Account) { account[ObjectIdentifier(row)] = (row, target) }

    /// Asignaciones hechas en bloque (las que no apuntaban ya a su destino) desde que el test lo puso a cero. Solo lo leen
    /// y lo ponen a cero los tests.
    static var _testBulkAssigned = 0

    /// Asigna todo lo apuntado: una escritura de la lista por destino.
    func flush() {
        for (target, rows) in Self.byTarget(category.values.filter { $0.row.category !== $0.target }) {
            target.transactions = (target.transactions ?? []) + rows
            Self._testBulkAssigned += rows.count
        }
        for (target, rows) in Self.byTarget(subcategory.values.filter { $0.row.subcategory !== $0.target }) {
            target.transactions = (target.transactions ?? []) + rows
            Self._testBulkAssigned += rows.count
        }
        for (target, rows) in Self.byTarget(account.values.filter { $0.row.account !== $0.target }) {
            target.transactions = (target.transactions ?? []) + rows
            Self._testBulkAssigned += rows.count
        }
        category = [:]
        subcategory = [:]
        account = [:]
    }

    private static func byTarget<T: AnyObject>(
        _ pairs: [(row: TransactionItem, target: T)]
    ) -> [(T, [TransactionItem])] {
        var order: [ObjectIdentifier] = []
        var grouped: [ObjectIdentifier: (T, [TransactionItem])] = [:]
        for pair in pairs {
            let key = ObjectIdentifier(pair.target)
            if grouped[key] == nil { order.append(key); grouped[key] = (pair.target, []) }
            grouped[key]?.1.append(pair.row)
        }
        return order.compactMap { grouped[$0] }
    }
}

/// Una lectura de la que depende el apply (búsqueda de fila, barrido) lanzó. El payload es el tipo, sin PII.
enum EntityApplyFetchError: Error { case unreadable(String) }

/// Lo que UNA página del apply tiene leído por lote (`EntityApplyMap.prepareLookups`). Contesta por las filas que CUBRE:
/// las que pidió (aunque no existieran: «no está» también es respuesta) o, en una tabla leída entera, cualquiera. Lo que
/// no cubre lo busca el llamador como siempre.
///
/// Se mantiene al día con lo que la propia página escribe: `noteInserted` (born-remote, testigo de identidad, dangler) y
/// `noteDeleted` (tombstone). Lo que se escribe por otro camino se suelta con `forget`, y la siguiente búsqueda de esa
/// fila vuelve al `fetch`. Una fila borrada no se devuelve (`isDeleted`). Los tipos que se borran en CASCADA
/// (`CashFlowLine`, `CashFlowOverride`) no se cubren: esa propagación solo la ve un `fetch` del contexto.
@MainActor
final class ApplyPageLookups {
    let context: ModelContext
    /// Por tipo: filas por su clave. Varias por clave si el almacén las tiene repetidas (sin `.unique` por CloudKit).
    private var rows: [ObjectIdentifier: [UUID: [any PersistentModel]]] = [:]
    /// Por tipo: las claves que se pidieron y se leyeron. Una tabla entera las cubre todas (`wholeTables`).
    private var covered: [ObjectIdentifier: Set<UUID>] = [:]
    private var wholeTables: [ObjectIdentifier: [any PersistentModel]] = [:]
    private var danglers: [DanglerKey: [SyncDanglingRef]] = [:]
    private var danglerRows: Set<UUID> = []

    private struct DanglerKey: Hashable { let row: UUID; let column: String }

    /// Tamaño de cada `IN`: muy por debajo del límite de variables de SQLite.
    nonisolated static let chunkSize = 400

    /// Lecturas por lote hechas al preparar la página. Testigo de `SentryHangs2026Nov`: no depende de la página.
    private(set) var batchReads = 0

    init(context: ModelContext) { self.context = context }

    // MARK: Carga

    func loadWholeTable<M: PersistentModel>(_ type: M.Type, key: (M) -> UUID?, fetch: () throws -> [M]) {
        let id = ObjectIdentifier(type)
        do {
            batchReads += 1
            let models = try fetch()
            var byKey: [UUID: [any PersistentModel]] = [:]
            for model in models { if let k = key(model) { byKey[k, default: []].append(model) } }
            rows[id] = byKey
            wholeTables[id] = models
        } catch {
            forgetType(id)  // sin cubrir: la búsqueda de cada fila lanza como antes
        }
    }

    func load<M: PersistentModel>(_ type: M.Type, ids: [UUID], key: (M) -> UUID?, fetch: ([UUID]) throws -> [M]) {
        let id = ObjectIdentifier(type)
        guard wholeTables[id] == nil, !ids.isEmpty else { return }
        let unique = Array(Set(ids))
        var byKey = rows[id] ?? [:]
        do {
            var start = 0
            while start < unique.count {
                let chunk = Array(unique[start..<min(start + Self.chunkSize, unique.count)])
                batchReads += 1
                for model in try fetch(chunk) { if let k = key(model) { byKey[k, default: []].append(model) } }
                start += Self.chunkSize
            }
            rows[id] = byKey
            covered[id, default: []].formUnion(unique)
        } catch {
            forgetType(id)
        }
    }

    func loadDanglers(rows pageRows: [UUID], fetch: ([UUID]) throws -> [SyncDanglingRef]) {
        let unique = Array(Set(pageRows))
        var byKey: [DanglerKey: [SyncDanglingRef]] = [:]
        do {
            var start = 0
            while start < unique.count {
                let chunk = Array(unique[start..<min(start + Self.chunkSize, unique.count)])
                batchReads += 1
                for d in try fetch(chunk) { byKey[DanglerKey(row: d.rowSyncID, column: d.column), default: []].append(d) }
                start += Self.chunkSize
            }
            danglers = byKey
            danglerRows = Set(unique)
        } catch {
            danglers = [:]
            danglerRows = []
        }
    }

    // MARK: Consulta

    /// `nil` = no cubierta (búscala como siempre); `.some(nil)` = leída y no está; `.some(m)` = la primera viva.
    func lookup<M: PersistentModel>(_ type: M.Type, _ key: UUID) -> M?? {
        let id = ObjectIdentifier(type)
        guard wholeTables[id] != nil || covered[id]?.contains(key) == true else { return nil }
        for model in rows[id]?[key] ?? [] {
            if let typed = model as? M, !typed.isDeleted { return .some(typed) }
        }
        return .some(nil)
    }

    func wholeTable<M: PersistentModel>(_ type: M.Type) -> [M]? {
        wholeTables[ObjectIdentifier(type)]?.compactMap { ($0 as? M).flatMap { $0.isDeleted ? nil : $0 } }
    }

    func dangler(row: UUID, column: String) -> SyncDanglingRef?? {
        guard danglerRows.contains(row) else { return nil }
        return .some(danglers[DanglerKey(row: row, column: column)]?.first { !$0.isDeleted })
    }

    // MARK: Lo que la página escribe

    func noteInserted<M: PersistentModel>(_ model: M, key: UUID) {
        let id = ObjectIdentifier(type(of: model))
        guard wholeTables[id] != nil || covered[id]?.contains(key) == true else { return }
        rows[id, default: [:]][key, default: []].append(model)
        wholeTables[id]?.append(model)
    }

    /// Por IDENTIDAD, no por `isDeleted`: un objeto insertado y borrado en la misma página puede no decirlo.
    func noteDeleted<M: PersistentModel>(_ model: M, key: UUID) {
        let id = ObjectIdentifier(type(of: model))
        rows[id]?[key]?.removeAll { ($0 as AnyObject) === model }
        wholeTables[id]?.removeAll { ($0 as AnyObject) === model }
    }

    /// Una escritura de `key` por un camino que la página no sigue: la próxima búsqueda vuelve al `fetch`.
    func forget<M: PersistentModel>(_ type: M.Type, key: UUID) {
        let id = ObjectIdentifier(type)
        if wholeTables[id] != nil { forgetType(id); return }
        covered[id]?.remove(key)
        rows[id]?[key] = nil
    }

    func noteDanglerInserted(_ dangler: SyncDanglingRef) {
        guard danglerRows.contains(dangler.rowSyncID) else { return }
        danglers[DanglerKey(row: dangler.rowSyncID, column: dangler.column), default: []].append(dangler)
    }

    func noteDanglerDeleted(_ dangler: SyncDanglingRef, row: UUID, column: String) {
        danglers[DanglerKey(row: row, column: column)]?.removeAll { $0 === dangler }
    }

    private func forgetType(_ id: ObjectIdentifier) {
        rows[id] = nil
        covered[id] = nil
        wholeTables[id] = nil
    }
}
