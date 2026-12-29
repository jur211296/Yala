//
//  DateAlignmentHelper.swift
//  Yala
//
//  Pure temporal-alignment logic for period comparison (MTD-vs-MTD).
//
//  Extraído desde `PeriodComparisonChartView` para poder reusar la MISMA
//  alineación que dibuja la curva del período anterior al computar el KPI /
//  total del período anterior. Sin esto, el KPI usaba el ÚLTIMO punto del
//  período anterior COMPLETO (fin de mes) mientras la curva se alinea/clippea
//  al día equivalente del último día con datos del actual → descuadre
//  KPI-vs-curva (ticket p20-15). Toda la lógica es pura; `calendar` es
//  inyectable (default `.current`) para determinismo en tests.
//

import Foundation

enum DateAlignmentHelper {

    /// Estrategia de alineación temporal entre el período anterior y el actual.
    enum AlignmentStrategy {
        case calendarYear   // Exact date -1 year
        case dayOfMonth     // Same day of month (13 → 13)
        case payCycleDay    // Same day of the neighbouring pay cycle (3 nov → 3 dic)
        case dayOfWeek      // Same day of week (Mon → Mon)
        case proportional   // Position-based (day 1 → day 1)
    }

    /// Determina la estrategia según el período y el modo de comparación.
    /// Función pura de `(period, comparisonMode)`.
    static func alignmentStrategy(
        period: DetailPeriod,
        comparisonMode: ComparisonMode
    ) -> AlignmentStrategy {
        switch comparisonMode {
        case .year:
            // Year mode: always align by exact calendar date (-1 year)
            return .calendarYear
        case .month:
            switch period {
            case .thisWeek:
                // Weekly periods: align by day of week (Mon↔Mon, Tue↔Tue)
                return .dayOfWeek
            case .thisMonth, .lastMonth:
                // Monthly periods: align by day of month (13↔13)
                return .dayOfMonth
            case .payCycle, .lastPayCycle:
                return .payCycleDay
            case .last7Days, .last30Days, .custom, .thisYear, .lastYear, .allTime:
                // Rolling/custom periods: proportional mapping (day 1↔day 1)
                return .proportional
            }
        }
    }

    /// Mapea una fecha del período ANTERIOR → fecha en el dominio del período ACTUAL.
    static func adjustDateToCurrent(
        _ previousDate: Date,
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        calendar: Calendar = .current
    ) -> Date {
        switch alignmentStrategy(period: period, comparisonMode: comparisonMode) {
        case .calendarYear:
            // Add 1 year to previous date to align with current
            return calendar.date(byAdding: .year, value: 1, to: previousDate) ?? previousDate

        case .dayOfMonth:
            // Align by day of month: Dec 13 → Jan 13
            let dayOfMonth = calendar.component(.day, from: previousDate)
            var components = calendar.dateComponents([.year, .month], from: currentInterval.start)
            components.day = dayOfMonth
            // Handle edge case: day doesn't exist in current month (e.g., 31 in Feb)
            if let targetDate = calendar.date(from: components) {
                return targetDate
            }
            let lastDayOfMonth = calendar.range(of: .day, in: .month, for: currentInterval.start)?.upperBound ?? 28
            components.day = min(dayOfMonth, lastDayOfMonth - 1)
            return calendar.date(from: components) ?? previousDate

        case .payCycleDay:
            return CicloDeCobroLogic.dayInCurrentCycle(
                of: previousDate, currentStart: currentInterval.start, previousStart: previousInterval.start,
                calendar: calendar)

        case .dayOfWeek:
            // Align by day of week: Mon → Mon, Tue → Tue
            let weekday = calendar.component(.weekday, from: previousDate)
            let currentWeekStart = currentInterval.start
            let currentWeekday = calendar.component(.weekday, from: currentWeekStart)
            let dayOffset = ((weekday - currentWeekday) % 7 + 7) % 7
            return calendar.date(byAdding: .day, value: dayOffset, to: currentWeekStart) ?? previousDate

        case .proportional:
            let previousDuration = previousInterval.duration
            let currentDuration = currentInterval.duration
            guard previousDuration > 0 else { return previousDate }
            let relativePosition = previousDate.timeIntervalSince(previousInterval.start) / previousDuration
            return currentInterval.start.addingTimeInterval(relativePosition * currentDuration)
        }
    }

    /// Inversa: mapea una fecha del período ACTUAL → fecha en el período ANTERIOR.
    static func getOriginalPreviousDate(
        for currentDate: Date,
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        calendar: Calendar = .current
    ) -> Date {
        switch alignmentStrategy(period: period, comparisonMode: comparisonMode) {
        case .calendarYear:
            // Subtract 1 year from current date
            return calendar.date(byAdding: .year, value: -1, to: currentDate) ?? currentDate

        case .dayOfMonth:
            // Inverse: get day of month from current, apply to previous month
            let dayOfMonth = calendar.component(.day, from: currentDate)
            var components = calendar.dateComponents([.year, .month], from: previousInterval.start)
            components.day = dayOfMonth
            if let targetDate = calendar.date(from: components) {
                return targetDate
            }
            let lastDayOfMonth = calendar.range(of: .day, in: .month, for: previousInterval.start)?.upperBound ?? 28
            components.day = min(dayOfMonth, lastDayOfMonth - 1)
            return calendar.date(from: components) ?? currentDate

        case .payCycleDay:
            return CicloDeCobroLogic.dayInPreviousCycle(
                of: currentDate, previousStart: previousInterval.start, calendar: calendar)

        case .dayOfWeek:
            // Inverse: get weekday from current, find same in previous week
            let weekday = calendar.component(.weekday, from: currentDate)
            let previousWeekStart = previousInterval.start
            let previousWeekday = calendar.component(.weekday, from: previousWeekStart)
            let dayOffset = ((weekday - previousWeekday) % 7 + 7) % 7
            return calendar.date(byAdding: .day, value: dayOffset, to: previousWeekStart) ?? currentDate

        case .proportional:
            let currentDuration = currentInterval.duration
            let previousDuration = previousInterval.duration
            guard currentDuration > 0 else { return currentDate }
            let relativePosition = currentDate.timeIntervalSince(currentInterval.start) / currentDuration
            return previousInterval.start.addingTimeInterval(relativePosition * previousDuration)
        }
    }

    /// Trunca el intervalo del período ANTERIOR al punto equivalente del "as-of"
    /// actual, para los períodos con asimetría parcial-vs-completo. Quién entra y
    /// quién no lo decide `aggregatePreviousNeedsAlignment` — el guard de abajo
    /// delega en él, así que ESA función es la SSOT y esta lista es sólo su reflejo:
    ///
    /// - `.thisMonth` + `.month` → `.dayOfMonth` (actual = MTD parcial; previo = mes
    ///   COMPLETO) — el caso original de D2 de p20-15.
    /// - `.thisWeek` + `.month` → `.dayOfWeek` (actual = lunes-a-hoy; previo = semana
    ///   calendario anterior ENTERA). Entró en `f6d4101d` (2026-08-17), cuando
    ///   `PreviousPeriodHelper` dejó de darle una ventana trailing.
    /// - `.thisYear` → cruza el gate SIEMPRE (no mira el modo), pero su previo es el
    ///   mismo intervalo desplazado un año (`sameIntervalPreviousYear`), de igual
    ///   span, así que el punto equivalente cae en el extremo y el recorte es
    ///   inocuo. La estrategia depende del modo: `.calendarYear` en `.year`,
    ///   `.proportional` en `.month` — y `.month` es alcanzable, es el default de
    ///   `InsightsCalculator`. NO medido: el borde exacto cuando uno de los dos años
    ///   es bisiesto.
    ///
    /// Para el resto devuelve `previousInterval` sin tocar: ya son simétricos en
    /// duración (ventana trailing de igual duración, o cerrado contra cerrado), así
    /// que alinear sería no-op o dañino (excluiría txns no-medianoche del día
    /// equivalente sin arreglar nada). Pura; reusa `getOriginalPreviousDate`, cuya
    /// estrategia sale de `alignmentStrategy(period:comparisonMode:)`. Usado por el
    /// hero de Estadísticas (`InsightsCalculator`) y por el del Panel
    /// (`HeroBucketsCalculator`) para que su variación no compare parcial-vs-completo.
    /// `calendar` inyectable para tests deterministas.
    static func alignedPreviousInterval(
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        asOf: Date,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        calendar: Calendar = .current
    ) -> DateInterval {
        // Gate: períodos parciales en curso (mes / semana / año). Resto → no-op.
        guard aggregatePreviousNeedsAlignment(period: period, comparisonMode: comparisonMode) else {
            return previousInterval
        }

        // Normaliza a medianoche del día en curso; defensivo si el período ya cerró.
        let startOfToday = calendar.startOfDay(for: asOf)
        guard startOfToday < currentInterval.end else { return previousInterval }

        // Mapea el día en curso → su equivalente en la ventana previa (medianoche).
        // La estrategia la elige `alignmentStrategy`: `.dayOfMonth` para `.thisMonth`,
        // `.dayOfWeek` para `.thisWeek`, `.calendarYear` en modo `.year`.
        let mapped = getOriginalPreviousDate(
            for: startOfToday,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: period,
            comparisonMode: comparisonMode,
            calendar: calendar
        )

        // Extiende al INICIO del día SIGUIENTE al equivalente para incluir ese día
        // COMPLETO. El intervalo actual termina a las 23:59:59 de hoy,
        // así que cuenta hoy entero; el previo debe incluir el día equivalente
        // entero o la comparación MTD-vs-MTD queda asimétrica (una TX del previo con
        // hora — jun 6 14:00 — caería fuera mientras su gemela jul 6 14:00 sí cuenta;
        // y en día 1 el intervalo colapsaría a ancho cero). OJO: esta regla de borde
        // (día equivalente COMPLETO, `.contains` cerrado) DIFIERE del pipeline de la
        // curva (`clippedPreviousPoints`, padding ±1d sobre puntos) — el hero filtra
        // TX crudas, no puntos; no asumir paridad de borde entre ambos.
        let dayAfter = calendar.date(byAdding: .day, value: 1, to: mapped) ?? mapped
        // «Mi mes», al inicio de su día: si el equivalente empieza a la 01:00 (cambio de hora a medianoche), sumarle un día
        // daba la 01:00 del siguiente y contaba lo fechado ese día a las 00:00. Solo ahí: con `.proportional`, `mapped` no
        // es una medianoche y bajarlo perdería el día entero.
        let endOfEquivalentDay = period.isPayCycle ? calendar.startOfDay(for: dayAfter) : dayAfter

        // Clamp al rango del previo: neutraliza el rollover del mes destino más
        // corto (ej. hoy día 31, junio 30d → mapped+1 se pasa → clamp a fin del
        // previo = mes completo) y el último día del mes.
        let clampedEnd = min(max(endOfEquivalentDay, previousInterval.start), previousInterval.end)
        // `DateInterval.contains` es cerrado en los dos extremos y los heros filtran con él: un fin en la medianoche
        // del día siguiente contaba un gasto de ese día fechado a las 00:00 (lo que guarda el selector de fecha) en
        // «el mes pasado hasta hoy» (ticket `aligned-previous-interval-counts-the-next-midnight`). Se resta un
        // segundo SOLO si el fin es una medianoche: el clamp al cierre del previo ya llega en 23:59:59 y restarle
        // otro le quitaría un instante real (corolario de «Cálculos con fechas» en `CLAUDE.md`).
        let alignedEnd: Date
        if clampedEnd > previousInterval.start, calendar.startOfDay(for: clampedEnd) == clampedEnd {
            alignedEnd = calendar.date(byAdding: .second, value: -1, to: clampedEnd) ?? clampedEnd
        } else {
            alignedEnd = clampedEnd
        }
        return DateInterval(start: previousInterval.start, end: alignedEnd)
    }

    /// Total del período anterior alineado al día equivalente del último día
    /// con datos del período actual (MTD-vs-MTD). Devuelve el valor del ÚLTIMO
    /// punto VISIBLE de la curva anterior — replica EXACTAMENTE el pipeline de
    /// `PeriodComparisonChartView` (`dataXDomain` + `clippedPreviousPoints`):
    /// filtra `value != 0`, mapea con `adjustDateToCurrent`, clippea al dominio
    /// de datos del actual (con padding ±1d) y toma el último por fecha.
    ///
    /// Garantiza `alignedPreviousTotal == clippedPreviousPoints.last?.value`
    /// (verificado por `DateAlignmentHelperTests`). `nil` si no hay puntos
    /// anteriores visibles (sin variación comparable).
    ///
    /// `untilToday`: Estadísticas no corta en el último día con datos sino en el día equivalente a HOY, con la regla de
    /// Resumen (`alignedPreviousInterval`; decisión 29 de la revisión 2.3). `nil` (el Panel) deja la regla de arriba.
    static func alignedPreviousTotal(
        previousPoints: [BarPoint],
        currentPoints: [BarPoint],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        untilToday asOf: Date? = nil,
        calendar: Calendar = .current
    ) -> Double? {
        clippedPreviousPoints(
            previousPoints: previousPoints,
            currentPoints: currentPoints,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: period,
            comparisonMode: comparisonMode,
            untilToday: asOf,
            calendar: calendar
        ).last?.value
    }

    /// El punto del período anterior contra el que compara `alignedPreviousTotal`, con su fecha REAL (no la alineada):
    /// el chip de la gráfica de saldo del Panel la dice («vs 20 oct», decisión 11 de la revisión 2.3). Sale del mismo
    /// recorte que el total, así que su valor es siempre `alignedPreviousTotal`.
    static func alignedPreviousReference(
        previousPoints: [BarPoint],
        currentPoints: [BarPoint],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        calendar: Calendar = .current
    ) -> BarPoint? {
        clippedPreviousPairs(
            previousPoints: previousPoints,
            currentPoints: currentPoints,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: period,
            comparisonMode: comparisonMode,
            untilToday: nil,
            calendar: calendar
        ).last?.original
    }

    /// Dominio X de la comparación: rango de datos del período ACTUAL (puntos
    /// con `value != 0`) con padding de ±1 día; fallback al intervalo si no hay
    /// datos. **SSOT** del dominio — la curva (`chartXScale` + clipping) y el
    /// KPI leen de aquí, así el padding no puede divergir entre ambos (p20-15).
    /// `currentPoints` debe venir ORDENADO por fecha.
    ///
    /// Con `untilToday` (Estadísticas, decisión 29 de 2.3) el eje cubre además desde el inicio del período hasta hoy (o
    /// hasta su cierre, si ya terminó): ahí llega la curva del período anterior, aunque el actual empiece o acabe antes.
    static func currentDataDomain(
        currentPoints: [BarPoint],
        currentInterval: DateInterval,
        untilToday asOf: Date? = nil,
        calendar: Calendar = .current
    ) -> ClosedRange<Date> {
        let filteredCurrent = currentPoints.filter { $0.value != 0 }
        guard let firstDate = filteredCurrent.first?.date,
              let lastDate = filteredCurrent.last?.date else {
            return currentInterval.start...currentInterval.end
        }
        let paddedStart = calendar.date(byAdding: .day, value: -1, to: firstDate) ?? firstDate
        let paddedEnd = calendar.date(byAdding: .day, value: 1, to: lastDate) ?? lastDate
        guard let asOf else { return paddedStart...paddedEnd }
        let lastDay = calendar.startOfDay(for: min(asOf, currentInterval.end))
        let todayEnd = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        return min(paddedStart, currentInterval.start)...max(paddedEnd, todayEnd)
    }

    /// Puntos del período ANTERIOR mapeados al dominio del actual y clippeados:
    /// filtra `value != 0`, alinea con `adjustDateToCurrent`, descarta lo que
    /// cae fuera de `currentDataDomain` y ordena por fecha. **SSOT** del pipeline
    /// de clipping — consumido tanto por la curva (`PeriodComparisonChartView`)
    /// como por el KPI (`alignedPreviousTotal`), de modo que no pueden divergir.
    static func clippedPreviousPoints(
        previousPoints: [BarPoint],
        currentPoints: [BarPoint],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        untilToday asOf: Date? = nil,
        calendar: Calendar = .current
    ) -> [BarPoint] {
        clippedPreviousPairs(
            previousPoints: previousPoints,
            currentPoints: currentPoints,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: period,
            comparisonMode: comparisonMode,
            untilToday: asOf,
            calendar: calendar
        ).map(\.aligned)
    }

    /// El recorte de `clippedPreviousPoints`, con cada punto alineado junto al original del que sale.
    private static func clippedPreviousPairs(
        previousPoints: [BarPoint],
        currentPoints: [BarPoint],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        untilToday asOf: Date?,
        calendar: Calendar
    ) -> [(aligned: BarPoint, original: BarPoint)] {
        // «Hasta hoy»: el anterior se corta por SUS fechas con el intervalo de Resumen (día equivalente a hoy en un
        // período en curso; entero si ya cerró), no por el dominio de datos del actual.
        let todayCut = asOf.map {
            alignedPreviousInterval(
                currentInterval: currentInterval, previousInterval: previousInterval, asOf: $0,
                period: period, comparisonMode: comparisonMode, calendar: calendar
            )
        }
        let domain = currentDataDomain(
            currentPoints: currentPoints,
            currentInterval: currentInterval,
            calendar: calendar
        )
        return previousPoints
            .filter { $0.value != 0 }
            .compactMap { point -> (aligned: BarPoint, original: BarPoint)? in
                if let todayCut {
                    guard todayCut.contains(point.date) else { return nil }
                    let adjustedDate = adjustDateToCurrent(
                        point.date,
                        currentInterval: currentInterval,
                        previousInterval: previousInterval,
                        period: period,
                        comparisonMode: comparisonMode,
                        calendar: calendar
                    )
                    return (BarPoint(date: adjustedDate, value: point.value), point)
                }
                let adjustedDate = adjustDateToCurrent(
                    point.date,
                    currentInterval: currentInterval,
                    previousInterval: previousInterval,
                    period: period,
                    comparisonMode: comparisonMode,
                    calendar: calendar
                )
                guard adjustedDate >= domain.lowerBound && adjustedDate <= domain.upperBound else {
                    return nil
                }
                return (BarPoint(date: adjustedDate, value: point.value), point)
            }
            .sorted { $0.aligned.date < $1.aligned.date }
    }

    // MARK: - Sumas agregadas (VariationChips del Panel, p20-15 fase 2)

    /// El período ACTUAL es PARCIAL y el anterior es el período calendario
    /// COMPLETO (o más largo) → hay que truncar al día equivalente.
    /// p20-15: `.thisMonth`+`.month`, `.thisWeek`+`.month` (semana calendario
    /// anterior, no trailing) y `.thisYear` (YTD; default `.year`).
    /// Cerrados y rodantes (`.lastMonth`, `.last7Days`, …) se quedan full-vs-full.
    static func aggregatePreviousNeedsAlignment(
        period: DetailPeriod,
        comparisonMode: ComparisonMode
    ) -> Bool {
        switch period {
        case .thisMonth, .payCycle:
            return comparisonMode == .month
        case .thisWeek:
            return comparisonMode == .month
        case .thisYear:
            return true
        case .last7Days, .last30Days, .lastMonth, .lastPayCycle, .lastYear, .allTime, .custom:
            return false
        }
    }

    /// Trunca los items del período ANTERIOR al mismo rango de días que los datos
    /// del período ACTUAL (MTD-vs-MTD para las SUMAS agregadas del Panel:
    /// categorías, subcategorías, tags, necesidades y cash flow). Mapea la fecha
    /// de cada item con `adjustDateToCurrent` (misma alineación que la curva de
    /// Comparativa) y lo conserva si la fecha alineada cae en la ventana
    /// `[currentInterval.start ... max(currentDates)]` (desde el inicio del período
    /// —una SUMA cuenta desde el arranque— hasta el último día con datos del
    /// actual). Como `adjustDateToCurrent` normaliza a medianoche, equivale a
    /// "día-del-período del previo entre el inicio del período y el del último dato
    /// del actual". Así la suma del previo cubre el MISMO span de días que la del
    /// actual (elimina el sesgo "mes en curso vs mes anterior completo").
    ///
    /// El gate `aggregatePreviousNeedsAlignment` enruta `.thisMonth` (`.dayOfMonth`),
    /// `.thisWeek` (`.dayOfWeek`) y `.thisYear`. El borde INFERIOR
    /// (`>= currentInterval.start`) es no-op en las DOS estrategias vivas, no sólo en
    /// `.dayOfMonth`: el `dayOffset` de `adjustDateToCurrent` es
    /// `((weekday - currentWeekday) % 7 + 7) % 7`, normalizado a [0,6], así que el
    /// mapeo nunca cae antes del inicio del período actual. (Este comentario decía
    /// que el domingo mapeaba a un offset NEGATIVO; es imposible por construcción —
    /// medido el 2026-09-02.) Se conserva porque es barato y porque una estrategia
    /// futura sí podría producirlo, no porque hoy filtre nada.
    ///
    /// A DIFERENCIA de la curva (`clippedPreviousPoints`) NO aplica padding ±1d:
    /// ese `+1d` es breathing-room del eje X, no semántica; para una SUMA el corte
    /// honesto es el día exacto. El gate sólo admite períodos EN CURSO (nunca
    /// cerrados) → sin riesgo de rollover de fin-de-mes que exigiera el padding.
    ///
    /// No-op (devuelve `previous` intacto) cuando el período ya es simétrico
    /// (`aggregatePreviousNeedsAlignment == false`) o cuando el actual no tiene
    /// datos (`currentDates` vacío → sin referencia de corte). Genérico + closure
    /// `date:` para testear sin SwiftData.
    static func alignedPreviousItems<T>(
        _ previous: [T],
        currentDates: [Date],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        calendar: Calendar = .current,
        date: (T) -> Date
    ) -> [T] {
        guard aggregatePreviousNeedsAlignment(period: period, comparisonMode: comparisonMode),
              let lastCurrentDate = currentDates.max() else {
            return previous
        }
        return previous.filter { item in
            let adjusted = adjustDateToCurrent(
                date(item),
                currentInterval: currentInterval,
                previousInterval: previousInterval,
                period: period,
                comparisonMode: comparisonMode,
                calendar: calendar
            )
            return adjusted >= currentInterval.start && adjusted <= lastCurrentDate
        }
    }

    /// Los movimientos del período ANTERIOR que cuentan en una comparación de Estadísticas: hasta el día equivalente a
    /// HOY en un período en curso, y el anterior entero si ya cerró (decisión 29 de la revisión 2.3, A). Es la regla de
    /// Resumen (`alignedPreviousInterval`), así que Resumen, Distribución, Tendencias y la Comparativa de Reportes (desde
    /// el 29-dic-2026) comparan contra el mismo tramo y lo dicen igual. A diferencia de `alignedPreviousItems` (el Panel), no mira
    /// el último día con datos del actual: un mes cuyo último gasto fue el día 5 se compara igual hasta hoy.
    static func previousItemsUntilToday<T>(
        _ previous: [T],
        currentInterval: DateInterval,
        previousInterval: DateInterval,
        period: DetailPeriod,
        comparisonMode: ComparisonMode,
        asOf: Date,
        calendar: Calendar = .current,
        date: (T) -> Date
    ) -> [T] {
        let cut = alignedPreviousInterval(
            currentInterval: currentInterval, previousInterval: previousInterval, asOf: asOf,
            period: period, comparisonMode: comparisonMode, calendar: calendar
        )
        return previous.filter { cut.contains(date($0)) }
    }
}
