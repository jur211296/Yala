//
//  SankeyFlowCalculator.swift
//  Yala
//
//  Builds a 4-column Sankey flow from a pre-filtered set of transactions:
//    col 0 (income subcategories) → col 1 (Gastos + optional Disponible)
//                                 → col 2 (expense categories)
//                                 → col 3 (expense subcategories)
//  Pure function, no side effects.
//

import Foundation
import SwiftData

struct SankeyFlowCalculator {

    private static let otherColor = "#8E8E93"
    private static let expensePoolColor = "#FF0080"     // hotPink
    private static let availableColor = "#6063F1"       // electricIndigo (paridad: BrandAccentContrastTests)
    private static let plannedColor = "#A78BFA"         // violet (between hotPink and indigo)
    private static let plannedRecurringColor = "#A78BFA"
    private static let plannedSubscriptionColor = "#C084FC"  // lighter purple
    private static let deficitColor = "#9CA3AF"         // neutral gray for "Otros fondos"

    private static var expensesLabel: String { L10n.Statistics.Sankey.expenses }
    /// El sobrante (lo que entró menos lo que salió y lo planificado): «Diferencia» (decisión de Jürgen del 20-nov-2026).
    /// Hasta entonces «Te queda / Te quedó» (y antes, «Disponible»): un tercer número que parecía dinero que tienes y no
    /// lo es. El dinero que tienes es «Tu dinero hoy», en el hero. Igual en un período en curso y en uno cerrado.
    static func leftoverLabel(periodIsClosed: Bool) -> String {
        HeroEstadisticasText.difference
    }
    private static var otrosLabel: String { L10n.Statistics.Sankey.others }
    private static var plannedLabel: String { L10n.Statistics.Sankey.planned }
    private static var plannedRecurringLabel: String { L10n.Statistics.Sankey.plannedRecurring }
    private static var plannedSubscriptionLabel: String { L10n.Statistics.Sankey.plannedSubscription }
    private static var otherFundsLabel: String { L10n.Statistics.Sankey.otherFunds }
    private static var uncategorizedLabel: String { L10n.Report.uncategorized }
    private static let uncategorizedColor = AppConstants.uncategorizedColorHex
    static let incomeUncategorizedID = "inc_uncategorized"
    static let expenseUncategorizedID = "exp_uncategorized"

    // MARK: - Public API

    /// Builds the Sankey data structure for a given interval.
    ///
    /// Guards (independent of caller-side filtering):
    /// - `tx.balanceAdjustmentType == nil`
    /// - `interval.contains(tx.date)` — protects metrics that bypass the period filter (e.g. `.balance`).
    ///
    /// One O(N) pass over `transactions`. Cada importe se resuelve en `currencyCode` con la regla
    /// única `CashFlowCalculator.resolvedAmount`: el monto guardado si se guardó en esa divisa, y
    /// reconvertido desde el nativo si se guardó en otra divisa principal. Antes del 2026-10-10 se
    /// sumaba el guardado sin mirar su divisa y el flujo mezclaba escalas
    /// (`stats-aggregators-sum-stored-amounts-from-other-preferred-currencies`).
    ///
    /// `expensesOnly` («Solo gastos», lote B de la auditoría del 2026-12): el flujo empieza en «Gastos». Sin columna de
    /// ingresos, sin «Otros fondos» que cubra la diferencia y sin el sobrante («Diferencia»/«Disponible»): en ese modo
    /// no se registran ingresos y cualquiera de esos nodos hablaría de dinero que la persona no lleva en Yala.
    static func compute(
        transactions: [TransactionItem],
        interval: DateInterval,
        currencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared,
        maxPerColumn: Int = 12,
        plannedPending: [PlannedOccurrence] = [],
        plannedSplit: PlannedSplit = .unified,
        propagatePlannedToCategories: Bool = false,
        adjustment: GroupBridgeStatsAdjustment = .none,
        periodIsClosed: Bool = false,
        expensesOnly: Bool = false
    ) -> SankeyData {

        // Income aggregations — by subcategory, plus orphan-per-parent-category for tx without subcat.
        var incomeBySubcat: [PersistentIdentifier: Double] = [:]
        var incomeOrphanByCat: [PersistentIdentifier: Double] = [:]
        var incomeSubcatMap: [PersistentIdentifier: Subcategory] = [:]
        var incomeCatMap: [PersistentIdentifier: Category] = [:]

        // Expense aggregations — by category and by subcategory.
        var expenseByCat: [PersistentIdentifier: Double] = [:]
        var expenseBySubcat: [PersistentIdentifier: Double] = [:]
        var expenseCatMap: [PersistentIdentifier: Category] = [:]
        var expenseSubcatMap: [PersistentIdentifier: Subcategory] = [:]
        var expenseSubcatToCat: [PersistentIdentifier: PersistentIdentifier] = [:]

        // Sin categoría: un nodo «Sin categoría» en la columna de su lado, que dice el signo (la regla de los totales).
        // Hasta el 2026-10-23 se quedaba fuera y el flujo sumaba menos que el período (decisión A de Jürgen).
        var incomeUncategorized = 0.0
        var expenseUncategorized = 0.0
        // Magnitud de lo convertido con una tasa dudosa en el lado del gasto: la marca «≈» de su total.
        var expenseApproximate = 0.0

        for tx in transactions {
            guard tx.balanceAdjustmentType == nil else { continue }
            guard interval.contains(tx.date) else { continue }
            // Excluir patas de préstamo derivadas del bridge (préstamo a grupos).
            guard !adjustment.isSuppressed(tx) else { continue }

            // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto); `resolvedAmount`
            // lo lleva a `currencyCode` aunque la fila se guardara en otra divisa principal.
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            guard resolved.value != 0 else { continue }
            // Con signo, hacia su lado, como la lista de categorías: una devolución resta (decisión de Jürgen del
            // 29-dic-2026; hasta entonces el flujo sumaba importes sin signo y la devolución engordaba su categoría).
            let amount = TransactionClassificationLogic.isIncome(tx) ? resolved.value : 0 - resolved.value

            // «Solo gastos»: un ingreso no entra en el flujo, con categoría o sin ella (la regla de `isIncome`).
            if expensesOnly, TransactionClassificationLogic.isIncome(tx) { continue }

            guard let category = tx.category else {
                if TransactionClassificationLogic.isIncome(tx) {
                    incomeUncategorized += amount
                } else {
                    expenseUncategorized += amount
                    expenseApproximate += resolved.approximateMagnitude
                }
                continue
            }

            let catID = category.persistentModelID

            if category.isIncome {
                incomeCatMap[catID] = category
                if let subcategory = tx.subcategory {
                    let subID = subcategory.persistentModelID
                    incomeBySubcat[subID, default: 0] += amount
                    incomeSubcatMap[subID] = subcategory
                } else {
                    incomeOrphanByCat[catID, default: 0] += amount
                }
            } else {
                expenseCatMap[catID] = category
                expenseByCat[catID, default: 0] += amount
                expenseApproximate += resolved.approximateMagnitude
                if let subcategory = tx.subcategory {
                    let subID = subcategory.persistentModelID
                    expenseBySubcat[subID, default: 0] += amount
                    expenseSubcatMap[subID] = subcategory
                    expenseSubcatToCat[subID] = catID
                }
            }
        }

        // Lo devuelto de más (cero o negativo) no es un recorrido: no se dibuja ni cuenta en el total del flujo, como en la
        // web (`juntar`, `estadisticas/calculos.ts`). Una subcategoría sin su categoría dibujada, tampoco.
        incomeBySubcat = drawable(incomeBySubcat)
        incomeOrphanByCat = drawable(incomeOrphanByCat)
        expenseByCat = drawable(expenseByCat)
        expenseBySubcat = drawable(expenseBySubcat).filter { subID, _ in
            expenseSubcatToCat[subID].map { expenseByCat[$0] != nil } ?? false
        }

        let totalIncome = incomeBySubcat.values.reduce(0, +)
            + incomeOrphanByCat.values.reduce(0, +)
            + incomeUncategorized
        let totalExpense = expenseByCat.values.reduce(0, +) + expenseUncategorized

        guard totalIncome > 0 || totalExpense > 0 else { return .empty }

        var plannedTotal = 0.0
        var recurringSum = 0.0
        for occ in plannedPending {
            plannedTotal += occ.amount
            if occ.kind == .recurring { recurringSum += occ.amount }
        }

        // No cap: pool reflects real expense, planned reflects real planned.
        // When outflow exceeds income, a virtual "Otros fondos" node in col .income
        // covers the deficit so the Sankey balance stays honest.
        let pool = totalExpense
        let plannedShown = plannedTotal
        let recurringShown = recurringSum
        let subscriptionShown = plannedTotal - recurringSum
        let totalOutflow = totalExpense + plannedTotal
        // «Solo gastos»: sin ingresos no hay sobrante ni déficit que pintar; el flujo empieza en la columna de «Gastos».
        let surplus = expensesOnly ? 0 : max(0, totalIncome - totalOutflow)
        let deficit = expensesOnly ? 0 : max(0, totalOutflow - totalIncome)

        // Build columns.
        let incomeNodes = buildIncomeColumn(
            subcatTotals: incomeBySubcat,
            subcatMap: incomeSubcatMap,
            orphanTotals: incomeOrphanByCat,
            catMap: incomeCatMap,
            uncategorizedTotal: incomeUncategorized,
            maxPerColumn: maxPerColumn
        )

        // Append a virtual "Otros fondos" income-column node when outflow exceeds
        // income — represents savings, prior balance or new debt covering the gap.
        var allIncomeNodes = incomeNodes
        if deficit > 0 {
            allIncomeNodes.append(SankeyNode(
                id: SankeyNodeID.incomeDeficit,
                column: .income,
                name: otherFundsLabel,
                amount: deficit,
                colorHex: deficitColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: false,
                isTappable: false
            ))
        }

        var poolNodes: [SankeyNode] = []
        if pool > 0 {
            poolNodes.append(SankeyNode(
                id: SankeyNodeID.poolExpenses,
                column: .pool,
                name: expensesLabel,
                amount: pool,
                colorHex: expensePoolColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: false,
                isTappable: true
            ))
        }
        switch plannedSplit {
        case .unified:
            appendPlannedNode(&poolNodes, id: SankeyNodeID.poolPlanned, name: plannedLabel, amount: plannedShown, colorHex: plannedColor)
        case .byKind:
            appendPlannedNode(&poolNodes, id: SankeyNodeID.poolPlannedRecurring, name: plannedRecurringLabel, amount: recurringShown, colorHex: plannedRecurringColor)
            appendPlannedNode(&poolNodes, id: SankeyNodeID.poolPlannedSubscription, name: plannedSubscriptionLabel, amount: subscriptionShown, colorHex: plannedSubscriptionColor)
        }
        if surplus > 0 {
            poolNodes.append(SankeyNode(
                id: SankeyNodeID.poolAvailable,
                column: .pool,
                name: leftoverLabel(periodIsClosed: periodIsClosed),
                amount: surplus,
                colorHex: availableColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: false,
                isTappable: false
            ))
        }

        let expenseCategoryNodes = buildCategoryNodes(
            from: expenseByCat,
            categoryMap: expenseCatMap,
            uncategorizedTotal: expenseUncategorized,
            column: .expenseCategory,
            maxPerColumn: maxPerColumn,
            otrosID: "exp_otros",
            isTappable: true
        )

        let expenseSubcategoryNodes = buildSubcategoryNodes(
            from: expenseBySubcat,
            subcategoryMap: expenseSubcatMap,
            subcatToCat: expenseSubcatToCat,
            maxPerColumn: maxPerColumn
        )

        // Build links.
        var links: [SankeyLink] = []

        // col 0 → col 1: waterfall fill instead of a proportional split. Income
        // sources (already sorted by amount desc, with the virtual deficit node
        // appended last) fill pool destinations top-to-bottom — "Gastos", then
        // "Planificados", then "Disponible" — via a two-pointer sweep. Each source
        // feeds as few destinations as possible, so the diagram shows a few thick
        // bands filling from the top down rather than every source fanning a thin
        // sliver into every destination.
        //
        // Balance holds exactly: Σ sources (totalIncome + deficit) == Σ destinations
        // (pool + plannedShown + surplus), so the sweep consumes every node fully.
        appendWaterfallLinks(&links, sources: allIncomeNodes, targets: poolNodes)

        // Categories without expense in the period are NOT promoted from the planned branch:
        // an SP pointing to such a category sees its rama terminate at column 1 (no ghost cat nodes).
        if propagatePlannedToCategories, plannedTotal > 0 {
            var perCatRecurring: [PersistentIdentifier: Double] = [:]
            var perCatSubscription: [PersistentIdentifier: Double] = [:]
            for occ in plannedPending {
                guard let catID = occ.categoryID else { continue }
                if occ.kind == .recurring {
                    perCatRecurring[catID, default: 0] += occ.amount
                } else {
                    perCatSubscription[catID, default: 0] += occ.amount
                }
            }
            let unifiedNode = poolNodes.first { $0.id == SankeyNodeID.poolPlanned }
            let recurringNode = poolNodes.first { $0.id == SankeyNodeID.poolPlannedRecurring }
            let subscriptionNode = poolNodes.first { $0.id == SankeyNodeID.poolPlannedSubscription }

            for cat in expenseCategoryNodes where !cat.isOtros {
                guard let catID = cat.persistentID else { continue }
                let recurringWeight = perCatRecurring[catID] ?? 0
                let subscriptionWeight = perCatSubscription[catID] ?? 0
                switch plannedSplit {
                case .unified:
                    appendPlannedCatLink(&links, from: unifiedNode, to: cat, amount: recurringWeight + subscriptionWeight)
                case .byKind:
                    appendPlannedCatLink(&links, from: recurringNode, to: cat, amount: recurringWeight)
                    appendPlannedCatLink(&links, from: subscriptionNode, to: cat, amount: subscriptionWeight)
                }
            }
        }

        // col 1 → col 2: "Gastos" distributes to expense categories at real amounts.
        // No scaling needed: pool == totalExpense always.
        if let expensesNode = poolNodes.first(where: { $0.id == SankeyNodeID.poolExpenses }) {
            for exp in expenseCategoryNodes {
                guard exp.amount > 0 else { continue }
                links.append(SankeyLink(
                    id: "\(expensesNode.id)__\(exp.id)",
                    sourceID: expensesNode.id,
                    targetID: exp.id,
                    amount: exp.amount,
                    sourceColorHex: expensesNode.colorHex
                ))
            }
        }

        // col 2 → col 3: expense cat → its subcats (direct amount).
        for sub in expenseSubcategoryNodes {
            guard let subID = sub.persistentID,
                  let parentCatID = expenseSubcatToCat[subID] else { continue }
            let parent = expenseCategoryNodes.first { $0.persistentID == parentCatID }
                ?? expenseCategoryNodes.first(where: { $0.isOtros })
            guard let parentNode = parent else { continue }
            links.append(SankeyLink(
                id: "\(parentNode.id)__\(sub.id)",
                sourceID: parentNode.id,
                targetID: sub.id,
                amount: sub.amount,
                sourceColorHex: parentNode.colorHex
            ))
        }

        let allNodes = allIncomeNodes + poolNodes + expenseCategoryNodes + expenseSubcategoryNodes

        return SankeyData(
            nodes: allNodes,
            links: links,
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            pool: pool,
            totalExpenseIsApproximate: ApproximateMarkThreshold.marks(approximate: expenseApproximate, total: totalExpense)
        )
    }

    /// Los trozos que suman algo. Por debajo de medio céntimo es el redondeo de un gasto y su devolución.
    private static func drawable(_ totals: [PersistentIdentifier: Double]) -> [PersistentIdentifier: Double] {
        totals.filter { $0.value >= 0.005 }
    }

    // MARK: - Planned helpers

    /// Append a Planificados pool node only when its amount is positive.
    private static func appendPlannedNode(
        _ nodes: inout [SankeyNode],
        id: String,
        name: String,
        amount: Double,
        colorHex: String
    ) {
        guard amount > 0 else { return }
        nodes.append(SankeyNode(
            id: id,
            column: .pool,
            name: name,
            amount: amount,
            colorHex: colorHex,
            persistentID: nil,
            parentCategoryID: nil,
            isOtros: false,
            isTappable: true
        ))
    }

    // MARK: - Link helpers

    /// Distributes flow from `sources` into `targets` with a top-to-bottom
    /// waterfall sweep: both columns are consumed in their given vertical order
    /// (largest first), each source filling the current target until one of them
    /// is exhausted. Emits at most `sources.count + targets.count - 1` links — far
    /// fewer than a proportional split's cartesian product — and yields a planar,
    /// crossing-free diagram that fills from the top down.
    ///
    /// The virtual deficit source and the "Disponible" target are mutually
    /// exclusive (deficit > 0 ⟹ surplus == 0 ⟹ no Disponible node, and vice
    /// versa), so the legacy "deficit never feeds Disponible" rule holds
    /// structurally without an explicit guard here.
    private static func appendWaterfallLinks(
        _ links: inout [SankeyLink],
        sources: [SankeyNode],
        targets: [SankeyNode]
    ) {
        guard !sources.isEmpty, !targets.isEmpty else { return }
        let epsilon = 0.005
        var sourceIndex = 0
        var targetIndex = 0
        var sourceRemaining = sources[sourceIndex].amount
        var targetRemaining = targets[targetIndex].amount

        while sourceIndex < sources.count, targetIndex < targets.count {
            let flow = min(sourceRemaining, targetRemaining)
            if flow > epsilon {
                let source = sources[sourceIndex]
                let target = targets[targetIndex]
                links.append(SankeyLink(
                    id: "\(source.id)__\(target.id)",
                    sourceID: source.id,
                    targetID: target.id,
                    amount: flow,
                    sourceColorHex: source.colorHex
                ))
            }
            sourceRemaining -= flow
            targetRemaining -= flow
            if sourceRemaining <= epsilon {
                sourceIndex += 1
                if sourceIndex < sources.count { sourceRemaining = sources[sourceIndex].amount }
            }
            if targetRemaining <= epsilon {
                targetIndex += 1
                if targetIndex < targets.count { targetRemaining = targets[targetIndex].amount }
            }
        }
    }

    /// Append a Planificados → expense-category link only if both source/target exist and weight is positive.
    private static func appendPlannedCatLink(
        _ links: inout [SankeyLink],
        from source: SankeyNode?,
        to cat: SankeyNode,
        amount: Double
    ) {
        guard let source, amount > 0 else { return }
        links.append(SankeyLink(
            id: "\(source.id)__\(cat.id)",
            sourceID: source.id,
            targetID: cat.id,
            amount: amount,
            sourceColorHex: source.colorHex
        ))
    }

    // MARK: - Column builders

    private static func buildIncomeColumn(
        subcatTotals: [PersistentIdentifier: Double],
        subcatMap: [PersistentIdentifier: Subcategory],
        orphanTotals: [PersistentIdentifier: Double],
        catMap: [PersistentIdentifier: Category],
        uncategorizedTotal: Double,
        maxPerColumn: Int
    ) -> [SankeyNode] {

        struct Entry {
            let id: String
            let name: String
            let amount: Double
            let colorHex: String
            let persistentID: PersistentIdentifier?
        }

        var entries: [Entry] = []

        for (subID, amount) in subcatTotals {
            guard let sub = subcatMap[subID], amount > 0 else { continue }
            let parentHex = sub.category?.colorHex ?? otherColor
            let hex = sub.colorHex ?? parentHex
            entries.append(Entry(
                id: nodeID(column: .income, persistentID: subID),
                name: sub.name,
                amount: amount,
                colorHex: hex,
                persistentID: subID
            ))
        }

        for (catID, amount) in orphanTotals {
            guard let cat = catMap[catID], amount > 0 else { continue }
            entries.append(Entry(
                id: "inc_orphan_\(catID.hashValue)",
                name: cat.name,
                amount: amount,
                colorHex: cat.colorHex,
                persistentID: nil
            ))
        }

        if uncategorizedTotal > 0 {
            entries.append(Entry(
                id: incomeUncategorizedID,
                name: uncategorizedLabel,
                amount: uncategorizedTotal,
                colorHex: uncategorizedColor,
                persistentID: nil
            ))
        }

        let sorted = entries.sorted { $0.amount > $1.amount }
        let top = sorted.prefix(maxPerColumn)
        let remainder = sorted.dropFirst(maxPerColumn)

        var nodes: [SankeyNode] = top.map { e in
            SankeyNode(
                id: e.id,
                column: .income,
                name: e.name,
                amount: e.amount,
                colorHex: e.colorHex,
                persistentID: e.persistentID,
                parentCategoryID: nil,
                isOtros: false,
                isTappable: false
            )
        }
        let remainderSum = remainder.reduce(0.0) { $0 + $1.amount }
        if remainderSum > 0 {
            nodes.append(SankeyNode(
                id: "inc_otros",
                column: .income,
                name: otrosLabel,
                amount: remainderSum,
                colorHex: otherColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: true,
                isTappable: false
            ))
        }
        return nodes
    }

    private static func buildCategoryNodes(
        from totals: [PersistentIdentifier: Double],
        categoryMap: [PersistentIdentifier: Category],
        uncategorizedTotal: Double,
        column: SankeyColumn,
        maxPerColumn: Int,
        otrosID: String,
        isTappable: Bool
    ) -> [SankeyNode] {
        // Clave `nil` = «Sin categoría»: entra en el orden por importe como una categoría más y no se toca (no hay
        // categoría que filtrar).
        var entries: [(key: PersistentIdentifier?, value: Double)] = totals.map { (key: $0.key, value: $0.value) }
        if uncategorizedTotal > 0 { entries.append((key: nil, value: uncategorizedTotal)) }
        let sorted = entries.sorted { $0.value > $1.value }
        let top = sorted.prefix(maxPerColumn)
        let remainder = sorted.dropFirst(maxPerColumn)

        var nodes: [SankeyNode] = top.compactMap { (catID, amount) in
            guard amount > 0 else { return nil }
            guard let catID else {
                return SankeyNode(
                    id: expenseUncategorizedID,
                    column: column,
                    name: uncategorizedLabel,
                    amount: amount,
                    colorHex: uncategorizedColor,
                    persistentID: nil,
                    parentCategoryID: nil,
                    isOtros: false,
                    isTappable: false
                )
            }
            guard let cat = categoryMap[catID] else { return nil }
            return SankeyNode(
                id: nodeID(column: column, persistentID: catID),
                column: column,
                name: cat.name,
                amount: amount,
                colorHex: cat.colorHex,
                persistentID: catID,
                parentCategoryID: nil,
                isOtros: false,
                isTappable: isTappable
            )
        }
        let remainderSum = remainder.reduce(0.0) { $0 + $1.value }
        if remainderSum > 0 {
            nodes.append(SankeyNode(
                id: otrosID,
                column: column,
                name: otrosLabel,
                amount: remainderSum,
                colorHex: otherColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: true,
                isTappable: false
            ))
        }
        return nodes
    }

    private static func buildSubcategoryNodes(
        from totals: [PersistentIdentifier: Double],
        subcategoryMap: [PersistentIdentifier: Subcategory],
        subcatToCat: [PersistentIdentifier: PersistentIdentifier],
        maxPerColumn: Int
    ) -> [SankeyNode] {
        let sorted = totals.sorted { $0.value > $1.value }
        let top = sorted.prefix(maxPerColumn)
        let remainder = sorted.dropFirst(maxPerColumn)

        var nodes: [SankeyNode] = top.compactMap { (subID, amount) in
            guard let sub = subcategoryMap[subID], amount > 0 else { return nil }
            let parentHex = sub.category?.colorHex ?? otherColor
            let colorHex = sub.colorHex ?? parentHex
            return SankeyNode(
                id: nodeID(column: .expenseSubcategory, persistentID: subID),
                column: .expenseSubcategory,
                name: sub.name,
                amount: amount,
                colorHex: colorHex,
                persistentID: subID,
                parentCategoryID: subcatToCat[subID],
                isOtros: false,
                isTappable: true
            )
        }
        let remainderSum = remainder.reduce(0.0) { $0 + $1.value }
        if remainderSum > 0 {
            nodes.append(SankeyNode(
                id: "sub_otros",
                column: .expenseSubcategory,
                name: otrosLabel,
                amount: remainderSum,
                colorHex: otherColor,
                persistentID: nil,
                parentCategoryID: nil,
                isOtros: true,
                isTappable: false
            ))
        }
        return nodes
    }

    private static func nodeID(column: SankeyColumn, persistentID: PersistentIdentifier) -> String {
        "c\(column.rawValue)_\(persistentID.hashValue)"
    }
}
