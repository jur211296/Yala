//
//  ScheduledPayment.swift
//  Yala
//
//  SwiftData model for scheduled/recurring payments (reminders).
//

import Foundation
import SwiftData

// MARK: - ScheduledPayment

/// Scheduled payment that serves as a reminder for recurring expenses or income
@Model
final class ScheduledPayment {
    // MARK: - Identification

    /// Unique identifier (stable across sessions).
    /// `.preserveValueOnDeletion`: Modo Nube (I12) usa `id` como identidad de sync → el history
    /// tombstone debe conservarla para poder emitir el tombstone al backend (§b.1/D1).
    @Attribute(.preserveValueOnDeletion) var id: UUID = UUID()

    /// Display name for the scheduled payment (required) - CloudKit: default required
    var name: String = ""

    /// Optional description/note
    var note: String?

    // MARK: - Amount & Currency (CloudKit: defaults required)

    /// Payment amount (required)
    var amount: Double = 0

    /// Currency code (ISO 4217)
    var currencyCode: String = "USD"

    /// Whether this payment has a variable/estimated amount (e.g., utility bills)
    var isVariableAmount: Bool = false

    // MARK: - Type (income/expense) (CloudKit: default required)

    /// Transaction type: "income" or "expense"
    var transactionType: String = "expense"

    // MARK: - Classification

    /// Linked account (required for context)
    @Relationship(deleteRule: .nullify, inverse: \Account.scheduledPayments)
    var account: Account?

    /// Linked subcategory for categorization
    @Relationship(deleteRule: .nullify, inverse: \Subcategory.scheduledPayments)
    var subcategory: Subcategory?

    /// Linked tags (many-to-many) - CloudKit: must be optional
    @Relationship(deleteRule: .nullify, inverse: \Tag.scheduledPayments)
    var tags: [Tag]?

    /// CSV mirror of `tags` (UUIDs). SSOT for reads — survives CloudKit lazy hydration.
    /// Dual-written via `setTags(from:)`. See `ScheduledPayment+TagsCSVMirror.swift`.
    var tagIDs: String?

    /// Inverse relationship: cash flow lines linked to this scheduled payment - CloudKit: must be optional
    @Relationship(deleteRule: .nullify)
    var cashFlowLines: [CashFlowLine]?

    /// Optional need override (nil = use subcategory's need)
    var needOverride: String?

    // MARK: - Recurrence (CloudKit: defaults required)

    /// Whether this is a recurring payment (false = one-time)
    var isRecurring: Bool = true

    /// Recurrence type: "daily", "weekly", "monthly", "yearly" (only if isRecurring)
    var recurrenceType: String = "monthly"

    /// Recurrence interval: "every X days/weeks/months/years" (default 1)
    var recurrenceInterval: Int = 1

    /// Payment date (for one-time) or next due date (for recurring)
    var nextDueDate: Date = Date.now

    /// Day of month for monthly recurrence (1-31)
    var dayOfMonth: Int?

    /// Selected weekdays for weekly recurrence (comma-separated: "1,3,5" = Sun,Tue,Thu)
    var selectedWeekdays: String?

    /// Yearly payment date (month and day)
    var yearlyMonth: Int?
    var yearlyDay: Int?

    /// Optional end date for recurring payments
    var endDate: Date?

    // MARK: - Payment Category (CloudKit: default required)

    /// Category: "recurring" or "subscription"
    var paymentCategory: String = "recurring"

    // MARK: - Logo de suscripción (card 9nn7, 2.3; CloudKit: opcional)

    /// El distintivo del servicio (`SubscriptionBrandCatalog`): `nil` = automático por el nombre, `"none"` = quitado,
    /// o el id del servicio elegido a mano. Opcional: los pagos de antes quedan en automático sin migrar nada.
    var brandLogoID: String?

    // MARK: - Logo propio con una foto (2.3; CloudKit: opcionales)

    /// La foto que la persona eligió como logo, ya recortada y reducida (`PagoLogoPropioFoto`: 256 × 256 px, JPEG).
    /// Con foto se pinta la foto y `brandLogoID` queda en `"none"`, así una versión vieja enseña el icono por defecto.
    /// En iCloud viaja como asset del registro (`.externalStorage`). En el Modo Nube no viaja: viaja `customLogoRef`.
    @Attribute(.externalStorage) var customLogoData: Data?

    /// Modo Nube: el nombre del archivo de la foto en Supabase Storage (`<uuid>.jpg`, dentro de la carpeta del usuario
    /// en el bucket `scheduled-payment-logos`). `nil` = sin foto. Cambia con cada foto nueva, así el otro teléfono sabe
    /// que tiene que bajarla. Lo sube y lo baja `PagoLogoPropioSync`.
    var customLogoRef: String?

    // MARK: - Notifications (CloudKit: defaults required)

    /// Whether to notify on due date
    var notifyOnDueDate: Bool = true

    /// Days before due date to notify (0 = disabled, 1-30 = days before)
    var notifyDaysBefore: Int = 0

    // MARK: - Metadata (CloudKit: defaults required)

    /// Whether this payment is active
    var isActive: Bool = true

    /// Creation timestamp
    var createdAt: Date = Date.now

    /// Last date a notification was sent (to avoid duplicates)
    var lastNotifiedDate: Date?

    /// Last date this payment was marked as paid (from inbox approval)
    var lastPaidDate: Date?

    /// Comma-separated ISO dates of skipped occurrences (e.g. "2026-02-18,2026-02-25")
    var skippedDatesRaw: String = ""

    // MARK: - Group Shared Expense (optional — nil = pago personal normal)

    /// `cloudKitZoneID` del `SplitGroup` si este pago genera un gasto de grupo recurrente.
    /// nil = pago planificado personal normal. CloudKit: opcional (no rompe migración).
    var groupZoneID: String?

    /// Monto TOTAL de la factura del gasto de grupo (ej. 200). `amount` sigue siendo
    /// TU PARTE (ej. 100) — lo que leen todos los consumidores/sumatorias.
    var splitTotalAmount: Double?

    /// Modo de división: "equal" | "percentage" | "exact" | "shares".
    var splitType: String?

    /// CSV de UUIDs de los miembros participantes. Ver `ScheduledPayment+SplitCSVMirror`.
    var splitParticipantIDsRaw: String?

    /// CSV de pares "uuid:value" (valor por participante en %/monto/partes). nil en modo equal.
    var splitValuesRaw: String?

    // MARK: - Préstamo del banco (Cuotas 2.4, lote P04; CloudKit: opcionales)

    /// El monto financiado de un préstamo del banco. `nil` = no es un préstamo (todo lo de antes). `amount` sigue siendo
    /// la cuota que se paga cada mes (la calculada o la del banco, si es otra): es lo que leen todos los consumidores.
    /// Viaja por iCloud (`CD_loanPrincipal`) y en Modo Nube desde la v16 (`scheduled_payments.loan_principal`).
    var loanPrincipal: Double?
    /// La TEA del préstamo, como fracción (0.185 = 18.5 %). 0 = sin intereses.
    var loanAnnualRate: Double?
    /// En cuántas cuotas se paga el préstamo.
    var loanInstallmentCount: Int?
    /// El vencimiento de la PRIMERA cuota (también si el préstamo ya iba empezado). El número de la cuota que toca sale
    /// de los meses entre esta fecha y `nextDueDate`, así que marcar una cuota pagada no escribe nada más
    /// (`PrestamoBancoLogic`).
    var loanFirstDueDate: Date?

    // MARK: - Venta en cuotas (Ventas en cuotas 2.4; CloudKit: opcionales)

    /// Lo que te pagan en total por algo que vendiste en cuotas. `nil` = no es una venta (todo lo de antes). El pago es
    /// de ingreso y mensual; `amount` es lo que falta de la cuota que toca, y `nextDueDate`, su fecha: los rehace
    /// `VentaCuotasService.reconciliar` desde lo cobrado (los registros enlazados por `scheduledPaymentID`).
    /// Viaja por iCloud (`CD_saleTotal`) y en Modo Nube desde la v18 (`scheduled_payments.sale_total`).
    var saleTotal: Double?
    /// En cuántas cuotas te pagan.
    var saleInstallmentCount: Int?
    /// La fecha de la PRIMERA cuota. Las demás caen el mismo día de los meses siguientes.
    var saleFirstDueDate: Date?
    /// Cómo cuenta lo que cobras: `"repayment"` = «Me están devolviendo» (fuera de ingresos en Estadísticas);
    /// `nil` o `"income"` = ingreso.
    var saleCountsAs: String?
    /// La persona que te paga: el `cloudKitZoneID` de su grupo de dos (Compartido). `nil` = sin persona.
    var salePersonZoneID: String?

    // MARK: - Skipped Dates

    var skippedDates: Set<String> {
        guard !skippedDatesRaw.isEmpty else { return [] }
        return Set(skippedDatesRaw.split(separator: ",").map(String.init))
    }

    func isDateSkipped(_ date: Date) -> Bool {
        let key = Self.dateKey(for: date)
        return skippedDates.contains(key)
    }

    func skipDate(_ date: Date) {
        let key = Self.dateKey(for: date)
        var dates = skippedDates
        dates.insert(key)
        skippedDatesRaw = dates.sorted().joined(separator: ",")
    }

    func unskipDate(_ date: Date) {
        let key = Self.dateKey(for: date)
        var dates = skippedDates
        dates.remove(key)
        skippedDatesRaw = dates.sorted().joined(separator: ",")
    }

    /// Remove skipped dates older than 1 year to prevent unbounded growth
    func cleanupOldSkippedDates() {
        guard !skippedDatesRaw.isEmpty else { return }
        let calendar = Calendar.current
        guard let cutoff = calendar.date(byAdding: .year, value: -1, to: Date.now) else { return }
        let cutoffKey = Self.dateKey(for: cutoff)
        let dates = skippedDates.filter { $0 >= cutoffKey }
        skippedDatesRaw = dates.sorted().joined(separator: ",")
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        return f
    }()

    static func dateKey(for date: Date) -> String {
        isoFormatter.string(from: Calendar.current.startOfDay(for: date))
    }

    // MARK: - Init

    init(
        name: String,
        note: String? = nil,
        amount: Double,
        currencyCode: String,
        transactionType: String = "expense",
        account: Account? = nil,
        subcategory: Subcategory? = nil,
        tags: [Tag] = [],
        needOverride: String? = nil,
        isRecurring: Bool = true,
        recurrenceType: String = "monthly",
        recurrenceInterval: Int = 1,
        nextDueDate: Date,
        dayOfMonth: Int? = nil,
        selectedWeekdays: String? = nil,
        yearlyMonth: Int? = nil,
        yearlyDay: Int? = nil,
        endDate: Date? = nil,
        paymentCategory: String = "recurring",
        notifyOnDueDate: Bool = true,
        notifyDaysBefore: Int = 3,
        isActive: Bool = true,
        isVariableAmount: Bool = false
    ) {
        self.name = name
        self.note = note
        self.amount = amount
        self.currencyCode = currencyCode
        self.isVariableAmount = isVariableAmount
        self.transactionType = transactionType
        self.account = account
        self.subcategory = subcategory
        self.tags = tags
        self.tagIDs = CSVMirrorCodec.encode(tags.map(\.id))
        self.needOverride = needOverride
        self.isRecurring = isRecurring
        self.recurrenceType = recurrenceType
        self.recurrenceInterval = recurrenceInterval
        self.nextDueDate = nextDueDate
        self.dayOfMonth = dayOfMonth
        self.selectedWeekdays = selectedWeekdays
        self.yearlyMonth = yearlyMonth
        self.yearlyDay = yearlyDay
        self.endDate = endDate
        self.paymentCategory = paymentCategory
        self.notifyOnDueDate = notifyOnDueDate
        self.notifyDaysBefore = notifyDaysBefore
        self.isActive = isActive
        self.createdAt = Date.now
        self.lastNotifiedDate = nil
    }

    // MARK: - Computed Properties

    /// Transaction type as enum
    var type: TransactionType {
        TransactionType(rawValue: transactionType) ?? .expense
    }

    /// Effective need (override or subcategory's need)
    var effectiveNeed: SubcategoryNeed? {
        if let override = needOverride {
            return SubcategoryNeed(rawValue: override)
        }
        return subcategory?.need
    }

    /// True si este pago planificado genera un gasto de grupo (no una TX personal).
    var isGroupPayment: Bool { groupZoneID != nil }

}
