import Charts
import SwiftData
import SwiftUI

struct TrendChartView: View {
    /// Points for chart visualization (may be smoothed)
    let trendPoints: [PanelViewModel.BarPoint]
    /// Original unsmoothed points for tooltip/hover display
    let rawPoints: [PanelViewModel.BarPoint]
    let yDomain: ClosedRange<Double>
    let grouping: TrendGrouping
    let interval: DateInterval
    let currencyCode: String
    let trendType: TrendType
    @Binding var focusedDate: Date?

    let period: DetailPeriod
    var chartHeight: CGFloat = 220
    /// PP2-06c: compact mode for `.small` widget — hides Y-axis, the "today" marker
    /// and caps the X-axis to at most 2 labels (first + last data point).
    var compact: Bool = false
    /// Dot suelto en `Date.now` con saldo vivo (LiveBalanceCalculator). No-nil
    /// solo en métricas de balance cuando el período cubre hoy. Se renderiza
    /// como un PointMark con anillo, sin annotation propia (el `todayMarker`
    /// ya marca el contexto temporal con texto "Hoy"). En compact se omite.
    var liveAnchor: PanelViewModel.BarPoint? = nil
    /// Desglose por moneda nativa del `liveAnchor`. Habilita el sheet
    /// educativo "Tu saldo hoy" en multi-currency. Nil → tap no abre sheet.
    var liveAnchorBreakdown: [String: Decimal]? = nil
    /// `true` si el saldo vivo salió de alguna tasa que no era la de hoy. Viaja con el desglose
    /// porque lo consume la misma hoja. Default `false`: un callsite sin saldo vivo no marca nada.
    var liveAnchorIsApproximate: Bool = false
    /// Cuánto del saldo de cada punto (por su fecha) salió de una tasa aproximada: el globo, el promedio y las etiquetas
    /// llevan «≈» cuando pesa (`ApproximateMarkThreshold`). Vacío = quien llama no lo mide y nada se marca.
    var approximateMagnitudes: [Date: Double] = [:]
    /// Muestra el marcador "Hoy" (línea vertical) y la pill "Hoy ⓘ". Default
    /// `true` (Panel/Tendencias). Se pasa `false` en históricos sin saldo vivo
    /// (p. ej. la tendencia de un grupo) donde esos indicadores no aplican.
    var showTodayIndicators: Bool = true
    /// Dibuja un `PointMark` visible en cada punto de la serie sólida. Default
    /// `false` (Panel/Tendencias). Útil en series con pocos puntos (meses).
    var showPointMarks: Bool = false
    /// Fechas en las que mostrar la etiqueta de valor sobre el punto (subconjunto
    /// inteligente para no saturar). Default vacío. Usa el formatter puro (sin
    /// `@Environment` → seguro dentro de `.annotation`).
    var dataLabelDates: Set<Date> = []
    /// «Ver proyectado» (card «Flujo proyectado en Tendencias y Panel»): la continuación estimada desde hoy hasta el
    /// final del período, punteada en el color de la métrica. El primer punto es el de hoy. Vacío = sin proyección; con
    /// ella, quien llama pasa la curva real cortada en hoy (los movimientos con fecha futura van en la proyección).
    var projectedPoints: [PanelViewModel.BarPoint] = []

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`): ejes, promedio y etiquetas de la gráfica sin cifras; la línea y las
    /// barras se quedan.
    @Environment(\.amountsHidden) private var amountsHidden
    @State private var draggingDate: Date?  // For transient drag state
    /// El halo del saldo vivo late dos veces y se queda quieto, y solo con la gráfica a la vista y la app activa
    /// (`animaSoloVisible`, lote 2 de eficiencia, 26-nov-2026): latiendo sin fin, con el Panel montado detrás de otra
    /// pestaña, obligaba a repintar la app cada fotograma (35-38 % de un núcleo en reposo en el iPhone 14).
    @State private var pulseAnimate = false
    /// Lo que VoiceOver dice de la gráfica, calculado cuando cambian sus datos y no en cada pasada del `body`.
    @State private var spoken = SpokenTrend.empty
    @State private var showEducationSheet = false
    /// Ancho de la píldora «Hoy»: con él se mantiene dentro del área de dibujo y no tapa la escala de la derecha
    /// (UX 2.2 · L3-17).
    @State private var todayPillWidth: CGFloat = 0
    /// Ancho de la gráfica: con él se sabe cuánto ocupa cada etiqueta del eje X y cuáles se pisarían (UX 2.2 · L3-17).
    @State private var chartWidth: CGFloat = 0
    /// Ancho del área de dibujo, sin la escala de la derecha. Solo lo usa el eje con texto de accesibilidad.
    @State private var plotWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// La hoja «Tu saldo hoy» explica la diferencia por tipo de cambio; sin saldo en otra moneda no
    /// hay ninguna y ni la píldora ni el punto la abren.
    private var explainsCurrencyDifference: Bool {
        LiveAnchorEducationLogic.explainsCurrencyDifference(
            liveAnchorBreakdown, preferredCurrencyCode: currencyCode
        )
    }

    private var amountFormat: ChartAmountFormat {
        appPreferences.chartAmountFormat(currencyCode: currencyCode, hidden: amountsHidden)
    }

    /// De qué sale lo que se dice: si no cambia, el resumen y los puntos de `spoken` siguen valiendo.
    private var spokenKey: SpokenTrend.Key {
        SpokenTrend.Key(trendPoints: trendPoints, rawPoints: rawPoints, liveAnchor: liveAnchor,
                        grouping: grouping, format: amountFormat, approximateDates: approximateDates)
    }

    /// Los días cuya cifra lleva «≈»: los de la gráfica y, con saldo vivo, el de hoy.
    private var approximateDates: Set<Date> {
        guard !approximateMagnitudes.isEmpty else { return [] }
        var dates = Set(rawPoints.filter(isApproximate).map(\.date))
        if let liveAnchor, liveAnchorIsApproximate { dates.insert(liveAnchor.date) }
        return dates
    }

    /// V2: la línea para el rotor «Describir gráfica» y el sonido, con lo ya calculado.
    private var chartDescriptor: ChartAccessibilityDescriptor {
        ChartAccessibilityDescriptor(
            title: L10n.Accessibility.trendChart(trendType.displayName),
            summary: spoken.summary,
            xTitle: L10n.Accessibility.Chart.axisDate,
            xAxis: .dates(grouping: grouping),
            yTitle: trendType.displayName,
            series: [.init(name: trendType.displayName, isContinuous: true, points: spoken.points)],
            format: amountFormat
        )
    }

    var body: some View {
        // Disable animations completely to prevent interpolation between data states
        // This fixes the visual glitch when switching between Balance/Income/Expense
        liquidTrendChart
            .dsAnimation(nil, value: trendPoints.count, reduceMotion: reduceMotion)
    }

    // MARK: - Gráfico Trend (Financial Grid Style)

    private var liquidTrendChart: some View {
        Chart {
            // Colors based on TrendType (Using Semantic Colors from TrendType)
            let primaryLineColor: Color = trendType.color
            let areaStartColor = primaryLineColor.opacity(0.1)
            let areaEndColor = primaryLineColor.opacity(0.05)

            // Dimming Factor: If focusedDate is set, reduce opacity of line/area
            let dimOpacity = focusedDate != nil ? 0.3 : 1.0

            let areaGradient = LinearGradient(
                colors: [areaStartColor, areaEndColor],
                startPoint: .top,
                endPoint: .bottom
            )

            let today = Calendar.current.startOfDay(for: Date.now)
            let calendar = Calendar.current

            // --- USE PROCESSED DATA ---
            let data = trendPoints

            // Split into Past and Future with overlapping connection at 'today'
            let pastPoints = data.filter {
                calendar.compare($0.date, to: today, toGranularity: .day) != .orderedDescending
            }
            let futurePoints = data.filter {
                calendar.compare($0.date, to: today, toGranularity: .day) != .orderedAscending
            }

            let yBase = min(max(displayYDomain.lowerBound, 0), displayYDomain.upperBound)

            // Interpolation Logic:
            // Use .monotone to prevent overshoots at extreme points
            // (.catmullRom can cause visual distortion at first/last points)
            let interpolation: InterpolationMethod = .monotone
            let solidLineWidth: CGFloat = compact ? 3 : 2

            // Los rótulos de los ejes, traducidos UNA vez por repintado y no en cada punto: con «Todo» son cientos de
            // puntos y seis búsquedas de `L10n` por punto (2026-10-30, encargo `eficiencia-carga-por-vista`).
            let dateLabel = L10n.Common.date
            let amountLabel = L10n.Common.amount
            let baseLabel = L10n.Common.base

            // Past & Today: Solid Line & Area
            ForEach(pastPoints, id: \.date) { point in
                AreaMark(
                    x: .value(dateLabel, point.date),
                    yStart: .value(baseLabel, yBase),
                    yEnd: .value(amountLabel, point.value)
                )
                .interpolationMethod(interpolation)
                .foregroundStyle(areaGradient.opacity(dimOpacity))

                LineMark(
                    x: .value(dateLabel, point.date),
                    y: .value(amountLabel, point.value)
                )
                .interpolationMethod(interpolation)
                .lineStyle(StrokeStyle(lineWidth: solidLineWidth))
                .foregroundStyle(primaryLineColor.opacity(dimOpacity))

                // DATA ANNOTATIONS FOR WEEK VIEW
                if period == .thisWeek || period == .last7Days {
                    PointMark(
                        x: .value(dateLabel, point.date),
                        y: .value(amountLabel, point.value)
                    )
                    .symbolSize(0)  // Invisible point just for annotation context
                    .annotation(position: .top, spacing: DS.Spacing.xs) {
                        Text(approximateMark(point) + formattedAmountShort(point.value))
                            .font(DS.Typography.labelTiny)
                            .foregroundStyle(.thSecondaryText)
                    }
                }

                // Visible markers per point (short series, e.g. group months)
                if showPointMarks {
                    PointMark(
                        x: .value(dateLabel, point.date),
                        y: .value(amountLabel, point.value)
                    )
                    .symbolSize(30)
                    .foregroundStyle(primaryLineColor.opacity(dimOpacity))
                }

                // Value labels on selected dates (smart subset to avoid clutter)
                if dataLabelDates.contains(point.date) {
                    PointMark(
                        x: .value(dateLabel, point.date),
                        y: .value(amountLabel, point.value)
                    )
                    .symbolSize(0)  // Invisible point just for annotation context
                    .annotation(position: .top, spacing: DS.Spacing.xs) {
                        Text(approximateMark(point) + formattedAmountShort(point.value))
                            .font(DS.Typography.labelTiny)
                            .foregroundStyle(.thSecondaryText)
                    }
                }
            }

            // Future: Dashed Line (Overlaps at Today to connect)
            ForEach(futurePoints, id: \.date) { point in
                LineMark(
                    x: .value(dateLabel, point.date),
                    y: .value(amountLabel, point.value)
                )
                .interpolationMethod(interpolation)
                .lineStyle(StrokeStyle(lineWidth: solidLineWidth, dash: [5, 5]))
                .foregroundStyle(.thSecondaryText)  // Explicit Gray for distinction
            }

            // Proyección: punteada en el color de la métrica, más tenue que la real, y en su propia serie para que no
            // se una a la curva gris de los movimientos futuros (que con la proyección no se pasan).
            ForEach(projectedPoints, id: \.date) { point in
                LineMark(
                    x: .value(dateLabel, point.date),
                    y: .value(amountLabel, point.value),
                    series: .value("Serie", "projected")
                )
                .interpolationMethod(interpolation)
                .lineStyle(StrokeStyle(lineWidth: solidLineWidth, lineCap: .round, dash: [2, 4]))
                .foregroundStyle(primaryLineColor.opacity(0.75 * dimOpacity))
            }
            if let lastProjected = projectedPoints.last, projectedPoints.count > 1, !compact {
                PointMark(
                    x: .value(dateLabel, lastProjected.date),
                    y: .value(amountLabel, lastProjected.value)
                )
                .symbolSize(30)
                .foregroundStyle(primaryLineColor.opacity(0.75 * dimOpacity))
            }

            // Single point: LineMark is invisible with 1 point, show a dot instead
            if trendPoints.count == 1, let singlePoint = trendPoints.first {
                PointMark(
                    x: .value(L10n.Common.date, singlePoint.date),
                    y: .value(L10n.Common.amount, singlePoint.value)
                )
                .foregroundStyle(primaryLineColor)
                .symbolSize(64)
            }

            // Marker for "Today" (omitted entirely in compact mode)
            todayMarker(today: today)

            // Dot del saldo vivo en `today` se renderiza FUERA del Chart{} en
            // `.chartOverlay` más abajo — PointMark no soporta animación de
            // scale/opacity para el pulse, ni `.onTapGesture` para abrir el
            // sheet educativo.

            // Average line
            averageLineMarks

            // Interaction: Scrubbing Rule Mark
            if let activeDate = draggingDate ?? focusedDate,
                let selectedPoint = closestPoint(to: activeDate, in: data),
                let rawPoint = rawPoint(for: activeDate)  // Use raw points for actual value
            {
                // Vertical dashed line
                RuleMark(x: .value(L10n.Common.selectedDate, activeDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 5]))
                    .foregroundStyle(.thSecondaryText)

                // Ring Border (Background) at SMOOTHED position
                PointMark(
                    x: .value(L10n.Common.selectedDate, activeDate),
                    y: .value(L10n.Common.selectedValue, selectedPoint.value)
                )
                .symbolSize(140)
                .foregroundStyle(primaryLineColor)

                // Main Dot (Foreground) at SMOOTHED position
                PointMark(
                    x: .value(L10n.Common.selectedDate, activeDate),
                    y: .value(L10n.Common.selectedValue, selectedPoint.value)
                )
                .symbolSize(100)
                .foregroundStyle(.thCard)

                // Invisible anchor point for tooltip — placed ~35% below the chart top
                // so the bubble doesn't choque con el KPI del header del card (Statistics
                // tab + Panel widget) ni se salga off-canvas.
                let tooltipAnchorY = displayYDomain.upperBound
                    - (displayYDomain.upperBound - displayYDomain.lowerBound) * 0.35
                PointMark(
                    x: .value(L10n.Common.selectedDate, activeDate),
                    y: .value("TooltipAnchor", tooltipAnchorY)
                )
                .symbolSize(0)
                .annotation(
                    position: .top,
                    alignment: tooltipAlignment(for: activeDate)
                ) {
                    VStack(alignment: .center, spacing: DS.Spacing.xs) {
                        Text(periodLabel(for: activeDate))
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.thSecondaryText)
                        // «S/ 65,879» como el resto del Panel, no «65,879 PEN» (decisión 11 de 2.3).
                        Text(tooltipAmount(rawPoint.value, isEstimate: isApproximate(rawPoint)))
                            .font(DS.Typography.labelSmall)
                            .foregroundStyle(.thPrimaryText)

                        // Average in tooltip: «Promedio S/ 66,287», no «x̄» (decisión 11 de 2.3).
                        if let avg = totalAverageValue {
                            Divider()
                            Text(L10n.Panel.trendAverageLabel(tooltipAmount(avg, isEstimate: averageIsApproximate)))
                                .font(DS.Typography.labelTiny)
                                .foregroundStyle(.thSecondaryText)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.sm)
                    .padding(.vertical, DS.Spacing.xs)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .fill(.thCard.opacity(0.95))
                            .shadow(radius: 2)
                    )
                }
            }
        }
        // Y-Axis: Trailing with minimal gridlines; hidden via opacity in compact mode.
        .chartYAxis {
            let gridOpacity: Double = compact ? 0 : 0.1
            let labelOpacity: Double = compact ? 0 : 1
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(.thSecondaryText.opacity(gridOpacity))
                AxisValueLabel {
                    if let doubleValue = value.as(Double.self) {
                        Text(AmountPrivacy.text(YalaFormatter.axisK(doubleValue, domain: displayYDomain), hidden: amountsHidden))
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.thSecondaryText)
                            .opacity(labelOpacity)
                    }
                }
            }
        }
        // Y-Axis Scale from ViewModel
        .chartYScale(domain: displayYDomain)
        // X-Axis Scale from Interval
        .chartXScale(domain: paddedXDomain)
        .chartXAxis {
            // Compact mode caps the X-axis to first + last data labels only.
            let axisValues = compact ? compactAxisDates : smartAxisDates
            let labelFont = axisLabelFont(for: axisValues)
            let gridOpacity: Double = compact ? 0 : 0.1
            AxisMarks(values: axisValues) { value in
                AxisGridLine()
                    .foregroundStyle(.thSecondaryText.opacity(gridOpacity))

                if let date = value.as(Date.self) {
                    let isLast = date == axisValues.last
                    let isFirst = date == axisValues.first
                    let anchor: UnitPoint = isLast ? .topTrailing : (isFirst ? .topLeading : .top)

                    AxisValueLabel(anchor: anchor) {
                        Text(smartAxisLabel(for: date))
                            .font(labelFont)
                            .foregroundStyle(.thSecondaryText)
                    }
                }
            }
        }
        .chartXSelection(value: $draggingDate)  // Native iOS 17+ selection - works with scroll
        // Una vibración por punto al recorrer la gráfica, no por fotograma del arrastre (card C4).
        .sensoryFeedback(.selection, trigger: scrubbedPointDate) { old, new in new != nil && old != new }
        .chartOverlay { proxy in
            ZStack {
                todayHintPillOverlay(proxy: proxy)
                liveAnchorOverlay(proxy: proxy)
            }
            .onChange(of: proxy.plotSize.width, initial: true) { _, width in plotWidth = width }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Accessibility.trendChart(trendType.displayName))
        .accessibilityValue(spoken.summary)
        .accessibilityChartDescriptor(chartDescriptor)
        .accessibilityIdentifier("trend_chart")
        .compactChartAxes(compact: compact)
        .frame(height: chartHeight)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { chartWidth = $0 }
        .onChange(of: spokenKey, initial: true) { _, key in spoken = SpokenTrend.make(key) }
        .animaSoloVisible($pulseAnimate, si: !reduceMotion && !compact && liveAnchor != nil)
        .sheet(isPresented: $showEducationSheet) {
            if let breakdown = liveAnchorBreakdown,
               let anchor = liveAnchor {
                BalanceLiveAnchorEducationSheet(
                    liveAnchorValue: anchor.value,
                    liveAnchorIsApproximate: liveAnchorIsApproximate,
                    nativeBalances: breakdown,
                    preferredCurrencyCode: currencyCode
                )
            }
        }
    }

    /// Overlay de la pill "Hoy ⓘ" — vive fuera del `Chart{}` para que el tap
    /// no sea capturado por `.chartXSelection`. Posicionada cerca del top del
    /// plot area, alineada con la línea vertical del `todayMarker`.
    @ViewBuilder
    private func todayHintPillOverlay(proxy: ChartProxy) -> some View {
        let today = Calendar.current.startOfDay(for: Date.now)
        GeometryReader { geo in
            if showTodayIndicators,
               !compact,
               paddedXDomain.contains(today),
               let plotFrame = proxy.plotFrame,
               let xPos = proxy.position(forX: today)
            {
                let frame = geo[plotFrame]
                // La píldora no sale del área de dibujo: con «hoy» pegado al borde derecho, la mitad caía sobre la
                // etiqueta más alta de la escala («Hoy ⓘ 00K», UX 2.2 · L3-17).
                let halfWidth = todayPillWidth / 2
                let absoluteX = min(max(xPos + frame.origin.x, frame.minX + halfWidth), frame.maxX - halfWidth)
                let absoluteY = frame.origin.y + DS.Spacing.md

                TodayHintGlassPill(action: explainsCurrencyDifference ? { showEducationSheet = true } : nil)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { todayPillWidth = $0 }
                    .position(x: absoluteX, y: absoluteY)
            }
        }
    }

    /// Overlay del dot "Hoy" — ring fino + halo pulsante + tap area amplia.
    /// Vive fuera del `Chart{}` porque PointMark no soporta animaciones de
    /// scale/opacity ni gestos de tap. La posición se calcula vía ChartProxy.
    @ViewBuilder
    private func liveAnchorOverlay(proxy: ChartProxy) -> some View {
        GeometryReader { geo in
            if let anchor = liveAnchor,
               !compact,
               paddedXDomain.contains(anchor.date),
               let plotFrame = proxy.plotFrame,
               let xPos = proxy.position(forX: anchor.date),
               let yPos = proxy.position(forY: anchor.value)
            {
                let frame = geo[plotFrame]
                let absoluteX = xPos + frame.origin.x
                let absoluteY = yPos + frame.origin.y

                ZStack {
                    // Halo pulsante (escala 1.0→1.3, opacity 0.25→0)
                    Circle()
                        .fill(trendType.color)
                        .frame(width: 18, height: 18)
                        .scaleEffect(pulseAnimate ? 1.3 : 1.0)
                        .opacity(pulseAnimate ? 0.0 : 0.25)
                        .animation(SpokenTrend.pulse(active: pulseAnimate), value: pulseAnimate)

                    // Ring exterior fino
                    Circle()
                        .stroke(trendType.color, lineWidth: 1.5)
                        .frame(width: 10, height: 10)

                    // Centro hueco (color del card)
                    Circle()
                        .fill(.thCard)
                        .frame(width: 7, height: 7)
                }
                .frame(width: 48, height: 48)
                .contentShape(Circle())
                .position(x: absoluteX, y: absoluteY)
                .onTapGesture { showEducationSheet = true }
                .accessibilityElement()
                // Sin hoja que abrir, VoiceOver no puede prometer «Toca para ver el detalle».
                .accessibilityLabel(
                    explainsCurrencyDifference
                        ? L10n.Panel.LiveAnchorEducation.dotA11yLabel
                        : L10n.Widget.today
                )
                .accessibilityAddTraits(explainsCurrencyDifference ? .isButton : [])
                .coachMarkAnchor("todayFXHint")
                // Sin otra moneda no hay hoja que abrir (B1, lote 3): el punto se dibuja, no se toca.
                .allowsHitTesting(explainsCurrencyDifference)
            }
        }
    }

    // Padded X Domain Logic - Use actual data range when available
    private var paddedXDomain: ClosedRange<Date> {
        // Use actual data range if available
        guard let firstDate = trendPoints.first?.date,
            let lastDate = trendPoints.last?.date
        else {
            // Fallback to interval if no data
            let span = interval.end.timeIntervalSince(interval.start)
            let padding = span * 0.05
            return interval.start.addingTimeInterval(
                -padding)...interval.end.addingTimeInterval(padding)
        }

        // Extender hasta liveAnchor.date si cae fuera del rango de datos (caso
        // típico: última tx hace varios días pero el período cubre hoy). Esto
        // beneficia también al `todayMarker` que verifica `paddedXDomain.contains(today)`.
        let effectiveLastDate = max(lastDate, liveAnchor?.date ?? lastDate, projectedPoints.last?.date ?? lastDate)
        let span = effectiveLastDate.timeIntervalSince(firstDate)
        let padding = max(span * 0.05, 86400)  // At least 1 day padding
        return firstDate.addingTimeInterval(-padding)...effectiveLastDate.addingTimeInterval(padding)
    }

    /// El dominio Y que se pinta: el del ViewModel, ensanchado para que quepa la proyección (un saldo que baja de cero a
    /// fin de mes no puede salirse de la gráfica).
    private var displayYDomain: ClosedRange<Double> {
        guard let low = projectedPoints.map(\.value).min(),
              let high = projectedPoints.map(\.value).max() else { return yDomain }
        guard low < yDomain.lowerBound || high > yDomain.upperBound else { return yDomain }
        let lower: Double = min(yDomain.lowerBound, low)
        let upper: Double = max(yDomain.upperBound, high)
        let padding: Double = (upper - lower) * 0.05
        let paddedLower: Double = low < yDomain.lowerBound ? lower - padding : lower
        let paddedUpper: Double = high > yDomain.upperBound ? upper + padding : upper
        return paddedLower...paddedUpper
    }

    // MARK: - Smart Axis Labels

    /// Today marker — omitted when `compact` OR when `today` falls outside the
    /// chart's X-axis range (no point rendering a marker the user can't see).
    /// La pill "Hoy ⓘ" vive en `chartOverlay` (no en annotation interna del
    /// `Chart{}`) porque `.chartXSelection` captura los taps del área del
    /// plot antes de que lleguen a las annotations — el overlay se procesa
    /// en una capa por encima del selection gesture.
    @ChartContentBuilder
    private func todayMarker(today: Date) -> some ChartContent {
        if showTodayIndicators && !compact && paddedXDomain.contains(today) {
            RuleMark(x: .value(L10n.Widget.today, today))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 2]))
                .foregroundStyle(.thSecondaryText.opacity(0.5))
        }
    }

    /// Las fechas que reparten el eje X: las de la curva y, con «Ver proyectado», las de la proyección (sin la de hoy,
    /// que ya está en la curva).
    private var axisDataDates: [Date] {
        guard projectedPoints.count > 1 else { return trendPoints.map(\.date) }
        let last = trendPoints.last?.date ?? .distantPast
        return trendPoints.map(\.date) + projectedPoints.map(\.date).filter { $0 > last }
    }

    /// Axis dates for compact mode: first + last data point only (empty if <2 points).
    private var compactAxisDates: [Date] {
        guard let firstDate = axisDataDates.first,
              let lastDate = axisDataDates.last,
              firstDate != lastDate
        else { return trendPoints.first.map { [$0.date] } ?? [] }
        return [firstDate, lastDate]
    }

    /// Calculate smart axis dates aligned with actual data points
    private var smartAxisDates: [Date] {
        let calendarUnit: Calendar.Component = {
            switch grouping {
            case .day: return .day
            case .week: return .weekOfYear
            case .month: return .month
            case .year: return .year
            }
        }()

        let rawDates = SmartAxisHelper.calculateSmartAxisDates(
            forDataDates: axisDataDates,
            grouping: calendarUnit
        )

        guard let firstDate = axisDataDates.first,
              let lastDate = axisDataDates.last else { return rawDates }
        let deduplicated = SmartAxisHelper.deduplicatedAxisDates(
            rawDates, firstDate: firstDate, lastDate: lastDate,
            forceGrouping: grouping.forceAxisGrouping)
        // Con «Todo el tiempo» la penúltima fecha caía pegada a la última y se pisaban («abr 26oct 26», UX 2.2 · L3-17).
        // Lo que ocupa una etiqueta sale de su texto más largo (~7,5 pt por carácter a `labelTiny`, medido: «abr 26» son
        // 45 pt) y del ancho del área de dibujo: el medido menos la escala de la derecha (~44 pt).
        guard chartWidth > 0 else { return deduplicated }
        // Con texto de accesibilidad esos 7,5 pt se quedan cortos y las fechas se pisaban: ahí se mide la letra de verdad.
        if dynamicTypeSize.isAccessibilitySize {
            let width = deduplicated.map { axisLabelWidth(for: $0) }.max() ?? 0
            return SmartAxisHelper.droppingCrowdedNeighbors(
                deduplicated,
                labelWidthFraction: TrendAxisFit.labelFraction(labelWidth: width, available: axisSpanWidth))
        }
        let longest = deduplicated.map { smartAxisLabel(for: $0).count }.max() ?? 0
        let plotWidth = max(1, Double(chartWidth) - (compact ? 0 : 44))
        let fraction = min(0.5, Double(longest) * 7.5 / plotWidth)
        return SmartAxisHelper.droppingCrowdedNeighbors(deduplicated, labelWidthFraction: fraction)
    }

    /// Los puntos que separan la primera fecha de la última: el eje lleva aire a los lados y las dos crecen hacia dentro.
    private var axisSpanWidth: CGFloat {
        guard let first = axisDataDates.first, let last = axisDataDates.last else { return 0 }
        let domain = paddedXDomain.upperBound.timeIntervalSince(paddedXDomain.lowerBound)
        guard domain > 0 else { return 0 }
        return plotWidth * last.timeIntervalSince(first) / domain
    }

    /// La letra de `labelTiny` al tamaño de texto de la pantalla, para medir con ella.
    private var axisUIFont: UIFont {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let base = UIFont.preferredFont(forTextStyle: .caption2, compatibleWith: traits)
        return .systemFont(ofSize: base.pointSize, weight: .medium)
    }

    private func axisLabelWidth(for date: Date) -> CGFloat {
        (smartAxisLabel(for: date) as NSString).size(withAttributes: [.font: axisUIFont]).width
    }

    /// `labelTiny`, salvo con texto de accesibilidad si la primera fecha y la última no caben juntas: entonces bajan lo
    /// justo de letra. Esas dos no se quitan nunca, porque dicen de cuándo a cuándo va la curva.
    private func axisLabelFont(for dates: [Date]) -> Font {
        guard dynamicTypeSize.isAccessibilitySize, plotWidth > 0, dates.count > 1,
              let first = dates.first, let last = dates.last else { return DS.Typography.labelTiny }
        let natural = axisUIFont.pointSize
        let size = TrendAxisFit.fontSize(
            natural: natural, edgeWidths: axisLabelWidth(for: first) + axisLabelWidth(for: last), available: axisSpanWidth)
        // A11Y-DT: parte del tamaño de accesibilidad elegido y solo baja si las dos fechas no caben.
        return size < natural ? .system(size: size, weight: .medium) : DS.Typography.labelTiny
    }

    /// Format axis label based on data span (include year if multiple years)
    private func smartAxisLabel(for date: Date) -> String {
        guard let firstDate = axisDataDates.first,
            let lastDate = axisDataDates.last
        else {
            return formatDayNumber(date)
        }

        return SmartAxisHelper.formatAxisLabel(
            for: date, startDate: firstDate, endDate: lastDate, forceGrouping: grouping.forceAxisGrouping)
    }

    private func formattedAmountShort(_ value: Double) -> String {
        if amountsHidden { return AmountPrivacy.mask }
        let absValue = abs(value)
        let formattedNumber = absValue.formatted(.number.precision(.fractionLength(0)))
        // Lo que se pinta como cero no lleva signo («-0» o «+0» de un saldo que suma cero en coma flotante).
        let shownAsZero = formattedNumber == Double(0).formatted(.number.precision(.fractionLength(0)))

        if value < 0 && !shownAsZero {
            return "-\(formattedNumber)"
        } else if value > 0 && trendType == .balance && !shownAsZero {
            return "+\(formattedNumber)"
        } else {
            return formattedNumber
        }
    }

    private func formatK(_ value: Double) -> String {
        if amountsHidden { return AmountPrivacy.mask }
        let absValue = abs(value)
        let sign = value < 0 && absValue >= 0.5 ? "-" : ""  // «-0» de un residuo de coma flotante: sin signo

        if absValue >= 1000 {
            let kValue = absValue / 1000.0
            return String(format: "%@%.0fK", sign, kValue)
        } else {
            return String(format: "%@%.0f", sign, absValue)
        }
    }

    private func rawPoint(for date: Date) -> PanelViewModel.BarPoint? {
        rawPoints.first(where: { Calendar.current.isDate($0.date, inSameDayAs: date) })
    }

    private func isApproximate(_ point: PanelViewModel.BarPoint) -> Bool {
        ApproximateMarkThreshold.marks(approximate: approximateMagnitudes[point.date] ?? 0, total: point.value)
    }

    /// El «≈» de una etiqueta corta, que no pasa por el formateador de moneda. Con «Ocultar montos», nada.
    private func approximateMark(_ point: PanelViewModel.BarPoint) -> String {
        !amountsHidden && isApproximate(point) ? "≈ " : ""
    }

    /// El punto bajo el dedo mientras se recorre la gráfica: cambia solo al pasar de un punto al siguiente.
    private var scrubbedPointDate: Date? {
        guard let draggingDate else { return nil }
        return closestPoint(to: draggingDate, in: trendPoints)?.date
    }

    private func closestPoint(to date: Date, in data: [PanelViewModel.BarPoint]) -> PanelViewModel
        .BarPoint?
    {
        return data.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    // MARK: - Utilidades de escala

    /// Safe tooltip alignment based on date position in interval
    private func tooltipAlignment(for date: Date) -> Alignment {
        // Calculate position as percentage of interval
        let intervalDuration = interval.end.timeIntervalSince(interval.start)
        guard intervalDuration > 0 else { return .center }

        let datePosition = date.timeIntervalSince(interval.start)
        let percentage = datePosition / intervalDuration

        if percentage < 0.25 {
            return .leading
        } else if percentage > 0.75 {
            return .trailing
        } else {
            return .center
        }
    }

    private static let dayNumberFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    private static let periodMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = AppLocale.current
        // El año con cuatro cifras: «nov 26» se leía como el día 26 (decisión 11 de la revisión 2.3).
        f.setLocalizedDateFormatFromTemplate("MMMyyyy")
        return f
    }()

    /// El mes del globo al agrupar por meses: «oct 2024», y en inglés «Oct 2024» (pulido del 1-dic-2026).
    static func monthLabel(for date: Date, locale: Locale) -> String {
        let formatter: DateFormatter
        if locale.identifier == periodMonthFormatter.locale.identifier {
            formatter = periodMonthFormatter
        } else {
            formatter = DateFormatter()
            formatter.locale = locale
            formatter.setLocalizedDateFormatFromTemplate("MMMyyyy")
        }
        return SmartAxisHelper.chartDateCased(formatter.string(from: date), locale: locale)
    }

    /// Format day as number only (1, 2, 3, etc.)
    private func formatDayNumber(_ date: Date) -> String {
        Self.dayNumberFormatter.string(from: date)
    }

    /// La fecha del globo: «7 nov», con el año (cuatro cifras) solo si no es el de hoy, como el chip de la gráfica.
    private func periodLabel(for date: Date) -> String {
        switch grouping {
        case .day, .week:
            return PanelTrendSummaryLogic.shortDate(date, today: .now, calendar: .current, locale: AppLocale.current)
        case .month:
            return Self.monthLabel(for: date, locale: AppLocale.current)
        case .year:
            return TrendGrouping.yearLabel(for: date)
        }
    }

    /// La cifra del globo: con el símbolo de la moneda (o su código, si la persona lo eligió así en Ajustes) y sin
    /// decimales. Texto ya resuelto: dentro de un `.annotation` no llega el entorno (`swiftui-ds.md`).
    private func tooltipAmount(_ value: Double, isEstimate: Bool) -> String {
        if amountsHidden { return AmountPrivacy.mask }
        return CurrencyFormattingHelper.currency(
            abs(value) < 0.5 ? 0 : value,
            decimals: 0,
            identifier: appPreferences.currencyIdentifier(for: currencyCode),
            forceSign: false,
            isEstimate: isEstimate
        )
    }

    private func formattedAmount(_ value: Double) -> String {
        if amountsHidden { return AmountPrivacy.mask }
        // Sin signo para lo que se pinta como cero («-0» de un saldo que suma cero en coma flotante).
        return (abs(value) < 0.5 ? 0 : value).formatted(
            .number
                .precision(.fractionLength(0))
        )
    }

    // MARK: - Average Line (balance only, always total — no segmented for line charts)

    /// Total average of raw point values (nil when off or not balance)
    private var totalAverageValue: Double? {
        guard trendType == .balance, appPreferences.averageLineMode >= 1, rawPoints.count >= 2 else { return nil }
        let sum = rawPoints.reduce(0.0) { $0 + $1.value }
        return sum / Double(rawPoints.count)
    }

    /// «≈» del promedio: lo dudoso de todos sus puntos contra lo que suman.
    private var averageIsApproximate: Bool {
        guard !approximateMagnitudes.isEmpty else { return false }
        return ApproximateMarkThreshold.marks(
            approximate: rawPoints.reduce(0.0) { $0 + (approximateMagnitudes[$1.date] ?? 0) },
            total: rawPoints.reduce(0.0) { $0 + $1.value })
    }

    @ChartContentBuilder
    private var averageLineMarks: some ChartContent {
        if let avg = totalAverageValue {
            RuleMark(y: .value("Avg", avg))
                .foregroundStyle(.thSecondaryText.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .annotation(position: .top, alignment: .leading) {
                    // Con su nombre: sola, «99K» no decía qué era la línea discontinua (UX 2.2 · L3-17).
                    Text(L10n.Panel.trendAverageLabel((averageIsApproximate && !amountsHidden ? "≈ " : "") + formatK(avg)))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.thSecondaryText)
                }
        }
    }
}

// MARK: - Compact chart modifier

private extension View {
    /// Hides the Y axis when `compact` so the plot area fills the card edge-to-edge.
    /// The X axis remains (first + last labels) — that's configured inside `TrendChartView`.
    @ViewBuilder
    func compactChartAxes(compact: Bool) -> some View {
        if compact {
            self.chartYAxis(.hidden)
        } else {
            self
        }
    }
}

/// Lo que VoiceOver dice de la tendencia (decisión 26 de 2.3) y el pulso del saldo vivo, fuera del `body`.
struct SpokenTrend: Equatable {
    struct Key: Equatable {
        let trendPoints: [PanelViewModel.BarPoint]
        let rawPoints: [PanelViewModel.BarPoint]
        let liveAnchor: PanelViewModel.BarPoint?
        let grouping: TrendGrouping
        let format: ChartAmountFormat
        /// Los puntos que llevan «≈» en pantalla.
        var approximateDates: Set<Date> = []
    }

    let summary: String
    let points: [ChartAccessibilityDescriptor.Point]

    static let empty = SpokenTrend(summary: "", points: [])

    /// Los puntos que se dicen: los reales (sin suavizar) y, con saldo vivo, el de hoy, que es la cifra de la tarjeta.
    /// V1: de dónde a dónde fue y el punto más alto o más bajo, con cifras («7 puntos» antes).
    static func make(_ key: Key) -> SpokenTrend {
        var said = (key.rawPoints.isEmpty ? key.trendPoints : key.rawPoints).map { (date: $0.date, value: $0.value) }
        if let anchor = key.liveAnchor, anchor.date > (said.map(\.date).max() ?? .distantPast) {
            said.append((date: anchor.date, value: anchor.value))
        }
        return SpokenTrend(
            summary: ChartSpokenSummary.trend(points: said, grouping: key.grouping, format: key.format,
                                              approximateDates: key.approximateDates),
            points: said.map { .at($0.date, $0.value) }
        )
    }

    /// Dos latidos del halo y quieto; apagado (o con «Reducir movimiento»), nada.
    static func pulse(active: Bool) -> Animation? {
        active ? .easeInOut(duration: 1.4).repeatCount(2, autoreverses: false) : nil
    }
}

/// Cuánto sitio piden las fechas del eje con texto de accesibilidad. Pura, para fijarla con pruebas.
nonisolated enum TrendAxisFit {
    /// Aire entre la primera fecha y la última cuando van solas. Unos 8 pt se los queda Swift Charts, que separa cada
    /// etiqueta de su marca (medido en captura: con 8 aquí, «dic 2024» y «dic 2026» se tocaban).
    static let gap: CGFloat = 24
    /// El tamaño de `labelTiny` con el texto normal: de ahí no baja.
    static let minimumFontSize: CGFloat = 11

    /// Qué parte del tramo de fechas ocupa una etiqueta. Como mucho la mitad: con eso ya no queda ninguna en medio.
    static func labelFraction(labelWidth: CGFloat, available: CGFloat) -> Double {
        guard available > 0 else { return 0.5 }
        return min(0.5, Double(labelWidth / available))
    }

    /// La letra con la que la primera y la última caben sin pisarse; la suya si ya caben.
    static func fontSize(natural: CGFloat, edgeWidths: CGFloat, available: CGFloat) -> CGFloat {
        let room = available - gap
        guard edgeWidths > room, edgeWidths > 0 else { return natural }
        return max(min(minimumFontSize, natural), natural * room / edgeWidths)
    }
}
