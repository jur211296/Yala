//
//  TransactionItem.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import Foundation
import SwiftData

// MARK: - TransactionItem

@Model
final class TransactionItem {
    // CloudKit: defaults required
    var date: Date = Date.now
    var amount: Double = 0
    var currencyCode: String = "USD"
    var note: String?

    @Relationship(deleteRule: .nullify, inverse: \Category.transactions)
    var category: Category?

    @Relationship(deleteRule: .nullify, inverse: \Subcategory.transactions)
    var subcategory: Subcategory?

    @Relationship(deleteRule: .nullify, inverse: \Account.transactions)
    var account: Account?

    /// CloudKit: must be optional
    /// LEGACY: kept only for cascade .nullify when a Tag is deleted.
    /// DO NOT read from this for filtering logic. Read via resolvedTagIDs() helper.
    /// Writers MUST use setTags(from:) to keep both sides (M2M + CSV) in sync.
    @Relationship(deleteRule: .nullify)
    var tags: [Tag]?

    /// CSV mirror of `tags` M2M — SSOT for read (eager, travels in the TX record).
    /// Solves CloudKit lazy hydration race where M2M can appear nil post cold start.
    var tagIDs: String?

    /// Inverse relationship: draft that created this transaction (CloudKit requirement)
    @Relationship(deleteRule: .nullify)
    var approvedDraft: InboxDraft?

    // MARK: - Standardized Currency Data
    /// Tasa de cambio aplicada (Moneda Transacción -> Moneda Preferida)
    var exchangeRate: Double = 1.0
    /// Monto convertido a la moneda preferida del usuario en el momento de la transacción
    var amountInPreferredCurrency: Double = 0.0
    /// Código de la moneda preferida utilizada para la conversión (snapshot)
    var preferredCurrencyCode: String = "PEN"
    /// Indica si el tipo de cambio es provisional (fallback) o oficial (exacto para la fecha)
    var isExchangeRateProvisional: Bool = false

    // MARK: - Nature Override
    /// Override manual de naturaleza (nil = usar la de subcategoría)
    var needOverride: String?

    // MARK: - Scheduled Payment Link
    /// ID of the scheduled payment this transaction is associated with (manual association)
    var scheduledPaymentID: String?

    // MARK: - Balance Adjustment Type
    /// Type of balance adjustment transaction: "initial_balance" | "adjustment" | "transfer" | "receivable" | nil (normal)
    var balanceAdjustmentType: String?

    // MARK: - Balance Adjustment Type Constants
    static let adjustmentTypeTransfer = "transfer"
    /// Lo que te deben por una venta en un grupo (Grupos B · card 8): suma al saldo de «Grupos» y ninguna superficie lo
    /// cuenta como ingreso. Lo escribe solo el puente (`GroupSaleBridgeLogic`).
    static let adjustmentTypeReceivable = GroupSaleBridgeLogic.receivableType

    // MARK: - Transfer Pair
    /// Shared UUID between both sides of a transfer (outflow + inflow)
    var transferPairID: String?

    // MARK: - Devoluciones de un gasto (propuesta E, 2.4; CloudKit: opcional)
    /// Une un gasto con sus devoluciones: el gasto y todas ellas llevan el mismo UUID en texto (patrón de `transferPairID`).
    /// Se compara tal cual, sin cambiar mayúsculas. `nil` = sin unión (todo lo de antes). No se enlaza por `syncID`, que puede
    /// faltar en iCloud, ni por `metaRef`, que el gasto ya puede llevar. **Los saldos no lo leen nunca.** Viaja por iCloud
    /// (`CD_refundBagID`) y en Modo Nube desde la v20 (`tx_items.refund_bag_id`, `SyncCapability.devolucionesSince`).
    var refundBagID: String?

    // MARK: - Split Calculator
    /// Monto total original antes de dividir (nil = no split)
    var splitTotalAmount: Double?
    /// Tipo de split: "equal" | "percentage" | "exact" | "shares"
    var splitType: String?
    /// Valor contextual: porcentaje, personas, partes propias, o monto exacto
    var splitMyValue: Double?
    /// Divisor total (nil para exact)
    var splitDivisor: Double?

    // MARK: - Shared Expense Link
    /// ID del SplitExpense vinculado (nil = gasto personal normal)
    var splitExpenseID: String?
    /// Zone ID del grupo para queries rápidos
    var splitGroupZoneID: String?
    /// ID del SplitSettlement vinculado (nil = gasto personal o expense bridgeado)
    /// Permite distinguir TX de liquidaciones para `unbridgeSettlement` y bloqueo de edición.
    var splitSettlementID: String?
    /// Tu parte de un gasto de grupo partida en líneas (gasto o recarga): la receta que el puente usa para derivar
    /// las demás patas (`GroupSplitLinesRecipe`, Grupos B). `nil` = sin receta, tu parte en una línea. La lleva UNA
    /// pata del gasto. Viaja por iCloud (`CD_splitLinesRaw`, en los cuatro `.ckdb`) y en Modo Nube desde la v6 del
    /// manifest (`tx_items.split_lines_raw`, `SyncCapability.splitLinesSince`).
    var splitLinesRaw: String?
    /// La categoría (su `Subcategory.shortcutID`, en texto) que el GRUPO le puso a este registro de un gasto de grupo. Si
    /// el registro sigue teniendo esa, la persona no la tocó y el puente le pone la nueva cuando el gasto cambia de
    /// categoría; si tiene otra, la eligió ella y se respeta (`GroupBridgeChosenCategoryLogic`, decisión A de Jürgen del
    /// 3-dic-2026). Solo lo escribe el puente. `nil` en un registro de antes: se conserva su categoría. Viaja por iCloud
    /// (`CD_subcategoryFromGroupID`) y en Modo Nube desde la v12 (`tx_items.subcategory_from_group_id`,
    /// `SyncCapability.subcategoryFromGroupSince`).
    var subcategoryFromGroupID: String?

    // MARK: - Compra en cuotas con tarjeta (Cuotas 2.4, lote P04; CloudKit: opcionales)
    /// En cuántas cuotas se paga esta compra con la tarjeta. `nil` = no es una compra en cuotas (todo lo de antes). La
    /// compra cuenta ENTERA en su fecha (decisión `gasto_cuotas: A`); las cuotas solo reparten lo que la tarjeta factura
    /// cada mes (`CompraEnCuotasLogic`). Viaja por iCloud (`CD_installmentCount`) y en Modo Nube desde la v16
    /// (`tx_items.installment_count`, `SyncCapability.cuotasSince`).
    var installmentCount: Int?
    /// La TEA de las cuotas, como fracción (0.649 = 64.9 %). `nil` o 0 = sin intereses.
    var installmentAnnualRate: Double?
    /// La fecha de pago de la tarjeta en que se paga la PRIMERA cuota (inicio del día). Cada cuota siguiente cae en el
    /// pago del mes siguiente. Se guarda al crear las cuotas: una compra diferida («primera cuota en marzo») o pasada a
    /// cuotas después del corte la necesitan, y así un cambio del día de corte no mueve el mes de ninguna cuota.
    var installmentFirstDueDate: Date?
    /// Cuántas de las ÚLTIMAS cuotas se adelantaron (card YAL-598): «Adelantar cuotas» paga las últimas N y el plan
    /// termina N meses antes. Acumulado, 0…`installmentCount`; `nil` o 0 = sin adelanto. Viaja por iCloud
    /// (`CD_installmentPrepaidCount`) y en Modo Nube desde la v19 (`tx_items.installment_prepaid_count`,
    /// `SyncCapability.cuotasAdelantoSince`).
    var installmentPrepaidCount: Int?

    // MARK: - Metas de ahorro (Metas 2.4, lote P06; CloudKit: opcional)
    /// De qué meta salió este gasto. `"uso:<id de la meta>"` = se pagó con el dinero de esa meta (botón «Usar»): no cuenta
    /// en el presupuesto de su categoría (criterio 9 del ticket). `"interes"` = el interés registrado de una cuenta de
    /// ahorro, que se reparte entre sus metas en proporción y no como un ingreso (`MetasEntradas`). `nil` = todo lo demás.
    /// Viaja por iCloud (`CD_metaRef`) y en Modo Nube desde la v17 (`tx_items.meta_ref`, `SyncCapability.metasSince`).
    var metaRef: String?

    // MARK: - Metadata
    /// Timestamp de creación del registro (usado para ordenar registros del mismo día)
    var createdAt: Date = Date.now

    // MARK: - Sync Identity (Modo Nube, I2)
    /// Identidad estable de sync. OPCIONAL SIN DEFAULT a propósito: si fuera `= UUID()` y CloudKit
    /// entregara un record sin el campo, el default se evaluaría UNA vez y quedaría COMPARTIDO entre
    /// todas esas filas (gotcha de UUID colapsado, ver CLAUDE.md). Un record sin el campo DEBE verse
    /// `nil`, no un UUID compartido. Lo puebla `SyncIdentityService` (born-cloud vía hub gateado, o
    /// backfill de migración). `.preserveValueOnDeletion` lo conserva en el tombstone para sync.
    @Attribute(.preserveValueOnDeletion) var syncID: UUID?

    /// Naturaleza efectiva del registro (usa override si existe, sino la de subcategoría)
    var effectiveNeed: SubcategoryNeed {
        if let override = needOverride {
            return SubcategoryNeed(rawValue: override) ?? .unclassified
        }
        return subcategory?.need ?? .unclassified
    }

    // MARK: - Importe para sumar

    /// `amount` en `Decimal`, para los saldos y las curvas. Un monto guardado que no es un número
    /// (`AmountInputHelper.representable`) cuenta 0: sumado, dejaba en NaN el saldo entero, y tanto el rango del gráfico
    /// como Swift Charts cierran la app con un NaN (YALA-IOS-1H).
    nonisolated var summableAmount: Decimal { AmountInputHelper.representable(amount) ?? 0 }

    // MARK: - Currency Recalculation

    /// Recalculates exchangeRate, amountInPreferredCurrency, and preferredCurrencyCode
    /// based on the transaction's current amount and currencyCode.
    ///
    /// **Es el punto de paso de la escritura de montos convertidos: 21 llamadas en 5 ficheros**, once
    /// de ellas del bridge de Grupos. Por eso marca aquí `isExchangeRateProvisional` en vez de dejarlo
    /// a cada llamador: hasta el 2026-09-03 no lo tocaba ninguno de los 21, así que toda transacción
    /// que pasara por aquí nacía con el flag en su default `false` —o sea, sellada como definitiva—
    /// aunque la conversión no hubiera podido hacerse. Y el reparador
    /// (`TransactionUpdateService`, cuyo `#Predicate` solo busca `== true`) no volvía a mirarla nunca.
    /// Marcarlo es lo que le devuelve una ruta de auto-cura (`fx-partial-rate-rows-silent-1to1`).
    @MainActor
    func recalculatePreferredCurrency(context: ModelContext) {
        let preferredCode = CurrencyDefaults.currentPreferred
        guard let decimalAmount = AmountInputHelper.representable(amount) else {
            leaveUnconverted(preferredCode: preferredCode)
            return
        }
        let outcome = CurrencyConverter.shared.convertChecked(
            decimalAmount,
            from: currencyCode,
            to: preferredCode,
            on: date,
            context: context
        )
        applyConversion(outcome.amount, isExact: outcome.quality.isExact, preferredCode: preferredCode)
    }

    /// Un monto que no es un número (NaN, infinito o demasiado grande para `Decimal`) no se convierte: con infinito,
    /// `Decimal(_:)` cierra la app (YALA-IOS-1J). Vale 0 y no queda provisional: ninguna tasa futura lo arregla.
    nonisolated func leaveUnconverted(preferredCode: String) {
        if exchangeRate != 1 { exchangeRate = 1 }
        if amountInPreferredCurrency != 0 { amountInPreferredCurrency = 0 }
        if preferredCurrencyCode != preferredCode { preferredCurrencyCode = preferredCode }
        if isExchangeRateProvisional { isExchangeRateProvisional = false }
    }

    /// Escribe el importe ya convertido. Aparte de `recalculatePreferredCurrency` porque el import convierte en el hilo
    /// principal y escribe en su propio contexto, fuera de él (YAL-102).
    nonisolated func applyConversion(_ amountInPreferred: Decimal, isExact: Bool, preferredCode: String) {
        let effectiveRate: Double
        if abs(amount) > 0.0001 {
            effectiveRate = (amountInPreferred as NSDecimalNumber).doubleValue / amount
        } else {
            effectiveRate = 1.0
        }
        // Solo una tasa EXACTA puede sellarse como definitiva. Una arrastrada de otro día o salida de
        // la tabla estática da un número del orden correcto, pero sigue esperando la tasa real: dejar
        // el flag en `false` es lo que hacía que un monto aproximado se quedara para siempre.
        let newProvisional = !isExact
        let newRate = abs(effectiveRate)
        let newAmountInPreferred = (amountInPreferred as NSDecimalNumber).doubleValue

        // **Asignar solo lo que cambia, y lo que ahorra NO es lo que el ticket decía.**
        //
        // El ticket daba por hecho que una reescritura idéntica emite al canal nube: las cuatro
        // columnas están en el grupo de coherencia `money`, y `DeltaEmitter` expande cualquiera de
        // ellas al grupo entero con un HLC fresco. **Medido el 2026-09-08 y es falso**
        // (`FXRepairQueueOutboxTests`): asignar el mismo valor deja `context.hasChanges == true`, pero
        // el drain NO produce fila de outbox — el change-set que el History entrega al motor y el
        // estado sucio del contexto son señales distintas. Así que no había ni emisión repetida ni
        // riesgo de pisar por HLC la edición de otro dispositivo por esta vía.
        //
        // Lo que sí evita el guard, y basta para justificarlo: que el contexto quede sucio y con él un
        // `save()` a disco en cada arranque por cada transacción de la cola, más el `hasChanges` que
        // miente a todo el que lo consulte después.
        //
        // Con dos devices, el clobber sigue siendo posible cuando los valores SÍ difieren (cada uno
        // convierte con su propia escalera de tasas); eso lo acota la salida del reparador
        // (`FXRepairQueueLogic`), no este guard.
        if exchangeRate != newRate { exchangeRate = newRate }
        if amountInPreferredCurrency != newAmountInPreferred {
            amountInPreferredCurrency = newAmountInPreferred
        }
        if preferredCurrencyCode != preferredCode { preferredCurrencyCode = preferredCode }
        if isExchangeRateProvisional != newProvisional { isExchangeRateProvisional = newProvisional }
    }

    init(
        date: Date,
        amount: Double,
        currencyCode: String,
        note: String? = nil,
        category: Category? = nil,
        subcategory: Subcategory? = nil,
        account: Account? = nil,
        tags: [Tag] = [],
        exchangeRate: Double = 1.0,
        amountInPreferredCurrency: Double = 0.0,
        preferredCurrencyCode: String = "PEN",
        isExchangeRateProvisional: Bool = false,
        tagIDs: String? = nil
    ) {
        self.date = FechaDeRegistro.guardable(date)
        self.amount = amount
        self.currencyCode = currencyCode
        self.note = note
        self.category = category
        self.subcategory = subcategory
        self.account = account
        self.tags = tags
        self.exchangeRate = exchangeRate
        self.amountInPreferredCurrency = amountInPreferredCurrency
        self.preferredCurrencyCode = preferredCurrencyCode
        self.isExchangeRateProvisional = isExchangeRateProvisional
        // Auto-mirror: derivar tagIDs desde `tags` si el caller no lo pasó explícito.
        self.tagIDs = tagIDs ?? CSVMirrorCodec.encode(tags.map(\.id))
    }
}
