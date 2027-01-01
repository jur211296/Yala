//
//  EntityEmissionMap.swift
//  Yala
//
//  Mapa DECLARATIVO por entidad del Modo Nube (incremento I8c): `propiedad Swift → (columna Postgres,
//  builder de CanonValue)`. Es la SSOT de la proyección de DOMINIO LIMPIO (§d.1) que consume
//  `DeltaEmitter` para producir el `fields` canónico c1 del cable de sync. Una entrada por columna del
//  `capability_manifest.json` (cruzado por `EntityEmissionParityTests`), NUNCA columnas server-authored
//  ni de identidad (`sync_id`/`hlc`/… — esas las gobierna el backend / el propio outbox).
//
//  Principios (§d.1 + §d.4bis):
//  - **Dominio LIMPIO**: los CSV mirrors CRUDOS no viajan. Las columnas `uuid[]` (`tag_refs`,
//    `subcategory_ids`, `account_ids`) se emiten RESUELTAS a los syncIDs del destino vía los helpers
//    `resolvedXIDs()`/`resolvedTagIDs()` (leen el CSV mirror SSOT, no la relación M2M lazy cruda —
//    gotcha del repo). El lowercase de los UUID lo hace el codec (aquí se pasa `.uuid`/`.uuidArray`).
//    Los `split_participant_ids_raw`/`split_values_raw` de `scheduled_payments` SÍ son TEXT opaco en la
//    DDL (config de split ordenada, pares uuid:value) → viajan como `.string`.
//  - **`sync_id_source` del destino**: un `_ref` apunta a la IDENTIDAD de sync del destino, que varía por
//    entidad (Category/TX/InboxDraft/… = `syncID` sintético; Account/Subcategory = `shortcutID`;
//    Tag/ScheduledPayment/Budget/CashFlow*/… = `id`). Ver `capability_manifest.json:sync_id_source`.
//  - **Grupos de coherencia** (`group` en cada `ColumnEmitter`): money/split/budget/tx_split. Membresía
//    CONGELADA (espeja `capability_manifest.json:coherence_groups`) — la expansión al grupo entero
//    (invariante de emisión) la hace `DeltaEmitter`, no este mapa.
//
//  Cobertura: las 16 entidades de dominio, TODAS cableadas al `CloudSyncEngine` (I12). Las 6 originales
//  (TransactionItem/InboxDraft/Category/FavoritePayment/MerchantMemory/ExchangeRate) usan `syncID`
//  sintético; las 10 restantes usan su UUID EXISTENTE (`Account.shortcutID`/`Subcategory.shortcutID`;
//  `.id` en el resto). Cada entidad declara `columnKeyPaths` (mapping keypath→columna para el PATCH
//  parcial del path de UPDATE).
//
//  `@MainActor`: los builders leen `@Model`/relaciones (aislados al main actor bajo
//  `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`).
//

import Foundation

// MARK: - Builders puros de CanonValue (extracción de valor ya desreferenciado → CanonValue)

/// Helpers puros que envuelven un valor Swift YA extraído del modelo en su `CanonValue` canónico.
/// `nonisolated`: no tocan el actor (reciben escalares/arrays, no `@Model`). La tri-estado de opcionales
/// se resuelve aquí: opcional-a-nil → `.null` (columna tocada-y-puesta-a-NULL, ≠ columna ausente §d.1).
nonisolated enum Emit {

    /// Texto opcional: nil → `.null`.
    static func text(_ s: String?) -> CanonValue { s.map(CanonValue.string) ?? .null }

    /// Dinero opcional (escala 4): nil → `.null`.
    static func money(_ d: Double?) -> CanonValue { d.map(CanonValue.money) ?? .null }

    /// Tasa opcional (escala 8): nil → `.null`.
    static func rate(_ d: Double?) -> CanonValue { d.map(CanonValue.rate) ?? .null }

    /// Entero opcional: nil → `.null`.
    static func int(_ n: Int?) -> CanonValue { n.map(CanonValue.int) ?? .null }

    /// Timestamp opcional: nil → `.null`.
    static func timestamp(_ d: Date?) -> CanonValue { d.map(CanonValue.timestamp) ?? .null }

    /// FK opcional a un `UUID` (identidad de sync del destino): nil → `.null`.
    static func ref(_ id: UUID?) -> CanonValue { id.map(CanonValue.uuid) ?? .null }

    /// FK opcional guardada como `String` (p.ej. `scheduledPaymentID`): parsea a UUID o `.null`.
    static func refFromString(_ s: String?) -> CanonValue {
        guard let s, let id = UUID(uuidString: s) else { return .null }
        return .uuid(id)
    }

    /// Array `uuid[]` resuelto (tag_refs/subcategory_ids/…): vacío/nil → `.uuidArray([])`. Con esa array
    /// vacía el codec OMITE la key si la columna es SINGLETON ("sin filtro", ≠ null ≠ []) y emite `[]`
    /// explícito si pertenece a un grupo de coherencia (DIFERIDOS #25 opción 1). El orden/dedup/lowercase
    /// los aplica el codec.
    static func uuidArray(_ ids: Set<UUID>?) -> CanonValue { .uuidArray(Array(ids ?? [])) }

    /// Un `Double?` de confianza que la DDL modela como TEXT: nil → `.null`; si no, su repr decimal.
    static func doubleText(_ d: Double?) -> CanonValue { d.map { .string(String($0)) } ?? .null }

    /// Columna `text[]` desde un array Swift: JSON array de strings vía `.dataJSON` (el codec lo
    /// re-canonicaliza recursivamente preservando el orden). v1 no tiene un case `CanonValue` para
    /// `text[]`; el JSON-array es la representación determinista sobre el cable (PostgREST la acepta).
    static func textArray(_ items: [String]) -> CanonValue {
        do {
            let data = try JSONEncoder().encode(items)
            return .dataJSON(data)
        } catch {
            #if DEBUG
            print("Emit.textArray: encode error: \(error)")
            #endif
            return .dataJSON(Data("[]".utf8))
        }
    }

    /// Columna `text[]` desde un CSV `"a,b,c"`: nil → `.null`; si no, JSON array de los tokens (orden
    /// preservado). Vacío (`""`) → `[]`.
    static func csvTextArray(_ csv: String?) -> CanonValue {
        guard let csv else { return .null }
        let items = csv.split(separator: ",").map(String.init)
        return textArray(items)
    }

    /// Día civil (§d.1/S9) desde el instante de un `Date`, en el calendario dado (default `.current`).
    /// La derivación `{picker_components} → local_day` vive AQUÍ (I8c): se extraen los componentes
    /// año/mes/día en el calendario del usuario y se re-posiciona a MEDIANOCHE UTC de ese día civil (el
    /// codec luego formatea `YYYY-MM-DD` del prefijo de la T-CANON). Inyectar un calendario UTC lo hace
    /// determinista en tests.
    static func localDay(_ date: Date, _ calendar: Calendar) -> CanonValue {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = comps.year, let m = comps.month, let d = comps.day else {
            return .localDay(date)  // fallback defensivo (componentes inesperadamente nil)
        }
        let days = CanonicalTime.daysFromCivil(year: Int64(y), month: Int64(m), day: Int64(d))
        let midnightUTC = Date(timeIntervalSince1970: Double(days) * 86_400)
        return .localDay(midnightUTC)
    }
}

// MARK: - ColumnEmitter / EntityEmission

/// Emisor de UNA columna Postgres: su nombre, su grupo de coherencia (o `nil` = unidad singleton
/// field-level) y el builder que lee el modelo y produce el `CanonValue`.
@MainActor
struct ColumnEmitter<Model: AnyObject> {
    let column: String
    let group: String?
    /// Versión del manifest que estrena la columna (`since` en `capability_manifest.json`). Una columna con
    /// `since` mayor que la versión que habla el teléfono (`SyncCapability.declaredLevel`) ni se emite ni se
    /// hashea: el backend aún no la conoce. Las de antes de que existiera esto son 1.
    let since: Int
    let build: (Model, Calendar) -> CanonValue

    init(_ column: String, group: String? = nil, since: Int = 1,
         _ build: @escaping (Model, Calendar) -> CanonValue) {
        self.column = column
        self.group = group
        self.since = since
        self.build = build
    }
}

/// Proyección completa de una entidad: su tabla Postgres, sus emisores por columna, y (solo entidades
/// cableadas) el mapping keypath→columnas para el PATCH parcial del path de UPDATE.
@MainActor
struct EntityEmission<Model: AnyObject> {
    let table: String
    let emitters: [ColumnEmitter<Model>]
    /// keypath de propiedad → columna(s) que toca (para el UPDATE PATCH parcial). Una prop puede tocar
    /// varias columnas (p.ej. `date` → `date` + `local_day`; la relación M2M y su CSV mirror → el mismo
    /// `tag_refs`). `syncID` NUNCA está aquí (es la PK, no columna de dominio). Vacío en las 10 entidades
    /// aún no cableadas.
    let columnKeyPaths: [PartialKeyPath<Model>: [String]]
    /// Versión del manifest que estrena la TABLA (`since` de la entidad en `capability_manifest.json`). Con un nivel
    /// menor la tabla no existe para el backend: ninguna fila se emite, se sube ni se hashea (el Worker la salta entera
    /// en el pull y en el Merkle). Las 16 de antes de Metas 2.4 son 1.
    let since: Int

    init(
        table: String,
        since: Int = 1,
        emitters: [ColumnEmitter<Model>],
        columnKeyPaths: [PartialKeyPath<Model>: [String]] = [:]
    ) {
        self.table = table
        self.since = since
        self.emitters = emitters
        self.columnKeyPaths = columnKeyPaths
    }

    /// ¿Existe la tabla en la versión `level` del manifest?
    func exists(at level: Int) -> Bool { since <= level }

    /// Set de columnas emitidas (para el parity contra el manifest). TODAS, con cualquier `since`.
    var columns: Set<String> { Set(emitters.map(\.column)) }

    /// Los emisores que existen en la versión `level` del manifest (`since <= level`). Lo que viaja y lo que
    /// se hashea sale de aquí, nunca de `emitters` a secas.
    func emitters(upTo level: Int) -> [ColumnEmitter<Model>] { emitters.filter { $0.since <= level } }

    /// Columnas que existen en la versión `level` del manifest.
    func columns(upTo level: Int) -> Set<String> { Set(emitters(upTo: level).map(\.column)) }

    /// columna → group_key (solo las columnas agrupadas). Para el parity y la expansión de grupos.
    var groupByColumn: [String: String] {
        var m: [String: String] = [:]
        for e in emitters where e.group != nil { m[e.column] = e.group! }
        return m
    }
}

// MARK: - EntityEmissionMap

/// Registro declarativo de las 16 entidades de dominio.
@MainActor
enum EntityEmissionMap {

    // MARK: tx_items (money + tx_split) — CABLEADA

    static let transactionItem = EntityEmission<TransactionItem>(
        table: "tx_items",
        emitters: [
            ColumnEmitter("date") { m, _ in .timestamp(m.date) },
            ColumnEmitter("local_day") { m, cal in Emit.localDay(m.date, cal) },
            ColumnEmitter("amount", group: "money") { m, _ in .money(m.amount) },
            ColumnEmitter("currency_code") { m, _ in .string(m.currencyCode) },
            ColumnEmitter("note") { m, _ in Emit.text(m.note) },
            ColumnEmitter("category_ref") { m, _ in Emit.ref(m.category?.syncID) },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("account_ref") { m, _ in Emit.ref(m.account?.shortcutID) },
            ColumnEmitter("tag_refs") { m, _ in Emit.uuidArray(m.resolvedTagIDs()) },
            ColumnEmitter("amount_in_preferred_currency", group: "money") { m, _ in .money(m.amountInPreferredCurrency) },
            ColumnEmitter("preferred_currency_code", group: "money") { m, _ in .string(m.preferredCurrencyCode) },
            ColumnEmitter("exchange_rate", group: "money") { m, _ in .rate(m.exchangeRate) },
            ColumnEmitter("is_exchange_rate_provisional", group: "money") { m, _ in .bool(m.isExchangeRateProvisional) },
            ColumnEmitter("need_override") { m, _ in Emit.text(m.needOverride) },
            ColumnEmitter("scheduled_payment_ref") { m, _ in Emit.refFromString(m.scheduledPaymentID) },
            ColumnEmitter("balance_adjustment_type") { m, _ in Emit.text(m.balanceAdjustmentType) },
            ColumnEmitter("transfer_pair_id") { m, _ in Emit.text(m.transferPairID) },
            ColumnEmitter("split_expense_id") { m, _ in Emit.text(m.splitExpenseID) },
            ColumnEmitter("split_group_zone_id") { m, _ in Emit.text(m.splitGroupZoneID) },
            ColumnEmitter("split_settlement_id") { m, _ in Emit.text(m.splitSettlementID) },
            ColumnEmitter("split_total_amount", group: "tx_split") { m, _ in Emit.money(m.splitTotalAmount) },
            ColumnEmitter("split_type", group: "tx_split") { m, _ in Emit.text(m.splitType) },
            ColumnEmitter("split_my_value", group: "tx_split") { m, _ in Emit.money(m.splitMyValue) },
            ColumnEmitter("split_divisor", group: "tx_split") { m, _ in Emit.money(m.splitDivisor) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            // Grupos B (card 1): la receta de tu parte en líneas, tal cual se guarda. Columna posterior al lanzamiento:
            // no viaja hasta que el backend anuncia la versión que la conoce.
            ColumnEmitter("split_lines_raw", since: SyncCapability.splitLinesSince) { m, _ in Emit.text(m.splitLinesRaw) },
            // La categoría que el grupo le puso al registro (regla A, 2026-12-03). `nil` en todo registro de antes y en
            // los que no son de un gasto de grupo: la columna nace NULL en el servidor, sin valor por defecto que divergir.
            ColumnEmitter("subcategory_from_group_id", since: SyncCapability.subcategoryFromGroupSince) { m, _ in
                Emit.text(m.subcategoryFromGroupID)
            },
            // La compra en cuotas con tarjeta (Cuotas 2.4): número de cuotas, TEA (fracción, `nil` sin intereses) y
            // primera cuota. `nil` en todo gasto que no está en cuotas: las columnas nacen NULL en el servidor.
            ColumnEmitter("installment_count", since: SyncCapability.cuotasSince) { m, _ in Emit.int(m.installmentCount) },
            ColumnEmitter("installment_annual_rate", since: SyncCapability.cuotasSince) { m, _ in
                Emit.rate(m.installmentAnnualRate)
            },
            ColumnEmitter("installment_first_due_date", since: SyncCapability.cuotasSince) { m, _ in
                Emit.timestamp(m.installmentFirstDueDate)
            },
            // Cuántas de las últimas cuotas se adelantaron (card YAL-598). `nil` sin adelanto: la columna nace NULL.
            ColumnEmitter("installment_prepaid_count", since: SyncCapability.cuotasAdelantoSince) { m, _ in
                Emit.int(m.installmentPrepaidCount)
            },
            // La unión entre un gasto y sus devoluciones (cards YAL-919 y YAL-920). `nil` sin unión: la columna nace NULL.
            ColumnEmitter("refund_bag_id", since: SyncCapability.devolucionesSince) { m, _ in Emit.text(m.refundBagID) },
            // De qué meta salió el gasto (Metas 2.4): `uso:<meta>` o `interes`. `nil` en todo lo demás: la columna nace
            // NULL en el servidor.
            ColumnEmitter("meta_ref", since: SyncCapability.metasSince) { m, _ in Emit.text(m.metaRef) },
        ],
        columnKeyPaths: [
            \TransactionItem.date: ["date", "local_day"],
            \TransactionItem.amount: ["amount"],
            \TransactionItem.currencyCode: ["currency_code"],
            \TransactionItem.note: ["note"],
            \TransactionItem.category: ["category_ref"],
            \TransactionItem.subcategory: ["subcategory_ref"],
            \TransactionItem.account: ["account_ref"],
            \TransactionItem.tags: ["tag_refs"],
            \TransactionItem.tagIDs: ["tag_refs"],
            \TransactionItem.amountInPreferredCurrency: ["amount_in_preferred_currency"],
            \TransactionItem.preferredCurrencyCode: ["preferred_currency_code"],
            \TransactionItem.exchangeRate: ["exchange_rate"],
            \TransactionItem.isExchangeRateProvisional: ["is_exchange_rate_provisional"],
            \TransactionItem.needOverride: ["need_override"],
            \TransactionItem.scheduledPaymentID: ["scheduled_payment_ref"],
            \TransactionItem.balanceAdjustmentType: ["balance_adjustment_type"],
            \TransactionItem.transferPairID: ["transfer_pair_id"],
            \TransactionItem.splitExpenseID: ["split_expense_id"],
            \TransactionItem.splitGroupZoneID: ["split_group_zone_id"],
            \TransactionItem.splitSettlementID: ["split_settlement_id"],
            \TransactionItem.splitTotalAmount: ["split_total_amount"],
            \TransactionItem.splitType: ["split_type"],
            \TransactionItem.splitMyValue: ["split_my_value"],
            \TransactionItem.splitDivisor: ["split_divisor"],
            \TransactionItem.createdAt: ["created_at"],
            \TransactionItem.splitLinesRaw: ["split_lines_raw"],
            \TransactionItem.subcategoryFromGroupID: ["subcategory_from_group_id"],
            \TransactionItem.installmentCount: ["installment_count"],
            \TransactionItem.installmentAnnualRate: ["installment_annual_rate"],
            \TransactionItem.installmentFirstDueDate: ["installment_first_due_date"],
            \TransactionItem.installmentPrepaidCount: ["installment_prepaid_count"],
            \TransactionItem.refundBagID: ["refund_bag_id"],
            \TransactionItem.metaRef: ["meta_ref"],
        ]
    )

    // MARK: scheduled_payments (split) — CABLEADA (I12; identidad = `id`)

    static let scheduledPayment = EntityEmission<ScheduledPayment>(
        table: "scheduled_payments",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("note") { m, _ in Emit.text(m.note) },
            ColumnEmitter("amount", group: "split") { m, _ in .money(m.amount) },
            ColumnEmitter("currency_code") { m, _ in .string(m.currencyCode) },
            ColumnEmitter("is_variable_amount") { m, _ in .bool(m.isVariableAmount) },
            ColumnEmitter("transaction_type") { m, _ in .string(m.transactionType) },
            ColumnEmitter("account_ref") { m, _ in Emit.ref(m.account?.shortcutID) },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("tag_refs") { m, _ in Emit.uuidArray(m.resolvedTagIDs()) },
            ColumnEmitter("need_override") { m, _ in Emit.text(m.needOverride) },
            ColumnEmitter("is_recurring") { m, _ in .bool(m.isRecurring) },
            ColumnEmitter("recurrence_type") { m, _ in .string(m.recurrenceType) },
            ColumnEmitter("recurrence_interval") { m, _ in .int(m.recurrenceInterval) },
            ColumnEmitter("next_due_date") { m, _ in .timestamp(m.nextDueDate) },
            ColumnEmitter("day_of_month") { m, _ in Emit.int(m.dayOfMonth) },
            ColumnEmitter("selected_weekdays") { m, _ in Emit.csvTextArray(m.selectedWeekdays) },
            ColumnEmitter("yearly_month") { m, _ in Emit.int(m.yearlyMonth) },
            ColumnEmitter("yearly_day") { m, _ in Emit.int(m.yearlyDay) },
            ColumnEmitter("end_date") { m, _ in Emit.timestamp(m.endDate) },
            ColumnEmitter("payment_category") { m, _ in .string(m.paymentCategory) },
            ColumnEmitter("notify_on_due_date") { m, _ in .bool(m.notifyOnDueDate) },
            ColumnEmitter("notify_days_before") { m, _ in .int(m.notifyDaysBefore) },
            ColumnEmitter("is_active") { m, _ in .bool(m.isActive) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("last_paid_date") { m, _ in Emit.timestamp(m.lastPaidDate) },
            ColumnEmitter("skipped_dates_raw") { m, _ in Emit.csvTextArray(m.skippedDatesRaw) },
            ColumnEmitter("group_zone_id") { m, _ in Emit.text(m.groupZoneID) },
            ColumnEmitter("split_total_amount", group: "split") { m, _ in Emit.money(m.splitTotalAmount) },
            ColumnEmitter("split_type", group: "split") { m, _ in Emit.text(m.splitType) },
            ColumnEmitter("split_participant_ids_raw", group: "split") { m, _ in Emit.text(m.splitParticipantIDsRaw) },
            ColumnEmitter("split_values_raw", group: "split") { m, _ in Emit.text(m.splitValuesRaw) },
            // Logo propio (2026-11-20): la referencia de la foto en Storage, nunca la foto. Columna posterior al
            // lanzamiento: no viaja hasta que el backend anuncia la versión que la conoce.
            ColumnEmitter("custom_logo_ref", since: SyncCapability.customLogoSince) { m, _ in Emit.text(m.customLogoRef) },
            // Logo del catálogo elegido a mano (2026-12-06): `nil` = automático por el nombre (NULL, como toda fila de
            // antes), `"none"` = «Sin logo» o foto propia, o el id del comercio. Columna posterior al lanzamiento.
            ColumnEmitter("brand_logo_id", since: SyncCapability.brandLogoSince) { m, _ in Emit.text(m.brandLogoID) },
            // El préstamo del banco (Cuotas 2.4): monto financiado, TEA (fracción), número de cuotas y primer
            // vencimiento. `nil` en todo pago que no es un préstamo: las columnas nacen NULL en el servidor.
            ColumnEmitter("loan_principal", since: SyncCapability.cuotasSince) { m, _ in Emit.money(m.loanPrincipal) },
            ColumnEmitter("loan_annual_rate", since: SyncCapability.cuotasSince) { m, _ in Emit.rate(m.loanAnnualRate) },
            ColumnEmitter("loan_installment_count", since: SyncCapability.cuotasSince) { m, _ in
                Emit.int(m.loanInstallmentCount)
            },
            ColumnEmitter("loan_first_due_date", since: SyncCapability.cuotasSince) { m, _ in
                Emit.timestamp(m.loanFirstDueDate)
            },
            // La venta en cuotas (Ventas en cuotas 2.4): total, cuotas, primera cuota, cómo cuenta y la persona. `nil`
            // en todo pago que no es una venta: las columnas nacen NULL en el servidor.
            ColumnEmitter("sale_total", since: SyncCapability.ventasCuotasSince) { m, _ in Emit.money(m.saleTotal) },
            ColumnEmitter("sale_installment_count", since: SyncCapability.ventasCuotasSince) { m, _ in
                Emit.int(m.saleInstallmentCount)
            },
            ColumnEmitter("sale_first_due_date", since: SyncCapability.ventasCuotasSince) { m, _ in
                Emit.timestamp(m.saleFirstDueDate)
            },
            ColumnEmitter("sale_counts_as", since: SyncCapability.ventasCuotasSince) { m, _ in Emit.text(m.saleCountsAs) },
            ColumnEmitter("sale_person_zone_id", since: SyncCapability.ventasCuotasSince) { m, _ in
                Emit.text(m.salePersonZoneID)
            },
        ],
        columnKeyPaths: [
            \ScheduledPayment.name: ["name"],
            \ScheduledPayment.note: ["note"],
            \ScheduledPayment.amount: ["amount"],
            \ScheduledPayment.currencyCode: ["currency_code"],
            \ScheduledPayment.isVariableAmount: ["is_variable_amount"],
            \ScheduledPayment.transactionType: ["transaction_type"],
            \ScheduledPayment.account: ["account_ref"],
            \ScheduledPayment.subcategory: ["subcategory_ref"],
            \ScheduledPayment.tags: ["tag_refs"],
            \ScheduledPayment.tagIDs: ["tag_refs"],
            \ScheduledPayment.needOverride: ["need_override"],
            \ScheduledPayment.isRecurring: ["is_recurring"],
            \ScheduledPayment.recurrenceType: ["recurrence_type"],
            \ScheduledPayment.recurrenceInterval: ["recurrence_interval"],
            \ScheduledPayment.nextDueDate: ["next_due_date"],
            \ScheduledPayment.dayOfMonth: ["day_of_month"],
            \ScheduledPayment.selectedWeekdays: ["selected_weekdays"],
            \ScheduledPayment.yearlyMonth: ["yearly_month"],
            \ScheduledPayment.yearlyDay: ["yearly_day"],
            \ScheduledPayment.endDate: ["end_date"],
            \ScheduledPayment.paymentCategory: ["payment_category"],
            \ScheduledPayment.notifyOnDueDate: ["notify_on_due_date"],
            \ScheduledPayment.notifyDaysBefore: ["notify_days_before"],
            \ScheduledPayment.isActive: ["is_active"],
            \ScheduledPayment.createdAt: ["created_at"],
            \ScheduledPayment.lastPaidDate: ["last_paid_date"],
            \ScheduledPayment.skippedDatesRaw: ["skipped_dates_raw"],
            \ScheduledPayment.groupZoneID: ["group_zone_id"],
            \ScheduledPayment.splitTotalAmount: ["split_total_amount"],
            \ScheduledPayment.splitType: ["split_type"],
            \ScheduledPayment.splitParticipantIDsRaw: ["split_participant_ids_raw"],
            \ScheduledPayment.splitValuesRaw: ["split_values_raw"],
            \ScheduledPayment.customLogoRef: ["custom_logo_ref"],
            \ScheduledPayment.brandLogoID: ["brand_logo_id"],
            \ScheduledPayment.loanPrincipal: ["loan_principal"],
            \ScheduledPayment.loanAnnualRate: ["loan_annual_rate"],
            \ScheduledPayment.loanInstallmentCount: ["loan_installment_count"],
            \ScheduledPayment.loanFirstDueDate: ["loan_first_due_date"],
            \ScheduledPayment.saleTotal: ["sale_total"],
            \ScheduledPayment.saleInstallmentCount: ["sale_installment_count"],
            \ScheduledPayment.saleFirstDueDate: ["sale_first_due_date"],
            \ScheduledPayment.saleCountsAs: ["sale_counts_as"],
            \ScheduledPayment.salePersonZoneID: ["sale_person_zone_id"],
        ]
    )

    // MARK: budgets (budget) — CABLEADA (I12; identidad = `id`)

    static let budget = EntityEmission<Budget>(
        table: "budgets",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("currency_code", group: "budget") { m, _ in .string(m.currencyCode) },
            ColumnEmitter("limit_amount", group: "budget") { m, _ in .money(m.limitAmount) },
            ColumnEmitter("category_id") { m, _ in Emit.ref(m.category?.syncID) },
            ColumnEmitter("period_type") { m, _ in .string(m.periodType) },
            ColumnEmitter("start_date") { m, _ in Emit.timestamp(m.startDate) },
            ColumnEmitter("end_date") { m, _ in Emit.timestamp(m.endDate) },
            ColumnEmitter("natures", group: "budget") { m, _ in Emit.csvTextArray(m.natures) },
            ColumnEmitter("subcategory_ids", group: "budget") { m, _ in Emit.uuidArray(m.resolvedSubcategoryIDs()) },
            ColumnEmitter("account_ids", group: "budget") { m, _ in Emit.uuidArray(m.resolvedAccountIDs()) },
            ColumnEmitter("tag_refs", group: "budget") { m, _ in Emit.uuidArray(m.resolvedTagIDs()) },
            ColumnEmitter("is_active") { m, _ in .bool(m.isActive) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("is_favorite") { m, _ in .bool(m.isFavorite) },
            ColumnEmitter("favorite_order") { m, _ in .int(m.favoriteOrder) },
            ColumnEmitter("alert_enabled") { m, _ in .bool(m.alertEnabled) },
            ColumnEmitter("alert_thresholds") { m, _ in Emit.csvTextArray(m.alertThresholds) },
            ColumnEmitter("include_shared_expenses") { m, _ in .bool(m.includeSharedExpenses) },
            // Cómo se fija el límite (2026-12-10, lote 4 de Presupuestos y avisos con IA 2.4). Columnas posteriores al
            // lanzamiento y `safe`, no del grupo `budget`: el Worker exige el grupo ENTERO sin mirar la versión, así que
            // dentro de él un teléfono v14 que cambia el monto recibiría 422. «Fijo» viaja NULL, como nace toda fila de
            // antes en el servidor: así el Merkle de un presupuesto sin regla es el mismo a los dos lados.
            ColumnEmitter("limit_rule", since: SyncCapability.budgetLimitRuleSince) { m, _ in
                Emit.text(BudgetLimitRuleWire.ruleOnWire(m.limitRule))
            },
            ColumnEmitter("limit_rule_percent", since: SyncCapability.budgetLimitRuleSince) { m, _ in
                Emit.money(BudgetLimitRuleWire.percentOnWire(m.limitRulePercent))
            },
        ],
        columnKeyPaths: [
            \Budget.name: ["name"],
            \Budget.currencyCode: ["currency_code"],
            \Budget.limitAmount: ["limit_amount"],
            \Budget.category: ["category_id"],
            \Budget.periodType: ["period_type"],
            \Budget.startDate: ["start_date"],
            \Budget.endDate: ["end_date"],
            \Budget.natures: ["natures"],
            // M2M y su CSV mirror tocan la MISMA columna uuid[] (patrón TransactionItem.tags/tagIDs).
            \Budget.subcategories: ["subcategory_ids"],
            \Budget.subcategoryIDs: ["subcategory_ids"],
            \Budget.accounts: ["account_ids"],
            \Budget.accountIDs: ["account_ids"],
            \Budget.tags: ["tag_refs"],
            \Budget.tagIDs: ["tag_refs"],
            \Budget.isActive: ["is_active"],
            \Budget.createdAt: ["created_at"],
            \Budget.isFavorite: ["is_favorite"],
            \Budget.favoriteOrder: ["favorite_order"],
            \Budget.alertEnabled: ["alert_enabled"],
            \Budget.alertThresholds: ["alert_thresholds"],
            \Budget.includeSharedExpenses: ["include_shared_expenses"],
            \Budget.limitRule: ["limit_rule"],
            \Budget.limitRulePercent: ["limit_rule_percent"],
        ]
    )

    // MARK: inbox_drafts — CABLEADA

    static let inboxDraft = EntityEmission<InboxDraft>(
        table: "inbox_drafts",
        emitters: [
            ColumnEmitter("note") { m, _ in .string(m.note) },
            ColumnEmitter("amount") { m, _ in Emit.money(m.amount) },
            ColumnEmitter("date") { m, _ in Emit.timestamp(m.date) },
            ColumnEmitter("account_ref") { m, _ in Emit.ref(m.account?.shortcutID) },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("tag_refs") { m, _ in Emit.uuidArray(m.resolvedTagIDs()) },
            ColumnEmitter("approved_transaction_ref") { m, _ in Emit.ref(m.approvedTransaction?.syncID) },
            ColumnEmitter("source_type_raw") { m, _ in .string(m.sourceTypeRaw) },
            ColumnEmitter("raw_text") { m, _ in Emit.text(m.rawText) },
            ColumnEmitter("evidence") { m, _ in Emit.text(m.evidence) },
            ColumnEmitter("confidence_amount") { m, _ in Emit.doubleText(m.confidenceAmount) },
            ColumnEmitter("confidence_date") { m, _ in Emit.doubleText(m.confidenceDate) },
            ColumnEmitter("confidence_merchant") { m, _ in Emit.doubleText(m.confidenceMerchant) },
            ColumnEmitter("confidence_subcategory") { m, _ in Emit.doubleText(m.confidenceSubcategory) },
            ColumnEmitter("needs_user_input") { m, _ in Emit.textArray(m.needsUserInput) },
            ColumnEmitter("newly_created_tag_names") { m, _ in Emit.textArray(m.newlyCreatedTagNames) },
            ColumnEmitter("status_raw") { m, _ in .string(m.statusRaw) },
            ColumnEmitter("cached_account_name") { m, _ in Emit.text(m.cachedAccountName) },
            ColumnEmitter("cached_subcategory_name") { m, _ in Emit.text(m.cachedSubcategoryName) },
            ColumnEmitter("cached_category_color_hex") { m, _ in Emit.text(m.cachedCategoryColorHex) },
            ColumnEmitter("cached_subcategory_icon") { m, _ in Emit.text(m.cachedSubcategoryIcon) },
            ColumnEmitter("cached_currency_code") { m, _ in Emit.text(m.cachedCurrencyCode) },
            ColumnEmitter("source_scheduled_payment_ref") { m, _ in Emit.refFromString(m.sourceScheduledPaymentID) },
            ColumnEmitter("split_expense_id") { m, _ in Emit.text(m.splitExpenseID) },
            ColumnEmitter("split_group_zone_id") { m, _ in Emit.text(m.splitGroupZoneID) },
            ColumnEmitter("split_settlement_id") { m, _ in Emit.text(m.splitSettlementID) },
            ColumnEmitter("opt_in_personal_only") { m, _ in .bool(m.optInPersonalOnly) },
            ColumnEmitter("origin_reason_key") { m, _ in Emit.text(m.originReasonKey) },
            ColumnEmitter("origin_actor_name") { m, _ in Emit.text(m.originActorName) },
            ColumnEmitter("origin_group_name") { m, _ in Emit.text(m.originGroupName) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("updated_at_domain") { m, _ in .timestamp(m.updatedAt) },
            // Lo que la Bandeja unió al llegar (JSON de `InboxJoinRecord`, lote 2, 2026-11-24). `nil` sin nada unido: la
            // columna nace NULL en todo borrador que el servidor ya tenía, así que no hay valor por defecto que divergir.
            ColumnEmitter("join_record_raw", since: SyncCapability.inboxJoinRecordSince) { m, _ in
                Emit.text(m.joinRecordRaw)
            },
            // El grupo elegido de un borrador dejado para después (decisión A, 2026-12-04). `nil` en todo borrador de antes
            // y en los personales: la columna nace NULL en el servidor, sin valor por defecto que divergir.
            ColumnEmitter("chosen_group_id", since: SyncCapability.inboxChosenGroupSince) { m, _ in
                Emit.text(m.chosenGroupID)
            },
            // Lo que propuso Yala IA en un pendiente (YAL-937). `nil` en todo borrador de antes: la columna nace NULL.
            ColumnEmitter("ai_suggestion_raw", since: SyncCapability.inboxAISuggestionSince) { m, _ in
                Emit.text(m.aiSuggestionRaw)
            },
        ],
        columnKeyPaths: [
            \InboxDraft.joinRecordRaw: ["join_record_raw"],
            \InboxDraft.chosenGroupID: ["chosen_group_id"],
            \InboxDraft.aiSuggestionRaw: ["ai_suggestion_raw"],
            \InboxDraft.note: ["note"],
            \InboxDraft.amount: ["amount"],
            \InboxDraft.date: ["date"],
            \InboxDraft.account: ["account_ref"],
            \InboxDraft.subcategory: ["subcategory_ref"],
            \InboxDraft.tags: ["tag_refs"],
            \InboxDraft.tagIDs: ["tag_refs"],
            \InboxDraft.approvedTransaction: ["approved_transaction_ref"],
            \InboxDraft.sourceTypeRaw: ["source_type_raw"],
            \InboxDraft.rawText: ["raw_text"],
            \InboxDraft.evidence: ["evidence"],
            \InboxDraft.confidenceAmount: ["confidence_amount"],
            \InboxDraft.confidenceDate: ["confidence_date"],
            \InboxDraft.confidenceMerchant: ["confidence_merchant"],
            \InboxDraft.confidenceSubcategory: ["confidence_subcategory"],
            \InboxDraft.needsUserInput: ["needs_user_input"],
            \InboxDraft.newlyCreatedTagNames: ["newly_created_tag_names"],
            \InboxDraft.statusRaw: ["status_raw"],
            \InboxDraft.cachedAccountName: ["cached_account_name"],
            \InboxDraft.cachedSubcategoryName: ["cached_subcategory_name"],
            \InboxDraft.cachedCategoryColorHex: ["cached_category_color_hex"],
            \InboxDraft.cachedSubcategoryIcon: ["cached_subcategory_icon"],
            \InboxDraft.cachedCurrencyCode: ["cached_currency_code"],
            \InboxDraft.sourceScheduledPaymentID: ["source_scheduled_payment_ref"],
            \InboxDraft.splitExpenseID: ["split_expense_id"],
            \InboxDraft.splitGroupZoneID: ["split_group_zone_id"],
            \InboxDraft.splitSettlementID: ["split_settlement_id"],
            \InboxDraft.optInPersonalOnly: ["opt_in_personal_only"],
            \InboxDraft.originReasonKey: ["origin_reason_key"],
            \InboxDraft.originActorName: ["origin_actor_name"],
            \InboxDraft.originGroupName: ["origin_group_name"],
            \InboxDraft.createdAt: ["created_at"],
            \InboxDraft.updatedAt: ["updated_at_domain"],
        ]
    )

    // MARK: categories — CABLEADA

    static let category = EntityEmission<Category>(
        table: "categories",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("color_hex") { m, _ in .string(m.colorHex) },
            ColumnEmitter("is_income") { m, _ in .bool(m.isIncome) },
            ColumnEmitter("is_default_seed") { m, _ in .bool(m.isDefaultSeed) },
            ColumnEmitter("is_visible") { m, _ in .bool(m.isVisible) },
            ColumnEmitter("sort_order") { m, _ in .int(m.sortOrder) },
            ColumnEmitter("icon_name") { m, _ in Emit.text(m.iconName) },
            ColumnEmitter("is_system") { m, _ in .bool(m.isSystem) },
        ],
        columnKeyPaths: [
            \Category.name: ["name"],
            \Category.colorHex: ["color_hex"],
            \Category.isIncome: ["is_income"],
            \Category.isDefaultSeed: ["is_default_seed"],
            \Category.isVisible: ["is_visible"],
            \Category.sortOrder: ["sort_order"],
            \Category.iconName: ["icon_name"],
            \Category.isSystem: ["is_system"],
        ]
    )

    // MARK: favorite_payments — CABLEADA

    static let favoritePayment = EntityEmission<FavoritePayment>(
        table: "favorite_payments",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("transaction_type") { m, _ in .string(m.transactionType) },
            ColumnEmitter("amount") { m, _ in Emit.money(m.amount) },
            ColumnEmitter("note") { m, _ in Emit.text(m.note) },
            ColumnEmitter("account_ref") { m, _ in Emit.ref(m.account?.shortcutID) },
            // Card da5d: el destino de un favorito de transferencia (UX 2.2 · L2-14). Columna posterior al lanzamiento:
            // no viaja hasta que el backend anuncia la versión que la conoce.
            ColumnEmitter("destination_account_ref", since: SyncCapability.favoriteDestinationSince) { m, _ in
                Emit.ref(m.destinationAccount?.shortcutID)
            },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("tag_refs") { m, _ in Emit.uuidArray(m.resolvedTagIDs()) },
            ColumnEmitter("need_override") { m, _ in Emit.text(m.needOverride) },
            ColumnEmitter("currency_code") { m, _ in Emit.text(m.currencyCode) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("display_order") { m, _ in .int(m.displayOrder) },
        ],
        columnKeyPaths: [
            \FavoritePayment.name: ["name"],
            \FavoritePayment.transactionType: ["transaction_type"],
            \FavoritePayment.amount: ["amount"],
            \FavoritePayment.note: ["note"],
            \FavoritePayment.account: ["account_ref"],
            \FavoritePayment.destinationAccount: ["destination_account_ref"],
            \FavoritePayment.subcategory: ["subcategory_ref"],
            \FavoritePayment.tags: ["tag_refs"],
            \FavoritePayment.tagIDs: ["tag_refs"],
            \FavoritePayment.needOverride: ["need_override"],
            \FavoritePayment.currencyCode: ["currency_code"],
            \FavoritePayment.createdAt: ["created_at"],
            \FavoritePayment.displayOrder: ["display_order"],
        ]
    )

    // MARK: merchant_memory — CABLEADA

    static let merchantMemory = EntityEmission<MerchantMemory>(
        table: "merchant_memory",
        emitters: [
            ColumnEmitter("merchant_canonical") { m, _ in .string(m.merchantCanonical) },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("count_approved") { m, _ in .int(m.countApproved) },
            ColumnEmitter("count_corrected") { m, _ in .int(m.countCorrected) },
            ColumnEmitter("last_approved_at") { m, _ in .timestamp(m.lastApprovedAt) },
            ColumnEmitter("aliases") { m, _ in Emit.textArray(m.aliases) },
        ],
        columnKeyPaths: [
            \MerchantMemory.merchantCanonical: ["merchant_canonical"],
            \MerchantMemory.subcategory: ["subcategory_ref"],
            \MerchantMemory.countApproved: ["count_approved"],
            \MerchantMemory.countCorrected: ["count_corrected"],
            \MerchantMemory.lastApprovedAt: ["last_approved_at"],
            \MerchantMemory.aliases: ["aliases"],
        ]
    )

    // MARK: exchange_rates — CABLEADA

    static let exchangeRate = EntityEmission<ExchangeRate>(
        table: "exchange_rates",
        emitters: [
            ColumnEmitter("date_key") { m, _ in .string(m.dateKey) },
            ColumnEmitter("base") { m, _ in .string(m.base) },
            ColumnEmitter("rates") { m, _ in .dataJSON(m.rates) },
            ColumnEmitter("timestamp") { m, _ in Emit.timestamp(m.timestamp) },
        ],
        columnKeyPaths: [
            \ExchangeRate.dateKey: ["date_key"],
            \ExchangeRate.base: ["base"],
            \ExchangeRate.rates: ["rates"],
            \ExchangeRate.timestamp: ["timestamp"],
        ]
    )

    // MARK: accounts — CABLEADA (I12 commit B; identidad = `shortcutID`)

    static let account = EntityEmission<Account>(
        table: "accounts",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("currency_code") { m, _ in .string(m.currencyCode) },
            ColumnEmitter("color_hex") { m, _ in .string(m.colorHex) },
            ColumnEmitter("icon_name") { m, _ in .string(m.iconName) },
            ColumnEmitter("type") { m, _ in .string(m.type) },
            ColumnEmitter("account_number") { m, _ in Emit.text(m.accountNumber) },
            ColumnEmitter("adjustment_mode") { m, _ in .string(m.adjustmentMode) },
            ColumnEmitter("exclude_from_statistics") { m, _ in .bool(m.excludeFromStatistics) },
            ColumnEmitter("is_archived") { m, _ in .bool(m.isArchived) },
            ColumnEmitter("is_system_account") { m, _ in .bool(m.isSystemAccount) },
            ColumnEmitter("credit_card_payment_reminder") { m, _ in .bool(m.creditCardPaymentReminder) },
            ColumnEmitter("credit_card_payment_day") { m, _ in .int(m.creditCardPaymentDay) },
            // Tarjeta con varias divisas: el `shortcutID` de la principal, que ES su sync_id (`sync_id_source =
            // Account.shortcutID`). Viaja como una referencia, pero cruda: si la principal aún no ha llegado, el
            // UUID se guarda igual y la línea se lee suelta hasta que llegue (`AccountLineLogic`).
            ColumnEmitter("parent_account_id", since: SyncCapability.accountLinksSince) { m, _ in
                Emit.ref(m.parentAccountID)
            },
            // Card nmtk: el día de corte (nil = sin corte) y los días de antelación del aviso. Columnas posteriores al
            // lanzamiento: no viajan hasta que el backend anuncia la versión que las conoce.
            ColumnEmitter("credit_card_statement_day", since: SyncCapability.creditCardCycleSince) { m, _ in
                Emit.int(m.creditCardStatementDay)
            },
            // 0 viaja como NULL: la columna nace NULL en toda cuenta que el servidor ya tenía, y la hoja del Merkle del
            // servidor dice `null`. Con `0` en la del teléfono, `accounts` divergía para siempre (lo cazó la review). El
            // applier lee NULL como 0.
            ColumnEmitter("credit_card_reminder_days_before", since: SyncCapability.creditCardCycleSince) { m, _ in
                Emit.int(m.creditCardReminderDaysBefore == 0 ? nil : m.creditCardReminderDaysBefore)
            },
            // Las reglas de captura de la cuenta (JSON de `AccountCaptureRule`, 2026-11-21). `nil` sin reglas: la columna
            // nace NULL en toda cuenta que el servidor ya tenía, así que no hay valor por defecto que divergir.
            ColumnEmitter("capture_rules_raw", since: SyncCapability.captureRulesSince) { m, _ in
                Emit.text(m.captureRulesRaw)
            },
            // El límite de la tarjeta (2026-11-22), en la divisa de la cuenta. `nil` sin límite: la columna nace NULL en
            // toda cuenta que el servidor ya tenía, así que no hay valor por defecto que divergir.
            ColumnEmitter("credit_limit", since: SyncCapability.creditLimitSince) { m, _ in
                Emit.money(m.creditLimit)
            },
            // La TREA y el vencimiento de una cuenta de ahorro o un depósito a plazo (Metas 2.4). `nil` en toda cuenta
            // que no los tiene: las columnas nacen NULL en el servidor.
            ColumnEmitter("annual_yield_rate", since: SyncCapability.metasSince) { m, _ in Emit.rate(m.annualYieldRate) },
            ColumnEmitter("term_deposit_maturity", since: SyncCapability.metasSince) { m, _ in
                Emit.timestamp(m.termDepositMaturity)
            },
        ],
        columnKeyPaths: [
            \Account.name: ["name"],
            \Account.currencyCode: ["currency_code"],
            \Account.colorHex: ["color_hex"],
            \Account.iconName: ["icon_name"],
            \Account.type: ["type"],
            \Account.accountNumber: ["account_number"],
            \Account.adjustmentMode: ["adjustment_mode"],
            \Account.excludeFromStatistics: ["exclude_from_statistics"],
            \Account.isArchived: ["is_archived"],
            \Account.isSystemAccount: ["is_system_account"],
            \Account.creditCardPaymentReminder: ["credit_card_payment_reminder"],
            \Account.creditCardPaymentDay: ["credit_card_payment_day"],
            \Account.parentAccountID: ["parent_account_id"],
            \Account.creditCardStatementDay: ["credit_card_statement_day"],
            \Account.creditCardReminderDaysBefore: ["credit_card_reminder_days_before"],
            \Account.captureRulesRaw: ["capture_rules_raw"],
            \Account.creditLimit: ["credit_limit"],
            \Account.annualYieldRate: ["annual_yield_rate"],
            \Account.termDepositMaturity: ["term_deposit_maturity"],
        ]
    )

    // MARK: subcategories — CABLEADA (I12 commit B; identidad = `shortcutID`)

    static let subcategory = EntityEmission<Subcategory>(
        table: "subcategories",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("color_hex") { m, _ in Emit.text(m.colorHex) },
            ColumnEmitter("is_default_seed") { m, _ in .bool(m.isDefaultSeed) },
            ColumnEmitter("is_visible") { m, _ in .bool(m.isVisible) },
            ColumnEmitter("sort_order") { m, _ in .int(m.sortOrder) },
            ColumnEmitter("nature_raw_value") { m, _ in Emit.text(m.natureRawValue) },
            ColumnEmitter("icon_name") { m, _ in Emit.text(m.iconName) },
            ColumnEmitter("is_system") { m, _ in .bool(m.isSystem) },
            ColumnEmitter("category_ref") { m, _ in Emit.ref(m.category?.syncID) },
        ],
        columnKeyPaths: [
            \Subcategory.name: ["name"],
            \Subcategory.colorHex: ["color_hex"],
            \Subcategory.isDefaultSeed: ["is_default_seed"],
            \Subcategory.isVisible: ["is_visible"],
            \Subcategory.sortOrder: ["sort_order"],
            \Subcategory.natureRawValue: ["nature_raw_value"],
            \Subcategory.iconName: ["icon_name"],
            \Subcategory.isSystem: ["is_system"],
            \Subcategory.category: ["category_ref"],
        ]
    )

    // MARK: tags — CABLEADA (I12 commit B; identidad = `id`)

    static let tag = EntityEmission<Tag>(
        table: "tags",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("color_hex") { m, _ in .string(m.colorHex) },
            ColumnEmitter("icon_name") { m, _ in .string(m.iconName) },
            ColumnEmitter("is_active") { m, _ in .bool(m.isActive) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
        ],
        columnKeyPaths: [
            \Tag.name: ["name"],
            \Tag.colorHex: ["color_hex"],
            \Tag.iconName: ["icon_name"],
            \Tag.isActive: ["is_active"],
            \Tag.createdAt: ["created_at"],
        ]
    )

    // MARK: notification_items — CABLEADA (I12 commit B; identidad = `id`)

    static let notificationItem = EntityEmission<NotificationItem>(
        table: "notification_items",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("text") { m, _ in .string(m.text) },
            ColumnEmitter("hour") { m, _ in .int(m.hour) },
            ColumnEmitter("minute") { m, _ in .int(m.minute) },
            ColumnEmitter("type_raw") { m, _ in .string(m.typeRaw) },
            ColumnEmitter("is_active") { m, _ in .bool(m.isActive) },
            ColumnEmitter("icon_name") { m, _ in .string(m.iconName) },
            ColumnEmitter("color_hex") { m, _ in .string(m.colorHex) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("sort_order") { m, _ in .int(m.sortOrder) },
            // Solo para tipos de reporte (CHECK de la DDL: NULL o valor válido). Los dos campos se
            // reconstruyen en el apply desde `configurationData` (ver EntityApplyMap.notificationItem).
            ColumnEmitter("report_data_type") { m, _ in
                m.notificationType.isReportType ? .string(m.reportConfig.dataType.rawValue) : .null
            },
            ColumnEmitter("report_day_preference") { m, _ in
                m.notificationType.isReportType ? .string(m.reportConfig.dayPreference.rawValue) : .null
            },
            ColumnEmitter("weekdays_raw") { m, _ in Emit.csvTextArray(m.weekdaysRaw) },
        ],
        columnKeyPaths: [
            \NotificationItem.name: ["name"],
            \NotificationItem.text: ["text"],
            \NotificationItem.hour: ["hour"],
            \NotificationItem.minute: ["minute"],
            // GUARDIA (NOTA-1 review I12-B): hoy `typeRaw` es INMUTABLE post-init (verificado: cero
            // write-sites fuera del init). Si algún día se permite CAMBIAR el tipo, este mapping DEBE
            // pasar a ["type_raw", "report_data_type", "report_day_preference"] — los emitters de las
            // columnas report gatean por isReportType y quedarían STALE en el server (divergencia
            // Merkle del propio row) si un PATCH de solo type_raw no las re-emite.
            \NotificationItem.typeRaw: ["type_raw"],
            \NotificationItem.isActive: ["is_active"],
            \NotificationItem.iconName: ["icon_name"],
            \NotificationItem.colorHex: ["color_hex"],
            \NotificationItem.createdAt: ["created_at"],
            \NotificationItem.sortOrder: ["sort_order"],
            // El STORAGE real de reportConfig es `configurationData` (JSON) → toca AMBAS columnas de
            // reporte (patrón `date` → [date, local_day]). El emitter las deriva; el applier las reconstruye.
            \NotificationItem.configurationData: ["report_data_type", "report_day_preference"],
            \NotificationItem.weekdaysRaw: ["weekdays_raw"],
        ]
    )

    // MARK: cashflow_plans — CABLEADA (I12 commit B; identidad = `id`)

    static let cashFlowPlan = EntityEmission<CashFlowPlan>(
        table: "cashflow_plans",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("starting_balance") { m, _ in .money(m.startingBalance) },
            ColumnEmitter("default_months_ahead") { m, _ in .int(m.defaultMonthsAhead) },
            ColumnEmitter("default_months_back") { m, _ in .int(m.defaultMonthsBack) },
            ColumnEmitter("show_other_expenses") { m, _ in .bool(m.showOtherExpenses) },
            ColumnEmitter("show_accumulated_balance") { m, _ in .bool(m.showAccumulatedBalance) },
            ColumnEmitter("starting_balance_date") { m, _ in Emit.timestamp(m.startingBalanceDate) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
            ColumnEmitter("updated_at_domain") { m, _ in .timestamp(m.updatedAt) },
        ],
        columnKeyPaths: [
            \CashFlowPlan.name: ["name"],
            \CashFlowPlan.startingBalance: ["starting_balance"],
            \CashFlowPlan.defaultMonthsAhead: ["default_months_ahead"],
            \CashFlowPlan.defaultMonthsBack: ["default_months_back"],
            \CashFlowPlan.showOtherExpenses: ["show_other_expenses"],
            \CashFlowPlan.showAccumulatedBalance: ["show_accumulated_balance"],
            \CashFlowPlan.startingBalanceDate: ["starting_balance_date"],
            \CashFlowPlan.createdAt: ["created_at"],
            \CashFlowPlan.updatedAt: ["updated_at_domain"],
        ]
    )

    // MARK: cashflow_lines — CABLEADA (I12 commit B; identidad = `id`)

    static let cashFlowLine = EntityEmission<CashFlowLine>(
        table: "cashflow_lines",
        emitters: [
            ColumnEmitter("name") { m, _ in .string(m.name) },
            ColumnEmitter("is_income") { m, _ in .bool(m.isIncome) },
            ColumnEmitter("sort_order") { m, _ in .int(m.sortOrder) },
            ColumnEmitter("is_enabled") { m, _ in .bool(m.isEnabled) },
            ColumnEmitter("estimation_method") { m, _ in .string(m.estimationMethod) },
            ColumnEmitter("manual_amount") { m, _ in Emit.money(m.manualAmount) },
            ColumnEmitter("custom_months_raw") { m, _ in Emit.csvTextArray(m.customMonthsRaw) },
            // UX 2.2 · L18-8: los cambios de monto «desde este mes», tal cual se guardan (`yyyy-MM=monto,…`). Columna
            // posterior al lanzamiento: no viaja hasta que el backend anuncia la versión que la conoce.
            ColumnEmitter("amount_changes_raw", since: SyncCapability.cashFlowAmountChangesSince) { m, _ in
                Emit.text(m.amountChangesRaw)
            },
            // Encargo del 2026-11-20: los pagos de la línea, el extra y el monto fijo en otra moneda (v8).
            ColumnEmitter("scheduled_payment_ids_raw", since: SyncCapability.cashFlowLimitsSince) { m, _ in
                Emit.text(m.scheduledPaymentIDsRaw)
            },
            ColumnEmitter("limit_extra_amount", since: SyncCapability.cashFlowLimitsSince) { m, _ in
                Emit.money(m.limitExtraAmount)
            },
            ColumnEmitter("limit_currency_code", since: SyncCapability.cashFlowLimitsSince) { m, _ in
                Emit.text(m.limitCurrencyCode)
            },
            ColumnEmitter("limit_foreign_amount", since: SyncCapability.cashFlowLimitsSince) { m, _ in
                Emit.money(m.limitForeignAmount)
            },
            ColumnEmitter("category_ref") { m, _ in Emit.ref(m.category?.syncID) },
            ColumnEmitter("subcategory_ref") { m, _ in Emit.ref(m.subcategory?.shortcutID) },
            ColumnEmitter("scheduled_payment_ref") { m, _ in Emit.ref(m.scheduledPayment?.id) },
            ColumnEmitter("plan_ref") { m, _ in Emit.ref(m.plan?.id) },
        ],
        columnKeyPaths: [
            \CashFlowLine.name: ["name"],
            \CashFlowLine.isIncome: ["is_income"],
            \CashFlowLine.sortOrder: ["sort_order"],
            \CashFlowLine.isEnabled: ["is_enabled"],
            \CashFlowLine.estimationMethod: ["estimation_method"],
            \CashFlowLine.manualAmount: ["manual_amount"],
            \CashFlowLine.customMonthsRaw: ["custom_months_raw"],
            \CashFlowLine.amountChangesRaw: ["amount_changes_raw"],
            \CashFlowLine.scheduledPaymentIDsRaw: ["scheduled_payment_ids_raw"],
            \CashFlowLine.limitExtraAmount: ["limit_extra_amount"],
            \CashFlowLine.limitCurrencyCode: ["limit_currency_code"],
            \CashFlowLine.limitForeignAmount: ["limit_foreign_amount"],
            \CashFlowLine.category: ["category_ref"],
            \CashFlowLine.subcategory: ["subcategory_ref"],
            \CashFlowLine.scheduledPayment: ["scheduled_payment_ref"],
            \CashFlowLine.plan: ["plan_ref"],
        ]
    )

    // MARK: cashflow_overrides — CABLEADA (I12 commit B; identidad = `id`)

    static let cashFlowOverride = EntityEmission<CashFlowOverride>(
        table: "cashflow_overrides",
        emitters: [
            ColumnEmitter("month_key") { m, _ in .string(m.monthKey) },
            ColumnEmitter("amount") { m, _ in .money(m.amount) },
            ColumnEmitter("note") { m, _ in .string(m.note) },
            ColumnEmitter("line_ref") { m, _ in Emit.ref(m.cashFlowLine?.id) },
        ],
        columnKeyPaths: [
            \CashFlowOverride.monthKey: ["month_key"],
            \CashFlowOverride.amount: ["amount"],
            \CashFlowOverride.note: ["note"],
            \CashFlowOverride.cashFlowLine: ["line_ref"],
        ]
    )

    // MARK: group_bridge_prefs — CABLEADA (I12 commit B; identidad = `id`)

    static let groupBridgePreference = EntityEmission<GroupBridgePreference>(
        table: "group_bridge_prefs",
        emitters: [
            ColumnEmitter("group_zone_id") { m, _ in .string(m.groupZoneID) },
            ColumnEmitter("bridge_override") { m, _ in .bool(m.bridgeOverride) },
            ColumnEmitter("created_at") { m, _ in .timestamp(m.createdAt) },
        ],
        columnKeyPaths: [
            \GroupBridgePreference.groupZoneID: ["group_zone_id"],
            \GroupBridgePreference.bridgeOverride: ["bridge_override"],
            \GroupBridgePreference.createdAt: ["created_at"],
        ]
    )

    // MARK: savings_goals — CABLEADA (Metas 2.4, v17; identidad = `id`)

    /// La primera tabla que estrena una versión del manifest: la tabla entera y cada columna llevan `since: 17`. Lo que la
    /// meta lleva no viaja: se deriva del historial de sus cuentas en cada teléfono (`MetasCalculo`). Viaja lo que decidió
    /// la persona, incluidos los movimientos en JSON.
    static let savingsGoal = EntityEmission<SavingsGoal>(
        table: "savings_goals",
        since: SyncCapability.metasSince,
        emitters: [
            ColumnEmitter("name", since: SyncCapability.metasSince) { m, _ in .string(m.name) },
            ColumnEmitter("target_amount", since: SyncCapability.metasSince) { m, _ in .money(m.targetAmount) },
            ColumnEmitter("target_date", since: SyncCapability.metasSince) { m, _ in Emit.timestamp(m.targetDate) },
            ColumnEmitter("monthly_amount", since: SyncCapability.metasSince) { m, _ in .money(m.monthlyAmount) },
            ColumnEmitter("currency_code", since: SyncCapability.metasSince) { m, _ in .string(m.currencyCode) },
            ColumnEmitter("account_ids_raw", since: SyncCapability.metasSince) { m, _ in .string(m.accountIDsRaw) },
            ColumnEmitter("initial_allocations_raw", since: SyncCapability.metasSince) { m, _ in
                .string(m.initialAllocationsRaw)
            },
            ColumnEmitter("movements_raw", since: SyncCapability.metasSince) { m, _ in .string(m.movementsRaw) },
            ColumnEmitter("color_hex", since: SyncCapability.metasSince) { m, _ in .string(m.colorHex) },
            ColumnEmitter("icon_name", since: SyncCapability.metasSince) { m, _ in .string(m.iconName) },
            ColumnEmitter("sort_order", since: SyncCapability.metasSince) { m, _ in .int(m.sortOrder) },
            ColumnEmitter("completed_at", since: SyncCapability.metasSince) { m, _ in Emit.timestamp(m.completedAt) },
            ColumnEmitter("is_archived", since: SyncCapability.metasSince) { m, _ in .bool(m.isArchived) },
            ColumnEmitter("created_at", since: SyncCapability.metasSince) { m, _ in .timestamp(m.createdAt) },
        ],
        columnKeyPaths: [
            \SavingsGoal.name: ["name"],
            \SavingsGoal.targetAmount: ["target_amount"],
            \SavingsGoal.targetDate: ["target_date"],
            \SavingsGoal.monthlyAmount: ["monthly_amount"],
            \SavingsGoal.currencyCode: ["currency_code"],
            \SavingsGoal.accountIDsRaw: ["account_ids_raw"],
            \SavingsGoal.initialAllocationsRaw: ["initial_allocations_raw"],
            \SavingsGoal.movementsRaw: ["movements_raw"],
            \SavingsGoal.colorHex: ["color_hex"],
            \SavingsGoal.iconName: ["icon_name"],
            \SavingsGoal.sortOrder: ["sort_order"],
            \SavingsGoal.completedAt: ["completed_at"],
            \SavingsGoal.isArchived: ["is_archived"],
            \SavingsGoal.createdAt: ["created_at"],
        ]
    )

    /// tabla → versión del manifest que la estrena. 1 para las 16 de antes. Lo consultan los sitios que recorren las
    /// tablas sin una `EntityEmission` tipada a mano (Merkle, subida de la migración, adopt).
    static func tableSince(_ table: String) -> Int {
        table == savingsGoal.table ? savingsGoal.since : 1
    }

    // MARK: - Mapeo NOMBRE-DE-CLASE → tabla Postgres (para el sender I8e)

    /// El `SyncOutbox.entityType` guarda el NOMBRE DE CLASE (`SyncEntityType.*`, ej. `"TransactionItem"`),
    /// no la tabla. El delta de wire (§d) exige la tabla Postgres (`entity_type`, key del manifest). Este
    /// mapeo cierra ese salto para las 6 entidades que HOY llevan `syncID` y se traducen a outbox (I3). Un
    /// `nil` = la fila de outbox referencia una clase que aún no está cableada al wire → el sender la
    /// DESCARTA con canario (no debe ocurrir: el drain solo produce filas de estas 6). Ancla los strings a
    /// `SyncEntityType` (renombrar la clase `@Model` NO cambia estos literales — invariante de rebind).
    static func table(forClass className: String) -> String? {
        switch className {
        case SyncEntityType.transactionItem: return transactionItem.table
        case SyncEntityType.inboxDraft: return inboxDraft.table
        case SyncEntityType.category: return category.table
        case SyncEntityType.favoritePayment: return favoritePayment.table
        case SyncEntityType.merchantMemory: return merchantMemory.table
        case SyncEntityType.exchangeRate: return exchangeRate.table
        // I12: las 10 restantes ya mapean a su tabla (el sender y el reloj por unidad del drain las necesitan).
        case SyncEntityType.scheduledPayment: return scheduledPayment.table
        case SyncEntityType.budget: return budget.table
        case SyncEntityType.account: return account.table
        case SyncEntityType.subcategory: return subcategory.table
        case SyncEntityType.tag: return tag.table
        case SyncEntityType.notificationItem: return notificationItem.table
        case SyncEntityType.cashFlowPlan: return cashFlowPlan.table
        case SyncEntityType.cashFlowLine: return cashFlowLine.table
        case SyncEntityType.cashFlowOverride: return cashFlowOverride.table
        case SyncEntityType.groupBridgePreference: return groupBridgePreference.table
        case SyncEntityType.savingsGoal: return savingsGoal.table
        default: return nil
        }
    }

    // MARK: - Catálogo type-erased (para EntityEmissionParityTests)

    /// tabla Postgres → (columnas emitidas, columna→group_key). Cubre las 16 entidades.
    static var catalog: [String: (columns: Set<String>, groups: [String: String])] {
        [
            transactionItem.table: (transactionItem.columns, transactionItem.groupByColumn),
            scheduledPayment.table: (scheduledPayment.columns, scheduledPayment.groupByColumn),
            budget.table: (budget.columns, budget.groupByColumn),
            inboxDraft.table: (inboxDraft.columns, inboxDraft.groupByColumn),
            category.table: (category.columns, category.groupByColumn),
            favoritePayment.table: (favoritePayment.columns, favoritePayment.groupByColumn),
            merchantMemory.table: (merchantMemory.columns, merchantMemory.groupByColumn),
            exchangeRate.table: (exchangeRate.columns, exchangeRate.groupByColumn),
            account.table: (account.columns, account.groupByColumn),
            subcategory.table: (subcategory.columns, subcategory.groupByColumn),
            tag.table: (tag.columns, tag.groupByColumn),
            notificationItem.table: (notificationItem.columns, notificationItem.groupByColumn),
            cashFlowPlan.table: (cashFlowPlan.columns, cashFlowPlan.groupByColumn),
            cashFlowLine.table: (cashFlowLine.columns, cashFlowLine.groupByColumn),
            cashFlowOverride.table: (cashFlowOverride.columns, cashFlowOverride.groupByColumn),
            groupBridgePreference.table: (groupBridgePreference.columns, groupBridgePreference.groupByColumn),
            savingsGoal.table: (savingsGoal.columns, savingsGoal.groupByColumn),
        ]
    }

    /// tabla Postgres → (columna → `since`), solo las columnas posteriores a la versión 1. Para el test que lo ata
    /// al `since` del manifest (`SyncCapability`): una columna con `since` solo en el JSON se emitiría en `v1` y el
    /// Worker viejo rechazaría la fila entera.
    static var sinceCatalog: [String: [String: Int]] {
        func later<M>(_ e: EntityEmission<M>) -> [String: Int] {
            Dictionary(uniqueKeysWithValues: e.emitters.filter { $0.since > 1 }.map { ($0.column, $0.since) })
        }
        return [
            transactionItem.table: later(transactionItem), scheduledPayment.table: later(scheduledPayment),
            budget.table: later(budget), inboxDraft.table: later(inboxDraft), category.table: later(category),
            favoritePayment.table: later(favoritePayment), merchantMemory.table: later(merchantMemory),
            exchangeRate.table: later(exchangeRate), account.table: later(account), subcategory.table: later(subcategory),
            tag.table: later(tag), notificationItem.table: later(notificationItem), cashFlowPlan.table: later(cashFlowPlan),
            cashFlowLine.table: later(cashFlowLine), cashFlowOverride.table: later(cashFlowOverride),
            groupBridgePreference.table: later(groupBridgePreference), savingsGoal.table: later(savingsGoal),
        ].filter { !$0.value.isEmpty }
    }
}

// MARK: - La regla del límite de un presupuesto en el cable (v15)

/// Cómo viajan `Budget.limitRule` y `Budget.limitRulePercent` por el Modo Nube. «Fijo» y 0 viajan NULL: es lo que tiene
/// en el servidor toda fila de antes de la v15 (la columna nace NULL), así que un presupuesto sin regla hashea igual a los
/// dos lados y bajarlo no lo cambia. Ida y vuelta, en un solo sitio para que emisión y aplicación no diverjan.
nonisolated enum BudgetLimitRuleWire {
    static let fixedRaw = "fixed"

    static func ruleOnWire(_ rule: String) -> String? {
        rule == fixedRaw ? nil : rule
    }

    static func ruleFromWire(_ wire: String?) -> String {
        guard let wire, !wire.isEmpty else { return fixedRaw }
        return wire
    }

    static func percentOnWire(_ percent: Double) -> Double? {
        percent == 0 ? nil : percent
    }

    static func percentFromWire(_ wire: Double?) -> Double {
        wire ?? 0
    }

    /// Las columnas de la regla que no están en su valor por defecto: las que el servidor no tendría sin subirlas.
    static func columnsWithValue(rule: String, percent: Double) -> Set<String> {
        var columns: Set<String> = []
        if ruleOnWire(rule) != nil { columns.insert("limit_rule") }
        if percentOnWire(percent) != nil { columns.insert("limit_rule_percent") }
        return columns
    }
}
