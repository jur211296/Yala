//
//  StatisticsRecalculation.swift
//  Yala
//
//  Una pasada de cálculo de Estadísticas: Registros, Tendencias y Resumen (`insightData` + Salud Financiera).
//  Sale de `DetailContainerView` para poder probarla sin la vista.
//

import Foundation
import SwiftData

/// Recalcula todo lo que pintan las pestañas de Estadísticas a partir de los datos ya cargados (sin fetch).
///
/// **No mira qué pestaña está a la vista.** Hasta el 2026-10-05 `insightData` solo se calculaba en Resumen y
/// Distribución, una optimización de cuando eran las únicas que lo leían. El hero de Tendencias empezó a leerlo
/// después y nadie lo añadió a la lista: al cambiar el período desde Tendencias, las gráficas seguían al período y
/// el hero se quedaba con el anterior (`trends-hero-keeps-the-previous-period-after-changing-it-on-trends`). Una
/// lista de lectores escrita a mano es lo que se rompió, así que no hay lista: `InsightsViewModel` ya descarta una
/// pasada cuyas entradas no cambiaron.
@MainActor
final class StatisticsRecalculation {

    /// Lo que la pasada lee y la vista ya tiene cargado.
    struct Inputs {
        var transactions: [TransactionItem]
        var accounts: [Account]
        var categories: [Category]
        var tags: [Tag]
        var budgets: [Budget]
        var scheduledPayments: [ScheduledPayment]
        var period: DetailPeriod
        var customRange: DateInterval?
        var comparisonMode: ComparisonMode
        var currencyCode: String
        var dataVersion: Int
        var includeGroupTransactionsInStats: Bool
    }

    /// Firma de las entradas de la última Salud Financiera. El score depende de los datos y del intervalo, no de
    /// los filtros: sin esta firma, cada chip de filtro repetía los dos fetches de `loadPaidAmounts`.
    private var lastScoreSignature: Int?

    func run(
        _ inputs: Inputs,
        records: RecordsViewModel,
        trends: StatisticsViewModel,
        insights: InsightsViewModel,
        context: ModelContext
    ) {
        // Proyección «mi parte» (neto) desde el set AMPLIO (con AMBAS hermanas del bridge), compartida por todas
        // las superficies de esta pantalla.
        let adjustment = GroupBridgeStatsAdjustment.build(from: inputs.transactions, context: context)
        records.applyFilters(
            transactions: inputs.transactions,
            accounts: inputs.accounts,
            categories: inputs.categories,
            tags: inputs.tags,
            context: context,
            currencyCode: inputs.currencyCode
        )
        trends.calculateTrendData(
            accounts: inputs.accounts,
            transactions: inputs.transactions,
            allTags: inputs.tags,
            defaultCurrencyCode: inputs.currencyCode,
            adjustment: adjustment,
            scheduledPayments: inputs.scheduledPayments,
            context: context
        )
        calculateInsights(inputs, trends: trends, insights: insights, context: context, adjustment: adjustment)
    }

    /// La misma pasada que `run`, en tramos con una vuelta del bucle principal entre medias (G1 de la decisión 28).
    ///
    /// Medido el 2026-11-11 en el iPhone 14 con diez años: Registros 0,7 s, Tendencias 1,2 s y Resumen 4,1 s, seguidos.
    /// Todo vive en el hilo principal (los `@Model` son suyos), así que no se puede llevar a otro hilo; lo que sí se
    /// puede es devolverle el control entre tramos para que pinte y atienda toques. Devuelve `false` si se canceló a
    /// medias: lo calculado hasta ahí se queda y la pasada siguiente lo completa.
    ///
    /// Desde el lote de ajustes 2.3.1 (7-dic-2026) Tendencias va en sus cuatro tramos y Resumen en dos (sus datos; la
    /// Salud Financiera). Desde la card YAL-122 (21-dic-2026) los datos de Resumen ceden además entre sus calculadoras
    /// (`InsightsCalculator.calculateInSteps`): con 3.100 registros en el simulador, el bloqueo más largo de la entrada pasó
    /// de 97-105 ms a 57-73 ms. Mismas funciones y en el mismo orden que `run`: las cifras son las mismas
    /// (`YalaTests/LoteAjustes231/EstadisticasPorTramosTests`).
    func runInSteps(
        _ inputs: Inputs,
        records: RecordsViewModel,
        trends: StatisticsViewModel,
        insights: InsightsViewModel,
        context: ModelContext
    ) async -> Bool {
        let adjustment = GroupBridgeStatsAdjustment.build(from: inputs.transactions, context: context)
        records.applyFilters(
            transactions: inputs.transactions,
            accounts: inputs.accounts,
            categories: inputs.categories,
            tags: inputs.tags,
            context: context,
            currencyCode: inputs.currencyCode
        )
        guard await Self.yieldToMainLoop() else { return false }
        // Tendencias, en sus cuatro tramos (lote de ajustes 2.3.1): de una vez eran ~90-140 ms seguidos en el simulador.
        do {
            try await trends.calculateTrendDataInSteps(
                accounts: inputs.accounts,
                transactions: inputs.transactions,
                allTags: inputs.tags,
                defaultCurrencyCode: inputs.currencyCode,
                adjustment: adjustment,
                scheduledPayments: inputs.scheduledPayments,
                context: context,
                proyeccionAparte: true,
                cesion: CesionDelHilo(sigue: { !Task.isCancelled })
            )
        } catch {
            return false
        }
        guard await Self.yieldToMainLoop() else { return false }
        // La proyección de la tarjeta de tendencia, en su tramo y cediendo por dentro (tirones 2.3.1 · 8): pegada a las
        // tendencias, era ~150 ms más de una vez en el iPhone 14 con la cuenta real.
        do {
            try await trends.calcularProyeccionPendiente(cesion: CesionDelHilo(sigue: { !Task.isCancelled }))
        } catch {
            return false
        }
        guard await Self.yieldToMainLoop() else { return false }
        // Resumen: sus datos, cediendo entre sus calculadoras, y aparte la Salud Financiera. Si los datos cambian a mitad
        // (`dataVersion`), se corta: los movimientos que tiene en la mano pueden estar borrados, y el cambio ya pide otra.
        let criteria = trends.filterCriteria(withTagCatalog: inputs.tags)
        do {
            try await insights.calculateInsightsDataInSteps(
                transactions: inputs.transactions,
                accounts: inputs.accounts,
                budgets: inputs.budgets,
                scheduledPayments: inputs.scheduledPayments,
                period: inputs.period,
                criteria: criteria,
                currencyCode: inputs.currencyCode,
                customRange: inputs.customRange,
                comparisonMode: inputs.comparisonMode,
                adjustment: adjustment,
                paidAmounts: pendingPaidAmounts(inputs, context: context),
                cesion: CesionDelHilo(sigue: {
                    !Task.isCancelled && SessionState.shared.dataVersion == inputs.dataVersion
                })
            )
        } catch {
            return false
        }
        guard await Self.yieldToMainLoop() else { return false }
        finishInsights(inputs, criteria: criteria, trends: trends, insights: insights, context: context,
                       adjustment: adjustment)
        return true
    }

    /// Una vuelta del bucle principal: un milisegundo de espera deja pasar un fotograma y los toques pendientes.
    /// `Task.yield()` no basta: la continuación vuelve a la cola principal y puede correr en el mismo vaciado.
    private static func yieldToMainLoop() async -> Bool {
        do {
            try await Task.sleep(for: .milliseconds(1))
        } catch {
            return false
        }
        return !Task.isCancelled
    }

    private func calculateInsights(
        _ inputs: Inputs,
        trends: StatisticsViewModel,
        insights: InsightsViewModel,
        context: ModelContext,
        adjustment: GroupBridgeStatsAdjustment
    ) {
        let criteria = calculateInsightsData(inputs, trends: trends, insights: insights, context: context,
                                             adjustment: adjustment)
        finishInsights(inputs, criteria: criteria, trends: trends, insights: insights, context: context,
                       adjustment: adjustment)
    }

    /// Primer tramo de Resumen: `insightData` con lo que falta pagar. Devuelve los filtros con que se calculó, que el
    /// segundo tramo guarda con el contexto de la IA.
    private func calculateInsightsData(
        _ inputs: Inputs,
        trends: StatisticsViewModel,
        insights: InsightsViewModel,
        context: ModelContext,
        adjustment: GroupBridgeStatsAdjustment
    ) -> FilterCriteria {
        let criteria = trends.filterCriteria(withTagCatalog: inputs.tags)
        insights.calculateInsightsData(
            transactions: inputs.transactions,
            accounts: inputs.accounts,
            categories: inputs.categories,
            budgets: inputs.budgets,
            scheduledPayments: inputs.scheduledPayments,
            period: inputs.period,
            criteria: criteria,
            currencyCode: inputs.currencyCode,
            customRange: inputs.customRange,
            comparisonMode: inputs.comparisonMode,
            adjustment: adjustment,
            paidAmounts: pendingPaidAmounts(inputs, context: context)
        )
        return criteria
    }

    /// «Lo que te falta pagar» descuenta lo ya pagado con un movimiento enlazado, como la nota y la hoja de Salud
    /// financiera: se lee en el mismo intervalo que cuenta lo pendiente (hasta el final de un período en curso).
    private func pendingPaidAmounts(_ inputs: Inputs, context: ModelContext) -> [String: [PaidOccurrenceInfo]] {
        let pendingInterval = FinancialScoreCalculator.commitmentsInterval(
            period: inputs.period,
            fallback: inputs.period.dateInterval(customRange: inputs.customRange),
            calendar: userConfiguredCalendar()
        )
        return ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
            for: inputs.scheduledPayments.filter(\.isActive), interval: pendingInterval, context: context
        )
    }

    /// Segundo tramo de Resumen: la Salud Financiera (si cambió su firma) y el contexto de la IA.
    private func finishInsights(
        _ inputs: Inputs,
        criteria: FilterCriteria,
        trends: StatisticsViewModel,
        insights: InsightsViewModel,
        context: ModelContext,
        adjustment: GroupBridgeStatsAdjustment
    ) {
        // Salud Financiera del período. Depende de los datos y del intervalo; los filtros no la mueven.
        let scoreInterval = trends.detailPeriod.dateInterval(customRange: trends.customDateRange)
        var scoreHasher = Hasher()
        scoreHasher.combine(inputs.dataVersion)
        scoreHasher.combine(scoreInterval.start)
        scoreHasher.combine(scoreInterval.end)
        // El toggle de grupos cambia el dataset del score (incluye o excluye las TX bridgeadas).
        scoreHasher.combine(inputs.includeGroupTransactionsInStats)
        // «Lo que te queda» no cuenta en «Solo gastos» (lote 2 de la nota): cambiar el modo cambia el score.
        scoreHasher.combine(SessionState.shared.isExpensesOnlyMode)
        let scoreSignature = scoreHasher.finalize()
        if scoreSignature != lastScoreSignature {
            lastScoreSignature = scoreSignature
            let activePayments = inputs.scheduledPayments.filter(\.isActive)
            let paidAmounts = ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
                for: activePayments,
                interval: scoreInterval,
                context: context
            )
            insights.calculateFinancialScore(
                transactions: inputs.transactions,
                budgets: inputs.budgets,
                scheduledPayments: inputs.scheduledPayments,
                accounts: inputs.accounts,
                paidAmounts: paidAmounts,
                period: trends.detailPeriod,
                customRange: trends.customDateRange,
                preferredCurrencyCode: inputs.currencyCode,
                adjustment: adjustment,
                // Fluidez (2-dic-2026): sin índice, cada ciclo de cada presupuesto filtraba el historial entero
                // (4,5 s en el iPhone 14 con 16.004 movimientos). El Panel ya lo pasaba.
                indice: IndiceFechasMovimientos(inputs.transactions, fecha: \.date)
            )
        }

        // El análisis con IA describe el contexto anterior: vuelve el botón.
        insights.resetAIState()
        insights.storeGenerationContext(
            period: inputs.period,
            filterHash: criteria.hashValue,
            txnCount: inputs.transactions.count,
            currencyCode: inputs.currencyCode,
            comparisonMode: inputs.comparisonMode,
            criteria: criteria,
            accounts: inputs.accounts,
            categories: inputs.categories,
            tags: inputs.tags,
            customRange: inputs.customRange
        )
        // Mismos datos que la última vez: el «Resumen con IA» guardado vuelve sin llamar a nadie (UX 2.2 · L11-7).
        insights.restoreSavedAIIfAvailable()
        insights.restoreSavedAntAI()
    }
}
