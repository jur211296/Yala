//
//  TransactionsExportModels.swift
//  Yala
//
//  Modelos y helpers para filtros y columnas de exportación de transacciones.
//
//  IMPORTANTE:
//  - Estos tipos son reutilizados por el servicio de exportación y el wizard de UI.
//  - No implementar aquí lógica de acceso a SwiftData ni generación de CSV.
//

import Foundation
import SwiftData

// MARK: - Filtro por monto

/// Representa la condición de filtro por monto utilizada en los filtros de exportación.
/// Se diseña como enum con valores asociados para evitar estados incoherentes.
///
/// Casos:
/// - any:     no se filtra por monto.
/// - greater: solo montos estrictamente mayores al valor indicado.
/// - less:    solo montos estrictamente menores al valor indicado.
/// - between: solo montos dentro del rango [min, max] (inclusive).
enum AmountFilterCondition: Hashable {
    case any
    case greaterThan(Decimal)
    case lessThan(Decimal)
    case between(min: Decimal, max: Decimal)

    /// Helper para validar si un monto concreto cumple la condición.
    /// - Parameter amount: monto a evaluar.
    /// - Returns: `true` si el monto cumple la condición, `false` en caso contrario.
    func matches(_ amount: Decimal) -> Bool {
        switch self {
        case .any:
            return true
        case .greaterThan(let value):
            return amount > value
        case .lessThan(let value):
            return amount < value
        case .between(let min, let max):
            // Por diseño, asumimos que min <= max se valida desde la UI.
            return amount >= min && amount <= max
        }
    }

    /// La regla del filtro de monto en toda la app: el importe SIN signo, en la moneda del registro. Un gasto de 150 es
    /// «mayor que 100» igual que un ingreso de 150. La usan Registros, Estadísticas e Informe (`FilterService`), las
    /// tartas y tops del Panel y Exportar; hasta el 2026-10-28 las dos últimas comparaban con signo y «Mayor a 100» dejaba
    /// fuera todos los gastos (tickets `panel-pies-amount-filter-uses-signed-amount`,
    /// `export-wizard-amount-filter-in-hidden-currency`). Un consumidor nuevo del monto pasa por aquí.
    func matches(signedAmount: Double) -> Bool {
        matches(abs(Decimal(signedAmount)))
    }

    /// Indica si la condición aplica algún filtro real (distinto de "cualquiera").
    var isActive: Bool {
        switch self {
        case .any:
            return false
        case .greaterThan, .lessThan, .between:
            return true
        }
    }

    /// Display text for filter chip (e.g., ">100", "<50", "100-500")
    var displayText: String {
        switch self {
        case .any:
            return ""
        case .greaterThan(let value):
            return ">\(value)"
        case .lessThan(let value):
            return "<\(value)"
        case .between(let min, let max):
            return "\(min)-\(max)"
        }
    }
}

// MARK: - Columnas de exportación

/// Columnas disponibles para exportar en el CSV.
/// El orden de este enum se utiliza como orden base del encabezado.
enum ExportColumn: String, CaseIterable, Hashable, Identifiable {
    case date
    case amount
    case currency
    case account
    /// La tarjeta con varias divisas de la cuenta (entrega 4). Solo se ofrece si hay alguna tarjeta con líneas.
    case card
    case category
    case subcategory
    case tags
    case note
    case splitTotal
    case splitPortion
    /// La ida y vuelta exacta (H18, 2026-11-12): al final, para que las de siempre no cambien de posición.
    case time
    /// Escribe DOS columnas, `exchange_rate` y `rate_currency`: una tasa sin su moneda de destino no se puede aplicar.
    case exchangeRate
    case need
    /// Qué es cada fila (gasto, ingreso, transferencia, ajuste, saldo inicial) y la pareja de cada transferencia (H8,
    /// 2026-11-23): al final, detrás de `need`, para que un archivo de antes siga entrando igual.
    case kind
    case transferID
    /// La unión de un gasto con sus devoluciones: el mismo texto en todas sus filas (YAL-928). Al final, como las de arriba.
    case refundID

    var id: String { rawValue }

    /// Etiqueta de encabezado que se usará en el CSV.
    /// Debe ser compatible con la plantilla de importación en los campos comunes.
    var csvHeaderTitle: String {
        switch self {
        case .date: return "date"
        case .amount: return "amount"
        case .currency: return "currency"
        case .account: return "account"
        case .card: return "card"
        case .category: return "category"
        case .subcategory: return "subcategory"
        case .tags: return "tags"
        case .note: return "note"
        case .splitTotal: return "split_total"
        case .splitPortion: return "split_portion"
        case .time: return "time"
        case .exchangeRate: return "exchange_rate"
        case .need: return "need"
        case .kind: return "kind"
        case .transferID: return "transfer_id"
        case .refundID: return "refund_id"
        }
    }

    /// Nombre legible para la UI del wizard.
    var displayName: String {
        switch self {
        case .date: return L10n.Export.columnDate
        case .amount: return L10n.Export.columnAmount
        case .currency: return L10n.Export.columnCurrency
        case .account: return L10n.Export.columnAccount
        case .card: return L10n.Export.columnCard
        case .category: return L10n.Export.columnCategory
        case .subcategory: return L10n.Export.columnSubcategory
        case .tags: return L10n.Export.columnTags
        case .note: return L10n.Export.columnNote
        case .splitTotal: return L10n.Export.columnSplitTotal
        case .splitPortion: return L10n.Export.columnSplitPortion
        case .time: return L10n.Export.columnTime
        case .exchangeRate: return L10n.Export.columnExchangeRate
        case .need: return L10n.Export.columnNeed
        case .kind: return L10n.ExportarImportarIdaVuelta.columnKind
        case .transferID: return L10n.ExportarImportarIdaVuelta.columnTransferID
        case .refundID: return DevolucionesEEdicionText.columna
        }
    }

    /// Descripción opcional de la columna para mostrar en la UI.
    var description: String {
        switch self {
        case .date: return L10n.Export.columnDateDesc
        case .amount: return L10n.Export.columnAmountDesc
        case .currency: return L10n.Export.columnCurrencyDesc
        case .account: return L10n.Export.columnAccountDesc
        case .card: return L10n.Export.columnCardDesc
        case .category: return L10n.Export.columnCategoryDesc
        case .subcategory: return L10n.Export.columnSubcategoryDesc
        case .tags: return L10n.Export.columnTagsDesc
        case .note: return L10n.Export.columnNoteDesc
        case .splitTotal: return L10n.Export.columnSplitTotalDesc
        case .splitPortion: return L10n.Export.columnSplitPortionDesc
        case .time: return L10n.Export.columnTimeDesc
        case .exchangeRate: return L10n.Export.columnExchangeRateDesc
        case .need: return L10n.Export.columnNeedDesc
        case .kind: return L10n.ExportarImportarIdaVuelta.columnKindDesc
        case .transferID: return L10n.ExportarImportarIdaVuelta.columnTransferIDDesc
        case .refundID: return DevolucionesEEdicionText.columnaDetalle
        }
    }

    /// Las columnas que escribe en el archivo: una, salvo la tasa, que va con la moneda a la que es.
    var fileHeaderTitles: [String] {
        self == .exchangeRate ? [csvHeaderTitle, "rate_currency"] : [csvHeaderTitle]
    }
}

/// Estructura que representa el conjunto de columnas activas para la exportación.
/// Internamente usa un `Set<ExportColumn>` para facilitar toggles desde la UI.
struct ExportColumns: Equatable {

    /// Conjunto de columnas activas.
    private(set) var activeColumns: Set<ExportColumn>

    /// Orden base para construir el encabezado del CSV.
    static let defaultOrder: [ExportColumn] = ExportColumn.allCases

    /// Estado por defecto: todas las columnas activas menos la de tarjeta, que solo existe para quien tiene una tarjeta
    /// con varias divisas: el asistente la enciende al ver una (`ExportColumnsStepView`). Sin tarjetas, el fichero es el
    /// de siempre, también en la copia de «exportar todo» del cierre de sesión.
    static var `default`: ExportColumns {
        ExportColumns(activeColumns: Set(ExportColumn.allCases).subtracting([.card]))
    }

    /// Las columnas que el asistente ofrece, en su orden: sin tarjetas, la de tarjeta no sale.
    static func offeredOrder(hasAccountCards: Bool) -> [ExportColumn] {
        hasAccountCards ? defaultOrder : defaultOrder.filter { $0 != .card }
    }

    /// Inicializador principal.
    /// - Parameter activeColumns: conjunto de columnas activas.
    init(activeColumns: Set<ExportColumn>) {
        self.activeColumns = activeColumns
    }

    /// Lista de columnas activas ordenadas según `defaultOrder`.
    var orderedActiveColumns: [ExportColumn] {
        ExportColumns.defaultOrder.filter { activeColumns.contains($0) }
    }

    /// Lista de títulos de encabezado para las columnas activas,
    /// en el orden adecuado para el CSV.
    var csvHeaderTitles: [String] {
        orderedActiveColumns.flatMap(\.fileHeaderTitles)
    }

    /// Indica si al menos una columna sigue activa.
    var hasAtLeastOneActiveColumn: Bool {
        !activeColumns.isEmpty
    }

    /// Activa una columna concreta.
    mutating func activate(_ column: ExportColumn) {
        activeColumns.insert(column)
    }

    /// Desactiva una columna concreta.
    mutating func deactivate(_ column: ExportColumn) {
        activeColumns.remove(column)
    }

    /// La columna como interruptor (`$columns[isActive: .date]`), para un `Toggle` sin `Binding(get:set:)`.
    subscript(isActive column: ExportColumn) -> Bool {
        get { activeColumns.contains(column) }
        set { set(column, isActive: newValue) }
    }

    /// Cambia el estado (on/off) de una columna.
    mutating func set(_ column: ExportColumn, isActive: Bool) {
        if isActive {
            activate(column)
        } else {
            deactivate(column)
        }
    }
}

// MARK: - Filtros de exportación

/// Modelo principal que representa todos los filtros aplicables a la exportación
/// de transacciones. Construido por la UI del wizard y consumido por el servicio de exportación.
struct ExportFilters: Equatable {

    // MARK: Cuentas / categorías / etiquetas / monedas

    /// Cuentas seleccionadas. Si el array está vacío, se entiende "todas las cuentas".
    ///
    /// Se utilizan referencias directas a `Account` para simplificar la integración
    /// con SwiftData. Otra opción en el futuro sería almacenar IDs persistentes.
    var selectedAccounts: [Account]

    /// Categorías seleccionadas. No es obligatorio que se usen siempre,
    /// porque el filtro principal suele operar a nivel de subcategorías.
    var selectedCategories: [Category]

    /// Subcategorías seleccionadas. Si está vacío, se asume "todas las subcategorías".
    var selectedSubcategories: [Subcategory]

    /// Nombres de etiquetas seleccionadas. Cuando exista el modelo de etiquetas,
    /// se podrá mapear a entidades concretas.
    var selectedTagNames: [String]

    /// Monedas seleccionadas (PEN, USD, EUR). Si está vacío, se asume "todas".
    var selectedCurrencies: [CurrencyCode]

    // MARK: Monto

    /// Condición de filtro por monto.
    var amountCondition: AmountFilterCondition

    // MARK: Periodo y fechas

    /// Fecha de inicio del periodo de exportación.
    var dateFrom: Date

    /// Fecha de fin del periodo de exportación.
    var dateTo: Date

    // MARK: Modo

    /// When true, selected entity filters act as exclusion (hide matching items)
    var isExcludeMode: Bool = false

    // MARK: Nota

    /// Texto a buscar dentro de la nota de la transacción.
    /// Si es `nil` o cadena vacía, no se filtra por nota.
    var noteContains: String?

    // MARK: Necesidad

    /// Necesidades del gasto elegidas (L20-2, 2026-10-19). Vacío = todas. Hasta entonces el asistente pintaba sus fichas
    /// y no las pasaba aquí: el filtro no recortaba nada. Con «Ocultar», las elegidas se quitan, como el resto.
    var selectedNeeds: [SubcategoryNeed] = []

    // MARK: Estado por defecto

    /// Estado por defecto recomendado para iniciar el flujo:
    /// - Sin filtros específicos de cuenta/categoría/subcategoría/etiquetas/monedas.
    /// - Sin filtro de monto.
    /// - Periodo "Últimos 30 días".
    /// - Sin filtro de nota.
    static var `default`: ExportFilters {
        let defaultInterval = DetailPeriod.last30Days.dateInterval()
        return ExportFilters(
            selectedAccounts: [],
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTagNames: [],
            selectedCurrencies: [],  // vacío = todas las monedas
            amountCondition: .any,
            dateFrom: defaultInterval.start,
            dateTo: defaultInterval.end,
            noteContains: nil
        )
    }

    /// **Todos los movimientos, sin filtros ni límite de fechas**: la exportación que ofrece el aviso de cerrar sesión en la
    /// nube con un teléfono sin App Attest, antes de perder los cambios que no suben (decisión de Jürgen del 2026-09-15,
    /// ticket `cloud-phone-without-app-attest-cannot-sign-out-with-personal-changes`).
    ///
    /// **No usa `DetailPeriod.allTime`**, que son diez años hacia atrás hasta el final de hoy: dejaría fuera lo más antiguo y
    /// cualquier movimiento con fecha futura, y aquí la promesa es «todos». Tampoco pasa por el asistente ni por sus límites
    /// de plan: es la copia que la persona se lleva antes de perder datos.
    static var allTransactions: ExportFilters {
        ExportFilters(
            selectedAccounts: [],
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTagNames: [],
            selectedCurrencies: [],
            amountCondition: .any,
            dateFrom: .distantPast,
            dateTo: .distantFuture,
            noteContains: nil
        )
    }

    // MARK: Helpers de periodo

    /// Devuelve el `DateInterval` efectivo a aplicar al filtrar transacciones, y el que enseña el resumen.
    ///
    /// Los períodos en curso («Últimos 30 días», «Este mes», «Todo el tiempo»…) cierran en el INICIO de mañana, y un
    /// `DateInterval` es cerrado en los dos extremos: sin el segundo de menos, un registro fechado mañana a medianoche
    /// (lo que guarda `DatePicker` con solo la fecha) entraba en la exportación y el resumen decía que el período
    /// terminaba mañana. Solo se resta si el fin es una medianoche: «Mes pasado» y el personalizado ya cierran en
    /// 23:59:59, y `allTransactions` en `.distantFuture`, y ninguno pierde un instante real.
    func effectiveDateInterval(calendar: Calendar = .current) -> DateInterval {
        guard dateTo != .distantFuture, dateTo > dateFrom, calendar.startOfDay(for: dateTo) == dateTo else {
            return DateInterval(start: dateFrom, end: dateTo)
        }
        return DateInterval(start: dateFrom, end: dateTo.addingTimeInterval(-1))
    }
}
