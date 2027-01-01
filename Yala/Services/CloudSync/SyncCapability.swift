//
//  SyncCapability.swift
//  Yala
//
//  Qué versión del `capability_manifest.json` habla este teléfono con el backend del Modo Nube. Nació con la
//  primera columna personal añadida después del lanzamiento (`accounts.parent_account_id`, tarjeta con varias
//  divisas, 2026-10-18) y sirve para todas las que vengan.
//
//  EL PROBLEMA QUE CIERRA. El Worker rechaza la fila ENTERA si trae una columna que no conoce
//  (`unknown_column`, `gateway/src/sync/manifest.ts`), y el Merkle serializa un NULL como `key:null`
//  (`gateway/src/sync/canon.ts`). Así que una columna nueva rompe dos cosas según quién vaya por delante:
//   - app nueva con un Worker viejo: cada alta de cuenta rechazada, y el Merkle de `accounts` divergente;
//   - Worker nuevo con la app vieja (2.1 en la calle manda `v1`): el Merkle de `accounts` divergente en cada
//     teléfono, para siempre.
//  Por eso cada columna lleva en el manifest desde qué versión existe (`since`), el Worker proyecta `vN` sin las
//  posteriores y ANUNCIA su `manifest_version` en el pull y en el Merkle, y este teléfono declara el MENOR entre
//  lo que entiende y lo que el backend anunció. Ningún build escribe una columna antes de que el backend la
//  conozca, publique quien publique primero.
//
//  LA SUBIDA DE VERSIÓN NO ES GRATIS, y su manejo vive en `CloudSyncEngine.applyCapabilityUpgradeIfPending`
//  (lo corre el bucle del pull). Mientras se hablaba `v1`, (a) lo que bajó llegó SIN la columna nueva, y (b) lo que
//  este teléfono cambió en ella no subió. Al subir: primero se encola lo de (b) —solo esas cuentas, apuntadas aquí
//  por quien filtró la columna (`noteSuppressedAccountLink`)—, para que el guard del apply las proteja; después se
//  re-baja todo desde 0 con la versión nueva, que repone (a). Reemitir a ciegas «toda cuenta con enlace» subiría
//  con un HLC fresco copias viejas de lo que otro teléfono ya cambió (lo cazó la review).
//
//  QUIÉN LO LEE: `DeltaEmitter` (qué columnas emite), `SyncMerkle` (qué columnas hashea, y con qué cabecera
//  pregunta), `SyncPullClient` (la cabecera del pull). QUIÉN ESCRIBE la versión: el pull y el Merkle, con lo que
//  anuncia el backend. Una respuesta SIN `manifest_version` es un Worker anterior a esto: cuenta como 1, también
//  tras un rollback.
//
//  Es del TELÉFONO, no de la cuenta: el Worker es el mismo para todas. `cloudSync.*` sobrevive al cierre de
//  sesión a propósito (lo excluye `removeUserPreferenceKeys`). `nonisolated`: lo leen argumentos por defecto de
//  funciones no aisladas; `UserDefaults` es seguro entre hilos.
//

import Foundation

nonisolated enum SyncCapability {

    /// La versión del manifest que este build entiende. Súbela SOLO junto con la columna que la estrena.
    static let clientManifestVersion = 21

    /// Versión del manifest que estrena `accounts.parent_account_id`.
    static let accountLinksSince = 2

    /// Versión del manifest que estrena `cashflow_lines.amount_changes_raw` (UX 2.2 · L18-8: los cambios de monto «desde
    /// este mes» de una línea del flujo de caja).
    static let cashFlowAmountChangesSince = 3

    /// Versión del manifest que estrena `favorite_payments.destination_account_ref` (card da5d: el destino de un favorito
    /// de transferencia, UX 2.2 · L2-14).
    static let favoriteDestinationSince = 4

    /// Versión del manifest que estrena `accounts.credit_card_statement_day` y `accounts.credit_card_reminder_days_before`
    /// (card nmtk: el día de corte de una tarjeta y los días de antelación de su aviso).
    static let creditCardCycleSince = 5

    /// Las dos columnas de la v5, juntas: se apuntan y se reemiten a la vez.
    static let creditCardCycleColumns: Set<String> = ["credit_card_statement_day", "credit_card_reminder_days_before"]

    /// Versión del manifest que estrena `tx_items.split_lines_raw` (Grupos B, card 1: tu parte de un gasto de grupo en
    /// líneas, la receta del puente).
    static let splitLinesSince = 6

    /// Versión del manifest que estrena `scheduled_payments.custom_logo_ref` (logo propio de un pago planificado con una
    /// foto, encargo del 2026-11-20).
    static let customLogoSince = 7

    /// Versión del manifest que estrena las cuatro columnas de los límites del flujo de caja con varios pagos y en otra
    /// moneda (encargo del 2026-11-20): `cashflow_lines.scheduled_payment_ids_raw`, `limit_extra_amount`,
    /// `limit_currency_code` y `limit_foreign_amount`.
    static let cashFlowLimitsSince = 8

    /// Las cuatro columnas de la v8, juntas: se apuntan y se reemiten POR COLUMNA (molde de la v5).
    static let cashFlowLimitColumns: Set<String> = [
        "scheduled_payment_ids_raw", "limit_extra_amount", "limit_currency_code", "limit_foreign_amount",
    ]

    /// Versión del manifest que estrena `accounts.capture_rules_raw` (las reglas de captura de una cuenta, parte 2 de la
    /// cuenta sola al leer, 2026-11-21).
    static let captureRulesSince = 9

    /// Versión del manifest que estrena `accounts.credit_limit` (el límite de una tarjeta de crédito, decisión de Jürgen
    /// del 22-nov-2026: el «X % usado · disponible de N» de la hoja de la cuenta).
    static let creditLimitSince = 10

    /// Versión del manifest que estrena `inbox_drafts.join_record_raw` (lo que la Bandeja unió al llegar el mismo consumo
    /// por otra fuente, lote 2 de la Bandeja sin duplicados, 2026-11-24).
    static let inboxJoinRecordSince = 11

    /// Versión del manifest que estrena `tx_items.subcategory_from_group_id` (la categoría que el grupo le puso a tu
    /// registro de un gasto de grupo: la sigue solo si no la tocaste, decisión A de Jürgen del 3-dic-2026).
    static let subcategoryFromGroupSince = 12

    /// Versión del manifest que estrena `inbox_drafts.chosen_group_id` (el grupo elegido en un borrador de la Bandeja que
    /// se dejó para después, decisión A de Jürgen del 4-dic-2026).
    static let inboxChosenGroupSince = 13

    /// Versión del manifest que estrena `scheduled_payments.brand_logo_id` (el logo del catálogo elegido a mano en un pago
    /// planificado, o «Sin logo»; card del 2026-12-06). Por iCloud ya viajaba en `CD_brandLogoID`.
    static let brandLogoSince = 14

    /// Versión del manifest que estrena `budgets.limit_rule` y `budgets.limit_rule_percent` (cómo se fija el límite de un
    /// presupuesto: fijo, según lo que ganas o según lo que gastas; Presupuestos y avisos con IA 2.4, lote 4). Por iCloud
    /// ya viajaban en `CD_limitRule` y `CD_limitRulePercent`. NULL en el servidor = «fijo» (0 de porcentaje).
    static let budgetLimitRuleSince = 15

    /// Las dos columnas de la regla del límite: viajan juntas en la reemisión y en el apunte.
    static let budgetLimitRuleColumns: Set<String> = ["limit_rule", "limit_rule_percent"]
    /// Versión del manifest que estrena las compras en cuotas y los préstamos del banco (Cuotas 2.4, lote P04):
    /// `tx_items.installment_count`, `installment_annual_rate`, `installment_first_due_date` y
    /// `scheduled_payments.loan_principal`, `loan_annual_rate`, `loan_installment_count`, `loan_first_due_date`.
    /// Por iCloud viajan en sus `CD_` desde el mismo build.
    static let cuotasSince = 16

    /// Las tres columnas de la compra en cuotas: se apuntan y se reemiten POR COLUMNA (molde de la v8).
    static let installmentColumns: Set<String> = [
        "installment_count", "installment_annual_rate", "installment_first_due_date",
    ]

    /// Las cuatro columnas del préstamo del banco, por columna igual.
    static let loanColumns: Set<String> = [
        "loan_principal", "loan_annual_rate", "loan_installment_count", "loan_first_due_date",
    ]

    /// Versión del manifest que estrena las metas de ahorro (Metas 2.4, lote P06): la TABLA `savings_goals` entera,
    /// `accounts.annual_yield_rate` y `term_deposit_maturity` (la TREA y el vencimiento) y `tx_items.meta_ref` (el gasto
    /// pagado con el dinero de una meta). Es la primera versión que estrena una tabla: el Worker la salta entera en el
    /// pull y en el Merkle para un teléfono de nivel menor (`since` de la entidad en el manifest), y este teléfono no la
    /// emite ni la hashea mientras hable un nivel menor (`EntityEmissionMap.tableSince`).
    static let metasSince = 17

    /// Las dos columnas de la cuenta de ahorro: se apuntan y se reemiten POR COLUMNA (molde de la v8).
    static let savingsYieldColumns: Set<String> = ["annual_yield_rate", "term_deposit_maturity"]

    /// Versión del manifest que estrena las ventas en cuotas (Ventas en cuotas 2.4): `scheduled_payments.sale_total`,
    /// `sale_installment_count`, `sale_first_due_date`, `sale_counts_as` y `sale_person_zone_id`. La v17 es de Metas
    /// 2.4 (#1434). Por iCloud viajan en sus `CD_` desde el mismo build.
    static let ventasCuotasSince = 18

    /// Las cinco columnas de la venta en cuotas, por columna igual que el préstamo.
    static let saleColumns: Set<String> = [
        "sale_total", "sale_installment_count", "sale_first_due_date", "sale_counts_as", "sale_person_zone_id",
    ]

    /// Versión del manifest que estrena «Adelantar cuotas» (card YAL-598): `tx_items.installment_prepaid_count`. Por
    /// iCloud viaja en `CD_installmentPrepaidCount` desde el mismo build.
    static let cuotasAdelantoSince = 19

    /// Versión del manifest que estrena la unión entre un gasto y sus devoluciones (cards YAL-919 y YAL-920):
    /// `tx_items.refund_bag_id`. Por iCloud viaja en `CD_refundBagID` desde el mismo build.
    static let devolucionesSince = 20

    /// Versión del manifest que estrena `inbox_drafts.ai_suggestion_raw` (la cuenta y la subcategoría que propuso Yala IA en
    /// un pendiente, card YAL-937). Por iCloud viaja en `CD_aiSuggestionRaw` desde el mismo build.
    static let inboxAISuggestionSince = 21

    static let backendManifestVersionKey = "cloudSync.backendManifestVersion"
    static let lastDeclaredLevelKey = "cloudSync.lastDeclaredLevel"
    static let upgradePendingKey = "cloudSync.capabilityUpgradePending"
    static let suppressedAccountLinksKey = "cloudSync.accountLinksSuppressed"
    static let suppressedCashFlowAmountChangesKey = "cloudSync.cashFlowAmountChangesSuppressed"
    static let suppressedFavoriteDestinationsKey = "cloudSync.favoriteDestinationsSuppressed"
    static let suppressedCreditCardCyclesKey = "cloudSync.creditCardCyclesSuppressed"
    static let suppressedSplitLinesKey = "cloudSync.splitLinesSuppressed"
    static let suppressedCustomLogosKey = "cloudSync.customLogosSuppressed"
    static let suppressedCashFlowLimitsKey = "cloudSync.cashFlowLimitsSuppressed"
    static let suppressedCaptureRulesKey = "cloudSync.captureRulesSuppressed"
    static let suppressedCreditLimitsKey = "cloudSync.creditLimitsSuppressed"
    static let suppressedInboxJoinRecordsKey = "cloudSync.inboxJoinRecordsSuppressed"
    static let suppressedSubcategoriesFromGroupKey = "cloudSync.subcategoriesFromGroupSuppressed"
    static let suppressedInboxChosenGroupsKey = "cloudSync.inboxChosenGroupsSuppressed"
    static let suppressedInboxAISuggestionsKey = "cloudSync.inboxAISuggestionsSuppressed"
    static let suppressedBrandLogosKey = "cloudSync.brandLogosSuppressed"
    static let suppressedBudgetLimitRulesKey = "cloudSync.budgetLimitRulesSuppressed"
    static let suppressedInstallmentsKey = "cloudSync.installmentsSuppressed"
    static let suppressedLoansKey = "cloudSync.loansSuppressed"
    static let suppressedSavingsGoalsKey = "cloudSync.savingsGoalsSuppressed"
    static let suppressedSavingsYieldsKey = "cloudSync.savingsYieldsSuppressed"
    static let suppressedMetaRefsKey = "cloudSync.metaRefsSuppressed"
    static let suppressedSalesKey = "cloudSync.salesSuppressed"
    static let suppressedInstallmentPrepaidKey = "cloudSync.installmentPrepaidSuppressed"
    static let suppressedRefundBagsKey = "cloudSync.refundBagsSuppressed"

    /// Bajo tests NUNCA `.standard`: el host es la app del simulador y un valor de una suite se leería luego en
    /// una corrida a mano. Inyectable (los tests que lo fijan lo restauran en `defer`).
    nonisolated(unsafe) static var defaults: UserDefaults = SyncCapability.makeDefaults()

    /// Lo último que anunció el backend; 1 si nunca anunció nada.
    static var backendManifestVersion: Int {
        max(1, defaults.integer(forKey: backendManifestVersionKey))
    }

    /// La versión con la que este teléfono habla ahora: la menor de las dos.
    static var declaredLevel: Int { min(clientManifestVersion, backendManifestVersion) }

    /// Cabecera `X-Yala-Capability-Set` de una versión (`v1`, `v2`…).
    static func header(forLevel level: Int) -> String { "v\(level)" }

    static var declaredHeader: String { header(forLevel: declaredLevel) }

    /// Apunta lo que anunció el backend. `nil` = un Worker que no anuncia (anterior a esto) = 1. Si con esto el
    /// teléfono PASA a hablar una versión más alta —cualquiera: cada versión estrena columnas—, deja pedida la subida
    /// (`upgradePending`): la cumple el bucle del pull antes de aplicar nada más. Hasta 2026-10-21 solo la pedía al
    /// cruzar la de los enlaces de tarjeta (v2); con la v3 (cambios de monto del flujo de caja) el cruce de v2 a v3
    /// también deja columnas que bajaron sin ella y cambios que no subieron.
    ///
    /// «Antes» es lo que el teléfono DECLARÓ la última vez que apuntó (`lastDeclaredLevelKey`), no lo que declararía
    /// este build con la versión de antes: la versión también sube al ACTUALIZAR LA APP, sin que el backend cambie, y
    /// recalculado con el build nuevo el «antes» ya valía la versión nueva y nadie pedía la subida (lo cazó la review
    /// del 2026-10-21). Sin apunte —un build anterior a esto— se supone que el build de antes hablaba una versión
    /// menos: pedir la subida de más solo vuelve a bajar desde 0.
    static func recordBackendManifestVersion(_ advertised: Int?) {
        let before = (defaults.object(forKey: lastDeclaredLevelKey) as? Int)
            ?? min(clientManifestVersion - 1, backendManifestVersion)
        let value = max(1, advertised ?? 1)
        if defaults.integer(forKey: backendManifestVersionKey) != value {
            defaults.set(value, forKey: backendManifestVersionKey)
        }
        let now = declaredLevel
        if now > before && now >= accountLinksSince {
            defaults.set(true, forKey: upgradePendingKey)
            CloudSyncBreadcrumb.capabilityUpgraded(from: before, to: now)
        }
        if (defaults.object(forKey: lastDeclaredLevelKey) as? Int) != now {
            defaults.set(now, forKey: lastDeclaredLevelKey)
        }
    }

    /// Hay una subida de versión sin cumplir: reemitir lo apuntado y re-bajar desde 0.
    static var upgradePending: Bool {
        get { defaults.bool(forKey: upgradePendingKey) }
        set {
            if newValue { defaults.set(true, forKey: upgradePendingKey) }
            else { defaults.removeObject(forKey: upgradePendingKey) }
        }
    }

    /// La subida está pedida Y el teléfono ya habla una versión que conoce los enlaces. Con la petición puesta pero
    /// la versión vuelta atrás (un rollback del Worker entre medias) no hay nada que cumplir todavía: sin este
    /// segundo término, el bucle del pull esperaría para siempre a una subida que no puede ocurrir.
    static var upgradeDue: Bool { upgradePending && declaredLevel >= accountLinksSince }

    // MARK: - Enlaces que no subieron

    /// Las cuentas (por `shortcutID`) cuyo enlace este teléfono cambió o subió mientras hablaba una versión que no
    /// lo conoce: la emisión quitó la columna y el servidor no lo tiene.
    static var suppressedAccountLinks: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedAccountLinksKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `parent_account_id` por la versión (el drain en un cambio, `DeltaEmitter` en una fila
    /// entera con enlace). Apuntar de más es inocuo: la reemisión sube el valor de ese momento.
    static func noteSuppressedAccountLink(_ shortcutID: UUID) {
        var current = suppressedAccountLinks
        guard current.insert(shortcutID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedAccountLinksKey)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedAccountLinks(_ shortcutIDs: Set<UUID>) {
        let remaining = suppressedAccountLinks.subtracting(shortcutIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedAccountLinksKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedAccountLinksKey) }
    }

    // MARK: - Cambios de monto del flujo de caja que no subieron (v3)

    /// Las líneas del flujo de caja (por `id`) cuyos cambios «desde este mes» este teléfono cambió o subió mientras
    /// hablaba una versión que no conoce la columna: la emisión la quitó y el servidor no la tiene.
    static var suppressedCashFlowAmountChanges: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedCashFlowAmountChangesKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `amount_changes_raw` por la versión. Apuntar de más es inocuo: la reemisión sube el valor
    /// de ese momento.
    static func noteSuppressedCashFlowAmountChange(_ lineID: UUID) {
        var current = suppressedCashFlowAmountChanges
        guard current.insert(lineID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedCashFlowAmountChangesKey)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCashFlowAmountChanges(_ lineIDs: Set<UUID>) {
        let remaining = suppressedCashFlowAmountChanges.subtracting(lineIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedCashFlowAmountChangesKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedCashFlowAmountChangesKey) }
    }

    // MARK: - Destinos de favoritos de transferencia que no subieron (v4)

    /// Los favoritos (por `syncID`) cuyo destino este teléfono cambió o subió mientras hablaba una versión que no conoce la
    /// columna: la emisión la quitó y el servidor no la tiene.
    static var suppressedFavoriteDestinations: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedFavoriteDestinationsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `destination_account_ref` por la versión. Apuntar de más es inocuo: la reemisión sube el
    /// valor de ese momento.
    static func noteSuppressedFavoriteDestination(_ syncID: UUID) {
        var current = suppressedFavoriteDestinations
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedFavoriteDestinationsKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedFavoriteDestinations(_ syncIDs: Set<UUID>) {
        let remaining = suppressedFavoriteDestinations.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedFavoriteDestinationsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedFavoriteDestinationsKey) }
    }

    // MARK: - Día de corte y aviso de tarjetas que no subieron (v5)

    /// Las columnas de la v5 que este teléfono cambió o subió, por cuenta (`shortcutID`), mientras hablaba una versión
    /// que no las conoce: la emisión las quitó y el servidor no las tiene. POR COLUMNA, no por cuenta: reemitir las dos
    /// con HLC fresco pisaría por LWW la que cambió otro teléfono (lo cazó la review).
    static var suppressedCreditCardCycles: [UUID: Set<String>] {
        var result: [UUID: Set<String>] = [:]
        for entry in defaults.stringArray(forKey: suppressedCreditCardCyclesKey) ?? [] {
            let parts = entry.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, let id = UUID(uuidString: parts[0]), creditCardCycleColumns.contains(parts[1])
            else { continue }
            result[id, default: []].insert(parts[1])
        }
        return result
    }

    private static func storeSuppressedCreditCardCycles(_ value: [UUID: Set<String>]) {
        let entries = value.flatMap { id, columns in columns.map { "\(id.uuidString)|\($0)" } }.sorted()
        if entries.isEmpty { defaults.removeObject(forKey: suppressedCreditCardCyclesKey) }
        else { defaults.set(entries, forKey: suppressedCreditCardCyclesKey) }
    }

    /// Lo llama quien filtró las columnas por la versión, con las que filtró. Apuntar de más es inocuo: la reemisión sube
    /// el valor de ese momento.
    static func noteSuppressedCreditCardCycle(_ shortcutID: UUID, columns: Set<String>) {
        let columns = columns.intersection(creditCardCycleColumns)
        guard !columns.isEmpty else { return }
        var current = suppressedCreditCardCycles
        let before = current[shortcutID] ?? []
        guard !columns.isSubset(of: before) else { return }
        current[shortcutID] = before.union(columns)
        storeSuppressedCreditCardCycles(current)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCreditCardCycles(_ done: [UUID: Set<String>]) {
        var current = suppressedCreditCardCycles
        for (id, columns) in done {
            let remaining = (current[id] ?? []).subtracting(columns)
            current[id] = remaining.isEmpty ? nil : remaining
        }
        storeSuppressedCreditCardCycles(current)
    }

    // MARK: - Límites del flujo de caja con pagos y en otra moneda que no subieron (v8)

    /// Las columnas de la v8 que este teléfono cambió o subió, por línea (`id`), mientras hablaba una versión que no las
    /// conoce. POR COLUMNA, como la v5: reemitir las cuatro con HLC fresco pisaría por LWW la que cambió otro teléfono.
    static var suppressedCashFlowLimits: [UUID: Set<String>] {
        var result: [UUID: Set<String>] = [:]
        for entry in defaults.stringArray(forKey: suppressedCashFlowLimitsKey) ?? [] {
            let parts = entry.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, let id = UUID(uuidString: parts[0]), cashFlowLimitColumns.contains(parts[1])
            else { continue }
            result[id, default: []].insert(parts[1])
        }
        return result
    }

    private static func storeSuppressedCashFlowLimits(_ value: [UUID: Set<String>]) {
        let entries = value.flatMap { id, columns in columns.map { "\(id.uuidString)|\($0)" } }.sorted()
        if entries.isEmpty { defaults.removeObject(forKey: suppressedCashFlowLimitsKey) }
        else { defaults.set(entries, forKey: suppressedCashFlowLimitsKey) }
    }

    /// Lo llama quien filtró las columnas por la versión, con las que filtró. Apuntar de más es inocuo: la reemisión sube
    /// el valor de ese momento.
    static func noteSuppressedCashFlowLimits(_ lineID: UUID, columns: Set<String>) {
        let columns = columns.intersection(cashFlowLimitColumns)
        guard !columns.isEmpty else { return }
        var current = suppressedCashFlowLimits
        let before = current[lineID] ?? []
        guard !columns.isSubset(of: before) else { return }
        current[lineID] = before.union(columns)
        storeSuppressedCashFlowLimits(current)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCashFlowLimits(_ done: [UUID: Set<String>]) {
        var current = suppressedCashFlowLimits
        for (id, columns) in done {
            let remaining = (current[id] ?? []).subtracting(columns)
            current[id] = remaining.isEmpty ? nil : remaining
        }
        storeSuppressedCashFlowLimits(current)
    }

    // MARK: - Compras en cuotas y préstamos del banco que no subieron (Cuotas 2.4)

    /// Las columnas de la compra en cuotas que este teléfono cambió mientras hablaba una versión que no las conoce, por
    /// movimiento (`syncID`). POR COLUMNA, como la v8: reemitir las tres con HLC fresco pisaría la que cambió otro
    /// teléfono.
    static var suppressedInstallments: [UUID: Set<String>] {
        readSuppressedColumns(suppressedInstallmentsKey, allowed: installmentColumns)
    }

    static func noteSuppressedInstallments(_ syncID: UUID, columns: Set<String>) {
        noteSuppressedColumns(suppressedInstallmentsKey, id: syncID, columns: columns, allowed: installmentColumns)
    }

    static func clearSuppressedInstallments(_ done: [UUID: Set<String>]) {
        clearSuppressedColumns(suppressedInstallmentsKey, done: done, allowed: installmentColumns)
    }

    /// Lo mismo para el préstamo del banco, por pago planificado (`id`).
    static var suppressedLoans: [UUID: Set<String>] {
        readSuppressedColumns(suppressedLoansKey, allowed: loanColumns)
    }

    static func noteSuppressedLoans(_ paymentID: UUID, columns: Set<String>) {
        noteSuppressedColumns(suppressedLoansKey, id: paymentID, columns: columns, allowed: loanColumns)
    }

    static func clearSuppressedLoans(_ done: [UUID: Set<String>]) {
        clearSuppressedColumns(suppressedLoansKey, done: done, allowed: loanColumns)
    }

    // MARK: - Metas de ahorro que no subieron (Metas 2.4, v17)

    /// Las metas (por `id`) que este teléfono creó o cambió mientras hablaba una versión sin la tabla `savings_goals`. La
    /// FILA entera, no columnas: con una versión menor no viaja nada de la tabla. Apuntar de más es inocuo: la reemisión
    /// sube lo que la meta tiene en ese momento, y una meta ya borrada no sube nada.
    static var suppressedSavingsGoals: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedSavingsGoalsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    static func noteSuppressedSavingsGoal(_ goalID: UUID) {
        var current = suppressedSavingsGoals
        guard current.insert(goalID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedSavingsGoalsKey)
    }

    static func clearSuppressedSavingsGoals(_ goalIDs: Set<UUID>) {
        let remaining = suppressedSavingsGoals.subtracting(goalIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedSavingsGoalsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedSavingsGoalsKey) }
    }

    /// La TREA y el vencimiento de una cuenta, por cuenta (`shortcutID`) y POR COLUMNA.
    static var suppressedSavingsYields: [UUID: Set<String>] {
        readSuppressedColumns(suppressedSavingsYieldsKey, allowed: savingsYieldColumns)
    }

    static func noteSuppressedSavingsYields(_ accountID: UUID, columns: Set<String>) {
        noteSuppressedColumns(suppressedSavingsYieldsKey, id: accountID, columns: columns, allowed: savingsYieldColumns)
    }

    static func clearSuppressedSavingsYields(_ done: [UUID: Set<String>]) {
        clearSuppressedColumns(suppressedSavingsYieldsKey, done: done, allowed: savingsYieldColumns)
    }

    /// El `meta_ref` de un movimiento (`syncID`), también cuando se vacía.
    static var suppressedMetaRefs: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedMetaRefsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    static func noteSuppressedMetaRef(_ syncID: UUID) {
        var current = suppressedMetaRefs
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedMetaRefsKey)
    }

    static func clearSuppressedMetaRefs(_ syncIDs: Set<UUID>) {
        let remaining = suppressedMetaRefs.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedMetaRefsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedMetaRefsKey) }
    }

    /// Los gastos (`syncID`) cuyas cuotas adelantadas cambiaron mientras este teléfono hablaba una versión menor que la
    /// v19 (una sola columna: molde de `meta_ref`).
    static var suppressedInstallmentPrepaid: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedInstallmentPrepaidKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    static func noteSuppressedInstallmentPrepaid(_ syncID: UUID) {
        var current = suppressedInstallmentPrepaid
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedInstallmentPrepaidKey)
    }

    static func clearSuppressedInstallmentPrepaid(_ syncIDs: Set<UUID>) {
        let remaining = suppressedInstallmentPrepaid.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedInstallmentPrepaidKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedInstallmentPrepaidKey) }
    }

    /// Los gastos y devoluciones (`syncID`) cuya unión cambió mientras este teléfono hablaba una versión menor que la v20
    /// (una sola columna: molde de `meta_ref`).
    static var suppressedRefundBags: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedRefundBagsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    static func noteSuppressedRefundBag(_ syncID: UUID) {
        var current = suppressedRefundBags
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedRefundBagsKey)
    }

    static func clearSuppressedRefundBags(_ syncIDs: Set<UUID>) {
        let remaining = suppressedRefundBags.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedRefundBagsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedRefundBagsKey) }
    }

    /// La venta en cuotas, por pago planificado (`id`) y POR COLUMNA.
    static var suppressedSales: [UUID: Set<String>] {
        readSuppressedColumns(suppressedSalesKey, allowed: saleColumns)
    }

    static func noteSuppressedSales(_ paymentID: UUID, columns: Set<String>) {
        noteSuppressedColumns(suppressedSalesKey, id: paymentID, columns: columns, allowed: saleColumns)
    }

    static func clearSuppressedSales(_ done: [UUID: Set<String>]) {
        clearSuppressedColumns(suppressedSalesKey, done: done, allowed: saleColumns)
    }

    private static func readSuppressedColumns(_ key: String, allowed: Set<String>) -> [UUID: Set<String>] {
        var result: [UUID: Set<String>] = [:]
        for entry in defaults.stringArray(forKey: key) ?? [] {
            let parts = entry.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, let id = UUID(uuidString: parts[0]), allowed.contains(parts[1]) else { continue }
            result[id, default: []].insert(parts[1])
        }
        return result
    }

    private static func storeSuppressedColumns(_ key: String, _ value: [UUID: Set<String>]) {
        let entries = value.flatMap { id, columns in columns.map { "\(id.uuidString)|\($0)" } }.sorted()
        if entries.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(entries, forKey: key) }
    }

    private static func noteSuppressedColumns(_ key: String, id: UUID, columns: Set<String>, allowed: Set<String>) {
        let columns = columns.intersection(allowed)
        guard !columns.isEmpty else { return }
        var current = readSuppressedColumns(key, allowed: allowed)
        let before = current[id] ?? []
        guard !columns.isSubset(of: before) else { return }
        current[id] = before.union(columns)
        storeSuppressedColumns(key, current)
    }

    private static func clearSuppressedColumns(_ key: String, done: [UUID: Set<String>], allowed: Set<String>) {
        var current = readSuppressedColumns(key, allowed: allowed)
        for (id, columns) in done {
            let remaining = (current[id] ?? []).subtracting(columns)
            current[id] = remaining.isEmpty ? nil : remaining
        }
        storeSuppressedColumns(key, current)
    }

    // MARK: - Reglas de captura de cuentas que no subieron (v9)

    /// Las cuentas (por `shortcutID`) cuyas reglas de captura este teléfono cambió mientras hablaba una versión que no
    /// conoce `capture_rules_raw`. Una sola columna: el apunte es por fila (molde de la v7).
    static var suppressedCaptureRules: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedCaptureRulesKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `capture_rules_raw` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de
    /// ese momento.
    static func noteSuppressedCaptureRules(_ shortcutID: UUID) {
        var current = suppressedCaptureRules
        guard current.insert(shortcutID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedCaptureRulesKey)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCaptureRules(_ shortcutIDs: Set<UUID>) {
        let remaining = suppressedCaptureRules.subtracting(shortcutIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedCaptureRulesKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedCaptureRulesKey) }
    }

    // MARK: - Límites de tarjeta que no subieron (v10)

    /// Las cuentas (por `shortcutID`) cuyo límite de tarjeta este teléfono cambió mientras hablaba una versión que no
    /// conoce `credit_limit`. Una sola columna: el apunte es por fila (molde de la v9).
    static var suppressedCreditLimits: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedCreditLimitsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `credit_limit` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de ese
    /// momento.
    static func noteSuppressedCreditLimit(_ shortcutID: UUID) {
        var current = suppressedCreditLimits
        guard current.insert(shortcutID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedCreditLimitsKey)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCreditLimits(_ shortcutIDs: Set<UUID>) {
        let remaining = suppressedCreditLimits.subtracting(shortcutIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedCreditLimitsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedCreditLimitsKey) }
    }

    // MARK: - Categorías del grupo que no subieron (v12)

    /// Los movimientos (por `syncID`) cuyo apunte de la categoría del grupo este teléfono cambió mientras hablaba una
    /// versión que no conoce `subcategory_from_group_id`. Una sola columna: el apunte es por fila (molde de la v11).
    static var suppressedSubcategoriesFromGroup: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedSubcategoriesFromGroupKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `subcategory_from_group_id` por la versión. Apuntar de más es inocuo: la reemisión sube el
    /// valor de ese momento.
    static func noteSuppressedSubcategoryFromGroup(_ syncID: UUID) {
        var current = suppressedSubcategoriesFromGroup
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedSubcategoriesFromGroupKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedSubcategoriesFromGroup(_ syncIDs: Set<UUID>) {
        let remaining = suppressedSubcategoriesFromGroup.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedSubcategoriesFromGroupKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedSubcategoriesFromGroupKey) }
    }

    // MARK: - Logos del catálogo de pagos planificados que no subieron (v14)

    /// Los pagos planificados (por `id`) cuyo logo del catálogo este teléfono cambió mientras hablaba una versión que no
    /// conoce `brand_logo_id`. Una sola columna: el apunte es por fila (molde de la v7).
    static var suppressedBrandLogos: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedBrandLogosKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `brand_logo_id` por la versión, también al volver a automático. Apuntar de más es inocuo: la
    /// reemisión sube el valor de ese momento.
    static func noteSuppressedBrandLogo(_ paymentID: UUID) {
        var current = suppressedBrandLogos
        guard current.insert(paymentID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedBrandLogosKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedBrandLogos(_ paymentIDs: Set<UUID>) {
        let remaining = suppressedBrandLogos.subtracting(paymentIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedBrandLogosKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedBrandLogosKey) }
    }

    // MARK: - Reglas del límite de presupuestos que no subieron (v15)

    /// Las columnas de la v15 que este teléfono cambió, por presupuesto (`id`), mientras hablaba una versión que no las
    /// conoce. POR COLUMNA, como la v5 y la v8: reemitir las dos con HLC fresco pisaría por LWW la que cambió otro
    /// teléfono ya en v15.
    static var suppressedBudgetLimitRules: [UUID: Set<String>] {
        var result: [UUID: Set<String>] = [:]
        for entry in defaults.stringArray(forKey: suppressedBudgetLimitRulesKey) ?? [] {
            let parts = entry.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, let id = UUID(uuidString: parts[0]), budgetLimitRuleColumns.contains(parts[1])
            else { continue }
            result[id, default: []].insert(parts[1])
        }
        return result
    }

    private static func storeSuppressedBudgetLimitRules(_ value: [UUID: Set<String>]) {
        let entries = value.flatMap { id, columns in columns.map { "\(id.uuidString)|\($0)" } }.sorted()
        if entries.isEmpty { defaults.removeObject(forKey: suppressedBudgetLimitRulesKey) }
        else { defaults.set(entries, forKey: suppressedBudgetLimitRulesKey) }
    }

    /// Lo llama quien filtró las columnas por la versión, con las que filtró, también al volver a «fijo». Apuntar de más
    /// es inocuo: la reemisión sube el valor de ese momento.
    static func noteSuppressedBudgetLimitRule(_ budgetID: UUID, columns: Set<String>) {
        let columns = columns.intersection(budgetLimitRuleColumns)
        guard !columns.isEmpty else { return }
        var current = suppressedBudgetLimitRules
        let before = current[budgetID] ?? []
        guard !columns.isSubset(of: before) else { return }
        current[budgetID] = before.union(columns)
        storeSuppressedBudgetLimitRules(current)
    }

    /// Retira las que ya se encolaron. Solo esas: una que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedBudgetLimitRules(_ done: [UUID: Set<String>]) {
        var current = suppressedBudgetLimitRules
        for (id, columns) in done {
            let remaining = (current[id] ?? []).subtracting(columns)
            current[id] = remaining.isEmpty ? nil : remaining
        }
        storeSuppressedBudgetLimitRules(current)
    }

    // MARK: - Grupos elegidos en la Bandeja que no subieron (v13)

    /// Los borradores (por `syncID`) cuyo grupo elegido este teléfono cambió mientras hablaba una versión que no conoce
    /// `chosen_group_id`. Una sola columna: el apunte es por fila (molde de la v11).
    static var suppressedInboxChosenGroups: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedInboxChosenGroupsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `chosen_group_id` por la versión, también al vaciarlo. Apuntar de más es inocuo: la
    /// reemisión sube el valor de ese momento.
    static func noteSuppressedInboxChosenGroup(_ syncID: UUID) {
        var current = suppressedInboxChosenGroups
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedInboxChosenGroupsKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedInboxChosenGroups(_ syncIDs: Set<UUID>) {
        let remaining = suppressedInboxChosenGroups.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedInboxChosenGroupsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedInboxChosenGroupsKey) }
    }

    // MARK: - Lo que propuso Yala IA en un pendiente y no subió (v21)

    /// Los borradores (por `syncID`) cuya marca «Sugerido por Yala IA» este teléfono guardó mientras hablaba una versión que
    /// no conoce `ai_suggestion_raw`. Una sola columna: el apunte es por fila (molde de la v13).
    static var suppressedInboxAISuggestions: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedInboxAISuggestionsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `ai_suggestion_raw` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de
    /// ese momento.
    static func noteSuppressedInboxAISuggestion(_ syncID: UUID) {
        var current = suppressedInboxAISuggestions
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedInboxAISuggestionsKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedInboxAISuggestions(_ syncIDs: Set<UUID>) {
        let remaining = suppressedInboxAISuggestions.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedInboxAISuggestionsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedInboxAISuggestionsKey) }
    }

    // MARK: - Uniones de la Bandeja que no subieron (v11)

    /// Los borradores (por `syncID`) cuyo registro de unión este teléfono cambió mientras hablaba una versión que no
    /// conoce `join_record_raw`. Una sola columna: el apunte es por fila (molde de la v9).
    static var suppressedInboxJoinRecords: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedInboxJoinRecordsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `join_record_raw` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de ese
    /// momento.
    static func noteSuppressedInboxJoinRecord(_ syncID: UUID) {
        var current = suppressedInboxJoinRecords
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedInboxJoinRecordsKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedInboxJoinRecords(_ syncIDs: Set<UUID>) {
        let remaining = suppressedInboxJoinRecords.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedInboxJoinRecordsKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedInboxJoinRecordsKey) }
    }

    // MARK: - Logos propios de pagos planificados que no subieron (v7)

    /// Los pagos planificados (por `id`) cuya foto de logo este teléfono cambió o subió mientras hablaba una versión que
    /// no conoce `custom_logo_ref`: la emisión la quitó y el servidor no la tiene. Una sola columna: el apunte es por fila.
    static var suppressedCustomLogos: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedCustomLogosKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `custom_logo_ref` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de ese
    /// momento.
    static func noteSuppressedCustomLogo(_ paymentID: UUID) {
        var current = suppressedCustomLogos
        guard current.insert(paymentID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedCustomLogosKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedCustomLogos(_ paymentIDs: Set<UUID>) {
        let remaining = suppressedCustomLogos.subtracting(paymentIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedCustomLogosKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedCustomLogosKey) }
    }

    // MARK: - Recetas de líneas de tu parte que no subieron (v6)

    /// Los movimientos (por `syncID`) cuya receta de líneas este teléfono cambió o subió mientras hablaba una versión que
    /// no conoce la columna: la emisión la quitó y el servidor no la tiene. Una sola columna: el apunte es por fila.
    static var suppressedSplitLines: Set<UUID> {
        Set((defaults.stringArray(forKey: suppressedSplitLinesKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// Lo llama quien filtró `split_lines_raw` por la versión. Apuntar de más es inocuo: la reemisión sube el valor de
    /// ese momento.
    static func noteSuppressedSplitLines(_ syncID: UUID) {
        var current = suppressedSplitLines
        guard current.insert(syncID).inserted else { return }
        defaults.set(current.map(\.uuidString).sorted(), forKey: suppressedSplitLinesKey)
    }

    /// Retira los que ya se encolaron. Solo esos: uno que se apuntó mientras tanto se queda para la siguiente.
    static func clearSuppressedSplitLines(_ syncIDs: Set<UUID>) {
        let remaining = suppressedSplitLines.subtracting(syncIDs)
        if remaining.isEmpty { defaults.removeObject(forKey: suppressedSplitLinesKey) }
        else { defaults.set(remaining.map(\.uuidString).sorted(), forKey: suppressedSplitLinesKey) }
    }

    private static func makeDefaults() -> UserDefaults {
        let isRunningTests = ProcessInfo.processInfo.environment["YALA_TEST_MODE"] == "1"
            || NSClassFromString("XCTestObservationCenter") != nil
        guard isRunningTests else { return .standard }
        let suite = "yala.tests.syncCapability"
        let testDefaults = UserDefaults(suiteName: suite) ?? .standard
        testDefaults.removePersistentDomain(forName: suite)
        return testDefaults
    }
}
