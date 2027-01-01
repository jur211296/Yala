//
//  PivotTableCalculator.swift
//  Yala
//
//  Recursive grouping calculator for the financial report pivot table.
//

import Foundation
import SwiftData

struct PivotTableCalculator {

    // MARK: - Public API

    /// Build the pivot tree from transactions and a grouping hierarchy
    /// - Parameters:
    ///   - currentTransactions: Transactions in the current period
    ///   - previousTransactions: Transactions in the previous period (for comparison)
    ///   - hierarchy: Ordered grouping dimensions
    ///   - preferredCurrency: User's preferred currency code
    ///   - accountGrouping: con `.byCard`, la dimensión de cuenta junta cada tarjeta con varias divisas en una fila,
    ///     convertida a `preferredCurrency` (entrega 4). Con `.byLine`, cada línea sale como su cuenta, como antes.
    ///   - cards: a qué tarjeta pertenece cada cuenta (`AccountCardIndex`). Vacío = ninguna cuenta tiene líneas.
    ///   - sortsByChange: con un período con el que comparar, dentro de «Ingresos» y «Gastos» las filas van por lo que
    ///     cambiaron en dinero, de más a menos (decisión 32 de 2.3, opción B: un «+205 %» sobre S/ 76 no tapa los S/ 143
    ///     de Hogar). Sin comparación, por monto como siempre.
    ///   - inheritedIsIncome: el lado de la fila de arriba. Etiqueta, moneda y necesidad no separan ingresos de gastos, así
    ///     que lo heredan (como `construirArbol` de la web): bajo «Ingresos», un sueldo con etiqueta es un ingreso.
    /// - Returns: Root-level pivot nodes
    static func buildTree(
        currentTransactions: [TransactionItem],
        previousTransactions: [TransactionItem],
        hierarchy: [ReportGroupingDimension],
        preferredCurrency: String,
        allTags: [Tag],
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared,
        accountGrouping: AccountCardGrouping = .byLine,
        cards: AccountCardIndex = .empty,
        sortsByChange: Bool = false,
        inheritedIsIncome: Bool = false
    ) -> [PivotNode] {
        guard !hierarchy.isEmpty else { return [] }

        let dimension = hierarchy[0]
        let remaining = Array(hierarchy.dropFirst())

        // Income-aware: suprime las patas de préstamo derivadas del bridge (ingreso fantasma)
        // antes de agrupar — evita nodos vacíos; la pata real se netea a `-myShare` en la
        // acumulación vía los accessors del adjustment.
        let currentInput = currentTransactions.filter { !adjustment.isSuppressed($0) }
        let previousInput = previousTransactions.filter { !adjustment.isSuppressed($0) }

        let cardsForGrouping = accountGrouping == .byCard ? cards : .empty
        let currentGroups = group(transactions: currentInput, by: dimension, allTags: allTags, cards: cardsForGrouping,
            inheritedIsIncome: inheritedIsIncome)
        let previousGroups = group(transactions: previousInput, by: dimension, allTags: allTags, cards: cardsForGrouping,
            inheritedIsIncome: inheritedIsIncome)

        // Collect all keys from both periods
        let allKeys = Set(currentGroups.keys).union(previousGroups.keys)

        var nodes: [PivotNode] = allKeys.map { key in
            let currentTxns = currentGroups[key] ?? []
            let previousTxns = previousGroups[key] ?? []

            // When grouped by currency or account, sum in original currency; otherwise preferred.
            // Los montos pasan por el adjustment (pata real Caso A neteada a `-myShare`). El
            // preferido se resuelve con `CashFlowCalculator.resolvedAmount`: una fila guardada en
            // otra divisa principal se reconvierte en vez de sumarse en su escala.
            //
            // Una tarjeta con varias divisas («Por tarjeta», entrega 4) es la excepción de la cuenta: sus líneas están en
            // divisas distintas y sumarlas en nativo mezclaría soles con dólares, así que se resuelve en la preferida y
            // la fila lleva «≈» si algún movimiento se convirtió.
            // Solo si de verdad mezcla divisas: bajo un nodo de divisa (Divisa › Cuenta), o con todos sus movimientos en una,
            // la tarjeta suma en esa divisa como cualquier cuenta, sin «≈» (review del 2026-10-18).
            let rowCurrencies = Set((currentTxns + previousTxns).map { normalizeCurrencyCode($0.currencyCode) })
            let convertsCard = key.isAccountCard && rowCurrencies.count > 1
            let useOriginalAmount = dimension == .divisa || (dimension == .cuenta && !convertsCard)
            // Cada importe con la parte que salió de una tasa dudosa (en nativo, solo la de una devolución en otra moneda).
            let resolvedOf: (TransactionItem) -> (value: Double, approximateMagnitude: Double) = { tx in
                useOriginalAmount
                    ? (adjustment.amount(tx), adjustment.approximateNativeMagnitude(tx))
                    : CashFlowCalculator.resolvedAmount(
                        tx, currencyCode: preferredCurrency, adjustment: adjustment, converter: converter
                    )
            }
            // La fila es una suma con signo (un reembolso resta en su categoría), así que el denominador de la marca es
            // el número que se pinta, como el neto (`ApproximateMarkThreshold`). Ticket `financial-report-amounts-unmarked`.
            let sum: ([TransactionItem]) -> (value: Double, isApproximate: Bool) = { txns in
                var value = 0.0
                var approximate = 0.0
                for tx in txns {
                    let resolved = resolvedOf(tx)
                    value += resolved.value
                    approximate += resolved.approximateMagnitude
                }
                return (value, ApproximateMarkThreshold.marks(approximate: approximate, total: value))
            }

            let current = sum(currentTxns)
            let previous = sum(previousTxns)
            let currentAmount = current.value
            let previousAmountValue = previous.value

            let previousAmount: Double? = previousTxns.isEmpty ? nil : previousAmountValue
            let variation = PreviousPeriodHelper.calculateVariation(
                currentAmount: abs(currentAmount),
                previousAmount: abs(previousAmount ?? 0)
            )

            // Currency code for the node
            let nodeCurrency: String?
            if dimension == .divisa {
                nodeCurrency = key.label  // The currency code IS the group label
            } else if dimension == .cuenta && convertsCard {
                nodeCurrency = preferredCurrency
            } else if dimension == .cuenta {
                nodeCurrency = currentTxns.first?.currencyCode ?? previousTxns.first?.currencyCode
            } else {
                nodeCurrency = nil
            }

            // Recurse for children
            let children: [PivotNode]
            if remaining.isEmpty {
                children = []
            } else {
                children = buildTree(
                    currentTransactions: currentTxns,
                    previousTransactions: previousTxns,
                    hierarchy: remaining,
                    preferredCurrency: preferredCurrency,
                    allTags: allTags,
                    adjustment: adjustment,
                    converter: converter,
                    accountGrouping: accountGrouping,
                    cards: cards,
                    sortsByChange: sortsByChange,
                    inheritedIsIncome: key.isIncome
                )
            }

            return PivotNode(
                label: key.label,
                iconName: key.iconName,
                colorHex: key.colorHex,
                amount: currentAmount,
                previousAmount: previousAmount,
                variation: variation,
                currencyCode: nodeCurrency,
                children: children,
                isIncome: key.isIncome,
                dimension: dimension,
                // Dos marcas que se suman: la tarjeta con varias divisas lleva «≈» si algo se convirtió (review del
                // 2026-10-18), y cualquier fila en la divisa preferida, si la parte de tasa dudosa pesa.
                isApproximate: (convertsCard
                    && AccountCardReportLogic.convertsAny(currentTxns.map(\.currencyCode), to: preferredCurrency))
                    || current.isApproximate,
                previousIsApproximate: (convertsCard
                    && AccountCardReportLogic.convertsAny(previousTxns.map(\.currencyCode), to: preferredCurrency))
                    || (!previousTxns.isEmpty && previous.isApproximate)
            )
        }

        // Sort: income first, then expense; within each, by change (when comparing) or by absolute amount descending.
        // La fila de «Ingresos y gastos» no entra en el orden por cambio: Ingresos va siempre arriba.
        let byChange = sortsByChange && dimension != .tipo
        nodes.sort { a, b in
            if a.isIncome != b.isIncome { return a.isIncome }
            if byChange {
                let changeA = shownChange(of: a), changeB = shownChange(of: b)
                if changeA != changeB { return changeA > changeB }
            }
            if abs(a.amount) != abs(b.amount) { return abs(a.amount) > abs(b.amount) }
            return a.label < b.label
        }

        return nodes
    }

    /// Lo que cambió una fila en dinero, como se lee en la tabla: un gasto más alto es un cambio positivo (la tabla lo
    /// pinta sin signo, ya está bajo «Gastos»). Sin nada antes, todo lo de ahora es cambio.
    static func shownChange(of node: PivotNode) -> Double {
        let shown: (Double) -> Double = { node.isIncome ? $0 : -$0 }
        return shown(node.amount) - shown(node.previousAmount ?? 0)
    }

    /// Calculate net flow from root nodes
    static func calculateNetFlow(
        currentNodes: [PivotNode],
        previousNodes: [PivotNode]? = nil
    ) -> (current: Double, previous: Double?, variation: Double?) {
        let currentNet = currentNodes.reduce(0) { $0 + $1.amount }
        let previousNet = previousNodes?.reduce(0) { $0 + ($1.amount) }
        let variation: Double?
        if let prev = previousNet {
            variation = PreviousPeriodHelper.calculateVariation(
                currentAmount: currentNet,
                previousAmount: prev
            )
        } else {
            variation = nil
        }
        return (currentNet, previousNet, variation)
    }

    /// Flatten a tree of pivot nodes into rows with indentation levels
    static func flatten(nodes: [PivotNode], level: Int = 0) -> [PivotFlatRow] {
        var rows: [PivotFlatRow] = []
        for node in nodes {
            rows.append(PivotFlatRow(id: node.id, node: node, level: level))
            if !node.children.isEmpty {
                rows.append(contentsOf: flatten(nodes: node.children, level: level + 1))
            }
        }
        return rows
    }

    // MARK: - Grouping Logic

    /// Key for grouping transactions
    struct GroupKey: Hashable {
        let label: String
        let iconName: String?
        let colorHex: String?
        let isIncome: Bool
        /// La categoría, subcategoría, etiqueta o cuenta de la fila. Dos que se llamen igual son dos filas, como en la web: sin
        /// esto, dos cuentas «Ahorros» con el mismo ícono y color salían sumadas en una (EST-51).
        var entity: AnyHashable?
        /// La fila es una tarjeta con varias divisas entera («Por tarjeta»): se suma en la divisa preferida.
        var isAccountCard: Bool = false
    }

    /// Group transactions by a given dimension.
    /// `allTags`: required Tag catalog for CSV mirror resolution (case `.etiqueta`).
    /// `cards`: con alguna tarjeta, la cuenta de cada movimiento se cambia por su tarjeta (case `.cuenta`).
    static func group(
        transactions: [TransactionItem],
        by dimension: ReportGroupingDimension,
        allTags: [Tag],
        cards: AccountCardIndex = .empty,
        inheritedIsIncome: Bool = false
    ) -> [GroupKey: [TransactionItem]] {
        var groups: [GroupKey: [TransactionItem]] = [:]
        let tagsByID = Tag.byIDLookup(allTags)

        for tx in transactions {
            let keys = groupKeys(
                for: tx, dimension: dimension, tagsByID: tagsByID, cards: cards, inheritedIsIncome: inheritedIsIncome)
            for key in keys {
                groups[key, default: []].append(tx)
            }
        }

        return groups
    }

    /// Get group key(s) for a transaction. Tags return multiple keys (fan-out).
    private static func groupKeys(
        for tx: TransactionItem,
        dimension: ReportGroupingDimension,
        tagsByID: [UUID: Tag],
        cards: AccountCardIndex,
        inheritedIsIncome: Bool
    ) -> [GroupKey] {
        // Ingreso o gasto con la regla de toda la app, en TODAS las dimensiones (`TransactionClassificationLogic`). Hasta
        // el 2026-10-23 «Tipo» caía al signo con `> 0` y «Categoría», «Subcategoría» y «Cuenta» daban por gasto lo que no
        // tuviera categoría: cambiar de dimensión movía un movimiento sin categoría de lado en el mismo informe.
        let isIncome = TransactionClassificationLogic.isIncome(tx)
        switch dimension {
        case .tipo:
            let label = isIncome ? L10n.Report.income : L10n.Report.expense
            let icon = isIncome ? TrendType.income.iconName : TrendType.expense.iconName
            let color: String? = nil  // View layer decides color based on isIncome
            return [GroupKey(label: label, iconName: icon, colorHex: color, isIncome: isIncome)]

        case .categoria:
            let label = tx.category?.name ?? L10n.Report.uncategorized
            let icon = tx.category?.iconName
            let color = tx.category?.colorHex
            return [GroupKey(
                label: label, iconName: icon, colorHex: color, isIncome: isIncome, entity: tx.category?.persistentModelID)]

        case .subcategoria:
            let label = tx.subcategory?.name ?? L10n.Report.noSubcategory
            let icon = tx.subcategory?.iconName
            let color = tx.subcategory?.colorHex ?? tx.category?.colorHex
            return [GroupKey(
                label: label, iconName: icon, colorHex: color, isIncome: isIncome, entity: tx.subcategory?.persistentModelID)]

        case .etiqueta:
            // CSV-mirror SSOT: resuelve UUIDs via `tagsByID` (catalog del caller).
            let txTagUUIDs = tx.resolvedTagIDs(scheduleBackfill: true) ?? []
            let resolvedTags = txTagUUIDs.compactMap { tagsByID[$0] }
            if resolvedTags.isEmpty {
                return [GroupKey(label: L10n.Report.noTag, iconName: "tag.slash", colorHex: nil, isIncome: inheritedIsIncome)]
            }
            return resolvedTags.map { tag in
                GroupKey(
                    label: tag.name,
                    iconName: tag.iconName,
                    colorHex: tag.colorHex,
                    isIncome: inheritedIsIncome,
                    entity: tag.persistentModelID
                )
            }

        case .cuenta:
            if let card = cards.card(of: tx.account) {
                return [GroupKey(
                    label: card.name, iconName: card.iconName, colorHex: card.colorHex,
                    isIncome: isIncome, entity: card.persistentModelID, isAccountCard: true)]
            }
            let label = tx.account?.name ?? L10n.Report.noAccount
            let icon = tx.account?.iconName
            let color = tx.account?.colorHex
            return [GroupKey(
                label: label, iconName: icon, colorHex: color, isIncome: isIncome, entity: tx.account?.persistentModelID)]

        case .divisa:
            let currency = tx.currencyCode
            return [GroupKey(label: currency, iconName: "coloncurrencysign.circle", colorHex: nil, isIncome: inheritedIsIncome)]

        case .naturaleza:
            let need = tx.effectiveNeed
            return [GroupKey(label: need.displayName, iconName: "leaf", colorHex: nil, isIncome: inheritedIsIncome)]
        }
    }
}
