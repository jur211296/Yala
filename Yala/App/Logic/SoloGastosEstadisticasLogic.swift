//
//  SoloGastosEstadisticasLogic.swift
//  Yala
//
//  Qué dice Estadísticas en «Solo gastos» cuando el período no tiene gastos (lote C de la auditoría «Solo gastos»,
//  2026-12, hallazgos C1, C2 y K6).
//
//  Antes, el hero de las cuatro pestañas se quedaba con la píldora del período y nada más (sin rótulo ni cifra), el
//  cuerpo decía «Aquí aparecerán tus datos» y Registros decía «No hay registros con estos filtros» y ofrecía «Limpiar
//  filtros» aunque el único filtro fuera el «Gasto» que fija el propio modo.
//
//  Ahora, en el modo y sin cifra, el hero enseña su rótulo («Gastos del período») y en el sitio de la cifra «Sin gastos
//  aún» (período en curso) o «Sin gastos en este período» (cerrado), y el cuerpo vacío usa el mismo texto. Fuera del
//  modo no cambia nada.
//

import Foundation

enum SoloGastosEstadisticasLogic {

    enum EmptyText: Equatable {
        /// «Sin gastos aún»: el período llega a hoy y todavía puede tener gastos.
        case noExpensesYet
        /// «Sin gastos en este período»: el período terminó.
        case noExpensesInPeriod

        var text: String {
            switch self {
            case .noExpensesYet: SoloGastosEstadisticasText.noExpensesYet
            case .noExpensesInPeriod: SoloGastosEstadisticasText.noExpensesInPeriod
            }
        }
    }

    /// El texto según el tiempo del período (`PeriodTenseLogic.isClosed`).
    static func emptyText(isClosed: Bool) -> EmptyText {
        isClosed ? .noExpensesInPeriod : .noExpensesYet
    }

    /// El texto que va en el sitio de la cifra del hero, o `nil` si el hero sigue como siempre.
    ///
    /// Solo en «Solo gastos», con el rótulo del gasto y sin cifra que enseñar. En el modo el rótulo es siempre
    /// «Gastos del período» (`StatsHeroCaptionLogic`), pero se comprueba: con otro rótulo el texto no casaría.
    static func heroEmptyText(
        isExpensesOnlyMode: Bool,
        caption: StatsHeroCaption,
        hasFigure: Bool,
        isClosed: Bool
    ) -> EmptyText? {
        guard isExpensesOnlyMode, caption == .expensePeriod, !hasFigure else { return nil }
        return emptyText(isClosed: isClosed)
    }

    /// El título del cuerpo vacío de Resumen, Tendencias y Distribución: en el modo, el del hero; fuera, el de siempre.
    static func pageEmptyTitle(isExpensesOnlyMode: Bool, isClosed: Bool, defaultTitle: String) -> String {
        isExpensesOnlyMode ? emptyText(isClosed: isClosed).text : defaultTitle
    }

    /// El vacío de Registros.
    struct RecordsEmpty: Equatable {
        let title: String
        let message: String?
        /// Ofrece «Limpiar filtros»: solo con un filtro que la persona puso.
        let offersClearFilters: Bool
    }

    /// - Parameters:
    ///   - hasActiveFilters: `RecordsViewModel.hasActiveFilters`, que cuenta también el «Gasto» que fija el modo.
    ///   - userFilterCount: los filtros que puso la persona (`Filterable.userFilterCount(isExpensesOnlyMode:)`), sin
    ///     ese «Gasto».
    static func recordsEmpty(
        isExpensesOnlyMode: Bool,
        hasActiveFilters: Bool,
        userFilterCount: Int,
        isClosed: Bool,
        defaultTitle: String,
        filteredMessage: String,
        emptyMessage: String
    ) -> RecordsEmpty {
        if isExpensesOnlyMode, userFilterCount == 0 {
            // El único filtro es el del modo: no hay nada que limpiar y la lista no está vacía «por los filtros».
            return RecordsEmpty(title: emptyText(isClosed: isClosed).text, message: nil, offersClearFilters: false)
        }
        return RecordsEmpty(
            title: defaultTitle,
            message: hasActiveFilters ? filteredMessage : emptyMessage,
            offersClearFilters: hasActiveFilters
        )
    }
}
